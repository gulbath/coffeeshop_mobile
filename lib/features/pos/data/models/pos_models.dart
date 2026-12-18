import '../../../../core/utils/json_parsers.dart';
import '../../domain/entities/pos_entities.dart';

class PosTransactionModel extends PosTransaction {
  const PosTransactionModel({
    required super.id,
    required super.invoiceNumber,
    required super.status,
    required super.paymentMethod,
    required super.subtotal,
    required super.discountAmount,
    required super.taxAmount,
    required super.totalAmount,
    required super.createdAt,
    required super.items,
    super.amountReceived,
    super.changeAmount,
    super.workerName,
    super.qrisPayload,
    super.qrisImageUrl,
    super.qrisExpiresAt,
  });

  factory PosTransactionModel.fromJson(Map<String, dynamic> json) {
    final payment = json['payment'] is Map<String, dynamic>
        ? json['payment'] as Map<String, dynamic>
        : null;
    final worker = json['worker'] is Map<String, dynamic>
        ? json['worker'] as Map<String, dynamic>
        : (json['user'] is Map<String, dynamic>
            ? json['user'] as Map<String, dynamic>
            : null);

    final rawItems = json['items'] ?? json['transaction_items'];
    final items = rawItems is List
        ? rawItems.whereType<Map<String, dynamic>>().map((item) {
            final qty = JsonParsers.parseInt(item['quantity'], fallback: 1);
            final unitPrice = JsonParsers.parseDouble(
              item['unit_price'] ?? item['price'],
            );
            final sub = JsonParsers.parseDouble(
              item['subtotal'] ?? item['line_total'],
              fallback: unitPrice * qty,
            );
            return TransactionItemSnapshot(
              productId: JsonParsers.parseInt(
                item['product_id'] ?? item['id'],
              ),
              productName:
                  (item['product_name'] ?? item['name'] ?? 'Item').toString(),
              unitPrice: unitPrice,
              quantity: qty,
              subtotal: sub,
            );
          }).toList()
        : const <TransactionItemSnapshot>[];

    return PosTransactionModel(
      id: JsonParsers.parseInt(json['id']),
      invoiceNumber:
          (json['invoice_number'] ?? json['invoice'] ?? '-').toString(),
      status: TransactionStatus.parse(
        (json['status'] ?? payment?['status'])?.toString(),
      ),
      paymentMethod: PaymentMethod.parse(
        (json['payment_method'] ?? payment?['method'])?.toString(),
      ),
      subtotal: JsonParsers.parseDouble(json['subtotal']),
      discountAmount: JsonParsers.parseDouble(
        json['discount_amount'] ?? json['discount'],
      ),
      taxAmount: JsonParsers.parseDouble(json['tax_amount'] ?? json['tax']),
      totalAmount: JsonParsers.parseDouble(
        json['total_amount'] ?? json['total'],
      ),
      amountReceived: json['amount_received'] == null &&
              json['cash_received'] == null
          ? null
          : JsonParsers.parseDouble(
              json['amount_received'] ?? json['cash_received'],
            ),
      changeAmount: json['change_amount'] == null && json['change'] == null
          ? null
          : JsonParsers.parseDouble(json['change_amount'] ?? json['change']),
      workerName: JsonParsers.parseNullableString(
        json['worker_name'] ?? worker?['name'],
      ),
      createdAt:
          JsonParsers.parseDateTime(json['created_at']) ?? DateTime.now(),
      items: items,
      qrisPayload: JsonParsers.parseNullableString(
        json['qris_payload'] ??
            json['qr_string'] ??
            payment?['qr_string'] ??
            payment?['qris_payload'],
      ),
      qrisImageUrl: JsonParsers.parseNullableString(
        json['qris_image_url'] ?? json['qr_url'] ?? payment?['qr_url'],
      ),
      qrisExpiresAt: JsonParsers.parseDateTime(
        json['qris_expires_at'] ??
            json['expires_at'] ??
            payment?['expires_at'],
      ),
    );
  }
}

class PaymentStatusSnapshotModel extends PaymentStatusSnapshot {
  const PaymentStatusSnapshotModel({
    required super.transactionId,
    required super.invoiceNumber,
    required super.status,
    super.paidAt,
    super.expiresAt,
    super.message,
  });

  factory PaymentStatusSnapshotModel.fromJson(
    Map<String, dynamic> json, {
    required int fallbackTransactionId,
  }) {
    return PaymentStatusSnapshotModel(
      transactionId: JsonParsers.parseInt(
        json['transaction_id'] ?? json['id'],
        fallback: fallbackTransactionId,
      ),
      invoiceNumber: (json['invoice_number'] ?? '-').toString(),
      status: TransactionStatus.parse(
        (json['status'] ?? json['payment_status'])?.toString(),
      ),
      paidAt: JsonParsers.parseDateTime(json['paid_at']),
      expiresAt: JsonParsers.parseDateTime(json['expires_at']),
      message: JsonParsers.parseNullableString(json['message']),
    );
  }
}

class DigitalReceiptModel extends DigitalReceipt {
  const DigitalReceiptModel({
    required super.transactionId,
    required super.invoiceNumber,
    required super.shopName,
    required super.shopAddress,
    required super.shopPhone,
    required super.receiptHeader,
    required super.receiptFooter,
    required super.workerName,
    required super.createdAt,
    required super.paymentMethod,
    required super.status,
    required super.items,
    required super.subtotal,
    required super.discountAmount,
    required super.taxAmount,
    required super.totalAmount,
    super.amountReceived,
    super.changeAmount,
  });

  factory DigitalReceiptModel.fromJson(Map<String, dynamic> json) {
    final shop = json['shop'] is Map<String, dynamic>
        ? json['shop'] as Map<String, dynamic>
        : json;
    final tx = json['transaction'] is Map<String, dynamic>
        ? PosTransactionModel.fromJson(
            json['transaction'] as Map<String, dynamic>,
          )
        : PosTransactionModel.fromJson(json);

    return DigitalReceiptModel(
      transactionId: tx.id,
      invoiceNumber: tx.invoiceNumber,
      shopName: (shop['shop_name'] ?? shop['name'] ?? 'LIMA')
          .toString(),
      shopAddress: (shop['shop_address'] ?? shop['address'] ?? '').toString(),
      shopPhone: (shop['shop_phone'] ?? shop['phone'] ?? '').toString(),
      receiptHeader: (shop['receipt_header'] ?? '').toString(),
      receiptFooter:
          (shop['receipt_footer'] ?? 'Terima kasih telah berkunjung!')
              .toString(),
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

class WorkerDashboardSummaryModel extends WorkerDashboardSummary {
  const WorkerDashboardSummaryModel({
    required super.todayTransactionsCount,
    required super.todaySalesTotal,
    super.pendingQrisCount,
    super.recentTransactions,
  });

  factory WorkerDashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : json;
    final rawRecent = json['recent_transactions'];
    final recent = rawRecent is List
        ? rawRecent
            .whereType<Map<String, dynamic>>()
            .map(PosTransactionModel.fromJson)
            .toList()
        : const <PosTransaction>[];

    return WorkerDashboardSummaryModel(
      todayTransactionsCount: JsonParsers.parseInt(
        summary['today_transactions_count'] ??
            summary['today_transactions'] ??
            summary['transactions_count'],
      ),
      todaySalesTotal: JsonParsers.parseDouble(
        summary['today_sales_total'] ??
            summary['today_sales'] ??
            summary['total_sales'],
      ),
      pendingQrisCount: JsonParsers.parseInt(summary['pending_qris_count']),
      recentTransactions: recent,
    );
  }
}
