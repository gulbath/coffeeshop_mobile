import '../../../owner/catalog/domain/entities/product.dart';

enum PaymentMethod {
  cash,
  qris;

  String get value => switch (this) {
        PaymentMethod.cash => 'cash',
        PaymentMethod.qris => 'qris',
      };

  String get label => switch (this) {
        PaymentMethod.cash => 'Tunai',
        PaymentMethod.qris => 'QRIS',
      };

  static PaymentMethod parse(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'qris' => PaymentMethod.qris,
      _ => PaymentMethod.cash,
    };
  }
}

enum TransactionStatus {
  pending,
  paid,
  expired,
  failed,
  cancelled;

  String get value => switch (this) {
        TransactionStatus.pending => 'pending',
        TransactionStatus.paid => 'paid',
        TransactionStatus.expired => 'expired',
        TransactionStatus.failed => 'failed',
        TransactionStatus.cancelled => 'cancelled',
      };

  String get label => switch (this) {
        TransactionStatus.pending => 'Pending',
        TransactionStatus.paid => 'Lunas',
        TransactionStatus.expired => 'Kedaluwarsa',
        TransactionStatus.failed => 'Gagal',
        TransactionStatus.cancelled => 'Dibatalkan',
      };

  bool get isFailedGroup =>
      this == TransactionStatus.expired ||
      this == TransactionStatus.failed ||
      this == TransactionStatus.cancelled;

  bool get isTerminal => this != TransactionStatus.pending;

  static TransactionStatus parse(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'paid' || 'settlement' || 'success' => TransactionStatus.paid,
      'expired' || 'expire' => TransactionStatus.expired,
      'failed' || 'deny' => TransactionStatus.failed,
      'cancelled' || 'canceled' || 'cancel' => TransactionStatus.cancelled,
      _ => TransactionStatus.pending,
    };
  }
}

class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
  });

  final Product product;
  final int quantity;

  double get lineSubtotal => product.price * quantity;

  CartItem copyWith({Product? product, int? quantity}) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}

class TransactionItemSnapshot {
  const TransactionItemSnapshot({
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  final int productId;
  final String productName;
  final double unitPrice;
  final int quantity;
  final double subtotal;
}

class PosTransaction {
  const PosTransaction({
    required this.id,
    required this.invoiceNumber,
    required this.status,
    required this.paymentMethod,
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.totalAmount,
    required this.createdAt,
    required this.items,
    this.amountReceived,
    this.changeAmount,
    this.workerName,
    this.qrisPayload,
    this.qrisImageUrl,
    this.qrisExpiresAt,
  });

  final int id;
  final String invoiceNumber;
  final TransactionStatus status;
  final PaymentMethod paymentMethod;
  final double subtotal;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final double? amountReceived;
  final double? changeAmount;
  final String? workerName;
  final DateTime createdAt;
  final List<TransactionItemSnapshot> items;
  final String? qrisPayload;
  final String? qrisImageUrl;
  final DateTime? qrisExpiresAt;

  PosTransaction copyWith({
    TransactionStatus? status,
    DateTime? qrisExpiresAt,
  }) {
    return PosTransaction(
      id: id,
      invoiceNumber: invoiceNumber,
      status: status ?? this.status,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      discountAmount: discountAmount,
      taxAmount: taxAmount,
      totalAmount: totalAmount,
      amountReceived: amountReceived,
      changeAmount: changeAmount,
      workerName: workerName,
      createdAt: createdAt,
      items: items,
      qrisPayload: qrisPayload,
      qrisImageUrl: qrisImageUrl,
      qrisExpiresAt: qrisExpiresAt ?? this.qrisExpiresAt,
    );
  }
}

class PaymentStatusSnapshot {
  const PaymentStatusSnapshot({
    required this.transactionId,
    required this.invoiceNumber,
    required this.status,
    this.paidAt,
    this.expiresAt,
    this.message,
  });

  final int transactionId;
  final String invoiceNumber;
  final TransactionStatus status;
  final DateTime? paidAt;
  final DateTime? expiresAt;
  final String? message;
}

class DigitalReceipt {
  const DigitalReceipt({
    required this.transactionId,
    required this.invoiceNumber,
    required this.shopName,
    required this.shopAddress,
    required this.shopPhone,
    required this.receiptHeader,
    required this.receiptFooter,
    required this.workerName,
    required this.createdAt,
    required this.paymentMethod,
    required this.status,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.totalAmount,
    this.amountReceived,
    this.changeAmount,
  });

  final int transactionId;
  final String invoiceNumber;
  final String shopName;
  final String shopAddress;
  final String shopPhone;
  final String receiptHeader;
  final String receiptFooter;
  final String workerName;
  final DateTime createdAt;
  final PaymentMethod paymentMethod;
  final TransactionStatus status;
  final List<TransactionItemSnapshot> items;
  final double subtotal;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final double? amountReceived;
  final double? changeAmount;
}

class WorkerDashboardSummary {
  const WorkerDashboardSummary({
    required this.todayTransactionsCount,
    required this.todaySalesTotal,
    this.pendingQrisCount = 0,
    this.recentTransactions = const [],
  });

  final int todayTransactionsCount;
  final double todaySalesTotal;
  final int pendingQrisCount;
  final List<PosTransaction> recentTransactions;
}
