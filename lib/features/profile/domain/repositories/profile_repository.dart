import '../../../auth/domain/entities/auth_user.dart';

abstract interface class ProfileRepository {
  Future<AuthUser> updateProfile({
    required String name,
  });

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  });
}
