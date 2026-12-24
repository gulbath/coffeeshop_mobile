import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_auth_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_api_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../domain/entities/worker_account.dart';
import '../../domain/repositories/worker_repository.dart';
import '../models/worker_account_model.dart';

class WorkerRepositoryImpl implements WorkerRepository {
  const WorkerRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<WorkerAccount>> getWorkers({
    String? search,
    bool? isActive,
  }) async {
    try {
      final queryParameters = <String, dynamic>{};
      if (search != null && search.trim().isNotEmpty) {
        queryParameters['search'] = search.trim();
      }
      if (isActive != null) {
        queryParameters['is_active'] = isActive ? 1 : 0;
        queryParameters['status'] = isActive ? 'active' : 'inactive';
      }

      final response = await _dio.get<dynamic>(
        ApiEndpoints.workers,
        queryParameters: queryParameters.isEmpty ? null : queryParameters,
      );

      final items = _extractList(response.data);
      return items
          .whereType<Map<String, dynamic>>()
          .map(WorkerAccountModel.fromJson)
          .toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) async {
    try {
      // Role tidak dikirim dari klien karena dikunci sebagai 'worker' di backend.
      final payload = <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      };
      if (phone != null && phone.trim().isNotEmpty) {
        payload['phone'] = phone.trim();
      }

      final response = await _dio.post<dynamic>(
        ApiEndpoints.workers,
        data: payload,
      );

      final item = _extractObject(response.data);
      return WorkerAccountModel.fromJson(item);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<WorkerAccount> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) async {
    try {
      final payload = <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
      };
      if (password != null && password.isNotEmpty) {
        payload['password'] = password;
        payload['password_confirmation'] = passwordConfirmation ?? password;
      }

      final response = await _dio.put<dynamic>(
        ApiEndpoints.workerById(id),
        data: payload,
      );

      final item = _extractObject(response.data);
      return WorkerAccountModel.fromJson(item);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.workerStatus(id),
        data: {
          'is_active': isActive,
          'status': isActive ? 'active' : 'inactive',
        },
      );

      final item = _extractObject(response.data);
      return WorkerAccountModel.fromJson(item);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  List<dynamic> _extractList(dynamic body) {
    if (body is List) return body;
    if (body is Map<String, dynamic>) {
      final data = body['data'];
      if (data is List) return data;
      if (data is Map<String, dynamic>) {
        final paginatedItems = data['data'] ?? data['items'] ?? data['workers'];
        if (paginatedItems is List) return paginatedItems;
      }
      final workers = body['workers'];
      if (workers is List) return workers;
    }
    throw const ApiException(
      message: 'Format daftar akun worker dari server tidak sesuai.',
    );
  }

  Map<String, dynamic> _extractObject(dynamic body) {
    if (body is Map<String, dynamic>) {
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        final nestedWorker = data['worker'] ?? data['user'];
        if (nestedWorker is Map<String, dynamic>) return nestedWorker;
        return data;
      }
      final worker = body['worker'] ?? body['user'];
      if (worker is Map<String, dynamic>) return worker;
      return body;
    }
    throw const ApiException(
      message: 'Format respons data worker dari server tidak sesuai.',
    );
  }
}

final workerRepositoryProvider = Provider<WorkerRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock => MockWorkerRepository(ref.watch(mockApiStoreProvider)),
    BackendMode.restApi => WorkerRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridWorkerRepositoryProvider),
  };
});
