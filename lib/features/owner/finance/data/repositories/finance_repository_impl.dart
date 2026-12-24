import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/backend/hybrid_finance_dashboard_operations_repositories.dart';
import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/constants/app_config.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/mock/mock_owner_store.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/utils/json_parsers.dart';
import '../../../catalog/domain/entities/product.dart';
import '../../../dashboard/domain/entities/owner_dashboard_summary.dart';
import '../../domain/entities/finance_entities.dart';
import '../../domain/repositories/finance_repository.dart';
import '../models/finance_models.dart';

class FinanceRepositoryImpl implements FinanceRepository {
  const FinanceRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<List<ExpenseCategory>> getExpenseCategories() async {
    try {
      final response = await _dio.get<dynamic>(ApiEndpoints.expenseCategories);
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'categories', 'items'],
      );
      return items.map(ExpenseCategoryModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ExpenseCategory> createExpenseCategory({required String name}) async {
    try {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.expenseCategories,
        data: {'name': name.trim()},
      );
      return ExpenseCategoryModel.fromJson(
        JsonParsers.extractMap(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ExpenseCategory> updateExpenseCategory({
    required int id,
    required String name,
    required bool isActive,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        ApiEndpoints.expenseCategoryById(id),
        data: {'name': name.trim(), 'is_active': isActive},
      );
      return ExpenseCategoryModel.fromJson(
        JsonParsers.extractMap(response.data),
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<List<ExpenseItem>> getExpenses({
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (categoryId != null) params['expense_category_id'] = categoryId;
      if (startDate != null) {
        params['start_date'] = FormatRupiah.formatApiDate(startDate);
      }
      if (endDate != null) {
        params['end_date'] = FormatRupiah.formatApiDate(endDate);
      }
      final response = await _dio.get<dynamic>(
        ApiEndpoints.expenses,
        queryParameters: params.isEmpty ? null : params,
      );
      final items = JsonParsers.extractList(
        response.data,
        nestedKeys: const ['data', 'expenses', 'items'],
      );
      return items.map(ExpenseItemModel.fromJson).toList();
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ExpenseItem> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    try {
      final dynamic data;
      if (receiptImage != null) {
        data = FormData.fromMap({
          'expense_category_id': categoryId,
          'title': title.trim(),
          'amount': amount,
          'expense_date': FormatRupiah.formatApiDate(expenseDate),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'receipt_image': MultipartFile.fromBytes(
            receiptImage.bytes,
            filename: receiptImage.fileName,
          ),
        });
      } else {
        data = {
          'expense_category_id': categoryId,
          'title': title.trim(),
          'amount': amount,
          'expense_date': FormatRupiah.formatApiDate(expenseDate),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        };
      }
      final response = await _dio.post<dynamic>(
        ApiEndpoints.expenses,
        data: data,
      );
      return ExpenseItemModel.fromJson(JsonParsers.extractMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<ExpenseItem> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    try {
      final Response<dynamic> response;
      if (receiptImage != null) {
        final formData = FormData.fromMap({
          '_method': 'PUT',
          'expense_category_id': categoryId,
          'title': title.trim(),
          'amount': amount,
          'expense_date': FormatRupiah.formatApiDate(expenseDate),
          'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          'receipt_image': MultipartFile.fromBytes(
            receiptImage.bytes,
            filename: receiptImage.fileName,
          ),
        });
        response = await _dio.post<dynamic>(
          ApiEndpoints.expenseById(id),
          data: formData,
        );
      } else {
        response = await _dio.put<dynamic>(
          ApiEndpoints.expenseById(id),
          data: {
            'expense_category_id': categoryId,
            'title': title.trim(),
            'amount': amount,
            'expense_date': FormatRupiah.formatApiDate(expenseDate),
            'notes':
                (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          },
        );
      }
      return ExpenseItemModel.fromJson(JsonParsers.extractMap(response.data));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<void> deleteExpense(int id) async {
    try {
      await _dio.delete<dynamic>(ApiEndpoints.expenseById(id));
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<FinancialReport> getFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final params = {
        'start_date': FormatRupiah.formatApiDate(startDate),
        'end_date': FormatRupiah.formatApiDate(endDate),
      };
      final reportResp = await _dio.get<dynamic>(
        ApiEndpoints.financialReport,
        queryParameters: params,
      );

      List<SalesChartPoint> chartPoints = const [];
      try {
        final chartResp = await _dio.get<dynamic>(
          ApiEndpoints.salesChartReport,
          queryParameters: params,
        );
        final rawList = JsonParsers.extractList(
          chartResp.data,
          nestedKeys: const ['data', 'chart', 'items'],
        );
        chartPoints = rawList
            .map(
              (item) => SalesChartPoint(
                label: (item['label'] ?? item['date'] ?? '').toString(),
                revenue: JsonParsers.parseDouble(
                  item['revenue'] ?? item['total'] ?? item['amount'],
                ),
                transactionsCount: JsonParsers.parseInt(
                  item['transactions_count'] ?? item['count'],
                ),
              ),
            )
            .toList();
      } catch (_) {
        // Fallback jika sales_chart sudah disematkan pada endpoint laporan utama.
      }

      return FinancialReportModel.fromJson(
        JsonParsers.extractMap(reportResp.data),
        fallbackStartDate: startDate,
        fallbackEndDate: endDate,
        chartPoints: chartPoints,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Uint8List> exportFinancialReportPdf({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        ApiEndpoints.exportReportPdf,
        queryParameters: {
          'start_date': FormatRupiah.formatApiDate(startDate),
          'end_date': FormatRupiah.formatApiDate(endDate),
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }

  @override
  Future<Uint8List> exportFinancialReportCsv({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        ApiEndpoints.exportReportCsv,
        queryParameters: {
          'start_date': FormatRupiah.formatApiDate(startDate),
          'end_date': FormatRupiah.formatApiDate(endDate),
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (error) {
      throw ApiException.fromDioException(error);
    }
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return switch (AppConfig.backendMode) {
    BackendMode.mock =>
      MockFinanceRepository(ref.watch(mockOwnerStoreProvider)),
    BackendMode.restApi => FinanceRepositoryImpl(ref.watch(dioProvider)),
    BackendMode.hybrid => ref.watch(hybridFinanceRepositoryProvider),
  };
});
