import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/core_widgets.dart';
import '../../notifications/models/app_notification_model.dart';
import '../../notifications/providers/notification_providers.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../products/models/product_model.dart';
import '../../products/providers/product_providers.dart';
import '../../products/repositories/product_repository.dart';
import '../../products/screens/products_screen.dart';
import '../models/ingredient_model.dart';
import '../providers/stock_providers.dart';
import '../repositories/stock_repository.dart';
import '../widgets/inventory_design_tokens.dart';
import 'stock_screen.dart';

/// Entrypoint sandbox terisolasi agar Anggota 2 dapat menguji seluruh 3 layar
/// (Produk, Stok, Notifikasi) + simulasi potong stok POS tanpa mengubah `lib/main.dart`.
///
/// Jalankan langsung via terminal:
/// ```bash
/// flutter run -t lib/features/stock/screens/inventory_sandbox_preview.dart
/// ```
void main() {
  runApp(const ProviderScope(child: InventorySandboxApp()));
}

/// Wrapper [MaterialApp] sementara untuk menjalankan [InventorySandboxPreview].
class InventorySandboxApp extends StatelessWidget {
  const InventorySandboxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LIMA Coffee — Sandbox Anggota 2',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const InventorySandboxPreview(),
    );
  }
}

/// Hasil satu skenario uji edge case otomatis.
@immutable
class EdgeCaseCheckResult {
  const EdgeCaseCheckResult({
    required this.name,
    required this.passed,
    required this.detail,
  });

  final String name;
  final bool passed;
  final String detail;
}

/// Menjalankan verifikasi seluruh edge case bisnis menggunakan [ProviderContainer]
/// terisolasi (tidak mengubah state sandbox yang sedang tampil).
Future<List<EdgeCaseCheckResult>> runInventoryEdgeCaseSuite() async {
  final container = ProviderContainer();
  final results = <EdgeCaseCheckResult>[];
  final auditEvents = <InventoryActivityEvent>[];

  try {
    container
        .read(onActivityLoggedProvider.notifier)
        .setOnActivityLogged(auditEvents.add);

    // Warm up seluruh provider inti
    await container.read(stockProvider.future);
    await container.read(categoriesProvider.future);
    await container.read(productsProvider.future);
    await container.read(recipesProvider.future);
    await container.read(notificationsProvider.future);

    // 1. Tolak hapus kategori terpakai (aktif & nonaktif) + izinkan hapus kategori kosong
    try {
      await container
          .read(categoriesProvider.notifier)
          .deleteCategory('cat-signature');
      results.add(
        const EdgeCaseCheckResult(
          name: 'Tolak hapus kategori terpakai',
          passed: false,
          detail: 'Seharusnya gagal karena dipakai Aren Latte & Oat Latte.',
        ),
      );
    } on ProductRepositoryException catch (e) {
      await container
          .read(categoriesProvider.notifier)
          .deleteCategory('cat-seasonal');
      results.add(
        EdgeCaseCheckResult(
          name: 'Tolak hapus kategori terpakai',
          passed: e.code == 'CATEGORY_IN_USE',
          detail:
              'Ditolak (${e.code}); kategori kosong "Seasonal" berhasil dihapus.',
        ),
      );
    }

    // 2. Tolak hapus bahan baku yang dipakai pada resep
    try {
      await container
          .read(stockProvider.notifier)
          .deleteIngredient('ing-arabika');
      results.add(
        const EdgeCaseCheckResult(
          name: 'Tolak hapus bahan terpakai resep',
          passed: false,
          detail: 'Seharusnya gagal karena Biji Kopi dipakai di resep produk.',
        ),
      );
    } on StockRepositoryException catch (e) {
      results.add(
        EdgeCaseCheckResult(
          name: 'Tolak hapus bahan terpakai resep',
          passed: e.code == 'INGREDIENT_IN_USE',
          detail: e.message,
        ),
      );
    }

    // 3. Ubah costPerUnit bahan -> HPP semua produk terkait otomatis ikut berubah
    final espressoBefore = (await container.read(productsProvider.future))
        .firstWhere((p) => p.id == 'prod-espresso');
    final arabika = (await container.read(stockProvider.future))
        .firstWhere((i) => i.id == 'ing-arabika');
    await container
        .read(stockProvider.notifier)
        .updateIngredient(arabika.copyWith(costPerUnit: 300));
    final espressoAfter = (await container.read(productsProvider.future))
        .firstWhere((p) => p.id == 'prod-espresso');
    final expectedDelta = 18 * (300 - 220); // 18 gr * Rp 80 = Rp 1.440
    final actualDelta = (espressoAfter.hpp - espressoBefore.hpp).round();
    results.add(
      EdgeCaseCheckResult(
        name: 'Auto-recalc HPP saat costPerUnit berubah',
        passed: actualDelta == expectedDelta,
        detail:
            'Espresso HPP ${formatRupiah(espressoBefore.hpp)} -> ${formatRupiah(espressoAfter.hpp)} (+${formatRupiah(actualDelta)}).',
      ),
    );

    // 4. Simulasi potong stok POS -> mutasi out + alert muncul (anti-spam)
    await container.read(posStockServiceProvider).deductStockFromOrder(
      const <OrderItemInput>[
        OrderItemInput(productId: 'prod-aren-latte', quantity: 6),
      ],
      orderReference: 'QA-001',
    );
    await container.read(posStockServiceProvider).deductStockFromOrder(
      const <OrderItemInput>[
        OrderItemInput(productId: 'prod-aren-latte', quantity: 1),
      ],
      orderReference: 'QA-002',
    );
    final susuAfterPos = (await container.read(stockProvider.future))
        .firstWhere((i) => i.id == 'ing-susu-uht');
    final alertsAfterPos = await container.read(notificationsProvider.future);
    final susuAlerts = alertsAfterPos
        .where((n) => n.ingredientId == 'ing-susu-uht')
        .toList();
    results.add(
      EdgeCaseCheckResult(
        name: 'Potong stok POS + Alert Kritis Anti-Spam',
        passed: susuAfterPos.currentStock == 0 &&
            susuAlerts.length == 1 &&
            susuAlerts.first.severity == NotificationSeverity.critical,
        detail:
            'Susu UHT -> ${formatStock(susuAfterPos.currentStock, 'ml')}, alert unik: ${susuAlerts.length} (${susuAlerts.firstOrNull?.severity.label ?? '-'}).',
      ),
    );

    // 5. Restok semua bahan bermasalah di atas minStock -> Auto-Resolve -> Empty State
    final currentIngredients = await container.read(stockProvider.future);
    for (final item in currentIngredients) {
      if (item.currentStock <= item.minStock) {
        final topUp = (item.minStock - item.currentStock) + 500;
        await container.read(stockProvider.notifier).addStockIn(
              ingredientId: item.id,
              qty: topUp,
              note: 'QA auto-resolve restok',
            );
      }
    }
    final alertsAfterRestock =
        await container.read(notificationsProvider.future);
    results.add(
      EdgeCaseCheckResult(
        name: 'Restok -> Auto-Resolve -> Empty State',
        passed: alertsAfterRestock.isEmpty &&
            container.read(lowStockCountProvider) == 0 &&
            container.read(unreadNotificationCountProvider) == 0,
        detail:
            'Sisa notifikasi: ${alertsAfterRestock.length}, stok kritis: ${container.read(lowStockCountProvider)}.',
      ),
    );

    // 6. Serialisasi snake_case (FastAPI) & hook Audit Anggota 4
    final serialized = arabika.toMap();
    final roundTrip = IngredientModel.fromMap(serialized);
    final hasSnakeCase = serialized.containsKey('current_stock') &&
        serialized.containsKey('min_stock') &&
        serialized.containsKey('cost_per_unit') &&
        serialized.containsKey('updated_at');
    results.add(
      EdgeCaseCheckResult(
        name: 'JSON snake_case FastAPI & Hook Audit',
        passed: hasSnakeCase &&
            roundTrip.id == arabika.id &&
            auditEvents.isNotEmpty,
        detail:
            'Key snake_case valid, audit hook menangkap ${auditEvents.length} event.',
      ),
    );
  } finally {
    container.dispose();
  }

  return results;
}

/// Layar Sandbox Preview sementara untuk menguji seluruh modul Anggota 2:
/// `Produk & Kategori`, `Stok & Bahan Baku`, `Notifikasi`, dan panel `QA & POS`.
class InventorySandboxPreview extends ConsumerStatefulWidget {
  const InventorySandboxPreview({super.key});

  @override
  ConsumerState<InventorySandboxPreview> createState() =>
      _InventorySandboxPreviewState();
}

class _InventorySandboxPreviewState
    extends ConsumerState<InventorySandboxPreview> {
  int _selectedIndex = 0;
  final List<InventoryActivityEvent> _auditLogs = <InventoryActivityEvent>[];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (!mounted) return;
      ref.read(onActivityLoggedProvider.notifier).setOnActivityLogged((event) {
        if (!mounted) return;
        setState(() {
          _auditLogs.insert(0, event);
          if (_auditLogs.length > 20) {
            _auditLogs.removeLast();
          }
        });
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    return Scaffold(
      backgroundColor: InventoryColors.canvas,
      body: IndexedStack(
        index: _selectedIndex,
        children: <Widget>[
          _SandboxQaAndPosTab(
            auditLogs: _auditLogs,
            onNavigateToTab: (index) => setState(() => _selectedIndex = index),
          ),
          const ProductsScreen(),
          const StockScreen(),
          const NotificationsScreen(showBackButton: false),
        ],
      ),
      bottomNavigationBar: _SandboxBottomNavBar(
        currentIndex: _selectedIndex,
        unreadCount: unreadCount,
        onTap: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class _SandboxBottomNavBar extends StatelessWidget {
  const _SandboxBottomNavBar({
    required this.currentIndex,
    required this.unreadCount,
    required this.onTap,
  });

  final int currentIndex;
  final int unreadCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: InventoryColors.cardSurface,
        border: Border(
          top: BorderSide(color: InventoryColors.cardBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: <Widget>[
              _NavItem(
                icon: Icons.science_outlined,
                activeIcon: Icons.science_rounded,
                label: 'QA & POS',
                isActive: currentIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavItem(
                icon: Icons.inventory_2_outlined,
                activeIcon: Icons.inventory_2_rounded,
                label: 'Produk',
                isActive: currentIndex == 1,
                onTap: () => onTap(1),
              ),
              _NavItem(
                icon: Icons.layers_outlined,
                activeIcon: Icons.layers_rounded,
                label: 'Stok',
                isActive: currentIndex == 2,
                onTap: () => onTap(2),
              ),
              _NavItem(
                icon: Icons.notifications_none_rounded,
                activeIcon: Icons.notifications_rounded,
                label: 'Notifikasi',
                isActive: currentIndex == 3,
                badgeCount: unreadCount,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final color = isActive
        ? InventoryColors.primaryEspresso
        : InventoryColors.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Icon(isActive ? activeIcon : icon, size: 22, color: color),
                  if (badgeCount > 0)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: InventoryColors.criticalAccent,
                          borderRadius:
                              BorderRadius.circular(InventoryRadii.pill),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: InventoryTextStyles.badge(
                            color: Colors.white,
                          ).copyWith(fontSize: 10),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: InventoryTextStyles.text(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                  height: 15 / 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SandboxQaAndPosTab extends ConsumerStatefulWidget {
  const _SandboxQaAndPosTab({
    required this.auditLogs,
    required this.onNavigateToTab,
  });

  final List<InventoryActivityEvent> auditLogs;
  final ValueChanged<int> onNavigateToTab;

  @override
  ConsumerState<_SandboxQaAndPosTab> createState() =>
      _SandboxQaAndPosTabState();
}

class _SandboxQaAndPosTabState extends ConsumerState<_SandboxQaAndPosTab> {
  final Map<String, int> _cartQty = <String, int>{};
  int _orderCounter = 1;
  bool _isDeducting = false;
  bool _isRunningSuite = false;
  List<EdgeCaseCheckResult>? _suiteResults;

  Future<void> _runPosDeduction(List<OrderItemInput> items) async {
    if (items.isEmpty) return;

    setState(() => _isDeducting = true);
    try {
      final orderRef = 'ORD-${_orderCounter.toString().padLeft(3, '0')}';
      _orderCounter += 1;

      final result = await ref
          .read(posStockServiceProvider)
          .deductStockFromOrder(items, orderReference: orderRef);

      if (!mounted) return;
      setState(() => _cartQty.clear());

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'POS #$orderRef berhasil: ${result.deductedByIngredientId.length} bahan baku terpotong & alert diperbarui.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeducting = false);
      }
    }
  }

  Future<void> _runAutomatedQa() async {
    setState(() => _isRunningSuite = true);
    try {
      final results = await runInventoryEdgeCaseSuite();
      if (!mounted) return;
      setState(() => _suiteResults = results);
    } finally {
      if (mounted) {
        setState(() => _isRunningSuite = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeProducts = ref.watch(activeProductsProvider);
    final activeProductsCount = ref.watch(activeProductsCountProvider);
    final lowStockCount = ref.watch(lowStockCountProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    final selectedItems = _cartQty.entries
        .where((e) => e.value > 0)
        .map((e) => OrderItemInput(productId: e.key, quantity: e.value))
        .toList();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          // Header Sandbox
          Text(
            'Sandbox QA & Simulasi POS',
            style: InventoryTextStyles.navTitle(),
          ),
          const SizedBox(height: 4),
          Text(
            'Preview terisolasi untuk menguji Kontrak Tim (Anggota 1, 3, 4) dan seluruh edge case Anggota 2.',
            style: InventoryTextStyles.text(
              fontSize: 13,
              color: InventoryColors.textSecondary,
              height: 18 / 13,
            ),
          ),
          const SizedBox(height: 14),

          // Kontrak Anggota 1 (Beranda)
          Row(
            children: <Widget>[
              Expanded(
                child: _KpiTile(
                  label: 'Produk Aktif',
                  value: '$activeProductsCount',
                  accent: InventoryColors.primaryEspresso,
                  onTap: () => widget.onNavigateToTab(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiTile(
                  label: 'Stok Kritis',
                  value: '$lowStockCount',
                  accent: lowStockCount > 0
                      ? InventoryColors.warningText
                      : InventoryColors.safeText,
                  onTap: () => widget.onNavigateToTab(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiTile(
                  label: 'Notif Baru',
                  value: '$unreadCount',
                  accent: unreadCount > 0
                      ? InventoryColors.criticalText
                      : InventoryColors.safeText,
                  onTap: () => widget.onNavigateToTab(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Kartu Simulasi Potong Stok POS (Kontrak Anggota 3)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Simulasi Potong Stok POS',
                      style: InventoryTextStyles.cardTitle(),
                    ),
                    const AppStatusBadge(
                      label: 'Kontrak Anggota 3',
                      variant: AppBadgeVariant.info,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pilih produk aktif lalu tekan tombol di bawah untuk memanggil deductStockFromOrder(items).',
                  style: InventoryTextStyles.text(
                    fontSize: 12,
                    color: InventoryColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),

                // Daftar Produk Aktif dengan stepper jumlah
                ...activeProducts.map((ProductModel product) {
                  final qty = _cartQty[product.id] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                product.name,
                                style: InventoryTextStyles.text(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${formatRupiah(product.price)} • HPP ${formatRupiah(product.hpp)}',
                                style: InventoryTextStyles.numericSecondary(
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _StepperBtn(
                              icon: Icons.remove_rounded,
                              onTap: qty <= 0
                                  ? null
                                  : () => setState(
                                        () => _cartQty[product.id] = qty - 1,
                                      ),
                            ),
                            SizedBox(
                              width: 30,
                              child: Text(
                                '$qty',
                                textAlign: TextAlign.center,
                                style: InventoryTextStyles.numericPrimary(
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            _StepperBtn(
                              icon: Icons.add_rounded,
                              onTap: () => setState(
                                () => _cartQty[product.id] = qty + 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 8),

                // Tombol Potong Stok sesuai keranjang simulasi
                AppPrimaryButton(
                  label: selectedItems.isEmpty
                      ? 'Simulasi Cepat: 2x Aren Latte + 1x Matcha'
                      : 'Potong Stok POS (${selectedItems.fold<int>(0, (s, i) => s + i.quantity)} cup)',
                  icon: Icons.point_of_sale_rounded,
                  isLoading: _isDeducting,
                  onPressed: () {
                    final payload = selectedItems.isNotEmpty
                        ? selectedItems
                        : const <OrderItemInput>[
                            OrderItemInput(
                              productId: 'prod-aren-latte',
                              quantity: 2,
                            ),
                            OrderItemInput(
                              productId: 'prod-matcha-latte',
                              quantity: 1,
                            ),
                          ];
                    _runPosDeduction(payload);
                  },
                ),
                const SizedBox(height: 8),

                // Simulasi Rush Hour (picu Stok Habis -> Alert Kritis)
                AppPrimaryButton.secondary(
                  label: 'Simulasi Rush (6x Aren Latte -> Picu Kritis)',
                  icon: Icons.warning_amber_rounded,
                  isLoading: _isDeducting,
                  onPressed: () => _runPosDeduction(
                    const <OrderItemInput>[
                      OrderItemInput(
                        productId: 'prod-aren-latte',
                        quantity: 6,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Uji Otomatis Semua Edge Case
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Verifikasi Otomatis Edge Case',
                  style: InventoryTextStyles.cardTitle(),
                ),
                const SizedBox(height: 6),
                Text(
                  'Menguji integritas hapus kategori/bahan, auto-recalc HPP, anti-spam alert, auto-resolve ke Empty State, dan JSON snake_case.',
                  style: InventoryTextStyles.text(
                    fontSize: 12,
                    color: InventoryColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                AppPrimaryButton.secondary(
                  label: 'Jalankan 6 Uji Edge Case Otomatis',
                  icon: Icons.verified_outlined,
                  isLoading: _isRunningSuite,
                  onPressed: _runAutomatedQa,
                ),
                if (_suiteResults != null) ...<Widget>[
                  const SizedBox(height: 12),
                  ..._suiteResults!.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            r.passed
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            size: 18,
                            color: r.passed
                                ? InventoryColors.safeText
                                : InventoryColors.criticalText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  r.name,
                                  style: InventoryTextStyles.text(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  r.detail,
                                  style: InventoryTextStyles.text(
                                    fontSize: 12,
                                    color: InventoryColors.textSecondary,
                                    tabular: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Live Audit Hook Viewer (Kontrak Anggota 4)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Live Hook Audit Log',
                      style: InventoryTextStyles.cardTitle(),
                    ),
                    const AppStatusBadge.neutral(label: 'Kontrak Anggota 4'),
                  ],
                ),
                const SizedBox(height: 8),
                if (widget.auditLogs.isEmpty)
                  Text(
                    'Belum ada aksi tercatat. Lakukan restok, ubah produk, atau simulasi POS untuk melihat event onActivityLogged secara live.',
                    style: InventoryTextStyles.text(
                      fontSize: 12,
                      color: InventoryColors.textSecondary,
                    ),
                  )
                else
                  ...widget.auditLogs.take(6).map(
                        (event) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    event.action,
                                    style: InventoryTextStyles.text(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: InventoryColors.warmIconBrown,
                                    ),
                                  ),
                                  Text(
                                    InventoryFormatters.shortDateTime(
                                      event.timestamp,
                                    ),
                                    style: InventoryTextStyles.numericSecondary(
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                event.description,
                                style: InventoryTextStyles.text(
                                  fontSize: 12,
                                  color: InventoryColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            style: InventoryTextStyles.numericPrimary(
              fontSize: 20,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: InventoryTextStyles.text(
              fontSize: 12,
              color: InventoryColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperBtn extends StatelessWidget {
  const _StepperBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: InventoryColors.warmBeige,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 16,
          color: onTap == null
              ? InventoryColors.textSecondary.withValues(alpha: 0.4)
              : InventoryColors.primaryEspresso,
        ),
      ),
    );
  }
}
