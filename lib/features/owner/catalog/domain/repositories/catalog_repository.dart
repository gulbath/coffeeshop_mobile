import '../entities/product.dart';
import '../entities/product_category.dart';

abstract interface class CatalogRepository {
  Future<List<ProductCategory>> getCategories();

  Future<ProductCategory> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  });

  Future<ProductCategory> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  });

  Future<List<Product>> getProducts();

  Future<Product> createProduct({
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  });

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
  });

  Future<Product> toggleProductAvailability({
    required int id,
    required bool isAvailable,
  });

  Future<Product> deactivateProduct(int id);

  Future<void> deleteProduct(int id);
}
