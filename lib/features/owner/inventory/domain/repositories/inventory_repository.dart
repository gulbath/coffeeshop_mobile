import '../entities/inventory_entities.dart';

abstract interface class InventoryRepository {
  Future<List<Ingredient>> getIngredients();

  Future<Ingredient> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  });

  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  });

  Future<void> deleteIngredient(int id);

  Future<ProductRecipe> getProductRecipe(int productId);

  Future<ProductRecipe> saveProductRecipe({
    required int productId,
    required List<({int ingredientId, double quantity})> items,
  });

  Future<Ingredient> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  });

  Future<Ingredient> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  });

  Future<List<StockMovement>> getStockMovements({
    StockMovementType? type,
    DateTime? startDate,
    DateTime? endDate,
  });
}
