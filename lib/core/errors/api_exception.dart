import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.validationErrors = const {},
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final Map<String, List<String>> validationErrors;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isValidationError => statusCode == 422;

  String? firstFieldError(String field) {
    final errors = validationErrors[field];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  factory ApiException.fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message: 'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message:
              'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Sertifikat keamanan server tidak valid.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Permintaan dibatalkan.',
        );
      case DioExceptionType.badResponse:
        return _fromResponse(error.response);
      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Terjadi gangguan jaringan yang tidak terduga.',
        );
    }
  }

  static ApiException _fromResponse(Response<dynamic>? response) {
    final statusCode = response?.statusCode;
    final data = response?.data;

    String message = _defaultMessageForStatus(statusCode);
    final Map<String, List<String>> fieldErrors = {};

    if (data is Map<String, dynamic>) {
      final rawMessage = data['message'];
      if (rawMessage is String && rawMessage.trim().isNotEmpty) {
        message = rawMessage;
      }

      final rawErrors = data['errors'];
      if (rawErrors is Map<String, dynamic>) {
        rawErrors.forEach((key, value) {
          if (value is List) {
            fieldErrors[key] = value.map((e) => e.toString()).toList();
          } else if (value != null) {
            fieldErrors[key] = [value.toString()];
          }
        });
      }
    }

    return ApiException(
      message: message,
      statusCode: statusCode,
      validationErrors: fieldErrors,
    );
  }

  static String _defaultMessageForStatus(int? statusCode) {
    return switch (statusCode) {
      400 => 'Permintaan tidak valid.',
      401 => 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      403 => 'Anda tidak memiliki hak akses untuk fitur ini.',
      404 => 'Data yang diminta tidak ditemukan.',
      422 => 'Periksa kembali data yang Anda masukkan.',
      429 => 'Terlalu banyak permintaan. Tunggu beberapa saat lagi.',
      500 || 502 || 503 =>
        'Server sedang mengalami gangguan. Coba beberapa saat lagi.',
      _ => 'Terjadi kesalahan saat memproses permintaan.',
    };
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
