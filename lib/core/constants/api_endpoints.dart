class ApiEndpoints {
  const ApiEndpoints._();

  // Authentication & Profile
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';
  static const String profile = '/profile';
  static const String profilePassword = '/profile/password';

  // Dashboards
  static const String ownerDashboard = '/dashboard/owner';
  static const String workerDashboard = '/dashboard/worker';

  // Master Data & Inventory
  static const String workers = '/workers';
  static const String categories = '/categories';
  static const String products = '/products';
  static const String ingredients = '/ingredients';
  static const String stockMovements = '/stock-movements';
  static const String restock = '/inventory/restock';
  static const String stockAdjustments = '/inventory/adjustments';
  static const String lowStock = '/inventory/low-stock';

  // POS, Transactions & Finance
  static const String transactions = '/transactions';
  static const String expenseCategories = '/expense-categories';
  static const String expenses = '/expenses';
  static const String financialReport = '/reports/financial';
  static const String salesChartReport = '/reports/sales-chart';
  static const String exportReportPdf = '/reports/export/pdf';
  static const String exportReportCsv = '/reports/export/csv';

  // Settings, Logs & Notifications
  static const String settings = '/settings';
  static const String activityLogs = '/activity-logs';
  static const String notifications = '/notifications';

  static String workerById(int workerId) => '/workers/$workerId';
  static String workerStatus(int workerId) => '/workers/$workerId/status';
  static String categoryById(int categoryId) => '/categories/$categoryId';
  static String productById(int productId) => '/products/$productId';
  static String productRecipe(int productId) => '/products/$productId/recipe';
  static String ingredientById(int ingredientId) =>
      '/ingredients/$ingredientId';
  static String expenseCategoryById(int categoryId) =>
      '/expense-categories/$categoryId';
  static String expenseById(int expenseId) => '/expenses/$expenseId';
  static String notificationRead(int notificationId) =>
      '/notifications/$notificationId/read';
  static const String notificationsReadAll = '/notifications/read-all';
  static String transactionReceipt(int transactionId) =>
      '/transactions/$transactionId/receipt';
  static String transactionPaymentStatus(int transactionId) =>
      '/transactions/$transactionId/payment-status';
  static String cancelTransaction(int transactionId) =>
      '/transactions/$transactionId/cancel';
}
