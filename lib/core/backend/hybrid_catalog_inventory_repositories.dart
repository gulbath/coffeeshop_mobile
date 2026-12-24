import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/owner/catalog/domain/entities/product.dart';
import '../../features/owner/catalog/domain/entities/product_category.dart';
import '../../features/owner/catalog/domain/repositories/catalog_repository.dart';
import '../../features/owner/inventory/domain/entities/inventory_entities.dart';
import '../../features/owner/inventory/domain/repositories/inventory_repository.dart';
import '../database/local_database.dart';
import '../database/local_file_storage.dart';
import '../errors/api_exception.dart';
import '../sync/firestore_paths.dart';
import '../sync/firestore_sync_service.dart';
import '../utils/format_rupiah.dart';
import 'session_context.dart';

/// Repository Katalog (Kategori & Produk) berbasis SQLite offline-first +
/// antrean sinkronisasi Cloud Firestore.
class HybridCatalogRepository implements CatalogRepository {
  const HybridCatalogRepository({
    required this._localDb,
    required this._fileStorage,
    required this._sessionContext,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalFileStorage _fileStorage;
  final LocalSessionContext _sessionContext;
  final FirestoreSyncService _syncService;

  @override
  Future<List<ProductCategory>> getCategories() async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT c.*,
             (SELECT COUNT(*) FROM products p
              WHERE p.category_id = c.id AND p.deleted_at IS NULL) AS products_count
      FROM categories c
      WHERE c.deleted_at IS NULL
      ORDER BY c.id ASC
    ''');
    return rows.map((row) {
      return ProductCategory(
        id: row['id'] as int,
        name: (row['name'] as String?) ?? '',
        description: row['description'] as String?,
        isActive: ((row['is_active'] as int?) ?? 1) == 1,
        productsCount: (row['products_count'] as int?) ?? 0,
      );
    }).toList();
  }

  @override
  Future<ProductCategory> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = _localDb.generateRemoteId();
    final trimmedName = name.trim();
    final normalizedDesc = (description == null || description.trim().isEmpty)
        ? null
        : description.trim();
    final actor = await _sessionContext.getActiveActor();

    late int id;
    await db.transaction((txn) async {
      id = await txn.insert('categories', {
        'remote_id': remoteId,
        'name': trimmedName,
        'description': normalizedDesc,
        'is_active': isActive ? 1 : 0,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.categories,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'description': normalizedDesc,
          'is_active': isActive,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create',
        module: 'categories',
        description: 'Menambahkan kategori $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    return ProductCategory(
      id: id,
      name: trimmedName,
      description: normalizedDesc,
      isActive: isActive,
      productsCount: 0,
    );
  }

  @override
  Future<ProductCategory> updateCategory({
    required int id,
    required String name,
    String? description,
    required bool isActive,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'categories',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Kategori tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final trimmedName = name.trim();
    final normalizedDesc = (description == null || description.trim().isEmpty)
        ? null
        : description.trim();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.update(
        'categories',
        {
          'name': trimmedName,
          'description': normalizedDesc,
          'is_active': isActive ? 1 : 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.categories,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'description': normalizedDesc,
          'is_active': isActive,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update',
        module: 'categories',
        description: 'Memperbarui kategori $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    final countRows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM products WHERE category_id = ? AND deleted_at IS NULL',
      [id],
    );
    return ProductCategory(
      id: id,
      name: trimmedName,
      description: normalizedDesc,
      isActive: isActive,
      productsCount: (countRows.first['cnt'] as int?) ?? 0,
    );
  }

  Future<String?> _persistProductImage(SelectedUploadImage? image) async {
    if (image == null) return null;
    final filePath = await _fileStorage.saveBytes(
      folder: 'products',
      fileName: image.fileName,
      bytes: image.bytes,
    );
    if (filePath != null && filePath.isNotEmpty) return filePath;
    // Fallback untuk Flutter Web (IndexedDB SQLite) agar gambar tetap bertahan saat reload.
    return 'data:${image.mimeType};base64,${base64Encode(image.bytes)}';
  }

  Future<Uint8List?> _loadProductImageBytes(String? storedPath) async {
    if (storedPath == null || storedPath.isEmpty) return null;
    if (storedPath.startsWith('data:')) {
      final commaIdx = storedPath.indexOf(',');
      if (commaIdx != -1 && commaIdx + 1 < storedPath.length) {
        try {
          return base64Decode(storedPath.substring(commaIdx + 1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
    return _fileStorage.readBytes(storedPath);
  }

  Future<Product> _mapProductRow(Map<String, Object?> row) async {
    final localPath = row['local_image_path'] as String?;
    final localBytes = await _loadProductImageBytes(localPath);
    return Product(
      id: row['id'] as int,
      categoryId: row['category_id'] as int,
      categoryName: (row['category_name'] as String?) ?? 'Umum',
      name: (row['name'] as String?) ?? '',
      sku: row['sku'] as String?,
      price: (row['price'] as num?)?.toDouble() ?? 0,
      description: row['description'] as String?,
      imageUrl: row['image_url'] as String?,
      localImageBytes: localBytes,
      isAvailable: ((row['is_available'] as int?) ?? 1) == 1,
      isActive: ((row['is_active'] as int?) ?? 1) == 1,
      hasTransactions: ((row['tx_count'] as int?) ?? 0) > 0,
      estimatedHpp: (row['estimated_hpp'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<Product> _fetchProductById(int id) async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT p.*,
             c.name AS category_name,
             (SELECT COUNT(*) FROM transaction_items ti WHERE ti.product_id = p.id) AS tx_count,
             COALESCE((
               SELECT SUM(pr.quantity * i.cost_per_unit)
               FROM product_recipes pr
               INNER JOIN ingredients i ON i.id = pr.ingredient_id AND i.deleted_at IS NULL
               WHERE pr.product_id = p.id
             ), 0) AS estimated_hpp
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ? AND p.deleted_at IS NULL
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }
    return _mapProductRow(rows.first);
  }

  @override
  Future<List<Product>> getProducts() async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT p.*,
             c.name AS category_name,
             (SELECT COUNT(*) FROM transaction_items ti WHERE ti.product_id = p.id) AS tx_count,
             COALESCE((
               SELECT SUM(pr.quantity * i.cost_per_unit)
               FROM product_recipes pr
               INNER JOIN ingredients i ON i.id = pr.ingredient_id AND i.deleted_at IS NULL
               WHERE pr.product_id = p.id
             ), 0) AS estimated_hpp
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.deleted_at IS NULL
      ORDER BY p.id DESC
    ''');
    final result = <Product>[];
    for (final row in rows) {
      result.add(await _mapProductRow(row));
    }
    return result;
  }

  @override
  Future<Product> createProduct({
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    bool isAvailable = true,
    SelectedUploadImage? image,
  }) async {
    final db = await _localDb.database;
    final catRows = await db.query(
      'categories',
      columns: ['id', 'remote_id', 'name'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (catRows.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kategori produk tidak valid.',
      );
    }

    final savedImagePath = await _persistProductImage(image);

    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = _localDb.generateRemoteId();
    final trimmedName = name.trim();
    final normalizedSku = (sku == null || sku.trim().isEmpty) ? null : sku.trim();
    final normalizedDesc = (description == null || description.trim().isEmpty)
        ? null
        : description.trim();
    final categoryRemoteId = catRows.first['remote_id'] as String;
    final actor = await _sessionContext.getActiveActor();

    late int id;
    await db.transaction((txn) async {
      id = await txn.insert('products', {
        'remote_id': remoteId,
        'category_id': categoryId,
        'name': trimmedName,
        'sku': normalizedSku,
        'price': price,
        'description': normalizedDesc,
        'local_image_path': savedImagePath,
        'is_available': isAvailable ? 1 : 0,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.products,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': categoryRemoteId,
          'name': trimmedName,
          'sku': normalizedSku,
          'price': price,
          'description': normalizedDesc,
          'is_available': isAvailable,
          'is_active': true,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create',
        module: 'products',
        description: 'Menambahkan produk $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    final created = await _fetchProductById(id);
    if (created.localImageBytes == null && image != null) {
      return created.copyWith(localImageBytes: image.bytes);
    }
    return created;
  }

  @override
  Future<Product> updateProduct({
    required int id,
    required int categoryId,
    required String name,
    required double price,
    String? sku,
    String? description,
    required bool isAvailable,
    required bool isActive,
    SelectedUploadImage? image,
  }) async {
    final db = await _localDb.database;
    final existing = await db.query(
      'products',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final catRows = await db.query(
      'categories',
      columns: ['id', 'remote_id'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (catRows.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Kategori produk tidak valid.',
      );
    }

    final current = existing.first;
    final remoteId = current['remote_id'] as String;
    final savedImagePath = image != null
        ? await _persistProductImage(image)
        : current['local_image_path'] as String?;

    final now = DateTime.now().toUtc().toIso8601String();
    final trimmedName = name.trim();
    final normalizedSku = (sku == null || sku.trim().isEmpty) ? null : sku.trim();
    final normalizedDesc = (description == null || description.trim().isEmpty)
        ? null
        : description.trim();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.update(
        'products',
        {
          'category_id': categoryId,
          'name': trimmedName,
          'sku': normalizedSku,
          'price': price,
          'description': normalizedDesc,
          'local_image_path': savedImagePath,
          'is_available': isAvailable ? 1 : 0,
          'is_active': isActive ? 1 : 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.products,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': catRows.first['remote_id'],
          'name': trimmedName,
          'sku': normalizedSku,
          'price': price,
          'description': normalizedDesc,
          'image_url': current['image_url'],
          'is_available': isAvailable,
          'is_active': isActive,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update',
        module: 'products',
        description: 'Memperbarui produk $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = await _fetchProductById(id);
    if (updated.localImageBytes == null && image != null) {
      return updated.copyWith(localImageBytes: image.bytes);
    }
    return updated;
  }

  @override
  Future<Product> toggleProductAvailability({
    required int id,
    required bool isAvailable,
  }) async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT p.*, c.remote_id AS category_remote_id
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ? AND p.deleted_at IS NULL
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'products',
        {
          'is_available': isAvailable ? 1 : 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.products,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': current['category_remote_id'],
          'name': current['name'],
          'sku': current['sku'],
          'price': current['price'],
          'description': current['description'],
          'image_url': current['image_url'],
          'is_available': isAvailable,
          'is_active': ((current['is_active'] as int?) ?? 1) == 1,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
    });

    _syncService.scheduleBackgroundSync();
    return _fetchProductById(id);
  }

  @override
  Future<Product> deactivateProduct(int id) async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT p.*, c.remote_id AS category_remote_id
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ? AND p.deleted_at IS NULL
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.update(
        'products',
        {
          'is_active': 0,
          'is_available': 0,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.products,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': current['category_remote_id'],
          'name': current['name'],
          'sku': current['sku'],
          'price': current['price'],
          'description': current['description'],
          'image_url': current['image_url'],
          'is_available': false,
          'is_active': false,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );
      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'deactivate',
        module: 'products',
        description: 'Menonaktifkan produk ${current['name']}',
      );
    });

    _syncService.scheduleBackgroundSync();
    return _fetchProductById(id);
  }

  @override
  Future<void> deleteProduct(int id) async {
    final db = await _localDb.database;
    final rows = await db.rawQuery('''
      SELECT p.*, c.remote_id AS category_remote_id
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ? AND p.deleted_at IS NULL
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.delete(
        'product_recipes',
        where: 'product_id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'products',
        {
          'is_active': 0,
          'is_available': 0,
          'deleted_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.products,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'category_remote_id': current['category_remote_id'],
          'name': current['name'],
          'sku': current['sku'],
          'price': current['price'],
          'description': current['description'],
          'image_url': current['image_url'],
          'is_available': false,
          'is_active': false,
          'created_at': current['created_at'],
          'deleted_at': now,
          'updated_at': now,
        },
      );
      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.productRecipes,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.delete,
        payload: {'product_remote_id': remoteId},
      );
      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'delete',
        module: 'products',
        description: 'Menghapus menu ${current['name']}',
      );
    });

    _syncService.scheduleBackgroundSync();
  }
}

/// Repository Inventaris, Resep Produk (BOM/HPP), dan Mutasi Stok berbasis
/// SQLite atomik + sinkronisasi Cloud Firestore.
class HybridInventoryRepository implements InventoryRepository {
  const HybridInventoryRepository({
    required this._localDb,
    required this._sessionContext,
    required this._syncService,
  });

  final LocalDatabase _localDb;
  final LocalSessionContext _sessionContext;
  final FirestoreSyncService _syncService;

  Ingredient _rowToIngredient(Map<String, Object?> row) {
    return Ingredient(
      id: row['id'] as int,
      name: (row['name'] as String?) ?? '',
      unit: IngredientUnit.parse(row['unit'] as String?),
      currentStock: (row['current_stock'] as num?)?.toDouble() ?? 0,
      minStock: (row['min_stock'] as num?)?.toDouble() ?? 0,
      costPerUnit: (row['cost_per_unit'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<List<Ingredient>> getIngredients() async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ingredients',
      where: 'deleted_at IS NULL',
      orderBy: 'id DESC',
    );
    return rows.map(_rowToIngredient).toList();
  }

  @override
  Future<Ingredient> createIngredient({
    required String name,
    required IngredientUnit unit,
    required double currentStock,
    required double minStock,
    required double costPerUnit,
  }) async {
    final db = await _localDb.database;
    final now = DateTime.now().toUtc().toIso8601String();
    final remoteId = _localDb.generateRemoteId();
    final trimmedName = name.trim();
    final actor = await _sessionContext.getActiveActor();

    late int id;
    await db.transaction((txn) async {
      id = await txn.insert('ingredients', {
        'remote_id': remoteId,
        'name': trimmedName,
        'unit': unit.value,
        'current_stock': currentStock,
        'min_stock': minStock,
        'cost_per_unit': costPerUnit,
        'created_at': now,
        'updated_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'unit': unit.value,
          'current_stock': currentStock,
          'min_stock': minStock,
          'cost_per_unit': costPerUnit,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'create',
        module: 'ingredients',
        description: 'Menambahkan bahan baku $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    return Ingredient(
      id: id,
      name: trimmedName,
      unit: unit,
      currentStock: currentStock,
      minStock: minStock,
      costPerUnit: costPerUnit,
    );
  }

  @override
  Future<Ingredient> updateIngredient({
    required int id,
    required String name,
    required IngredientUnit unit,
    required double minStock,
    required double costPerUnit,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ingredients',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final trimmedName = name.trim();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.update(
        'ingredients',
        {
          'name': trimmedName,
          'unit': unit.value,
          'min_stock': minStock,
          'cost_per_unit': costPerUnit,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': trimmedName,
          'unit': unit.value,
          'current_stock': (current['current_stock'] as num).toDouble(),
          'min_stock': minStock,
          'cost_per_unit': costPerUnit,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update',
        module: 'ingredients',
        description: 'Memperbarui bahan baku $trimmedName',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'ingredients',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    ))
        .first;
    return _rowToIngredient(updated);
  }

  @override
  Future<void> deleteIngredient(int id) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ingredients',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final current = rows.first;
    final remoteId = current['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.delete(
        'product_recipes',
        where: 'ingredient_id = ?',
        whereArgs: [id],
      );
      await txn.update(
        'ingredients',
        {
          'deleted_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: id,
        remoteId: remoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': remoteId,
          'name': current['name'],
          'unit': current['unit'],
          'current_stock': current['current_stock'],
          'min_stock': current['min_stock'],
          'cost_per_unit': current['cost_per_unit'],
          'deleted_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'delete',
        module: 'ingredients',
        description: 'Menghapus bahan baku ${current['name']}',
      );
    });

    _syncService.scheduleBackgroundSync();
  }

  @override
  Future<ProductRecipe> getProductRecipe(int productId) async {
    final db = await _localDb.database;
    final prodRows = await db.query(
      'products',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [productId],
      limit: 1,
    );
    if (prodRows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final product = prodRows.first;
    final recipeRows = await db.rawQuery('''
      SELECT pr.ingredient_id,
             pr.quantity,
             i.name AS ingredient_name,
             i.unit,
             i.cost_per_unit
      FROM product_recipes pr
      INNER JOIN ingredients i ON i.id = pr.ingredient_id AND i.deleted_at IS NULL
      WHERE pr.product_id = ?
      ORDER BY pr.id ASC
    ''', [productId]);

    final items = recipeRows.map((row) {
      return RecipeItem(
        ingredientId: row['ingredient_id'] as int,
        ingredientName: (row['ingredient_name'] as String?) ?? '',
        unit: IngredientUnit.parse(row['unit'] as String?),
        quantity: (row['quantity'] as num?)?.toDouble() ?? 0,
        costPerUnit: (row['cost_per_unit'] as num?)?.toDouble() ?? 0,
      );
    }).toList();

    return ProductRecipe(
      productId: productId,
      productName: (product['name'] as String?) ?? '',
      sellingPrice: (product['price'] as num?)?.toDouble() ?? 0,
      items: items,
    );
  }

  @override
  Future<ProductRecipe> saveProductRecipe({
    required int productId,
    required List<({int ingredientId, double quantity})> items,
  }) async {
    final db = await _localDb.database;
    final prodRows = await db.query(
      'products',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [productId],
      limit: 1,
    );
    if (prodRows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Produk tidak ditemukan.',
      );
    }

    final product = prodRows.first;
    final productRemoteId = product['remote_id'] as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();

    await db.transaction((txn) async {
      await txn.delete(
        'product_recipes',
        where: 'product_id = ?',
        whereArgs: [productId],
      );

      final cloudItems = <Map<String, dynamic>>[];
      for (final item in items) {
        final ingRows = await txn.query(
          'ingredients',
          columns: ['id', 'remote_id'],
          where: 'id = ? AND deleted_at IS NULL',
          whereArgs: [item.ingredientId],
          limit: 1,
        );
        if (ingRows.isEmpty) continue;
        final ingRemoteId = ingRows.first['remote_id'] as String;
        await txn.insert('product_recipes', {
          'remote_id': '${productRemoteId}_$ingRemoteId',
          'product_id': productId,
          'ingredient_id': item.ingredientId,
          'quantity': item.quantity,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        });
        cloudItems.add({
          'ingredient_remote_id': ingRemoteId,
          'quantity': item.quantity,
        });
      }

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.productRecipes,
        localId: productId,
        remoteId: productRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'product_remote_id': productRemoteId,
          'items': cloudItems,
          'updated_at': now,
        },
      );
    });

    final recipe = await getProductRecipe(productId);
    await db.transaction((txn) async {
      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'update_recipe',
        module: 'products',
        description:
            'Menyimpan resep ${recipe.productName} (HPP ${FormatRupiah.format(recipe.totalHpp)})',
      );
    });

    _syncService.scheduleBackgroundSync();
    return recipe;
  }

  @override
  Future<Ingredient> restockIngredient({
    required int ingredientId,
    required double quantity,
    double? unitCost,
    String? notes,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ingredients',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [ingredientId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }

    final current = rows.first;
    final ingRemoteId = current['remote_id'] as String;
    final stockBefore = (current['current_stock'] as num).toDouble();
    final stockAfter = stockBefore + quantity;
    final nextCost = unitCost ?? (current['cost_per_unit'] as num).toDouble();
    final unit = IngredientUnit.parse(current['unit'] as String?);
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();
    final movementRemoteId = _localDb.generateRemoteId();
    final reason = (notes == null || notes.trim().isEmpty)
        ? 'Restock bahan baku'
        : notes.trim();

    await db.transaction((txn) async {
      await txn.update(
        'ingredients',
        {
          'current_stock': stockAfter,
          'cost_per_unit': nextCost,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [ingredientId],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: ingredientId,
        remoteId: ingRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': ingRemoteId,
          'name': current['name'],
          'unit': unit.value,
          'current_stock': stockAfter,
          'min_stock': current['min_stock'],
          'cost_per_unit': nextCost,
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      final moveId = await txn.insert('stock_movements', {
        'remote_id': movementRemoteId,
        'ingredient_id': ingredientId,
        'ingredient_name': current['name'],
        'unit': unit.value,
        'type': StockMovementType.stockIn.value,
        'quantity_change': quantity,
        'stock_before': stockBefore,
        'stock_after': stockAfter,
        'unit_cost': nextCost,
        'reason': reason,
        'actor_name': actor.name,
        'created_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.stockMovements,
        localId: moveId,
        remoteId: movementRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': movementRemoteId,
          'ingredient_remote_id': ingRemoteId,
          'ingredient_name': current['name'],
          'unit': unit.value,
          'type': StockMovementType.stockIn.value,
          'quantity_change': quantity,
          'stock_before': stockBefore,
          'stock_after': stockAfter,
          'unit_cost': nextCost,
          'reason': reason,
          'actor_name': actor.name,
          'created_at': now,
          'updated_at': now,
        },
      );

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'restock',
        module: 'inventory',
        description:
            'Restock ${current['name']} +${FormatRupiah.formatQuantity(quantity, unit.label)}',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'ingredients',
      where: 'id = ?',
      whereArgs: [ingredientId],
      limit: 1,
    ))
        .first;
    return _rowToIngredient(updated);
  }

  @override
  Future<Ingredient> adjustIngredientStock({
    required int ingredientId,
    required double newStock,
    required String reason,
  }) async {
    final db = await _localDb.database;
    final rows = await db.query(
      'ingredients',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [ingredientId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const ApiException(
        statusCode: 404,
        message: 'Bahan baku tidak ditemukan.',
      );
    }

    final current = rows.first;
    final ingRemoteId = current['remote_id'] as String;
    final stockBefore = (current['current_stock'] as num).toDouble();
    final minStock = (current['min_stock'] as num).toDouble();
    final delta = newStock - stockBefore;
    final unit = IngredientUnit.parse(current['unit'] as String?);
    final now = DateTime.now().toUtc().toIso8601String();
    final actor = await _sessionContext.getActiveActor();
    final movementRemoteId = _localDb.generateRemoteId();
    final trimmedReason = reason.trim();

    await db.transaction((txn) async {
      await txn.update(
        'ingredients',
        {
          'current_stock': newStock,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        },
        where: 'id = ?',
        whereArgs: [ingredientId],
      );

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.ingredients,
        localId: ingredientId,
        remoteId: ingRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': ingRemoteId,
          'name': current['name'],
          'unit': unit.value,
          'current_stock': newStock,
          'min_stock': minStock,
          'cost_per_unit': current['cost_per_unit'],
          'created_at': current['created_at'],
          'updated_at': now,
        },
      );

      final moveId = await txn.insert('stock_movements', {
        'remote_id': movementRemoteId,
        'ingredient_id': ingredientId,
        'ingredient_name': current['name'],
        'unit': unit.value,
        'type': StockMovementType.adjustment.value,
        'quantity_change': delta,
        'stock_before': stockBefore,
        'stock_after': newStock,
        'reason': trimmedReason,
        'actor_name': actor.name,
        'created_at': now,
        'sync_status': SyncStatus.pending,
      });

      await _localDb.enqueueSync(
        txn,
        entityType: FirestoreCollections.stockMovements,
        localId: moveId,
        remoteId: movementRemoteId,
        operation: SyncOperation.upsert,
        payload: {
          'remote_id': movementRemoteId,
          'ingredient_remote_id': ingRemoteId,
          'ingredient_name': current['name'],
          'unit': unit.value,
          'type': StockMovementType.adjustment.value,
          'quantity_change': delta,
          'stock_before': stockBefore,
          'stock_after': newStock,
          'reason': trimmedReason,
          'actor_name': actor.name,
          'created_at': now,
          'updated_at': now,
        },
      );

      if (newStock <= minStock) {
        final notifRemoteId = _localDb.generateRemoteId();
        final notifTitle = 'Stok ${current['name']} Kritis';
        final notifBody =
            'Stok tersisa ${FormatRupiah.formatQuantity(newStock, unit.label)} (minimum ${FormatRupiah.formatQuantity(minStock, unit.label)}).';
        final notifId = await txn.insert('notifications', {
          'remote_id': notifRemoteId,
          'title': notifTitle,
          'body': notifBody,
          'type': 'low_stock',
          'is_read': 0,
          'created_at': now,
          'updated_at': now,
          'sync_status': SyncStatus.pending,
        });
        await _localDb.enqueueSync(
          txn,
          entityType: FirestoreCollections.notifications,
          localId: notifId,
          remoteId: notifRemoteId,
          operation: SyncOperation.upsert,
          payload: {
            'remote_id': notifRemoteId,
            'title': notifTitle,
            'body': notifBody,
            'type': 'low_stock',
            'is_read': false,
            'created_at': now,
            'updated_at': now,
          },
        );
      }

      await _localDb.recordActivityLog(
        txn,
        actorName: actor.name,
        actorRole: actor.role.value,
        action: 'stock_adjustment',
        module: 'inventory',
        description:
            'Penyesuaian stok ${current['name']} menjadi ${FormatRupiah.formatQuantity(newStock, unit.label)}: $trimmedReason',
      );
    });

    _syncService.scheduleBackgroundSync();

    final updated = (await db.query(
      'ingredients',
      where: 'id = ?',
      whereArgs: [ingredientId],
      limit: 1,
    ))
        .first;
    return _rowToIngredient(updated);
  }

  @override
  Future<List<StockMovement>> getStockMovements({
    StockMovementType? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _localDb.database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (type != null) {
      whereClauses.add('type = ?');
      whereArgs.add(type.value);
    }
    if (startDate != null) {
      final start =
          DateTime(startDate.year, startDate.month, startDate.day).toUtc();
      whereClauses.add('created_at >= ?');
      whereArgs.add(start.toIso8601String());
    }
    if (endDate != null) {
      final end = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
        999,
      ).toUtc();
      whereClauses.add('created_at <= ?');
      whereArgs.add(end.toIso8601String());
    }

    final rows = await db.query(
      'stock_movements',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'created_at DESC, id DESC',
    );

    return rows.map((row) {
      return StockMovement(
        id: row['id'] as int,
        ingredientId: row['ingredient_id'] as int,
        ingredientName: (row['ingredient_name'] as String?) ?? '',
        unit: IngredientUnit.parse(row['unit'] as String?),
        type: StockMovementType.parse(row['type'] as String?),
        quantityChange: (row['quantity_change'] as num?)?.toDouble() ?? 0,
        stockBefore: (row['stock_before'] as num?)?.toDouble() ?? 0,
        stockAfter: (row['stock_after'] as num?)?.toDouble() ?? 0,
        unitCost: (row['unit_cost'] as num?)?.toDouble(),
        reason: row['reason'] as String?,
        actorName: row['actor_name'] as String?,
        createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '')
                ?.toLocal() ??
            DateTime.now(),
      );
    }).toList();
  }
}

final hybridCatalogRepositoryProvider = Provider<CatalogRepository>((ref) {
  return HybridCatalogRepository(
    localDb: ref.watch(localDatabaseProvider),
    fileStorage: ref.watch(localFileStorageProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});

final hybridInventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return HybridInventoryRepository(
    localDb: ref.watch(localDatabaseProvider),
    sessionContext: ref.watch(localSessionContextProvider),
    syncService: ref.watch(firestoreSyncServiceProvider),
  );
});
