import 'package:flutter/foundation.dart';

import '../../stock/models/ingredient_model.dart';
import 'recipe_item_model.dart';

/// Rincian biaya satu bahan baku di dalam resep produk.
@immutable
class RecipeCostBreakdown {
  const RecipeCostBreakdown({
    required this.recipeItem,
    required this.ingredient,
    required this.itemCost,
  });

  final RecipeItemModel recipeItem;
  final IngredientModel ingredient;
  final double itemCost;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecipeCostBreakdown &&
        other.recipeItem == recipeItem &&
        other.ingredient == ingredient &&
        other.itemCost == itemCost;
  }

  @override
  int get hashCode => Object.hash(recipeItem, ingredient, itemCost);

  @override
  String toString() {
    return 'RecipeCostBreakdown(ingredient: ${ingredient.name}, '
        'qty: ${recipeItem.quantityUsed} ${ingredient.unit.label}, itemCost: $itemCost)';
  }
}

/// Ringkasan hasil kalkulasi HPP dan estimasi profitabilitas produk.
@immutable
class HppSummary {
  const HppSummary({
    required this.totalHpp,
    required this.grossProfit,
    required this.marginPercentage,
    required this.breakdown,
  });

  final double totalHpp;
  final double grossProfit;
  final double marginPercentage;
  final List<RecipeCostBreakdown> breakdown;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HppSummary &&
        other.totalHpp == totalHpp &&
        other.grossProfit == grossProfit &&
        other.marginPercentage == marginPercentage &&
        listEquals(other.breakdown, breakdown);
  }

  @override
  int get hashCode => Object.hash(
        totalHpp,
        grossProfit,
        marginPercentage,
        Object.hashAll(breakdown),
      );

  @override
  String toString() {
    return 'HppSummary(totalHpp: $totalHpp, grossProfit: $grossProfit, '
        'marginPercentage: ${marginPercentage.toStringAsFixed(1)}%, '
        'items: ${breakdown.length})';
  }
}

/// Helper murni (stateless) untuk kalkulasi HPP, biaya per bahan, modal per unit,
/// serta estimasi laba kotor & persentase margin produk.
abstract final class HppCalculator {
  /// Menghitung biaya modal untuk satu baris resep: `quantityUsed * costPerUnit`.
  ///
  /// Mengembalikan `0.0` jika `quantityUsed <= 0` atau `costPerUnit <= 0`.
  static double calculateIngredientCost({
    required double quantityUsed,
    required double costPerUnit,
  }) {
    if (quantityUsed <= 0 || costPerUnit <= 0) {
      return 0.0;
    }
    return quantityUsed * costPerUnit;
  }

  /// Kalkulator bantu konversi harga beli kemasan menjadi modal per unit (`costPerUnit`).
  ///
  /// Contoh: 1 kg (1000 gr) kopi seharga Rp 180.000 -> `180.0` per gr.
  /// Mengembalikan `0.0` jika `packagePrice <= 0` atau `packageQuantity <= 0`.
  static double calculateCostPerUnit({
    required double packagePrice,
    required double packageQuantity,
  }) {
    if (packagePrice <= 0 || packageQuantity <= 0) {
      return 0.0;
    }
    return packagePrice / packageQuantity;
  }

  /// Menghitung total HPP produk dari daftar item resep dan peta bahan baku (`id -> IngredientModel`).
  ///
  /// Item resep yang referensi bahannya tidak ditemukan di [ingredientMap] akan diabaikan (`0.0`).
  static double calculateTotalHpp({
    required List<RecipeItemModel> recipeItems,
    required Map<String, IngredientModel> ingredientMap,
  }) {
    var total = 0.0;
    for (final item in recipeItems) {
      final ingredient = ingredientMap[item.ingredientId];
      if (ingredient == null) continue;
      total += calculateIngredientCost(
        quantityUsed: item.quantityUsed,
        costPerUnit: ingredient.costPerUnit,
      );
    }
    return total;
  }

  /// Versi praktis [calculateTotalHpp] yang menerima `Iterable<IngredientModel>`.
  static double calculateTotalHppFromIngredients({
    required List<RecipeItemModel> recipeItems,
    required Iterable<IngredientModel> ingredients,
  }) {
    final ingredientMap = <String, IngredientModel>{
      for (final ingredient in ingredients) ingredient.id: ingredient,
    };
    return calculateTotalHpp(
      recipeItems: recipeItems,
      ingredientMap: ingredientMap,
    );
  }

  /// Menghitung estimasi laba kotor per porsi (`sellingPrice - totalHpp`).
  ///
  /// Dapat bernilai negatif apabila harga jual lebih rendah dari total HPP.
  static double calculateGrossProfit({
    required double sellingPrice,
    required double totalHpp,
  }) {
    return sellingPrice - totalHpp;
  }

  /// Menghitung persentase margin laba kotor terhadap harga jual.
  ///
  /// Mengembalikan `0.0` jika `sellingPrice <= 0`.
  static double calculateMarginPercentage({
    required double sellingPrice,
    required double totalHpp,
  }) {
    if (sellingPrice <= 0) {
      return 0.0;
    }
    final grossProfit = calculateGrossProfit(
      sellingPrice: sellingPrice,
      totalHpp: totalHpp,
    );
    return (grossProfit / sellingPrice) * 100.0;
  }

  /// Menghasilkan rincian biaya per bahan baku dalam suatu resep.
  static List<RecipeCostBreakdown> calculateBreakdown({
    required List<RecipeItemModel> recipeItems,
    required Map<String, IngredientModel> ingredientMap,
  }) {
    final result = <RecipeCostBreakdown>[];
    for (final item in recipeItems) {
      final ingredient = ingredientMap[item.ingredientId];
      if (ingredient == null) continue;
      result.add(
        RecipeCostBreakdown(
          recipeItem: item,
          ingredient: ingredient,
          itemCost: calculateIngredientCost(
            quantityUsed: item.quantityUsed,
            costPerUnit: ingredient.costPerUnit,
          ),
        ),
      );
    }
    return List<RecipeCostBreakdown>.unmodifiable(result);
  }

  /// Menghitung ringkasan lengkap HPP, estimasi laba kotor, margin %, dan rincian biaya bahan.
  static HppSummary calculateSummary({
    required double sellingPrice,
    required List<RecipeItemModel> recipeItems,
    required Map<String, IngredientModel> ingredientMap,
  }) {
    final breakdown = calculateBreakdown(
      recipeItems: recipeItems,
      ingredientMap: ingredientMap,
    );
    final totalHpp = breakdown.fold<double>(
      0.0,
      (sum, entry) => sum + entry.itemCost,
    );
    final grossProfit = calculateGrossProfit(
      sellingPrice: sellingPrice,
      totalHpp: totalHpp,
    );
    final marginPercentage = calculateMarginPercentage(
      sellingPrice: sellingPrice,
      totalHpp: totalHpp,
    );

    return HppSummary(
      totalHpp: totalHpp,
      grossProfit: grossProfit,
      marginPercentage: marginPercentage,
      breakdown: breakdown,
    );
  }
}
