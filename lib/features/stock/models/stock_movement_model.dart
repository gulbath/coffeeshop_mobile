import 'package:flutter/foundation.dart';

/// Jenis mutasi pergerakan stok bahan baku.
///
/// Menggunakan nama `stockIn` dan `stockOut` di Dart karena `in` adalah keyword,
/// namun tetap diserialisasi sebagai `'in'`, `'out'`, dan `'adjustment'`.
enum StockMovementType {
  stockIn('in', 'Stok Masuk'),
  stockOut('out', 'Stok Keluar'),
  adjustment('adjustment', 'Penyesuaian');

  const StockMovementType(this.value, this.label);

  /// Nilai kanonik untuk serialisasi database/API (`in`, `out`, `adjustment`).
  final String value;

  /// Label dalam Bahasa Indonesia untuk tampilan UI.
  final String label;

  /// Mengonversi string dari database/API menjadi [StockMovementType].
  static StockMovementType fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return StockMovementType.values.firstWhere(
      (type) =>
          type.value == normalized || type.name.toLowerCase() == normalized,
      orElse: () => StockMovementType.adjustment,
    );
  }
}

/// Model catatan riwayat mutasi stok bahan baku.
@immutable
class StockMovementModel {
  const StockMovementModel({
    required this.id,
    required this.ingredientId,
    required this.type,
    required this.qty,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String ingredientId;
  final StockMovementType type;

  /// Jumlah mutasi stok.
  /// - [StockMovementType.stockIn]: nilai positif penambahan stok.
  /// - [StockMovementType.stockOut]: nilai pemotongan stok.
  /// - [StockMovementType.adjustment]: selisih atau nilai penyesuaian opname.
  final double qty;
  final String note;
  final DateTime createdAt;

  /// Menghasilkan salinan baru [StockMovementModel] dengan perubahan sebagian field.
  StockMovementModel copyWith({
    String? id,
    String? ingredientId,
    StockMovementType? type,
    double? qty,
    String? note,
    DateTime? createdAt,
  }) {
    return StockMovementModel(
      id: id ?? this.id,
      ingredientId: ingredientId ?? this.ingredientId,
      type: type ?? this.type,
      qty: qty ?? this.qty,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case` & ISO-8601.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'ingredient_id': ingredientId,
      'type': type.value,
      'qty': qty,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case` & fallback `camelCase`).
  factory StockMovementModel.fromMap(Map<String, dynamic> map) {
    return StockMovementModel(
      id: (map['id'] ?? '').toString(),
      ingredientId: (map['ingredient_id'] ?? map['ingredientId'] ?? '').toString(),
      type: StockMovementType.fromString(map['type']?.toString()),
      qty: _toDouble(map['qty']),
      note: (map['note'] ?? '').toString(),
      createdAt: _parseDateTime(map['created_at'] ?? map['createdAt']),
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
    return other is StockMovementModel &&
        other.id == id &&
        other.ingredientId == ingredientId &&
        other.type == type &&
        other.qty == qty &&
        other.note == note &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        ingredientId,
        type,
        qty,
        note,
        createdAt,
      );

  @override
  String toString() {
    return 'StockMovementModel(id: $id, ingredientId: $ingredientId, '
        'type: ${type.value}, qty: $qty, note: $note, createdAt: $createdAt)';
  }
}
