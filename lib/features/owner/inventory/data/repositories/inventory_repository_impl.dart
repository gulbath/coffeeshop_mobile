import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_catalog_inventory_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_owner_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/inventory_entities.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../models/inventory_models.dart';

class InventoryRepositoryImpl implements InventoryRepository {
  const InventoryRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<Ingredient>> getIngredients() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.ingredients);
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'ingredients', 'items'],
      );
      return items.map(IngredientModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Ingredient> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.ingredients,
        data: {
          'name': name.trim(),
          'unit': unit.value,
          'current_stock': currentStock,
          'min_stock': minStock,
          'cost_per_unit': costPerUnit,
        },
      );
      return IngredientModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'ingredient'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        ApiEndpoints.ingredientById(id),
        data: {
          'name': name.trim(),
          'unit': unit.value,
          'min_stock': minStock,
          'cost_per_unit': costPerUnit,
        },
      );
      return IngredientModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'ingredient'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> deleteIngredient(int id) async {
    try {
      await _dio.delete<dynamic>(ApiEndpoints.ingredientById(id));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ProductRecipe> getProductRecipe(int productId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.productRecipe(productId),
      );
      return ProductRecipeModel.fromJson(
        JsonParsers.extractMap(response.data),
        fallbackProductId: productId,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ProductRecipe> saveProductRecipe({
    required int productId,
    required List<({int ingredientId, double quantity})> items,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        ApiEndpoints.productRecipe(productId),
        data: {
          'items': items
              .map(
                (item) => {
                  'ingredient_id': item.ingredientId,
                  'quantity': item.quantity,
                },
              )
              .toList(),
        },
      );
      return ProductRecipeModel.fromJson(
        JsonParsers.extractMap(response.data),
        fallbackProductId: productId,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Ingredient> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.restock,
        data: {
          'ingredient_id': ingredientId,
          'quantity': quantity,
          'unit_cost': ?unitCost,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      return IngredientModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'ingredient'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Ingredient> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.stockAdjustments,
        data: {
          'ingredient_id': ingredientId,
          'new_stock': newStock,
          'reason': reason.trim(),
        },
      );
      return IngredientModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'ingredient'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<StockMovement>> getStockMovements({
    StockMovementType? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (type != null) params['type'] = type.value;
      if (startDate != null) {
        params['start_date'] = FormatRupiah.formatApiDate(startDate);
      }
      if (endDate != null) {
        params['end_date'] = FormatRupiah.formatApiDate(endDate);
      }

      final response = await _dio.get<dynamic>(
        ApiEndpoints.stockMovements,
        queryParameters: params.isEmpty ? null : params,
      );
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'movements', 'items'],
      );
      return items.map(StockMovementModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock =>
      MockInventoryRepository(ref.watch(mockOwnerStoreProvider)),
    BackendMode.restApi => InventoryRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridInventoryRepositoryProvider),
  };
});
