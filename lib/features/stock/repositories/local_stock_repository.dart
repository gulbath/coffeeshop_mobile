import '../models/ingredient_model.dart';
import '../models/stock_movement_model.dart';
import 'stock_repository.dart';

/// Implementasi in-memory [StockRepository] dengan seed data realistis kedai kopi LIMA Coffee.
class LocalStockRepository implements StockRepository {
  LocalStockRepository({
    List<IngredientModel>? initialIngredients,
    List<StockMovementModel>? initialMovements,
    this._findProductNamesUsingIngredient,
    this._onIngredientCostChanged,
  }) {
    final seedIngredients = initialIngredients ?? buildDefaultSeedIngredients();
    for (final item in seedIngredients) {
      _ingredients[item.id] = item;
    }

    final seedMovements = initialMovements ?? buildDefaultSeedMovements();
    _movements.addAll(seedMovements);
  }

  final Map<String, IngredientModel> _ingredients = <String, IngredientModel>{};
  final List<StockMovementModel> _movements = <StockMovementModel>[];

  IngredientUsageResolver? _findProductNamesUsingIngredient;
  IngredientCostChangedCallback? _onIngredientCostChanged;
  int _movementCounter = 100;

  /// Mendaftarkan hook integritas lintas-repository (digunakan oleh `LocalProductRepository`
  /// untuk mencegah hapus bahan yang dipakai resep & menyinkronkan perubahan `costPerUnit`).
  void bindProductIntegrityHooks({
    IngredientUsageResolver? findProductNamesUsingIngredient,
    IngredientCostChangedCallback? onIngredientCostChanged,
  }) {
    if (findProductNamesUsingIngredient != null) {
      _findProductNamesUsingIngredient = findProductNamesUsingIngredient;
    }
    if (onIngredientCostChanged != null) {
      _onIngredientCostChanged = onIngredientCostChanged;
    }
  }

  /// Seed data awal bahan baku kedai kopi LIMA Coffee.
  ///
  /// Mencakup kombinasi status `safe`, `low`, dan `outOfStock` agar alur
  /// filter inventaris dan notifikasi peringatan dapat langsung diuji.
  static List<IngredientModel> buildDefaultSeedIngredients() {
    final now = DateTime.now();
    return <IngredientModel>[
      IngredientModel(
        id: 'ing-arabika',
        name: 'Biji Kopi Arabika',
        unit: IngredientUnit.gr,
        currentStock: 1500,
        minStock: 300,
        costPerUnit: 220, // Rp 220.000 / 1000 gr
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
      IngredientModel(
        id: 'ing-susu-uht',
        name: 'Susu UHT Full Cream',
        unit: IngredientUnit.ml,
        currentStock: 800,
        minStock: 1000,
        costPerUnit: 22, // Rp 22.000 / 1000 ml (Menipis)
        updatedAt: now.subtract(const Duration(hours: 1)),
      ),
      IngredientModel(
        id: 'ing-matcha',
        name: 'Bubuk Matcha Uji',
        unit: IngredientUnit.gr,
        currentStock: 180,
        minStock: 100,
        costPerUnit: 650, // Rp 65.000 / 100 gr
        updatedAt: now.subtract(const Duration(hours: 4)),
      ),
      IngredientModel(
        id: 'ing-gula-cair',
        name: 'Gula Cair',
        unit: IngredientUnit.ml,
        currentStock: 600,
        minStock: 250,
        costPerUnit: 18, // Rp 18.000 / 1000 ml
        updatedAt: now.subtract(const Duration(hours: 5)),
      ),
      IngredientModel(
        id: 'ing-gula-aren',
        name: 'Sirup Gula Aren',
        unit: IngredientUnit.ml,
        currentStock: 150,
        minStock: 200,
        costPerUnit: 35, // Rp 35.000 / 1000 ml (Menipis)
        updatedAt: now.subtract(const Duration(minutes: 45)),
      ),
      IngredientModel(
        id: 'ing-cokelat',
        name: 'Bubuk Cokelat Premium',
        unit: IngredientUnit.gr,
        currentStock: 450,
        minStock: 150,
        costPerUnit: 190, // Rp 95.000 / 500 gr
        updatedAt: now.subtract(const Duration(hours: 6)),
      ),
      IngredientModel(
        id: 'ing-oat-milk',
        name: 'Oat Milk',
        unit: IngredientUnit.ml,
        currentStock: 0,
        minStock: 500,
        costPerUnit: 42, // Rp 42.000 / 1000 ml (Habis)
        updatedAt: now.subtract(const Duration(minutes: 20)),
      ),
      IngredientModel(
        id: 'ing-cup-12oz',
        name: 'Cup 12oz & Tutup',
        unit: IngredientUnit.pcs,
        currentStock: 85,
        minStock: 30,
        costPerUnit: 1100, // Rp 55.000 / 50 pcs
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }

  /// Seed riwayat mutasi stok awal.
  static List<StockMovementModel> buildDefaultSeedMovements() {
    final now = DateTime.now();
    return <StockMovementModel>[
      StockMovementModel(
        id: 'mov-001',
        ingredientId: 'ing-arabika',
        type: StockMovementType.stockIn,
        qty: 2000,
        note: 'Restok mingguan roastery (2 kg)',
        createdAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      StockMovementModel(
        id: 'mov-002',
        ingredientId: 'ing-susu-uht',
        type: StockMovementType.stockOut,
        qty: 1200,
        note: 'Pemakaian operasional shift pagi',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      StockMovementModel(
        id: 'mov-003',
        ingredientId: 'ing-oat-milk',
        type: StockMovementType.stockOut,
        qty: 500,
        note: 'Pemakaian pesanan Oat Latte',
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
    ];
  }

  /// Akses sinkron internal untuk kebutuhan inisialisasi seed repository terkait.
  Map<String, IngredientModel> get currentIngredientMap =>
      Map<String, IngredientModel>.unmodifiable(_ingredients);

  @override
  Future<List<IngredientModel>> getIngredients() async {
    final list = _ingredients.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List<IngredientModel>.unmodifiable(list);
  }

  @override
  Future<IngredientModel?> getIngredientById(String id) async {
    return _ingredients[id];
  }

  @override
  Future<IngredientModel> addIngredient(IngredientModel ingredient) async {
    final trimmedName = ingredient.name.trim();
    if (trimmedName.isEmpty) {
      throw const StockRepositoryException(
        'Nama bahan baku wajib diisi.',
        code: 'INVALID_NAME',
      );
    }
    if (ingredient.currentStock < 0) {
      throw const StockRepositoryException(
        'Stok awal tidak boleh bernilai negatif.',
        code: 'NEGATIVE_STOCK',
      );
    }
    if (ingredient.minStock < 0) {
      throw const StockRepositoryException(
        'Stok minimum tidak boleh bernilai negatif.',
        code: 'NEGATIVE_MIN_STOCK',
      );
    }
    if (ingredient.costPerUnit < 0) {
      throw const StockRepositoryException(
        'Harga modal per satuan tidak boleh bernilai negatif.',
        code: 'NEGATIVE_COST',
      );
    }
    if (_ingredients.containsKey(ingredient.id)) {
      throw StockRepositoryException(
        'Bahan baku dengan ID "${ingredient.id}" sudah terdaftar.',
        code: 'DUPLICATE_ID',
      );
    }

    final normalized = ingredient.copyWith(name: trimmedName);
    _ingredients[normalized.id] = normalized;

    if (normalized.currentStock > 0) {
      _movements.add(
        StockMovementModel(
          id: _nextMovementId(),
          ingredientId: normalized.id,
          type: StockMovementType.stockIn,
          qty: normalized.currentStock,
          note: 'Stok awal bahan baku baru',
          createdAt: normalized.updatedAt,
        ),
      );
    }

    return normalized;
  }

  @override
  Future<IngredientModel> updateIngredient(IngredientModel ingredient) async {
    final existing = _ingredients[ingredient.id];
    if (existing == null) {
      throw StockRepositoryException(
        'Bahan baku dengan ID "${ingredient.id}" tidak ditemukan.',
        code: 'NOT_FOUND',
      );
    }

    final trimmedName = ingredient.name.trim();
    if (trimmedName.isEmpty) {
      throw const StockRepositoryException(
        'Nama bahan baku wajib diisi.',
        code: 'INVALID_NAME',
      );
    }
    if (ingredient.currentStock < 0) {
      throw const StockRepositoryException(
        'Stok tidak boleh bernilai negatif.',
        code: 'NEGATIVE_STOCK',
      );
    }
    if (ingredient.minStock < 0) {
      throw const StockRepositoryException(
        'Stok minimum tidak boleh bernilai negatif.',
        code: 'NEGATIVE_MIN_STOCK',
      );
    }
    if (ingredient.costPerUnit < 0) {
      throw const StockRepositoryException(
        'Harga modal per satuan tidak boleh bernilai negatif.',
        code: 'NEGATIVE_COST',
      );
    }

    final updated = ingredient.copyWith(name: trimmedName);
    _ingredients[updated.id] = updated;

    // Aturan integritas 2c: jika costPerUnit berubah, hitung ulang HPP semua produk terkait.
    if (existing.costPerUnit != updated.costPerUnit &&
        _onIngredientCostChanged != null) {
      await _onIngredientCostChanged!(updated);
    }

    return updated;
  }

  @override
  Future<void> deleteIngredient(String id) async {
    final existing = _ingredients[id];
    if (existing == null) {
      throw StockRepositoryException(
        'Bahan baku dengan ID "$id" tidak ditemukan.',
        code: 'NOT_FOUND',
      );
    }

    // Aturan integritas 2b: tolak hapus bahan baku jika masih dipakai pada resep produk mana pun.
    if (_findProductNamesUsingIngredient != null) {
      final usedByProducts = await _findProductNamesUsingIngredient!(id);
      if (usedByProducts.isNotEmpty) {
        final preview = usedByProducts.take(3).join(', ');
        final suffix = usedByProducts.length > 3
            ? ' dan ${usedByProducts.length - 3} produk lainnya'
            : '';
        throw StockRepositoryException(
          'Bahan baku "${existing.name}" tidak dapat dihapus karena masih digunakan pada resep: $preview$suffix.',
          code: 'INGREDIENT_IN_USE',
        );
      }
    }

    _ingredients.remove(id);
  }

  @override
  Future<List<StockMovementModel>> getMovements({String? ingredientId}) async {
    final filtered = ingredientId == null
        ? List<StockMovementModel>.from(_movements)
        : _movements.where((m) => m.ingredientId == ingredientId).toList();
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<StockMovementModel>.unmodifiable(filtered);
  }

  @override
  Future<IngredientModel> recordStockMovement({
    required String ingredientId,
    required StockMovementType type,
    required double qty,
    required String note,
    DateTime? createdAt,
    bool allowClampToZero = false,
  }) async {
    final existing = _ingredients[ingredientId];
    if (existing == null) {
      throw StockRepositoryException(
        'Bahan baku dengan ID "$ingredientId" tidak ditemukan.',
        code: 'NOT_FOUND',
      );
    }

    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) {
      throw const StockRepositoryException(
        'Catatan mutasi stok wajib diisi.',
        code: 'EMPTY_NOTE',
      );
    }

    double nextStock;
    switch (type) {
      case StockMovementType.stockIn:
        if (qty <= 0) {
          throw const StockRepositoryException(
            'Jumlah stok masuk harus lebih dari 0.',
            code: 'INVALID_QTY',
          );
        }
        nextStock = existing.currentStock + qty;
      case StockMovementType.stockOut:
        if (qty <= 0) {
          throw const StockRepositoryException(
            'Jumlah stok keluar harus lebih dari 0.',
            code: 'INVALID_QTY',
          );
        }
        nextStock = existing.currentStock - qty;
      case StockMovementType.adjustment:
        nextStock = existing.currentStock + qty;
    }

    if (nextStock < 0) {
      if (allowClampToZero) {
        nextStock = 0;
      } else {
        throw const StockRepositoryException(
          'Stok akhir tidak boleh bernilai negatif.',
          code: 'NEGATIVE_STOCK',
        );
      }
    }

    final timestamp = createdAt ?? DateTime.now();
    final updated = existing.copyWith(
      currentStock: nextStock,
      updatedAt: timestamp,
    );
    _ingredients[ingredientId] = updated;

    _movements.add(
      StockMovementModel(
        id: _nextMovementId(),
        ingredientId: ingredientId,
        type: type,
        qty: qty,
        note: trimmedNote,
        createdAt: timestamp,
      ),
    );

    return updated;
  }

  @override
  Future<IngredientModel> adjustStock({
    required String ingredientId,
    required double newStock,
    required String note,
    DateTime? createdAt,
  }) async {
    final existing = _ingredients[ingredientId];
    if (existing == null) {
      throw StockRepositoryException(
        'Bahan baku dengan ID "$ingredientId" tidak ditemukan.',
        code: 'NOT_FOUND',
      );
    }
    if (newStock < 0) {
      throw const StockRepositoryException(
        'Stok hasil opname tidak boleh bernilai negatif.',
        code: 'NEGATIVE_STOCK',
      );
    }

    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) {
      throw const StockRepositoryException(
        'Catatan penyesuaian / opname wajib diisi.',
        code: 'EMPTY_NOTE',
      );
    }

    final delta = newStock - existing.currentStock;
    final timestamp = createdAt ?? DateTime.now();
    final updated = existing.copyWith(
      currentStock: newStock,
      updatedAt: timestamp,
    );
    _ingredients[ingredientId] = updated;

    _movements.add(
      StockMovementModel(
        id: _nextMovementId(),
        ingredientId: ingredientId,
        type: StockMovementType.adjustment,
        qty: delta,
        note: trimmedNote,
        createdAt: timestamp,
      ),
    );

    return updated;
  }

  String _nextMovementId() {
    _movementCounter += 1;
    return 'mov-$_movementCounter';
  }
}
