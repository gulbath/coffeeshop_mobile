import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_finance_dashboard_operations_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_owner_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/utils/json_parsers.dart';
import '../../domain/entities/operations_entities.dart';
import '../../domain/repositories/operations_repository.dart';
import '../models/operations_models.dart';

class OperationsRepositoryImpl implements OperationsRepository {
  const OperationsRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<ShopSettings> getShopSettings() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.settings);
      return ShopSettingsModel.fromJson(JsonParsers.extractMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ShopSettings> updateShopSettings(ShopSettings settings) async {
    try {
      final model = ShopSettingsModel(
        shopName: settings.shopName,
        address: settings.address,
        phone: settings.phone,
        receiptHeader: settings.receiptHeader,
        receiptFooter: settings.receiptFooter,
        taxEnabled: settings.taxEnabled,
        taxPercent: settings.taxPercent,
        discountEnabled: settings.discountEnabled,
        defaultDiscountPercent: settings.defaultDiscountPercent,
      );
      final response = await _dio.put<dynamic>(
        ApiEndpoints.settings,
        data: model.toJson(),
      );
      return ShopSettingsModel.fromJson(JsonParsers.extractMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<ActivityLogItem>> getActivityLogs({String? module}) async {
    try {
      final params = <String, dynamic>{};
      if (module != null && module.isNotEmpty && module != 'all') {
        params['module'] = module;
      }
      final response = await _dio.get<dynamic>(
        ApiEndpoints.activityLogs,
        queryParameters: params.isEmpty ? null : params,
      );
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'logs', 'items'],
      );
      return items.map(ActivityLogItemModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<AppNotificationItem>> getNotifications() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.notifications);
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'notifications', 'items'],
      );
      return items.map(AppNotificationItemModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> markNotificationRead(int id) async {
    try {
      await _dio.patch<dynamic>(ApiEndpoints.notificationRead(id));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> markAllNotificationsRead() async {
    try {
      await _dio.post<dynamic>(ApiEndpoints.notificationsReadAll);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final operationsRepositoryProvider = Provider<OperationsRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock =>
      MockOperationsRepository(ref.watch(mockOwnerStoreProvider)),
    BackendMode.restApi => OperationsRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridOperationsRepositoryProvider),
  };
});
