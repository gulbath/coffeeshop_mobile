import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Utilitas hashing kata sandi lokal (salted iterative HMAC-SHA256) untuk
/// mendukung autentikasi offline berbasis SQLite secara aman.
class PasswordHasher {
  const PasswordHasher._();

  static const int _iterations = 5000;
  static const int _saltByteLength = 16;

  static String generateSalt() {
    final random = Random.secure();
    final bytes = Uint8List(_saltByteLength);
    for (var i = 0; i < _saltByteLength; i++) {
      bytes[i] = random.nextInt(256);
    }
    return _bytesToHex(bytes);
  }

  static ({String hash, String salt}) hashPassword(
    String password, {
    String? salt,
  }) {
    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt
        : generateSalt();
    final key = utf8.encode(effectiveSalt);
    final hmac = Hmac(sha256, key);

    var digest = hmac.convert(utf8.encode(password)).bytes;
    for (var i = 1; i < _iterations; i++) {
      digest = hmac.convert(digest).bytes;
    }

    return (hash: _bytesToHex(digest), salt: effectiveSalt);
  }

  static bool verify({
    required String password,
    required String expectedHash,
    required String salt,
  }) {
    if (expectedHash.isEmpty || salt.isEmpty) return false;
    final computed = hashPassword(password, salt: salt).hash;
    return _constantTimeEquals(computed, expectedHash);
  }

  static bool _constantTimeEquals(String a, String b) {
    final bytesA = utf8.encode(a);
    final bytesB = utf8.encode(b);
    if (bytesA.length != bytesB.length) return false;
    var diff = 0;
    for (var i = 0; i < bytesA.length; i++) {
      diff |= bytesA[i] ^ bytesB[i];
    }
    return diff == 0;
  }

  static String _bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
