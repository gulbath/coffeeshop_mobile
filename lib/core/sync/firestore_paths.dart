/// Nama koleksi Cloud Firestore & tipe entitas `sync_queue` yang konsisten
/// antara aplikasi Flutter dan `firestore.rules`.
class FirestoreCollections {
  const FirestoreCollections._();

  static const String users = 'users';
  static const String categories = 'categories';
  static const String products = 'products';
  static const String ingredients = 'ingredients';
  static const String productRecipes = 'product_recipes';
  static const String stockMovements = 'stock_movements';
  static const String transactions = 'transactions';
  static const String expenseCategories = 'expense_categories';
  static const String expenses = 'expenses';
  static const String shopSettings = 'shop_settings';
  static const String activityLogs = 'activity_logs';
  static const String notifications = 'notifications';

  static const String defaultShopSettingsDocId = 'default';
}
