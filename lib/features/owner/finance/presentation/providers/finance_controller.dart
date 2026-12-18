import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/utils/report_export_helper.dart';
import '../../../catalog/domain/entities/product.dart';
import '../../data/repositories/finance_repository_impl.dart';
import '../../domain/entities/finance_entities.dart';
import '../../domain/repositories/finance_repository.dart';

enum ReportDatePreset {
  today,
  last7Days,
  last30Days,
  custom;

  String get label => switch (this) {
        ReportDatePreset.today => 'Hari Ini',
        ReportDatePreset.last7Days => '7 Hari',
        ReportDatePreset.last30Days => '30 Hari',
        ReportDatePreset.custom => 'Kustom',
      };
}

class FinanceState {
  const FinanceState({
    required this.startDate,
    required this.endDate,
    this.preset = ReportDatePreset.last7Days,
    this.categories = const [],
    this.expenses = const [],
    this.report,
    this.selectedExpenseCategoryId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.isExporting = false,
    this.errorMessage,
    this.formErrorMessage,
  });

  final DateTime startDate;
  final DateTime endDate;
  final ReportDatePreset preset;
  final List<ExpenseCategory> categories;
  final List<ExpenseItem> expenses;
  final FinancialReport? report;
  final int? selectedExpenseCategoryId;
  final bool isLoading;
  final bool isSubmitting;
  final bool isExporting;
  final String? errorMessage;
  final String? formErrorMessage;

  double get totalFilteredExpenses =>
      expenses.fold<double>(0, (sum, e) => sum + e.amount);

  FinanceState copyWith({
    DateTime? startDate,
    DateTime? endDate,
    ReportDatePreset? preset,
    List<ExpenseCategory>? categories,
    List<ExpenseItem>? expenses,
    FinancialReport? report,
    int? selectedExpenseCategoryId,
    bool clearSelectedCategory = false,
    bool? isLoading,
    bool? isSubmitting,
    bool? isExporting,
    String? errorMessage,
    bool clearError = false,
    String? formErrorMessage,
    bool clearFormError = false,
  }) {
    return FinanceState(
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      preset: preset ?? this.preset,
      categories: categories ?? this.categories,
      expenses: expenses ?? this.expenses,
      report: report ?? this.report,
      selectedExpenseCategoryId: clearSelectedCategory
          ? null
          : (selectedExpenseCategoryId ?? this.selectedExpenseCategoryId),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isExporting: isExporting ?? this.isExporting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      formErrorMessage:
          clearFormError ? null : (formErrorMessage ?? this.formErrorMessage),
    );
  }
}

class FinanceController extends Notifier<FinanceState> {
  late FinanceRepository _repository;

  @override
  FinanceState build() {
    _repository = ref.watch(financeRepositoryProvider);
    final now = DateTime.now();
    return FinanceState(
      startDate: now.subtract(const Duration(days: 6)),
      endDate: now,
    );
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _repository.getExpenseCategories(),
        _repository.getExpenses(
          categoryId: state.selectedExpenseCategoryId,
          startDate: state.startDate,
          endDate: state.endDate,
        ),
        _repository.getFinancialReport(
          startDate: state.startDate,
          endDate: state.endDate,
        ),
      ]);
      state = state.copyWith(
        categories: results[0] as List<ExpenseCategory>,
        expenses: results[1] as List<ExpenseItem>,
        report: results[2] as FinancialReport,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat data keuangan dan laporan.',
      );
    }
  }

  Future<void> selectPreset(ReportDatePreset preset) async {
    final now = DateTime.now();
    final start = switch (preset) {
      ReportDatePreset.today => DateTime(now.year, now.month, now.day),
      ReportDatePreset.last7Days => now.subtract(const Duration(days: 6)),
      ReportDatePreset.last30Days => now.subtract(const Duration(days: 29)),
      ReportDatePreset.custom => state.startDate,
    };
    state = state.copyWith(
      preset: preset,
      startDate: start,
      endDate: now,
    );
    await loadAll();
  }

  Future<void> setCustomDateRange(DateTime start, DateTime end) async {
    state = state.copyWith(
      preset: ReportDatePreset.custom,
      startDate: start,
      endDate: end,
    );
    await loadAll();
  }

  Future<void> setExpenseCategoryFilter(int? categoryId) async {
    if (categoryId == null) {
      state = state.copyWith(clearSelectedCategory: true);
    } else {
      state = state.copyWith(selectedExpenseCategoryId: categoryId);
    }
    await loadAll();
  }

  void clearFormError() {
    if (state.formErrorMessage != null) {
      state = state.copyWith(clearFormError: true);
    }
  }

  Future<bool> createExpenseCategory(String name) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.createExpenseCategory(name: name);
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal menambahkan kategori pengeluaran.',
      );
      return false;
    }
  }

  Future<bool> createExpense({
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.createExpense(
        categoryId: categoryId,
        title: title,
        amount: amount,
        expenseDate: expenseDate,
        notes: notes,
        receiptImage: receiptImage,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal mencatat pengeluaran.',
      );
      return false;
    }
  }

  Future<bool> updateExpense({
    required int id,
    required int categoryId,
    required String title,
    required double amount,
    required DateTime expenseDate,
    String? notes,
    SelectedUploadImage? receiptImage,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      await _repository.updateExpense(
        id: id,
        categoryId: categoryId,
        title: title,
        amount: amount,
        expenseDate: expenseDate,
        notes: notes,
        receiptImage: receiptImage,
      );
      await loadAll();
      state = state.copyWith(isSubmitting: false);
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal memperbarui pengeluaran.',
      );
      return false;
    }
  }

  Future<String?> deleteExpense(int id) async {
    try {
      await _repository.deleteExpense(id);
      await loadAll();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Gagal menghapus pengeluaran.';
    }
  }

  Future<String> exportReport({required bool asPdf}) async {
    state = state.copyWith(isExporting: true);
    try {
      final start = FormatRupiah.formatApiDate(state.startDate);
      final end = FormatRupiah.formatApiDate(state.endDate);
      final bytes = asPdf
          ? await _repository.exportFinancialReportPdf(
              startDate: state.startDate,
              endDate: state.endDate,
            )
          : await _repository.exportFinancialReportCsv(
              startDate: state.startDate,
              endDate: state.endDate,
            );
      final ext = asPdf ? 'pdf' : 'csv';
      final fileName = 'laporan-keuangan-$start-sd-$end.$ext';
      await ReportExportHelper.saveAndShareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: asPdf ? 'application/pdf' : 'text/csv',
        shareText: 'Laporan Keuangan LIMA ($start s/d $end)',
      );
      state = state.copyWith(isExporting: false);
      return 'Laporan $fileName siap dibagikan.';
    } on ApiException catch (error) {
      state = state.copyWith(isExporting: false);
      return error.message;
    } catch (_) {
      state = state.copyWith(isExporting: false);
      return 'Gagal mengekspor laporan keuangan.';
    }
  }
}

final financeControllerProvider =
    NotifierProvider<FinanceController, FinanceState>(FinanceController.new);
