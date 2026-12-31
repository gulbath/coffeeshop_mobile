import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/recipe_item_model.dart';

/// Exception domain untuk kegagalan validasi atau integritas data pada [ProductRepository].
class ProductRepositoryException implements Exception {
  const ProductRepositoryException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => code == null
      ? 'ProductRepositoryException: $message'
      : 'ProductRepositoryException($code): $message';
}

/// Kontrak abstrak lapisan data untuk modul Katalog Produk, Kategori, dan Resep HPP.
///
/// Implementasi lokal (in-memory) dapat diganti dengan SQLite, Firebase,
/// maupun REST API tanpa mengubah kode UI maupun logika bisnis.
abstract class ProductRepository {
  // ---- Kategori ----

  /// Mengambil seluruh kategori terurut berdasarkan `sortOrder` lalu `name`.
  Future<List<CategoryModel>> getCategories();

  /// Mengambil satu kategori berdasarkan [id], atau `null` jika tidak ditemukan.
  Future<CategoryModel?> getCategoryById(String id);

  /// Menambahkan kategori baru.
  Future<CategoryModel> addCategory(CategoryModel category);

  /// Memperbarui data kategori (nama, status aktif/nonaktif, urutan).
  Future<CategoryModel> updateCategory(CategoryModel category);

  /// Menghapus kategori berdasarkan [id].
  ///
  /// Wajib melempar [ProductRepositoryException] apabila kategori masih dipakai
  /// oleh produk mana pun (baik aktif maupun nonaktif).
  Future<void> deleteCategory(String id);

  // ---- Produk ----

  /// Mengambil daftar produk (opsional difilter berdasarkan [categoryId] atau [isActive]).
  Future<List<ProductModel>> getProducts({
    String? categoryId,
    bool? isActive,
  });

  /// Mengambil satu produk berdasarkan [id], atau `null` jika tidak ditemukan.
  Future<ProductModel?> getProductById(String id);

  /// Menambahkan produk baru beserta daftar bahan resep opsional [recipeItems].
  ///
  /// Jika [recipeItems] tidak kosong, nilai `hpp` produk akan dihitung otomatis.
  Future<ProductModel> addProduct(
    ProductModel product, {
    List<RecipeItemModel> recipeItems = const <RecipeItemModel>[],
  });

  /// Memperbarui produk. Jika [recipeItems] diberikan, komposisi resep produk
  /// akan diperbarui dan `hpp` dihitung ulang secara otomatis.
  Future<ProductModel> updateProduct(
    ProductModel product, {
    List<RecipeItemModel>? recipeItems,
  });

  /// Menghapus produk beserta seluruh item resep yang terhubung dengannya.
  Future<void> deleteProduct(String id);

  // ---- Resep & Sinkronisasi HPP ----

  /// Mengambil daftar item resep milik produk [productId].
  Future<List<RecipeItemModel>> getRecipeByProductId(String productId);

  /// Mengambil seluruh item resep di semua produk.
  Future<List<RecipeItemModel>> getAllRecipes();

  /// Memeriksa apakah bahan baku [ingredientId] masih dipakai pada resep produk mana pun.
  Future<bool> isIngredientUsedInAnyRecipe(String ingredientId);

  /// Mengembalikan daftar produk yang resepnya menggunakan [ingredientId].
  Future<List<ProductModel>> getProductsUsingIngredient(String ingredientId);

  /// Menyimpan (mengganti) daftar item resep untuk [productId] sekaligus
  /// menghitung ulang dan memperbarui nilai `hpp` produk terkait.
  Future<ProductModel> saveRecipeForProduct({
    required String productId,
    required List<RecipeItemModel> recipeItems,
  });

  /// Menghitung ulang dan memperbarui nilai `hpp` seluruh produk yang memakai
  /// bahan baku [ingredientId] (dipicu otomatis saat `costPerUnit` berubah).
  Future<List<ProductModel>> recalculateHppForIngredient(String ingredientId);

  /// Menghitung ulang nilai `hpp` seluruh produk berdasarkan harga bahan terkini.
  Future<List<ProductModel>> recalculateAllProductHpp();
}
