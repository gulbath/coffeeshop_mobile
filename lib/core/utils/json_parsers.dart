import '../errors/api_exception.dart';

class JsonParsers {
  const JsonParsers._();

  static int parseInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) {
      return int.tryParse(value.trim()) ??
          double.tryParse(value.trim())?.round() ??
          fallback;
    }
    return fallback;
  }

  static double parseDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) {
      return double.tryParse(value.trim().replaceAll(',', '')) ?? fallback;
    }
    return fallback;
  }

  static bool parseBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == '1' ||
          normalized == 'true' ||
          normalized == 'active' ||
          normalized == 'yes') {
        return true;
      }
      if (normalized == '0' ||
          normalized == 'false' ||
          normalized == 'inactive' ||
          normalized == 'no') {
        return false;
      }
    }
    return fallback;
  }

  static DateTime? parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString().trim());
  }

  static String? parseNullableString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static List<Map<String, dynamic>> extractList(
    dynamic body, {
    List<String> nestedKeys = const ['data', 'items'],
  }) {
    if (body is List) {
      return body.whereType<Map<String, dynamic>>().toList();
    }
    if (body is Map<String, dynamic>) {
      for (final key in nestedKeys) {
        final candidate = body[key];
        if (candidate is List) {
          return candidate.whereType<Map<String, dynamic>>().toList();
        }
        if (candidate is Map<String, dynamic>) {
          for (final innerKey in const ['data', 'items']) {
            final inner = candidate[innerKey];
            if (inner is List) {
              return inner.whereType<Map<String, dynamic>>().toList();
            }
          }
        }
      }
    }
    throw const ApiException(
      message: 'Format daftar data dari server tidak sesuai.',
    );
  }

  static Map<String, dynamic> extractMap(
    dynamic body, {
    List<String> nestedKeys = const ['data'],
  }) {
    if (body is Map<String, dynamic>) {
      for (final key in nestedKeys) {
        final candidate = body[key];
        if (candidate is Map<String, dynamic>) {
          return candidate;
        }
      }
      return body;
    }
    throw const ApiException(
      message: 'Format respons data dari server tidak sesuai.',
    );
  }
}
