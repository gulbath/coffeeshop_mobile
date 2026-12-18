import '../entities/operations_entities.dart';

abstract interface class OperationsRepository {
  Future<ShopSettings> getShopSettings();

  Future<ShopSettings> updateShopSettings(ShopSettings settings);

  Future<List<ActivityLogItem>> getActivityLogs({String? module});

  Future<List<AppNotificationItem>> getNotifications();

  Future<void> markNotificationRead(int id);

  Future<void> markAllNotificationsRead();
}
