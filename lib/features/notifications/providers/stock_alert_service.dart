import '../../stock/models/ingredient_model.dart';
import '../models/app_notification_model.dart';
import '../repositories/notification_repository.dart';

/// Hasil evaluasi stok oleh [StockAlertService].
enum StockAlertOutcome {
  /// Alert baru dibuat atau alert eksisting diperbarui (anti-spam).
  upserted,

  /// Alert aktif sebelumnya diselesaikan/dihapus karena stok kembali aman.
  resolved,

  /// Stok aman dan tidak ada alert aktif yang perlu diubah.
  noChange,
}

/// Mesin peringatan stok otomatis (Alert Engine) dengan aturan:
/// - `currentStock <= 0` -> Alert **Kritis (Stok Habis)**
/// - `0 < currentStock <= minStock` -> Alert **Peringatan (Stok Menipis)**
/// - **Anti-Spam**: Memperbarui alert aktif yang sudah ada untuk `ingredientId` sama (tanpa duplikat).
/// - **Auto-Resolve**: Menghapus/menyelesaikan alert otomatis jika stok kembali `> minStock`.
class StockAlertService {
  const StockAlertService({required this._repository});

  final NotificationRepository _repository;

  /// Mengevaluasi satu [ingredient] setelah terjadi perubahan stok atau batas minimum.
  Future<StockAlertOutcome> evaluateIngredient(
    IngredientModel ingredient, {
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final existing = await _repository.getByIngredientId(ingredient.id);

    switch (ingredient.status) {
      case StockStatus.outOfStock:
        final notification = AppNotificationModel(
          id: existing?.id ?? 'notif-${ingredient.id}',
          ingredientId: ingredient.id,
          title: 'Stok Habis: ${ingredient.name}',
          message:
              'Stok ${ingredient.name} habis (${_formatQty(ingredient.currentStock)} ${ingredient.unit.label} / min ${_formatQty(ingredient.minStock)} ${ingredient.unit.label}). Segera lakukan restok.',
          severity: NotificationSeverity.critical,
          isRead: false,
          createdAt: timestamp,
        );
        await _repository.upsertByIngredient(notification);
        return StockAlertOutcome.upserted;

      case StockStatus.low:
        final notification = AppNotificationModel(
          id: existing?.id ?? 'notif-${ingredient.id}',
          ingredientId: ingredient.id,
          title: 'Stok Menipis: ${ingredient.name}',
          message:
              'Sisa ${ingredient.name} ${_formatQty(ingredient.currentStock)} ${ingredient.unit.label} (batas minimum ${_formatQty(ingredient.minStock)} ${ingredient.unit.label}).',
          severity: NotificationSeverity.warning,
          isRead: false,
          createdAt: timestamp,
        );
        await _repository.upsertByIngredient(notification);
        return StockAlertOutcome.upserted;

      case StockStatus.safe:
        if (existing != null) {
          await _repository.deleteByIngredientId(ingredient.id);
          return StockAlertOutcome.resolved;
        }
        return StockAlertOutcome.noChange;
    }
  }

  /// Mengevaluasi seluruh daftar bahan baku sekaligus (misal saat sinkronisasi massal).
  Future<void> evaluateAll(
    Iterable<IngredientModel> ingredients, {
    DateTime? now,
  }) async {
    for (final ingredient in ingredients) {
      await evaluateIngredient(ingredient, now: now);
    }
  }

  /// Menghapus alert milik [ingredientId] (dipanggil misal ketika bahan baku dihapus).
  Future<void> resolveForIngredient(String ingredientId) async {
    await _repository.deleteByIngredientId(ingredientId);
  }

  static String _formatQty(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}
