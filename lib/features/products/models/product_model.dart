import 'package:flutter/foundation.dart';

/// Model data produk katalog menu LIMA Coffee.
@immutable
class ProductModel {
  const ProductModel({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    required this.hpp,
    this.isActive = true,
    this.imageUrl,
  });

  final String id;
  final String categoryId;
  final String name;
  final double price;
  final double hpp;
  final bool isActive;
  final String? imageUrl;

  /// Estimasi laba kotor per porsi (`price - hpp`).
  double get grossMargin => price - hpp;

  /// Persentase margin laba kotor terhadap harga jual (`0.0` jika `price <= 0`).
  double get marginPercentage {
    if (price <= 0) return 0.0;
    return (grossMargin / price) * 100.0;
  }

  /// Menghasilkan salinan baru [ProductModel] dengan perubahan sebagian field.
  ///
  /// Gunakan `clearImageUrl: true` untuk menghapus [imageUrl] menjadi `null`.
  ProductModel copyWith({
    String? id,
    String? categoryId,
    String? name,
    double? price,
    double? hpp,
    bool? isActive,
    String? imageUrl,
    bool clearImageUrl = false,
  }) {
    return ProductModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      price: price ?? this.price,
      hpp: hpp ?? this.hpp,
      isActive: isActive ?? this.isActive,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'category_id': categoryId,
      'name': name,
      'price': price,
      'hpp': hpp,
      'is_active': isActive,
      'image_url': imageUrl,
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case`, `camelCase`, & `0/1` SQLite).
  factory ProductModel.fromMap(Map<String, dynamic> map) {
    final rawImageUrl = map['image_url'] ?? map['imageUrl'];
    return ProductModel(
      id: (map['id'] ?? '').toString(),
      categoryId: (map['category_id'] ?? map['categoryId'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      price: _toDouble(map['price']),
      hpp: _toDouble(map['hpp']),
      isActive: _toBool(map['is_active'] ?? map['isActive'], defaultValue: true),
      imageUrl: rawImageUrl == null || rawImageUrl.toString().trim().isEmpty
          ? null
          : rawImageUrl.toString(),
    );
  }

  static double _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static bool _toBool(Object? value, {required bool defaultValue}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return defaultValue;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductModel &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name &&
        other.price == price &&
        other.hpp == hpp &&
        other.isActive == isActive &&
        other.imageUrl == imageUrl;
  }

  @override
  int get hashCode => Object.hash(
        id,
        categoryId,
        name,
        price,
        hpp,
        isActive,
        imageUrl,
      );

  @override
  String toString() {
    return 'ProductModel(id: $id, categoryId: $categoryId, name: $name, '
        'price: $price, hpp: $hpp, grossMargin: $grossMargin, '
        'marginPercentage: ${marginPercentage.toStringAsFixed(1)}%, '
        'isActive: $isActive, imageUrl: $imageUrl)';
  }
}
