import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pos/domain/entities/pos_entities.dart';
import '../../features/pos/domain/repositories/pos_repository.dart';
import '../errors/api_exception.dart';
import 'mock_owner_store.dart';

/// In-memory POS & Transaction mock store untuk mode debug (`USE_MOCK_API=true`).
class MockPosStore {
  MockPosStore(
    this._ownerStore, {
    this.simulatedDelay = const Duration(milliseconds: 180),
  }) {
    final now = DateTime.now();
    _transactions = [
      PosTransaction(
        id: 201,
        invoiceNumber: 'INV-20261218-0042',
        status: TransactionStatus.paid,
        paymentMethod: PaymentMethod.qris,
        subtotal: 76000,
        discountAmount: 0,
        taxAmount: 7600,
        totalAmount: 83600,
        workerName: 'Andi Kasir',
        createdAt: now.subtract(const Duration(minutes: 15)),
        items: const [
          TransactionItemSnapshot(
            productId: 1,
            productName: 'Es Kopi Susu Gula Aren',
            unitPrice: 24000,
            quantity: 2,
            subtotal: 48000,
          ),
          TransactionItemSnapshot(
            productId: 4,
            productName: 'Matcha Latte',
            unitPrice: 28000,
            quantity: 1,
            subtotal: 28000,
          ),
        ],
      ),
      PosTransaction(
        id: 200,
        invoiceNumber: 'INV-20261218-0041',
        status: TransactionStatus.paid,
        paymentMethod: PaymentMethod.cash,
        subtotal: 42000,
        discountAmount: 0,
        taxAmount: 4200,
        totalAmount: 46200,
        amountReceived: 50000,
        changeAmount: 3800,
        workerName: 'Andi Kasir',
        createdAt: now.subtract(const Duration(hours: 1)),
        items: const [
          TransactionItemSnapshot(
            productId: 1,
            productName: 'Es Kopi Susu Gula Aren',
            unitPrice: 24000,
            quantity: 1,
            subtotal: 24000,
          ),
          TransactionItemSnapshot(
            productId: 2,
            productName: 'Iced Americano',
            unitPrice: 18000,
            quantity: 1,
            subtotal: 18000,
          ),
        ],
      ),
      PosTransaction(
        id: 199,
        invoiceNumber: 'INV-20261217-0088',
        status: TransactionStatus.cancelled,
        paymentMethod: PaymentMethod.qris,
        subtotal: 28000,
        discountAmount: 0,
        taxAmount: 2800,
        totalAmount: 30800,
        workerName: 'Budi Santoso',
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        items: const [
          TransactionItemSnapshot(
            productId: 4,
            productName: 'Matcha Latte',
            unitPrice: 28000,
            quantity: 1,
            subtotal: 28000,
          ),
        ],
      ),
    ];
  }

  final MockOwnerStore _ownerStore;
  final Duration simulatedDelay;
  late List<PosTransaction> _transactions;
  int _nextId = 202;
  int _invoiceSeq = 43;

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  /// Khusus simulasi debug pada layar QRIS saat mode mock aktif.
  void simulateQrisStatus(int transactionId, TransactionStatus target) {
    final idx = _transactions.indexWhere((t) => t.id == transactionId);
    if (idx != -1 && _transactions[idx].status == TransactionStatus.pending) {
      _transactions[idx] = _transactions[idx].copyWith(status: target);
    }
  }

  Future<WorkerDashboardSummary> getWorkerDashboard() async {
    await _delay();
    final now = DateTime.now();
    final todayTxs = _transactions
        .where(
          (t) =>
              t.createdAt.year == now.year &&
              t.createdAt.month == now.month &&
              t.createdAt.day == now.day,
        )
        .toList();
    final paidToday = todayTxs.where((t) => t.status == TransactionStatus.paid);
    return WorkerDashboardSummary(
      todayTransactionsCount: paidToday.length,
      todaySalesTotal: paidToday.fold<double>(0, (s, t) => s + t.totalAmount),
      pendingQrisCount:
          todayTxs.where((t) => t.status == TransactionStatus.pending).length,
      recentTransactions: _transactions.take(5).toList(),
    );
  }

  Future<PosTransaction> createTransaction({
    required List<({int productId, int quantity})> items,
    required PaymentMethod paymentMethod,
    double? amountReceived,
    double? discountPercent,
    String workerName = 'Kasir',
  }) async {
    await _delay();
    if (items.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Keranjang belanja tidak boleh kosong.',
      );
    }

    final products = await _ownerStore.getProducts();
    final settings = await _ownerStore.getShopSettings();

    final snapshots = <TransactionItemSnapshot>[];
    double subtotal = 0;

    for (final entry in items) {
      final product =
          products.where((p) => p.id == entry.productId).firstOrNull;
      if (product == null || !product.isActive || !product.isAvailable) {
        throw ApiException(
          statusCode: 422,
          message:
              'Produk ${product?.name ?? '#${entry.productId}'} sedang tidak tersedia.',
        );
      }
      final line = product.price * entry.quantity;
      subtotal += line;
      snapshots.add(
        TransactionItemSnapshot(
          productId: product.id,
          productName: product.name,
          unitPrice: product.price,
          quantity: entry.quantity,
          subtotal: line,
        ),
      );
    }

    final appliedDiscountPct =
        settings.discountEnabled ? (discountPercent ?? 0).clamp(0, 100) : 0;
    final discountAmount = (subtotal * appliedDiscountPct / 100).roundToDouble();
    final afterDiscount = subtotal - discountAmount;
    final taxAmount = settings.taxEnabled
        ? (afterDiscount * settings.taxPercent / 100).roundToDouble()
        : 0.0;
    final total = afterDiscount + taxAmount;

    if (paymentMethod == PaymentMethod.cash) {
      final received = amountReceived ?? 0;
      if (received < total) {
        throw const ApiException(
          statusCode: 422,
          message: 'Nominal uang tunai kurang dari total tagihan.',
        );
      }
    }

    final now = DateTime.now();
    final id = _nextId++;
    final seq = (_invoiceSeq++).toString().padLeft(4, '0');
    final dateStamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final invoice = 'INV-$dateStamp-$seq';

    final tx = PosTransaction(
      id: id,
      invoiceNumber: invoice,
      status: paymentMethod == PaymentMethod.cash
          ? TransactionStatus.paid
          : TransactionStatus.pending,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      discountAmount: discountAmount,
      taxAmount: taxAmount,
      totalAmount: total,
      amountReceived:
          paymentMethod == PaymentMethod.cash ? amountReceived : null,
      changeAmount: paymentMethod == PaymentMethod.cash
          ? (amountReceived! - total)
          : null,
      workerName: workerName,
      createdAt: now,
      items: snapshots,
      qrisPayload: paymentMethod == PaymentMethod.qris
          ? '00020101021226580014ID.LIMA.QRIS0118${invoice}5406${total.round()}5802ID5904LIMA6007JAKARTA6304ABCD'
          : null,
      qrisExpiresAt: paymentMethod == PaymentMethod.qris
          ? now.add(const Duration(minutes: 5))
          : null,
    );

    _transactions = [tx, ..._transactions];
    return tx;
  }

  Future<PaymentStatusSnapshot> checkPaymentStatus(int transactionId) async {
    await _delay();
    final idx = _transactions.indexWhere((t) => t.id == transactionId);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }
    var tx = _transactions[idx];
    if (tx.status == TransactionStatus.pending &&
        tx.qrisExpiresAt != null &&
        DateTime.now().isAfter(tx.qrisExpiresAt!)) {
      tx = tx.copyWith(status: TransactionStatus.expired);
      _transactions[idx] = tx;
    }

    return PaymentStatusSnapshot(
      transactionId: tx.id,
      invoiceNumber: tx.invoiceNumber,
      status: tx.status,
      paidAt: tx.status == TransactionStatus.paid ? DateTime.now() : null,
      expiresAt: tx.qrisExpiresAt,
    );
  }

  Future<PosTransaction> cancelTransaction(int transactionId) async {
    await _delay();
    final idx = _transactions.indexWhere((t) => t.id == transactionId);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }
    final current = _transactions[idx];
    if (current.status != TransactionStatus.pending) {
      throw const ApiException(
        statusCode: 422,
        message: 'Hanya transaksi berstatus pending yang dapat dibatalkan.',
      );
    }
    final cancelled = current.copyWith(status: TransactionStatus.cancelled);
    _transactions[idx] = cancelled;
    return cancelled;
  }

  Future<List<PosTransaction>> getTransactions({
    String? search,
    String? status,
  }) async {
    await _delay();
    final q = search?.trim().toLowerCase() ?? '';
    return _transactions.where((t) {
      if (status != null && status.isNotEmpty && status != 'all') {
        if (status == 'failed') {
          if (!t.status.isFailedGroup) return false;
        } else if (t.status.value != status) {
          return false;
        }
      }
      if (q.isEmpty) return true;
      return t.invoiceNumber.toLowerCase().contains(q) ||
          (t.workerName?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<PosTransaction> getTransactionDetail(int transactionId) async {
    await _delay();
    final tx = _transactions.where((t) => t.id == transactionId).firstOrNull;
    if (tx == null) {
      throw const ApiException(
        statusCode: 404,
        message: 'Transaksi tidak ditemukan.',
      );
    }
    return tx;
  }

  Future<DigitalReceipt> getTransactionReceipt(int transactionId) async {
    await _delay();
    final tx = await getTransactionDetail(transactionId);
    final settings = await _ownerStore.getShopSettings();
    return DigitalReceipt(
      transactionId: tx.id,
      invoiceNumber: tx.invoiceNumber,
      shopName: settings.shopName,
      shopAddress: settings.address,
      shopPhone: settings.phone,
      receiptHeader: settings.receiptHeader,
      receiptFooter: settings.receiptFooter,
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

final mockPosStoreProvider = Provider<MockPosStore>((ref) {
  return MockPosStore(ref.watch(mockOwnerStoreProvider));
});

class MockPosRepository implements PosRepository {
  const MockPosRepository(this._store);
  final MockPosStore _store;

  @override
  Future<WorkerDashboardSummary> getWorkerDashboard() =>
      _store.getWorkerDashboard();

  @override
  Future<PosTransaction> createTransaction({
    required List<({int productId, int quantity})> items,
    required PaymentMethod paymentMethod,
    double? amountReceived,
    double? discountPercent,
  }) =>
      _store.createTransaction(
        items: items,
        paymentMethod: paymentMethod,
        amountReceived: amountReceived,
        discountPercent: discountPercent,
      );

  @override
  Future<PaymentStatusSnapshot> checkPaymentStatus(int transactionId) =>
      _store.checkPaymentStatus(transactionId);

  @override
  Future<PosTransaction> cancelTransaction(int transactionId) =>
      _store.cancelTransaction(transactionId);

  @override
  Future<List<PosTransaction>> getTransactions({
    String? search,
    String? status,
  }) =>
      _store.getTransactions(search: search, status: status);

  @override
  Future<PosTransaction> getTransactionDetail(int transactionId) =>
      _store.getTransactionDetail(transactionId);

  @override
  Future<DigitalReceipt> getTransactionReceipt(int transactionId) =>
      _store.getTransactionReceipt(transactionId);
}
