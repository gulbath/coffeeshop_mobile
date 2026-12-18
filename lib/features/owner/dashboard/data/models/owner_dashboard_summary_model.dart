import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/owner_dashboard_summary.dart';

class OwnerDashboardSummaryModel extends OwnerDashboardSummary {
  const OwnerDashboardSummaryModel({
    required super.todayRevenue,
    required super.todayTransactions,
    required super.estimatedNetProfit,
    required super.todayExpenses,
    required super.activeProductsCount,
    super.unreadNotificationsCount,
    super.lowStockItems,
    super.salesChart,
    super.topProducts,
    super.recentTransactions,
  });

  factory OwnerDashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final kpi = json['kpi'] is Map<String, dynamic>
        ? json['kpi'] as Map<String, dynamic>
        : json;

    final rawLowStock = json['low_stock_items'] ?? json['low_stocks'];
    final lowStockItems = rawLowStock is List
        ? rawLowStock.whereType<Map<String, dynamic>>().map((item) {
            return LowStockAlertItem(
              ingredientId: JsonParsers.parseInt(item['id'] ?? item['ingredient_id']),
              name: (item['name'] ?? '').toString().trim(),
              currentStock: JsonParsers.parseDouble(
                item['current_stock'] ?? item['stock'],
              ),
              minStock: JsonParsers.parseDouble(
                item['min_stock'] ?? item['minimum_stock'],
              ),
              unit: (item['unit'] ?? '').toString().trim(),
            );
          }).toList()
        : const <LowStockAlertItem>[];

    final rawChart = json['sales_chart'] ?? json['chart'];
    final salesChart = rawChart is List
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
        : const <SalesChartPoint>[];

    final rawTopProducts = json['top_products'] ?? json['best_sellers'];
    final topProducts = rawTopProducts is List
        ? rawTopProducts.whereType<Map<String, dynamic>>().map((item) {
            return TopProductItem(
              productId: JsonParsers.parseInt(item['product_id'] ?? item['id']),
              name: (item['name'] ?? item['product_name'] ?? '').toString(),
              quantitySold: JsonParsers.parseInt(
                item['quantity_sold'] ?? item['total_qty'] ?? item['qty'],
              ),
              revenue: JsonParsers.parseDouble(
                item['revenue'] ?? item['total_sales'],
              ),
            );
          }).toList()
        : const <TopProductItem>[];

    final rawRecent = json['recent_transactions'];
    final recentTransactions = rawRecent is List
        ? rawRecent.whereType<Map<String, dynamic>>().map((item) {
            return RecentTransactionItem(
              id: JsonParsers.parseInt(item['id']),
              invoiceNumber: (item['invoice_number'] ?? item['invoice'] ?? '-')
                  .toString(),
              totalAmount: JsonParsers.parseDouble(
                item['total_amount'] ?? item['total'],
              ),
              paymentMethod:
                  (item['payment_method'] ?? 'cash').toString().toLowerCase(),
              status: (item['status'] ?? 'paid').toString().toLowerCase(),
              createdAt: JsonParsers.parseDateTime(item['created_at']) ??
                  DateTime.now(),
              workerName: JsonParsers.parseNullableString(
                item['worker_name'] ??
                    (item['worker'] is Map ? item['worker']['name'] : null),
              ),
            );
          }).toList()
        : const <RecentTransactionItem>[];

    return OwnerDashboardSummaryModel(
      todayRevenue: JsonParsers.parseDouble(
        kpi['today_revenue'] ?? kpi['revenue_today'],
      ),
      todayTransactions: JsonParsers.parseInt(
        kpi['today_transactions'] ?? kpi['transactions_today'],
      ),
      estimatedNetProfit: JsonParsers.parseDouble(
        kpi['estimated_net_profit'] ?? kpi['net_profit'],
      ),
      todayExpenses: JsonParsers.parseDouble(
        kpi['today_expenses'] ?? kpi['expenses_today'],
      ),
      activeProductsCount: JsonParsers.parseInt(
        kpi['active_products_count'] ?? kpi['active_products'],
      ),
      unreadNotificationsCount: JsonParsers.parseInt(
        json['unread_notifications_count'],
      ),
      lowStockItems: lowStockItems,
      salesChart: salesChart,
      topProducts: topProducts,
      recentTransactions: recentTransactions,
    );
  }
}
