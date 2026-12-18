import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthController extends Notifier<AuthState> {
  late AuthRepository _repository;
  late SecureStorageService _storage;

  @override
  AuthState build() {
    _repository = ref.watch(authRepositoryProvider);
    _storage = ref.watch(secureStorageServiceProvider);

    final expiredTrigger = ref.watch(sessionExpiredTriggerProvider);
    void handleSessionExpired() {
      if (state.isAuthenticated) {
        state = const AuthState.unauthenticated(
          errorMessage: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
        );
      }
    }

    expiredTrigger.addListener(handleSessionExpired);
    ref.onDispose(() => expiredTrigger.removeListener(handleSessionExpired));

    return const AuthState.unknown();
  }

  /// Memeriksa token tersimpan di Secure Storage lalu memverifikasinya ke /auth/me.
  Future<void> checkSession() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      state = const AuthState.unauthenticated();
      return;
    }

    try {
      final user = await _repository.getCurrentUser();
      await _storage.saveUserRole(user.role.value);
      state = AuthState.authenticated(user);
    } on ApiException catch (error) {
      await _storage.clearSession();
      final showMessage = error.isUnauthorized || error.isForbidden;
      state = AuthState.unauthenticated(
        errorMessage: showMessage ? error.message : null,
      );
    } catch (_) {
      await _storage.clearSession();
      state = const AuthState.unauthenticated();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
    );

    try {
      final session = await _repository.login(
        email: email,
        password: password,
      );

      await _storage.saveToken(session.token);
      await _storage.saveUserRole(session.user.role.value);

      state = AuthState.authenticated(session.user);
      return true;
    } on ApiException catch (error) {
      state = AuthState.unauthenticated(
        errorMessage: error.message,
        fieldErrors: error.validationErrors,
      );
      return false;
    } catch (_) {
      state = const AuthState.unauthenticated(
        errorMessage: 'Terjadi kesalahan saat mencoba masuk. Silakan coba lagi.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _repository.logout();
    } catch (_) {
      // Tetap lanjut hapus sesi lokal walaupun server sedang offline/token kadaluarsa.
    } finally {
      await _storage.clearSession();
      state = const AuthState.unauthenticated();
    }
  }

  void updateUser(AuthUser user) {
    if (state.isAuthenticated) {
      state = AuthState.authenticated(user);
    }
  }

  void clearError() {
    if (state.errorMessage != null || state.fieldErrors.isNotEmpty) {
      state = state.copyWith(clearError: true);
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);