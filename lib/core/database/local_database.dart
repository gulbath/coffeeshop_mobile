import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'sqlite_factory.dart';

/// Status sinkronisasi record SQLite terhadap Cloud Firestore.
class SyncStatus {
  const SyncStatus._();

  static const String pending = 'pending';
  static const String synced = 'synced';
}

/// Jenis operasi pada antrean sinkronisasi lokal (`sync_queue`).
class SyncOperation {
  const SyncOperation._();

  static const String upsert = 'upsert';
  static const String delete = 'delete';
}

/// Pengelola database SQLite lokal (offline-first) untuk seluruh modul LIMA.
class LocalDatabase {
  LocalDatabase({
    this.databaseName = 'lima_coffeeshop.db',
    this.databasePath,
    this.factory,
  });

  static const int schemaVersion = 2;
  static const Uuid _uuid = Uuid();

  final String databaseName;
  final String? databasePath;
  final DatabaseFactory? factory;

  Database? _db;
  Future<Database>? _openingFuture;

  String generateRemoteId() => _uuid.v4();

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _openingFuture ??= _open();
    try {
      _db = await _openingFuture!;
      return _db!;
    } finally {
      _openingFuture = null;
    }
  }

  Future<Database> _open() async {
    final effectiveFactory = factory ?? resolvePlatformDatabaseFactory();
    final String path;
    if (databasePath != null) {
      path = databasePath!;
    } else if (kIsWeb) {
      path = databaseName;
    } else {
      final dbDir = await effectiveFactory.getDatabasesPath();
      path = p.join(dbDir, databaseName);
    }

    return effectiveFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
          await _insertEmptyDefaultShopSettings(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _purgeLegacySeedData(db);
          }
        },
      ),
    );
  }

  Future<void> close() async {
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) {
      await current.close();
    }
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        firebase_uid TEXT UNIQUE,
        remote_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE COLLATE NOCASE,
        phone TEXT,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        role TEXT NOT NULL CHECK(role IN ('owner', 'worker')),
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        sku TEXT,
        price REAL NOT NULL,
        description TEXT,
        image_url TEXT,
        local_image_path TEXT,
        is_available INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON UPDATE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ingredients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        unit TEXT NOT NULL,
        current_stock REAL NOT NULL DEFAULT 0,
        min_stock REAL NOT NULL DEFAULT 0,
        cost_per_unit REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE product_recipes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        product_id INTEGER NOT NULL,
        ingredient_id INTEGER NOT NULL,
        quantity REAL NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        UNIQUE(product_id, ingredient_id),
        FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE,
        FOREIGN KEY (ingredient_id) REFERENCES ingredients(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        ingredient_id INTEGER NOT NULL,
        ingredient_name TEXT NOT NULL,
        unit TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('stock_in', 'sale', 'adjustment')),
        quantity_change REAL NOT NULL,
        stock_before REAL NOT NULL,
        stock_after REAL NOT NULL,
        unit_cost REAL,
        reason TEXT,
        actor_name TEXT,
        reference_id TEXT,
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        FOREIGN KEY (ingredient_id) REFERENCES ingredients(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        invoice_number TEXT NOT NULL UNIQUE,
        status TEXT NOT NULL CHECK(status IN ('pending', 'paid', 'expired', 'failed', 'cancelled')),
        payment_method TEXT NOT NULL CHECK(payment_method IN ('cash', 'qris')),
        subtotal REAL NOT NULL,
        discount_amount REAL NOT NULL DEFAULT 0,
        tax_amount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL,
        total_hpp REAL NOT NULL DEFAULT 0,
        amount_received REAL,
        change_amount REAL,
        worker_id INTEGER,
        worker_name TEXT,
        qris_payload TEXT,
        qris_image_url TEXT,
        qris_expires_at TEXT,
        paid_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        FOREIGN KEY (worker_id) REFERENCES users(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transaction_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        unit_price REAL NOT NULL,
        unit_hpp REAL NOT NULL DEFAULT 0,
        quantity INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE expense_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        category_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        notes TEXT,
        receipt_image_url TEXT,
        local_receipt_path TEXT,
        local_receipt_file_name TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        deleted_at TEXT,
        FOREIGN KEY (category_id) REFERENCES expense_categories(id) ON UPDATE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE shop_settings (
        id INTEGER PRIMARY KEY CHECK(id = 1),
        remote_id TEXT NOT NULL UNIQUE,
        shop_name TEXT NOT NULL,
        address TEXT NOT NULL,
        phone TEXT NOT NULL,
        receipt_header TEXT NOT NULL,
        receipt_footer TEXT NOT NULL,
        tax_enabled INTEGER NOT NULL DEFAULT 1,
        tax_percent REAL NOT NULL DEFAULT 10,
        discount_enabled INTEGER NOT NULL DEFAULT 1,
        default_discount_percent REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE activity_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        actor_name TEXT NOT NULL,
        actor_role TEXT NOT NULL,
        action TEXT NOT NULL,
        module TEXT NOT NULL,
        description TEXT NOT NULL,
        created_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        remote_id TEXT NOT NULL UNIQUE,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        type TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        local_id INTEGER NOT NULL,
        remote_id TEXT NOT NULL,
        operation TEXT NOT NULL CHECK(operation IN ('upsert', 'delete')),
        payload_json TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Indeks untuk query transaksi, stok, pengeluaran, audit & antrean sync.
    await db.execute(
      'CREATE INDEX idx_products_category ON products(category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_tx_created_status ON transactions(created_at DESC, status)',
    );
    await db.execute(
      'CREATE INDEX idx_tx_items_tx_id ON transaction_items(transaction_id)',
    );
    await db.execute(
      'CREATE INDEX idx_tx_items_product_id ON transaction_items(product_id)',
    );
    await db.execute(
      'CREATE INDEX idx_movements_created_type ON stock_movements(created_at DESC, type)',
    );
    await db.execute(
      'CREATE INDEX idx_expenses_date_cat ON expenses(expense_date DESC, category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_logs_module_created ON activity_logs(module, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_notifications_read ON notifications(is_read, created_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_sync_queue_entity ON sync_queue(entity_type, remote_id)',
    );
  }

  /// Menambahkan / menggabungkan entri ke `sync_queue` agar perubahan lokal
  /// selalu diantrekan untuk disinkronkan ke Cloud Firestore saat online.
  Future<void> enqueueSync(
    DatabaseExecutor executor, {
    required String entityType,
    required int localId,
    required String remoteId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final encoded = jsonEncode(payload);

    // Gabungkan antrean pending pada entitas yang sama agar tidak menumpuk.
    final existing = await executor.query(
      'sync_queue',
      columns: ['id'],
      where: 'entity_type = ? AND remote_id = ?',
      whereArgs: [entityType, remoteId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      await executor.update(
        'sync_queue',
        {
          'local_id': localId,
          'operation': operation,
          'payload_json': encoded,
          'updated_at': now,
          'last_error': null,
        },
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    } else {
      await executor.insert('sync_queue', {
        'entity_type': entityType,
        'local_id': localId,
        'remote_id': remoteId,
        'operation': operation,
        'payload_json': encoded,
        'retry_count': 0,
        'created_at': now,
        'updated_at': now,
      });
    }
  }

  /// Mencatat audit log aktivitas di SQLite dan mengantrekannya ke Firestore.
  Future<void> recordActivityLog(
    DatabaseExecutor executor, {
    required String actorName,
    required String actorRole,
    required String action,
    required String module,
    required String description,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = generateRemoteId();
    final id = await executor.insert('activity_logs', {
      'remote_id': remoteId,
      'actor_name': actorName,
      'actor_role': actorRole,
      'action': action,
      'module': module,
      'description': description,
      'created_at': now,
      'sync_status': SyncStatus.pending,
    });
    await enqueueSync(
      executor,
      entityType: 'activity_logs',
      localId: id,
      remoteId: remoteId,
      operation: SyncOperation.upsert,
      payload: {
        'remote_id': remoteId,
        'actor_name': actorName,
        'actor_role': actorRole,
        'action': action,
        'module': module,
        'description': description,
        'created_at': now,
        'updated_at': now,
      },
    );
  }

  /// Menyisipkan baris awal `shop_settings` yang bersih tanpa data dummy.
  Future<void> _insertEmptyDefaultShopSettings(Database db) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert(
      'shop_settings',
      {
        'id': 1,
        'remote_id': 'default',
        'shop_name': 'LIMA',
        'address': '',
        'phone': '',
        'receipt_header': '',
        'receipt_footer': '',
        'tax_enabled': 0,
        'tax_percent': 0.0,
        'discount_enabled': 0,
        'default_discount_percent': 0.0,
        'updated_at': now,
        'sync_status': SyncStatus.synced,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Menghapus seluruh data dummy (`seed-*`) dari instalasi versi sebelumnya
  /// saat migrasi dari skema v1 ke v2.
  Future<void> _purgeLegacySeedData(Database db) async {
    await db.transaction((txn) async {
      await txn.delete('product_recipes', where: "remote_id LIKE 'seed-%'");
      await txn.delete('products', where: "remote_id LIKE 'seed-%'");
      await txn.delete('ingredients', where: "remote_id LIKE 'seed-%'");
      await txn.delete('categories', where: "remote_id LIKE 'seed-%'");
      await txn.delete('expense_categories', where: "remote_id LIKE 'seed-%'");
      await txn.delete('users', where: "remote_id LIKE 'seed-%'");
      await txn.delete('sync_queue', where: "remote_id LIKE 'seed-%'");
      await txn.update(
        'shop_settings',
        {
          'address': '',
          'phone': '',
          'receipt_header': '',
          'receipt_footer': '',
          'sync_status': SyncStatus.synced,
        },
        where: "id = 1 AND address = ?",
        whereArgs: ['Jl. Kemang Raya No. 24, Jakarta Selatan'],
      );
    });
  }
}

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  final db = LocalDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});
