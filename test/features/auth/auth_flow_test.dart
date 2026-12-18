import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_session.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:material_ui/material_ui.dart';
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
  AuthUser? activeUser;
  bool logoutCalled = false;

  static const ownerUser = AuthUser(
    id: 1,
    name: 'Raka Owner',
    email: 'owner@kedai.id',
    role: UserRole.owner,
    isActive: true,
  );

  static const workerUser = AuthUser(
    id: 2,
    name: 'Andi Worker',
    email: 'worker@kedai.id',
    role: UserRole.worker,
    isActive: true,
  );

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (email == 'owner@kedai.id' && password == 'secret123') {
      activeUser = ownerUser;
      return const AuthSession(token: 'token-owner', user: ownerUser);
    }
    if (email == 'worker@kedai.id' && password == 'secret123') {
      activeUser = workerUser;
      return const AuthSession(token: 'token-worker', user: workerUser);
    }
    if (email == 'inactive@kedai.id') {
      throw const ApiException(
        statusCode: 403,
        message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
      );
    }
    throw const ApiException(
      statusCode: 401,
      message: 'Email atau kata sandi salah.',
    );
  }

  @override
  Future<AuthUser> getCurrentUser() async {
    if (activeUser == null) {
      throw const ApiException(statusCode: 401, message: 'Unauthenticated');
    }
    return activeUser!;
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
    activeUser = null;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Owner login saves token and navigates to Owner Dashboard',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage();
    final repo = _FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'owner@kedai.id',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'secret123',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Owner'), findsOneWidget);
    expect(find.text('Raka Owner'), findsOneWidget);
    expect(storage.token, 'token-owner');
    expect(storage.role, 'owner');
  });

  testWidgets('Worker login routes to Worker Dashboard and blocks Owner route',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage();
    final repo = _FakeAuthRepository();
    final container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(repo),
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

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'worker@kedai.id',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'secret123',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Worker'), findsOneWidget);

    // Simulasi Worker mencoba menerobos rute Owner
    container.read(appRouterProvider).go(AppRoutes.ownerDashboard);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Worker'), findsOneWidget);
    expect(find.text('Dashboard Owner'), findsNothing);
  });

  testWidgets('Inactive account login is rejected with clear error message',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage();
    final repo = _FakeAuthRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'inactive@kedai.id',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'secret123',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(
      find.text('Akun Anda berstatus nonaktif. Hubungi Owner kedai.'),
      findsOneWidget,
    );
    expect(storage.token, isNull);
  });

  testWidgets('Logout revokes session, clears storage, and returns to Login',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()..token = 'token-owner';
    final repo = _FakeAuthRepository()
      ..activeUser = _FakeAuthRepository.ownerUser;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Owner'), findsOneWidget);

    await tester.tap(find.byKey(const Key('owner_logout_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(repo.logoutCalled, isTrue);
    expect(storage.token, isNull);
    expect(find.text('Masuk'), findsOneWidget);
  });
}