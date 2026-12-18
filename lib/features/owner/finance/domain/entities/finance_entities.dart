import '../../../dashboard/domain/entities/owner_dashboard_summary.dart';

class ExpenseCategory {
  const ExpenseCategory({
    required this.id,
    required this.name,
    this.isActive = true,
  });

  final int id;
  final String name;
  final bool isActive;

  ExpenseCategory copyWith({
    int? id,
    String? name,
    bool? isActive,
  }) {
    return ExpenseCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
    );
  }
}

class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.title,
    required this.amount,
    required this.expenseDate,
    this.notes,
    this.receiptImageUrl,
    this.localReceiptFileName,
  });

  final int id;
  final int categoryId;
  final String categoryName;
  final String title;
  final double amount;
  final DateTime expenseDate;
  final String? notes;
  final String? receiptImageUrl;
  final String? localReceiptFileName;

  bool get hasReceipt =>
      (receiptImageUrl != null && receiptImageUrl!.isNotEmpty) ||
      (localReceiptFileName != null && localReceiptFileName!.isNotEmpty);

  ExpenseItem copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    String? title,
    double? amount,
    DateTime? expenseDate,
    String? notes,
    bool clearNotes = false,
    String? receiptImageUrl,
    String? localReceiptFileName,
  }) {
    return ExpenseItem(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      expenseDate: expenseDate ?? this.expenseDate,
      notes: clearNotes ? null : (notes ?? this.notes),
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      localReceiptFileName: localReceiptFileName ?? this.localReceiptFileName,
    );
  }
}

class FinancialReport {
  const FinancialReport({
    required this.startDate,
    required this.endDate,
    required this.paidRevenue,
    required this.totalHpp,
    required this.totalExpenses,
    required this.totalTransactions,
    required this.cashTotal,
    required this.cashCount,
    required this.qrisTotal,
    required this.qrisCount,
    this.salesChart = const [],
  });

  final DateTime startDate;
  final DateTime endDate;
  final double paidRevenue;
  final double totalHpp;
  final double totalExpenses;
  final int totalTransactions;
  final double cashTotal;
  final int cashCount;
  final double qrisTotal;
  final int qrisCount;
  final List<SalesChartPoint> salesChart;

  double get grossProfit => paidRevenue - totalHpp;
  double get netProfit => grossProfit - totalExpenses;

  double get totalPaymentAmount => cashTotal + qrisTotal;
  double get cashPercentage =>
      totalPaymentAmount <= 0 ? 0 : (cashTotal / totalPaymentAmount) * 100;
  double get qrisPercentage =>
      totalPaymentAmount <= 0 ? 0 : (qrisTotal / totalPaymentAmount) * 100;
}
