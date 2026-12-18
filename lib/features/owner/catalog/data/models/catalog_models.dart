import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_category.dart';

class ProductCategoryModel extends ProductCategory {
  const ProductCategoryModel({
    required super.id,
    required super.name,
    required super.isActive,
    super.description,
    super.productsCount,
  });

  factory ProductCategoryModel.fromJson(Map<String, dynamic> json) {
    return ProductCategoryModel(
      id: JsonParsers.parseInt(json['id']),
      name: (json['name'] ?? '').toString().trim(),
      description: JsonParsers.parseNullableString(json['description']),
      isActive: JsonParsers.parseBool(
        json['is_active'] ?? json['status'],
        fallback: true,
      ),
      productsCount: JsonParsers.parseInt(
        json['products_count'] ?? json['product_count'],
      ),
    );
  }
}

class ProductModel extends Product {
  const ProductModel({
    required super.id,
    required super.categoryId,
    required super.categoryName,
    required super.name,
    required super.price,
    required super.isAvailable,
    required super.isActive,
    super.sku,
    super.description,
    super.imageUrl,
    super.hasTransactions,
    super.estimatedHpp,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final categoryMap =
        json['category'] is Map<String, dynamic> ? json['category'] : null;

    return ProductModel(
      id: JsonParsers.parseInt(json['id']),
      categoryId: JsonParsers.parseInt(
        json['category_id'] ?? categoryMap?['id'],
      ),
      categoryName: (json['category_name'] ??
              categoryMap?['name'] ??
              'Tanpa Kategori')
          .toString()
          .trim(),
      name: (json['name'] ?? '').toString().trim(),
      sku: JsonParsers.parseNullableString(json['sku']),
      price: JsonParsers.parseDouble(json['price']),
      description: JsonParsers.parseNullableString(json['description']),
      imageUrl: JsonParsers.parseNullableString(
        json['image_url'] ?? json['image'],
      ),
      isAvailable: JsonParsers.parseBool(
        json['is_available'],
        fallback: true,
      ),
      isActive: JsonParsers.parseBool(
        json['is_active'] ?? json['status'],
        fallback: true,
      ),
      hasTransactions: JsonParsers.parseBool(
        json['has_transactions'],
        fallback: false,
      ),
      estimatedHpp: JsonParsers.parseDouble(
        json['estimated_hpp'] ?? json['hpp'] ?? json['cost_price'],
      ),
    );
  }
}
