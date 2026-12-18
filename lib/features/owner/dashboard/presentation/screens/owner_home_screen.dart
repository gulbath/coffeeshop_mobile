import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/sales_line_chart_card.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/entities/owner_dashboard_summary.dart';
import '../providers/owner_dashboard_controller.dart';

class OwnerHomeScreen extends ConsumerStatefulWidget {
  const OwnerHomeScreen({super.key});

  @override
  ConsumerState<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends ConsumerState<OwnerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(ownerDashboardControllerProvider.notifier).loadDashboard();
      }
    });
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Sesi Anda akan diakhiri dan Anda perlu masuk kembali untuk mengakses aplikasi.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final dashboardState = ref.watch(ownerDashboardControllerProvider);
    final user = authState.user;
    final summary = dashboardState.summary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Owner'),
        actions: [
          IconButton(
            key: const Key('owner_notifications_button'),
            tooltip: 'Notifikasi',
            onPressed: () => context.push(AppRoutes.ownerNotifications),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(CupertinoIcons.bell),
                if ((summary?.unreadNotificationsCount ?? 0) > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '${summary!.unreadNotificationsCount}',
                        style: AppTypography.labelSm(
                          color: AppColors.textOnPrimary,
                        ).copyWith(fontSize: 10),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          OriginMenuButton<String>(
            key: const Key('owner_origin_quick_menu'),
            tooltip: 'Aksi Cepat',
            icon: const Icon(CupertinoIcons.ellipsis_circle),
            actions: const [
              OriginMenuAction(
                value: 'pos',
                label: 'Buka POS Kasir',
                icon: CupertinoIcons.cart_fill,
              ),
              OriginMenuAction(
                value: 'workers',
                label: 'Manajemen Worker',
                icon: CupertinoIcons.person_2_fill,
              ),
              OriginMenuAction(
                value: 'settings',
                label: 'Pengaturan Kedai',
                icon: CupertinoIcons.settings_solid,
              ),
              OriginMenuAction(
                value: 'profile',
                label: 'Profil Akun',
                icon: CupertinoIcons.person_crop_circle,
              ),
            ],
            onSelected: (value) {
              switch (value) {
                case 'pos':
                  context.push(AppRoutes.pos);
                case 'workers':
                  context.push(AppRoutes.ownerWorkers);
                case 'settings':
                  context.push(AppRoutes.ownerSettings);
                case 'profile':
                  context.push(AppRoutes.profile);
              }
            },
          ),
          IconButton(
            key: const Key('owner_logout_button'),
            tooltip: 'Keluar',
            icon: const Icon(
              CupertinoIcons.square_arrow_right,
              color: AppColors.error,
            ),
            onPressed:
                authState.isSubmitting ? null : () => _confirmLogout(context),
          ),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 960,
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref
              .read(ownerDashboardControllerProvider.notifier)
              .loadDashboard(),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              // Greeting & Akun Owner
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          user?.initials ?? 'O',
                          style: AppTypography.labelLg(
                            color: AppColors.textOnPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.gutter),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Owner',
                              style: AppTypography.titleSm(),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? '-',
                              style: AppTypography.labelMd(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      StatusBadge(
                        label: user?.role.label ?? 'Owner',
                        tone: StatusBadgeTone.primary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Pintasan Cepat (termasuk POS Kasir, Worker, Profil)
              Text(
                'PINTASAN CEPAT',
                style: AppTypography.labelSm(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _QuickActionPill(
                    key: const Key('owner_quick_pos'),
                    icon: CupertinoIcons.cart_fill,
                    label: 'POS Kasir',
                    color: AppColors.primary,
                    onTap: () => context.push(AppRoutes.pos),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_quick_transactions'),
                    icon: CupertinoIcons.clock_fill,
                    label: 'Riwayat Transaksi',
                    color: AppColors.secondary,
                    onTap: () => context.push(AppRoutes.transactions),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_menu_workers'),
                    icon: CupertinoIcons.person_2_fill,
                    label: 'Manajemen Worker',
                    color: AppColors.secondaryDark,
                    onTap: () => context.push(AppRoutes.ownerWorkers),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_quick_products'),
                    icon: CupertinoIcons.cube_box_fill,
                    label: 'Produk & Resep',
                    color: AppColors.info,
                    onTap: () => context.go(AppRoutes.ownerProducts),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_quick_inventory'),
                    icon: CupertinoIcons.layers_fill,
                    label: 'Restock Bahan',
                    color: AppColors.warning,
                    onTap: () => context.go(AppRoutes.ownerInventory),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_quick_finance'),
                    icon: CupertinoIcons.chart_bar_fill,
                    label: 'Laporan',
                    color: AppColors.success,
                    onTap: () => context.go(AppRoutes.ownerFinance),
                  ),
                  _QuickActionPill(
                    key: const Key('owner_menu_profile'),
                    icon: CupertinoIcons.person_crop_circle_fill,
                    label: 'Profil Akun',
                    color: AppColors.textPrimary,
                    onTap: () => context.push(AppRoutes.profile),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              if (dashboardState.isLoading && summary == null)
                const SkeletonListView(itemCount: 4, itemHeight: 90)
              else if (dashboardState.errorMessage != null && summary == null)
                ErrorRetryView(
                  message: dashboardState.errorMessage!,
                  onRetry: () => ref
                      .read(ownerDashboardControllerProvider.notifier)
                      .loadDashboard(),
                )
              else if (summary != null) ...[
                // Banner Peringatan Stok Menipis
                if (summary.lowStockItems.isNotEmpty) ...[
                  _LowStockBanner(
                    items: summary.lowStockItems,
                    onTap: () => context.go(AppRoutes.ownerInventory),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // KPI Grid
                Text(
                  'RINGKASAN HARI INI',
                  style: AppTypography.labelSm(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),
                _KpiGrid(summary: summary),
                const SizedBox(height: AppSpacing.md),

                // Grafik Penjualan
                SalesLineChartCard(
                  points: summary.salesChart,
                  title: 'Grafik Penjualan',
                  subtitle: '7 hari terakhir (transaksi lunas)',
                ),
                const SizedBox(height: AppSpacing.md),

                // Produk Terlaris
                _TopProductsCard(products: summary.topProducts),
                const SizedBox(height: AppSpacing.md),

                // Transaksi Terbaru
                _RecentTransactionsCard(
                  transactions: summary.recentTransactions,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: 10,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTypography.labelMd(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LowStockBanner extends StatelessWidget {
  const _LowStockBanner({
    required this.items,
    required this.onTap,
  });

  final List<LowStockAlertItem> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewNames = items.take(2).map((e) => e.name).join(', ');
    final extraCount = items.length > 2 ? ' +${items.length - 2} lainnya' : '';

    return Material(
      color: AppColors.warningSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        key: const Key('dashboard_low_stock_banner'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                color: AppColors.warning,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${items.length} Bahan Baku Stok Menipis',
                      style: AppTypography.labelLg(color: AppColors.primary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$previewNames$extraCount',
                      style: AppTypography.labelMd(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                CupertinoIcons.chevron_right,
                size: 16,
                color: AppColors.warning,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.summary});

  final OwnerDashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _KpiItem(
        label: 'Pendapatan Hari Ini',
        value: FormatRupiah.format(summary.todayRevenue),
        icon: CupertinoIcons.money_dollar_circle_fill,
        accent: AppColors.primary,
      ),
      _KpiItem(
        label: 'Transaksi Hari Ini',
        value: '${summary.todayTransactions}',
        icon: CupertinoIcons.doc_text_fill,
        accent: AppColors.info,
      ),
      _KpiItem(
        label: 'Estimasi Laba Bersih',
        value: FormatRupiah.format(summary.estimatedNetProfit),
        icon: CupertinoIcons.graph_circle_fill,
        accent: summary.estimatedNetProfit >= 0
            ? AppColors.success
            : AppColors.error,
      ),
      _KpiItem(
        label: 'Pengeluaran Hari Ini',
        value: FormatRupiah.format(summary.todayExpenses),
        icon: CupertinoIcons.arrow_down_circle_fill,
        accent: AppColors.warning,
      ),
      _KpiItem(
        label: 'Produk Aktif',
        value: '${summary.activeProductsCount} menu',
        icon: CupertinoIcons.cube_box_fill,
        accent: AppColors.secondaryDark,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 5
            : constraints.maxWidth >= 600
                ? 3
                : 2;
        const spacing = AppSpacing.gutter;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (int idx = 0; idx < cards.length; idx++)
              SizedBox(
                width: itemWidth,
                child: StaggeredListItem(
                  index: idx,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.gutter),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                cards[idx].icon,
                                size: 17,
                                color: cards[idx].accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  cards[idx].label,
                                  style: AppTypography.labelSm(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            cards[idx].value,
                            style: AppTypography.titleSm(
                              color: cards[idx].accent,
                            ).tabular,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _KpiItem {
  const _KpiItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({required this.products});

  final List<TopProductItem> products;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Produk Terlaris', style: AppTypography.titleSm()),
            const SizedBox(height: AppSpacing.gutter),
            if (products.isEmpty)
              Text(
                'Belum ada penjualan produk hari ini.',
                style: AppTypography.bodyMd(color: AppColors.textSecondary),
              )
            else
              for (int i = 0; i < products.length; i++) ...[
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.secondarySurface,
                        borderRadius: BorderRadius.circular(AppRadius.base),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: AppTypography.labelMd(color: AppColors.primary)
                            .tabular,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gutter),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            products[i].name,
                            style: AppTypography.bodyMd(),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${products[i].quantitySold} terjual',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      FormatRupiah.format(products[i].revenue),
                      style: AppTypography.labelLg().tabular,
                    ),
                  ],
                ),
                if (i != products.length - 1) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Divider(),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
          ],
        ),
      ),
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  const _RecentTransactionsCard({required this.transactions});

  final List<RecentTransactionItem> transactions;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Transaksi Terbaru', style: AppTypography.titleSm()),
            const SizedBox(height: AppSpacing.gutter),
            if (transactions.isEmpty)
              Text(
                'Belum ada transaksi tercatat hari ini.',
                style: AppTypography.bodyMd(color: AppColors.textSecondary),
              )
            else
              for (int i = 0; i < transactions.length; i++) ...[
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transactions[i].invoiceNumber,
                            style: AppTypography.labelLg().tabular,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${transactions[i].paymentMethod.toUpperCase()} • ${transactions[i].workerName ?? 'Kasir'} • ${FormatRupiah.formatDateTime(transactions[i].createdAt)}',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          FormatRupiah.format(transactions[i].totalAmount),
                          style: AppTypography.labelLg().tabular,
                        ),
                        const SizedBox(height: 2),
                        StatusBadge(
                          label: transactions[i].status == 'paid'
                              ? 'Lunas'
                              : transactions[i].status == 'pending'
                                  ? 'Pending'
                                  : 'Gagal',
                          tone: transactions[i].status == 'paid'
                              ? StatusBadgeTone.success
                              : transactions[i].status == 'pending'
                                  ? StatusBadgeTone.warning
                                  : StatusBadgeTone.error,
                        ),
                      ],
                    ),
                  ],
                ),
                if (i != transactions.length - 1) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const Divider(),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
          ],
        ),
      ),
    );
  }
}
