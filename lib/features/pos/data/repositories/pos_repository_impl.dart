import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/backend/hybrid_pos_repository.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/mock/mock_pos_store.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/json_parsers.dart';
import '../../domain/entities/pos_entities.dart';
import '../../domain/repositories/pos_repository.dart';
import '../models/pos_models.dart';

class PosRepositoryImpl implements PosRepository {
  const PosRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<WorkerDashboardSummary> getWorkerDashboard() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.workerDashboard);
      return WorkerDashboardSummaryModel.fromJson(
        JsonParsers.extractMap(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<PosTransaction> createTransaction({
    required List<({int productId, int quantity})> items,
    required PaymentMethod paymentMethod,
    double? amountReceived,
    double? discountPercent,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.transactions,
        data: {
          'payment_method': paymentMethod.value,
          'items': items
              .map(
                (i) => {
                  'product_id': i.productId,
                  'quantity': i.quantity,
                },
              )
              .toList(),
          'amount_received': ?amountReceived,
          'discount_percent': ?discountPercent,
        },
      );
      return PosTransactionModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'transaction'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<PaymentStatusSnapshot> checkPaymentStatus(int transactionId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.transactionPaymentStatus(transactionId),
      );
      return PaymentStatusSnapshotModel.fromJson(
        JsonParsers.extractMap(response.data),
        fallbackTransactionId: transactionId,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<PosTransaction> cancelTransaction(int transactionId) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.cancelTransaction(transactionId),
      );
      return PosTransactionModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'transaction'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<PosTransaction>> getTransactions({
    String? search,
    String? status,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      if (status != null && status.isNotEmpty && status != 'all') {
        params['status'] = status;
      }
      final response = await _dio.get<dynamic>(
        ApiEndpoints.transactions,
        queryParameters: params.isEmpty ? null : params,
      );
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'transactions', 'items'],
      );
      return items.map(PosTransactionModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<PosTransaction> getTransactionDetail(int transactionId) async {
    try {
      final response = await _dio.get<dynamic>(
        '${ApiEndpoints.transactions}/$transactionId',
      );
      return PosTransactionModel.fromJson(
        JsonParsers.extractMap(
          response.data,
          nestedKeys: const ['data', 'transaction'],
        ),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<DigitalReceipt> getTransactionReceipt(int transactionId) async {
    try {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.transactionReceipt(transactionId),
      );
      return DigitalReceiptModel.fromJson(
        JsonParsers.extractMap(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final posRepositoryProvider = Provider<PosRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock => MockPosRepository(ref.watch(mockPosStoreProvider)),
    BackendMode.restApi => PosRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridPosRepositoryProvider),
  };
});
