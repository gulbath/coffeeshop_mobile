import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Inisialisasi aman Firebase untuk LIMA CoffeeShop.
///
/// Mendukung dua jalur konfigurasi:
/// 1. Konfigurasi native (`google-services.json` / `GoogleService-Info.plist`)
///    atau hasil `flutterfire configure`.
/// 2. Variabel `--dart-define=FIREBASE_API_KEY=...` (berguna untuk web/CI).
///
/// Jika Firebase belum dikonfigurasi pada perangkat, aplikasi TIDAK crash dan
/// otomatis beroperasi dalam mode offline-first lokal berbasis SQLite hingga
/// Firebase tersambung.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;
  static bool _isConfigured = false;
  static String? _statusMessage;

  static bool get isConfigured => _isConfigured;
  static String? get statusMessage => _statusMessage;

  static const String _envApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _envAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _envSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _envProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String _envStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const String _envAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
  );
  static const String _envIosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
  );

  static FirebaseOptions? _buildEnvOptions() {
    if (_envApiKey.isEmpty ||
        _envAppId.isEmpty ||
        _envSenderId.isEmpty ||
        _envProjectId.isEmpty) {
      return null;
    }

    return FirebaseOptions(
      apiKey: _envApiKey,
      appId: _envAppId,
      messagingSenderId: _envSenderId,
      projectId: _envProjectId,
      storageBucket: _envStorageBucket.isEmpty ? null : _envStorageBucket,
      authDomain: _envAuthDomain.isEmpty ? null : _envAuthDomain,
      iosBundleId: _envIosBundleId.isEmpty ? null : _envIosBundleId,
    );
  }

  /// Memulai Firebase dengan fallback aman ke mode SQLite lokal jika belum ada
  /// konfigurasi proyek Firebase.
  static Future<bool> initialize({FirebaseOptions? options}) async {
    if (_initialized) return _isConfigured;
    _initialized = true;

    try {
      if (Firebase.apps.isNotEmpty) {
        _isConfigured = true;
        _statusMessage = 'Firebase tersambung.';
        _configureFirestore();
        return true;
      }

      final resolvedOptions = options ?? _buildEnvOptions();
      if (resolvedOptions != null) {
        await Firebase.initializeApp(options: resolvedOptions);
      } else if (kIsWeb) {
        _isConfigured = false;
        _statusMessage =
            'Firebase Web memerlukan FirebaseOptions (flutterfire configure atau --dart-define).';
        if (kDebugMode) {
          debugPrint('[FirebaseBootstrap] $_statusMessage');
        }
        return false;
      } else {
        await Firebase.initializeApp();
      }

      _isConfigured = true;
      _statusMessage = 'Firebase tersambung.';
      _configureFirestore();
      return true;
    } catch (error) {
      _isConfigured = false;
      _statusMessage =
          'Firebase belum dikonfigurasi — berjalan dalam mode lokal SQLite ($error).';
      if (kDebugMode) {
        debugPrint('[FirebaseBootstrap] $_statusMessage');
      }
      return false;
    }
  }

  static void _configureFirestore() {
    try {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {
      // Abaikan jika settings sudah terkunci oleh inisialisasi sebelumnya.
    }
  }

  @visibleForTesting
  static void resetForTesting({bool configured = false}) {
    _initialized = false;
    _isConfigured = configured;
    _statusMessage = null;
  }
}
