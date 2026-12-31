import '../models/app_notification_model.dart';
import 'notification_repository.dart';

/// Implementasi in-memory [NotificationRepository] dengan seed notifikasi awal
/// yang selaras dengan kondisi stok menipis & habis pada `LocalStockRepository`.
class LocalNotificationRepository implements NotificationRepository {
  LocalNotificationRepository({
    List<AppNotificationModel>? initialNotifications,
  }) {
    final seeds = initialNotifications ?? buildDefaultSeedNotifications();
    for (final item in seeds) {
      _notifications[item.id] = item;
    }
  }

  final Map<String, AppNotificationModel> _notifications =
      <String, AppNotificationModel>{};

  /// Seed notifikasi awal yang cocok dengan bahan baku berstatus `low` & `outOfStock`
  /// pada `LocalStockRepository.buildDefaultSeedIngredients()`.
  static List<AppNotificationModel> buildDefaultSeedNotifications() {
    final now = DateTime.now();
    return <AppNotificationModel>[
      AppNotificationModel(
        id: 'notif-ing-oat-milk',
        ingredientId: 'ing-oat-milk',
        title: 'Stok Habis: Oat Milk',
        message: 'Stok Oat Milk habis (0 ml / min 500 ml). Segera lakukan restok.',
        severity: NotificationSeverity.critical,
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
      AppNotificationModel(
        id: 'notif-ing-gula-aren',
        ingredientId: 'ing-gula-aren',
        title: 'Stok Menipis: Sirup Gula Aren',
        message: 'Sisa Sirup Gula Aren 150 ml (batas minimum 200 ml).',
        severity: NotificationSeverity.warning,
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      AppNotificationModel(
        id: 'notif-ing-susu-uht',
        ingredientId: 'ing-susu-uht',
        title: 'Stok Menipis: Susu UHT Full Cream',
        message: 'Sisa Susu UHT Full Cream 800 ml (batas minimum 1000 ml).',
        severity: NotificationSeverity.warning,
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ];
  }

  @override
  Future<List<AppNotificationModel>> getNotifications() async {
    final list = _notifications.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<AppNotificationModel>.unmodifiable(list);
  }

  @override
  Future<AppNotificationModel?> getByIngredientId(String ingredientId) async {
    for (final notification in _notifications.values) {
      if (notification.ingredientId == ingredientId) {
        return notification;
      }
    }
    return null;
  }

  @override
  Future<AppNotificationModel> upsertByIngredient(
    AppNotificationModel notification,
  ) async {
    final existing = await getByIngredientId(notification.ingredientId);
    if (existing != null) {
      final updated = existing.copyWith(
        title: notification.title,
        message: notification.message,
        severity: notification.severity,
        isRead: notification.isRead,
        createdAt: notification.createdAt,
      );
      _notifications[existing.id] = updated;
      return updated;
    }

    _notifications[notification.id] = notification;
    return notification;
  }

  @override
  Future<void> markAsRead(String id) async {
    final existing = _notifications[id];
    if (existing == null || existing.isRead) return;
    _notifications[id] = existing.copyWith(isRead: true);
  }

  @override
  Future<void> markAllAsRead() async {
    for (final entry in _notifications.entries.toList()) {
      if (!entry.value.isRead) {
        _notifications[entry.key] = entry.value.copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> deleteById(String id) async {
    _notifications.remove(id);
  }

  @override
  Future<void> deleteByIngredientId(String ingredientId) async {
    _notifications.removeWhere(
      (_, notification) => notification.ingredientId == ingredientId,
    );
  }

  @override
  Future<void> clearAll() async {
    _notifications.clear();
  }
}
