import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/bootstrap/app_bootstrap_provider.dart';
import 'core/constants/app_config.dart';
import 'core/database/local_database.dart';
import 'core/firebase/firebase_auth_service.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/sync/firestore_sync_service.dart';
import 'firebase_options.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final bootstrapCompleter = Completer<void>();
  final container = ProviderContainer(
    overrides: [
      appBootstrapFutureProvider.overrideWithValue(bootstrapCompleter.future),
    ],
  );

  // Jalankan UI Animated Splash Screen seketika tanpa menahan frame pertama.
  // Inisialisasi Firebase, SQLite, dan locale berjalan paralel di balik layar
  // sementara animasi pembuka LIMA berlangsung.
  unawaited(_initializeBackend(container, bootstrapCompleter));

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CoffeeShopApp(),
    ),
  );
}

Future<void> _initializeBackend(
  ProviderContainer container,
  Completer<void> completer,
) async {
  try {
    await initializeDateFormatting('id_ID');

    if (AppConfig.isHybridBackendEnabled) {
      // 1. Hubungkan ke Firebase project `lima-coffeeshop` (Android, iOS, & Web).
      await FirebaseBootstrap.initialize(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // 2. Pulihkan sesi Firebase Auth (penting saat reload di Web/IndexedDB).
      await container
          .read(firebaseAuthServiceProvider)
          .waitForInitialAuthState();
      // 3. Buka database SQLite lokal asli (native sqflite di Mobile, IndexedDB WASM di Web).
      await container.read(localDatabaseProvider).database;
      // 4. Aktifkan sinkronisasi otomatis dua arah SQLite <-> Cloud Firestore.
      unawaited(container.read(firestoreSyncServiceProvider).startAutoSync());
    }
  } catch (error, stackTrace) {
    if (kDebugMode) {
      debugPrint('[main] Gagal inisialisasi backend hybrid: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  } finally {
    if (!completer.isCompleted) {
      completer.complete();
    }
  }
}
