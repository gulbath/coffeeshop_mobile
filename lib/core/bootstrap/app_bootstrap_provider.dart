import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Menyimpan sinyal kesiapan inisialisasi backend (Firebase, SQLite, locale)
/// yang dijalankan paralel ketika Animated Splash Screen mulai tampil.
///
/// Nilai bawaan langsung selesai (`Future.value()`) agar seluruh widget test
/// tetap berjalan cepat tanpa perlu override tambahan.
final appBootstrapFutureProvider = Provider<Future<void>>((ref) {
  return Future<void>.value();
});
