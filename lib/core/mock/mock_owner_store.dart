import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/owner/catalog/domain/entities/product.dart';
import '../../features/owner/catalog/domain/entities/product_category.dart';
import '../../features/owner/catalog/domain/repositories/catalog_repository.dart';
import '../../features/owner/dashboard/domain/entities/owner_dashboard_summary.dart';
import '../../features/owner/dashboard/domain/repositories/owner_dashboard_repository.dart';
import '../../features/owner/finance/domain/entities/finance_entities.dart';
import '../../features/owner/finance/domain/repositories/finance_repository.dart';
import '../../features/owner/inventory/domain/entities/inventory_entities.dart';
import '../../features/owner/inventory/domain/repositories/inventory_repository.dart';
import '../../features/owner/operations/domain/entities/operations_entities.dart';
import '../../features/owner/operations/domain/repositories/operations_repository.dart';
import '../errors/api_exception.dart';
import '../utils/format_rupiah.dart';

/// In-memory mock store untuk seluruh modul Owner (Tahap 7) saat
/// `--dart-define=USE_MOCK_API=true` aktif pada mode debug.
class MockOwnerStore {
  MockOwnerStore({this.simulatedDelay = const Duration(milliseconds: 180)}) {
    final now = DateTime.now();

    _categories = [
      const ProductCategory(
        id: 1,
        name: 'Coffee',
        description: 'Espresso based & manual brew',
        isActive: true,
        productsCount: 3,
      ),
      const ProductCategory(
        id: 2,
        name: 'Non-Coffee',
        description: 'Matcha, cokelat, dan minuman segar',
        isActive: true,
        productsCount: 2,
      ),
      const ProductCategory(
        id: 3,
        name: 'Pastry',
        description: 'Croissant dan camilan pendamping kopi',
        isActive: false,
        productsCount: 0,
      ),
    ];

    _ingredients = [
      const Ingredient(
        id: 1,
        name: 'Biji Kopi Arabica House Blend',
        unit: IngredientUnit.gram,
        currentStock: 850,
        minStock: 1000,
        costPerUnit: 320,
      ),
      const Ingredient(
        id: 2,
        name: 'Susu Fresh Milk',
        unit: IngredientUnit.ml,
        currentStock: 4200,
        minStock: 2000,
        costPerUnit: 24,
      ),
      const Ingredient(
        id: 3,
        name: 'Sirup Gula Aren',
        unit: IngredientUnit.ml,
        currentStock: 350,
        minStock: 500,
        costPerUnit: 45,
      ),
      const Ingredient(
        id: 4,
        name: 'Bubuk Matcha Ceremonial',
        unit: IngredientUnit.gram,
        currentStock: 600,
        minStock: 200,
        costPerUnit: 550,
      ),
      const Ingredient(
        id: 5,
        name: 'Cup Plastik 16oz + Lid',
        unit: IngredientUnit.pcs,
        currentStock: 140,
        minStock: 50,
        costPerUnit: 950,
      ),
    ];

    _recipes = {
      1: [
        (ingredientId: 1, quantity: 18.0),
        (ingredientId: 2, quantity: 150.0),
        (ingredientId: 3, quantity: 25.0),
        (ingredientId: 5, quantity: 1.0),
      ],
      2: [
        (ingredientId: 1, quantity: 18.0),
        (ingredientId: 5, quantity: 1.0),
      ],
      3: [
        (ingredientId: 1, quantity: 18.0),
        (ingredientId: 2, quantity: 180.0),
        (ingredientId: 5, quantity: 1.0),
      ],
      4: [
        (ingredientId: 4, quantity: 12.0),
        (ingredientId: 2, quantity: 160.0),
        (ingredientId: 5, quantity: 1.0),
      ],
      5: [
        (ingredientId: 2, quantity: 180.0),
        (ingredientId: 3, quantity: 20.0),
        (ingredientId: 5, quantity: 1.0),
      ],
    };

    _products = [
      Product(
        id: 1,
        categoryId: 1,
        categoryName: 'Coffee',
        name: 'Es Kopi Susu Gula Aren',
        sku: 'COF-001',
        price: 24000,
        description: 'Espresso double shot dengan susu segar dan gula aren asli.',
        isAvailable: true,
        isActive: true,
        hasTransactions: true,
        estimatedHpp: _computeRecipeHpp(1),
      ),
      Product(
        id: 2,
        categoryId: 1,
        categoryName: 'Coffee',
        name: 'Iced Americano',
        sku: 'COF-002',
        price: 18000,
        description: 'Espresso Arabica house blend dengan air dingin.',
        isAvailable: true,
        isActive: true,
        hasTransactions: true,
        estimatedHpp: _computeRecipeHpp(2),
      ),
      Product(
        id: 3,
        categoryId: 1,
        categoryName: 'Coffee',
        name: 'Caffe Latte',
        sku: 'COF-003',
        price: 26000,
        description: 'Espresso lembut dengan steamed fresh milk.',
        isAvailable: true,
        isActive: true,
        hasTransactions: false,
        estimatedHpp: _computeRecipeHpp(3),
      ),
      Product(
        id: 4,
        categoryId: 2,
        categoryName: 'Non-Coffee',
        name: 'Matcha Latte',
        sku: 'NCF-001',
        price: 28000,
        description: 'Matcha Jepang creamy dengan susu segar.',
        isAvailable: true,
        isActive: true,
        hasTransactions: true,
        estimatedHpp: _computeRecipeHpp(4),
      ),
      Product(
        id: 5,
        categoryId: 2,
        categoryName: 'Non-Coffee',
        name: 'Aren Fresh Milk',
        sku: 'NCF-002',
        price: 20000,
        description: 'Susu segar dingin dengan sirup gula aren pilihan.',
        isAvailable: false,
        isActive: true,
        hasTransactions: false,
        estimatedHpp: _computeRecipeHpp(5),
      ),
    ];

    _movements = [
      StockMovement(
        id: 1,
        ingredientId: 2,
        ingredientName: 'Susu Fresh Milk',
        unit: IngredientUnit.ml,
        type: StockMovementType.stockIn,
        quantityChange: 3000,
        stockBefore: 1200,
        stockAfter: 4200,
        unitCost: 24,
        reason: 'Restock pagi supplier Greenfields',
        actorName: 'Raka Owner',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      StockMovement(
        id: 2,
        ingredientId: 1,
        ingredientName: 'Biji Kopi Arabica House Blend',
        unit: IngredientUnit.gram,
        type: StockMovementType.sale,
        quantityChange: -180,
        stockBefore: 1030,
        stockAfter: 850,
        reason: 'Penjualan POS (10 cup)',
        actorName: 'Andi Kasir',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      StockMovement(
        id: 3,
        ingredientId: 3,
        ingredientName: 'Sirup Gula Aren',
        unit: IngredientUnit.ml,
        type: StockMovementType.adjustment,
        quantityChange: -50,
        stockBefore: 400,
        stockAfter: 350,
        reason: 'Tumpah saat persiapan bar',
        actorName: 'Raka Owner',
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ];

    _expenseCategories = [
      const ExpenseCategory(id: 1, name: 'Listrik & Air'),
      const ExpenseCategory(id: 2, name: 'Belanja Bahan Tambahan'),
      const ExpenseCategory(id: 3, name: 'Kebersihan & Operasional'),
      const ExpenseCategory(id: 4, name: 'Gaji & Lembur'),
    ];

    _expenses = [
      ExpenseItem(
        id: 1,
        categoryId: 2,
        categoryName: 'Belanja Bahan Tambahan',
        title: 'Es Batu Kristal 4 Bag',
        amount: 60000,
        expenseDate: now,
        notes: 'Pembelian harian pagi',
      ),
      ExpenseItem(
        id: 2,
        categoryId: 3,
        categoryName: 'Kebersihan & Operasional',
        title: 'Tisu & Sabun Cuci Bar',
        amount: 45000,
        expenseDate: now.subtract(const Duration(days: 1)),
        notes: 'Minimarket sebelah kedai',
      ),
      ExpenseItem(
        id: 3,
        categoryId: 1,
        categoryName: 'Listrik & Air',
        title: 'Token Listrik Mingguan',
        amount: 250000,
        expenseDate: now.subtract(const Duration(days: 3)),
      ),
    ];

    _settings = const ShopSettings(
      shopName: 'LIMA',
      address: 'Jl. Kemang Raya No. 24, Jakarta Selatan',
      phone: '0811-2233-4455',
      receiptHeader: 'Freshly Roasted Every Morning',
      receiptFooter: 'Terima kasih telah berkunjung ke LIMA!',
      taxEnabled: true,
      taxPercent: 10,
      discountEnabled: true,
      defaultDiscountPercent: 0,
    );

    _activityLogs = [
      ActivityLogItem(
        id: 1,
        actorName: 'Raka Owner',
        actorRole: 'owner',
        action: 'restock',
        module: 'inventory',
        description: 'Menambah stok Susu Fresh Milk +3.000 ml',
        createdAt: now.subtract(const Duration(hours: 5)),
      ),
      ActivityLogItem(
        id: 2,
        actorName: 'Andi Kasir',
        actorRole: 'worker',
        action: 'create_transaction',
        module: 'transactions',
        description: 'Transaksi INV-20261218-0014 lunas via QRIS (Rp 76.000)',
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      ActivityLogItem(
        id: 3,
        actorName: 'Raka Owner',
        actorRole: 'owner',
        action: 'stock_adjustment',
        module: 'inventory',
        description: 'Penyesuaian stok Sirup Gula Aren (-50 ml): Tumpah di bar',
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ];

    _notifications = [
      AppNotificationItem(
        id: 1,
        title: 'Stok Biji Kopi Menipis',
        body:
            'Biji Kopi Arabica House Blend tersisa 850 gram (minimum 1.000 gram).',
        type: 'low_stock',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
      AppNotificationItem(
        id: 2,
        title: 'Stok Sirup Gula Aren Menipis',
        body: 'Sirup Gula Aren tersisa 350 ml (minimum 500 ml).',
        type: 'low_stock',
        isRead: false,
        createdAt: now.subtract(const Duration(minutes: 30)),
      ),
      AppNotificationItem(
        id: 3,
        title: 'Ringkasan Harian Kemarin Siap',
        body: 'Total pendapatan kemarin Rp 1.420.000 dari 46 transaksi lunas.',
        type: 'report',
        isRead: true,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  final Duration simulatedDelay;
  late List<ProductCategory> _categories;
  late List<Product> _products;
  late List<Ingredient> _ingredients;
  late Map<int, List<({int ingredientId, double quantity})>> _recipes;
  late List<StockMovement> _movements;
  late List<ExpenseCategory> _expenseCategories;
  late List<ExpenseItem> _expenses;
  late ShopSettings _settings;
  late List<ActivityLogItem> _activityLogs;
  late List<AppNotificationItem> _notifications;

  int _nextCategoryId = 10;
  int _nextProductId = 10;
  int _nextIngredientId = 10;
  int _nextMovementId = 10;
  int _nextExpenseCatId = 10;
  int _nextExpenseId = 10;
  int _nextLogId = 10;
  int _nextNotificationId = 10;

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  void _recordLog(String action, String module, String description) {
    _activityLogs.insert(
      0,
      ActivityLogItem(
        id: _nextLogId++,
        actorName: 'Raka Owner',
        actorRole: 'owner',
        action: action,
        module: module,
        description: description,
        createdAt: DateTime.now(),
      ),
    );
  }

  double _computeRecipeHpp(int productId) {
    final entries = _recipes[productId] ?? const [];
    double total = 0;
    for (final entry in entries) {
      final ing = _ingredients
          .where((item) => item.id == entry.ingredientId)
          .firstOrNull;
      if (ing != null) {
        total += ing.costPerUnit * entry.quantity;
      }
    }
    return total;
  }

  void _syncProductCountsAndHpp() {
    _categories = _categories.map((cat) {
      final count = _products.where((p) => p.categoryId == cat.id).length;
      return cat.copyWith(productsCount: count);
    }).toList();

    _products = _products.map((p) {
      final cat = _categories.where((c) => c.id == p.categoryId).firstOrNull;
      return p.copyWith(
        categoryName: cat?.name ?? p.categoryName,
        estimatedHpp: _computeRecipeHpp(p.id),
      );
    }).toList();
  }

  // Dashboard
  Future<OwnerDashboardSummary> getOwnerDashboard() async {
    await _delay();
    final now = DateTime.now();
    final todayExpenses = _expenses
        .where(
          (e) =>
              e.expenseDate.year == now.year &&
              e.expenseDate.month == now.month &&
              e.expenseDate.day == now.day,
        )
        .fold<double>(0, (sum, e) => sum + e.amount);

    const todayRevenue = 1685000.0;
    const estimatedHpp = 590000.0;
    final estimatedNetProfit = todayRevenue - estimatedHpp - todayExpenses;

    final lowStockItems = _ingredients
        .where((i) => i.isLowStock)
        .map(
          (i) => LowStockAlertItem(
            ingredientId: i.id,
            name: i.name,
            currentStock: i.currentStock,
            minStock: i.minStock,
            unit: i.unit.label,
          ),
        )
        .toList();

    return OwnerDashboardSummary(
      todayRevenue: todayRevenue,
      todayTransactions: 42,
      estimatedNetProfit: estimatedNetProfit,
      todayExpenses: todayExpenses,
      activeProductsCount: _products.where((p) => p.isActive).length,
      unreadNotificationsCount: _notifications.where((n) => !n.isRead).length,
      lowStockItems: lowStockItems,
      salesChart: const [
        SalesChartPoint(label: 'Sen', revenue: 1180000, transactionsCount: 31),
        SalesChartPoint(label: 'Sel', revenue: 1320000, transactionsCount: 35),
        SalesChartPoint(label: 'Rab', revenue: 1245000, transactionsCount: 33),
        SalesChartPoint(label: 'Kam', revenue: 1510000, transactionsCount: 40),
        SalesChartPoint(label: 'Jum', revenue: 1840000, transactionsCount: 49),
        SalesChartPoint(label: 'Sab', revenue: 2150000, transactionsCount: 58),
        SalesChartPoint(label: 'Min', revenue: 1685000, transactionsCount: 42),
      ],
      topProducts: const [
        TopProductItem(
          productId: 1,
          name: 'Es Kopi Susu Gula Aren',
          quantitySold: 24,
          revenue: 576000,
        ),
        TopProductItem(
          productId: 4,
          name: 'Matcha Latte',
          quantitySold: 14,
          revenue: 392000,
        ),
        TopProductItem(
          productId: 2,
          name: 'Iced Americano',
          quantitySold: 16,
          revenue: 288000,
        ),
      ],
      recentTransactions: [
        RecentTransactionItem(
          id: 101,
          invoiceNumber: 'INV-20261218-0042',
          totalAmount: 76000,
          paymentMethod: 'qris',
          status: 'paid',
          workerName: 'Andi Kasir',
          createdAt: now.subtract(const Duration(minutes: 12)),
        ),
        RecentTransactionItem(
          id: 100,
          invoiceNumber: 'INV-20261218-0041',
          totalAmount: 42000,
          paymentMethod: 'cash',
          status: 'paid',
          workerName: 'Andi Kasir',
          createdAt: now.subtract(const Duration(minutes: 28)),
        ),
        RecentTransactionItem(
          id: 99,
          invoiceNumber: 'INV-20261218-0040',
          totalAmount: 28000,
          paymentMethod: 'qris',
          status: 'pending',
          workerName: 'Budi Santoso',
          createdAt: now.subtract(const Duration(minutes: 45)),
        ),
      ],
    );
  }

  // Categories
  Future<List<ProductCategory>> getCategories() async {
    await _delay();
    _syncProductCountsAndHpp();
    return List.unmodifiable(_categories);
  }

  Future<ProductCategory> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    await _delay();
    final created = ProductCategory(
      id: _nextCategoryId++,
      name: name.trim(),
      description:
          (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
      isActive: isActive,
      productsCount: 0,
    );
    _categories = [..._categories, created];
    _recordLog('create', 'categories', 'Menambahkan kategori ${created.name}');
    return created;
  }

  Future<ProductCategory> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  }) async {
    await _delay();
    final idx = _categories.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Kategori tidak ditemukan.',
      );
    }
    final updated = _categories[idx].copyWith(
      name: name.trim(),
      description:
          (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
      clearDescription: description == null || description.trim().isEmpty,
      isActive: isActive,
    );
    _categories[idx] = updated;
    _syncProductCountsAndHpp();
    _recordLog('update', 'categories', 'Memperbarui kategori ${updated.name}');
    return updated;
  }

  // Products
  Future<List<Product>> getProducts() async {
    await _delay();
    _syncProductCountsAndHpp();
    return List.unmodifiable(_products);
  }

  Future<Product> createProduct({
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  }) async {
    await _delay();
    final cat = _categories.where((c) => c.id == categoryId).firstOrNull;
    final created = Product(
      id: _nextProductId++,
      categoryId: categoryId,
      categoryName: cat?.name ?? 'Coffee',
      name: name.trim(),
      sku: (sku == null || sku.trim().isEmpty) ? null : sku.trim(),
      price: price,
      description:
          (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
      localImageBytes: image?.bytes,
      isAvailable: isAvailable,
      isActive: true,
      hasTransactions: false,
      estimatedHpp: 0,
    );
    _products = [created, ..._products];
    _syncProductCountsAndHpp();
    _recordLog('create', 'products', 'Menambahkan produk ${created.name}');
    return created;
  }

  Future<Product> updateProduct({
    required int id,
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    required bool isAvailable,
    required bool isActive,
    SelectedUploadImage? image,
  }) async {
    await _delay();
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    final cat = _categories.where((c) => c.id == categoryId).firstOrNull;
    final updated = _products[idx].copyWith(
      categoryId: categoryId,
      categoryName: cat?.name ?? _products[idx].categoryName,
      name: name.trim(),
      sku: (sku == null || sku.trim().isEmpty) ? null : sku.trim(),
      price: price,
      description:
          (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
      clearDescription: description == null || description.trim().isEmpty,
      localImageBytes: image?.bytes ?? _products[idx].localImageBytes,
      isAvailable: isAvailable,
      isActive: isActive,
    );
    _products[idx] = updated;
    _syncProductCountsAndHpp();
    _recordLog('update', 'products', 'Memperbarui produk ${updated.name}');
    return updated;
  }

  Future<Product> toggleProductAvailability({
    required int id,
    required bool isAvailable,
  }) async {
    await _delay();
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    final updated = _products[idx].copyWith(isAvailable: isAvailable);
    _products[idx] = updated;
    return updated;
  }

  Future<Product> deactivateProduct(int id) async {
    await _delay();
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    final updated = _products[idx].copyWith(
      isActive: false,
      isAvailable: false,
    );
    _products[idx] = updated;
    _recordLog(
      'deactivate',
      'products',
      'Menonaktifkan produk ${updated.name}',
    );
    return updated;
  }

  Future<void> deleteProduct(int id) async {
    await _delay();
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    final removed = _products[idx];
    _products = _products.where((p) => p.id != id).toList();
    _recipes.remove(id);
    _syncProductCountsAndHpp();
    _recordLog('delete', 'products', 'Menghapus produk ${removed.name}');
  }

  // Ingredients & Recipes
  Future<List<Ingredient>> getIngredients() async {
    await _delay();
    return List.unmodifiable(_ingredients);
  }

  Future<Ingredient> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) async {
    await _delay();
    final created = Ingredient(
      id: _nextIngredientId++,
      name: name.trim(),
      unit: unit,
      currentStock: currentStock,
      minStock: minStock,
      costPerUnit: costPerUnit,
    );
    _ingredients = [created, ..._ingredients];
    _recordLog(
      'create',
      'ingredients',
      'Menambahkan bahan baku ${created.name}',
    );
    return created;
  }

  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  }) async {
    await _delay();
    final idx = _ingredients.indexWhere((i) => i.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }
    final updated = _ingredients[idx].copyWith(
      name: name.trim(),
      unit: unit,
      minStock: minStock,
      costPerUnit: costPerUnit,
    );
    _ingredients[idx] = updated;
    _syncProductCountsAndHpp();
    _recordLog(
      'update',
      'ingredients',
      'Memperbarui bahan baku ${updated.name}',
    );
    return updated;
  }

  Future<void> deleteIngredient(int id) async {
    await _delay();
    _ingredients = _ingredients.where((i) => i.id != id).toList();
    _recipes.updateAll(
      (_, list) => list.where((e) => e.ingredientId != id).toList(),
    );
    _syncProductCountsAndHpp();
  }

  Future<ProductRecipe> getProductRecipe(int productId) async {
    await _delay();
    final product = _products.where((p) => p.id == productId).firstOrNull;
    if (product == null) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    final rawItems = _recipes[productId] ?? const [];
    final items = <RecipeItem>[];
    for (final entry in rawItems) {
      final ing = _ingredients
          .where((i) => i.id == entry.ingredientId)
          .firstOrNull;
      if (ing != null) {
        items.add(
          RecipeItem(
            ingredientId: ing.id,
            ingredientName: ing.name,
            unit: ing.unit,
            quantity: entry.quantity,
            costPerUnit: ing.costPerUnit,
          ),
        );
      }
    }
    return ProductRecipe(
      productId: product.id,
      productName: product.name,
      sellingPrice: product.price,
      items: items,
    );
  }

  Future<ProductRecipe> saveProductRecipe({
    required int productId,
    required List<({int ingredientId, double quantity})> items,
  }) async {
    await _delay();
    _recipes[productId] = List.of(items);
    _syncProductCountsAndHpp();
    final recipe = await getProductRecipe(productId);
    _recordLog(
      'update_recipe',
      'products',
      'Menyimpan resep ${recipe.productName} (HPP ${FormatRupiah.format(recipe.totalHpp)})',
    );
    return recipe;
  }

  Future<Ingredient> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  }) async {
    await _delay();
    final idx = _ingredients.indexWhere((i) => i.id == ingredientId);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }
    final current = _ingredients[idx];
    final nextStock = current.currentStock + quantity;
    final updated = current.copyWith(
      currentStock: nextStock,
      costPerUnit: unitCost ?? current.costPerUnit,
    );
    _ingredients[idx] = updated;
    _movements = [
      StockMovement(
        id: _nextMovementId++,
        ingredientId: updated.id,
        ingredientName: updated.name,
        unit: updated.unit,
        type: StockMovementType.stockIn,
        quantityChange: quantity,
        stockBefore: current.currentStock,
        stockAfter: nextStock,
        unitCost: unitCost ?? updated.costPerUnit,
        reason: (notes == null || notes.trim().isEmpty)
            ? 'Restock bahan baku'
            : notes.trim(),
        actorName: 'Raka Owner',
        createdAt: DateTime.now(),
      ),
      ..._movements,
    ];
    _syncProductCountsAndHpp();
    _recordLog(
      'restock',
      'inventory',
      'Restock ${updated.name} +${FormatRupiah.formatQuantity(quantity, updated.unit.label)}',
    );
    return updated;
  }

  Future<Ingredient> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  }) async {
    await _delay();
    final idx = _ingredients.indexWhere((i) => i.id == ingredientId);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }
    final current = _ingredients[idx];
    final delta = newStock - current.currentStock;
    final updated = current.copyWith(currentStock: newStock);
    _ingredients[idx] = updated;
    _movements = [
      StockMovement(
        id: _nextMovementId++,
        ingredientId: updated.id,
        ingredientName: updated.name,
        unit: updated.unit,
        type: StockMovementType.adjustment,
        quantityChange: delta,
        stockBefore: current.currentStock,
        stockAfter: newStock,
        reason: reason.trim(),
        actorName: 'Raka Owner',
        createdAt: DateTime.now(),
      ),
      ..._movements,
    ];
    if (updated.isLowStock) {
      _notifications = [
        AppNotificationItem(
          id: _nextNotificationId++,
          title: 'Stok ${updated.name} Kritis',
          body:
              'Stok tersisa ${FormatRupiah.formatQuantity(updated.currentStock, updated.unit.label)} (minimum ${FormatRupiah.formatQuantity(updated.minStock, updated.unit.label)}).',
          type: 'low_stock',
          isRead: false,
          createdAt: DateTime.now(),
        ),
        ..._notifications,
      ];
    }
    _recordLog(
      'stock_adjustment',
      'inventory',
      'Penyesuaian stok ${updated.name} menjadi ${FormatRupiah.formatQuantity(newStock, updated.unit.label)}: ${reason.trim()}',
    );
    return updated;
  }

  Future<List<StockMovement>> getStockMovements({
    StockMovementType? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    await _delay();
    return _movements.where((m) {
      if (type != null && m.type != type) return false;
      if (startDate != null &&
          m.createdAt.isBefore(
            DateTime(startDate.year, startDate.month, startDate.day),
          )) {
        return false;
      }
      if (endDate != null &&
          m.createdAt.isAfter(
            DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59),
          )) {
        return false;
      }
      return true;
    }).toList();
  }

  // Finance
  Future<List<ExpenseCategory>> getExpenseCategories() async {
    await _delay();
    return List.unmodifiable(_expenseCategories);
  }

  Future<ExpenseCategory> createExpenseCategory({required String name}) async {
    await _delay();
    final created = ExpenseCategory(
      id: _nextExpenseCatId++,
      name: name.trim(),
    );
    _expenseCategories = [..._expenseCategories, created];
    return created;
  }

  Future<ExpenseCategory> updateExpenseCategory({
    required int id,
    required String name,
    required bool isActive,
  }) async {
    await _delay();
    final idx = _expenseCategories.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Kategori pengeluaran tidak ditemukan.',
      );
    }
    final updated = _expenseCategories[idx].copyWith(
      name: name.trim(),
      isActive: isActive,
    );
    _expenseCategories[idx] = updated;
    return updated;
  }

  Future<List<ExpenseItem>> getExpenses({
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    await _delay();
    return _expenses.where((e) {
      if (categoryId != null && e.categoryId != categoryId) return false;
      if (startDate != null &&
          e.expenseDate.isBefore(
            DateTime(startDate.year, startDate.month, startDate.day),
          )) {
        return false;
      }
      if (endDate != null &&
          e.expenseDate.isAfter(
            DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59),
          )) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<ExpenseItem> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    await _delay();
    final cat = _expenseCategories.where((c) => c.id == categoryId).firstOrNull;
    final created = ExpenseItem(
      id: _nextExpenseId++,
      categoryId: categoryId,
      categoryName: cat?.name ?? 'Operasional',
      title: title.trim(),
      amount: amount,
      expenseDate: expenseDate,
      notes: (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      localReceiptFileName: receiptImage?.fileName,
    );
    _expenses = [created, ..._expenses];
    _recordLog(
      'create',
      'expenses',
      'Mencatat pengeluaran ${created.title} (${FormatRupiah.format(created.amount)})',
    );
    return created;
  }

  Future<ExpenseItem> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    await _delay();
    final idx = _expenses.indexWhere((e) => e.id == id);
    if (idx == -1) {
      throw const ApiException(
        statusCode: 404,
        message: 'Pengeluaran tidak ditemukan.',
      );
    }
    final cat = _expenseCategories.where((c) => c.id == categoryId).firstOrNull;
    final updated = _expenses[idx].copyWith(
      categoryId: categoryId,
      categoryName: cat?.name ?? _expenses[idx].categoryName,
      title: title.trim(),
      amount: amount,
      expenseDate: expenseDate,
      notes: (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      clearNotes: notes == null || notes.trim().isEmpty,
      localReceiptFileName:
          receiptImage?.fileName ?? _expenses[idx].localReceiptFileName,
    );
    _expenses[idx] = updated;
    return updated;
  }

  Future<void> deleteExpense(int id) async {
    await _delay();
    _expenses = _expenses.where((e) => e.id != id).toList();
  }

  Future<FinancialReport> getFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    await _delay();
    final filteredExpenses = await getExpenses(
      startDate: startDate,
      endDate: endDate,
    );
    final totalExp = filteredExpenses.fold<double>(0, (s, e) => s + e.amount);
    final days = endDate.difference(startDate).inDays.abs() + 1;
    final scale = (days.clamp(1, 31)) / 7.0;

    final paidRevenue = (10930000 * scale).roundToDouble();
    final totalHpp = (paidRevenue * 0.35).roundToDouble();
    final cashTotal = (paidRevenue * 0.42).roundToDouble();
    final qrisTotal = paidRevenue - cashTotal;

    return FinancialReport(
      startDate: startDate,
      endDate: endDate,
      paidRevenue: paidRevenue,
      totalHpp: totalHpp,
      totalExpenses: totalExp,
      totalTransactions: (288 * scale).round(),
      cashTotal: cashTotal,
      cashCount: (121 * scale).round(),
      qrisTotal: qrisTotal,
      qrisCount: (167 * scale).round(),
      salesChart: const [
        SalesChartPoint(label: 'Sen', revenue: 1180000, transactionsCount: 31),
        SalesChartPoint(label: 'Sel', revenue: 1320000, transactionsCount: 35),
        SalesChartPoint(label: 'Rab', revenue: 1245000, transactionsCount: 33),
        SalesChartPoint(label: 'Kam', revenue: 1510000, transactionsCount: 40),
        SalesChartPoint(label: 'Jum', revenue: 1840000, transactionsCount: 49),
        SalesChartPoint(label: 'Sab', revenue: 2150000, transactionsCount: 58),
        SalesChartPoint(label: 'Min', revenue: 1685000, transactionsCount: 42),
      ],
    );
  }

  Future<Uint8List> exportFinancialReportCsv({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final report = await getFinancialReport(
      startDate: startDate,
      endDate: endDate,
    );
    final csv = StringBuffer()
      ..writeln('Metrik,Nilai')
      ..writeln(
        'Periode,"${FormatRupiah.formatApiDate(startDate)} s/d ${FormatRupiah.formatApiDate(endDate)}"',
      )
      ..writeln('Pendapatan Lunas,${report.paidRevenue.round()}')
      ..writeln('HPP,${report.totalHpp.round()}')
      ..writeln('Laba Kotor,${report.grossProfit.round()}')
      ..writeln('Pengeluaran Operasional,${report.totalExpenses.round()}')
      ..writeln('Laba Bersih,${report.netProfit.round()}')
      ..writeln('Tunai,${report.cashTotal.round()}')
      ..writeln('QRIS,${report.qrisTotal.round()}');
    return Uint8List.fromList(utf8.encode(csv.toString()));
  }

  Future<Uint8List> exportFinancialReportPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final report = await getFinancialReport(
      startDate: startDate,
      endDate: endDate,
    );
    final summary =
        'LIMA Financial Report (${FormatRupiah.formatApiDate(startDate)} - ${FormatRupiah.formatApiDate(endDate)})\n'
        'Pendapatan Lunas: ${FormatRupiah.format(report.paidRevenue)}\n'
        'HPP: ${FormatRupiah.format(report.totalHpp)}\n'
        'Laba Kotor: ${FormatRupiah.format(report.grossProfit)}\n'
        'Pengeluaran: ${FormatRupiah.format(report.totalExpenses)}\n'
        'Laba Bersih: ${FormatRupiah.format(report.netProfit)}\n';
    return Uint8List.fromList(utf8.encode('%PDF-1.4\n% $summary\n%%EOF\n'));
  }

  // Operations
  Future<ShopSettings> getShopSettings() async {
    await _delay();
    return _settings;
  }

  Future<ShopSettings> updateShopSettings(ShopSettings settings) async {
    await _delay();
    _settings = settings;
    _recordLog(
      'update_settings',
      'settings',
      'Memperbarui pengaturan kedai (${settings.shopName})',
    );
    return _settings;
  }

  Future<List<ActivityLogItem>> getActivityLogs({String? module}) async {
    await _delay();
    if (module == null || module.isEmpty || module == 'all') {
      return List.unmodifiable(_activityLogs);
    }
    return _activityLogs.where((log) => log.module == module).toList();
  }

  Future<List<AppNotificationItem>> getNotifications() async {
    await _delay();
    return List.unmodifiable(_notifications);
  }

  Future<void> markNotificationRead(int id) async {
    await _delay();
    _notifications = _notifications
        .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
        .toList();
  }

  Future<void> markAllNotificationsRead() async {
    await _delay();
    _notifications =
        _notifications.map((n) => n.copyWith(isRead: true)).toList();
  }
}

final mockOwnerStoreProvider = Provider<MockOwnerStore>((ref) {
  return MockOwnerStore();
});

class MockOwnerDashboardRepository implements OwnerDashboardRepository {
  const MockOwnerDashboardRepository(this._store);
  final MockOwnerStore _store;

  @override
  Future<OwnerDashboardSummary> getOwnerDashboard() =>
      _store.getOwnerDashboard();
}

class MockCatalogRepository implements CatalogRepository {
  const MockCatalogRepository(this._store);
  final MockOwnerStore _store;

  @override
  Future<List<ProductCategory>> getCategories() => _store.getCategories();

  @override
  Future<ProductCategory> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) =>
      _store.createCategory(
        name: name,
        description: description,
        isActive: isActive,
      );

  @override
  Future<ProductCategory> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  }) =>
      _store.updateCategory(
        id: id,
        name: name,
        description: description,
        isActive: isActive,
      );

  @override
  Future<List<Product>> getProducts() => _store.getProducts();

  @override
  Future<Product> createProduct({
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  }) =>
      _store.createProduct(
        categoryId: categoryId,
        name: name,
        price: price,
        sku: sku,
        description: description,
        isAvailable: isAvailable,
        image: image,
      );

  @override
  Future<Product> updateProduct({
    required int id,
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    required bool isAvailable,
    required bool isActive,
    SelectedUploadImage? image,
  }) =>
      _store.updateProduct(
        id: id,
        categoryId: categoryId,
        name: name,
        price: price,
        sku: sku,
        description: description,
        isAvailable: isAvailable,
        isActive: isActive,
        image: image,
      );

  @override
  Future<Product> toggleProductAvailability({
    required int id,
    required bool isAvailable,
  }) =>
      _store.toggleProductAvailability(id: id, isAvailable: isAvailable);

  @override
  Future<Product> deactivateProduct(int id) => _store.deactivateProduct(id);

  @override
  Future<void> deleteProduct(int id) => _store.deleteProduct(id);
}

class MockInventoryRepository implements InventoryRepository {
  const MockInventoryRepository(this._store);
  final MockOwnerStore _store;

  @override
  Future<List<Ingredient>> getIngredients() => _store.getIngredients();

  @override
  Future<Ingredient> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) =>
      _store.createIngredient(
        name: name,
        unit: unit,
        currentStock: currentStock,
        minStock: minStock,
        costPerUnit: costPerUnit,
      );

  @override
  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  }) =>
      _store.updateIngredient(
        id: id,
        name: name,
        unit: unit,
        minStock: minStock,
        costPerUnit: costPerUnit,
      );

  @override
  Future<void> deleteIngredient(int id) => _store.deleteIngredient(id);

  @override
  Future<ProductRecipe> getProductRecipe(int productId) =>
      _store.getProductRecipe(productId);

  @override
  Future<ProductRecipe> saveProductRecipe({
    required int productId,
    required List<({int ingredientId, double quantity})> items,
  }) =>
      _store.saveProductRecipe(productId: productId, items: items);

  @override
  Future<Ingredient> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  }) =>
      _store.restockIngredient(
        ingredientId: ingredientId,
        quantity: quantity,
        unitCost: unitCost,
        notes: notes,
      );

  @override
  Future<Ingredient> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  }) =>
      _store.adjustIngredientStock(
        ingredientId: ingredientId,
        newStock: newStock,
        reason: reason,
      );

  @override
  Future<List<StockMovement>> getStockMovements({
    StockMovementType? type,
    DateTime? startDate,
    DateTime? endDate,
  }) =>
      _store.getStockMovements(
        type: type,
        startDate: startDate,
        endDate: endDate,
      );
}

class MockFinanceRepository implements FinanceRepository {
  const MockFinanceRepository(this._store);
  final MockOwnerStore _store;

  @override
  Future<List<ExpenseCategory>> getExpenseCategories() =>
      _store.getExpenseCategories();

  @override
  Future<ExpenseCategory> createExpenseCategory({required String name}) =>
      _store.createExpenseCategory(name: name);

  @override
  Future<ExpenseCategory> updateExpenseCategory({
    required int id,
    required String name,
    required bool isActive,
  }) =>
      _store.updateExpenseCategory(id: id, name: name, isActive: isActive);

  @override
  Future<List<ExpenseItem>> getExpenses({
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) =>
      _store.getExpenses(
        categoryId: categoryId,
        startDate: startDate,
        endDate: endDate,
      );

  @override
  Future<ExpenseItem> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) =>
      _store.createExpense(
        categoryId: categoryId,
        title: title,
        amount: amount,
        expenseDate: expenseDate,
        notes: notes,
        receiptImage: receiptImage,
      );

  @override
  Future<ExpenseItem> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) =>
      _store.updateExpense(
        id: id,
        categoryId: categoryId,
        title: title,
        amount: amount,
        expenseDate: expenseDate,
        notes: notes,
        receiptImage: receiptImage,
      );

  @override
  Future<void> deleteExpense(int id) => _store.deleteExpense(id);

  @override
  Future<FinancialReport> getFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
  }) =>
      _store.getFinancialReport(startDate: startDate, endDate: endDate);

  @override
  Future<Uint8List> exportFinancialReportPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) =>
      _store.exportFinancialReportPdf(startDate: startDate, endDate: endDate);

  @override
  Future<Uint8List> exportFinancialReportCsv({
    required DateTime startDate,
    required DateTime endDate,
  }) =>
      _store.exportFinancialReportCsv(startDate: startDate, endDate: endDate);
}

class MockOperationsRepository implements OperationsRepository {
  const MockOperationsRepository(this._store);
  final MockOwnerStore _store;

  @override
  Future<ShopSettings> getShopSettings() => _store.getShopSettings();

  @override
  Future<ShopSettings> updateShopSettings(ShopSettings settings) =>
      _store.updateShopSettings(settings);

  @override
  Future<List<ActivityLogItem>> getActivityLogs({String? module}) =>
      _store.getActivityLogs(module: module);

  @override
  Future<List<AppNotificationItem>> getNotifications() =>
      _store.getNotifications();

  @override
  Future<void> markNotificationRead(int id) => _store.markNotificationRead(id);

  @override
  Future<void> markAllNotificationsRead() => _store.markAllNotificationsRead();
}
