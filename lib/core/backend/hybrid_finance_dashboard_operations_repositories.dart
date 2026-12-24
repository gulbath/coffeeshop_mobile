import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sqflite/sqflite.dart';

import '../../features/owner/catalog/domain/entities/product.dart';
import '../../features/owner/dashboard/domain/entities/owner_dashboard_summary.dart';
import '../../features/owner/dashboard/domain/repositories/owner_dashboard_repository.dart';
import '../../features/owner/finance/domain/entities/finance_entities.dart';
import '../../features/owner/finance/domain/repositories/finance_repository.dart';
import '../../features/owner/operations/domain/entities/operations_entities.dart';
import '../../features/owner/operations/domain/repositories/operations_repository.dart';
import '../database/local_database.dart';
import '../database/local_file_storage.dart';
import '../errors/api_exception.dart';
import '../sync/firestore_paths.dart';
import '../sync/firestore_sync_service.dart';
import '../utils/format_rupiah.dart';
import 'session_context.dart';

/// Repository Keuangan (Pengeluaran, Laporan Keuangan, Ekspor PDF/CSV)
/// berbasis agregasi SQLite nyata + sinkronisasi Cloud Firestore.
class HybridFinanceRepository implements FinanceRepository {
  const HybridFinanceRepository({
    required this._localDb,
    required this._fileStorage,
    required this._sessionContext,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalFileStorage _fileStorage;
  final LocalSessionContext _sessionContext;
  final FirestoreSyncService _syncService;

  @override
  Future<List<ExpenseCategory>> getExpenseCategories() async {
    final db = await _localDb.database;
    final rows = await db.query('expense_categories', orderBy: 'id ASC');
    return rows.map((row) {
      return ExpenseCategory(
        id: row['id'] as int,
        name: (row['name'] as String?) ?? '',
        isActive: ((row['is_active'] as int?) ?? 1) == 1,
      );
    }).toList();
  }

  @override
  Future<ExpenseCategory> createExpenseCategory({required String name}) async {
    final db = await _localDb.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = _localDb.generateRemoteId();
    final trimmedName = name.trim();

    late int id;
    await db.transaction((txn) async {
      id = await txn.insert('expense_categories', {
        'remote_id': remoteId,
        'name': trimmedName,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.expenseCategories,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'is_active': true,
          'created_at': now,
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();
    return ExpenseCategory(id: id, name: trimmedName, isActive: true);
  }

  @override
  Future<ExpenseCategory> updateExpenseCategory({
    required int id,
    required String name,
    required bool isActive,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'expense_categories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Kategori pengeluaran tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final trimmedName = name.trim();

    await db.transaction((txn) async {
      await txn.update(
        'expense_categories',
        {
          'name': trimmedName,
          'is_active': isActive ? 1 : 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.expenseCategories,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'is_active': isActive,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();
    return ExpenseCategory(id: id, name: trimmedName, isActive: isActive);
  }

  ExpenseItem _rowToExpenseItem(Map<String, Object?> row) {
    return ExpenseItem(
      id: row['id'] as int,
      categoryId: row['category_id'] as int,
      categoryName: (row['category_name'] as String?) ?? 'Operasional',
      title: (row['title'] as String?) ?? '',
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      expenseDate: DateTime.tryParse((row['expense_date'] as String?) ?? '')
              ?.toLocal() ??
          DateTime.now(),
      notes: row['notes'] as String?,
      receiptImageUrl: row['receipt_image_url'] as String?,
      localReceiptFileName: row['local_receipt_file_name'] as String?,
    );
  }

  @override
  Future<List<ExpenseItem>> getExpenses({
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _localDb.database;
    final whereClauses = <String>['e.deleted_at IS NULL'];
    final whereArgs = <Object?>[];

    if (categoryId != null) {
      whereClauses.add('e.category_id = ?');
      whereArgs.add(categoryId);
    }
    if (startDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      whereClauses.add('e.expense_date >= ?');
      whereArgs.add(FormatRupiah.formatApiDate(start));
    }
    if (endDate != null) {
      final end = DateTime(endDate.year, endDate.month, endDate.day);
      whereClauses.add('e.expense_date <= ?');
      whereArgs.add('${FormatRupiah.formatApiDate(end)}T23:59:59.999Z');
    }

    final rows = await db.rawQuery('''
      SELECT e.*, ec.name AS category_name
      FROM expenses e
      LEFT JOIN expense_categories ec ON ec.id = e.category_id
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY e.expense_date DESC, e.id DESC
    ''', whereArgs);

    return rows.map(_rowToExpenseItem).toList();
  }

  @override
  Future<ExpenseItem> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    final db = await _localDb.database;
    final catRows = await db.query(
      'expense_categories',
      where: 'id = ?',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (catRows.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kategori pengeluaran tidak ditemukan.',
      );
    }

    final savedReceiptPath = receiptImage != null
        ? await _fileStorage.saveBytes(
            folder: 'expense_receipts',
            fileName: receiptImage.fileName,
            bytes: receiptImage.bytes,
          )
        : null;

    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = _localDb.generateRemoteId();
    final trimmedTitle = title.trim();
    final normalizedNotes =
        (notes == null || notes.trim().isEmpty) ? null : notes.trim();
    final expenseDateIso = DateTime(
      expenseDate.year,
      expenseDate.month,
      expenseDate.day,
      12,
    ).toUtc().toIso8601String();
    final catRemoteId = catRows.first['remote_id'] as String;
    final catName = catRows.first['name'] as String;
    final actor = await _sessionContext.getActiveActor();

    late int id;
    await db.transaction((txn) async {
      id = await txn.insert('expenses', {
        'remote_id': remoteId,
        'category_id': categoryId,
        'title': trimmedTitle,
        'amount': amount,
        'expense_date': expenseDateIso,
        'notes': normalizedNotes,
        'local_receipt_path': savedReceiptPath,
        'local_receipt_file_name': receiptImage?.fileName,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.expenses,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': catRemoteId,
          'title': trimmedTitle,
          'amount': amount,
          'expense_date': expenseDateIso,
          'notes': normalizedNotes,
          'local_receipt_file_name': receiptImage?.fileName,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create',
        module: 'expenses',
        description:
            'Mencatat pengeluaran $trimmedTitle (${FormatRupiah.format(amount)})',
      );
    });

    _syncService.scheduleBackgroundSync();

    return ExpenseItem(
      id: id,
      categoryId: categoryId,
      categoryName: catName,
      title: trimmedTitle,
      amount: amount,
      expenseDate: expenseDate,
      notes: normalizedNotes,
      localReceiptFileName: receiptImage?.fileName,
    );
  }

  @override
  Future<ExpenseItem> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    final db = await _localDb.database;
    final existing = await db.query(
      'expenses',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Pengeluaran tidak ditemukan.',
      );
    }

    final catRows = await db.query(
      'expense_categories',
      where: 'id = ?',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (catRows.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kategori pengeluaran tidak ditemukan.',
      );
    }

    final current = existing.first;
    final remoteId = current['remote_id'] as String;
    final savedReceiptPath = receiptImage != null
        ? await _fileStorage.saveBytes(
            folder: 'expense_receipts',
            fileName: receiptImage.fileName,
            bytes: receiptImage.bytes,
          )
        : current['local_receipt_path'] as String?;
    final receiptFileName =
        receiptImage?.fileName ?? current['local_receipt_file_name'] as String?;

    final now = DateTime.now().toUtc().toIso8601String();
    final trimmedTitle = title.trim();
    final normalizedNotes =
        (notes == null || notes.trim().isEmpty) ? null : notes.trim();
    final expenseDateIso = DateTime(
      expenseDate.year,
      expenseDate.month,
      expenseDate.day,
      12,
    ).toUtc().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'expenses',
        {
          'category_id': categoryId,
          'title': trimmedTitle,
          'amount': amount,
          'expense_date': expenseDateIso,
          'notes': normalizedNotes,
          'local_receipt_path': savedReceiptPath,
          'local_receipt_file_name': receiptFileName,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.expenses,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': catRows.first['remote_id'],
          'title': trimmedTitle,
          'amount': amount,
          'expense_date': expenseDateIso,
          'notes': normalizedNotes,
          'receipt_image_url': current['receipt_image_url'],
          'local_receipt_file_name': receiptFileName,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();

    return ExpenseItem(
      id: id,
      categoryId: categoryId,
      categoryName: catRows.first['name'] as String,
      title: trimmedTitle,
      amount: amount,
      expenseDate: expenseDate,
      notes: normalizedNotes,
      receiptImageUrl: current['receipt_image_url'] as String?,
      localReceiptFileName: receiptFileName,
    );
  }

  @override
  Future<void> deleteExpense(int id) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'expenses',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'expenses',
        {
          'deleted_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.expenses,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'title': current['title'],
          'amount': current['amount'],
          'expense_date': current['expense_date'],
          'deleted_at': now,
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();
  }

  @override
  Future<FinancialReport> getFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _localDb.database;
    final startLocal = DateTime(startDate.year, startDate.month, startDate.day);
    final endLocal =
        DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

    final paidTxRows = await db.query(
      'transactions',
      where: "status = 'paid' AND created_at >= ? AND created_at <= ?",
      whereArgs: [
        startLocal.toUtc().toIso8601String(),
        endLocal.toUtc().toIso8601String(),
      ],
      orderBy: 'created_at ASC',
    );

    final expenses = await getExpenses(startDate: startLocal, endDate: endLocal);
    final totalExpenses = expenses.fold<double>(0, (sum, e) => sum + e.amount);

    var paidRevenue = 0.0;
    var totalHpp = 0.0;
    var cashTotal = 0.0;
    var cashCount = 0;
    var qrisTotal = 0.0;
    var qrisCount = 0;

    final dailyTotals = <String, ({double revenue, int count})>{};

    for (final row in paidTxRows) {
      final total = (row['total_amount'] as num?)?.toDouble() ?? 0.0;
      final hpp = (row['total_hpp'] as num?)?.toDouble() ?? 0.0;
      final method = (row['payment_method'] as String?) ?? 'cash';
      final createdAt =
          DateTime.tryParse((row['created_at'] as String?) ?? '')?.toLocal() ??
              startLocal;
      final dayKey = FormatRupiah.formatApiDate(createdAt);

      paidRevenue += total;
      totalHpp += hpp;
      if (method == 'qris') {
        qrisTotal += total;
        qrisCount++;
      } else {
        cashTotal += total;
        cashCount++;
      }

      final prev = dailyTotals[dayKey];
      dailyTotals[dayKey] = (
        revenue: (prev?.revenue ?? 0) + total,
        count: (prev?.count ?? 0) + 1,
      );
    }

    final totalDays =
        endLocal.difference(startLocal).inDays.clamp(0, 30) + 1;
    final dayLabelFormatter = totalDays <= 7
        ? DateFormat('E', 'id_ID')
        : DateFormat('dd/MM');

    final chartPoints = <SalesChartPoint>[];
    for (var i = 0; i < totalDays; i++) {
      final day = startLocal.add(Duration(days: i));
      final key = FormatRupiah.formatApiDate(day);
      final agg = dailyTotals[key];
      chartPoints.add(
        SalesChartPoint(
          label: dayLabelFormatter.format(day),
          revenue: agg?.revenue ?? 0,
          transactionsCount: agg?.count ?? 0,
        ),
      );
    }

    return FinancialReport(
      startDate: startLocal,
      endDate: endLocal,
      paidRevenue: paidRevenue,
      totalHpp: totalHpp,
      totalExpenses: totalExpenses,
      totalTransactions: paidTxRows.length,
      cashTotal: cashTotal,
      cashCount: cashCount,
      qrisTotal: qrisTotal,
      qrisCount: qrisCount,
      salesChart: chartPoints,
    );
  }

  @override
  Future<Uint8List> exportFinancialReportCsv({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final report = await getFinancialReport(
      startDate: startDate,
      endDate: endDate,
    );
    final csv = StringBuffer()
      ..writeln('Metrik,Nilai')
      ..writeln(
        'Periode,"${FormatRupiah.formatApiDate(startDate)} s/d ${FormatRupiah.formatApiDate(endDate)}"',
      )
      ..writeln('Pendapatan Lunas,${report.paidRevenue.round()}')
      ..writeln('Total Transaksi Lunas,${report.totalTransactions}')
      ..writeln('HPP,${report.totalHpp.round()}')
      ..writeln('Laba Kotor,${report.grossProfit.round()}')
      ..writeln('Pengeluaran Operasional,${report.totalExpenses.round()}')
      ..writeln('Laba Bersih,${report.netProfit.round()}')
      ..writeln('Tunai (${report.cashCount}x),${report.cashTotal.round()}')
      ..writeln('QRIS (${report.qrisCount}x),${report.qrisTotal.round()}');
    return Uint8List.fromList(utf8.encode(csv.toString()));
  }

  @override
  Future<Uint8List> exportFinancialReportPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final report = await getFinancialReport(
      startDate: startDate,
      endDate: endDate,
    );
    final db = await _localDb.database;
    final settingsRows = await db.query('shop_settings', where: 'id = 1');
    final shopName = settingsRows.isNotEmpty
        ? (settingsRows.first['shop_name'] as String?) ?? 'LIMA'
        : 'LIMA';

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '$shopName - Laporan Keuangan',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Periode: ${FormatRupiah.formatApiDate(startDate)} s/d ${FormatRupiah.formatApiDate(endDate)}',
                style: const pw.TextStyle(fontSize: 12),
              ),
              pw.Divider(height: 24),
              pw.TableHelper.fromTextArray(
                headers: const ['Metrik', 'Nilai'],
                data: [
                  ['Pendapatan Lunas', FormatRupiah.format(report.paidRevenue)],
                  ['Total Transaksi Lunas', '${report.totalTransactions} transaksi'],
                  ['Harga Pokok Penjualan (HPP)', FormatRupiah.format(report.totalHpp)],
                  ['Laba Kotor', FormatRupiah.format(report.grossProfit)],
                  ['Pengeluaran Operasional', FormatRupiah.format(report.totalExpenses)],
                  ['Laba Bersih', FormatRupiah.format(report.netProfit)],
                  [
                    'Pembayaran Tunai (${report.cashCount}x)',
                    FormatRupiah.format(report.cashTotal),
                  ],
                  [
                    'Pembayaran QRIS (${report.qrisCount}x)',
                    FormatRupiah.format(report.qrisTotal),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
    return doc.save();
  }
}

/// Repository Dashboard Owner dengan agregasi SQLite real-time.
class HybridOwnerDashboardRepository implements OwnerDashboardRepository {
  const HybridOwnerDashboardRepository({required this._localDb});

  final LocalDatabase _localDb;

  @override
  Future<OwnerDashboardSummary> getOwnerDashboard() async {
    final db = await _localDb.database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    final todayTxAgg = await db.rawQuery('''
      SELECT COUNT(*) AS tx_count,
             COALESCE(SUM(total_amount), 0) AS revenue,
             COALESCE(SUM(total_hpp), 0) AS hpp
      FROM transactions
      WHERE status = 'paid' AND created_at >= ? AND created_at <= ?
    ''', [
      todayStart.toUtc().toIso8601String(),
      todayEnd.toUtc().toIso8601String(),
    ]);

    final todayRevenue =
        (todayTxAgg.first['revenue'] as num?)?.toDouble() ?? 0.0;
    final todayHpp = (todayTxAgg.first['hpp'] as num?)?.toDouble() ?? 0.0;
    final todayTxCount = (todayTxAgg.first['tx_count'] as int?) ?? 0;

    final todayExpAgg = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total_exp
      FROM expenses
      WHERE deleted_at IS NULL AND expense_date >= ? AND expense_date <= ?
    ''', [
      FormatRupiah.formatApiDate(todayStart),
      '${FormatRupiah.formatApiDate(todayEnd)}T23:59:59.999Z',
    ]);
    final todayExpenses =
        (todayExpAgg.first['total_exp'] as num?)?.toDouble() ?? 0.0;

    final estimatedNetProfit = todayRevenue - todayHpp - todayExpenses;

    final activeProductsAgg = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM products WHERE is_active = 1 AND deleted_at IS NULL',
    );
    final activeProductsCount = (activeProductsAgg.first['cnt'] as int?) ?? 0;

    final unreadNotifAgg = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM notifications WHERE is_read = 0',
    );
    final unreadNotificationsCount = (unreadNotifAgg.first['cnt'] as int?) ?? 0;

    final lowStockRows = await db.query(
      'ingredients',
      where: 'deleted_at IS NULL AND current_stock <= min_stock',
      orderBy: 'current_stock ASC',
    );
    final lowStockItems = lowStockRows.map((row) {
      return LowStockAlertItem(
        ingredientId: row['id'] as int,
        name: (row['name'] as String?) ?? '',
        currentStock: (row['current_stock'] as num?)?.toDouble() ?? 0,
        minStock: (row['min_stock'] as num?)?.toDouble() ?? 0,
        unit: (row['unit'] as String?) ?? 'gram',
      );
    }).toList();

    // Grafik penjualan 7 hari terakhir.
    final sevenDaysStart = todayStart.subtract(const Duration(days: 6));
    final weekTxRows = await db.query(
      'transactions',
      columns: ['total_amount', 'created_at'],
      where: "status = 'paid' AND created_at >= ?",
      whereArgs: [sevenDaysStart.toUtc().toIso8601String()],
    );

    final dailyMap = <String, ({double revenue, int count})>{};
    for (final row in weekTxRows) {
      final dt =
          DateTime.tryParse((row['created_at'] as String?) ?? '')?.toLocal() ??
              todayStart;
      final key = FormatRupiah.formatApiDate(dt);
      final prev = dailyMap[key];
      dailyMap[key] = (
        revenue: (prev?.revenue ?? 0) +
            ((row['total_amount'] as num?)?.toDouble() ?? 0),
        count: (prev?.count ?? 0) + 1,
      );
    }

    final dayFmt = DateFormat('E', 'id_ID');
    final salesChart = <SalesChartPoint>[];
    for (var i = 0; i < 7; i++) {
      final day = sevenDaysStart.add(Duration(days: i));
      final agg = dailyMap[FormatRupiah.formatApiDate(day)];
      salesChart.add(
        SalesChartPoint(
          label: dayFmt.format(day),
          revenue: agg?.revenue ?? 0,
          transactionsCount: agg?.count ?? 0,
        ),
      );
    }

    // Produk terlaris (30 hari terakhir).
    final thirtyDaysAgo =
        todayStart.subtract(const Duration(days: 29)).toUtc().toIso8601String();
    final topRows = await db.rawQuery('''
      SELECT ti.product_id,
             ti.product_name,
             SUM(ti.quantity) AS qty_sold,
             SUM(ti.subtotal) AS revenue
      FROM transaction_items ti
      INNER JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.status = 'paid' AND t.created_at >= ?
      GROUP BY ti.product_id, ti.product_name
      ORDER BY qty_sold DESC, revenue DESC
      LIMIT 5
    ''', [thirtyDaysAgo]);

    final topProducts = topRows.map((row) {
      return TopProductItem(
        productId: (row['product_id'] as int?) ?? 0,
        name: (row['product_name'] as String?) ?? '',
        quantitySold: (row['qty_sold'] as num?)?.toInt() ?? 0,
        revenue: (row['revenue'] as num?)?.toDouble() ?? 0,
      );
    }).toList();

    final recentRows = await db.query(
      'transactions',
      orderBy: 'created_at DESC, id DESC',
      limit: 5,
    );
    final recentTransactions = recentRows.map((row) {
      return RecentTransactionItem(
        id: row['id'] as int,
        invoiceNumber: (row['invoice_number'] as String?) ?? '',
        totalAmount: (row['total_amount'] as num?)?.toDouble() ?? 0,
        paymentMethod: (row['payment_method'] as String?) ?? 'cash',
        status: (row['status'] as String?) ?? 'paid',
        workerName: row['worker_name'] as String?,
        createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '')
                ?.toLocal() ??
            now,
      );
    }).toList();

    return OwnerDashboardSummary(
      todayRevenue: todayRevenue,
      todayTransactions: todayTxCount,
      estimatedNetProfit: estimatedNetProfit,
      todayExpenses: todayExpenses,
      activeProductsCount: activeProductsCount,
      unreadNotificationsCount: unreadNotificationsCount,
      lowStockItems: lowStockItems,
      salesChart: salesChart,
      topProducts: topProducts,
      recentTransactions: recentTransactions,
    );
  }
}

/// Repository Operasional (Pengaturan Kedai, Activity Log, Notifikasi)
/// berbasis SQLite + sinkronisasi Cloud Firestore.
class HybridOperationsRepository implements OperationsRepository {
  const HybridOperationsRepository({
    required this._localDb,
    required this._sessionContext,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalSessionContext _sessionContext;
  final FirestoreSyncService _syncService;

  @override
  Future<ShopSettings> getShopSettings() async {
    final db = await _localDb.database;
    final rows = await db.query('shop_settings', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      return const ShopSettings(
        shopName: 'LIMA',
        address: '',
        phone: '',
        receiptHeader: '',
        receiptFooter: '',
        taxEnabled: true,
        taxPercent: 10,
        discountEnabled: true,
        defaultDiscountPercent: 0,
      );
    }

    final row = rows.first;
    return ShopSettings(
      shopName: (row['shop_name'] as String?) ?? 'LIMA',
      address: (row['address'] as String?) ?? '',
      phone: (row['phone'] as String?) ?? '',
      receiptHeader: (row['receipt_header'] as String?) ?? '',
      receiptFooter: (row['receipt_footer'] as String?) ?? '',
      taxEnabled: ((row['tax_enabled'] as int?) ?? 1) == 1,
      taxPercent: (row['tax_percent'] as num?)?.toDouble() ?? 10,
      discountEnabled: ((row['discount_enabled'] as int?) ?? 1) == 1,
      defaultDiscountPercent:
          (row['default_discount_percent'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<ShopSettings> updateShopSettings(ShopSettings settings) async {
    final db = await _localDb.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.insert(
        'shop_settings',
        {
          'id': 1,
          'remote_id': FirestoreCollections.defaultShopSettingsDocId,
          'shop_name': settings.shopName.trim(),
          'address': settings.address.trim(),
          'phone': settings.phone.trim(),
          'receipt_header': settings.receiptHeader.trim(),
          'receipt_footer': settings.receiptFooter.trim(),
          'tax_enabled': settings.taxEnabled ? 1 : 0,
          'tax_percent': settings.taxPercent,
          'discount_enabled': settings.discountEnabled ? 1 : 0,
          'default_discount_percent': settings.defaultDiscountPercent,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.shopSettings,
        localId: 1,
        remoteId: FirestoreCollections.defaultShopSettingsDocId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': FirestoreCollections.defaultShopSettingsDocId,
          'shop_name': settings.shopName.trim(),
          'address': settings.address.trim(),
          'phone': settings.phone.trim(),
          'receipt_header': settings.receiptHeader.trim(),
          'receipt_footer': settings.receiptFooter.trim(),
          'tax_enabled': settings.taxEnabled,
          'tax_percent': settings.taxPercent,
          'discount_enabled': settings.discountEnabled,
          'default_discount_percent': settings.defaultDiscountPercent,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update_settings',
        module: 'settings',
        description: 'Memperbarui pengaturan kedai (${settings.shopName.trim()})',
      );
    });

    _syncService.scheduleBackgroundSync();
    return settings;
  }

  @override
  Future<List<ActivityLogItem>> getActivityLogs({String? module}) async {
    final db = await _localDb.database;
    final hasFilter = module != null && module.isNotEmpty && module != 'all';
    final rows = await db.query(
      'activity_logs',
      where: hasFilter ? 'module = ?' : null,
      whereArgs: hasFilter ? [module] : null,
      orderBy: 'created_at DESC, id DESC',
      limit: 200,
    );
    return rows.map((row) {
      return ActivityLogItem(
        id: row['id'] as int,
        actorName: (row['actor_name'] as String?) ?? 'Sistem',
        actorRole: (row['actor_role'] as String?) ?? 'owner',
        action: (row['action'] as String?) ?? '',
        module: (row['module'] as String?) ?? 'system',
        description: (row['description'] as String?) ?? '',
        createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '')
                ?.toLocal() ??
            DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<List<AppNotificationItem>> getNotifications() async {
    final db = await _localDb.database;
    final rows = await db.query(
      'notifications',
      orderBy: 'created_at DESC, id DESC',
      limit: 100,
    );
    return rows.map((row) {
      return AppNotificationItem(
        id: row['id'] as int,
        title: (row['title'] as String?) ?? '',
        body: (row['body'] as String?) ?? '',
        type: (row['type'] as String?) ?? 'info',
        isRead: ((row['is_read'] as int?) ?? 0) == 1,
        createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '')
                ?.toLocal() ??
            DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<void> markNotificationRead(int id) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'notifications',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'notifications',
        {
          'is_read': 1,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.notifications,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'title': current['title'],
          'body': current['body'],
          'type': current['type'],
          'is_read': true,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();
  }

  @override
  Future<void> markAllNotificationsRead() async {
    final db = await _localDb.database;
    final unread = await db.query('notifications', where: 'is_read = 0');
    if (unread.isEmpty) return;

    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'notifications',
        {
          'is_read': 1,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'is_read = 0',
      );
      for (final row in unread) {
        final remoteId = row['remote_id'] as String;
        await _localDb.enqueueSync(
          txn,
          entityType: FirestoreCollections.notifications,
          localId: row['id'] as int,
          remoteId: remoteId,
          operation: SyncOperation.upsert,
          payload: {
            'remote_id': remoteId,
            'title': row['title'],
            'body': row['body'],
            'type': row['type'],
            'is_read': true,
            'created_at': row['created_at'],
            'updated_at': now,
          },
        );
      }
    });

    _syncService.scheduleBackgroundSync();
  }
}

final hybridFinanceRepositoryProvider = Provider<FinanceRepository>((ref) {
  return HybridFinanceRepository(
    localDb: ref.watch(localDatabaseProvider),
    fileStorage: ref.watch(localFileStorageProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});

final hybridOwnerDashboardRepositoryProvider =
    Provider<OwnerDashboardRepository>((ref) {
  return HybridOwnerDashboardRepository(
    localDb: ref.watch(localDatabaseProvider),
  );
});

final hybridOperationsRepositoryProvider =
    Provider<OperationsRepository>((ref) {
  return HybridOperationsRepository(
    localDb: ref.watch(localDatabaseProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});
