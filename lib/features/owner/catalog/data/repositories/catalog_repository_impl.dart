import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_catalog_inventory_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_owner_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_category.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../models/catalog_models.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  const CatalogRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<ProductCategory>> getCategories() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.categories);
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'categories', 'items'],
      );
      return items.map(ProductCategoryModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ProductCategory> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.categories,
        data: {
          'name': name.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'is_active': isActive,
        },
      );
      return ProductCategoryModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'category'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ProductCategory> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        ApiEndpoints.categoryById(id),
        data: {
          'name': name.trim(),
          'description': (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
          'is_active': isActive,
        },
      );
      return ProductCategoryModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'category'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<Product>> getProducts() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.products);
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'products', 'items'],
      );
      return items.map(ProductModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Product> createProduct({
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  }) async {
    try {
      final dynamic data;
      if (image != null) {
        data = FormData.fromMap({
          'category_id': categoryId,
          'name': name.trim(),
          'price': price,
          if (sku != null && sku.trim().isNotEmpty) 'sku': sku.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'is_available': isAvailable ? 1 : 0,
          'image': MultipartFile.fromBytes(
            image.bytes,
            filename: image.fileName,
          ),
        });
      } else {
        data = {
          'category_id': categoryId,
          'name': name.trim(),
          'price': price,
          if (sku != null && sku.trim().isNotEmpty) 'sku': sku.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          'is_available': isAvailable,
        };
      }

      final response = await _dio.post<dynamic>(
        ApiEndpoints.products,
        data: data,
      );
      return ProductModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'product'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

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
  }) async {
    try {
      final Response<dynamic> response;
      if (image != null) {
        final formData = FormData.fromMap({
          '_method': 'PUT',
          'category_id': categoryId,
          'name': name.trim(),
          'price': price,
          'sku': (sku == null || sku.trim().isEmpty) ? null : sku.trim(),
          'description': (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),
          'is_available': isAvailable ? 1 : 0,
          'is_active': isActive ? 1 : 0,
          'image': MultipartFile.fromBytes(
            image.bytes,
            filename: image.fileName,
          ),
        });
        response = await _dio.post<dynamic>(
          ApiEndpoints.productById(id),
          data: formData,
        );
      } else {
        response = await _dio.put<dynamic>(
          ApiEndpoints.productById(id),
          data: {
            'category_id': categoryId,
            'name': name.trim(),
            'price': price,
            'sku': (sku == null || sku.trim().isEmpty) ? null : sku.trim(),
            'description': (description == null || description.trim().isEmpty)
                ? null
                : description.trim(),
            'is_available': isAvailable,
            'is_active': isActive,
          },
        );
      }

      return ProductModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'product'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Product> toggleProductAvailability({
    required int id,
    required bool isAvailable,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.productById(id),
        data: {'is_available': isAvailable},
      );
      return ProductModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'product'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Product> deactivateProduct(int id) async {
    try {
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.productById(id),
        data: {'is_active': false, 'is_available': false},
      );
      return ProductModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'product'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> deleteProduct(int id) async {
    try {
      await _dio.delete<dynamic>(ApiEndpoints.productById(id));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock =>
      MockCatalogRepository(ref.watch(mockOwnerStoreProvider)),
    BackendMode.restApi => CatalogRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridCatalogRepositoryProvider),
  };
});
