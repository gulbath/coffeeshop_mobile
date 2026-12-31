import 'package:flutter/foundation.dart';

/// Model item komposisi resep yang menghubungkan satu produk dengan satu bahan baku.
@immutable
class RecipeItemModel {
  const RecipeItemModel({
    required this.id,
    required this.productId,
    required this.ingredientId,
    required this.quantityUsed,
  });

  final String id;
  final String productId;
  final String ingredientId;

  /// Takaran bahan baku yang dipakai per 1 porsi produk (dalam satuan bahan terkait).
  final double quantityUsed;

  /// Menghasilkan salinan baru [RecipeItemModel] dengan perubahan sebagian field.
  RecipeItemModel copyWith({
    String? id,
    String? productId,
    String? ingredientId,
    double? quantityUsed,
  }) {
    return RecipeItemModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      ingredientId: ingredientId ?? this.ingredientId,
      quantityUsed: quantityUsed ?? this.quantityUsed,
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'product_id': productId,
      'ingredient_id': ingredientId,
      'quantity_used': quantityUsed,
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case` & fallback `camelCase`).
  factory RecipeItemModel.fromMap(Map<String, dynamic> map) {
    return RecipeItemModel(
      id: (map['id'] ?? '').toString(),
      productId: (map['product_id'] ?? map['productId'] ?? '').toString(),
      ingredientId:
          (map['ingredient_id'] ?? map['ingredientId'] ?? '').toString(),
      quantityUsed: _toDouble(map['quantity_used'] ?? map['quantityUsed']),
    );
  }

  static double _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecipeItemModel &&
        other.id == id &&
        other.productId == productId &&
        other.ingredientId == ingredientId &&
        other.quantityUsed == quantityUsed;
  }

  @override
  int get hashCode => Object.hash(id, productId, ingredientId, quantityUsed);

  @override
  String toString() {
    return 'RecipeItemModel(id: $id, productId: $productId, '
        'ingredientId: $ingredientId, quantityUsed: $quantityUsed)';
  }
}
