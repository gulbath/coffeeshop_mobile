import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Mengelola status Cold Start Splash Screen selama satu siklus hidup proses
/// aplikasi.
///
/// Nilai awal adalah `false` pada setiap Cold Start (peluncuran baru atau
/// setelah Force Close). Begitu animasi Splash Screen selesai dan pemeriksaan
/// sesi awal rampung, nilainya menjadi `true` dan tetap `true` selama proses
/// aplikasi berjalan — termasuk saat pengguna kembali dari background / App
/// Switcher atau setelah logout.
class SplashGateController extends Notifier<bool> {
  @override
  bool build() => false;

  void markCompleted() {
    if (!state) {
      state = true;
    }
  }
}

final splashGateProvider =
    NotifierProvider<SplashGateController, bool>(SplashGateController.new);
