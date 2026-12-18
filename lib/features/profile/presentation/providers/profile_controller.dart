import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../domain/repositories/profile_repository.dart';
import 'profile_state.dart';

class ProfileController extends Notifier<ProfileState> {
  late ProfileRepository _repository;

  @override
  ProfileState build() {
    _repository = ref.watch(profileRepositoryProvider);
    return const ProfileState();
  }

  Future<bool> updateName(String name) async {
    final currentRole = ref.read(authControllerProvider).user?.role;
    if (currentRole != UserRole.owner) {
      state = state.copyWith(
        isUpdatingProfile: false,
        profileErrorMessage: 'Profil akun Worker hanya dapat diatur oleh Owner.',
      );
      return false;
    }

    state = state.copyWith(
      isUpdatingProfile: true,
      clearProfileError: true,
    );

    try {
      final updatedUser = await _repository.updateProfile(name: name);
      ref.read(authControllerProvider.notifier).updateUser(updatedUser);
      state = state.copyWith(
        isUpdatingProfile: false,
        clearProfileError: true,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isUpdatingProfile: false,
        profileErrorMessage: error.message,
        profileFieldErrors: error.validationErrors,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isUpdatingProfile: false,
        profileErrorMessage: 'Gagal memperbarui nama profil. Silakan coba lagi.',
      );
      return false;
    }
  }

  Future<bool> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    final currentRole = ref.read(authControllerProvider).user?.role;
    if (currentRole != UserRole.owner) {
      state = state.copyWith(
        isUpdatingPassword: false,
        passwordErrorMessage:
            'Kata sandi akun Worker hanya dapat diubah oleh Owner.',
      );
      return false;
    }

    state = state.copyWith(
      isUpdatingPassword: true,
      clearPasswordError: true,
    );

    try {
      await _repository.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        newPasswordConfirmation: newPasswordConfirmation,
      );
      state = state.copyWith(
        isUpdatingPassword: false,
        clearPasswordError: true,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isUpdatingPassword: false,
        passwordErrorMessage: error.message,
        passwordFieldErrors: error.validationErrors,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isUpdatingPassword: false,
        passwordErrorMessage:
            'Gagal memperbarui kata sandi. Silakan coba lagi.',
      );
      return false;
    }
  }

  void clearErrors() {
    state = state.copyWith(
      clearProfileError: true,
      clearPasswordError: true,
    );
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);
