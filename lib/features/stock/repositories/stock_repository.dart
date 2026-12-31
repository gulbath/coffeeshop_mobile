import '../models/ingredient_model.dart';
import '../models/stock_movement_model.dart';

/// Exception domain untuk kegagalan validasi atau integritas data pada [StockRepository].
class StockRepositoryException implements Exception {
  const StockRepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() =>
      code == null ? 'StockRepositoryException: $message' : 'StockRepositoryException($code): $message';
}

/// Callback untuk memeriksa daftar nama produk yang masih memakai bahan baku tertentu.
typedef IngredientUsageResolver = Future<List<String>> Function(
  String ingredientId,
);

/// Callback yang dipicu ketika `costPerUnit` suatu bahan baku berubah.
typedef IngredientCostChangedCallback = Future<void> Function(
  IngredientModel updatedIngredient,
);

/// Kontrak abstrak lapisan data untuk modul Stok & Bahan Baku.
///
/// Implementasi lokal (in-memory) dapat diganti dengan SQLite, Firebase,
/// maupun REST API tanpa mengubah kode UI maupun logika bisnis.
abstract class StockRepository {
  /// Mengambil seluruh daftar bahan baku (terurut berdasarkan nama).
  Future<List<IngredientModel>> getIngredients();

  /// Mengambil satu bahan baku berdasarkan [id], atau `null` jika tidak ditemukan.
  Future<IngredientModel?> getIngredientById(String id);

  /// Menambahkan bahan baku baru ke inventaris.
  Future<IngredientModel> addIngredient(IngredientModel ingredient);

  /// Memperbarui data bahan baku yang sudah ada.
  ///
  /// Jika `costPerUnit` berubah, implementasi wajib memicu kalkulasi ulang HPP
  /// pada seluruh produk yang menggunakan bahan baku ini.
  Future<IngredientModel> updateIngredient(IngredientModel ingredient);

  /// Menghapus bahan baku berdasarkan [id].
  ///
  /// Wajib melempar [StockRepositoryException] apabila bahan baku masih
  /// dipakai pada resep produk mana pun.
  Future<void> deleteIngredient(String id);

  /// Mengambil riwayat mutasi stok (opsional difilter berdasarkan [ingredientId]),
  /// terurut dari yang paling baru.
  Future<List<StockMovementModel>> getMovements({String? ingredientId});

  /// Mencatat mutasi stok (`stockIn`, `stockOut`, atau `adjustment`) sekaligus
  /// memperbarui `currentStock` bahan baku terkait.
  ///
  /// - Untuk `stockIn` dan `stockOut`, [qty] harus `> 0`.
  /// - Jika [allowClampToZero] bernilai `false` (default), stok hasil akhir
  ///   tidak boleh negatif dan akan melempar [StockRepositoryException].
  Future<IngredientModel> recordStockMovement({
    required String ingredientId,
    required StockMovementType type,
    required double qty,
    required String note,
    DateTime? createdAt,
    bool allowClampToZero = false,
  });

  /// Melakukan penyesuaian / stock opname dengan menetapkan stok fisik baru [newStock].
  ///
  /// Memvalidasi bahwa `newStock >= 0` dan [note] tidak kosong, lalu mencatat
  /// mutasi bertipe [StockMovementType.adjustment] sebesar selisih stok.
  Future<IngredientModel> adjustStock({
    required String ingredientId,
    required double newStock,
    required String note,
    DateTime? createdAt,
  });
}
