import '../entities/pos_entities.dart';

abstract interface class PosRepository {
  Future<WorkerDashboardSummary> getWorkerDashboard();

  Future<PosTransaction> createTransaction({
    required List<({int productId, int quantity})> items,
    required PaymentMethod paymentMethod,
    double? amountReceived,
    double? discountPercent,
  });

  Future<PaymentStatusSnapshot> checkPaymentStatus(int transactionId);

  Future<PosTransaction> cancelTransaction(int transactionId);

  Future<List<PosTransaction>> getTransactions({
    String? search,
    String? status,
  });

  Future<PosTransaction> getTransactionDetail(int transactionId);

  Future<DigitalReceipt> getTransactionReceipt(int transactionId);
}
