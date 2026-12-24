import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/auth_session.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/owner/workers/domain/entities/worker_account.dart';
import '../../features/owner/workers/domain/repositories/worker_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../database/local_database.dart';
import '../database/password_hasher.dart';
import '../errors/api_exception.dart';
import '../firebase/firebase_auth_service.dart';
import '../storage/secure_storage_service.dart';
import '../sync/firestore_paths.dart';
import '../sync/firestore_sync_service.dart';
import 'session_context.dart';

AuthUser _rowToAuthUser(Map<String, Object?> row) {
  return AuthUser(
    id: row['id'] as int,
    name: (row['name'] as String?) ?? '',
    email: (row['email'] as String?) ?? '',
    role: UserRole.tryParse(row['role'] as String?) ?? UserRole.worker,
    isActive: ((row['is_active'] as int?) ?? 1) == 1,
  );
}

WorkerAccount _rowToWorkerAccount(Map<String, Object?> row) {
  return WorkerAccount(
    id: row['id'] as int,
    name: (row['name'] as String?) ?? '',
    email: (row['email'] as String?) ?? '',
    phone: row['phone'] as String?,
    role: UserRole.tryParse(row['role'] as String?) ?? UserRole.worker,
    isActive: ((row['is_active'] as int?) ?? 1) == 1,
    createdAt: DateTime.tryParse((row['created_at'] as String?) ?? ''),
    updatedAt: DateTime.tryParse((row['updated_at'] as String?) ?? ''),
  );
}

/// Autentikasi Offline-First:
/// - Saat online & Firebase aktif: verifikasi via Firebase Auth + sinkron profil
///   Firestore ke SQLite, sekaligus cache hash salted untuk login offline.
/// - Saat offline / Firebase belum dikonfigurasi: verifikasi kredensial lokal
///   terhadap SQLite `users` secara aman menggunakan `PasswordHasher`.
class HybridAuthRepository implements AuthRepository {
  const HybridAuthRepository({
    required this._localDb,
    required this._storage,
    required this._firebaseAuth,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final SecureStorageService _storage;
  final FirebaseAuthService _firebaseAuth;
  final FirestoreSyncService _syncService;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final db = await _localDb.database;

    // 1. Jika Firebase aktif dan perangkat online, prioritaskan Firebase Auth.
    if (_firebaseAuth.isAvailable && await _syncService.isOnline()) {
      try {
        final fbAccount = await _firebaseAuth.signIn(
          email: normalizedEmail,
          password: password,
        );
        if (fbAccount != null) {
          final cloudProfile =
              await _syncService.fetchUserProfileFromCloud(fbAccount.uid);

          final existing = await db.query(
            'users',
            where: 'firebase_uid = ? OR LOWER(email) = ?',
            whereArgs: [fbAccount.uid, normalizedEmail],
            limit: 1,
          );

          if (cloudProfile == null && existing.isEmpty) {
            await _firebaseAuth.signOut();
            throw ApiException(
              statusCode: 403,
              message:
                  'Profil akun belum terdaftar di Firestore (users/${fbAccount.uid}). Buat dokumen profil user di Firebase Console terlebih dahulu.',
            );
          }

          final isActive = cloudProfile != null
              ? (cloudProfile['is_active'] != false &&
                  cloudProfile['is_active'] != 0)
              : ((existing.first['is_active'] as int?) ?? 1) == 1;

          if (!isActive) {
            await _firebaseAuth.signOut();
            throw const ApiException(
              statusCode: 403,
              message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
            );
          }

          final now = DateTime.now().toUtc().toIso8601String();
          final hashed = PasswordHasher.hashPassword(password);
          final resolvedName = (cloudProfile?['name'] ??
                  fbAccount.displayName ??
                  (existing.isNotEmpty ? existing.first['name'] : null) ??
                  normalizedEmail.split('@').first)
              .toString();
          final resolvedRole = (cloudProfile?['role'] ??
                  (existing.isNotEmpty ? existing.first['role'] : null) ??
                  'worker')
              .toString();
          final resolvedPhone = cloudProfile?['phone']?.toString() ??
              (existing.isNotEmpty ? existing.first['phone'] as String? : null);

          int userId;
          if (existing.isNotEmpty) {
            userId = existing.first['id'] as int;
            await db.update(
              'users',
              {
                'firebase_uid': fbAccount.uid,
                'remote_id': fbAccount.uid,
                'name': resolvedName,
                'email': normalizedEmail,
                'phone': resolvedPhone,
                'password_hash': hashed.hash,
                'password_salt': hashed.salt,
                'role': resolvedRole == 'owner' ? 'owner' : 'worker',
                'is_active': 1,
                'updated_at': now,
                'sync_status': SyncStatus.synced,
              },
              where: 'id = ?',
              whereArgs: [userId],
            );
          } else {
            userId = await db.insert('users', {
              'firebase_uid': fbAccount.uid,
              'remote_id': fbAccount.uid,
              'name': resolvedName,
              'email': normalizedEmail,
              'phone': resolvedPhone,
              'password_hash': hashed.hash,
              'password_salt': hashed.salt,
              'role': resolvedRole == 'owner' ? 'owner' : 'worker',
              'is_active': 1,
              'created_at': now,
              'updated_at': now,
              'sync_status': SyncStatus.synced,
            });
          }

          final updatedRow = (await db.query(
            'users',
            where: 'id = ?',
            whereArgs: [userId],
            limit: 1,
          ))
              .first;

          // Tarik data real terbaru dari Cloud Firestore segera setelah login.
          try {
            await _syncService.syncNow(forceFullPull: true).timeout(
                  const Duration(seconds: 10),
                  onTimeout: () => _syncService.currentStatus,
                );
          } catch (_) {
            _syncService.scheduleBackgroundSync();
          }

          return AuthSession(
            token: LocalSessionContext.encodeToken(userId),
            user: _rowToAuthUser(updatedRow),
          );
        }
      } on ApiException catch (error) {
        if (!error.isNetworkError) rethrow;
        // Jika error jaringan saat menghubungi Firebase, fallback ke login SQLite.
      }
    }

    // 2. Fallback / Mode Lokal SQLite.
    final rows = await db.query(
      'users',
      where: 'LOWER(email) = ? AND deleted_at IS NULL',
      whereArgs: [normalizedEmail],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Email atau kata sandi salah.',
      );
    }

    final row = rows.first;
    final storedHash = (row['password_hash'] as String?) ?? '';
    final storedSalt = (row['password_salt'] as String?) ?? '';
    if (!PasswordHasher.verify(
      password: password,
      expectedHash: storedHash,
      salt: storedSalt,
    )) {
      throw const ApiException(
        statusCode: 401,
        message: 'Email atau kata sandi salah.',
      );
    }

    if (((row['is_active'] as int?) ?? 1) != 1) {
      throw const ApiException(
        statusCode: 403,
        message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
      );
    }

    final user = _rowToAuthUser(row);
    _syncService.scheduleBackgroundSync();
    return AuthSession(
      token: LocalSessionContext.encodeToken(user.id),
      user: user,
    );
  }

  @override
  Future<AuthUser> getCurrentUser() async {
    final token = await _storage.getToken();
    final userId = LocalSessionContext.parseUserId(token);
    if (userId == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    var row = rows.first;

    // Jika online & memiliki firebase_uid, validasi token & status aktif ke backend Firebase.
    final uid = row['firebase_uid'] as String?;
    if (uid != null &&
        uid.isNotEmpty &&
        _firebaseAuth.isAvailable &&
        await _syncService.isOnline()) {
      if (!_firebaseAuth.isSignedIn) {
        throw const ApiException(
          statusCode: 401,
          message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
        );
      }
      await _firebaseAuth.validateSessionToken();
      final cloudProfile = await _syncService.fetchUserProfileFromCloud(uid);
      if (cloudProfile != null) {
        final cloudActive =
            cloudProfile['is_active'] != false && cloudProfile['is_active'] != 0;
        final now = DateTime.now().toUtc().toIso8601String();
        await db.update(
          'users',
          {
            'name': (cloudProfile['name'] ?? row['name']).toString(),
            'is_active': cloudActive ? 1 : 0,
            'updated_at': (cloudProfile['updated_at'] ?? now).toString(),
            'sync_status': SyncStatus.synced,
          },
          where: 'id = ?',
          whereArgs: [userId],
        );
        row = (await db.query(
          'users',
          where: 'id = ?',
          whereArgs: [userId],
          limit: 1,
        ))
            .first;
      }
    }

    if (((row['is_active'] as int?) ?? 1) != 1) {
      throw const ApiException(
        statusCode: 403,
        message: 'Akun Anda telah dinonaktifkan oleh Owner.',
      );
    }

    _syncService.scheduleBackgroundSync();
    return _rowToAuthUser(row);
  }

  @override
  Future<void> logout() async {
    await _firebaseAuth.signOut();
  }
}

/// Manajemen profil akun Owner (offline-first SQLite + Firebase Auth & Firestore).
class HybridProfileRepository implements ProfileRepository {
  const HybridProfileRepository({
    required this._localDb,
    required this._sessionContext,
    required this._firebaseAuth,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalSessionContext _sessionContext;
  final FirebaseAuthService _firebaseAuth;
  final FirestoreSyncService _syncService;

  @override
  Future<AuthUser> updateProfile({required String name}) async {
    final userId = await _sessionContext.getCurrentUserId();
    if (userId == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    final current = rows.first;
    if (current['role'] != 'owner') {
      throw const ApiException(
        statusCode: 403,
        message: 'Data akun Worker hanya dapat diubah oleh Owner.',
      );
    }

    final trimmedName = name.trim();
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = current['remote_id'] as String;

    await db.transaction((txn) async {
      await txn.update(
        'users',
        {
          'name': trimmedName,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.users,
        localId: userId,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'firebase_uid': current['firebase_uid'],
          'name': trimmedName,
          'email': current['email'],
          'phone': current['phone'],
          'role': current['role'],
          'is_active': ((current['is_active'] as int?) ?? 1) == 1,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
      await _localDb.recordActivityLog(
        txn,
        actorName: trimmedName,
        actorRole: 'owner',
        action: 'update_profile',
        module: 'profile',
        description: 'Memperbarui nama profil menjadi $trimmedName',
      );
    });

    if (_firebaseAuth.isSignedIn && await _syncService.isOnline()) {
      try {
        await _firebaseAuth.updateDisplayName(trimmedName);
      } catch (_) {
        // Tetap aman karena profil lokal & Firestore sudah terantre.
      }
    }

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    ))
        .first;
    return _rowToAuthUser(updated);
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    final userId = await _sessionContext.getCurrentUserId();
    if (userId == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    final current = rows.first;
    if (current['role'] != 'owner') {
      throw const ApiException(
        statusCode: 403,
        message: 'Kata sandi akun Worker hanya dapat diatur oleh Owner.',
      );
    }

    final validCurrent = PasswordHasher.verify(
      password: currentPassword,
      expectedHash: (current['password_hash'] as String?) ?? '',
      salt: (current['password_salt'] as String?) ?? '',
    );
    if (!validCurrent) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kata sandi saat ini tidak sesuai.',
        validationErrors: {
          'current_password': ['Kata sandi saat ini salah.'],
        },
      );
    }

    if (newPassword != newPasswordConfirmation) {
      throw const ApiException(
        statusCode: 422,
        message: 'Konfirmasi kata sandi tidak cocok.',
        validationErrors: {
          'password_confirmation': ['Konfirmasi kata sandi tidak cocok.'],
        },
      );
    }

    if (_firebaseAuth.isSignedIn && await _syncService.isOnline()) {
      await _firebaseAuth.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    }

    final nextCred = PasswordHasher.hashPassword(newPassword);
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'users',
        {
          'password_hash': nextCred.hash,
          'password_salt': nextCred.salt,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [userId],
      );
      await _localDb.recordActivityLog(
        txn,
        actorName: (current['name'] as String?) ?? 'Owner',
        actorRole: 'owner',
        action: 'update_password',
        module: 'profile',
        description: 'Mengubah kata sandi akun Owner',
      );
    });

    _syncService.scheduleBackgroundSync();
  }
}

/// Manajemen Worker (Owner-only) berbasis SQLite + sinkronisasi Firebase Auth
/// (via secondary FirebaseApp) dan Cloud Firestore.
class HybridWorkerRepository implements WorkerRepository {
  const HybridWorkerRepository({
    required this._localDb,
    required this._sessionContext,
    required this._firebaseAuth,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalSessionContext _sessionContext;
  final FirebaseAuthService _firebaseAuth;
  final FirestoreSyncService _syncService;

  @override
  Future<List<WorkerAccount>> getWorkers({
    String? search,
    bool? isActive,
  }) async {
    final db = await _localDb.database;
    final whereClauses = <String>["role = 'worker'", 'deleted_at IS NULL'];
    final whereArgs = <Object?>[];

    if (isActive != null) {
      whereClauses.add('is_active = ?');
      whereArgs.add(isActive ? 1 : 0);
    }
    if (search != null && search.trim().isNotEmpty) {
      final like = '%${search.trim().toLowerCase()}%';
      whereClauses.add(
        '(LOWER(name) LIKE ? OR LOWER(email) LIKE ? OR LOWER(COALESCE(phone, \'\')) LIKE ?)',
      );
      whereArgs.addAll([like, like, like]);
    }

    final rows = await db.query(
      'users',
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(_rowToWorkerAccount).toList();
  }

  @override
  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (password != passwordConfirmation) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'password_confirmation': ['Konfirmasi kata sandi tidak cocok.'],
        },
      );
    }

    final db = await _localDb.database;
    final existing = await db.query(
      'users',
      columns: ['id'],
      where: 'LOWER(email) = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'email': ['Email sudah terdaftar di sistem.'],
        },
      );
    }

    String? firebaseUid;
    if (_firebaseAuth.isAvailable && await _syncService.isOnline()) {
      final createdFb = await _firebaseAuth.createWorkerAccount(
        email: normalizedEmail,
        password: password,
        displayName: name.trim(),
      );
      firebaseUid = createdFb?.uid;
    }

    final remoteId = firebaseUid ?? _localDb.generateRemoteId();
    final now = DateTime.now().toUtc().toIso8601String();
    final cred = PasswordHasher.hashPassword(password);
    final normalizedPhone =
        (phone == null || phone.trim().isEmpty) ? null : phone.trim();
    final actor = await _sessionContext.getActiveActor();

    late int insertedId;
    await db.transaction((txn) async {
      insertedId = await txn.insert('users', {
        'firebase_uid': firebaseUid,
        'remote_id': remoteId,
        'name': name.trim(),
        'email': normalizedEmail,
        'phone': normalizedPhone,
        'password_hash': cred.hash,
        'password_salt': cred.salt,
        'role': 'worker',
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.users,
        localId: insertedId,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'firebase_uid': firebaseUid,
          'name': name.trim(),
          'email': normalizedEmail,
          'phone': normalizedPhone,
          'role': 'worker',
          'is_active': true,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create_worker',
        module: 'workers',
        description: 'Menambahkan akun worker ${name.trim()} ($normalizedEmail)',
      );
    });

    _syncService.scheduleBackgroundSync();

    final createdRow = (await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [insertedId],
      limit: 1,
    ))
        .first;
    return _rowToWorkerAccount(createdRow);
  }

  @override
  Future<WorkerAccount> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      where: "id = ? AND role = 'worker'",
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Akun worker tidak ditemukan.',
      );
    }

    final normalizedEmail = email.trim().toLowerCase();
    final duplicate = await db.query(
      'users',
      columns: ['id'],
      where: 'LOWER(email) = ? AND id != ?',
      whereArgs: [normalizedEmail, id],
      limit: 1,
    );
    if (duplicate.isNotEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'email': ['Email sudah digunakan akun lain.'],
        },
      );
    }

    if (password != null &&
        password.isNotEmpty &&
        passwordConfirmation != null &&
        password != passwordConfirmation) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'password_confirmation': ['Konfirmasi kata sandi tidak cocok.'],
        },
      );
    }

    final current = rows.first;
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = current['remote_id'] as String;
    final normalizedPhone =
        (phone == null || phone.trim().isEmpty) ? null : phone.trim();
    final actor = await _sessionContext.getActiveActor();

    final updateValues = <String, Object?>{
      'name': name.trim(),
      'email': normalizedEmail,
      'phone': normalizedPhone,
      'updated_at': now,
      'sync_status': SyncStatus.pending,
    };

    if (password != null && password.isNotEmpty) {
      final cred = PasswordHasher.hashPassword(password);
      updateValues['password_hash'] = cred.hash;
      updateValues['password_salt'] = cred.salt;
    }

    await db.transaction((txn) async {
      await txn.update(
        'users',
        updateValues,
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.users,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'firebase_uid': current['firebase_uid'],
          'name': name.trim(),
          'email': normalizedEmail,
          'phone': normalizedPhone,
          'role': 'worker',
          'is_active': ((current['is_active'] as int?) ?? 1) == 1,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update_worker',
        module: 'workers',
        description: 'Memperbarui data worker ${name.trim()}',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    ))
        .first;
    return _rowToWorkerAccount(updated);
  }

  @override
  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'users',
      where: "id = ? AND role = 'worker'",
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Akun worker tidak ditemukan.',
      );
    }

    final current = rows.first;
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = current['remote_id'] as String;
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.update(
        'users',
        {
          'is_active': isActive ? 1 : 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.users,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'firebase_uid': current['firebase_uid'],
          'name': current['name'],
          'email': current['email'],
          'phone': current['phone'],
          'role': 'worker',
          'is_active': isActive,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: isActive ? 'activate_worker' : 'deactivate_worker',
        module: 'workers',
        description:
            '${isActive ? 'Mengaktifkan' : 'Menonaktifkan'} akun worker ${current['name']}',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    ))
        .first;
    return _rowToWorkerAccount(updated);
  }
}

final hybridAuthRepositoryProvider = Provider<AuthRepository>((ref) {
  return HybridAuthRepository(
    localDb: ref.watch(localDatabaseProvider),
    storage: ref.watch(secureStorageServiceProvider),
    firebaseAuth: ref.watch(firebaseAuthServiceProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});

final hybridProfileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return HybridProfileRepository(
    localDb: ref.watch(localDatabaseProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    firebaseAuth: ref.watch(firebaseAuthServiceProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});

final hybridWorkerRepositoryProvider = Provider<WorkerRepository>((ref) {
  return HybridWorkerRepository(
    localDb: ref.watch(localDatabaseProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    firebaseAuth: ref.watch(firebaseAuthServiceProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});
