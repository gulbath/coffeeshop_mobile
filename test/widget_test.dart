import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

class _InMemorySecureStorage implements SecureStorageService {
  String? _token;
  String? _role;

  @override
  Future<void> clearSession() async {
    _token = null;
    _role = null;
  }

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<String?> getUserRole() async => _role;

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<void> saveUserRole(String role) async => _role = role;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Unauthenticated boot redirects to Single Login without register',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(
            _InMemorySecureStorage(),
          ),
        ],
        child: const CoffeeShopApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('LIMA'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.textContaining('Daftar'), findsNothing);
  });
}
