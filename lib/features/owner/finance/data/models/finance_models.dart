import '../../../../../core/utils/json_parsers.dart';
import '../../../dashboard/domain/entities/owner_dashboard_summary.dart';
import '../../domain/entities/finance_entities.dart';

class ExpenseCategoryModel extends ExpenseCategory {
  const ExpenseCategoryModel({
    required super.id,
    required super.name,
    super.isActive,
  });

  factory ExpenseCategoryModel.fromJson(Map<String, dynamic> json) {
    return ExpenseCategoryModel(
      id: JsonParsers.parseInt(json['id']),
      name: (json['name'] ?? '').toString().trim(),
      isActive: JsonParsers.parseBool(
        json['is_active'] ?? json['status'],
        fallback: true,
      ),
    );
  }
}

class ExpenseItemModel extends ExpenseItem {
  const ExpenseItemModel({
    required super.id,
    required super.categoryId,
    required super.categoryName,
    required super.title,
    required super.amount,
    required super.expenseDate,
    super.notes,
    super.receiptImageUrl,
  });

  factory ExpenseItemModel.fromJson(Map<String, dynamic> json) {
    final cat = json['category'] is Map<String, dynamic>
        ? json['category'] as Map<String, dynamic>
        : (json['expense_category'] is Map<String, dynamic>
            ? json['expense_category'] as Map<String, dynamic>
            : null);

    return ExpenseItemModel(
      id: JsonParsers.parseInt(json['id']),
      categoryId: JsonParsers.parseInt(
        json['expense_category_id'] ?? json['category_id'] ?? cat?['id'],
      ),
      categoryName: (json['category_name'] ?? cat?['name'] ?? 'Operasional')
          .toString()
          .trim(),
      title: (json['title'] ?? json['description'] ?? 'Pengeluaran')
          .toString()
          .trim(),
      amount: JsonParsers.parseDouble(json['amount']),
      expenseDate:
          JsonParsers.parseDateTime(json['expense_date'] ?? json['date']) ??
              DateTime.now(),
      notes: JsonParsers.parseNullableString(json['notes']),
      receiptImageUrl: JsonParsers.parseNullableString(
        json['receipt_url'] ?? json['proof_image_url'] ?? json['receipt_image'],
      ),
    );
  }
}

class FinancialReportModel extends FinancialReport {
  const FinancialReportModel({
    required super.startDate,
    required super.endDate,
    required super.paidRevenue,
    required super.totalHpp,
    required super.totalExpenses,
    required super.totalTransactions,
    required super.cashTotal,
    required super.cashCount,
    required super.qrisTotal,
    required super.qrisCount,
    super.salesChart,
  });

  factory FinancialReportModel.fromJson(
    Map<String, dynamic> json, {
    required DateTime fallbackStartDate,
    required DateTime fallbackEndDate,
    List<SalesChartPoint> chartPoints = const [],
  }) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : json;
    final payments = json['payment_methods'] is Map<String, dynamic>
        ? json['payment_methods'] as Map<String, dynamic>
        : json;
    final cash = payments['cash'] is Map<String, dynamic>
        ? payments['cash'] as Map<String, dynamic>
        : null;
    final qris = payments['qris'] is Map<String, dynamic>
        ? payments['qris'] as Map<String, dynamic>
        : null;

    final rawChart = json['sales_chart'] ?? json['chart'];
    final parsedChart = rawChart is List
        ? rawChart.whereType<Map<String, dynamic>>().map((item) {
            return SalesChartPoint(
              label: (item['label'] ?? item['date'] ?? '').toString(),
              revenue: JsonParsers.parseDouble(
                item['revenue'] ?? item['total'] ?? item['amount'],
              ),
              transactionsCount: JsonParsers.parseInt(
                item['transactions_count'] ?? item['count'],
              ),
            );
          }).toList()
        : chartPoints;

    return FinancialReportModel(
      startDate:
          JsonParsers.parseDateTime(json['start_date']) ?? fallbackStartDate,
      endDate: JsonParsers.parseDateTime(json['end_date']) ?? fallbackEndDate,
      paidRevenue: JsonParsers.parseDouble(
        summary['paid_revenue'] ?? summary['revenue'] ?? summary['total_sales'],
      ),
      totalHpp: JsonParsers.parseDouble(
        summary['total_hpp'] ?? summary['hpp'] ?? summary['cogs'],
      ),
      totalExpenses: JsonParsers.parseDouble(
        summary['total_expenses'] ?? summary['expenses'],
      ),
      totalTransactions: JsonParsers.parseInt(
        summary['total_transactions'] ?? summary['transactions_count'],
      ),
      cashTotal: JsonParsers.parseDouble(
        cash?['total'] ?? cash?['amount'] ?? payments['cash_total'],
      ),
      cashCount: JsonParsers.parseInt(
        cash?['count'] ?? payments['cash_count'],
      ),
      qrisTotal: JsonParsers.parseDouble(
        qris?['total'] ?? qris?['amount'] ?? payments['qris_total'],
      ),
      qrisCount: JsonParsers.parseInt(
        qris?['count'] ?? payments['qris_count'],
      ),
      salesChart: parsedChart,
    );
  }
}
