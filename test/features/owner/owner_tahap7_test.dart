import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/mock/mock_owner_store.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/core/utils/format_rupiah.dart';
import 'package:coffeeshop_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_session.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:coffeeshop_mobile/features/owner/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/dashboard/data/repositories/owner_dashboard_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/finance/data/repositories/finance_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/finance/domain/entities/finance_entities.dart';
import 'package:coffeeshop_mobile/features/owner/inventory/data/repositories/inventory_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/inventory/domain/entities/inventory_entities.dart';
import 'package:coffeeshop_mobile/features/owner/operations/data/repositories/operations_repository_impl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSecureStorage implements SecureStorageService {
  String? token;
  String? role;

  @override
  Future<void> clearSession() async {
    token = null;
    role = null;
  }

  @override
  Future<void> deleteToken() async => token = null;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<String?> getUserRole() async => role;

  @override
  Future<void> saveToken(String value) async => token = value;

  @override
  Future<void> saveUserRole(String value) async => role = value;
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.activeUser);
  AuthUser? activeUser;

  @override
  Future<AuthUser> getCurrentUser() async {
    if (activeUser == null) {
      throw const ApiException(statusCode: 401, message: 'Unauthenticated');
    }
    return activeUser!;
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> logout() async => activeUser = null;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const ownerUser = AuthUser(
    id: 1,
    name: 'Raka Owner',
    email: 'owner@kedai.id',
    role: UserRole.owner,
    isActive: true,
  );

  const workerUser = AuthUser(
    id: 2,
    name: 'Andi Kasir',
    email: 'worker@kedai.id',
    role: UserRole.worker,
    isActive: true,
  );

  List<dynamic> buildOverrides({
    required AuthUser user,
    required MockOwnerStore store,
  }) {
    final storage = _FakeSecureStorage()..token = 'tok-${user.id}';
    final authRepo = _FakeAuthRepository(user);
    return [
      secureStorageServiceProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(authRepo),
      ownerDashboardRepositoryProvider.overrideWithValue(
        MockOwnerDashboardRepository(store),
      ),
      catalogRepositoryProvider.overrideWithValue(MockCatalogRepository(store)),
      inventoryRepositoryProvider.overrideWithValue(
        MockInventoryRepository(store),
      ),
      financeRepositoryProvider.overrideWithValue(MockFinanceRepository(store)),
      operationsRepositoryProvider.overrideWithValue(
        MockOperationsRepository(store),
      ),
    ];
  }

  group('Shared utilities & domain calculations', () {
    test('FormatRupiah formats currency, compact values, and quantities', () {
      expect(FormatRupiah.format(24000), 'Rp 24.000');
      expect(FormatRupiah.format(-15000), '-Rp 15.000');
      expect(FormatRupiah.compact(1500000), 'Rp 1,5 jt');
      expect(FormatRupiah.formatQuantity(1250, 'gram'), '1.250 gram');
      expect(
        FormatRupiah.formatApiDate(DateTime(2026, 12, 18)),
        '2026-12-18',
      );
    });

    test('ProductRecipe computes HPP and gross margin accurately', () {
      const recipe = ProductRecipe(
        productId: 1,
        productName: 'Es Kopi Susu',
        sellingPrice: 24000,
        items: [
          RecipeItem(
            ingredientId: 1,
            ingredientName: 'Kopi',
            unit: IngredientUnit.gram,
            quantity: 20,
            costPerUnit: 300,
          ),
          RecipeItem(
            ingredientId: 2,
            ingredientName: 'Susu',
            unit: IngredientUnit.ml,
            quantity: 150,
            costPerUnit: 20,
          ),
        ],
      );
      expect(recipe.totalHpp, 9000);
      expect(recipe.grossMargin, 15000);
      expect(recipe.grossMarginPercent, closeTo(62.5, 0.01));
    });

    test('FinancialReport calculates grossProfit, netProfit, and payment split',
        () {
      final report = FinancialReport(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 7),
        paidRevenue: 10000000,
        totalHpp: 3500000,
        totalExpenses: 1500000,
        totalTransactions: 200,
        cashTotal: 4000000,
        cashCount: 80,
        qrisTotal: 6000000,
        qrisCount: 120,
      );
      expect(report.grossProfit, 6500000);
      expect(report.netProfit, 5000000);
      expect(report.cashPercentage, 40);
      expect(report.qrisPercentage, 60);
    });
  });

  testWidgets(
      'Tahap 7.1: Adaptive Owner Shell shows BottomBar on mobile & Rail on desktop and renders Dashboard KPIs',
      (WidgetTester tester) async {
    final store = MockOwnerStore(simulatedDelay: Duration.zero);

    // Mobile viewport (< 640px)
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides(user: ownerUser, store: store).cast(),
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Owner'), findsOneWidget);
    expect(find.byKey(const Key('owner_nav_tab_0')), findsOneWidget);
    expect(find.byKey(const Key('owner_navigation_rail')), findsNothing);
    expect(find.byKey(const Key('dashboard_low_stock_banner')), findsOneWidget);
    expect(find.text('Pendapatan Hari Ini'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Grafik Penjualan'), 250);
    expect(find.text('Grafik Penjualan'), findsOneWidget);

    // Desktop viewport (> 1024px)
    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('owner_navigation_rail')), findsOneWidget);
    expect(find.byKey(const Key('owner_nav_tab_0')), findsNothing);
  });

  testWidgets(
      'Tahap 7.2 & 7.3: Owner manages Products, Categories, Ingredients, Recipes, Restock & Adjustments',
      (WidgetTester tester) async {
    final store = MockOwnerStore(simulatedDelay: Duration.zero);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides(user: ownerUser, store: store).cast(),
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Buka tab Produk (7.2)
    await tester.tap(find.byKey(const Key('owner_nav_tab_1')));
    await tester.pumpAndSettle();

    expect(find.text('Produk & Kategori'), findsOneWidget);
    expect(find.text('Es Kopi Susu Gula Aren'), findsOneWidget);

    // Tambah Produk baru — Wajib isi Resep terlebih dahulu (Langkah 1 -> Langkah 2)
    await tester.tap(find.byKey(const Key('catalog_add_button')));
    await tester.pumpAndSettle();

    // Coba lanjut tanpa resep -> harus ditolak dengan pesan validasi
    final nextStepBtn = find.byKey(const Key('product_recipe_next_button'));
    await tester.ensureVisible(nextStepBtn);
    await tester.tap(nextStepBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product_recipe_error_text')), findsOneWidget);

    // Masukkan minimal 1 bahan resep lalu lanjut ke Langkah 2
    await tester.enterText(
      find.byKey(const Key('product_recipe_qty_field')),
      '18',
    );
    await tester.tap(find.byKey(const Key('product_recipe_add_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(nextStepBtn);
    await tester.tap(nextStepBtn);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('product_name_field')),
      'Caramel Macchiato',
    );
    await tester.enterText(
      find.byKey(const Key('product_price_field')),
      '29000',
    );
    final saveProd = find.byKey(const Key('product_submit_button'));
    await tester.ensureVisible(saveProd);
    await tester.tap(saveProd);
    await tester.pumpAndSettle();
    expect(find.text('Caramel Macchiato'), findsOneWidget);

    // Hapus menu yang baru dibuat (Caramel Macchiato memiliki id 10 di MockOwnerStore)
    final deleteBtn = find.byKey(const Key('product_delete_button_10'));
    await tester.ensureVisible(deleteBtn);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();
    expect(find.text('Caramel Macchiato'), findsNothing);

    // 2. Buka Resep Produk (7.3)
    await tester.tap(find.byKey(const Key('product_recipe_button_1')));
    await tester.pumpAndSettle();
    expect(find.text('ESTIMASI HPP & MARGIN PER 1 PORSI'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 3. Buka tab Stok (7.3 & 7.4)
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('owner_nav_tab_2')));
    await tester.pumpAndSettle();
    expect(find.text('Stok & Bahan Baku'), findsOneWidget);
    expect(find.text('Biji Kopi Arabica House Blend'), findsOneWidget);

    // Restock bahan 1 (+500 gram)
    await tester.tap(find.byKey(const Key('ingredient_restock_button_1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('restock_quantity_field')),
      '500',
    );
    final restockBtn = find.byKey(const Key('restock_submit_button'));
    await tester.ensureVisible(restockBtn);
    await tester.tap(restockBtn);
    await tester.pumpAndSettle();

    // Lihat Riwayat Mutasi
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('inventory_segment_control')),
        matching: find.text('Riwayat Mutasi'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+500 gram'), findsOneWidget);
  });

  testWidgets(
      'Tahap 7.5 & 7.6: Owner views Financial Report, records Expense, updates Settings, views Logs & Notifications',
      (WidgetTester tester) async {
    final store = MockOwnerStore(simulatedDelay: Duration.zero);
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides(user: ownerUser, store: store).cast(),
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Tab Keuangan (7.5)
    await tester.tap(find.byKey(const Key('owner_nav_tab_3')));
    await tester.pumpAndSettle();
    expect(find.text('Keuangan & Laporan'), findsOneWidget);
    expect(find.text('Rincian Laba Rugi'), findsOneWidget);
    expect(find.text('Metode Pembayaran (Tunai vs QRIS)'), findsOneWidget);

    // Switch ke Pengeluaran dan tambah pengeluaran
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('finance_segment_control')),
        matching: find.textContaining('Pengeluaran'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finance_add_expense_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('expense_title_field')),
      'Beli Gelas Paper Cup',
    );
    await tester.enterText(
      find.byKey(const Key('expense_amount_field')),
      '85000',
    );
    final saveExp = find.byKey(const Key('expense_submit_button'));
    await tester.ensureVisible(saveExp);
    await tester.tap(saveExp);
    await tester.pumpAndSettle();
    expect(find.text('Beli Gelas Paper Cup'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // 2. Tab Lainnya (7.6): Pengaturan, Activity Log, Notifikasi
    await tester.tap(find.byKey(const Key('owner_nav_tab_4')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('more_menu_settings')));
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan Kedai'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('settings_shop_name_field')),
      'RoastLedger Kemang',
    );
    final saveSettings = find.byKey(const Key('settings_save_button'));
    await tester.ensureVisible(saveSettings);
    await tester.tap(saveSettings);
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan kedai berhasil disimpan.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('more_menu_activity_logs')));
    await tester.pumpAndSettle();
    expect(find.text('Activity Log'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('more_menu_notifications')));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notifications_mark_all_read')));
    await tester.pumpAndSettle();
    expect(find.text('Baru'), findsNothing);
  });

  testWidgets('RBAC blocks Worker from all Tahap 7 Owner routes',
      (WidgetTester tester) async {
    final store = MockOwnerStore(simulatedDelay: Duration.zero);
    final container = ProviderContainer(
      overrides: buildOverrides(user: workerUser, store: store).cast(),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    for (final blockedRoute in const [
      AppRoutes.ownerProducts,
      AppRoutes.ownerInventory,
      AppRoutes.ownerFinance,
      AppRoutes.ownerSettings,
      AppRoutes.ownerActivityLogs,
      AppRoutes.ownerNotifications,
    ]) {
      container.read(appRouterProvider).go(blockedRoute);
      await tester.pumpAndSettle();
      expect(find.text('Dashboard Worker'), findsOneWidget);
    }
  });
}
