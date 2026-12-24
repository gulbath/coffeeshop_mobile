import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/sync/firestore_sync_service.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/sales_line_chart_card.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../../../auth/domain/entities/auth_user.dart';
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

  Future<void> _refreshAll() async {
    await ref.read(syncControllerProvider.notifier).syncNow();
    await ref.read(ownerDashboardControllerProvider.notifier).loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final dashboardState = ref.watch(ownerDashboardControllerProvider);
    final syncState = ref.watch(syncControllerProvider);
    final user = authState.user;
    final summary = dashboardState.summary;

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final isWideScreen = viewportWidth >= 960;

    return Scaffold(
      appBar: AppBar(
        centerTitle: !isWideScreen,
        title: const Text('Dashboard Owner'),
        actions: [
          if (isWideScreen)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: _SyncStatusChip(
                state: syncState,
                onTap: _refreshAll,
              ),
            ),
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
          if (isWideScreen) const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 1240,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refreshAll,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wideContent = constraints.maxWidth >= 860;
                final horizontalPad =
                    wideContent ? AppSpacing.xl : AppSpacing.screenMargin;

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    AppSpacing.md,
                    horizontalPad,
                    AppSpacing.xl,
                  ),
                  children: [
                    // 1. Hero Executive Header (Brand Espresso + Profile + CTA POS)
                    _OwnerHeroHeader(
                      user: user,
                      isWide: wideContent,
                      onProfileTap: () => context.push(AppRoutes.profile),
                      onOpenPosTap: () => context.push(AppRoutes.pos),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // 2. Pintasan Operasional (5 kartu simetris di desktop, 2 kolom rapi di mobile)
                    const _SectionHeader(title: 'AKSES CEPAT OPERASIONAL'),
                    const SizedBox(height: AppSpacing.sm),
                    _QuickActionsGrid(
                      onTransactions: () => context.push(AppRoutes.transactions),
                      onWorkers: () => context.push(AppRoutes.ownerWorkers),
                      onProducts: () => context.go(AppRoutes.ownerProducts),
                      onInventory: () => context.go(AppRoutes.ownerInventory),
                      onFinance: () => context.go(AppRoutes.ownerFinance),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    if (dashboardState.isLoading && summary == null)
                      const SkeletonListView(itemCount: 4, itemHeight: 96)
                    else if (dashboardState.errorMessage != null &&
                        summary == null)
                      ErrorRetryView(
                        message: dashboardState.errorMessage!,
                        onRetry: () => ref
                            .read(ownerDashboardControllerProvider.notifier)
                            .loadDashboard(),
                      )
                    else if (summary != null) ...[
                      // Mobile: tampilkan peringatan stok kritis tepat di atas KPI
                      if (!wideContent && summary.lowStockItems.isNotEmpty) ...[
                        _InventoryHealthCard(
                          items: summary.lowStockItems,
                          onManageInventory: () =>
                              context.go(AppRoutes.ownerInventory),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 3. Ringkasan KPI Hari Ini (Bento Grid: Featured Revenue + 2x2 Metrics)
                      const _SectionHeader(title: 'RINGKASAN HARI INI'),
                      const SizedBox(height: AppSpacing.sm),
                      _ExecutiveKpiBento(
                        summary: summary,
                        isWide: wideContent,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 4. Analytics & Activity Workspace (2 kolom seimbang di desktop)
                      if (wideContent)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 7,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SalesLineChartCard(
                                    points: summary.salesChart,
                                    title: 'Grafik Penjualan',
                                    subtitle: '7 hari terakhir (transaksi lunas)',
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  _RecentTransactionsCard(
                                    transactions: summary.recentTransactions,
                                    onViewAll: () =>
                                        context.push(AppRoutes.transactions),
                                    onOpenPos: () => context.push(AppRoutes.pos),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _InventoryHealthCard(
                                    items: summary.lowStockItems,
                                    onManageInventory: () =>
                                        context.go(AppRoutes.ownerInventory),
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  _TopProductsCard(
                                    products: summary.topProducts,
                                    onViewCatalog: () =>
                                        context.go(AppRoutes.ownerProducts),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        SalesLineChartCard(
                          points: summary.salesChart,
                          title: 'Grafik Penjualan',
                          subtitle: '7 hari terakhir (transaksi lunas)',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _TopProductsCard(
                          products: summary.topProducts,
                          onViewCatalog: () =>
                              context.go(AppRoutes.ownerProducts),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _RecentTransactionsCard(
                          transactions: summary.recentTransactions,
                          onViewAll: () => context.push(AppRoutes.transactions),
                          onOpenPos: () => context.push(AppRoutes.pos),
                        ),
                        if (summary.lowStockItems.isEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          _InventoryHealthCard(
                            items: summary.lowStockItems,
                            onManageInventory: () =>
                                context.go(AppRoutes.ownerInventory),
                          ),
                        ],
                      ],
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTypography.labelSm(color: AppColors.textSecondary).copyWith(
        letterSpacing: 0.7,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _SyncStatusChip extends StatelessWidget {
  const _SyncStatusChip({
    required this.state,
    required this.onTap,
  });

  final SyncStatusState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, dotColor) = switch (state.phase) {
      SyncPhase.syncing => ('Menyinkronkan...', AppColors.info),
      SyncPhase.synced => ('Cloud Tersinkron', AppColors.success),
      SyncPhase.offline => ('Mode Offline', AppColors.warning),
      SyncPhase.error => ('Perlu Sinkron', AppColors.error),
      SyncPhase.localOnly => ('SQLite Lokal', AppColors.secondary),
      SyncPhase.idle => (
          state.pendingCount > 0
              ? '${state.pendingCount} Antrean Sync'
              : 'Siap Sinkron',
          AppColors.success,
        ),
    };

    return Tooltip(
      message: 'Ketuk untuk sinkronisasi SQLite & Cloud Firestore',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.labelSm(color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerHeroHeader extends StatelessWidget {
  const _OwnerHeroHeader({
    required this.user,
    required this.isWide,
    required this.onProfileTap,
    required this.onOpenPosTap,
  });

  final AuthUser? user;
  final bool isWide;
  final VoidCallback onProfileTap;
  final VoidCallback onOpenPosTap;

  String _greetingText(DateTime now) {
    final hour = now.hour;
    if (hour < 11) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    String formattedDate;
    try {
      formattedDate = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(now);
    } catch (_) {
      formattedDate = DateFormat('dd/MM/yyyy').format(now);
    }

    final displayName = user?.name ?? 'Owner';
    final email = user?.email ?? '-';
    final roleLabel = user?.role.label ?? 'Owner';

    final profileSection = InkWell(
      key: const Key('owner_menu_profile'),
      onTap: onProfileTap,
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.secondary, AppColors.secondaryDark],
                ),
                border: Border.all(
                  color: AppColors.textOnPrimary.withValues(alpha: 0.28),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                user?.initials ?? 'O',
                style: AppTypography.titleSm(color: AppColors.textOnPrimary),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_greetingText(now).toUpperCase()}  •  $formattedDate',
                    style: AppTypography.labelSm(
                      color: const Color(0xFFE7C5AA),
                    ).copyWith(
                      letterSpacing: 0.4,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          style: AppTypography.headlineMd(
                            color: AppColors.textOnPrimary,
                          ).copyWith(fontSize: isWide ? 22 : 19),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(
                            color: AppColors.secondary.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          roleLabel,
                          style: AppTypography.labelSm(
                            color: const Color(0xFFF3D5BD),
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: AppTypography.labelMd(
                      color: AppColors.textOnPrimary.withValues(alpha: 0.72),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final posCtaButton = PressableScale(
      child: Material(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: InkWell(
          key: const Key('owner_quick_pos'),
          onTap: onOpenPosTap,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: 13,
            ),
            child: Row(
              mainAxisSize: isWide ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  CupertinoIcons.cart_fill,
                  size: 18,
                  color: AppColors.textOnPrimary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Buka POS Kasir',
                  style: AppTypography.labelLg(color: AppColors.textOnPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            Color(0xFF1D120F),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -42,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.secondary.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              right: 84,
              bottom: -64,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.secondary.withValues(alpha: 0.08),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isWide ? AppSpacing.xl : AppSpacing.md),
              child: isWide
                  ? Row(
                      children: [
                        Expanded(child: profileSection),
                        const SizedBox(width: AppSpacing.lg),
                        posCtaButton,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        profileSection,
                        const SizedBox(height: AppSpacing.md),
                        posCtaButton,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsGrid extends StatelessWidget {
  const _QuickActionsGrid({
    required this.onTransactions,
    required this.onWorkers,
    required this.onProducts,
    required this.onInventory,
    required this.onFinance,
  });

  final VoidCallback onTransactions;
  final VoidCallback onWorkers;
  final VoidCallback onProducts;
  final VoidCallback onInventory;
  final VoidCallback onFinance;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        key: const Key('owner_quick_transactions'),
        icon: CupertinoIcons.clock_fill,
        label: 'Riwayat Transaksi',
        subtitle: 'Struk & status QRIS',
        color: AppColors.secondaryDark,
        onTap: onTransactions,
      ),
      (
        key: const Key('owner_menu_workers'),
        icon: CupertinoIcons.person_2_fill,
        label: 'Manajemen Worker',
        subtitle: 'Akun & akses kasir',
        color: AppColors.primary,
        onTap: onWorkers,
      ),
      (
        key: const Key('owner_quick_products'),
        icon: CupertinoIcons.cube_box_fill,
        label: 'Produk & Resep',
        subtitle: 'Menu, harga & HPP',
        color: AppColors.info,
        onTap: onProducts,
      ),
      (
        key: const Key('owner_quick_inventory'),
        icon: CupertinoIcons.layers_fill,
        label: 'Restock Bahan',
        subtitle: 'Stok & mutasi baku',
        color: AppColors.warning,
        onTap: onInventory,
      ),
      (
        key: const Key('owner_quick_finance'),
        icon: CupertinoIcons.chart_bar_fill,
        label: 'Laporan Keuangan',
        subtitle: 'Laba rugi & ekspor',
        color: AppColors.success,
        onTap: onFinance,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 5
            : constraints.maxWidth >= 580
                ? 3
                : 2;
        const spacing = AppSpacing.gutter;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: itemWidth,
                child: PressableScale(
                  child: Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: InkWell(
                      key: item.key,
                      onTap: item.onTap,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.gutter),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: item.color.withValues(alpha: 0.11),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.input),
                              ),
                              child: Icon(
                                item.icon,
                                size: 19,
                                color: item.color,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.label,
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ).copyWith(fontWeight: FontWeight.w600),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    item.subtitle,
                                    style: AppTypography.labelSm(
                                      color: AppColors.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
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

class _ExecutiveKpiBento extends StatelessWidget {
  const _ExecutiveKpiBento({
    required this.summary,
    required this.isWide,
  });

  final OwnerDashboardSummary summary;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final avgTicket = summary.todayTransactions > 0
        ? summary.todayRevenue / summary.todayTransactions
        : 0.0;

    final featuredRevenueCard = StaggeredListItem(
      index: 0,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.35),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.surface,
              AppColors.secondarySurface.withValues(alpha: 0.55),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: const Icon(
                    CupertinoIcons.money_dollar_circle_fill,
                    size: 21,
                    color: AppColors.textOnPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.gutter),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pendapatan Hari Ini',
                        style: AppTypography.labelLg(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Total omzet transaksi lunas',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: isWide ? AppSpacing.xl : AppSpacing.md),
            Text(
              FormatRupiah.format(summary.todayRevenue),
              style: AppTypography.displayLgMobile(
                color: AppColors.primary,
              ).tabular,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.gutter),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(AppRadius.base),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    CupertinoIcons.tag_fill,
                    size: 13,
                    color: AppColors.secondaryDark,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Rata-rata ${FormatRupiah.format(avgTicket)} / transaksi',
                      style: AppTypography.labelSm(
                        color: AppColors.textPrimary,
                      ).tabular,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final secondaryCards = [
      _MetricTileData(
        label: 'Transaksi Hari Ini',
        value: '${summary.todayTransactions}',
        subtitle: 'Order berhasil dibayar',
        icon: CupertinoIcons.doc_text_fill,
        iconBg: AppColors.infoSurface,
        iconColor: AppColors.info,
        valueColor: AppColors.textPrimary,
      ),
      _MetricTileData(
        label: 'Estimasi Laba Bersih',
        value: FormatRupiah.format(summary.estimatedNetProfit),
        subtitle: 'Setelah HPP & biaya',
        icon: CupertinoIcons.graph_circle_fill,
        iconBg: summary.estimatedNetProfit >= 0
            ? AppColors.successSurface
            : AppColors.errorSurface,
        iconColor: summary.estimatedNetProfit >= 0
            ? AppColors.success
            : AppColors.error,
        valueColor: summary.estimatedNetProfit < 0
            ? AppColors.error
            : AppColors.textPrimary,
      ),
      _MetricTileData(
        label: 'Pengeluaran Hari Ini',
        value: FormatRupiah.format(summary.todayExpenses),
        subtitle: 'Biaya operasional tercatat',
        icon: CupertinoIcons.arrow_down_circle_fill,
        iconBg: AppColors.warningSurface,
        iconColor: AppColors.warning,
        valueColor: AppColors.textPrimary,
      ),
      _MetricTileData(
        label: 'Produk Aktif',
        value: '${summary.activeProductsCount} menu',
        subtitle: 'Tersedia di katalog POS',
        icon: CupertinoIcons.cube_box_fill,
        iconBg: AppColors.secondarySurface,
        iconColor: AppColors.secondaryDark,
        valueColor: AppColors.textPrimary,
      ),
    ];

    final secondaryGrid = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StaggeredListItem(
                index: 1,
                child: _SecondaryMetricCard(data: secondaryCards[0]),
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: StaggeredListItem(
                index: 2,
                child: _SecondaryMetricCard(data: secondaryCards[1]),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutter),
        Row(
          children: [
            Expanded(
              child: StaggeredListItem(
                index: 3,
                child: _SecondaryMetricCard(data: secondaryCards[2]),
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: StaggeredListItem(
                index: 4,
                child: _SecondaryMetricCard(data: secondaryCards[3]),
              ),
            ),
          ],
        ),
      ],
    );

    if (isWide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 5, child: featuredRevenueCard),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(flex: 7, child: secondaryGrid),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        featuredRevenueCard,
        const SizedBox(height: AppSpacing.gutter),
        secondaryGrid,
      ],
    );
  }
}

class _MetricTileData {
  const _MetricTileData({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color valueColor;
}

class _SecondaryMetricCard extends StatelessWidget {
  const _SecondaryMetricCard({required this.data});

  final _MetricTileData data;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: data.iconBg,
                    borderRadius: BorderRadius.circular(AppRadius.base),
                  ),
                  child: Icon(data.icon, size: 16, color: data.iconColor),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    data.label,
                    style: AppTypography.labelMd(
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutter),
            Text(
              data.value,
              style: AppTypography.headlineMd(color: data.valueColor)
                  .copyWith(fontSize: 20)
                  .tabular,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              data.subtitle,
              style: AppTypography.labelSm(color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _InventoryHealthCard extends StatelessWidget {
  const _InventoryHealthCard({
    required this.items,
    required this.onManageInventory,
  });

  final List<LowStockAlertItem> items;
  final VoidCallback onManageInventory;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.successSurface,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: const Icon(
                  CupertinoIcons.checkmark_shield_fill,
                  size: 22,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status Stok Bahan Aman',
                      style: AppTypography.labelLg(),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tidak ada bahan baku di bawah batas minimum saat ini.',
                      style: AppTypography.labelMd(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onManageInventory,
                child: const Text('Kelola'),
              ),
            ],
          ),
        ),
      );
    }

    final previewItems = items.take(4).toList();
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        key: const Key('dashboard_low_stock_banner'),
        onTap: onManageInventory,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.warningSurface,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                    child: const Icon(
                      CupertinoIcons.exclamationmark_triangle_fill,
                      color: AppColors.warning,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutter),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${items.length} Bahan Baku Stok Menipis',
                          style: AppTypography.labelLg(
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          'Segera lakukan restock agar operasional lancar',
                          style: AppTypography.labelSm(
                            color: AppColors.textSecondary,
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
              const SizedBox(height: AppSpacing.md),
              for (int i = 0; i < previewItems.length; i++) ...[
                _LowStockItemRow(item: previewItems[i]),
                if (i != previewItems.length - 1)
                  const SizedBox(height: AppSpacing.sm),
              ],
              if (items.length > previewItems.length) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '+${items.length - previewItems.length} bahan lainnya perlu diperhatikan',
                  style: AppTypography.labelSm(color: AppColors.secondaryDark),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LowStockItemRow extends StatelessWidget {
  const _LowStockItemRow({required this.item});

  final LowStockAlertItem item;

  @override
  Widget build(BuildContext context) {
    final ratio = item.minStock <= 0
        ? 0.0
        : (item.currentStock / item.minStock).clamp(0.0, 1.0);
    final barColor = item.currentStock <= 0 ? AppColors.error : AppColors.warning;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.name,
                style: AppTypography.labelMd(color: AppColors.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                '${FormatRupiah.formatQuantity(item.currentStock, item.unit)} / min ${FormatRupiah.formatQuantity(item.minStock, item.unit)}',
                style: AppTypography.labelSm(color: barColor).tabular,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: AppColors.secondarySurface,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({
    required this.products,
    required this.onViewCatalog,
  });

  final List<TopProductItem> products;
  final VoidCallback onViewCatalog;

  @override
  Widget build(BuildContext context) {
    final maxSold = products.fold<int>(
      0,
      (m, p) => p.quantitySold > m ? p.quantitySold : m,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Produk Terlaris', style: AppTypography.titleSm()),
                      const SizedBox(height: 2),
                      Text(
                        'Performa menu 30 hari terakhir',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onViewCatalog,
                  child: const Text('Katalog'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (products.isEmpty)
              _CardEmptyPlaceholder(
                icon: CupertinoIcons.bag_fill,
                title: 'Belum ada penjualan produk',
                subtitle:
                    'Menu terlaris akan muncul otomatis setelah ada transaksi lunas.',
              )
            else
              for (int i = 0; i < products.length; i++) ...[
                _TopProductRow(
                  rank: i + 1,
                  product: products[i],
                  ratio: maxSold <= 0
                      ? 0
                      : (products[i].quantitySold / maxSold).clamp(0.08, 1.0),
                ),
                if (i != products.length - 1) const SizedBox(height: 14),
              ],
          ],
        ),
      ),
    );
  }
}

class _TopProductRow extends StatelessWidget {
  const _TopProductRow({
    required this.rank,
    required this.product,
    required this.ratio,
  });

  final int rank;
  final TopProductItem product;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final isFirst = rank == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isFirst ? AppColors.primary : AppColors.secondarySurface,
                borderRadius: BorderRadius.circular(AppRadius.base),
              ),
              child: Text(
                '$rank',
                style: AppTypography.labelSm(
                  color: isFirst ? AppColors.textOnPrimary : AppColors.primary,
                ).copyWith(fontWeight: FontWeight.w700).tabular,
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Text(
                product.name,
                style: AppTypography.labelLg(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              FormatRupiah.format(product.revenue),
              style: AppTypography.labelMd(color: AppColors.primary)
                  .copyWith(fontWeight: FontWeight.w600)
                  .tabular,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 38),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 5,
                  backgroundColor: AppColors.secondarySurface,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isFirst ? AppColors.secondary : AppColors.secondary.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${product.quantitySold} terjual',
              style: AppTypography.labelSm(
                color: AppColors.textSecondary,
              ).tabular,
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  const _RecentTransactionsCard({
    required this.transactions,
    required this.onViewAll,
    required this.onOpenPos,
  });

  final List<RecentTransactionItem> transactions;
  final VoidCallback onViewAll;
  final VoidCallback onOpenPos;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Transaksi Terbaru', style: AppTypography.titleSm()),
                      const SizedBox(height: 2),
                      Text(
                        'Aktivitas kasir terkini',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onViewAll,
                  child: const Text('Lihat Semua'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (transactions.isEmpty)
              _CardEmptyPlaceholder(
                icon: CupertinoIcons.doc_text_fill,
                title: 'Belum ada transaksi tercatat',
                subtitle:
                    'Mulai catat pesanan pelanggan melalui Kasir POS untuk melihat riwayat transaksi.',
                actionLabel: 'Buat Transaksi Pertama',
                onAction: onOpenPos,
              )
            else
              for (int i = 0; i < transactions.length; i++) ...[
                _RecentTxRow(tx: transactions[i]),
                if (i != transactions.length - 1) ...[
                  const SizedBox(height: AppSpacing.gutter),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.gutter),
                ],
              ],
          ],
        ),
      ),
    );
  }
}

class _RecentTxRow extends StatelessWidget {
  const _RecentTxRow({required this.tx});

  final RecentTransactionItem tx;

  @override
  Widget build(BuildContext context) {
    final isQris = tx.paymentMethod.toLowerCase() == 'qris';
    final statusTone = switch (tx.status) {
      'paid' => StatusBadgeTone.success,
      'pending' => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };
    final statusLabel = switch (tx.status) {
      'paid' => 'Lunas',
      'pending' => 'Pending',
      _ => 'Gagal',
    };

    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: isQris ? AppColors.infoSurface : AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          child: Icon(
            isQris ? CupertinoIcons.qrcode : CupertinoIcons.money_dollar,
            size: 19,
            color: isQris ? AppColors.info : AppColors.secondaryDark,
          ),
        ),
        const SizedBox(width: AppSpacing.gutter),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tx.invoiceNumber,
                style: AppTypography.labelLg().tabular,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${tx.paymentMethod.toUpperCase()} • ${tx.workerName ?? 'Kasir'} • ${FormatRupiah.formatDateTime(tx.createdAt)}',
                style: AppTypography.labelSm(color: AppColors.textSecondary),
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
              FormatRupiah.format(tx.totalAmount),
              style: AppTypography.labelLg().tabular,
            ),
            const SizedBox(height: 3),
            StatusBadge(label: statusLabel, tone: statusTone),
          ],
        ),
      ],
    );
  }
}

class _CardEmptyPlaceholder extends StatelessWidget {
  const _CardEmptyPlaceholder({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Icon(icon, size: 20, color: AppColors.secondaryDark),
          ),
          const SizedBox(height: AppSpacing.gutter),
          Text(
            title,
            style: AppTypography.labelLg(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              subtitle,
              style: AppTypography.labelMd(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(CupertinoIcons.cart_fill, size: 15),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
