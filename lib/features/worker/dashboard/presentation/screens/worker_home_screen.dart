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
import '../../../../../core/widgets/status_badge.dart';
import '../../../../auth/presentation/providers/auth_controller.dart';
import '../../../../pos/domain/entities/pos_entities.dart';
import '../providers/worker_dashboard_controller.dart';

class WorkerHomeScreen extends ConsumerStatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(workerDashboardControllerProvider.notifier).loadDashboard();
      }
    });
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Sesi Anda akan diakhiri dan Anda perlu masuk kembali untuk memulai shift berikutnya.',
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
    final dashState = ref.watch(workerDashboardControllerProvider);
    final user = authState.user;
    final summary = dashState.summary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Worker'),
        actions: [
          IconButton(
            key: const Key('worker_logout_button'),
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
          maxWidth: 820,
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref
              .read(workerDashboardControllerProvider.notifier)
              .loadDashboard(),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              // Identitas Worker
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.secondary,
                        child: Text(
                          user?.initials ?? 'W',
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
                              user?.name ?? 'Worker',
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
                        label: user?.role.label ?? 'Worker',
                        tone: StatusBadgeTone.success,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Kartu Aksi Cepat ke POS Kasir
              PressableScale(
                child: Card(
                  color: AppColors.primary,
                  child: InkWell(
                    key: const Key('worker_quick_pos_button'),
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    onTap: () => context.go(AppRoutes.workerPos),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.secondary,
                              borderRadius: BorderRadius.circular(
                                AppRadius.input,
                              ),
                            ),
                            child: const Icon(
                              CupertinoIcons.cart_fill,
                              color: AppColors.textOnPrimary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mulai Transaksi POS Kasir',
                                  style: AppTypography.titleSm(
                                    color: AppColors.textOnPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Layani pesanan Tunai & QRIS Dinamis',
                                  style: AppTypography.labelMd(
                                    color: AppColors.textOnPrimary
                                        .withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            CupertinoIcons.chevron_right,
                            color: AppColors.textOnPrimary,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              if (dashState.isLoading && summary == null)
                const SkeletonListView(itemCount: 3, itemHeight: 82)
              else if (dashState.errorMessage != null && summary == null)
                ErrorRetryView(
                  message: dashState.errorMessage!,
                  onRetry: () => ref
                      .read(workerDashboardControllerProvider.notifier)
                      .loadDashboard(),
                )
              else if (summary != null) ...[
                Text(
                  'RINGKASAN SHIFT HARI INI',
                  style: AppTypography.labelSm(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Transaksi Lunas',
                                style: AppTypography.labelSm(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${summary.todayTransactionsCount}',
                                style: AppTypography.headlineMd(
                                  color: AppColors.primary,
                                ).tabular,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gutter),
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Penjualan Hari Ini',
                                style: AppTypography.labelSm(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                FormatRupiah.format(summary.todaySalesTotal),
                                style: AppTypography.titleSm(
                                  color: AppColors.success,
                                ).tabular,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'TRANSAKSI TERBARU',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go(AppRoutes.workerHistory),
                      child: const Text('Lihat Semua'),
                    ),
                  ],
                ),
                if (summary.recentTransactions.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        'Belum ada transaksi pada shift hari ini.',
                        style: AppTypography.bodyMd(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        for (int i = 0;
                            i < summary.recentTransactions.length;
                            i++) ...[
                          _RecentTxRow(
                            tx: summary.recentTransactions[i],
                            onTap: () => context.push(
                              AppRoutes.receiptPath(
                                summary.recentTransactions[i].id,
                              ),
                            ),
                          ),
                          if (i != summary.recentTransactions.length - 1)
                            const Divider(indent: 16),
                        ],
                      ],
                    ),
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

class _RecentTxRow extends StatelessWidget {
  const _RecentTxRow({required this.tx, required this.onTap});

  final PosTransaction tx;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = switch (tx.status) {
      TransactionStatus.paid => StatusBadgeTone.success,
      TransactionStatus.pending => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };

    return ListTile(
      onTap: onTap,
      title: Text(tx.invoiceNumber, style: AppTypography.labelLg().tabular),
      subtitle: Text(
        '${tx.paymentMethod.label} • ${FormatRupiah.formatDateTime(tx.createdAt)}',
        style: AppTypography.labelSm(color: AppColors.textSecondary),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            FormatRupiah.format(tx.totalAmount),
            style: AppTypography.labelLg().tabular,
          ),
          const SizedBox(height: 2),
          StatusBadge(label: tx.status.label, tone: tone),
        ],
      ),
    );
  }
}
