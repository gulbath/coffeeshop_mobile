class SalesChartPoint {
  const SalesChartPoint({
    required this.label,
    required this.revenue,
    this.transactionsCount = 0,
  });

  final String label;
  final double revenue;
  final int transactionsCount;
}

class TopProductItem {
  const TopProductItem({
    required this.productId,
    required this.name,
    required this.quantitySold,
    required this.revenue,
  });

  final int productId;
  final String name;
  final int quantitySold;
  final double revenue;
}

class RecentTransactionItem {
  const RecentTransactionItem({
    required this.id,
    required this.invoiceNumber,
    required this.totalAmount,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.workerName,
  });

  final int id;
  final String invoiceNumber;
  final double totalAmount;
  final String paymentMethod;
  final String status;
  final DateTime createdAt;
  final String? workerName;
}

class LowStockAlertItem {
  const LowStockAlertItem({
    required this.ingredientId,
    required this.name,
    required this.currentStock,
    required this.minStock,
    required this.unit,
  });

  final int ingredientId;
  final String name;
  final double currentStock;
  final double minStock;
  final String unit;
}

class OwnerDashboardSummary {
  const OwnerDashboardSummary({
    required this.todayRevenue,
    required this.todayTransactions,
    required this.estimatedNetProfit,
    required this.todayExpenses,
    required this.activeProductsCount,
    this.unreadNotificationsCount = 0,
    this.lowStockItems = const [],
    this.salesChart = const [],
    this.topProducts = const [],
    this.recentTransactions = const [],
  });

  final double todayRevenue;
  final int todayTransactions;
  final double estimatedNetProfit;
  final double todayExpenses;
  final int activeProductsCount;
  final int unreadNotificationsCount;
  final List<LowStockAlertItem> lowStockItems;
  final List<SalesChartPoint> salesChart;
  final List<TopProductItem> topProducts;
  final List<RecentTransactionItem> recentTransactions;
}
