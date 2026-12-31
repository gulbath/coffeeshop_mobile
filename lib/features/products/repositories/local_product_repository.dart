import '../../stock/models/ingredient_model.dart';
import '../../stock/repositories/local_stock_repository.dart';
import '../../stock/repositories/stock_repository.dart';
import '../models/category_model.dart';
import '../models/hpp_calculator.dart';
import '../models/product_model.dart';
import '../models/recipe_item_model.dart';
import 'product_repository.dart';

/// Implementasi in-memory [ProductRepository] dengan seed data realistis LIMA Coffee
/// serta penegakan aturan integritas kategori, resep, dan sinkronisasi HPP otomatis.
class LocalProductRepository implements ProductRepository {
  LocalProductRepository({
    required this._stockRepository,
    List<CategoryModel>? initialCategories,
    List<ProductModel>? initialProducts,
    List<RecipeItemModel>? initialRecipes,
  }) {
    final seedCategories = initialCategories ?? buildDefaultSeedCategories();
    for (final category in seedCategories) {
      _categories[category.id] = category;
    }

    final seedRecipes = initialRecipes ?? buildDefaultSeedRecipes();
    for (final item in seedRecipes) {
      _recipesByProduct
          .putIfAbsent(item.productId, () => <RecipeItemModel>[])
          .add(item);
    }

    final ingredientMap = _stockRepository is LocalStockRepository
        ? _stockRepository.currentIngredientMap
        : const <String, IngredientModel>{};

    final seedProducts = initialProducts ?? buildDefaultSeedProducts();
    for (final product in seedProducts) {
      final productRecipes = _recipesByProduct[product.id] ?? const [];
      final computedHpp = productRecipes.isNotEmpty && ingredientMap.isNotEmpty
          ? HppCalculator.calculateTotalHpp(
              recipeItems: productRecipes,
              ingredientMap: ingredientMap,
            )
          : product.hpp;
      _products[product.id] = product.copyWith(hpp: computedHpp);
    }

    // Hubungkan otomatis aturan integritas 2b (tolak hapus bahan terpakai)
    // dan 2c (re-kalkulasi HPP produk saat costPerUnit berubah) ke LocalStockRepository.
    if (_stockRepository is LocalStockRepository) {
      _stockRepository.bindProductIntegrityHooks(
        findProductNamesUsingIngredient: (ingredientId) async {
          final affected = await getProductsUsingIngredient(ingredientId);
          return affected.map((p) => p.name).toList();
        },
        onIngredientCostChanged: (updatedIngredient) async {
          await recalculateHppForIngredient(updatedIngredient.id);
        },
      );
    }
  }

  final StockRepository _stockRepository;
  final Map<String, CategoryModel> _categories = <String, CategoryModel>{};
  final Map<String, ProductModel> _products = <String, ProductModel>{};
  final Map<String, List<RecipeItemModel>> _recipesByProduct =
      <String, List<RecipeItemModel>>{};

  /// Seed data awal kategori menu LIMA Coffee.
  static List<CategoryModel> buildDefaultSeedCategories() {
    return const <CategoryModel>[
      CategoryModel(
        id: 'cat-coffee',
        name: 'Coffee',
        isActive: true,
        sortOrder: 1,
      ),
      CategoryModel(
        id: 'cat-non-coffee',
        name: 'Non-Coffee',
        isActive: true,
        sortOrder: 2,
      ),
      CategoryModel(
        id: 'cat-signature',
        name: 'Signature',
        isActive: true,
        sortOrder: 3,
      ),
      CategoryModel(
        id: 'cat-seasonal',
        name: 'Seasonal',
        isActive: false,
        sortOrder: 4,
      ),
    ];
  }

  /// Seed data awal produk LIMA Coffee (nilai HPP akan dihitung otomatis dari resep saat inisialisasi).
  static List<ProductModel> buildDefaultSeedProducts() {
    return const <ProductModel>[
      ProductModel(
        id: 'prod-espresso',
        categoryId: 'cat-coffee',
        name: 'Espresso',
        price: 18000,
        hpp: 0,
        isActive: true,
      ),
      ProductModel(
        id: 'prod-aren-latte',
        categoryId: 'cat-signature',
        name: 'Aren Latte',
        price: 28000,
        hpp: 0,
        isActive: true,
      ),
      ProductModel(
        id: 'prod-matcha-latte',
        categoryId: 'cat-non-coffee',
        name: 'Matcha Latte',
        price: 30000,
        hpp: 0,
        isActive: true,
      ),
      ProductModel(
        id: 'prod-caffe-latte',
        categoryId: 'cat-coffee',
        name: 'Caffe Latte',
        price: 26000,
        hpp: 0,
        isActive: true,
      ),
      ProductModel(
        id: 'prod-iced-choco',
        categoryId: 'cat-non-coffee',
        name: 'Iced Chocolate',
        price: 25000,
        hpp: 0,
        isActive: true,
      ),
      ProductModel(
        id: 'prod-oat-latte',
        categoryId: 'cat-signature',
        name: 'Oat Latte',
        price: 34000,
        hpp: 0,
        isActive: false,
      ),
    ];
  }

  /// Seed data awal resep per produk yang merujuk ke ID bahan pada `LocalStockRepository`.
  static List<RecipeItemModel> buildDefaultSeedRecipes() {
    return const <RecipeItemModel>[
      // Espresso: 18 gr Arabika + 1 Cup
      RecipeItemModel(
        id: 'rec-001',
        productId: 'prod-espresso',
        ingredientId: 'ing-arabika',
        quantityUsed: 18,
      ),
      RecipeItemModel(
        id: 'rec-002',
        productId: 'prod-espresso',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),

      // Aren Latte: 18 gr Arabika + 150 ml Susu UHT + 25 ml Sirup Gula Aren + 1 Cup
      RecipeItemModel(
        id: 'rec-003',
        productId: 'prod-aren-latte',
        ingredientId: 'ing-arabika',
        quantityUsed: 18,
      ),
      RecipeItemModel(
        id: 'rec-004',
        productId: 'prod-aren-latte',
        ingredientId: 'ing-susu-uht',
        quantityUsed: 150,
      ),
      RecipeItemModel(
        id: 'rec-005',
        productId: 'prod-aren-latte',
        ingredientId: 'ing-gula-aren',
        quantityUsed: 25,
      ),
      RecipeItemModel(
        id: 'rec-006',
        productId: 'prod-aren-latte',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),

      // Matcha Latte: 6 gr Matcha + 180 ml Susu UHT + 15 ml Gula Cair + 1 Cup
      RecipeItemModel(
        id: 'rec-007',
        productId: 'prod-matcha-latte',
        ingredientId: 'ing-matcha',
        quantityUsed: 6,
      ),
      RecipeItemModel(
        id: 'rec-008',
        productId: 'prod-matcha-latte',
        ingredientId: 'ing-susu-uht',
        quantityUsed: 180,
      ),
      RecipeItemModel(
        id: 'rec-009',
        productId: 'prod-matcha-latte',
        ingredientId: 'ing-gula-cair',
        quantityUsed: 15,
      ),
      RecipeItemModel(
        id: 'rec-010',
        productId: 'prod-matcha-latte',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),

      // Caffe Latte: 18 gr Arabika + 180 ml Susu UHT + 1 Cup
      RecipeItemModel(
        id: 'rec-011',
        productId: 'prod-caffe-latte',
        ingredientId: 'ing-arabika',
        quantityUsed: 18,
      ),
      RecipeItemModel(
        id: 'rec-012',
        productId: 'prod-caffe-latte',
        ingredientId: 'ing-susu-uht',
        quantityUsed: 180,
      ),
      RecipeItemModel(
        id: 'rec-013',
        productId: 'prod-caffe-latte',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),

      // Iced Chocolate: 25 gr Cokelat + 150 ml Susu UHT + 20 ml Gula Cair + 1 Cup
      RecipeItemModel(
        id: 'rec-014',
        productId: 'prod-iced-choco',
        ingredientId: 'ing-cokelat',
        quantityUsed: 25,
      ),
      RecipeItemModel(
        id: 'rec-015',
        productId: 'prod-iced-choco',
        ingredientId: 'ing-susu-uht',
        quantityUsed: 150,
      ),
      RecipeItemModel(
        id: 'rec-016',
        productId: 'prod-iced-choco',
        ingredientId: 'ing-gula-cair',
        quantityUsed: 20,
      ),
      RecipeItemModel(
        id: 'rec-017',
        productId: 'prod-iced-choco',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),

      // Oat Latte (nonaktif): 18 gr Arabika + 160 ml Oat Milk + 1 Cup
      RecipeItemModel(
        id: 'rec-018',
        productId: 'prod-oat-latte',
        ingredientId: 'ing-arabika',
        quantityUsed: 18,
      ),
      RecipeItemModel(
        id: 'rec-019',
        productId: 'prod-oat-latte',
        ingredientId: 'ing-oat-milk',
        quantityUsed: 160,
      ),
      RecipeItemModel(
        id: 'rec-020',
        productId: 'prod-oat-latte',
        ingredientId: 'ing-cup-12oz',
        quantityUsed: 1,
      ),
    ];
  }

  // ---- Kategori ----

  @override
  Future<List<CategoryModel>> getCategories() async {
    final list = _categories.values.toList()
      ..sort((a, b) {
        final orderCmp = a.sortOrder.compareTo(b.sortOrder);
        if (orderCmp != 0) return orderCmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return List<CategoryModel>.unmodifiable(list);
  }

  @override
  Future<CategoryModel?> getCategoryById(String id) async {
    return _categories[id];
  }

  @override
  Future<CategoryModel> addCategory(CategoryModel category) async {
    final trimmedName = category.name.trim();
    if (trimmedName.isEmpty) {
      throw const ProductRepositoryException(
        'Nama kategori wajib diisi.',
        code: 'INVALID_CATEGORY_NAME',
      );
    }
    if (_categories.containsKey(category.id)) {
      throw ProductRepositoryException(
        'Kategori dengan ID "${category.id}" sudah terdaftar.',
        code: 'DUPLICATE_CATEGORY_ID',
      );
    }
    final hasDuplicateName = _categories.values.any(
      (c) => c.name.toLowerCase() == trimmedName.toLowerCase(),
    );
    if (hasDuplicateName) {
      throw ProductRepositoryException(
        'Kategori "$trimmedName" sudah ada.',
        code: 'DUPLICATE_CATEGORY_NAME',
      );
    }

    final normalized = category.copyWith(name: trimmedName);
    _categories[normalized.id] = normalized;
    return normalized;
  }

  @override
  Future<CategoryModel> updateCategory(CategoryModel category) async {
    if (!_categories.containsKey(category.id)) {
      throw ProductRepositoryException(
        'Kategori dengan ID "${category.id}" tidak ditemukan.',
        code: 'CATEGORY_NOT_FOUND',
      );
    }

    final trimmedName = category.name.trim();
    if (trimmedName.isEmpty) {
      throw const ProductRepositoryException(
        'Nama kategori wajib diisi.',
        code: 'INVALID_CATEGORY_NAME',
      );
    }

    final hasDuplicateName = _categories.values.any(
      (c) =>
          c.id != category.id &&
          c.name.toLowerCase() == trimmedName.toLowerCase(),
    );
    if (hasDuplicateName) {
      throw ProductRepositoryException(
        'Kategori "$trimmedName" sudah digunakan.',
        code: 'DUPLICATE_CATEGORY_NAME',
      );
    }

    final updated = category.copyWith(name: trimmedName);
    _categories[updated.id] = updated;
    return updated;
  }

  @override
  Future<void> deleteCategory(String id) async {
    final existing = _categories[id];
    if (existing == null) {
      throw ProductRepositoryException(
        'Kategori dengan ID "$id" tidak ditemukan.',
        code: 'CATEGORY_NOT_FOUND',
      );
    }

    // Aturan integritas 2a: tolak hapus kategori jika masih dipakai produk aktif maupun nonaktif.
    final linkedProducts =
        _products.values.where((product) => product.categoryId == id).toList();
    if (linkedProducts.isNotEmpty) {
      throw ProductRepositoryException(
        'Kategori "${existing.name}" tidak dapat dihapus karena masih digunakan oleh ${linkedProducts.length} produk (aktif/nonaktif).',
        code: 'CATEGORY_IN_USE',
      );
    }

    _categories.remove(id);
  }

  // ---- Produk ----

  @override
  Future<List<ProductModel>> getProducts({
    String? categoryId,
    bool? isActive,
  }) async {
    final filtered = _products.values.where((product) {
      if (categoryId != null && product.categoryId != categoryId) {
        return false;
      }
      if (isActive != null && product.isActive != isActive) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return List<ProductModel>.unmodifiable(filtered);
  }

  @override
  Future<ProductModel?> getProductById(String id) async {
    return _products[id];
  }

  @override
  Future<ProductModel> addProduct(
    ProductModel product, {
    List<RecipeItemModel> recipeItems = const <RecipeItemModel>[],
  }) async {
    _validateProductInput(product);

    if (_products.containsKey(product.id)) {
      throw ProductRepositoryException(
        'Produk dengan ID "${product.id}" sudah terdaftar.',
        code: 'DUPLICATE_PRODUCT_ID',
      );
    }

    final normalizedRecipes = _normalizeAndValidateRecipes(
      productId: product.id,
      recipeItems: recipeItems,
    );

    final ingredientMap = await _loadIngredientMap();
    final computedHpp = normalizedRecipes.isNotEmpty
        ? HppCalculator.calculateTotalHpp(
            recipeItems: normalizedRecipes,
            ingredientMap: ingredientMap,
          )
        : product.hpp;

    final saved = product.copyWith(
      name: product.name.trim(),
      hpp: computedHpp,
    );

    _products[saved.id] = saved;
    _recipesByProduct[saved.id] = normalizedRecipes;
    return saved;
  }

  @override
  Future<ProductModel> updateProduct(
    ProductModel product, {
    List<RecipeItemModel>? recipeItems,
  }) async {
    if (!_products.containsKey(product.id)) {
      throw ProductRepositoryException(
        'Produk dengan ID "${product.id}" tidak ditemukan.',
        code: 'PRODUCT_NOT_FOUND',
      );
    }

    _validateProductInput(product);

    final effectiveRecipes = recipeItems != null
        ? _normalizeAndValidateRecipes(
            productId: product.id,
            recipeItems: recipeItems,
          )
        : (_recipesByProduct[product.id] ?? const <RecipeItemModel>[]);

    final ingredientMap = await _loadIngredientMap();
    final computedHpp = effectiveRecipes.isNotEmpty
        ? HppCalculator.calculateTotalHpp(
            recipeItems: effectiveRecipes,
            ingredientMap: ingredientMap,
          )
        : product.hpp;

    final updated = product.copyWith(
      name: product.name.trim(),
      hpp: computedHpp,
    );

    _products[updated.id] = updated;
    if (recipeItems != null) {
      _recipesByProduct[updated.id] = effectiveRecipes;
    }
    return updated;
  }

  @override
  Future<void> deleteProduct(String id) async {
    if (!_products.containsKey(id)) {
      throw ProductRepositoryException(
        'Produk dengan ID "$id" tidak ditemukan.',
        code: 'PRODUCT_NOT_FOUND',
      );
    }
    _products.remove(id);
    _recipesByProduct.remove(id);
  }

  // ---- Resep & Sinkronisasi HPP ----

  @override
  Future<List<RecipeItemModel>> getRecipeByProductId(String productId) async {
    final items = _recipesByProduct[productId] ?? const <RecipeItemModel>[];
    return List<RecipeItemModel>.unmodifiable(items);
  }

  @override
  Future<List<RecipeItemModel>> getAllRecipes() async {
    final all = _recipesByProduct.values.expand((items) => items).toList();
    return List<RecipeItemModel>.unmodifiable(all);
  }

  @override
  Future<bool> isIngredientUsedInAnyRecipe(String ingredientId) async {
    return _recipesByProduct.values.any(
      (items) => items.any((item) => item.ingredientId == ingredientId),
    );
  }

  @override
  Future<List<ProductModel>> getProductsUsingIngredient(
    String ingredientId,
  ) async {
    final result = <ProductModel>[];
    for (final entry in _recipesByProduct.entries) {
      final usesIngredient =
          entry.value.any((item) => item.ingredientId == ingredientId);
      if (usesIngredient) {
        final product = _products[entry.key];
        if (product != null) {
          result.add(product);
        }
      }
    }
    result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List<ProductModel>.unmodifiable(result);
  }

  @override
  Future<ProductModel> saveRecipeForProduct({
    required String productId,
    required List<RecipeItemModel> recipeItems,
  }) async {
    final existing = _products[productId];
    if (existing == null) {
      throw ProductRepositoryException(
        'Produk dengan ID "$productId" tidak ditemukan.',
        code: 'PRODUCT_NOT_FOUND',
      );
    }

    final normalizedRecipes = _normalizeAndValidateRecipes(
      productId: productId,
      recipeItems: recipeItems,
    );

    final ingredientMap = await _loadIngredientMap();
    final updatedHpp = HppCalculator.calculateTotalHpp(
      recipeItems: normalizedRecipes,
      ingredientMap: ingredientMap,
    );

    _recipesByProduct[productId] = normalizedRecipes;
    final updatedProduct = existing.copyWith(hpp: updatedHpp);
    _products[productId] = updatedProduct;
    return updatedProduct;
  }

  @override
  Future<List<ProductModel>> recalculateHppForIngredient(
    String ingredientId,
  ) async {
    final affectedProducts = await getProductsUsingIngredient(ingredientId);
    if (affectedProducts.isEmpty) {
      return const <ProductModel>[];
    }

    final ingredientMap = await _loadIngredientMap();
    final updatedList = <ProductModel>[];

    for (final product in affectedProducts) {
      final recipes = _recipesByProduct[product.id] ?? const <RecipeItemModel>[];
      final newHpp = HppCalculator.calculateTotalHpp(
        recipeItems: recipes,
        ingredientMap: ingredientMap,
      );
      final updated = product.copyWith(hpp: newHpp);
      _products[product.id] = updated;
      updatedList.add(updated);
    }

    return List<ProductModel>.unmodifiable(updatedList);
  }

  @override
  Future<List<ProductModel>> recalculateAllProductHpp() async {
    final ingredientMap = await _loadIngredientMap();
    final updatedList = <ProductModel>[];

    for (final product in _products.values.toList()) {
      final recipes = _recipesByProduct[product.id] ?? const <RecipeItemModel>[];
      final newHpp = recipes.isNotEmpty
          ? HppCalculator.calculateTotalHpp(
              recipeItems: recipes,
              ingredientMap: ingredientMap,
            )
          : product.hpp;
      final updated = product.copyWith(hpp: newHpp);
      _products[product.id] = updated;
      updatedList.add(updated);
    }

    return List<ProductModel>.unmodifiable(updatedList);
  }

  // ---- Helper Internal ----

  void _validateProductInput(ProductModel product) {
    if (product.name.trim().isEmpty) {
      throw const ProductRepositoryException(
        'Nama produk wajib diisi.',
        code: 'INVALID_PRODUCT_NAME',
      );
    }
    if (product.price < 0) {
      throw const ProductRepositoryException(
        'Harga jual produk tidak boleh bernilai negatif.',
        code: 'NEGATIVE_PRICE',
      );
    }
    if (!_categories.containsKey(product.categoryId)) {
      throw ProductRepositoryException(
        'Kategori dengan ID "${product.categoryId}" tidak ditemukan.',
        code: 'CATEGORY_NOT_FOUND',
      );
    }
  }

  List<RecipeItemModel> _normalizeAndValidateRecipes({
    required String productId,
    required List<RecipeItemModel> recipeItems,
  }) {
    final seenIngredientIds = <String>{};
    final normalized = <RecipeItemModel>[];

    for (final item in recipeItems) {
      if (item.quantityUsed <= 0) {
        throw const ProductRepositoryException(
          'Takaran bahan resep harus lebih dari 0.',
          code: 'INVALID_RECIPE_QTY',
        );
      }
      if (!seenIngredientIds.add(item.ingredientId)) {
        throw ProductRepositoryException(
          'Bahan baku dengan ID "${item.ingredientId}" tidak boleh duplikat dalam satu resep.',
          code: 'DUPLICATE_RECIPE_INGREDIENT',
        );
      }
      normalized.add(item.copyWith(productId: productId));
    }

    return normalized;
  }

  Future<Map<String, IngredientModel>> _loadIngredientMap() async {
    final ingredients = await _stockRepository.getIngredients();
    return <String, IngredientModel>{
      for (final ingredient in ingredients) ingredient.id: ingredient,
    };
  }
}
