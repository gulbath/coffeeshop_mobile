import 'package:sqflite/sqflite.dart';

import 'sqlite_factory_io.dart'
    if (dart.library.js_interop) 'sqlite_factory_web.dart' as platform_factory;

/// Mengembalikan `DatabaseFactory` SQLite asli sesuai platform:
/// - Android / iOS / macOS: native `sqflite` (`databaseFactory`)
/// - Web (Chrome): `sqflite_common_ffi_web` (WebAssembly + IndexedDB)
DatabaseFactory resolvePlatformDatabaseFactory() =>
    platform_factory.resolveDatabaseFactory();
