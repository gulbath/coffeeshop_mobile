import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/constants/app_config.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_session.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:coffeeshop_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:coffeeshop_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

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
  bool logoutCalled = false;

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
    logoutCalled = true;
    activeUser = null;
  }
}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this._authRepo);

  final _FakeAuthRepository _authRepo;
  String currentPassword = 'oldpassword123';
  int passwordChangeCount = 0;

  @override
  Future<AuthUser> updateProfile({required String name}) async {
    final current = _authRepo.activeUser!;
    final updated = current.copyWith(name: name);
    _authRepo.activeUser = updated;
    return updated;
  }

  @override
  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    if (currentPassword != this.currentPassword) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kata sandi saat ini tidak sesuai.',
        validationErrors: {
          'current_password': ['Kata sandi saat ini salah.'],
        },
      );
    }
    this.currentPassword = newPassword;
    passwordChangeCount++;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'Worker has no Profile menu and is blocked from accessing /profile by RBAC',
      (WidgetTester tester) async {
    const workerUser = AuthUser(
      id: 2,
      name: 'Andi Kasir',
      email: 'andi@kedai.id',
      role: UserRole.worker,
      isActive: true,
    );
    final storage = _FakeSecureStorage()..token = 'token-worker';
    final authRepo = _FakeAuthRepository(workerUser);
    final profileRepo = _FakeProfileRepository(authRepo);

    final container = ProviderContainer(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(authRepo),
        profileRepositoryProvider.overrideWithValue(profileRepo),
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
    expect(find.byKey(const Key('worker_menu_profile')), findsNothing);
    expect(find.text('Profil'), findsNothing);

    // Simulasi Worker mencoba menerobos langsung ke /profile
    container.read(appRouterProvider).go(AppRoutes.profile);
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Worker'), findsOneWidget);
    expect(find.text('Profil Akun'), findsNothing);
  });

  testWidgets(
      'Owner can view Profile, update name, change password, view version, and logout destructively',
      (WidgetTester tester) async {
    const ownerUser = AuthUser(
      id: 1,
      name: 'Raka Owner',
      email: 'owner@kedai.id',
      role: UserRole.owner,
      isActive: true,
    );
    final storage = _FakeSecureStorage()..token = 'token-owner';
    final authRepo = _FakeAuthRepository(ownerUser);
    final profileRepo = _FakeProfileRepository(authRepo);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(authRepo),
          profileRepositoryProvider.overrideWithValue(profileRepo),
        ],
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('owner_menu_profile')));
    await tester.pumpAndSettle();

    expect(find.text('Profil Akun'), findsOneWidget);
    expect(find.text('RO'), findsOneWidget);
    expect(find.text('Role: Owner'), findsOneWidget);

    final profileScrollable = find
        .descendant(
          of: find.byKey(const Key('profile_scroll_view')),
          matching: find.byType(Scrollable),
        )
        .first;

    // 1. Owner ubah nama
    await tester.enterText(
      find.byKey(const Key('profile_name_field')),
      'Bima Owner',
    );
    final saveNameBtn = find.byKey(const Key('profile_save_name_button'));
    await tester.scrollUntilVisible(
      saveNameBtn,
      250,
      scrollable: profileScrollable,
    );
    await tester.tap(saveNameBtn);
    await tester.pumpAndSettle();

    expect(find.text('Bima Owner'), findsAtLeastNWidgets(1));
    expect(find.text('BO'), findsOneWidget);
    expect(find.text('Nama profil berhasil diperbarui.'), findsOneWidget);

    // 2. Owner ubah kata sandi gagal (422) lalu berhasil
    final currentPwdField = find.byKey(
      const Key('profile_current_password_field'),
    );
    final newPwdField = find.byKey(const Key('profile_new_password_field'));
    final confirmPwdField = find.byKey(
      const Key('profile_confirm_password_field'),
    );
    final savePwdBtn = find.byKey(const Key('profile_save_password_button'));

    await tester.scrollUntilVisible(
      currentPwdField,
      250,
      scrollable: profileScrollable,
    );
    await tester.enterText(currentPwdField, 'salahbanget');
    await tester.scrollUntilVisible(
      newPwdField,
      250,
      scrollable: profileScrollable,
    );
    await tester.enterText(newPwdField, 'newsecret123');
    await tester.scrollUntilVisible(
      confirmPwdField,
      250,
      scrollable: profileScrollable,
    );
    await tester.enterText(confirmPwdField, 'newsecret123');
    await tester.scrollUntilVisible(
      savePwdBtn,
      250,
      scrollable: profileScrollable,
    );
    await tester.tap(savePwdBtn);
    await tester.pumpAndSettle();

    expect(find.text('Kata sandi saat ini salah.'), findsOneWidget);
    expect(profileRepo.passwordChangeCount, 0);

    await tester.scrollUntilVisible(
      currentPwdField,
      -250,
      scrollable: profileScrollable,
    );
    await tester.enterText(currentPwdField, 'oldpassword123');
    await tester.scrollUntilVisible(
      savePwdBtn,
      250,
      scrollable: profileScrollable,
    );
    await tester.tap(savePwdBtn);
    await tester.pumpAndSettle();

    expect(profileRepo.passwordChangeCount, 1);
    expect(find.text('Kata sandi berhasil diperbarui.'), findsOneWidget);

    // 3. Info versi aplikasi
    final appVersionText = find.text(
      'v${AppConfig.appVersion} (${AppConfig.appBuildNumber})',
    );
    await tester.scrollUntilVisible(
      appVersionText,
      250,
      scrollable: profileScrollable,
    );
    expect(appVersionText, findsOneWidget);

    // 4. Logout destruktif
    final logoutBtn = find.byKey(const Key('profile_logout_button'));
    await tester.scrollUntilVisible(
      logoutBtn,
      300,
      scrollable: profileScrollable,
    );
    await tester.tap(logoutBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(authRepo.logoutCalled, isTrue);
    expect(storage.token, isNull);
    expect(find.text('Masuk'), findsOneWidget);
  });
}
