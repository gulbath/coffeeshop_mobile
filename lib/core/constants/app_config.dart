import 'package:flutter/foundation.dart';

enum BackendMode {
  /// Default: Offline-first SQLite lokal + sinkronisasi otomatis Cloud Firestore.
  hybrid,

  /// In-memory mock khusus debug (`--dart-define=USE_MOCK_API=true`).
  mock,

  /// Opsional REST API eksternal (`--dart-define=BACKEND_MODE=rest`).
  restApi,
}

class AppConfig {
  const AppConfig._();

  static const String appName = 'LIMA';
  static const String appVersion = '1.0.0';
  static const String appBuildNumber = '1';

  /// Opsional jika suatu saat ingin menggunakan backend REST API eksternal:
  /// flutter run --dart-define=BACKEND_MODE=rest --dart-define=API_BASE_URL=https://api.domainanda.com/api/v1
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  /// Mode backend: `hybrid` (default SQLite + Firebase), `rest`, atau `mock`.
  static const String _backendModeFlag = String.fromEnvironment(
    'BACKEND_MODE',
    defaultValue: 'hybrid',
  );

  /// Mode mock khusus debug:
  /// flutter run --dart-define=USE_MOCK_API=true
  static const bool _useMockApiFlag = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  /// Dijamin selalu false pada build release (`kDebugMode == false`).
  static bool get isMockApiEnabled => kDebugMode && _useMockApiFlag;

  /// SQLite lokal aktif di Android/iOS (`sqflite`) maupun Web (`sqflite_common_ffi_web`).
  static bool get isLocalSqliteSupported => true;

  static BackendMode get backendMode {
    if (isMockApiEnabled) return BackendMode.mock;
    if (_backendModeFlag.toLowerCase() == 'rest') return BackendMode.restApi;
    return BackendMode.hybrid;
  }

  static bool get isHybridBackendEnabled => backendMode == BackendMode.hybrid;

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 15);
}
