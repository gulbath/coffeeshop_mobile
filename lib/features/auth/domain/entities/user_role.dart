import '../../../../app/router.dart';

enum UserRole {
  owner,
  worker;

  String get value => switch (this) {
        UserRole.owner => 'owner',
        UserRole.worker => 'worker',
      };

  String get label => switch (this) {
        UserRole.owner => 'Owner',
        UserRole.worker => 'Worker',
      };

  String get homeRoute => switch (this) {
        UserRole.owner => AppRoutes.ownerDashboard,
        UserRole.worker => AppRoutes.workerDashboard,
      };

  static UserRole? tryParse(String? rawRole) {
    if (rawRole == null) return null;
    return switch (rawRole.trim().toLowerCase()) {
      'owner' => UserRole.owner,
      'worker' => UserRole.worker,
      _ => null,
    };
  }
}
