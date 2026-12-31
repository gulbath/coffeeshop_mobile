import 'package:flutter/foundation.dart';

/// Satuan ukuran yang didukung untuk bahan baku inventaris.
enum IngredientUnit {
  gr('gr'),
  ml('ml'),
  pcs('pcs');

  const IngredientUnit(this.label);

  /// Representasi string untuk tampilan UI dan serialisasi data.
  final String label;

  /// Mengonversi string dari database/API menjadi [IngredientUnit].
  static IngredientUnit fromString(String? value) {
    final normalized = value?.trim().toLowerCase();
    return IngredientUnit.values.firstWhere(
      (unit) => unit.name == normalized || unit.label == normalized,
      orElse: () => IngredientUnit.gr,
    );
  }
}

/// Status ketersediaan stok bahan baku berdasarkan ambang batas minimum.
enum StockStatus {
  safe('Aman'),
  low('Menipis'),
  outOfStock('Habis');

  const StockStatus(this.label);

  /// Label status stok dalam Bahasa Indonesia untuk tampilan UI.
  final String label;
}

/// Model data bahan baku (inventaris) LIMA Coffee.
@immutable
class IngredientModel {
  const IngredientModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.currentStock,
    required this.minStock,
    required this.costPerUnit,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final IngredientUnit unit;
  final double currentStock;
  final double minStock;
  final double costPerUnit;
  final DateTime updatedAt;

  /// Menentukan status stok saat ini:
  /// - `currentStock <= 0` -> [StockStatus.outOfStock]
  /// - `0 < currentStock <= minStock` -> [StockStatus.low]
  /// - `currentStock > minStock` -> [StockStatus.safe]
  StockStatus get status {
    if (currentStock <= 0) {
      return StockStatus.outOfStock;
    }
    if (currentStock <= minStock) {
      return StockStatus.low;
    }
    return StockStatus.safe;
  }

  /// Menghasilkan salinan baru [IngredientModel] dengan perubahan sebagian field.
  IngredientModel copyWith({
    String? id,
    String? name,
    IngredientUnit? unit,
    double? currentStock,
    double? minStock,
    double? costPerUnit,
    DateTime? updatedAt,
  }) {
    return IngredientModel(
      id: id ?? this.id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      currentStock: currentStock ?? this.currentStock,
      minStock: minStock ?? this.minStock,
      costPerUnit: costPerUnit ?? this.costPerUnit,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case` & ISO-8601
  /// agar kompatibel langsung dengan FastAPI/Pydantic, SQLite, maupun Firebase.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'unit': unit.label,
      'current_stock': currentStock,
      'min_stock': minStock,
      'cost_per_unit': costPerUnit,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case` & fallback `camelCase`).
  factory IngredientModel.fromMap(Map<String, dynamic> map) {
    return IngredientModel(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      unit: IngredientUnit.fromString(map['unit']?.toString()),
      currentStock: _toDouble(map['current_stock'] ?? map['currentStock']),
      minStock: _toDouble(map['min_stock'] ?? map['minStock']),
      costPerUnit: _toDouble(map['cost_per_unit'] ?? map['costPerUnit']),
      updatedAt: _parseDateTime(map['updated_at'] ?? map['updatedAt']),
    );
  }

  static double _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static DateTime _parseDateTime(Object? value) {
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is IngredientModel &&
        other.id == id &&
        other.name == name &&
        other.unit == unit &&
        other.currentStock == currentStock &&
        other.minStock == minStock &&
        other.costPerUnit == costPerUnit &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        unit,
        currentStock,
        minStock,
        costPerUnit,
        updatedAt,
      );

  @override
  String toString() {
    return 'IngredientModel(id: $id, name: $name, unit: ${unit.label}, '
        'currentStock: $currentStock, minStock: $minStock, '
        'costPerUnit: $costPerUnit, status: ${status.name}, updatedAt: $updatedAt)';
  }
}
