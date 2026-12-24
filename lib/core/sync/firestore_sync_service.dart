import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../database/local_database.dart';
import '../firebase/firebase_auth_service.dart';
import '../firebase/firebase_bootstrap.dart';
import 'firestore_paths.dart';

enum SyncPhase {
  localOnly,
  offline,
  idle,
  syncing,
  synced,
  error,
}

class SyncStatusState {
  const SyncStatusState({
    this.phase = SyncPhase.idle,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  final SyncPhase phase;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  bool get isCloudEnabled => phase != SyncPhase.localOnly;

  SyncStatusState copyWith({
    SyncPhase? phase,
    int? pendingCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncStatusState(
      phase: phase ?? this.phase,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Mesin sinkronisasi dua arah (offline-first) antara SQLite lokal dan
/// Cloud Firestore.
///
/// - Semua penulisan aplikasi selalu masuk ke SQLite + `sync_queue` dulu agar
///   instan dan aman saat offline.
/// - Ketika perangkat online dan Firebase aktif & terautentikasi, engine
///   mendorong perubahan dari `sync_queue` ke Firestore, lalu menarik pembaruan
///   terbaru dari Firestore ke SQLite.
class FirestoreSyncService {
  FirestoreSyncService({
    required this._localDb,
    required this._authService,
    FirebaseFirestore? firestore,
    Connectivity? connectivity,
  })  : _injectedFirestore = firestore,
        _connectivity = connectivity ?? Connectivity();

  final LocalDatabase _localDb;
  final FirebaseAuthService _authService;
  final FirebaseFirestore? _injectedFirestore;
  final Connectivity _connectivity;

  bool _isSyncing = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  final StreamController<SyncStatusState> _statusController =
      StreamController<SyncStatusState>.broadcast();

  SyncStatusState _currentStatus = const SyncStatusState();
  SyncStatusState get currentStatus => _currentStatus;
  Stream<SyncStatusState> get statusStream => _statusController.stream;

  FirebaseFirestore? get _firestore {
    if (_injectedFirestore != null) return _injectedFirestore;
    if (!FirebaseBootstrap.isConfigured) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  void _emit(SyncStatusState next) {
    _currentStatus = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  /// Memulai pemantauan konektivitas agar sinkronisasi berjalan otomatis saat
  /// perangkat kembali online.
  Future<void> startAutoSync() async {
    await refreshPendingCount();

    if (_firestore == null) {
      _emit(_currentStatus.copyWith(phase: SyncPhase.localOnly));
      return;
    }

    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        unawaited(syncNow());
      } else {
        _emit(_currentStatus.copyWith(phase: SyncPhase.offline));
      }
    });
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    await _statusController.close();
  }

  Future<bool> isOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }

  Future<int> refreshPendingCount() async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM sync_queue');
    final count = (rows.first['cnt'] as int?) ?? 0;
    _emit(_currentStatus.copyWith(pendingCount: count));
    return count;
  }

  /// Memicu sinkronisasi latar belakang tanpa memblokir interaksi UI.
  void scheduleBackgroundSync() {
    unawaited(syncNow());
  }

  /// Menjalankan sinkronisasi penuh (Push antrean lokal -> Pull perubahan cloud).
  Future<SyncStatusState> syncNow({bool forceFullPull = false}) async {
    if (_isSyncing) return _currentStatus;

    final firestore = _firestore;
    if (firestore == null) {
      final pending = await refreshPendingCount();
      _emit(
        _currentStatus.copyWith(
          phase: SyncPhase.localOnly,
          pendingCount: pending,
          clearError: true,
        ),
      );
      return _currentStatus;
    }

    if (_injectedFirestore == null && !_authService.isSignedIn) {
      final pending = await refreshPendingCount();
      _emit(
        _currentStatus.copyWith(
          phase: SyncPhase.idle,
          pendingCount: pending,
          clearError: true,
        ),
      );
      return _currentStatus;
    }

    if (!await isOnline()) {
      final pending = await refreshPendingCount();
      _emit(
        _currentStatus.copyWith(
          phase: SyncPhase.offline,
          pendingCount: pending,
          clearError: true,
        ),
      );
      return _currentStatus;
    }

    _isSyncing = true;
    _emit(_currentStatus.copyWith(phase: SyncPhase.syncing, clearError: true));

    try {
      await pushPendingChanges(firestore);
      await pullRemoteChanges(firestore, forceFullPull: forceFullPull);

      final pending = await refreshPendingCount();
      final now = DateTime.now();
      _emit(
        _currentStatus.copyWith(
          phase: SyncPhase.synced,
          pendingCount: pending,
          lastSyncedAt: now,
          clearError: true,
        ),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[FirestoreSyncService] Sync failed: $error');
      }
      final pending = await refreshPendingCount();
      _emit(
        _currentStatus.copyWith(
          phase: SyncPhase.error,
          pendingCount: pending,
          lastError: error.toString(),
        ),
      );
    } finally {
      _isSyncing = false;
    }

    return _currentStatus;
  }

  /// Mendorong semua record di `sync_queue` ke Cloud Firestore secara berurutan.
  Future<void> pushPendingChanges(FirebaseFirestore firestore) async {
    final db = await _localDb.database;
    final queueItems = await db.query('sync_queue', orderBy: 'id ASC');

    for (final item in queueItems) {
      final queueId = item['id'] as int;
      final entityType = item['entity_type'] as String;
      final localId = item['local_id'] as int;
      final remoteId = item['remote_id'] as String;
      final operation = item['operation'] as String;
      final payloadRaw = item['payload_json'] as String;
      final retryCount = (item['retry_count'] as int?) ?? 0;

      try {
        final docRef = firestore.collection(entityType).doc(remoteId);
        if (operation == SyncOperation.delete) {
          await docRef.delete();
        } else {
          final payload = Map<String, dynamic>.from(
            jsonDecode(payloadRaw) as Map,
          );
          payload['updated_at'] ??= DateTime.now().toUtc().toIso8601String();
          payload['synced_at'] = FieldValue.serverTimestamp();
          await docRef.set(payload, SetOptions(merge: true));
        }

        await db.transaction((txn) async {
          await txn.delete(
            'sync_queue',
            where: 'id = ?',
            whereArgs: [queueId],
          );
          await _markLocalSynced(txn, entityType, localId, remoteId);
        });
      } catch (error) {
        await db.update(
          'sync_queue',
          {
            'retry_count': retryCount + 1,
            'last_error': error.toString(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [queueId],
        );
      }
    }
  }

  Future<void> _markLocalSynced(
    DatabaseExecutor txn,
    String entityType,
    int localId,
    String remoteId,
  ) async {
    const tablesWithSyncStatus = {
      FirestoreCollections.users,
      FirestoreCollections.categories,
      FirestoreCollections.products,
      FirestoreCollections.ingredients,
      FirestoreCollections.stockMovements,
      FirestoreCollections.transactions,
      FirestoreCollections.expenseCategories,
      FirestoreCollections.expenses,
      FirestoreCollections.shopSettings,
      FirestoreCollections.activityLogs,
      FirestoreCollections.notifications,
    };

    if (entityType == FirestoreCollections.productRecipes) {
      await txn.update(
        'product_recipes',
        {'sync_status': SyncStatus.synced},
        where: 'product_id = ?',
        whereArgs: [localId],
      );
      return;
    }

    if (tablesWithSyncStatus.contains(entityType)) {
      await txn.update(
        entityType,
        {'sync_status': SyncStatus.synced},
        where: 'remote_id = ?',
        whereArgs: [remoteId],
      );
    }
  }

  /// Menarik pembaruan dari Cloud Firestore ke SQLite dalam urutan dependensi
  /// relasional agar seluruh foreign key lokal selalu valid.
  Future<void> pullRemoteChanges(
    FirebaseFirestore firestore, {
    bool forceFullPull = false,
  }) async {
    final db = await _localDb.database;
    String? lastPullAt;
    if (!forceFullPull) {
      final meta = await db.query(
        'sync_metadata',
        where: 'key = ?',
        whereArgs: ['last_pull_at'],
        limit: 1,
      );
      if (meta.isNotEmpty) {
        lastPullAt = meta.first['value'] as String?;
      }
    }

    final pullStartedAt = DateTime.now().toUtc().toIso8601String();

    Future<void> safePull(Future<void> Function() action) async {
      try {
        await action();
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          // Abaikan koleksi khusus Owner ketika akun yang login berstatus Worker.
          return;
        }
        rethrow;
      }
    }

    await safePull(() => _pullShopSettings(firestore, db));
    await safePull(() => _pullUsers(firestore, db, lastPullAt));
    await safePull(() => _pullCategories(firestore, db, lastPullAt));
    await safePull(() => _pullIngredients(firestore, db, lastPullAt));
    await safePull(() => _pullProducts(firestore, db, lastPullAt));
    await safePull(() => _pullProductRecipes(firestore, db, lastPullAt));
    await safePull(() => _pullStockMovements(firestore, db, lastPullAt));
    await safePull(() => _pullTransactions(firestore, db, lastPullAt));
    await safePull(() => _pullExpenseCategories(firestore, db, lastPullAt));
    await safePull(() => _pullExpenses(firestore, db, lastPullAt));
    await safePull(() => _pullActivityLogs(firestore, db, lastPullAt));
    await safePull(() => _pullNotifications(firestore, db, lastPullAt));

    await db.insert(
      'sync_metadata',
      {'key': 'last_pull_at', 'value': pullStartedAt},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _queryCollection(
    FirebaseFirestore firestore,
    String collection,
    String? sinceIso,
  ) {
    final ref = firestore.collection(collection);
    if (sinceIso != null && sinceIso.isNotEmpty) {
      return ref.where('updated_at', isGreaterThan: sinceIso).get();
    }
    return ref.get();
  }

  bool _shouldSkipOverwrite(
    Map<String, Object?> existing,
    String remoteUpdatedAt,
  ) {
    final status = existing['sync_status'] as String?;
    if (status != SyncStatus.pending) return false;
    final localUpdatedAt = (existing['updated_at'] as String?) ?? '';
    return localUpdatedAt.compareTo(remoteUpdatedAt) >= 0;
  }

  Future<void> _pullShopSettings(
    FirebaseFirestore firestore,
    Database db,
  ) async {
    final doc = await firestore
        .collection(FirestoreCollections.shopSettings)
        .doc(FirestoreCollections.defaultShopSettingsDocId)
        .get();
    if (!doc.exists || doc.data() == null) return;

    final data = doc.data()!;
    final remoteUpdatedAt =
        (data['updated_at'] as String?) ?? DateTime.now().toUtc().toIso8601String();
    final existing = await db.query('shop_settings', where: 'id = 1', limit: 1);
    if (existing.isNotEmpty &&
        _shouldSkipOverwrite(existing.first, remoteUpdatedAt)) {
      return;
    }

    await db.insert(
      'shop_settings',
      {
        'id': 1,
        'remote_id': FirestoreCollections.defaultShopSettingsDocId,
        'shop_name': (data['shop_name'] ?? 'LIMA').toString(),
        'address': (data['address'] ?? '').toString(),
        'phone': (data['phone'] ?? '').toString(),
        'receipt_header': (data['receipt_header'] ?? '').toString(),
        'receipt_footer': (data['receipt_footer'] ?? '').toString(),
        'tax_enabled': (data['tax_enabled'] == true || data['tax_enabled'] == 1)
            ? 1
            : 0,
        'tax_percent': (data['tax_percent'] as num?)?.toDouble() ?? 10.0,
        'discount_enabled':
            (data['discount_enabled'] == true || data['discount_enabled'] == 1)
                ? 1
                : 0,
        'default_discount_percent':
            (data['default_discount_percent'] as num?)?.toDouble() ?? 0.0,
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _pullUsers(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.users,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final email = (data['email'] ?? '').toString().trim().toLowerCase();
      if (email.isEmpty) continue;
      final remoteId = (data['remote_id'] ?? doc.id).toString();
      final firebaseUid = (data['firebase_uid'] ?? doc.id).toString();
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'users',
        where: 'remote_id = ? OR LOWER(email) = ?',
        whereArgs: [remoteId, email],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'users',
          {
            'firebase_uid': firebaseUid,
            'remote_id': remoteId,
            'name': (data['name'] ?? existing.first['name']).toString(),
            'email': email,
            'phone': data['phone']?.toString(),
            'role': (data['role'] ?? existing.first['role']).toString(),
            'is_active':
                (data['is_active'] == true || data['is_active'] == 1) ? 1 : 0,
            'updated_at': remoteUpdatedAt,
            'sync_status': SyncStatus.synced,
          },
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        // User baru dari cloud: hash kosong menandakan verifikasi via Firebase Auth
        // pada login pertama di perangkat ini.
        await db.insert('users', {
          'firebase_uid': firebaseUid,
          'remote_id': remoteId,
          'name': (data['name'] ?? 'Pengguna').toString(),
          'email': email,
          'phone': data['phone']?.toString(),
          'password_hash': '',
          'password_salt': '',
          'role': (data['role'] == 'owner') ? 'owner' : 'worker',
          'is_active':
              (data['is_active'] == false || data['is_active'] == 0) ? 0 : 1,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          'updated_at': remoteUpdatedAt,
          'sync_status': SyncStatus.synced,
        });
      }
    }
  }

  Future<void> _pullCategories(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.categories,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'categories',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'categories',
          {
            'name': (data['name'] ?? '').toString(),
            'description': data['description']?.toString(),
            'is_active':
                (data['is_active'] == false || data['is_active'] == 0) ? 0 : 1,
            'updated_at': remoteUpdatedAt,
            'sync_status': SyncStatus.synced,
            'deleted_at': data['deleted_at']?.toString(),
          },
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('categories', {
          'remote_id': remoteId,
          'name': (data['name'] ?? '').toString(),
          'description': data['description']?.toString(),
          'is_active':
              (data['is_active'] == false || data['is_active'] == 0) ? 0 : 1,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          'updated_at': remoteUpdatedAt,
          'sync_status': SyncStatus.synced,
          'deleted_at': data['deleted_at']?.toString(),
        });
      }
    }
  }

  Future<void> _pullIngredients(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.ingredients,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'ingredients',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      final values = {
        'name': (data['name'] ?? '').toString(),
        'unit': (data['unit'] ?? 'gram').toString(),
        'current_stock': (data['current_stock'] as num?)?.toDouble() ?? 0.0,
        'min_stock': (data['min_stock'] as num?)?.toDouble() ?? 0.0,
        'cost_per_unit': (data['cost_per_unit'] as num?)?.toDouble() ?? 0.0,
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
        'deleted_at': data['deleted_at']?.toString(),
      };
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'ingredients',
          values,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('ingredients', {
          'remote_id': remoteId,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          ...values,
        });
      }
    }
  }

  Future<void> _pullProducts(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.products,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      int? localCategoryId;
      final categoryRemoteId = data['category_remote_id']?.toString();
      if (categoryRemoteId != null && categoryRemoteId.isNotEmpty) {
        final catRows = await db.query(
          'categories',
          columns: ['id'],
          where: 'remote_id = ?',
          whereArgs: [categoryRemoteId],
          limit: 1,
        );
        if (catRows.isNotEmpty) {
          localCategoryId = catRows.first['id'] as int;
        }
      }
      if (localCategoryId == null) {
        final fallback = await db.query('categories', columns: ['id'], limit: 1);
        if (fallback.isEmpty) continue;
        localCategoryId = fallback.first['id'] as int;
      }

      final existing = await db.query(
        'products',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      final values = {
        'category_id': localCategoryId,
        'name': (data['name'] ?? '').toString(),
        'sku': data['sku']?.toString(),
        'price': (data['price'] as num?)?.toDouble() ?? 0.0,
        'description': data['description']?.toString(),
        'image_url': data['image_url']?.toString(),
        'is_available':
            (data['is_available'] == false || data['is_available'] == 0)
                ? 0
                : 1,
        'is_active':
            (data['is_active'] == false || data['is_active'] == 0) ? 0 : 1,
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
        'deleted_at': data['deleted_at']?.toString(),
      };
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'products',
          values,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('products', {
          'remote_id': remoteId,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          ...values,
        });
      }
    }
  }

  Future<void> _pullProductRecipes(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.productRecipes,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final productRemoteId = (data['product_remote_id'] ?? doc.id).toString();
      final prodRows = await db.query(
        'products',
        columns: ['id'],
        where: 'remote_id = ?',
        whereArgs: [productRemoteId],
        limit: 1,
      );
      if (prodRows.isEmpty) continue;
      final productId = prodRows.first['id'] as int;

      final rawItems = data['items'];
      if (rawItems is! List) continue;
      final remoteUpdatedAt =
          (data['updated_at'] ?? DateTime.now().toUtc().toIso8601String())
              .toString();

      final pendingRows = await db.query(
        'product_recipes',
        where: 'product_id = ? AND sync_status = ?',
        whereArgs: [productId, SyncStatus.pending],
        limit: 1,
      );
      if (pendingRows.isNotEmpty &&
          _shouldSkipOverwrite(pendingRows.first, remoteUpdatedAt)) {
        continue;
      }

      await db.transaction((txn) async {
        await txn.delete(
          'product_recipes',
          where: 'product_id = ?',
          whereArgs: [productId],
        );
        for (final item in rawItems) {
          if (item is! Map) continue;
          final ingRemoteId = item['ingredient_remote_id']?.toString();
          if (ingRemoteId == null || ingRemoteId.isEmpty) continue;
          final ingRows = await txn.query(
            'ingredients',
            columns: ['id'],
            where: 'remote_id = ?',
            whereArgs: [ingRemoteId],
            limit: 1,
          );
          if (ingRows.isEmpty) continue;
          final ingredientId = ingRows.first['id'] as int;
          await txn.insert('product_recipes', {
            'remote_id': '${productRemoteId}_$ingRemoteId',
            'product_id': productId,
            'ingredient_id': ingredientId,
            'quantity': (item['quantity'] as num?)?.toDouble() ?? 0.0,
            'updated_at': remoteUpdatedAt,
            'sync_status': SyncStatus.synced,
          });
        }
      });
    }
  }

  Future<void> _pullStockMovements(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.stockMovements,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final existing = await db.query(
        'stock_movements',
        columns: ['id'],
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;

      final ingRemoteId = data['ingredient_remote_id']?.toString();
      if (ingRemoteId == null || ingRemoteId.isEmpty) continue;
      final ingRows = await db.query(
        'ingredients',
        columns: ['id'],
        where: 'remote_id = ?',
        whereArgs: [ingRemoteId],
        limit: 1,
      );
      if (ingRows.isEmpty) continue;

      await db.insert('stock_movements', {
        'remote_id': remoteId,
        'ingredient_id': ingRows.first['id'] as int,
        'ingredient_name': (data['ingredient_name'] ?? '').toString(),
        'unit': (data['unit'] ?? 'gram').toString(),
        'type': (data['type'] ?? 'adjustment').toString(),
        'quantity_change': (data['quantity_change'] as num?)?.toDouble() ?? 0.0,
        'stock_before': (data['stock_before'] as num?)?.toDouble() ?? 0.0,
        'stock_after': (data['stock_after'] as num?)?.toDouble() ?? 0.0,
        'unit_cost': (data['unit_cost'] as num?)?.toDouble(),
        'reason': data['reason']?.toString(),
        'actor_name': data['actor_name']?.toString(),
        'reference_id': data['reference_id']?.toString(),
        'created_at':
            (data['created_at'] ?? DateTime.now().toUtc().toIso8601String())
                .toString(),
        'sync_status': SyncStatus.synced,
      });
    }
  }

  Future<void> _pullTransactions(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.transactions,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'transactions',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );

      final txValues = {
        'invoice_number': (data['invoice_number'] ?? remoteId).toString(),
        'status': (data['status'] ?? 'pending').toString(),
        'payment_method': (data['payment_method'] ?? 'cash').toString(),
        'subtotal': (data['subtotal'] as num?)?.toDouble() ?? 0.0,
        'discount_amount': (data['discount_amount'] as num?)?.toDouble() ?? 0.0,
        'tax_amount': (data['tax_amount'] as num?)?.toDouble() ?? 0.0,
        'total_amount': (data['total_amount'] as num?)?.toDouble() ?? 0.0,
        'total_hpp': (data['total_hpp'] as num?)?.toDouble() ?? 0.0,
        'amount_received': (data['amount_received'] as num?)?.toDouble(),
        'change_amount': (data['change_amount'] as num?)?.toDouble(),
        'worker_name': data['worker_name']?.toString(),
        'qris_payload': data['qris_payload']?.toString(),
        'qris_image_url': data['qris_image_url']?.toString(),
        'qris_expires_at': data['qris_expires_at']?.toString(),
        'paid_at': data['paid_at']?.toString(),
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
      };

      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'transactions',
          txValues,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.transaction((txn) async {
          final txId = await txn.insert('transactions', {
            'remote_id': remoteId,
            'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
            ...txValues,
          });
          final rawItems = data['items'];
          if (rawItems is List) {
            for (final rawItem in rawItems) {
              if (rawItem is! Map) continue;
              var productId = (rawItem['product_id'] as num?)?.toInt() ?? 0;
              final productRemoteId = rawItem['product_remote_id']?.toString();
              if (productRemoteId != null && productRemoteId.isNotEmpty) {
                final pRows = await txn.query(
                  'products',
                  columns: ['id'],
                  where: 'remote_id = ?',
                  whereArgs: [productRemoteId],
                  limit: 1,
                );
                if (pRows.isNotEmpty) {
                  productId = pRows.first['id'] as int;
                }
              }
              await txn.insert('transaction_items', {
                'transaction_id': txId,
                'product_id': productId,
                'product_name': (rawItem['product_name'] ?? '').toString(),
                'unit_price': (rawItem['unit_price'] as num?)?.toDouble() ?? 0.0,
                'unit_hpp': (rawItem['unit_hpp'] as num?)?.toDouble() ?? 0.0,
                'quantity': (rawItem['quantity'] as num?)?.toInt() ?? 1,
                'subtotal': (rawItem['subtotal'] as num?)?.toDouble() ?? 0.0,
              });
            }
          }
        });
      }
    }
  }

  Future<void> _pullExpenseCategories(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.expenseCategories,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'expense_categories',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      final values = {
        'name': (data['name'] ?? '').toString(),
        'is_active':
            (data['is_active'] == false || data['is_active'] == 0) ? 0 : 1,
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
      };
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'expense_categories',
          values,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('expense_categories', {
          'remote_id': remoteId,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          ...values,
        });
      }
    }
  }

  Future<void> _pullExpenses(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.expenses,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      int? localCatId;
      final catRemoteId = data['category_remote_id']?.toString();
      if (catRemoteId != null && catRemoteId.isNotEmpty) {
        final rows = await db.query(
          'expense_categories',
          columns: ['id'],
          where: 'remote_id = ?',
          whereArgs: [catRemoteId],
          limit: 1,
        );
        if (rows.isNotEmpty) localCatId = rows.first['id'] as int;
      }
      if (localCatId == null) {
        final fallback = await db.query(
          'expense_categories',
          columns: ['id'],
          limit: 1,
        );
        if (fallback.isEmpty) continue;
        localCatId = fallback.first['id'] as int;
      }

      final existing = await db.query(
        'expenses',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      final values = {
        'category_id': localCatId,
        'title': (data['title'] ?? '').toString(),
        'amount': (data['amount'] as num?)?.toDouble() ?? 0.0,
        'expense_date': (data['expense_date'] ?? remoteUpdatedAt).toString(),
        'notes': data['notes']?.toString(),
        'receipt_image_url': data['receipt_image_url']?.toString(),
        'local_receipt_file_name': data['local_receipt_file_name']?.toString(),
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
        'deleted_at': data['deleted_at']?.toString(),
      };
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'expenses',
          values,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('expenses', {
          'remote_id': remoteId,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          ...values,
        });
      }
    }
  }

  Future<void> _pullActivityLogs(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.activityLogs,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final existing = await db.query(
        'activity_logs',
        columns: ['id'],
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;
      await db.insert('activity_logs', {
        'remote_id': remoteId,
        'actor_name': (data['actor_name'] ?? 'Sistem').toString(),
        'actor_role': (data['actor_role'] ?? 'owner').toString(),
        'action': (data['action'] ?? '').toString(),
        'module': (data['module'] ?? 'system').toString(),
        'description': (data['description'] ?? '').toString(),
        'created_at':
            (data['created_at'] ?? DateTime.now().toUtc().toIso8601String())
                .toString(),
        'sync_status': SyncStatus.synced,
      });
    }
  }

  Future<void> _pullNotifications(
    FirebaseFirestore firestore,
    Database db,
    String? sinceIso,
  ) async {
    final snap = await _queryCollection(
      firestore,
      FirestoreCollections.notifications,
      sinceIso,
    );
    for (final doc in snap.docs) {
      final data = doc.data();
      final remoteId = doc.id;
      final remoteUpdatedAt = (data['updated_at'] ??
              data['created_at'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString();

      final existing = await db.query(
        'notifications',
        where: 'remote_id = ?',
        whereArgs: [remoteId],
        limit: 1,
      );
      final values = {
        'title': (data['title'] ?? '').toString(),
        'body': (data['body'] ?? '').toString(),
        'type': (data['type'] ?? 'info').toString(),
        'is_read': (data['is_read'] == true || data['is_read'] == 1) ? 1 : 0,
        'updated_at': remoteUpdatedAt,
        'sync_status': SyncStatus.synced,
      };
      if (existing.isNotEmpty) {
        if (_shouldSkipOverwrite(existing.first, remoteUpdatedAt)) continue;
        await db.update(
          'notifications',
          values,
          where: 'id = ?',
          whereArgs: [existing.first['id']],
        );
      } else {
        await db.insert('notifications', {
          'remote_id': remoteId,
          'created_at': (data['created_at'] ?? remoteUpdatedAt).toString(),
          ...values,
        });
      }
    }
  }

  /// Memeriksa status pembayaran QRIS terbaru dari Cloud Firestore jika online.
  Future<Map<String, dynamic>?> fetchTransactionFromCloud(
    String remoteId,
  ) async {
    final firestore = _firestore;
    if (firestore == null || !_authService.isSignedIn) return null;
    if (!await isOnline()) return null;
    try {
      final doc = await firestore
          .collection(FirestoreCollections.transactions)
          .doc(remoteId)
          .get();
      return doc.data();
    } catch (_) {
      return null;
    }
  }

  /// Mengambil dokumen profil user dari Firestore `users/{uid}`.
  Future<Map<String, dynamic>?> fetchUserProfileFromCloud(String uid) async {
    final firestore = _firestore;
    if (firestore == null) return null;
    if (!await isOnline()) return null;
    try {
      final doc = await firestore
          .collection(FirestoreCollections.users)
          .doc(uid)
          .get();
      return doc.data();
    } catch (_) {
      return null;
    }
  }
}

final firestoreSyncServiceProvider = Provider<FirestoreSyncService>((ref) {
  final service = FirestoreSyncService(
    localDb: ref.watch(localDatabaseProvider),
    authService: ref.watch(firebaseAuthServiceProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

class SyncController extends Notifier<SyncStatusState> {
  StreamSubscription<SyncStatusState>? _sub;

  @override
  SyncStatusState build() {
    final service = ref.watch(firestoreSyncServiceProvider);
    _sub?.cancel();
    _sub = service.statusStream.listen((next) {
      state = next;
    });
    ref.onDispose(() {
      _sub?.cancel();
    });
    return service.currentStatus;
  }

  Future<void> syncNow({bool forceFullPull = false}) async {
    await ref
        .read(firestoreSyncServiceProvider)
        .syncNow(forceFullPull: forceFullPull);
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncStatusState>(SyncController.new);
