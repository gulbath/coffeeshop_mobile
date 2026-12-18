import '../../domain/entities/worker_account.dart';

enum WorkersStatusFilter {
  all,
  active,
  inactive;

  String get label => switch (this) {
        WorkersStatusFilter.all => 'Semua',
        WorkersStatusFilter.active => 'Aktif',
        WorkersStatusFilter.inactive => 'Nonaktif',
      };
}

class WorkersState {
  const WorkersState({
    this.workers = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.togglingIds = const {},
    this.searchQuery = '',
    this.filter = WorkersStatusFilter.all,
    this.errorMessage,
    this.formErrorMessage,
    this.fieldErrors = const {},
  });

  final List<WorkerAccount> workers;
  final bool isLoading;
  final bool isSubmitting;
  final Set<int> togglingIds;
  final String searchQuery;
  final WorkersStatusFilter filter;
  final String? errorMessage;
  final String? formErrorMessage;
  final Map<String, List<String>> fieldErrors;

  int get totalCount => workers.length;
  int get activeCount => workers.where((w) => w.isActive).length;
  int get inactiveCount => workers.where((w) => !w.isActive).length;

  List<WorkerAccount> get filteredWorkers {
    final query = searchQuery.trim().toLowerCase();
    return workers.where((worker) {
      final matchesStatus = switch (filter) {
        WorkersStatusFilter.all => true,
        WorkersStatusFilter.active => worker.isActive,
        WorkersStatusFilter.inactive => !worker.isActive,
      };
      if (!matchesStatus) return false;
      if (query.isEmpty) return true;
      return worker.name.toLowerCase().contains(query) ||
          worker.email.toLowerCase().contains(query) ||
          (worker.phone?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  String? firstFieldError(String field) {
    final errors = fieldErrors[field];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  WorkersState copyWith({
    List<WorkerAccount>? workers,
    bool? isLoading,
    bool? isSubmitting,
    Set<int>? togglingIds,
    String? searchQuery,
    WorkersStatusFilter? filter,
    String? errorMessage,
    bool clearError = false,
    String? formErrorMessage,
    bool clearFormError = false,
    Map<String, List<String>>? fieldErrors,
  }) {
    return WorkersState(
      workers: workers ?? this.workers,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      togglingIds: togglingIds ?? this.togglingIds,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      formErrorMessage:
          clearFormError ? null : (formErrorMessage ?? this.formErrorMessage),
      fieldErrors: clearFormError ? const {} : (fieldErrors ?? this.fieldErrors),
    );
  }
}
