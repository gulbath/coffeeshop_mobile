import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/auth/domain/entities/user_role.dart';
import '../../features/owner/inventory/domain/entities/inventory_entities.dart';
import '../../features/pos/domain/entities/pos_entities.dart';
import '../../features/pos/domain/repositories/pos_repository.dart';
import '../database/local_database.dart';
import '../errors/api_exception.dart';
import '../sync/firestore_paths.dart';
import '../sync/firestore_sync_service.dart';
import '../utils/format_rupiah.dart';
import 'session_context.dart';

/// Repository POS & Transaksi berbasis SQLite atomik + sinkronisasi Cloud Firestore.
///
/// Menjamin integritas bisnis POS:
/// - Pembayaran Tunai langsung berstatus `paid` dan mengurangi stok bahan baku
///   sesuai resep (BOM) dalam satu transaksi SQLite atomik.
/// - Pembayaran QRIS berstatus `pending` dan stok baru dikurangi saat status
///   terkonfirmasi `paid` (baik lewat Cloud Firestore maupun konfirmasi status).
class HybridPosRepository implements PosRepository {
  const HybridPosRepository({
    required this._localDb,
    required this._sessionContext,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalSessionContext _sessionContext;
  final FirestoreSyncService _syncService;

  Future<List<TransactionItemSnapshot>> _loadTransactionItems(
    DatabaseExecutor executor,
    int transactionId,
  ) async {
    final rows = await executor.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [transactionId],
      orderBy: 'id ASC',
    );
    return rows.map((row) {
      return TransactionItemSnapshot(
        productId: row['product_id'] as int,
        productName: (row['product_name'] as String?) ?? '',
        unitPrice: (row['unit_price'] as num?)?.toDouble() ?? 0,
        quantity: (row['quantity'] as int?) ?? 0,
        subtotal: (row['subtotal'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }

  PosTransaction _mapTransactionRow(
    Map<String, Object?> row,
    List<TransactionItemSnapshot> items,
  ) {
    return PosTransaction(
      id: row['id'] as int,
      invoiceNumber: (row['invoice_number'] as String?) ?? '',
      status: TransactionStatus.parse(row['status'] as String?),
      paymentMethod: PaymentMethod.parse(row['payment_method'] as String?),
      subtotal: (row['subtotal'] as num?)?.toDouble() ?? 0,
      discountAmount: (row['discount_amount'] as num?)?.toDouble() ?? 0,
      taxAmount: (row['tax_amount'] as num?)?.toDouble() ?? 0,
      totalAmount: (row['total_amount'] as num?)?.toDouble() ?? 0,
      amountReceived: (row['amount_received'] as num?)?.toDouble(),
      changeAmount: (row['change_amount'] as num?)?.toDouble(),
      workerName: row['worker_name'] as String?,
      createdAt:
          DateTime.tryParse((row['created_at'] as String?) ?? '')?.toLocal() ??
              DateTime.now(),
      items: items,
      qrisPayload: row['qris_payload'] as String?,
      qrisImageUrl: row['qris_image_url'] as String?,
      qrisExpiresAt: DateTime.tryParse(
        (row['qris_expires_at'] as String?) ?? '',
      )?.toLocal(),
    );
  }

  Future<Map<String, dynamic>> _buildTransactionCloudPayload(
    DatabaseExecutor executor,
    int txId,
  ) async {
    final txRow = (await executor.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [txId],
      limit: 1,
    ))
        .first;
    final itemRows = await executor.rawQuery('''
      SELECT ti.*, p.remote_id AS product_remote_id
      FROM transaction_items ti
      LEFT JOIN products p ON p.id = ti.product_id
      WHERE ti.transaction_id = ?
      ORDER BY ti.id ASC
    ''', [txId]);

    return {
      'remote_id': txRow['remote_id'],
      'invoice_number': txRow['invoice_number'],
      'status': txRow['status'],
      'payment_method': txRow['payment_method'],
      'subtotal': txRow['subtotal'],
      'discount_amount': txRow['discount_amount'],
      'tax_amount': txRow['tax_amount'],
      'total_amount': txRow['total_amount'],
      'total_hpp': txRow['total_hpp'],
      'amount_received': txRow['amount_received'],
      'change_amount': txRow['change_amount'],
      'worker_name': txRow['worker_name'],
      'qris_payload': txRow['qris_payload'],
      'qris_image_url': txRow['qris_image_url'],
      'qris_expires_at': txRow['qris_expires_at'],
      'paid_at': txRow['paid_at'],
      'created_at': txRow['created_at'],
      'updated_at': txRow['updated_at'],
      'items': itemRows
          .map(
            (r) => {
              'product_id': r['product_id'],
              'product_remote_id': r['product_remote_id'],
              'product_name': r['product_name'],
              'unit_price': r['unit_price'],
              'unit_hpp': r['unit_hpp'],
              'quantity': r['quantity'],
              'subtotal': r['subtotal'],
            },
          )
          .toList(),
    };
  }

  /// Mengurangi stok bahan baku sesuai resep setiap produk yang terjual,
  /// mencatat `stock_movements`, dan membuat notifikasi stok kritis bila perlu.
  Future<void> _deductRecipeStockForTransaction(
    DatabaseExecutor txn, {
    required int transactionId,
    required String invoiceNumber,
    required String actorName,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final txItems = await txn.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [transactionId],
    );

    final ingredientUsage = <int, double>{};
    for (final item in txItems) {
      final productId = item['product_id'] as int;
      final qty = (item['quantity'] as int?) ?? 0;
      if (qty <= 0) continue;

      final recipes = await txn.query(
        'product_recipes',
        where: 'product_id = ?',
        whereArgs: [productId],
      );
      for (final rec in recipes) {
        final ingId = rec['ingredient_id'] as int;
        final recipeQty = (rec['quantity'] as num).toDouble();
        ingredientUsage[ingId] = (ingredientUsage[ingId] ?? 0) + recipeQty * qty;
      }
    }

    for (final entry in ingredientUsage.entries) {
      final ingRows = await txn.query(
        'ingredients',
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [entry.key],
        limit: 1,
      );
      if (ingRows.isEmpty) continue;

      final ing = ingRows.first;
      final ingRemoteId = ing['remote_id'] as String;
      final stockBefore = (ing['current_stock'] as num).toDouble();
      final minStock = (ing['min_stock'] as num).toDouble();
      final used = entry.value;
      final stockAfter = (stockBefore - used).clamp(0.0, double.infinity);
      final unit = IngredientUnit.parse(ing['unit'] as String?);

      await txn.update(
        'ingredients',
        {
          'current_stock': stockAfter,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [entry.key],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: entry.key,
        remoteId: ingRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': ingRemoteId,
          'name': ing['name'],
          'unit': unit.value,
          'current_stock': stockAfter,
          'min_stock': minStock,
          'cost_per_unit': ing['cost_per_unit'],
          'created_at': ing['created_at'],
          'updated_at': now,
        },
      );

      final moveRemoteId = _localDb.generateRemoteId();
      final moveId = await txn.insert('stock_movements', {
        'remote_id': moveRemoteId,
        'ingredient_id': entry.key,
        'ingredient_name': ing['name'],
        'unit': unit.value,
        'type': StockMovementType.sale.value,
        'quantity_change': -used,
        'stock_before': stockBefore,
        'stock_after': stockAfter,
        'reason': 'Penjualan POS ($invoiceNumber)',
        'actor_name': actorName,
        'reference_id': invoiceNumber,
        'created_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.stockMovements,
        localId: moveId,
        remoteId: moveRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': moveRemoteId,
          'ingredient_remote_id': ingRemoteId,
          'ingredient_name': ing['name'],
          'unit': unit.value,
          'type': StockMovementType.sale.value,
          'quantity_change': -used,
          'stock_before': stockBefore,
          'stock_after': stockAfter,
          'reason': 'Penjualan POS ($invoiceNumber)',
          'actor_name': actorName,
          'reference_id': invoiceNumber,
          'created_at': now,
          'updated_at': now,
        },
      );

      if (stockAfter <= minStock && stockBefore > minStock) {
        final notifRemoteId = _localDb.generateRemoteId();
        final notifTitle = 'Stok ${ing['name']} Menipis';
        final notifBody =
            '${ing['name']} tersisa ${FormatRupiah.formatQuantity(stockAfter, unit.label)} (minimum ${FormatRupiah.formatQuantity(minStock, unit.label)}).';
        final notifId = await txn.insert('notifications', {
          'remote_id': notifRemoteId,
          'title': notifTitle,
          'body': notifBody,
          'type': 'low_stock',
          'is_read': 0,
          'created_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        });
        await _localDb.enqueueSync(
          txn,
          entityType: FirestoreCollections.notifications,
          localId: notifId,
          remoteId: notifRemoteId,
          operation: SyncOperation.upsert,
          payload: {
            'remote_id': notifRemoteId,
            'title': notifTitle,
            'body': notifBody,
            'type': 'low_stock',
            'is_read': false,
            'created_at': now,
            'updated_at': now,
          },
        );
      }
    }
  }

  @override
  Future<WorkerDashboardSummary> getWorkerDashboard() async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toUtc();
    final endOfDay =
        DateTime(now.year, now.month, now.day, 23, 59, 59, 999).toUtc();

    final todayRows = await db.query(
      'transactions',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [startOfDay.toIso8601String(), endOfDay.toIso8601String()],
      orderBy: 'created_at DESC, id DESC',
    );

    var paidCount = 0;
    var paidTotal = 0.0;
    var pendingQris = 0;

    for (final row in todayRows) {
      final status = TransactionStatus.parse(row['status'] as String?);
      if (status == TransactionStatus.paid) {
        paidCount++;
        paidTotal += (row['total_amount'] as num?)?.toDouble() ?? 0;
      } else if (status == TransactionStatus.pending) {
        pendingQris++;
      }
    }

    final recentRows = await db.query(
      'transactions',
      orderBy: 'created_at DESC, id DESC',
      limit: 5,
    );
    final recent = <PosTransaction>[];
    for (final row in recentRows) {
      final items = await _loadTransactionItems(db, row['id'] as int);
      recent.add(_mapTransactionRow(row, items));
    }

    return WorkerDashboardSummary(
      todayTransactionsCount: paidCount,
      todaySalesTotal: paidTotal,
      pendingQrisCount: pendingQris,
      recentTransactions: recent,
    );
  }

  @override
  Future<PosTransaction> createTransaction({
    required List<({int productId, int quantity})> items,
    required PaymentMethod paymentMethod,
    double? amountReceived,
    double? discountPercent,
  }) async {
    if (items.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Keranjang belanja tidak boleh kosong.',
      );
    }

    final db = await _localDb.database;
    final actor = await _sessionContext.getActiveActor(
      fallbackName: 'Kasir',
      fallbackRole: UserRole.worker,
    );

    late int createdTxId;

    await db.transaction((txn) async {
      final settingsRows = await txn.query('shop_settings', where: 'id = 1');
      final taxEnabled = settingsRows.isEmpty
          ? true
          : ((settingsRows.first['tax_enabled'] as int?) ?? 1) == 1;
      final taxPercent = settingsRows.isEmpty
          ? 10.0
          : (settingsRows.first['tax_percent'] as num?)?.toDouble() ?? 10.0;
      final discountEnabled = settingsRows.isEmpty
          ? true
          : ((settingsRows.first['discount_enabled'] as int?) ?? 1) == 1;

      final lineItems = <({
        int productId,
        String productName,
        double unitPrice,
        double unitHpp,
        int quantity,
        double subtotal,
      })>[];

      var subtotal = 0.0;
      var totalHpp = 0.0;

      for (final entry in items) {
        final prodRows = await txn.rawQuery('''
          SELECT p.*,
                 COALESCE((
                   SELECT SUM(pr.quantity * i.cost_per_unit)
                   FROM product_recipes pr
                   INNER JOIN ingredients i ON i.id = pr.ingredient_id AND i.deleted_at IS NULL
                   WHERE pr.product_id = p.id
                 ), 0) AS unit_hpp
          FROM products p
          WHERE p.id = ? AND p.deleted_at IS NULL
          LIMIT 1
        ''', [entry.productId]);

        if (prodRows.isEmpty) {
          throw ApiException(
            statusCode: 422,
            message: 'Produk #${entry.productId} tidak ditemukan.',
          );
        }

        final prod = prodRows.first;
        final isActive = ((prod['is_active'] as int?) ?? 1) == 1;
        final isAvailable = ((prod['is_available'] as int?) ?? 1) == 1;
        if (!isActive || !isAvailable) {
          throw ApiException(
            statusCode: 422,
            message: 'Produk ${prod['name']} sedang tidak tersedia.',
          );
        }

        final unitPrice = (prod['price'] as num).toDouble();
        final unitHpp = (prod['unit_hpp'] as num?)?.toDouble() ?? 0.0;
        final lineSub = unitPrice * entry.quantity;
        subtotal += lineSub;
        totalHpp += unitHpp * entry.quantity;

        lineItems.add((
          productId: entry.productId,
          productName: prod['name'] as String,
          unitPrice: unitPrice,
          unitHpp: unitHpp,
          quantity: entry.quantity,
          subtotal: lineSub,
        ));
      }

      final appliedDiscountPct = discountEnabled
          ? (discountPercent ?? 0).clamp(0.0, 100.0).toDouble()
          : 0.0;
      final discountAmount =
          (subtotal * appliedDiscountPct / 100).roundToDouble();
      final afterDiscount = subtotal - discountAmount;
      final taxAmount = taxEnabled
          ? (afterDiscount * taxPercent / 100).roundToDouble()
          : 0.0;
      final totalAmount = afterDiscount + taxAmount;

      if (paymentMethod == PaymentMethod.cash) {
        final received = amountReceived ?? 0;
        if (received < totalAmount) {
          throw const ApiException(
            statusCode: 422,
            message: 'Nominal uang tunai kurang dari total tagihan.',
          );
        }
      }

      final nowLocal = DateTime.now();
      final nowIso = nowLocal.toUtc().toIso8601String();
      final dateStamp =
          '${nowLocal.year}${nowLocal.month.toString().padLeft(2, '0')}${nowLocal.day.toString().padLeft(2, '0')}';

      final countRows = await txn.rawQuery(
        "SELECT COUNT(*) AS cnt FROM transactions WHERE invoice_number LIKE ?",
        ['INV-$dateStamp-%'],
      );
      final seq = (((countRows.first['cnt'] as int?) ?? 0) + 1)
          .toString()
          .padLeft(4, '0');
      final invoice = 'INV-$dateStamp-$seq';
      final remoteId = _localDb.generateRemoteId();

      final isCash = paymentMethod == PaymentMethod.cash;
      final status =
          isCash ? TransactionStatus.paid : TransactionStatus.pending;
      final qrisExpiresAt =
          isCash ? null : nowLocal.add(const Duration(minutes: 5)).toUtc();
      final qrisPayload = isCash
          ? null
          : '00020101021226580014ID.LIMA.QRIS0118${invoice}5406${totalAmount.round()}5802ID5904LIMA6007JAKARTA6304ABCD';

      createdTxId = await txn.insert('transactions', {
        'remote_id': remoteId,
        'invoice_number': invoice,
        'status': status.value,
        'payment_method': paymentMethod.value,
        'subtotal': subtotal,
        'discount_amount': discountAmount,
        'tax_amount': taxAmount,
        'total_amount': totalAmount,
        'total_hpp': totalHpp,
        'amount_received': isCash ? amountReceived : null,
        'change_amount': isCash ? (amountReceived! - totalAmount) : null,
        'worker_id': actor.userId,
        'worker_name': actor.name,
        'qris_payload': qrisPayload,
        'qris_expires_at': qrisExpiresAt?.toIso8601String(),
        'paid_at': isCash ? nowIso : null,
        'created_at': nowIso,
        'updated_at': nowIso,
        'sync_status': SyncStatus.pending,
      });

      for (final item in lineItems) {
        await txn.insert('transaction_items', {
          'transaction_id': createdTxId,
          'product_id': item.productId,
          'product_name': item.productName,
          'unit_price': item.unitPrice,
          'unit_hpp': item.unitHpp,
          'quantity': item.quantity,
          'subtotal': item.subtotal,
        });
      }

      if (isCash) {
        await _deductRecipeStockForTransaction(
          txn,
          transactionId: createdTxId,
          invoiceNumber: invoice,
          actorName: actor.name,
        );
      }

      final cloudPayload =
          await _buildTransactionCloudPayload(txn, createdTxId);
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.transactions,
        localId: createdTxId,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: cloudPayload,
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create_transaction',
        module: 'transactions',
        description:
            'Transaksi $invoice ${status.label.toLowerCase()} via ${paymentMethod.label} (${FormatRupiah.format(totalAmount)})',
      );
    });

    _syncService.scheduleBackgroundSync();
    return getTransactionDetail(createdTxId);
  }

  /// Memperbarui status transaksi QRIS (misalnya dari konfirmasi pembayaran
  /// Cloud Firestore atau simulasi debug) secara atomik.
  Future<PosTransaction> updateTransactionStatus({
    required int transactionId,
    required TransactionStatus targetStatus,
  }) async {
    final db = await _localDb.database;
    final actor = await _sessionContext.getActiveActor(
      fallbackName: 'Kasir',
      fallbackRole: UserRole.worker,
    );

    await db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const ApiException(
          statusCode: 404,
          message: 'Transaksi tidak ditemukan.',
        );
      }

      final current = rows.first;
      final currentStatus = TransactionStatus.parse(current['status'] as String?);
      if (currentStatus != TransactionStatus.pending) return;

      final nowIso = DateTime.now().toUtc().toIso8601String();
      await txn.update(
        'transactions',
        {
          'status': targetStatus.value,
          'paid_at': targetStatus == TransactionStatus.paid ? nowIso : null,
          'updated_at': nowIso,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );

      if (targetStatus == TransactionStatus.paid) {
        await _deductRecipeStockForTransaction(
          txn,
          transactionId: transactionId,
          invoiceNumber: current['invoice_number'] as String,
          actorName: (current['worker_name'] as String?) ?? actor.name,
        );
      }

      final cloudPayload =
          await _buildTransactionCloudPayload(txn, transactionId);
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.transactions,
        localId: transactionId,
        remoteId: current['remote_id'] as String,
        operation: SyncOperation.upsert,
        payload: cloudPayload,
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update_transaction_status',
        module: 'transactions',
        description:
            'Status transaksi ${current['invoice_number']} diperbarui menjadi ${targetStatus.label}',
      );
    });

    _syncService.scheduleBackgroundSync();
    return getTransactionDetail(transactionId);
  }

  @override
  Future<PaymentStatusSnapshot> checkPaymentStatus(int transactionId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }

    var row = rows.first;
    var status = TransactionStatus.parse(row['status'] as String?);
    final remoteId = row['remote_id'] as String;

    // 1. Jika masih pending dan online ke Firebase, cek pembaruan status dari Cloud Firestore.
    if (status == TransactionStatus.pending) {
      final cloudTx = await _syncService.fetchTransactionFromCloud(remoteId);
      if (cloudTx != null && cloudTx['status'] != null) {
        final cloudStatus =
            TransactionStatus.parse(cloudTx['status']?.toString());
        if (cloudStatus != TransactionStatus.pending) {
          await updateTransactionStatus(
            transactionId: transactionId,
            targetStatus: cloudStatus,
          );
          row = (await db.query(
            'transactions',
            where: 'id = ?',
            whereArgs: [transactionId],
            limit: 1,
          ))
              .first;
          status = cloudStatus;
        }
      }
    }

    // 2. Cek batas kedaluwarsa QRIS jika masih pending.
    final expiresAt = DateTime.tryParse(
      (row['qris_expires_at'] as String?) ?? '',
    )?.toLocal();
    if (status == TransactionStatus.pending &&
        expiresAt != null &&
        DateTime.now().isAfter(expiresAt)) {
      await updateTransactionStatus(
        transactionId: transactionId,
        targetStatus: TransactionStatus.expired,
      );
      row = (await db.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      ))
          .first;
      status = TransactionStatus.expired;
    }

    return PaymentStatusSnapshot(
      transactionId: transactionId,
      invoiceNumber: (row['invoice_number'] as String?) ?? '',
      status: status,
      paidAt: DateTime.tryParse((row['paid_at'] as String?) ?? '')?.toLocal(),
      expiresAt: expiresAt,
    );
  }

  @override
  Future<PosTransaction> cancelTransaction(int transactionId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }

    final currentStatus =
        TransactionStatus.parse(rows.first['status'] as String?);
    if (currentStatus != TransactionStatus.pending) {
      throw const ApiException(
        statusCode: 422,
        message: 'Hanya transaksi berstatus pending yang dapat dibatalkan.',
      );
    }

    return updateTransactionStatus(
      transactionId: transactionId,
      targetStatus: TransactionStatus.cancelled,
    );
  }

  @override
  Future<List<PosTransaction>> getTransactions({
    String? search,
    String? status,
  }) async {
    final db = await _localDb.database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (status != null && status.isNotEmpty && status != 'all') {
      if (status == 'failed') {
        whereClauses.add("status IN ('expired', 'failed', 'cancelled')");
      } else {
        whereClauses.add('status = ?');
        whereArgs.add(status);
      }
    }
    if (search != null && search.trim().isNotEmpty) {
      final like = '%${search.trim().toLowerCase()}%';
      whereClauses.add(
        "(LOWER(invoice_number) LIKE ? OR LOWER(COALESCE(worker_name, '')) LIKE ?)",
      );
      whereArgs.addAll([like, like]);
    }

    final rows = await db.query(
      'transactions',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'created_at DESC, id DESC',
    );

    final result = <PosTransaction>[];
    for (final row in rows) {
      final items = await _loadTransactionItems(db, row['id'] as int);
      result.add(_mapTransactionRow(row, items));
    }
    return result;
  }

  @override
  Future<PosTransaction> getTransactionDetail(int transactionId) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }
    final items = await _loadTransactionItems(db, transactionId);
    return _mapTransactionRow(rows.first, items);
  }

  @override
  Future<DigitalReceipt> getTransactionReceipt(int transactionId) async {
    final tx = await getTransactionDetail(transactionId);
    final db = await _localDb.database;
    final settingsRows = await db.query('shop_settings', where: 'id = 1');
    final s = settingsRows.isNotEmpty ? settingsRows.first : null;

    return DigitalReceipt(
      transactionId: tx.id,
      invoiceNumber: tx.invoiceNumber,
      shopName: (s?['shop_name'] as String?) ?? 'LIMA',
      shopAddress: (s?['address'] as String?) ?? '',
      shopPhone: (s?['phone'] as String?) ?? '',
      receiptHeader: (s?['receipt_header'] as String?) ?? '',
      receiptFooter: (s?['receipt_footer'] as String?) ?? '',
      workerName: tx.workerName ?? 'Kasir',
      createdAt: tx.createdAt,
      paymentMethod: tx.paymentMethod,
      status: tx.status,
      items: tx.items,
      subtotal: tx.subtotal,
      discountAmount: tx.discountAmount,
      taxAmount: tx.taxAmount,
      totalAmount: tx.totalAmount,
      amountReceived: tx.amountReceived,
      changeAmount: tx.changeAmount,
    );
  }
}

final hybridPosRepositoryProvider = Provider<HybridPosRepository>((ref) {
  return HybridPosRepository(
    localDb: ref.watch(localDatabaseProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});
