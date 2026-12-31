import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../stock/providers/stock_providers.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/recipe_item_model.dart';
import '../repositories/product_repository.dart';
import 'product_repository_provider.dart';

export 'pos_stock_contract.dart';
export 'product_repository_provider.dart';

/// State query pencarian pada tab Produk.
class ProductSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final productSearchQueryProvider =
    NotifierProvider<ProductSearchQueryNotifier, String>(
  ProductSearchQueryNotifier.new,
);

/// State chip filter kategori pada tab Produk (`null` berarti Semua Kategori).
class SelectedCategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void selectCategory(String? categoryId) => state = categoryId;
}

final selectedCategoryFilterProvider =
    NotifierProvider<SelectedCategoryFilterNotifier, String?>(
  SelectedCategoryFilterNotifier.new,
);

/// Notifier reaktif untuk daftar kategori menu LIMA Coffee.
class CategoriesNotifier extends AsyncNotifier<List<CategoryModel>> {
  ProductRepository get _repository => ref.read(productRepositoryProvider);

  @override
  Future<List<CategoryModel>> build() async {
    return _repository.getCategories();
  }

  Future<void> refresh() async {
    state = AsyncData(await _repository.getCategories());
  }

  /// Menambahkan kategori baru.
  Future<CategoryModel> addCategory({
    String? id,
    required String name,
    bool isActive = true,
    int? sortOrder,
  }) async {
    final current = state.asData?.value ?? await _repository.getCategories();
    final nextOrder = sortOrder ??
        (current.isEmpty
            ? 1
            : current
                    .map((c) => c.sortOrder)
                    .reduce((a, b) => a > b ? a : b) +
                1);

    final category = CategoryModel(
      id: id ?? 'cat-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      isActive: isActive,
      sortOrder: nextOrder,
    );

    final created = await _repository.addCategory(category);
    state = AsyncData(await _repository.getCategories());

    emitInventoryActivity(
      ref,
      action: 'category.created',
      module: 'categories',
      entityId: created.id,
      description: 'Menambahkan kategori "${created.name}".',
      metadata: created.toMap(),
    );
    return created;
  }

  /// Memperbarui data kategori.
  Future<CategoryModel> updateCategory(CategoryModel category) async {
    final updated = await _repository.updateCategory(category);
    state = AsyncData(await _repository.getCategories());

    emitInventoryActivity(
      ref,
      action: 'category.updated',
      module: 'categories',
      entityId: updated.id,
      description: 'Memperbarui kategori "${updated.name}".',
      metadata: updated.toMap(),
    );
    return updated;
  }

  /// Mengubah status aktif/nonaktif kategori.
  Future<CategoryModel> toggleCategoryActive(String categoryId) async {
    final existing = await _repository.getCategoryById(categoryId);
    if (existing == null) {
      throw ProductRepositoryException(
        'Kategori dengan ID "$categoryId" tidak ditemukan.',
        code: 'CATEGORY_NOT_FOUND',
      );
    }

    final toggled = await _repository.updateCategory(
      existing.copyWith(isActive: !existing.isActive),
    );
    state = AsyncData(await _repository.getCategories());

    emitInventoryActivity(
      ref,
      action: 'category.toggled',
      module: 'categories',
      entityId: toggled.id,
      description:
          'Mengubah status kategori "${toggled.name}" menjadi ${toggled.isActive ? 'Aktif' : 'Nonaktif'}.',
    );
    return toggled;
  }

  /// Menghapus kategori (otomatis ditolak oleh repository jika masih dipakai produk).
  Future<void> deleteCategory(String categoryId) async {
    final existing = await _repository.getCategoryById(categoryId);
    await _repository.deleteCategory(categoryId);
    state = AsyncData(await _repository.getCategories());

    if (ref.read(selectedCategoryFilterProvider) == categoryId) {
      ref.read(selectedCategoryFilterProvider.notifier).selectCategory(null);
    }

    emitInventoryActivity(
      ref,
      action: 'category.deleted',
      module: 'categories',
      entityId: categoryId,
      description: 'Menghapus kategori "${existing?.name ?? categoryId}".',
    );
  }
}

final categoriesProvider =
    AsyncNotifierProvider<CategoriesNotifier, List<CategoryModel>>(
  CategoriesNotifier.new,
);

/// Notifier reaktif untuk seluruh item resep produk.
class RecipesNotifier extends AsyncNotifier<List<RecipeItemModel>> {
  ProductRepository get _repository => ref.read(productRepositoryProvider);

  @override
  Future<List<RecipeItemModel>> build() async {
    return _repository.getAllRecipes();
  }

  Future<void> refresh() async {
    state = AsyncData(await _repository.getAllRecipes());
  }

  /// Menyimpan daftar bahan resep untuk suatu produk dan otomatis memperbarui HPP produk.
  Future<ProductModel> saveRecipeForProduct({
    required String productId,
    required List<RecipeItemModel> recipeItems,
  }) async {
    final updatedProduct = await _repository.saveRecipeForProduct(
      productId: productId,
      recipeItems: recipeItems,
    );

    state = AsyncData(await _repository.getAllRecipes());
    await ref.read(productsProvider.notifier).refresh();

    emitInventoryActivity(
      ref,
      action: 'recipe.updated',
      module: 'recipes',
      entityId: productId,
      description:
          'Memperbarui resep "${updatedProduct.name}" (${recipeItems.length} bahan, HPP: Rp ${updatedProduct.hpp.round()}).',
      metadata: <String, dynamic>{
        'productId': productId,
        'itemCount': recipeItems.length,
        'hpp': updatedProduct.hpp,
      },
    );
    return updatedProduct;
  }
}

final recipesProvider =
    AsyncNotifierProvider<RecipesNotifier, List<RecipeItemModel>>(
  RecipesNotifier.new,
);

/// Derived provider daftar item resep milik satu produk.
final recipeByProductProvider =
    Provider.family<List<RecipeItemModel>, String>((ref, productId) {
  final allRecipes = ref.watch(recipesProvider).asData?.value;
  if (allRecipes == null) return const <RecipeItemModel>[];
  return allRecipes.where((item) => item.productId == productId).toList();
});

/// Notifier reaktif utama untuk katalog produk LIMA Coffee.
///
/// Mengawasi [stockCostRevisionProvider] sehingga setiap perubahan `costPerUnit`
/// pada modul Stok langsung memperbarui nilai `hpp` dan margin produk di UI.
class ProductsNotifier extends AsyncNotifier<List<ProductModel>> {
  ProductRepository get _repository => ref.read(productRepositoryProvider);

  @override
  Future<List<ProductModel>> build() async {
    ref.watch(stockCostRevisionProvider);
    return _repository.getProducts();
  }

  Future<void> refresh() async {
    state = AsyncData(await _repository.getProducts());
  }

  /// Menambahkan produk baru beserta komposisi resep opsional (HPP dihitung otomatis).
  Future<ProductModel> addProduct({
    String? id,
    required String categoryId,
    required String name,
    required double price,
    double hpp = 0,
    bool isActive = true,
    String? imageUrl,
    List<RecipeItemModel> recipeItems = const <RecipeItemModel>[],
  }) async {
    final productId = id ?? 'prod-${DateTime.now().microsecondsSinceEpoch}';
    final product = ProductModel(
      id: productId,
      categoryId: categoryId,
      name: name.trim(),
      price: price,
      hpp: hpp,
      isActive: isActive,
      imageUrl: imageUrl,
    );

    final created = await _repository.addProduct(
      product,
      recipeItems: recipeItems,
    );

    state = AsyncData(await _repository.getProducts());
    await ref.read(recipesProvider.notifier).refresh();

    emitInventoryActivity(
      ref,
      action: 'product.created',
      module: 'products',
      entityId: created.id,
      description:
          'Menambahkan produk "${created.name}" (harga: Rp ${created.price.round()}, HPP: Rp ${created.hpp.round()}).',
      metadata: created.toMap(),
    );
    return created;
  }

  /// Memperbarui produk dan (opsional) mengganti daftar resepnya.
  Future<ProductModel> updateProduct(
    ProductModel product, {
    List<RecipeItemModel>? recipeItems,
  }) async {
    final updated = await _repository.updateProduct(
      product,
      recipeItems: recipeItems,
    );

    state = AsyncData(await _repository.getProducts());
    if (recipeItems != null) {
      await ref.read(recipesProvider.notifier).refresh();
    }

    emitInventoryActivity(
      ref,
      action: 'product.updated',
      module: 'products',
      entityId: updated.id,
      description:
          'Memperbarui produk "${updated.name}" (harga: Rp ${updated.price.round()}, HPP: Rp ${updated.hpp.round()}).',
      metadata: updated.toMap(),
    );
    return updated;
  }

  /// Mengubah status aktif/nonaktif produk.
  Future<ProductModel> toggleProductActive(String productId) async {
    final existing = await _repository.getProductById(productId);
    if (existing == null) {
      throw ProductRepositoryException(
        'Produk dengan ID "$productId" tidak ditemukan.',
        code: 'PRODUCT_NOT_FOUND',
      );
    }

    final toggled = await _repository.updateProduct(
      existing.copyWith(isActive: !existing.isActive),
    );
    state = AsyncData(await _repository.getProducts());

    emitInventoryActivity(
      ref,
      action: 'product.toggled',
      module: 'products',
      entityId: toggled.id,
      description:
          'Mengubah status produk "${toggled.name}" menjadi ${toggled.isActive ? 'Aktif' : 'Nonaktif'}.',
    );
    return toggled;
  }

  /// Menghapus produk beserta resepnya.
  Future<void> deleteProduct(String productId) async {
    final existing = await _repository.getProductById(productId);
    await _repository.deleteProduct(productId);

    state = AsyncData(await _repository.getProducts());
    await ref.read(recipesProvider.notifier).refresh();

    emitInventoryActivity(
      ref,
      action: 'product.deleted',
      module: 'products',
      entityId: productId,
      description: 'Menghapus produk "${existing?.name ?? productId}".',
    );
  }
}

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, List<ProductModel>>(
  ProductsNotifier.new,
);

/// Peta kategori (`id -> CategoryModel`) untuk lookup nama kategori cepat di kartu produk.
final categoryMapProvider = Provider<Map<String, CategoryModel>>((ref) {
  final categories = ref.watch(categoriesProvider).asData?.value;
  if (categories == null) return const <String, CategoryModel>{};
  return <String, CategoryModel>{
    for (final category in categories) category.id: category,
  };
});

/// Jumlah produk (aktif + nonaktif) per `categoryId` untuk badge di Tab Kategori.
final productCountByCategoryProvider = Provider<Map<String, int>>((ref) {
  final products = ref.watch(productsProvider).asData?.value;
  if (products == null) return const <String, int>{};

  final counts = <String, int>{};
  for (final product in products) {
    counts[product.categoryId] = (counts[product.categoryId] ?? 0) + 1;
  }
  return Map<String, int>.unmodifiable(counts);
});

/// Daftar produk tersaring berdasarkan [productSearchQueryProvider] dan [selectedCategoryFilterProvider].
final filteredProductsProvider = Provider<List<ProductModel>>((ref) {
  final products = ref.watch(productsProvider).asData?.value;
  if (products == null) return const <ProductModel>[];

  final query = ref.watch(productSearchQueryProvider).trim().toLowerCase();
  final selectedCategoryId = ref.watch(selectedCategoryFilterProvider);
  final categoryMap = ref.watch(categoryMapProvider);

  return products.where((product) {
    if (selectedCategoryId != null &&
        product.categoryId != selectedCategoryId) {
      return false;
    }
    if (query.isEmpty) return true;

    final categoryName =
        categoryMap[product.categoryId]?.name.toLowerCase() ?? '';
    return product.name.toLowerCase().contains(query) ||
        categoryName.contains(query);
  }).toList();
});

/// Kontrak Integrasi Tim (Anggota 3 - POS):
/// Daftar produk aktif siap jual untuk katalog layar kasir.
final activeProductsProvider = Provider<List<ProductModel>>((ref) {
  final products = ref.watch(productsProvider).asData?.value;
  if (products == null) return const <ProductModel>[];
  return products.where((product) => product.isActive).toList();
});

/// Kontrak Integrasi Tim (Anggota 1 - Beranda):
/// Jumlah produk yang saat ini berstatus aktif.
final activeProductsCountProvider = Provider<int>((ref) {
  return ref.watch(activeProductsProvider).length;
});
