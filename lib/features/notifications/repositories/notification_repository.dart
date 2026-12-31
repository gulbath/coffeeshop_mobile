import '../models/app_notification_model.dart';

/// Kontrak abstrak lapisan data untuk modul Notifikasi Peringatan Stok.
///
/// Implementasi lokal (in-memory) dapat diganti dengan SQLite, Firebase,
/// maupun REST API tanpa mengubah kode UI maupun logika bisnis.
abstract class NotificationRepository {
  /// Mengambil seluruh notifikasi terurut dari yang paling baru.
  Future<List<AppNotificationModel>> getNotifications();

  /// Mencari notifikasi aktif berdasarkan [ingredientId] (untuk pencegahan duplikat).
  Future<AppNotificationModel?> getByIngredientId(String ingredientId);

  /// Menyimpan notifikasi baru, atau memperbarui notifikasi yang sudah ada
  /// untuk `ingredientId` yang sama (anti-spam).
  Future<AppNotificationModel> upsertByIngredient(
    AppNotificationModel notification,
  );

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String id);

  /// Menandai seluruh notifikasi sebagai sudah dibaca.
  Future<void> markAllAsRead();

  /// Menghapus satu notifikasi berdasarkan [id].
  Future<void> deleteById(String id);

  /// Menghapus notifikasi aktif milik [ingredientId] (auto-resolve saat stok aman).
  Future<void> deleteByIngredientId(String ingredientId);

  /// Menghapus seluruh notifikasi.
  Future<void> clearAll();
}
