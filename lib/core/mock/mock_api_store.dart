import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/auth_session.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/auth/domain/entities/user_role.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/owner/workers/domain/entities/worker_account.dart';
import '../../features/owner/workers/domain/repositories/worker_repository.dart';
import '../../features/profile/domain/repositories/profile_repository.dart';
import '../errors/api_exception.dart';
import '../storage/secure_storage_service.dart';

class _MockAccountRecord {
  _MockAccountRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    required this.isActive,
    this.phone,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final int id;
  String name;
  String email;
  String? phone;
  String password;
  final UserRole role;
  bool isActive;
  final DateTime createdAt;
  DateTime updatedAt;

  AuthUser toAuthUser() => AuthUser(
        id: id,
        name: name,
        email: email,
        role: role,
        isActive: isActive,
      );

  WorkerAccount toWorkerAccount() => WorkerAccount(
        id: id,
        name: name,
        email: email,
        phone: phone,
        role: role,
        isActive: isActive,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

/// Penyimpanan in-memory khusus mode debug (`--dart-define=USE_MOCK_API=true`).
class MockApiStore {
  MockApiStore({this.simulatedDelay = const Duration(milliseconds: 220)})
      : _accounts = [
          _MockAccountRecord(
            id: 1,
            name: 'Raka Owner',
            email: 'owner@kedai.id',
            phone: '081100001111',
            password: 'secret123',
            role: UserRole.owner,
            isActive: true,
          ),
          _MockAccountRecord(
            id: 2,
            name: 'Andi Kasir',
            email: 'worker@kedai.id',
            phone: '081234567890',
            password: 'secret123',
            role: UserRole.worker,
            isActive: true,
          ),
          _MockAccountRecord(
            id: 3,
            name: 'Budi Santoso',
            email: 'budi@kedai.id',
            phone: '081298765432',
            password: 'secret123',
            role: UserRole.worker,
            isActive: true,
          ),
          _MockAccountRecord(
            id: 4,
            name: 'Siti Rahma',
            email: 'siti@kedai.id',
            phone: '081377778888',
            password: 'secret123',
            role: UserRole.worker,
            isActive: false,
          ),
        ];

  final Duration simulatedDelay;
  final List<_MockAccountRecord> _accounts;
  int _nextId = 5;
  int? _activeUserId;

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  _MockAccountRecord? _findById(int id) {
    for (final account in _accounts) {
      if (account.id == id) return account;
    }
    return null;
  }

  _MockAccountRecord? _findByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final account in _accounts) {
      if (account.email.toLowerCase() == normalized) return account;
    }
    return null;
  }

  int? _parseTokenUserId(String? token) {
    if (token == null || !token.startsWith('mock-token-')) return null;
    return int.tryParse(token.substring('mock-token-'.length));
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    await _delay();
    final account = _findByEmail(email);
    if (account == null || account.password != password) {
      throw const ApiException(
        statusCode: 401,
        message: 'Email atau kata sandi salah.',
      );
    }
    if (!account.isActive) {
      throw const ApiException(
        statusCode: 403,
        message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
      );
    }

    _activeUserId = account.id;
    return AuthSession(
      token: 'mock-token-${account.id}',
      user: account.toAuthUser(),
    );
  }

  Future<AuthUser> getCurrentUser(String? savedToken) async {
    await _delay();
    final userId = _activeUserId ?? _parseTokenUserId(savedToken);
    final account = userId == null ? null : _findById(userId);
    if (account == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    if (!account.isActive) {
      throw const ApiException(
        statusCode: 403,
        message: 'Akun Anda telah dinonaktifkan oleh Owner.',
      );
    }
    _activeUserId = account.id;
    return account.toAuthUser();
  }

  Future<void> logout() async {
    await _delay();
    _activeUserId = null;
  }

  Future<List<WorkerAccount>> getWorkers() async {
    await _delay();
    return _accounts
        .where((account) => account.role == UserRole.worker)
        .map((account) => account.toWorkerAccount())
        .toList();
  }

  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) async {
    await _delay();
    if (_findByEmail(email) != null) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'email': ['Email sudah terdaftar di sistem.'],
        },
      );
    }
    if (password != passwordConfirmation) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'password_confirmation': ['Konfirmasi kata sandi tidak cocok.'],
        },
      );
    }

    final record = _MockAccountRecord(
      id: _nextId++,
      name: name.trim(),
      email: email.trim(),
      phone: (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
      password: password,
      role: UserRole.worker,
      isActive: true,
    );
    _accounts.insert(1, record);
    return record.toWorkerAccount();
  }

  Future<WorkerAccount> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) async {
    await _delay();
    final record = _findById(id);
    if (record == null || record.role != UserRole.worker) {
      throw const ApiException(
        statusCode: 404,
        message: 'Akun worker tidak ditemukan.',
      );
    }

    final existingWithEmail = _findByEmail(email);
    if (existingWithEmail != null && existingWithEmail.id != id) {
      throw const ApiException(
        statusCode: 422,
        message: 'Periksa kembali data yang Anda masukkan.',
        validationErrors: {
          'email': ['Email sudah digunakan akun lain.'],
        },
      );
    }

    record.name = name.trim();
    record.email = email.trim();
    record.phone =
        (phone == null || phone.trim().isEmpty) ? null : phone.trim();
    if (password != null && password.isNotEmpty) {
      record.password = password;
    }
    record.updatedAt = DateTime.now();
    return record.toWorkerAccount();
  }

  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  }) async {
    await _delay();
    final record = _findById(id);
    if (record == null || record.role != UserRole.worker) {
      throw const ApiException(
        statusCode: 404,
        message: 'Akun worker tidak ditemukan.',
      );
    }
    record.isActive = isActive;
    record.updatedAt = DateTime.now();
    return record.toWorkerAccount();
  }

  Future<AuthUser> updateProfile({
    required String name,
    required String? savedToken,
  }) async {
    await _delay();
    final userId = _activeUserId ?? _parseTokenUserId(savedToken);
    final record = userId == null ? null : _findById(userId);
    if (record == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    if (record.role != UserRole.owner) {
      throw const ApiException(
        statusCode: 403,
        message: 'Data akun Worker hanya dapat diubah oleh Owner.',
      );
    }
    record.name = name.trim();
    record.updatedAt = DateTime.now();
    return record.toAuthUser();
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
    required String? savedToken,
  }) async {
    await _delay();
    final userId = _activeUserId ?? _parseTokenUserId(savedToken);
    final record = userId == null ? null : _findById(userId);
    if (record == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    if (record.role != UserRole.owner) {
      throw const ApiException(
        statusCode: 403,
        message: 'Kata sandi akun Worker hanya dapat diatur oleh Owner.',
      );
    }
    if (record.password != currentPassword) {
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
    record.password = newPassword;
    record.updatedAt = DateTime.now();
  }
}

final mockApiStoreProvider = Provider<MockApiStore>((ref) {
  return MockApiStore();
});

class MockAuthRepository implements AuthRepository {
  const MockAuthRepository(this._store, this._storage);

  final MockApiStore _store;
  final SecureStorageService _storage;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) {
    return _store.login(email: email, password: password);
  }

  @override
  Future<AuthUser> getCurrentUser() async {
    final token = await _storage.getToken();
    return _store.getCurrentUser(token);
  }

  @override
  Future<void> logout() => _store.logout();
}

class MockWorkerRepository implements WorkerRepository {
  const MockWorkerRepository(this._store);

  final MockApiStore _store;

  @override
  Future<List<WorkerAccount>> getWorkers({String? search, bool? isActive}) {
    return _store.getWorkers();
  }

  @override
  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) {
    return _store.createWorker(
      name: name,
      email: email,
      password: password,
      passwordConfirmation: passwordConfirmation,
      phone: phone,
    );
  }

  @override
  Future<WorkerAccount> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  }) {
    return _store.updateWorker(
      id: id,
      name: name,
      email: email,
      phone: phone,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }

  @override
  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  }) {
    return _store.toggleWorkerStatus(id: id, isActive: isActive);
  }
}

class MockProfileRepository implements ProfileRepository {
  const MockProfileRepository(this._store, this._storage);

  final MockApiStore _store;
  final SecureStorageService _storage;

  @override
  Future<AuthUser> updateProfile({required String name}) async {
    final token = await _storage.getToken();
    return _store.updateProfile(name: name, savedToken: token);
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    final token = await _storage.getToken();
    return _store.updatePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      newPasswordConfirmation: newPasswordConfirmation,
      savedToken: token,
    );
  }
}
