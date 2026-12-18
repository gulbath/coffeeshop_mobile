class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    required this.isActive,
    this.description,
    this.productsCount = 0,
  });

  final int id;
  final String name;
  final String? description;
  final bool isActive;
  final int productsCount;

  ProductCategory copyWith({
    int? id,
    String? name,
    String? description,
    bool clearDescription = false,
    bool? isActive,
    int? productsCount,
  }) {
    return ProductCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      description:
          clearDescription ? null : (description ?? this.description),
      isActive: isActive ?? this.isActive,
      productsCount: productsCount ?? this.productsCount,
    );
  }
}
