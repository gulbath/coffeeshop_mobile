import 'package:flutter/foundation.dart';

/// Model kategori menu produk LIMA Coffee.
@immutable
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.isActive = true,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final bool isActive;
  final int sortOrder;

  /// Menghasilkan salinan baru [CategoryModel] dengan perubahan sebagian field.
  CategoryModel copyWith({
    String? id,
    String? name,
    bool? isActive,
    int? sortOrder,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'is_active': isActive,
      'sort_order': sortOrder,
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case`, `camelCase`, & `0/1` SQLite).
  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      isActive: _toBool(map['is_active'] ?? map['isActive'], defaultValue: true),
      sortOrder: _toInt(map['sort_order'] ?? map['sortOrder']),
    );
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

  static int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategoryModel &&
        other.id == id &&
        other.name == name &&
        other.isActive == isActive &&
        other.sortOrder == sortOrder;
  }

  @override
  int get hashCode => Object.hash(id, name, isActive, sortOrder);

  @override
  String toString() {
    return 'CategoryModel(id: $id, name: $name, isActive: $isActive, sortOrder: $sortOrder)';
  }
}
