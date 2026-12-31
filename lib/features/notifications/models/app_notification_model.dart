import 'package:flutter/foundation.dart';

/// Tingkat keparahan notifikasi peringatan stok.
enum NotificationSeverity {
  warning('warning', 'Peringatan'),
  critical('critical', 'Kritis');

  const NotificationSeverity(this.value, this.label);

  /// Nilai kanonik untuk serialisasi database/API (`warning`, `critical`).
  final String value;

  /// Label tingkat keparahan dalam Bahasa Indonesia untuk tampilan UI.
  final String label;

  /// Mengonversi string dari database/API menjadi [NotificationSeverity].
  static NotificationSeverity fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return NotificationSeverity.values.firstWhere(
      (severity) => severity.value == normalized || severity.name == normalized,
      orElse: () => NotificationSeverity.warning,
    );
  }
}

/// Model notifikasi in-app untuk peringatan stok menipis atau habis.
@immutable
class AppNotificationModel {
  const AppNotificationModel({
    required this.id,
    required this.ingredientId,
    required this.title,
    required this.message,
    required this.severity,
    this.isRead = false,
    required this.createdAt,
  });

  final String id;
  final String ingredientId;
  final String title;
  final String message;
  final NotificationSeverity severity;
  final bool isRead;
  final DateTime createdAt;

  /// Menghasilkan salinan baru [AppNotificationModel] dengan perubahan sebagian field.
  AppNotificationModel copyWith({
    String? id,
    String? ingredientId,
    String? title,
    String? message,
    NotificationSeverity? severity,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return AppNotificationModel(
      id: id ?? this.id,
      ingredientId: ingredientId ?? this.ingredientId,
      title: title ?? this.title,
      message: message ?? this.message,
      severity: severity ?? this.severity,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Serialisasi ke `Map<String, dynamic>` menggunakan key `snake_case` & ISO-8601.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'ingredient_id': ingredientId,
      'title': title,
      'message': message,
      'severity': severity.value,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Deserialisasi dari `Map<String, dynamic>` (mendukung `snake_case`, `camelCase`, & `0/1` SQLite).
  factory AppNotificationModel.fromMap(Map<String, dynamic> map) {
    return AppNotificationModel(
      id: (map['id'] ?? '').toString(),
      ingredientId:
          (map['ingredient_id'] ?? map['ingredientId'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      message: (map['message'] ?? '').toString(),
      severity: NotificationSeverity.fromString(map['severity']?.toString()),
      isRead: _toBool(map['is_read'] ?? map['isRead'], defaultValue: false),
      createdAt: _parseDateTime(map['created_at'] ?? map['createdAt']),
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
    return other is AppNotificationModel &&
        other.id == id &&
        other.ingredientId == ingredientId &&
        other.title == title &&
        other.message == message &&
        other.severity == severity &&
        other.isRead == isRead &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        ingredientId,
        title,
        message,
        severity,
        isRead,
        createdAt,
      );

  @override
  String toString() {
    return 'AppNotificationModel(id: $id, ingredientId: $ingredientId, '
        'title: $title, severity: ${severity.value}, isRead: $isRead, '
        'createdAt: $createdAt)';
  }
}
