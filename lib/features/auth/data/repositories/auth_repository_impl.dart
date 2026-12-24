import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/backend/hybrid_auth_repositories.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/mock/mock_api_store.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/auth_user_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.login,
        data: {
          'email': email.trim(),
          'password': password,
        },
      );

      final payload = _extractDataMap(response.data);
      final token = (payload['token'] ?? payload['access_token'])?.toString();
      final rawUser = payload['user'];

      if (token == null ||
          token.isEmpty ||
          rawUser is! Map<String, dynamic>) {
        throw const ApiException(
          message: 'Format respons login dari server tidak sesuai.',
        );
      }

      final user = AuthUserModel.fromJson(rawUser);
      if (!user.isActive) {
        throw const ApiException(
          statusCode: 403,
          message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
        );
      }

      return AuthSession(token: token, user: user);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<AuthUser> getCurrentUser() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.me);
      final payload = _extractDataMap(response.data);
      final rawUser =
          payload['user'] is Map<String, dynamic> ? payload['user'] : payload;

      if (rawUser is! Map<String, dynamic>) {
        throw const ApiException(
          message: 'Gagal membaca profil sesi pengguna dari server.',
        );
      }

      final user = AuthUserModel.fromJson(rawUser);
      if (!user.isActive) {
        throw const ApiException(
          statusCode: 403,
          message: 'Akun Anda telah dinonaktifkan oleh Owner.',
        );
      }

      return user;
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dio.post<dynamic>(ApiEndpoints.logout);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Map<String, dynamic> _extractDataMap(dynamic body) {
    if (body is Map<String, dynamic>) {
      final nested = body['data'];
      if (nested is Map<String, dynamic>) {
        return nested;
      }
      return body;
    }
    throw const ApiException(
      message: 'Respons server tidak berbentuk JSON yang valid.',
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock => MockAuthRepository(
        ref.watch(mockApiStoreProvider),
        ref.watch(secureStorageServiceProvider),
      ),
    BackendMode.restApi => AuthRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridAuthRepositoryProvider),
  };
});
