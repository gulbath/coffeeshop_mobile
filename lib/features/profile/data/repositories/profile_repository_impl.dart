import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/backend/hybrid_auth_repositories.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/mock/mock_api_store.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../auth/data/models/auth_user_model.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../domain/repositories/profile_repository.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<AuthUser> updateProfile({
    required String name,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        ApiEndpoints.profile,
        data: {'name': name.trim()},
      );

      final userMap = _extractUserMap(response.data);
      return AuthUserModel.fromJson(userMap);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    try {
      await _dio.put<dynamic>(
        ApiEndpoints.profilePassword,
        data: {
          'current_password': currentPassword,
          'password': newPassword,
          'password_confirmation': newPasswordConfirmation,
        },
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  Map<String, dynamic> _extractUserMap(dynamic body) {
    if (body is Map<String, dynamic>) {
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        final nestedUser = data['user'];
        if (nestedUser is Map<String, dynamic>) return nestedUser;
        return data;
      }
      final user = body['user'];
      if (user is Map<String, dynamic>) return user;
      return body;
    }
    throw const ApiException(
      message: 'Format respons pembaruan profil dari server tidak sesuai.',
    );
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock => MockProfileRepository(
        ref.watch(mockApiStoreProvider),
        ref.watch(secureStorageServiceProvider),
      ),
    BackendMode.restApi => ProfileRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridProfileRepositoryProvider),
  };
});
