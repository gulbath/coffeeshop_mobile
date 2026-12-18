import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_session.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:coffeeshop_mobile/features/owner/workers/data/models/worker_account_model.dart';
import 'package:coffeeshop_mobile/features/owner/workers/data/repositories/worker_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/workers/domain/entities/worker_account.dart';
import 'package:coffeeshop_mobile/features/owner/workers/domain/repositories/worker_repository.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _FakeSecureStorage implements SecureStorageService {
  String? token;
  String? role;

  @override
  Future<void> clearSession() async {
    token = null;
    role = null;
  }

  @override
  Future<void> deleteToken() async => token = null;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<String?> getUserRole() async => role;

  @override
  Future<void> saveToken(String value) async => token = value;

  @override
  Future<void> saveUserRole(String value) async => role = value;
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.activeUser);

  AuthUser? activeUser;

  @override
  Future<AuthUser> getCurrentUser() async {
    if (activeUser == null) {
      throw const ApiException(statusCode: 401, message: 'Unauthenticated');
    }
    return activeUser!;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() async {
    activeUser = null;
  }
}

class _FakeWorkerRepository implements WorkerRepository {
  _FakeWorkerRepository(List<WorkerAccount> initial)
      : _workers = List.of(initial);

  final List<WorkerAccount> _workers;
  int _nextId = 100;

  @override
  Future<List<WorkerAccount>> getWorkers({
    String? search,
    bool? isActive,
  }) async {
    return List.unmodifiable(_workers);
  }

  @override
  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  }) async {
    final created = WorkerAccount(
      id: _nextId++,
      name: name,
      email: email,
      phone: (phone == null || phone.isEmpty) ? null : phone,
      role: UserRole.worker,
      isActive: true,
    );
    _workers.insert(0, created);
    return created;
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
    final index = _workers.indexWhere((w) => w.id == id);
    if (index == -1) {
      throw const ApiException(statusCode: 404, message: 'Worker tidak ditemukan.');
    }
    final updated = _workers[index].copyWith(
      name: name,
      email: email,
      phone: phone?.isEmpty == true ? null : phone,
      clearPhone: phone?.isEmpty == true,
    );
    _workers[index] = updated;
    return updated;
  }

  @override
  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  }) async {
    final index = _workers.indexWhere((w) => w.id == id);
    if (index == -1) {
      throw const ApiException(statusCode: 404, message: 'Worker tidak ditemukan.');
    }
    final updated = _workers[index].copyWith(isActive: isActive);
    _workers[index] = updated;
    return updated;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const ownerUser = AuthUser(
    id: 1,
    name: 'Raka Owner',
    email: 'owner@kedai.id',
    role: UserRole.owner,
    isActive: true,
  );

  const workerUser = AuthUser(
    id: 2,
    name: 'Andi Kasir',
    email: 'andi@kedai.id',
    role: UserRole.worker,
    isActive: true,
  );

  final sampleWorkers = [
    const WorkerAccount(
      id: 10,
      name: 'Budi Santoso',
      email: 'budi@kedai.id',
      phone: '081234567890',
      isActive: true,
    ),
    const WorkerAccount(
      id: 11,
      name: 'Siti Rahma',
      email: 'siti@kedai.id',
      isActive: false,
    ),
  ];

  group('WorkerAccountModel', () {
    test('parses numeric and string active status flags accurately', () {
      final activeWorker = WorkerAccountModel.fromJson({
        'id': 1,
        'name': 'Dina Putri',
        'email': 'dina@kedai.id',
        'phone': '081299998888',
        'role': 'worker',
        'is_active': 1,
      });
      expect(activeWorker.id, 1);
      expect(activeWorker.name, 'Dina Putri');
      expect(activeWorker.initials, 'DP');
      expect(activeWorker.isActive, isTrue);
      expect(activeWorker.role, UserRole.worker);

      final inactiveWorker = WorkerAccountModel.fromJson({
        'id': '2',
        'name': 'Rudi',
        'email': 'rudi@kedai.id',
        'status': 'inactive',
      });
      expect(inactiveWorker.id, 2);
      expect(inactiveWorker.initials, 'R');
      expect(inactiveWorker.isActive, isFalse);
    });
  });

  testWidgets('Owner can view, search, and filter workers by status',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()..token = 'token-owner';
    final authRepo = _FakeAuthRepository(ownerUser);
    final workerRepo = _FakeWorkerRepository(sampleWorkers);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
          workerRepositoryProvider.overrideWithValue(workerRepo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('owner_menu_workers')));
    await tester.pumpAndSettle();

    expect(find.text('Manajemen Worker'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Siti Rahma'), findsOneWidget);

    // Filter hanya Nonaktif
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('workers_status_filter')),
        matching: find.text('Nonaktif'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsNothing);
    expect(find.text('Siti Rahma'), findsOneWidget);

    // Kembali ke Semua dan cari nama Budi
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('workers_status_filter')),
        matching: find.text('Semua'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('workers_search_field')),
      'budi',
    );
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Siti Rahma'), findsNothing);
  });

  testWidgets('Owner can add, edit, and toggle worker active status',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()..token = 'token-owner';
    final authRepo = _FakeAuthRepository(ownerUser);
    final workerRepo = _FakeWorkerRepository(sampleWorkers);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
          workerRepositoryProvider.overrideWithValue(workerRepo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('owner_menu_workers')));
    await tester.pumpAndSettle();

    // 1. Tambah Worker via Bottom Sheet
    await tester.tap(find.byKey(const Key('workers_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Tambah Worker'), findsOneWidget);
    expect(
      find.text('Peran dikunci sebagai Worker oleh sistem.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('worker_form_name_field')),
      'Tono Barista',
    );
    await tester.enterText(
      find.byKey(const Key('worker_form_email_field')),
      'tono@kedai.id',
    );
    await tester.enterText(
      find.byKey(const Key('worker_form_password_field')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const Key('worker_form_password_confirm_field')),
      'password123',
    );

    final submitBtn = find.byKey(const Key('worker_form_submit_button'));
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Tono Barista'), findsOneWidget);

    // 2. Ubah Data Worker Budi
    final editBudiBtn = find.byKey(const Key('worker_edit_button_10'));
    await tester.ensureVisible(editBudiBtn);
    await tester.tap(editBudiBtn);
    await tester.pumpAndSettle();

    expect(find.text('Ubah Data Worker'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('worker_form_name_field')),
      'Budi Pratama',
    );
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Budi Pratama'), findsOneWidget);

    // 3. Nonaktifkan Worker Budi via iOS Toggle Switch
    final budiSwitch = find.byKey(const Key('worker_status_switch_10'));
    await tester.ensureVisible(budiSwitch);
    expect(tester.widget<CupertinoSwitch>(budiSwitch).value, isTrue);

    await tester.tap(budiSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Nonaktifkan Akun Worker'), findsOneWidget);
    await tester.tap(find.text('Nonaktifkan'));
    await tester.pumpAndSettle();

    expect(tester.widget<CupertinoSwitch>(budiSwitch).value, isFalse);

    // 4. Aktifkan kembali Worker Budi
    await tester.tap(budiSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(budiSwitch).value, isTrue);
  });

  testWidgets('RBAC blocks Worker from accessing /owner/workers route',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()..token = 'token-worker';
    final authRepo = _FakeAuthRepository(workerUser);
    final workerRepo = _FakeWorkerRepository(sampleWorkers);

    final container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(authRepo),
        workerRepositoryProvider.overrideWithValue(workerRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Worker'), findsOneWidget);
    expect(find.text('Manajemen Worker'), findsNothing);

    // Worker mencoba menerobos langsung ke /owner/workers
    container.read(appRouterProvider).go(AppRoutes.ownerWorkers);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Worker'), findsOneWidget);
    expect(find.text('Manajemen Worker'), findsNothing);
  });
}
