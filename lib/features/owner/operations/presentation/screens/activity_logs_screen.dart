import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../providers/operations_controller.dart';

class ActivityLogsScreen extends ConsumerStatefulWidget {
  const ActivityLogsScreen({super.key});

  @override
  ConsumerState<ActivityLogsScreen> createState() => _ActivityLogsScreenState();
}

class _ActivityLogsScreenState extends ConsumerState<ActivityLogsScreen> {
  static const _modules = [
    ('all', 'Semua'),
    ('transactions', 'Transaksi'),
    ('inventory', 'Stok'),
    ('products', 'Produk'),
    ('expenses', 'Pengeluaran'),
    ('settings', 'Pengaturan'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(operationsControllerProvider.notifier).loadActivityLogs();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(operationsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Activity Log')),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref
              .read(operationsControllerProvider.notifier)
              .loadActivityLogs(),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in _modules)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: state.selectedLogModule == value,
                          onSelected: (_) => ref
                              .read(operationsControllerProvider.notifier)
                              .loadActivityLogs(module: value),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isLoading && state.logs.isEmpty)
                const SkeletonListView(itemCount: 4)
              else if (state.errorMessage != null && state.logs.isEmpty)
                ErrorRetryView(
                  message: state.errorMessage!,
                  onRetry: () => ref
                      .read(operationsControllerProvider.notifier)
                      .loadActivityLogs(),
                )
              else if (state.logs.isEmpty)
                const EmptyState(
                  icon: CupertinoIcons.doc_plaintext,
                  title: 'Belum Ada Catatan Audit',
                  subtitle:
                      'Seluruh aktivitas penting Owner & Worker akan tercatat otomatis dan bersifat read-only.',
                )
              else
                for (int i = 0; i < state.logs.length; i++) ...[
                  StaggeredListItem(
                    index: i,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    state.logs[i].actorName,
                                    style: AppTypography.titleSm(),
                                  ),
                                ),
                                StatusBadge(
                                  label: state.logs[i].module.toUpperCase(),
                                  tone: StatusBadgeTone.primary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              state.logs[i].description,
                              style: AppTypography.bodyMd(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${state.logs[i].actorRole.toUpperCase()} • ${state.logs[i].action} • ${FormatRupiah.formatDateTime(state.logs[i].createdAt)}',
                              style: AppTypography.labelSm(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gutter),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
