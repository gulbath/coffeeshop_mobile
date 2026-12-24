import 'dart:async';

import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/core/widgets/bouncing_dots_loader.dart';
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
  Completer<AuthUser>? pendingMeCompleter;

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
    if (pendingMeCompleter != null) {
      return pendingMeCompleter!.future;
    }
    if (activeUser == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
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
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.byKey(const Key('lima_login_screen')), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets(
      'Cold start unauthenticated shows clean animated Splash for ~3.2s then transitions to Login',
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

    // Pada 0.5 detik: Splash tampil bersih tanpa tombol, loader, form, atau tagline
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('lima_splash_screen')), findsOneWidget);
    expect(find.byKey(const Key('splash_logo_animated')), findsOneWidget);
    expect(find.byType(BouncingDotsLoader), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('lima_login_screen')), findsNothing);

    // Pada 2.5 detik: masih stabil di Splash Screen
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.byKey(const Key('lima_splash_screen')), findsOneWidget);
    expect(find.byKey(const Key('lima_login_screen')), findsNothing);

    // Setelah animasi 3.2 detik selesai + transisi fade: berpindah ke Login
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.byKey(const Key('lima_login_screen')), findsOneWidget);
    expect(find.text('LIMA'), findsOneWidget);
    expect(find.text('Sistem Manajemen Operasional Kedai'), findsOneWidget);
    expect(
      find.text(
        'Akses akun dikelola oleh Owner. Hubungi pemilik kedai jika terkendala login.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Daftar'), findsNothing);
    expect(find.textContaining('Lupa'), findsNothing);
  });

  testWidgets(
      'Cold start with valid session runs Splash then routes directly to Dashboard without showing Login',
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

    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byKey(const Key('lima_splash_screen')), findsOneWidget);
    expect(find.byKey(const Key('lima_login_screen')), findsNothing);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.byKey(const Key('lima_login_screen')), findsNothing);
    expect(find.text('Dashboard Owner'), findsOneWidget);
  });

  testWidgets(
      'Cold start with expired token clears storage and routes from Splash to Login',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()
      ..token = 'expired-token'
      ..role = 'owner';
    final repo = _FakeAuthRepository()..activeUser = null;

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
    expect(storage.token, isNull);
    expect(storage.role, isNull);
    expect(find.byKey(const Key('lima_login_screen')), findsOneWidget);
    expect(
      find.text('Sesi login Anda telah berakhir. Silakan masuk kembali.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Reduced motion displays intact static logo on Splash without animation',
      (WidgetTester tester) async {
    final storage = _FakeSecureStorage()..token = 'token-owner';
    final pendingCheck = Completer<AuthUser>();
    final repo = _FakeAuthRepository()..pendingMeCompleter = pendingCheck;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: ProviderScope(
          overrides: [
            secureStorageServiceProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(repo),
          ],
          child: const CoffeeShopApp(),
        ),
      ),
    );

    await tester.pump();
    expect(find.byKey(const Key('lima_splash_screen')), findsOneWidget);
    expect(find.byKey(const Key('splash_logo_static')), findsOneWidget);
    expect(find.byKey(const Key('splash_logo_animated')), findsNothing);

    pendingCheck.complete(_FakeAuthRepository.ownerUser);
    await tester.pumpAndSettle();
    expect(find.text('Dashboard Owner'), findsOneWidget);
  });

  testWidgets(
      'Returning from background preserves last screen and never replays Splash',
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

    // Simulasi aplikasi diminimalkan lalu dibuka kembali dari App Switcher
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.text('Dashboard Owner'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.text('Dashboard Owner'), findsOneWidget);
  });

  testWidgets(
      'Returning from background with revoked session clears token and goes straight to Login without Splash',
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

    // Server mencabut sesi saat aplikasi berada di background
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    repo.activeUser = null;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(storage.token, isNull);
    expect(find.byKey(const Key('lima_splash_screen')), findsNothing);
    expect(find.byKey(const Key('lima_login_screen')), findsOneWidget);
  });
}