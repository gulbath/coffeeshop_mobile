import '../../../../core/errors/api_exception.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/user_role.dart';

class AuthUserModel extends AuthUser {
  const AuthUserModel({
    required super.id,
    required super.name,
    required super.email,
    required super.role,
    required super.isActive,
  });

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    final role = UserRole.tryParse(json['role']?.toString());
    if (role == null) {
      throw const ApiException(
        message: 'Peran akun tidak valid. Hubungi Owner kedai.',
      );
    }

    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    return AuthUserModel(
      id: id,
      name: (json['name'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      role: role,
      isActive: _parseActiveStatus(json),
    );
  }

  static bool _parseActiveStatus(Map<String, dynamic> json) {
    final rawIsActive = json['is_active'];
    if (rawIsActive is bool) return rawIsActive;
    if (rawIsActive is num) return rawIsActive == 1;
    if (rawIsActive is String) {
      final normalized = rawIsActive.trim().toLowerCase();
      if (normalized == '1' || normalized == 'true') return true;
      if (normalized == '0' || normalized == 'false') return false;
    }

    final rawStatus = json['status']?.toString().trim().toLowerCase();
    if (rawStatus != null && rawStatus.isNotEmpty) {
      return rawStatus == 'active';
    }

    return true;
  }
}