import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../stock/models/ingredient_model.dart';
import '../models/app_notification_model.dart';
import '../repositories/local_notification_repository.dart';
import '../repositories/notification_repository.dart';
import 'stock_alert_service.dart';

/// Provider instance [NotificationRepository].
final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return LocalNotificationRepository();
});

/// Provider mesin peringatan stok [StockAlertService].
final stockAlertServiceProvider = Provider<StockAlertService>((ref) {
  final repository = ref.watch(notificationRepositoryProvider);
  return StockAlertService(repository: repository);
});

/// Notifier reaktif untuk daftar notifikasi peringatan stok.
class NotificationsNotifier extends AsyncNotifier<List<AppNotificationModel>> {
  NotificationRepository get _repository =>
      ref.read(notificationRepositoryProvider);
  StockAlertService get _alertService => ref.read(stockAlertServiceProvider);

  @override
  Future<List<AppNotificationModel>> build() async {
    return _repository.getNotifications();
  }

  /// Memuat ulang daftar notifikasi dari repository.
  Future<void> refresh() async {
    state = AsyncData(await _repository.getNotifications());
  }

  /// Mengevaluasi satu bahan baku melalui [StockAlertService] dan memperbarui state.
  Future<StockAlertOutcome> evaluateIngredient(
    IngredientModel ingredient,
  ) async {
    final outcome = await _alertService.evaluateIngredient(ingredient);
    state = AsyncData(await _repository.getNotifications());
    return outcome;
  }

  /// Mengevaluasi beberapa bahan baku sekaligus dan memperbarui state satu kali.
  Future<void> evaluateIngredients(
    Iterable<IngredientModel> ingredients,
  ) async {
    await _alertService.evaluateAll(ingredients);
    state = AsyncData(await _repository.getNotifications());
  }

  /// Menyelesaikan/menghapus notifikasi untuk bahan yang telah dihapus.
  Future<void> resolveForIngredient(String ingredientId) async {
    await _alertService.resolveForIngredient(ingredientId);
    state = AsyncData(await _repository.getNotifications());
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String id) async {
    await _repository.markAsRead(id);
    state = AsyncData(await _repository.getNotifications());
  }

  /// Menandai seluruh notifikasi sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    await _repository.markAllAsRead();
    state = AsyncData(await _repository.getNotifications());
  }

  /// Menghapus satu notifikasi berdasarkan [id].
  Future<void> deleteById(String id) async {
    await _repository.deleteById(id);
    state = AsyncData(await _repository.getNotifications());
  }
}

/// Provider utama daftar notifikasi peringatan stok (terurut dari terbaru).
final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<AppNotificationModel>>(
  NotificationsNotifier.new,
);

/// Kontrak Integrasi Tim (Anggota 1 - Beranda):
/// Jumlah notifikasi yang belum dibaca untuk badge lonceng.
final unreadNotificationCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(notificationsProvider).asData?.value;
  if (notifications == null) return 0;
  return notifications.where((item) => !item.isRead).length;
});
