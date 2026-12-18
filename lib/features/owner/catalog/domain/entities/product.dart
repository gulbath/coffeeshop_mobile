import 'dart:typed_data';

class SelectedUploadImage {
  const SelectedUploadImage({
    required this.fileName,
    required this.bytes,
    required this.mimeType,
  });

  final String fileName;
  final Uint8List bytes;
  final String mimeType;
}

class Product {
  const Product({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.price,
    required this.isAvailable,
    required this.isActive,
    this.sku,
    this.description,
    this.imageUrl,
    this.localImageBytes,
    this.hasTransactions = false,
    this.estimatedHpp = 0,
  });

  final int id;
  final int categoryId;
  final String categoryName;
  final String name;
  final String? sku;
  final double price;
  final String? description;
  final String? imageUrl;
  final Uint8List? localImageBytes;
  final bool isAvailable;
  final bool isActive;
  final bool hasTransactions;
  final double estimatedHpp;

  double get grossMargin => price - estimatedHpp;
  double get grossMarginPercent => price <= 0 ? 0 : (grossMargin / price) * 100;

  Product copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    String? name,
    String? sku,
    double? price,
    String? description,
    bool clearDescription = false,
    String? imageUrl,
    Uint8List? localImageBytes,
    bool? isAvailable,
    bool? isActive,
    bool? hasTransactions,
    double? estimatedHpp,
  }) {
    return Product(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      price: price ?? this.price,
      description:
          clearDescription ? null : (description ?? this.description),
      imageUrl: imageUrl ?? this.imageUrl,
      localImageBytes: localImageBytes ?? this.localImageBytes,
      isAvailable: isAvailable ?? this.isAvailable,
      isActive: isActive ?? this.isActive,
      hasTransactions: hasTransactions ?? this.hasTransactions,
      estimatedHpp: estimatedHpp ?? this.estimatedHpp,
    );
  }
}
