import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_finance_dashboard_operations_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_owner_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/owner_dashboard_summary.dart';
import '../../domain/repositories/owner_dashboard_repository.dart';
import '../models/owner_dashboard_summary_model.dart';

class OwnerDashboardRepositoryImpl implements OwnerDashboardRepository {
  const OwnerDashboardRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<OwnerDashboardSummary> getOwnerDashboard() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.ownerDashboard);
      final map = JsonParsers.extractMap(response.data);
      return OwnerDashboardSummaryModel.fromJson(map);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final ownerDashboardRepositoryProvider =
    Provider<OwnerDashboardRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock =>
      MockOwnerDashboardRepository(ref.watch(mockOwnerStoreProvider)),
    BackendMode.restApi =>
      OwnerDashboardRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridOwnerDashboardRepositoryProvider),
  };
});
