import 'package:coffeeshop_mobile/app/app.dart';
import 'package:coffeeshop_mobile/app/router.dart';
import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/mock/mock_owner_store.dart';
import 'package:coffeeshop_mobile/core/mock/mock_pos_store.dart';
import 'package:coffeeshop_mobile/core/storage/secure_storage_service.dart';
import 'package:coffeeshop_mobile/core/utils/receipt_pdf_builder.dart';
import 'package:coffeeshop_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_session.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:coffeeshop_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:coffeeshop_mobile/features/owner/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:coffeeshop_mobile/features/owner/catalog/domain/entities/product.dart';
import 'package:coffeeshop_mobile/features/owner/dashboard/data/repositories/owner_dashboard_repository_impl.dart';
import 'package:coffeeshop_mobile/features/pos/data/repositories/pos_repository_impl.dart';
import 'package:coffeeshop_mobile/features/pos/domain/entities/pos_entities.dart';
import 'package:coffeeshop_mobile/features/pos/presentation/providers/pos_cart_controller.dart';
import 'package:coffeeshop_mobile/features/pos/presentation/screens/qris_payment_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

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

  const workerUser = AuthUser(
    id: 2,
    name: 'Andi Kasir',
    email: 'worker@kedai.id',
    role: UserRole.worker,
    isActive: true,
  );

  const ownerUser = AuthUser(
    id: 1,
    name: 'Raka Owner',
    email: 'owner@kedai.id',
    role: UserRole.owner,
    isActive: true,
  );

  List<dynamic> buildOverrides({
    required AuthUser user,
    required MockOwnerStore ownerStore,
    required MockPosStore posStore,
  }) {
    final storage = _FakeSecureStorage()..token = 'tok-${user.id}';
    final authRepo = _FakeAuthRepository(user);
    return [
      secureStorageServiceProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(authRepo),
      ownerDashboardRepositoryProvider.overrideWithValue(
        MockOwnerDashboardRepository(ownerStore),
      ),
      catalogRepositoryProvider.overrideWithValue(
        MockCatalogRepository(ownerStore),
      ),
      posRepositoryProvider.overrideWithValue(MockPosRepository(posStore)),
      mockPosStoreProvider.overrideWithValue(posStore),
    ];
  }

  group('POS Cart & Receipt PDF Unit Tests', () {
    test('PosCartController calculates subtotal, discount, tax, and ignores unavailable items',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      const available = Product(
        id: 1,
        categoryId: 1,
        categoryName: 'Coffee',
        name: 'Es Kopi Susu',
        price: 20000,
        isAvailable: true,
        isActive: true,
      );
      const soldOut = Product(
        id: 2,
        categoryId: 1,
        categoryName: 'Coffee',
        name: 'Cold Brew',
        price: 25000,
        isAvailable: false,
        isActive: true,
      );

      final notifier = container.read(posCartControllerProvider.notifier);
      notifier.configureTax(enabled: true, percent: 10);
      notifier.addProduct(available);
      notifier.addProduct(available);
      notifier.addProduct(soldOut); // must be ignored

      var cart = container.read(posCartControllerProvider);
      expect(cart.totalItems, 2);
      expect(cart.subtotal, 40000);
      expect(cart.estimatedTax, 4000);
      expect(cart.estimatedTotal, 44000);

      notifier.setDiscountPercent(10);
      cart = container.read(posCartControllerProvider);
      expect(cart.estimatedDiscount, 4000);
      expect(cart.estimatedTax, 3600);
      expect(cart.estimatedTotal, 39600);

      notifier.decrement(1);
      expect(container.read(posCartControllerProvider).totalItems, 1);

      notifier.clearCart();
      expect(container.read(posCartControllerProvider).isEmpty, isTrue);
    });

    test('ReceiptPdfBuilder generates valid PDF bytes', () async {
      final receipt = DigitalReceipt(
        transactionId: 1,
        invoiceNumber: 'INV-20261218-0001',
        shopName: 'RoastLedger Coffee',
        shopAddress: 'Jl. Kemang No. 24',
        shopPhone: '0811223344',
        receiptHeader: 'Fresh Roast',
        receiptFooter: 'Terima kasih!',
        workerName: 'Andi Kasir',
        createdAt: DateTime(2026, 12, 18, 10, 30),
        paymentMethod: PaymentMethod.cash,
        status: TransactionStatus.paid,
        items: const [
          TransactionItemSnapshot(
            productId: 1,
            productName: 'Es Kopi Susu',
            unitPrice: 24000,
            quantity: 2,
            subtotal: 48000,
          ),
        ],
        subtotal: 48000,
        discountAmount: 0,
        taxAmount: 4800,
        totalAmount: 52800,
        amountReceived: 60000,
        changeAmount: 7200,
      );

      final bytes = await ReceiptPdfBuilder.buildPdfBytes(receipt);
      expect(bytes.length, greaterThan(200));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('MockPosStore rejects underpaid cash and transitions QRIS cleanly',
        () async {
      final ownerStore = MockOwnerStore(simulatedDelay: Duration.zero);
      final posStore = MockPosStore(ownerStore, simulatedDelay: Duration.zero);

      expect(
        () => posStore.createTransaction(
          items: const [(productId: 1, quantity: 1)],
          paymentMethod: PaymentMethod.cash,
          amountReceived: 10000,
        ),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );

      final qrisTx = await posStore.createTransaction(
        items: const [(productId: 1, quantity: 1)],
        paymentMethod: PaymentMethod.qris,
      );
      expect(qrisTx.status, TransactionStatus.pending);
      expect(qrisTx.qrisPayload, isNotNull);

      final cancelled = await posStore.cancelTransaction(qrisTx.id);
      expect(cancelled.status, TransactionStatus.cancelled);
    });
  });

  testWidgets(
      'Tahap 8.1, 8.2 & 8.3: Worker Shell -> POS Mobile & Tablet Split -> Cash Keypad -> Digital Receipt',
      (WidgetTester tester) async {
    final ownerStore = MockOwnerStore(simulatedDelay: Duration.zero);
    final posStore = MockPosStore(ownerStore, simulatedDelay: Duration.zero);

    // Smartphone viewport
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides(
          user: workerUser,
          ownerStore: ownerStore,
          posStore: posStore,
        ).cast(),
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 8.1 Worker Shell (3 tabs: Beranda, Kasir, Riwayat — tanpa Profil) & Dashboard Worker
    expect(find.text('Dashboard Worker'), findsOneWidget);
    expect(find.byKey(const Key('worker_nav_tab_0')), findsOneWidget);
    expect(find.byKey(const Key('worker_nav_tab_1')), findsOneWidget);
    expect(find.byKey(const Key('worker_nav_tab_2')), findsOneWidget);
    expect(find.byKey(const Key('worker_nav_tab_3')), findsNothing);

    // Buka POS Kasir dari kartu aksi cepat
    await tester.tap(find.byKey(const Key('worker_quick_pos_button')));
    await tester.pumpAndSettle();
    expect(find.text('POS Kasir'), findsOneWidget);

    // Tambah produk ke keranjang -> Floating Cart Pill muncul
    await tester.tap(find.byKey(const Key('pos_product_card_1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pos_floating_cart_pill')), findsOneWidget);

    // Cek Tablet Split-Screen (>= 640px)
    tester.view.physicalSize = const Size(960, 800);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pos_tablet_split_layout')), findsOneWidget);
    expect(find.byKey(const Key('pos_pay_cash_button')), findsOneWidget);

    // 8.3 Pembayaran Tunai (dari panel keranjang Tablet)
    await tester.tap(find.byKey(const Key('pos_pay_cash_button')));
    await tester.pumpAndSettle();
    expect(find.text('Pembayaran Tunai'), findsOneWidget);

    // Uji validasi nominal kurang (ketik 10000 lewat keypad)
    await tester.tap(find.byKey(const Key('keypad_1')));
    await tester.tap(find.byKey(const Key('keypad_0')));
    await tester.tap(find.byKey(const Key('keypad_000')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cash_submit_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Uang diterima kurang'), findsOneWidget);

    // Pilih nominal cepat Rp 50.000 -> Konfirmasi -> Struk Digital
    await tester.tap(find.byKey(const Key('cash_quick_50k')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cash_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Struk Digital'), findsOneWidget);
    expect(find.text('Pembayaran Berhasil!'), findsOneWidget);
    expect(find.byKey(const Key('receipt_share_pdf_button')), findsOneWidget);
    expect(find.byKey(const Key('receipt_print_button')), findsOneWidget);
  });

  testWidgets(
      'Tahap 8.4: Dynamic QRIS renders QR, polls server status, supports cancel & transitions to Receipt on paid',
      (WidgetTester tester) async {
    final ownerStore = MockOwnerStore(simulatedDelay: Duration.zero);
    final posStore = MockPosStore(ownerStore, simulatedDelay: Duration.zero);

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pendingTx = await posStore.createTransaction(
      items: const [(productId: 1, quantity: 1)],
      paymentMethod: PaymentMethod.qris,
    );

    final container = ProviderContainer(
      overrides: buildOverrides(
        user: workerUser,
        ownerStore: ownerStore,
        posStore: posStore,
      ).cast(),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate directly to QRIS screen for pendingTx
    container
        .read(appRouterProvider)
        .push(AppRoutes.posQrisPaymentPath(pendingTx.id), extra: pendingTx);
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text(pendingTx.invoiceNumber), findsOneWidget);

    // Cek status saat masih pending -> tetap di layar QRIS (tidak lunas sepihak)
    final checkBtn = find.byKey(const Key('qris_check_status_button'));
    await tester.ensureVisible(checkBtn);
    await tester.tap(checkBtn);
    await tester.pumpAndSettle();
    expect(find.byType(QrisPaymentScreen), findsOneWidget);

    // Tunggu snackbar selesai lalu simulasi webhook server menandai lunas
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    posStore.simulateQrisStatus(pendingTx.id, TransactionStatus.paid);
    await tester.ensureVisible(checkBtn);
    await tester.tap(checkBtn);
    await tester.pumpAndSettle();

    expect(find.text('Struk Digital'), findsOneWidget);
    expect(find.text('Pembayaran Berhasil!'), findsOneWidget);
  });

  testWidgets(
      'Tahap 8.5 & Shared Owner POS: Transaction History filters & Owner opens Shared POS',
      (WidgetTester tester) async {
    final ownerStore = MockOwnerStore(simulatedDelay: Duration.zero);
    final posStore = MockPosStore(ownerStore, simulatedDelay: Duration.zero);

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: buildOverrides(
          user: ownerUser,
          ownerStore: ownerStore,
          posStore: posStore,
        ).cast(),
        child: const CoffeeShopApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Owner buka POS Kasir bersama dari pintasan cepat
    await tester.tap(find.byKey(const Key('owner_quick_pos')));
    await tester.pumpAndSettle();
    expect(find.text('POS Kasir'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Owner buka Riwayat Transaksi, cari invoice & buka detail -> Struk
    await tester.tap(find.byKey(const Key('owner_quick_transactions')));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('INV-20261218-0042'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tx_history_status_filter')),
        matching: find.text('Gagal'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('INV-20261217-0088'), findsOneWidget);
    expect(find.text('INV-20261218-0042'), findsNothing);
  });
}
