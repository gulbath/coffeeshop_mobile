import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../data/repositories/owner_dashboard_repository_impl.dart';
import '../../domain/entities/owner_dashboard_summary.dart';
import '../../domain/repositories/owner_dashboard_repository.dart';

class OwnerDashboardState {
  const OwnerDashboardState({
    this.summary,
    this.isLoading = false,
    this.errorMessage,
  });

  final OwnerDashboardSummary? summary;
  final bool isLoading;
  final String? errorMessage;

  OwnerDashboardState copyWith({
    OwnerDashboardSummary? summary,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OwnerDashboardState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OwnerDashboardController extends Notifier<OwnerDashboardState> {
  late OwnerDashboardRepository _repository;

  @override
  OwnerDashboardState build() {
    _repository = ref.watch(ownerDashboardRepositoryProvider);
    return const OwnerDashboardState();
  }

  Future<void> loadDashboard() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final summary = await _repository.getOwnerDashboard();
      state = state.copyWith(
        summary: summary,
        isLoading: false,
        clearError: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat ringkasan dashboard. Silakan coba lagi.',
      );
    }
  }
}

final ownerDashboardControllerProvider =
    NotifierProvider<OwnerDashboardController, OwnerDashboardState>(
  OwnerDashboardController.new,
);
