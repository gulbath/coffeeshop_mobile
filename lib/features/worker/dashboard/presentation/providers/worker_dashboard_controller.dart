import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../../../pos/data/repositories/pos_repository_impl.dart';
import '../../../../pos/domain/entities/pos_entities.dart';
import '../../../../pos/domain/repositories/pos_repository.dart';

class WorkerDashboardState {
  const WorkerDashboardState({
    this.summary,
    this.isLoading = false,
    this.errorMessage,
  });

  final WorkerDashboardSummary? summary;
  final bool isLoading;
  final String? errorMessage;

  WorkerDashboardState copyWith({
    WorkerDashboardSummary? summary,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WorkerDashboardState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class WorkerDashboardController extends Notifier<WorkerDashboardState> {
  late PosRepository _repository;

  @override
  WorkerDashboardState build() {
    _repository = ref.watch(posRepositoryProvider);
    return const WorkerDashboardState();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final summary = await _repository.getWorkerDashboard();
      state = state.copyWith(
        summary: summary,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat ringkasan shift kasir.',
      );
    }
  }
}

final workerDashboardControllerProvider =
    NotifierProvider<WorkerDashboardController, WorkerDashboardState>(
  WorkerDashboardController.new,
);
