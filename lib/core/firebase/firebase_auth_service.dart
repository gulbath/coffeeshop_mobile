import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/api_exception.dart';
import 'firebase_bootstrap.dart';

/// Hasil pembuatan atau sign-in akun pada Firebase Authentication.
class FirebaseAuthAccountInfo {
  const FirebaseAuthAccountInfo({
    required this.uid,
    required this.email,
    this.displayName,
  });

  final String uid;
  final String email;
  final String? displayName;
}

/// Layanan autentikasi Firebase (Spark Plan / client-only).
///
/// Mendukung pembuatan akun Worker menggunakan secondary `FirebaseApp` agar
/// sesi Owner yang sedang aktif tidak ter-logout saat mendaftarkan kasir baru.
class FirebaseAuthService {
  const FirebaseAuthService();

  bool get isAvailable => FirebaseBootstrap.isConfigured;

  FirebaseAuth? get _auth {
    if (!isAvailable) return null;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => _auth?.currentUser;
  String? get currentUid => currentUser?.uid;
  bool get isSignedIn => currentUser != null;

  /// Menunggu pemulihan sesi Firebase Auth (khususnya saat reload di Web/IndexedDB).
  Future<User?> waitForInitialAuthState() async {
    final auth = _auth;
    if (auth == null) return null;
    if (auth.currentUser != null) return auth.currentUser;
    try {
      return await auth.authStateChanges().first.timeout(
        const Duration(seconds: 3),
        onTimeout: () => auth.currentUser,
      );
    } catch (_) {
      return auth.currentUser;
    }
  }

  Future<FirebaseAuthAccountInfo?> signIn({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) return null;

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) return null;
      return FirebaseAuthAccountInfo(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: user.displayName,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Mendaftarkan akun Worker baru di Firebase Auth menggunakan secondary app
  /// instance tanpa memutus sesi Owner yang sedang login.
  Future<FirebaseAuthAccountInfo?> createWorkerAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (!isAvailable) return null;

    const secondaryName = 'lima_worker_provisioning';
    FirebaseApp? secondaryApp;
    try {
      final primaryOptions = Firebase.app().options;
      try {
        secondaryApp = Firebase.app(secondaryName);
      } catch (_) {
        secondaryApp = await Firebase.initializeApp(
          name: secondaryName,
          options: primaryOptions,
        );
      }

      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final credential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) return null;

      await user.updateDisplayName(displayName.trim());
      final info = FirebaseAuthAccountInfo(
        uid: user.uid,
        email: user.email ?? email.trim(),
        displayName: displayName.trim(),
      );
      await secondaryAuth.signOut();
      return info;
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    } finally {
      if (secondaryApp != null) {
        try {
          await secondaryApp.delete();
        } catch (_) {
          // Abaikan kegagalan cleanup secondary app.
        }
      }
    }
  }

  Future<void> updateDisplayName(String name) async {
    final user = currentUser;
    if (user == null) return;
    try {
      await user.updateDisplayName(name.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = currentUser;
    final email = user?.email;
    if (user == null || email == null) return;

    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signOut() async {
    final auth = _auth;
    if (auth == null) return;
    try {
      await auth.signOut();
    } catch (_) {
      // Tetap lanjutkan logout lokal walau offline.
    }
  }

  /// Memvalidasi token sesi Firebase Auth ke server untuk mendeteksi token
  /// yang kedaluwarsa, dicabut, atau akun yang dinonaktifkan.
  ///
  /// Gangguan jaringan sementara diabaikan agar mode offline-first tetap jalan.
  Future<void> validateSessionToken() async {
    final user = currentUser;
    if (user == null) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }
    try {
      await user.getIdToken(true).timeout(const Duration(seconds: 6));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        return;
      }
      if (e.code == 'user-disabled') {
        throw const ApiException(
          statusCode: 403,
          message: 'Akun Anda telah dinonaktifkan oleh Owner.',
        );
      }
      if (e.code == 'user-not-found' ||
          e.code == 'user-token-expired' ||
          e.code == 'invalid-user-token' ||
          e.code == 'token-revoked') {
        throw const ApiException(
          statusCode: 401,
          message: 'Sesi login Anda telah berakhir. Silakan masuk kembali.',
        );
      }
    } catch (_) {
      // Abaikan timeout/jaringan sementara agar sesi offline tetap aman.
    }
  }

  ApiException _mapAuthException(FirebaseAuthException error) {
    return switch (error.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        const ApiException(
          statusCode: 401,
          message: 'Email atau kata sandi salah.',
        ),
      'user-disabled' => const ApiException(
          statusCode: 403,
          message: 'Akun Anda berstatus nonaktif. Hubungi Owner kedai.',
        ),
      'email-already-in-use' => const ApiException(
          statusCode: 422,
          message: 'Periksa kembali data yang Anda masukkan.',
          validationErrors: {
            'email': ['Email sudah terdaftar di sistem.'],
          },
        ),
      'weak-password' => const ApiException(
          statusCode: 422,
          message: 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.',
          validationErrors: {
            'password': ['Kata sandi minimal 6 karakter.'],
          },
        ),
      'invalid-email' => const ApiException(
          statusCode: 422,
          message: 'Format alamat email tidak valid.',
          validationErrors: {
            'email': ['Format email tidak valid.'],
          },
        ),
      'network-request-failed' => const ApiException(
          message: 'Tidak dapat terhubung ke Firebase. Periksa koneksi internet.',
          isNetworkError: true,
        ),
      'too-many-requests' => const ApiException(
          statusCode: 429,
          message: 'Terlalu banyak percobaan login. Silakan coba beberapa saat lagi.',
        ),
      _ => ApiException(
          message: error.message ?? 'Terjadi kesalahan autentikasi Firebase.',
        ),
    };
  }
}

final firebaseAuthServiceProvider = Provider<FirebaseAuthService>((ref) {
  return const FirebaseAuthService();
});
