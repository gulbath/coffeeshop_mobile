import 'dart:typed_data';

import '../../../catalog/domain/entities/product.dart';
import '../entities/finance_entities.dart';

abstract interface class FinanceRepository {
  Future<List<ExpenseCategory>> getExpenseCategories();

  Future<ExpenseCategory> createExpenseCategory({required String name});

  Future<ExpenseCategory> updateExpenseCategory({
    required int id,
    required String name,
    required bool isActive,
  });

  Future<List<ExpenseItem>> getExpenses({
    int? categoryId,
    DateTime? startDate,
    DateTime? endDate,
  });

  Future<ExpenseItem> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  });

  Future<ExpenseItem> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  });

  Future<void> deleteExpense(int id);

  Future<FinancialReport> getFinancialReport({
    required DateTime startDate,
    required DateTime endDate,
  });

  Future<Uint8List> exportFinancialReportPdf({
    required DateTime startDate,
    required DateTime endDate,
  });

  Future<Uint8List> exportFinancialReportCsv({
    required DateTime startDate,
    required DateTime endDate,
  });
}
