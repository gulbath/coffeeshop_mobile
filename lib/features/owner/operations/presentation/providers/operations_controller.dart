import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/errors/api_exception.dart';
import '../../data/repositories/operations_repository_impl.dart';
import '../../domain/entities/operations_entities.dart';
import '../../domain/repositories/operations_repository.dart';

class OperationsState {
  const OperationsState({
    this.settings,
    this.logs = const [],
    this.notifications = const [],
    this.selectedLogModule = 'all',
    this.isLoading = false,
    this.isSavingSettings = false,
    this.errorMessage,
  });

  final ShopSettings? settings;
  final List<ActivityLogItem> logs;
  final List<AppNotificationItem> notifications;
  final String selectedLogModule;
  final bool isLoading;
  final bool isSavingSettings;
  final String? errorMessage;

  int get unreadNotificationsCount =>
      notifications.where((n) => !n.isRead).length;

  OperationsState copyWith({
    ShopSettings? settings,
    List<ActivityLogItem>? logs,
    List<AppNotificationItem>? notifications,
    String? selectedLogModule,
    bool? isLoading,
    bool? isSavingSettings,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OperationsState(
      settings: settings ?? this.settings,
      logs: logs ?? this.logs,
      notifications: notifications ?? this.notifications,
      selectedLogModule: selectedLogModule ?? this.selectedLogModule,
      isLoading: isLoading ?? this.isLoading,
      isSavingSettings: isSavingSettings ?? this.isSavingSettings,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class OperationsController extends Notifier<OperationsState> {
  late OperationsRepository _repository;

  @override
  OperationsState build() {
    _repository = ref.watch(operationsRepositoryProvider);
    return const OperationsState();
  }

  Future<void> loadSettings() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final settings = await _repository.getShopSettings();
      state = state.copyWith(settings: settings, isLoading: false);
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat pengaturan kedai.',
      );
    }
  }

  Future<String?> saveSettings(ShopSettings updated) async {
    state = state.copyWith(isSavingSettings: true, clearError: true);
    try {
      final saved = await _repository.updateShopSettings(updated);
      state = state.copyWith(settings: saved, isSavingSettings: false);
      return null;
    } on ApiException catch (error) {
      state = state.copyWith(isSavingSettings: false);
      return error.message;
    } catch (_) {
      state = state.copyWith(isSavingSettings: false);
      return 'Gagal menyimpan pengaturan kedai.';
    }
  }

  Future<void> loadActivityLogs({String? module}) async {
    final targetModule = module ?? state.selectedLogModule;
    state = state.copyWith(
      isLoading: true,
      selectedLogModule: targetModule,
      clearError: true,
    );
    try {
      final logs = await _repository.getActivityLogs(
        module: targetModule == 'all' ? null : targetModule,
      );
      state = state.copyWith(logs: logs, isLoading: false);
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat log aktivitas.',
      );
    }
  }

  Future<void> loadNotifications() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final notifications = await _repository.getNotifications();
      state = state.copyWith(notifications: notifications, isLoading: false);
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat notifikasi.',
      );
    }
  }

  Future<void> markNotificationRead(int id) async {
    try {
      await _repository.markNotificationRead(id);
      state = state.copyWith(
        notifications: state.notifications
            .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
            .toList(),
      );
    } catch (_) {
      // Keep UI responsive
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _repository.markAllNotificationsRead();
      state = state.copyWith(
        notifications:
            state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
      );
    } catch (_) {
      // Keep UI responsive
    }
  }
}

final operationsControllerProvider =
    NotifierProvider<OperationsController, OperationsState>(
  OperationsController.new,
);
