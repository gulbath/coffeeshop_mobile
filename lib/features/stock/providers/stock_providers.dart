import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notifications/providers/notification_providers.dart';
import '../../products/providers/product_repository_provider.dart';
import '../models/ingredient_model.dart';
import '../models/stock_movement_model.dart';
import '../repositories/stock_repository.dart';
import 'inventory_activity_hook.dart';
import 'stock_repository_provider.dart';

export 'inventory_activity_hook.dart';
export 'stock_repository_provider.dart';

/// Pilihan filter status stok pada layar inventaris.
enum StockFilterOption {
  all('Semua'),
  critical('Kritis'),
  safe('Aman'),
  low('Menipis'),
  outOfStock('Habis');

  const StockFilterOption(this.label);

  final String label;
}

/// Sinyal revisi yang dinaikkan setiap kali `costPerUnit` bahan baku berubah,
/// agar `productsProvider` otomatis memuat ulang nilai HPP terbaru.
class StockCostRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state += 1;
}

final stockCostRevisionProvider =
    NotifierProvider<StockCostRevisionNotifier, int>(
  StockCostRevisionNotifier.new,
);

/// State query pencarian pada layar Stok & Bahan Baku.
class StockSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final stockSearchQueryProvider =
    NotifierProvider<StockSearchQueryNotifier, String>(
  StockSearchQueryNotifier.new,
);

/// State filter status stok terpilih (`Semua`, `Aman`, `Menipis`, `Habis`).
class StockFilterNotifier extends Notifier<StockFilterOption> {
  @override
  StockFilterOption build() => StockFilterOption.all;

  void setFilter(StockFilterOption filter) => state = filter;
}

final stockFilterProvider =
    NotifierProvider<StockFilterNotifier, StockFilterOption>(
  StockFilterNotifier.new,
);

/// Notifier reaktif untuk riwayat mutasi stok bahan baku.
class StockMovementsNotifier extends AsyncNotifier<List<StockMovementModel>> {
  StockRepository get _repository => ref.read(stockRepositoryProvider);

  @override
  Future<List<StockMovementModel>> build() async {
    return _repository.getMovements();
  }

  Future<void> refresh() async {
    state = AsyncData(await _repository.getMovements());
  }
}

final stockMovementsProvider =
    AsyncNotifierProvider<StockMovementsNotifier, List<StockMovementModel>>(
  StockMovementsNotifier.new,
);

/// Derived provider riwayat mutasi untuk satu bahan baku tertentu.
final movementsByIngredientProvider =
    Provider.family<List<StockMovementModel>, String>((ref, ingredientId) {
  final movements = ref.watch(stockMovementsProvider).asData?.value;
  if (movements == null) return const <StockMovementModel>[];
  return movements.where((m) => m.ingredientId == ingredientId).toList();
});

/// Notifier utama modul Stok & Bahan Baku.
///
/// Menjaga sinkronisasi otomatis dengan:
/// - `StockAlertService` (setiap perubahan stok/minStock langsung cek alert & auto-resolve),
/// - `ProductRepository` (perubahan `costPerUnit` memicu re-kalkulasi HPP & refresh katalog),
/// - `onActivityLoggedProvider` (hook audit opsional untuk Anggota 4).
class StockNotifier extends AsyncNotifier<List<IngredientModel>> {
  StockRepository get _repository => ref.read(stockRepositoryProvider);

  @override
  Future<List<IngredientModel>> build() async {
    // Pastikan integritas lintas-repository (tolak hapus bahan terpakai & auto-recalc HPP)
    // sudah terpasang meskipun layar Stok dibuka lebih dulu daripada layar Produk.
    ref.watch(productRepositoryProvider);
    return _repository.getIngredients();
  }

  /// Memuat ulang seluruh daftar bahan baku dari repository.
  Future<void> refresh() async {
    state = AsyncData(await _repository.getIngredients());
  }

  /// Menambahkan bahan baku baru, mencatat stok awal, dan memicu evaluasi alert.
  Future<IngredientModel> addIngredient({
    String? id,
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) async {
    final now = DateTime.now();
    final ingredient = IngredientModel(
      id: id ?? 'ing-${now.microsecondsSinceEpoch}',
      name: name.trim(),
      unit: unit,
      currentStock: currentStock,
      minStock: minStock,
      costPerUnit: costPerUnit,
      updatedAt: now,
    );

    final created = await _repository.addIngredient(ingredient);
    await _syncAfterMutation(
      updatedIngredient: created,
      refreshMovements: true,
    );

    emitInventoryActivity(
      ref,
      action: 'ingredient.created',
      module: 'stock',
      entityId: created.id,
      description:
          'Menambahkan bahan baku "${created.name}" (${created.currentStock} ${created.unit.label}).',
      metadata: created.toMap(),
    );
    return created;
  }

  /// Memperbarui data bahan baku.
  ///
  /// Jika `costPerUnit` berubah, HPP produk terkait otomatis dihitung ulang dan
  /// [stockCostRevisionProvider] dinaikkan agar daftar produk ikut segar.
  Future<IngredientModel> updateIngredient(IngredientModel ingredient) async {
    final previous = await _repository.getIngredientById(ingredient.id);
    final updated = await _repository.updateIngredient(
      ingredient.copyWith(updatedAt: DateTime.now()),
    );

    final costChanged =
        previous != null && previous.costPerUnit != updated.costPerUnit;

    await _syncAfterMutation(
      updatedIngredient: updated,
      costChanged: costChanged,
    );

    emitInventoryActivity(
      ref,
      action: 'ingredient.updated',
      module: 'stock',
      entityId: updated.id,
      description: costChanged
          ? 'Memperbarui bahan "${updated.name}" (modal/unit: ${previous.costPerUnit} -> ${updated.costPerUnit}).'
          : 'Memperbarui data bahan baku "${updated.name}".',
      metadata: <String, dynamic>{
        'costChanged': costChanged,
        'previousCostPerUnit': previous?.costPerUnit,
        'newCostPerUnit': updated.costPerUnit,
      },
    );
    return updated;
  }

  /// Menghapus bahan baku (ditolak oleh repository jika masih dipakai pada resep produk).
  Future<void> deleteIngredient(String id) async {
    final existing = await _repository.getIngredientById(id);
    await _repository.deleteIngredient(id);

    state = AsyncData(await _repository.getIngredients());
    await ref.read(notificationsProvider.notifier).resolveForIngredient(id);

    emitInventoryActivity(
      ref,
      action: 'ingredient.deleted',
      module: 'stock',
      entityId: id,
      description: 'Menghapus bahan baku "${existing?.name ?? id}".',
    );
  }

  /// Mencatat penambahan stok masuk (`+`) dan mengevaluasi auto-resolve alert.
  Future<IngredientModel> addStockIn({
    required String ingredientId,
    required double qty,
    required String note,
  }) async {
    final updated = await _repository.recordStockMovement(
      ingredientId: ingredientId,
      type: StockMovementType.stockIn,
      qty: qty,
      note: note,
    );

    await _syncAfterMutation(
      updatedIngredient: updated,
      refreshMovements: true,
    );

    emitInventoryActivity(
      ref,
      action: 'stock.in',
      module: 'stock',
      entityId: updated.id,
      description:
          'Stok masuk "${updated.name}" +$qty ${updated.unit.label} ($note).',
      metadata: <String, dynamic>{
        'qty': qty,
        'currentStock': updated.currentStock,
        'note': note,
      },
    );
    return updated;
  }

  /// Melakukan penyesuaian / stock opname dengan validasi stok tidak negatif & catatan wajib.
  Future<IngredientModel> adjustStockOpname({
    required String ingredientId,
    required double newStock,
    required String note,
  }) async {
    final previous = await _repository.getIngredientById(ingredientId);
    final updated = await _repository.adjustStock(
      ingredientId: ingredientId,
      newStock: newStock,
      note: note,
    );

    await _syncAfterMutation(
      updatedIngredient: updated,
      refreshMovements: true,
    );

    emitInventoryActivity(
      ref,
      action: 'stock.opname',
      module: 'stock',
      entityId: updated.id,
      description:
          'Opname "${updated.name}": ${previous?.currentStock ?? 0} -> ${updated.currentStock} ${updated.unit.label} ($note).',
      metadata: <String, dynamic>{
        'previousStock': previous?.currentStock,
        'newStock': updated.currentStock,
        'note': note,
      },
    );
    return updated;
  }

  /// Memotong stok bahan baku dari transaksi POS (dengan clamp ke 0 agar kasir tidak terblokir).
  Future<IngredientModel> deductStockForPos({
    required String ingredientId,
    required double qty,
    required String note,
    bool evaluateAlertImmediately = true,
  }) async {
    final updated = await _repository.recordStockMovement(
      ingredientId: ingredientId,
      type: StockMovementType.stockOut,
      qty: qty,
      note: note,
      allowClampToZero: true,
    );

    if (evaluateAlertImmediately) {
      await _syncAfterMutation(
        updatedIngredient: updated,
        refreshMovements: true,
      );
    }
    return updated;
  }

  /// Menyinkronkan state stok, mutasi, dan evaluasi alert secara batch (dipakai setelah potong stok POS).
  Future<void> syncAfterBatchStockUpdate(
    List<IngredientModel> updatedIngredients,
  ) async {
    state = AsyncData(await _repository.getIngredients());
    await ref.read(stockMovementsProvider.notifier).refresh();
    await ref
        .read(notificationsProvider.notifier)
        .evaluateIngredients(updatedIngredients);
  }

  Future<void> _syncAfterMutation({
    required IngredientModel updatedIngredient,
    bool refreshMovements = false,
    bool costChanged = false,
  }) async {
    state = AsyncData(await _repository.getIngredients());

    if (refreshMovements) {
      await ref.read(stockMovementsProvider.notifier).refresh();
    }
    if (costChanged) {
      ref.read(stockCostRevisionProvider.notifier).bump();
    }

    await ref
        .read(notificationsProvider.notifier)
        .evaluateIngredient(updatedIngredient);
  }
}

/// Provider utama daftar bahan baku inventaris.
final stockProvider =
    AsyncNotifierProvider<StockNotifier, List<IngredientModel>>(
  StockNotifier.new,
);

/// Peta bahan baku (`id -> IngredientModel`) untuk lookup cepat di kalkulator HPP & editor resep.
final ingredientMapProvider = Provider<Map<String, IngredientModel>>((ref) {
  final ingredients = ref.watch(stockProvider).asData?.value;
  if (ingredients == null) return const <String, IngredientModel>{};
  return <String, IngredientModel>{
    for (final item in ingredients) item.id: item,
  };
});

/// Daftar bahan baku yang sudah disaring berdasarkan [stockSearchQueryProvider]
/// dan [stockFilterProvider].
final filteredIngredientsProvider = Provider<List<IngredientModel>>((ref) {
  final ingredients = ref.watch(stockProvider).asData?.value;
  if (ingredients == null) return const <IngredientModel>[];

  final query = ref.watch(stockSearchQueryProvider).trim().toLowerCase();
  final filter = ref.watch(stockFilterProvider);

  return ingredients.where((item) {
    final matchesFilter = switch (filter) {
      StockFilterOption.all => true,
      StockFilterOption.critical =>
        item.status == StockStatus.low || item.status == StockStatus.outOfStock,
      StockFilterOption.safe => item.status == StockStatus.safe,
      StockFilterOption.low => item.status == StockStatus.low,
      StockFilterOption.outOfStock => item.status == StockStatus.outOfStock,
    };
    if (!matchesFilter) return false;

    if (query.isEmpty) return true;
    return item.name.toLowerCase().contains(query) ||
        item.unit.label.toLowerCase().contains(query);
  }).toList();
});

/// Kontrak Integrasi Tim (Anggota 1 - Beranda):
/// Jumlah bahan baku yang berstatus menipis (`low`) atau habis (`outOfStock`).
final lowStockCountProvider = Provider<int>((ref) {
  final ingredients = ref.watch(stockProvider).asData?.value;
  if (ingredients == null) return 0;
  return ingredients
      .where(
        (item) =>
            item.status == StockStatus.low ||
            item.status == StockStatus.outOfStock,
      )
      .length;
});
