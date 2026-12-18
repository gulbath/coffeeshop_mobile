import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/inventory_entities.dart';

class IngredientModel extends Ingredient {
  const IngredientModel({
    required super.id,
    required super.name,
    required super.unit,
    required super.currentStock,
    required super.minStock,
    required super.costPerUnit,
  });

  factory IngredientModel.fromJson(Map<String, dynamic> json) {
    return IngredientModel(
      id: JsonParsers.parseInt(json['id']),
      name: (json['name'] ?? '').toString().trim(),
      unit: IngredientUnit.parse(json['unit']?.toString()),
      currentStock: JsonParsers.parseDouble(
        json['current_stock'] ?? json['stock'],
      ),
      minStock: JsonParsers.parseDouble(
        json['min_stock'] ?? json['minimum_stock'],
      ),
      costPerUnit: JsonParsers.parseDouble(
        json['cost_per_unit'] ?? json['unit_cost'],
      ),
    );
  }
}

class ProductRecipeModel extends ProductRecipe {
  const ProductRecipeModel({
    required super.productId,
    required super.productName,
    required super.sellingPrice,
    required super.items,
  });

  factory ProductRecipeModel.fromJson(
    Map<String, dynamic> json, {
    required int fallbackProductId,
  }) {
    final productMap =
        json['product'] is Map<String, dynamic> ? json['product'] : null;
    final rawItems = json['items'] ?? json['ingredients'] ?? json['recipe'];
    final items = rawItems is List
        ? rawItems.whereType<Map<String, dynamic>>().map((item) {
            final ing = item['ingredient'] is Map<String, dynamic>
                ? item['ingredient'] as Map<String, dynamic>
                : null;
            return RecipeItem(
              ingredientId: JsonParsers.parseInt(
                item['ingredient_id'] ?? ing?['id'] ?? item['id'],
              ),
              ingredientName:
                  (item['ingredient_name'] ?? ing?['name'] ?? item['name'] ?? '')
                      .toString()
                      .trim(),
              unit: IngredientUnit.parse(
                (item['unit'] ?? ing?['unit'])?.toString(),
              ),
              quantity: JsonParsers.parseDouble(
                item['quantity'] ?? item['amount'],
              ),
              costPerUnit: JsonParsers.parseDouble(
                item['cost_per_unit'] ?? ing?['cost_per_unit'],
              ),
            );
          }).toList()
        : const <RecipeItem>[];

    return ProductRecipeModel(
      productId: JsonParsers.parseInt(
        json['product_id'] ?? productMap?['id'],
        fallback: fallbackProductId,
      ),
      productName:
          (json['product_name'] ?? productMap?['name'] ?? 'Produk').toString(),
      sellingPrice: JsonParsers.parseDouble(
        json['selling_price'] ?? json['price'] ?? productMap?['price'],
      ),
      items: items,
    );
  }
}

class StockMovementModel extends StockMovement {
  const StockMovementModel({
    required super.id,
    required super.ingredientId,
    required super.ingredientName,
    required super.unit,
    required super.type,
    required super.quantityChange,
    required super.stockBefore,
    required super.stockAfter,
    required super.createdAt,
    super.unitCost,
    super.reason,
    super.actorName,
  });

  factory StockMovementModel.fromJson(Map<String, dynamic> json) {
    final ing = json['ingredient'] is Map<String, dynamic>
        ? json['ingredient'] as Map<String, dynamic>
        : null;
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : null;

    return StockMovementModel(
      id: JsonParsers.parseInt(json['id']),
      ingredientId: JsonParsers.parseInt(
        json['ingredient_id'] ?? ing?['id'],
      ),
      ingredientName:
          (json['ingredient_name'] ?? ing?['name'] ?? 'Bahan Baku')
              .toString()
              .trim(),
      unit: IngredientUnit.parse((json['unit'] ?? ing?['unit'])?.toString()),
      type: StockMovementType.parse(
        (json['type'] ?? json['movement_type'])?.toString(),
      ),
      quantityChange: JsonParsers.parseDouble(
        json['quantity_change'] ?? json['quantity'] ?? json['delta'],
      ),
      stockBefore: JsonParsers.parseDouble(json['stock_before']),
      stockAfter: JsonParsers.parseDouble(json['stock_after']),
      unitCost: json['unit_cost'] == null
          ? null
          : JsonParsers.parseDouble(json['unit_cost']),
      reason: JsonParsers.parseNullableString(json['reason'] ?? json['notes']),
      actorName: JsonParsers.parseNullableString(
        json['actor_name'] ?? user?['name'],
      ),
      createdAt:
          JsonParsers.parseDateTime(json['created_at']) ?? DateTime.now(),
    );
  }
}
