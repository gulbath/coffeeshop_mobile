enum IngredientUnit {
  gram,
  ml,
  pcs;

  String get value => switch (this) {
        IngredientUnit.gram => 'gram',
        IngredientUnit.ml => 'ml',
        IngredientUnit.pcs => 'pcs',
      };

  String get label => switch (this) {
        IngredientUnit.gram => 'gram',
        IngredientUnit.ml => 'ml',
        IngredientUnit.pcs => 'pcs',
      };

  static IngredientUnit parse(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'ml' => IngredientUnit.ml,
      'pcs' => IngredientUnit.pcs,
      _ => IngredientUnit.gram,
    };
  }
}

class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.unit,
    required this.currentStock,
    required this.minStock,
    required this.costPerUnit,
  });

  final int id;
  final String name;
  final IngredientUnit unit;
  final double currentStock;
  final double minStock;
  final double costPerUnit;

  bool get isLowStock => currentStock <= minStock;
  bool get isOutOfStock => currentStock <= 0;

  Ingredient copyWith({
    int? id,
    String? name,
    IngredientUnit? unit,
    double? currentStock,
    double? minStock,
    double? costPerUnit,
  }) {
    return Ingredient(
      id: id ?? this.id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      currentStock: currentStock ?? this.currentStock,
      minStock: minStock ?? this.minStock,
      costPerUnit: costPerUnit ?? this.costPerUnit,
    );
  }
}

class RecipeItem {
  const RecipeItem({
    required this.ingredientId,
    required this.ingredientName,
    required this.unit,
    required this.quantity,
    required this.costPerUnit,
  });

  final int ingredientId;
  final String ingredientName;
  final IngredientUnit unit;
  final double quantity;
  final double costPerUnit;

  double get lineCost => quantity * costPerUnit;

  RecipeItem copyWith({
    int? ingredientId,
    String? ingredientName,
    IngredientUnit? unit,
    double? quantity,
    double? costPerUnit,
  }) {
    return RecipeItem(
      ingredientId: ingredientId ?? this.ingredientId,
      ingredientName: ingredientName ?? this.ingredientName,
      unit: unit ?? this.unit,
      quantity: quantity ?? this.quantity,
      costPerUnit: costPerUnit ?? this.costPerUnit,
    );
  }
}

class ProductRecipe {
  const ProductRecipe({
    required this.productId,
    required this.productName,
    required this.sellingPrice,
    required this.items,
  });

  final int productId;
  final String productName;
  final double sellingPrice;
  final List<RecipeItem> items;

  double get totalHpp =>
      items.fold<double>(0, (sum, item) => sum + item.lineCost);

  double get grossMargin => sellingPrice - totalHpp;

  double get grossMarginPercent =>
      sellingPrice <= 0 ? 0 : (grossMargin / sellingPrice) * 100;
}

enum StockMovementType {
  stockIn,
  sale,
  adjustment;

  String get value => switch (this) {
        StockMovementType.stockIn => 'stock_in',
        StockMovementType.sale => 'sale',
        StockMovementType.adjustment => 'adjustment',
      };

  String get label => switch (this) {
        StockMovementType.stockIn => 'Restock',
        StockMovementType.sale => 'Penjualan',
        StockMovementType.adjustment => 'Penyesuaian',
      };

  static StockMovementType parse(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'stock_in' || 'restock' || 'in' => StockMovementType.stockIn,
      'sale' || 'sales' || 'out' => StockMovementType.sale,
      _ => StockMovementType.adjustment,
    };
  }
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.ingredientId,
    required this.ingredientName,
    required this.unit,
    required this.type,
    required this.quantityChange,
    required this.stockBefore,
    required this.stockAfter,
    required this.createdAt,
    this.unitCost,
    this.reason,
    this.actorName,
  });

  final int id;
  final int ingredientId;
  final String ingredientName;
  final IngredientUnit unit;
  final StockMovementType type;
  final double quantityChange;
  final double stockBefore;
  final double stockAfter;
  final double? unitCost;
  final String? reason;
  final String? actorName;
  final DateTime createdAt;
}
