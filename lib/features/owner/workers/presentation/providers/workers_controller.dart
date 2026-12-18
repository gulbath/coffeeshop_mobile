import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../data/repositories/worker_repository_impl.dart';
import '../../domain/entities/worker_account.dart';
import '../../domain/repositories/worker_repository.dart';
import 'workers_state.dart';

class WorkersController extends Notifier<WorkersState> {
  late WorkerRepository _repository;

  @override
  WorkersState build() {
    _repository = ref.watch(workerRepositoryProvider);
    return const WorkersState();
  }

  Future<void> loadWorkers() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final workers = await _repository.getWorkers();
      state = state.copyWith(
        workers: workers,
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
        errorMessage: 'Gagal memuat daftar akun worker. Silakan coba lagi.',
      );
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setFilter(WorkersStatusFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void clearFormErrors() {
    if (state.formErrorMessage != null || state.fieldErrors.isNotEmpty) {
      state = state.copyWith(clearFormError: true);
    }
  }

  Future<bool> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      final created = await _repository.createWorker(
        name: name,
        email: email,
        password: password,
        passwordConfirmation: passwordConfirmation,
        phone: phone,
      );
      state = state.copyWith(
        workers: [created, ...state.workers],
        isSubmitting: false,
        clearFormError: true,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
        fieldErrors: error.validationErrors,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal menambahkan akun worker. Silakan coba lagi.',
      );
      return false;
    }
  }

  Future<bool> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) async {
    state = state.copyWith(isSubmitting: true, clearFormError: true);
    try {
      final updated = await _repository.updateWorker(
        id: id,
        name: name,
        email: email,
        phone: phone,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      final updatedList = state.workers
          .map((worker) => worker.id == id ? updated : worker)
          .toList();
      state = state.copyWith(
        workers: updatedList,
        isSubmitting: false,
        clearFormError: true,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: error.message,
        fieldErrors: error.validationErrors,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        formErrorMessage: 'Gagal memperbarui data worker. Silakan coba lagi.',
      );
      return false;
    }
  }

  Future<String?> toggleWorkerStatus(
    WorkerAccount worker,
    bool nextActive,
  ) async {
    if (state.togglingIds.contains(worker.id)) return null;

    final nextToggling = {...state.togglingIds, worker.id};
    state = state.copyWith(togglingIds: nextToggling);

    try {
      final updated = await _repository.toggleWorkerStatus(
        id: worker.id,
        isActive: nextActive,
      );
      final updatedList = state.workers
          .map((item) => item.id == worker.id ? updated : item)
          .toList();
      final remaining = {...state.togglingIds}..remove(worker.id);
      state = state.copyWith(
        workers: updatedList,
        togglingIds: remaining,
      );
      return null;
    } on ApiException catch (error) {
      final remaining = {...state.togglingIds}..remove(worker.id);
      state = state.copyWith(togglingIds: remaining);
      return error.message;
    } catch (_) {
      final remaining = {...state.togglingIds}..remove(worker.id);
      state = state.copyWith(togglingIds: remaining);
      return 'Gagal mengubah status akun worker.';
    }
  }
}

final workersControllerProvider =
    NotifierProvider<WorkersController, WorkersState>(WorkersController.new);
