import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/user_role.dart';
import '../database/local_database.dart';
import '../storage/secure_storage_service.dart';

class ActiveActorInfo {
  const ActiveActorInfo({
    this.userId,
    required this.name,
    required this.role,
  });

  final int? userId;
  final String name;
  final UserRole role;
}

/// Membaca informasi pengguna aktif dari token sesi lokal + tabel `users` SQLite
/// agar audit log, mutasi stok, dan transaksi POS mencatat pelaku sebenarnya.
class LocalSessionContext {
  const LocalSessionContext(this._localDb, this._storage);

  final LocalDatabase _localDb;
  final SecureStorageService _storage;

  static const String tokenPrefix = 'lima-local-session-';

  static String encodeToken(int userId) => '$tokenPrefix$userId';

  static int? parseUserId(String? token) {
    if (token == null || token.isEmpty) return null;
    if (token.startsWith(tokenPrefix)) {
      return int.tryParse(token.substring(tokenPrefix.length));
    }
    return null;
  }

  Future<int?> getCurrentUserId() async {
    final token = await _storage.getToken();
    return parseUserId(token);
  }

  Future<ActiveActorInfo> getActiveActor({
    String fallbackName = 'Owner',
    UserRole fallbackRole = UserRole.owner,
  }) async {
    final userId = await getCurrentUserId();
    if (userId == null) {
      return ActiveActorInfo(name: fallbackName, role: fallbackRole);
    }
    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      columns: ['id', 'name', 'role'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return ActiveActorInfo(name: fallbackName, role: fallbackRole);
    }
    final row = rows.first;
    return ActiveActorInfo(
      userId: row['id'] as int,
      name: (row['name'] as String?) ?? fallbackName,
      role: UserRole.tryParse(row['role'] as String?) ?? fallbackRole,
    );
  }
}

final localSessionContextProvider = Provider<LocalSessionContext>((ref) {
  return LocalSessionContext(
    ref.watch(localDatabaseProvider),
    ref.watch(secureStorageServiceProvider),
  );
});
