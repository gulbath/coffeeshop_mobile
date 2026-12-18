import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String appName = 'LIMA';
  static const String appVersion = '1.0.0';
  static const String appBuildNumber = '1';

  /// Default mengarah ke Laravel lokal dari Android Emulator (10.0.2.2).
  /// Untuk perangkat fisik, staging, atau production, jalankan dengan:
  /// flutter run --dart-define=API_BASE_URL=https://api.domainanda.com/api/v1
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  /// Mode mock khusus debug saat backend belum aktif:
  /// flutter run -d chrome --web-port=8080 --dart-define=USE_MOCK_API=true
  static const bool _useMockApiFlag = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  /// Dijamin selalu false pada build release (kDebugMode == false).
  static bool get isMockApiEnabled => kDebugMode && _useMockApiFlag;

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
  static const Duration sendTimeout = Duration(seconds: 15);
}
