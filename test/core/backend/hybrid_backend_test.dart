import 'package:coffeeshop_mobile/core/backend/hybrid_auth_repositories.dart';
import 'package:coffeeshop_mobile/core/backend/hybrid_catalog_inventory_repositories.dart';
import 'package:coffeeshop_mobile/core/backend/hybrid_finance_dashboard_operations_repositories.dart';
import 'package:coffeeshop_mobile/core/backend/hybrid_pos_repository.dart';
import 'package:coffeeshop_mobile/core/backend/session_context.dart';
import 'package:coffeeshop_mobile/core/database/local_database.dart';
import 'package:coffeeshop_mobile/core/database/local_file_storage.dart';
import 'package:coffeeshop_mobile/core/database/password_hasher.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/firebase/firebase_auth_service.dart';
import 'package:coffeeshop_mobile/core/firebase/firebase_bootstrap.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/core/sync/firestore_sync_service.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/owner/inventory/domain/entities/inventory_entities.dart';
import 'package:coffeeshop_mobile/features/pos/domain/entities/pos_entities.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemorySecureStorage extends SecureStorageService {
  _InMemorySecureStorage() : super(const FlutterSecureStorage());

  String? _token;
  String? _role;

  @override
  Future<void> saveToken(String token) async => _token = token;

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<void> saveUserRole(String role) async => _role = role;

  @override
  Future<String?> getUserRole() async => _role;

  @override
  Future<void> clearSession() async {
    _token = null;
    _role = null;
  }
}

void main() {
  sqfliteFfiInit();

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  late LocalDatabase localDb;
  late _InMemorySecureStorage storage;
  late LocalSessionContext sessionContext;
  late FirebaseAuthService firebaseAuth;
  late FirestoreSyncService syncService;
  late HybridAuthRepository authRepo;
  late HybridProfileRepository profileRepo;
  late HybridWorkerRepository workerRepo;
  late HybridCatalogRepository catalogRepo;
  late HybridInventoryRepository inventoryRepo;
  late HybridPosRepository posRepo;
  late HybridFinanceRepository financeRepo;
  late HybridOwnerDashboardRepository dashboardRepo;
  late HybridOperationsRepository operationsRepo;

  setUp(() async {
    FirebaseBootstrap.resetForTesting(configured: false);
    localDb = LocalDatabase(
      databasePath: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    final db = await localDb.database;

    // Sisipkan fixture akun uji (karena LocalDatabase produksi bebas data dummy).
    final now = DateTime.now().toUtc().toIso8601String();
    final ownerCred = PasswordHasher.hashPassword('secret123');
    final workerCred = PasswordHasher.hashPassword('secret123');
    await db.insert('users', {
      'remote_id': 'test-owner-1',
      'name': 'Owner Uji',
      'email': 'owner@kedai.id',
      'phone': '081100001111',
      'password_hash': ownerCred.hash,
      'password_salt': ownerCred.salt,
      'role': 'owner',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
      'sync_status': SyncStatus.synced,
    });
    await db.insert('users', {
      'remote_id': 'test-worker-1',
      'name': 'Kasir Uji',
      'email': 'worker@kedai.id',
      'phone': '081234567890',
      'password_hash': workerCred.hash,
      'password_salt': workerCred.salt,
      'role': 'worker',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
      'sync_status': SyncStatus.synced,
    });
    await db.update(
      'shop_settings',
      {'tax_enabled': 1, 'tax_percent': 10.0, 'discount_enabled': 1},
      where: 'id = 1',
    );

    storage = _InMemorySecureStorage();
    sessionContext = LocalSessionContext(localDb, storage);
    firebaseAuth = const FirebaseAuthService();
    syncService = FirestoreSyncService(
      localDb: localDb,
      authService: firebaseAuth,
    );

    authRepo = HybridAuthRepository(
      localDb: localDb,
      storage: storage,
      firebaseAuth: firebaseAuth,
      syncService: syncService,
    );
    profileRepo = HybridProfileRepository(
      localDb: localDb,
      sessionContext: sessionContext,
      firebaseAuth: firebaseAuth,
      syncService: syncService,
    );
    workerRepo = HybridWorkerRepository(
      localDb: localDb,
      sessionContext: sessionContext,
      firebaseAuth: firebaseAuth,
      syncService: syncService,
    );
    catalogRepo = HybridCatalogRepository(
      localDb: localDb,
      fileStorage: LocalFileStorage(),
      sessionContext: sessionContext,
      syncService: syncService,
    );
    inventoryRepo = HybridInventoryRepository(
      localDb: localDb,
      sessionContext: sessionContext,
      syncService: syncService,
    );
    posRepo = HybridPosRepository(
      localDb: localDb,
      sessionContext: sessionContext,
      syncService: syncService,
    );
    financeRepo = HybridFinanceRepository(
      localDb: localDb,
      fileStorage: LocalFileStorage(),
      sessionContext: sessionContext,
      syncService: syncService,
    );
    dashboardRepo = HybridOwnerDashboardRepository(localDb: localDb);
    operationsRepo = HybridOperationsRepository(
      localDb: localDb,
      sessionContext: sessionContext,
      syncService: syncService,
    );
  });

  tearDown(() async {
    await syncService.dispose();
    await localDb.close();
  });

  group('PasswordHasher', () {
    test('produces unique salted hashes and verifies correctly', () {
      final first = PasswordHasher.hashPassword('secret123');
      final second = PasswordHasher.hashPassword('secret123');

      expect(first.salt, isNot(equals(second.salt)));
      expect(first.hash, isNot(equals(second.hash)));
      expect(
        PasswordHasher.verify(
          password: 'secret123',
          expectedHash: first.hash,
          salt: first.salt,
        ),
        isTrue,
      );
      expect(
        PasswordHasher.verify(
          password: 'wrong-password',
          expectedHash: first.hash,
          salt: first.salt,
        ),
        isFalse,
      );
    });
  });

  group('Auth, Profile & Worker Management (SQLite + Sync Queue)', () {
    test('owner login, profile/password update, and worker CRUD lifecycle', () async {
      final session = await authRepo.login(
        email: 'owner@kedai.id',
        password: 'secret123',
      );
      expect(session.user.role, UserRole.owner);
      await storage.saveToken(session.token);

      final me = await authRepo.getCurrentUser();
      expect(me.email, 'owner@kedai.id');

      // Update profile & password owner
      final renamed = await profileRepo.updateProfile(name: 'Raka Utama');
      expect(renamed.name, 'Raka Utama');

      await profileRepo.updatePassword(
        currentPassword: 'secret123',
        newPassword: 'newpassword123',
        newPasswordConfirmation: 'newpassword123',
      );
      final relogin = await authRepo.login(
        email: 'owner@kedai.id',
        password: 'newpassword123',
      );
      expect(relogin.user.name, 'Raka Utama');

      // Create worker
      final newWorker = await workerRepo.createWorker(
        name: 'Dina Barista',
        email: 'dina@kedai.id',
        password: 'workerpass',
        passwordConfirmation: 'workerpass',
        phone: '081200009999',
      );
      expect(newWorker.role, UserRole.worker);
      expect(newWorker.isActive, isTrue);

      // Duplicate email rejected with 422
      await expectLater(
        () => workerRepo.createWorker(
          name: 'Dup',
          email: 'dina@kedai.id',
          password: 'workerpass',
          passwordConfirmation: 'workerpass',
        ),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );

      // Deactivate worker -> blocked from login with 403
      final disabled = await workerRepo.toggleWorkerStatus(
        id: newWorker.id,
        isActive: false,
      );
      expect(disabled.isActive, isFalse);

      await expectLater(
        () => authRepo.login(email: 'dina@kedai.id', password: 'workerpass'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );

      // Sync queue has pending items ready to push to Firestore
      final pending = await syncService.refreshPendingCount();
      expect(pending, greaterThan(0));
    });

    test('worker is forbidden from editing own profile', () async {
      final session = await authRepo.login(
        email: 'worker@kedai.id',
        password: 'secret123',
      );
      await storage.saveToken(session.token);

      await expectLater(
        () => profileRepo.updateProfile(name: 'Hack Name'),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
        ),
      );
    });
  });

  group('Catalog, Inventory, Recipes & POS Atomic Stock Deduction', () {
    test('calculates recipe HPP, deducts stock on cash sale, keeps stock on pending QRIS', () async {
      final ownerSession = await authRepo.login(
        email: 'owner@kedai.id',
        password: 'secret123',
      );
      await storage.saveToken(ownerSession.token);

      final cat = await catalogRepo.createCategory(
        name: 'Signature',
        description: 'Minuman khas',
      );
      final prod = await catalogRepo.createProduct(
        categoryId: cat.id,
        name: 'Kopi Pandan',
        price: 30000,
        sku: 'SIG-001',
      );

      final syrup = await inventoryRepo.createIngredient(
        name: 'Sirup Pandan',
        unit: IngredientUnit.ml,
        currentStock: 100,
        minStock: 60,
        costPerUnit: 50,
      );

      final recipe = await inventoryRepo.saveProductRecipe(
        productId: prod.id,
        items: [(ingredientId: syrup.id, quantity: 25)],
      );
      // 25 ml * Rp 50 = Rp 1.250 HPP
      expect(recipe.totalHpp, 1250);

      // 1. Transaksi QRIS (pending) -> stok TIDAK berkurang
      final qrisTx = await posRepo.createTransaction(
        items: [(productId: prod.id, quantity: 2)],
        paymentMethod: PaymentMethod.qris,
      );
      expect(qrisTx.status, TransactionStatus.pending);

      var ingredientsAfterQris = await inventoryRepo.getIngredients();
      var pandan = ingredientsAfterQris.firstWhere((i) => i.id == syrup.id);
      expect(pandan.currentStock, 100);

      // Batalkan QRIS -> stok tetap 100
      final cancelled = await posRepo.cancelTransaction(qrisTx.id);
      expect(cancelled.status, TransactionStatus.cancelled);

      // 2. Transaksi Tunai (paid) 2 cup -> stok berkurang 50 ml (100 -> 50 <= minStock 60)
      final cashTx = await posRepo.createTransaction(
        items: [(productId: prod.id, quantity: 2)],
        paymentMethod: PaymentMethod.cash,
        amountReceived: 100000,
      );
      expect(cashTx.status, TransactionStatus.paid);
      // Subtotal 60.000 + Pajak 10% (6.000) = 66.000, kembalian 34.000
      expect(cashTx.subtotal, 60000);
      expect(cashTx.taxAmount, 6000);
      expect(cashTx.totalAmount, 66000);
      expect(cashTx.changeAmount, 34000);

      ingredientsAfterQris = await inventoryRepo.getIngredients();
      pandan = ingredientsAfterQris.firstWhere((i) => i.id == syrup.id);
      expect(pandan.currentStock, 50);

      // Mutasi stok sale tercatat
      final movements = await inventoryRepo.getStockMovements(
        type: StockMovementType.sale,
      );
      expect(movements.any((m) => m.ingredientId == syrup.id && m.quantityChange == -50), isTrue);

      // Notifikasi stok kritis otomatis dibuat
      final notifications = await operationsRepo.getNotifications();
      expect(
        notifications.any((n) => n.type == 'low_stock' && n.title.contains('Sirup Pandan')),
        isTrue,
      );

      // Struk digital terbaca dengan lengkap
      final receipt = await posRepo.getTransactionReceipt(cashTx.id);
      expect(receipt.invoiceNumber, cashTx.invoiceNumber);
      expect(receipt.shopName, 'LIMA');
      expect(receipt.items.length, 1);

      // Restock menambah stok kembali
      final restocked = await inventoryRepo.restockIngredient(
        ingredientId: syrup.id,
        quantity: 200,
        unitCost: 55,
      );
      expect(restocked.currentStock, 250);
      expect(restocked.costPerUnit, 55);

      // Hapus menu (soft delete) menghilangkan produk dari daftar aktif
      await catalogRepo.deleteProduct(prod.id);
      final remainingProducts = await catalogRepo.getProducts();
      expect(remainingProducts.any((p) => p.id == prod.id), isFalse);
    });
  });

  group('Finance, Owner Dashboard & Operations Aggregations', () {
    test('computes real revenue, HPP, expenses, net profit, and exports PDF/CSV', () async {
      final ownerSession = await authRepo.login(
        email: 'owner@kedai.id',
        password: 'secret123',
      );
      await storage.saveToken(ownerSession.token);

      final cat = await catalogRepo.createCategory(name: 'Coffee');
      final coffee = await catalogRepo.createProduct(
        categoryId: cat.id,
        name: 'Es Kopi Susu',
        price: 24000,
      );
      final beans = await inventoryRepo.createIngredient(
        name: 'Biji Kopi',
        unit: IngredientUnit.gram,
        currentStock: 1000,
        minStock: 200,
        costPerUnit: 300,
      );
      await inventoryRepo.saveProductRecipe(
        productId: coffee.id,
        items: [(ingredientId: beans.id, quantity: 18)],
      );

      // Lakukan 1 transaksi tunai hari ini
      final tx = await posRepo.createTransaction(
        items: [(productId: coffee.id, quantity: 2)],
        paymentMethod: PaymentMethod.cash,
        amountReceived: 100000,
      );

      // Catat 1 pengeluaran hari ini
      final expCat = await financeRepo.createExpenseCategory(
        name: 'Operasional',
      );
      await financeRepo.createExpense(
        categoryId: expCat.id,
        title: 'Es Batu',
        amount: 20000,
        expenseDate: DateTime.now(),
      );

      // Update shop settings
      final currentSettings = await operationsRepo.getShopSettings();
      await operationsRepo.updateShopSettings(
        currentSettings.copyWith(shopName: 'LIMA Roastery'),
      );

      final now = DateTime.now();
      final report = await financeRepo.getFinancialReport(
        startDate: now.subtract(const Duration(days: 6)),
        endDate: now,
      );
      expect(report.paidRevenue, tx.totalAmount);
      expect(report.totalExpenses, 20000);
      expect(report.totalHpp, greaterThan(0));
      expect(report.cashCount, 1);
      expect(report.netProfit, report.paidRevenue - report.totalHpp - 20000);

      final csvBytes = await financeRepo.exportFinancialReportCsv(
        startDate: now,
        endDate: now,
      );
      expect(String.fromCharCodes(csvBytes), contains('Pendapatan Lunas'));

      final pdfBytes = await financeRepo.exportFinancialReportPdf(
        startDate: now,
        endDate: now,
      );
      // PDF header starts with %PDF
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      // Dashboard Owner menghitung metrik real dari SQLite
      final dashboard = await dashboardRepo.getOwnerDashboard();
      expect(dashboard.todayRevenue, tx.totalAmount);
      expect(dashboard.todayTransactions, 1);
      expect(dashboard.todayExpenses, 20000);
      expect(dashboard.topProducts.first.productId, coffee.id);

      // Worker dashboard juga konsisten
      final workerDash = await posRepo.getWorkerDashboard();
      expect(workerDash.todayTransactionsCount, 1);
      expect(workerDash.todaySalesTotal, tx.totalAmount);

      // Activity logs tercatat
      final logs = await operationsRepo.getActivityLogs();
      expect(logs, isNotEmpty);
    });
  });
}
