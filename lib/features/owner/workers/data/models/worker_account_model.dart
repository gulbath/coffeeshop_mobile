import '../../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/worker_account.dart';

class WorkerAccountModel extends WorkerAccount {
  const WorkerAccountModel({
    required super.id,
    required super.name,
    required super.email,
    required super.isActive,
    super.phone,
    super.role,
    super.createdAt,
    super.updatedAt,
  });

  factory WorkerAccountModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final rawPhone = json['phone']?.toString().trim();
    final role =
        UserRole.tryParse(json['role']?.toString()) ?? UserRole.worker;

    return WorkerAccountModel(
      id: id,
      name: (json['name'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      phone: (rawPhone == null || rawPhone.isEmpty) ? null : rawPhone,
      role: role,
      isActive: _parseActiveStatus(json),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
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

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString());
  }
}
