import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../domain/entities/worker_account.dart';
import '../providers/workers_controller.dart';
import '../providers/workers_state.dart';
import '../widgets/worker_form_sheet.dart';

class WorkerManagementScreen extends ConsumerStatefulWidget {
  const WorkerManagementScreen({super.key});

  @override
  ConsumerState<WorkerManagementScreen> createState() =>
      _WorkerManagementScreenState();
}

class _WorkerManagementScreenState
    extends ConsumerState<WorkerManagementScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(workersControllerProvider.notifier).loadWorkers();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateSheet() async {
    final saved = await showWorkerFormSheet(context);
    if (saved == true && mounted) {
      _showSnackBar('Akun worker berhasil ditambahkan.');
    }
  }

  Future<void> _openEditSheet(WorkerAccount worker) async {
    final saved = await showWorkerFormSheet(context, worker: worker);
    if (saved == true && mounted) {
      _showSnackBar('Data ${worker.name} berhasil diperbarui.');
    }
  }

  Future<void> _handleToggleStatus(
    WorkerAccount worker,
    bool nextActive,
  ) async {
    if (!nextActive) {
      final confirmed = await showCupertinoDialog<bool>(
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: const Text('Nonaktifkan Akun Worker'),
          content: Text(
            '${worker.name} tidak akan dapat masuk ke aplikasi sampai akunnya diaktifkan kembali.',
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Nonaktifkan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final errorMessage = await ref
        .read(workersControllerProvider.notifier)
        .toggleWorkerStatus(worker, nextActive);

    if (!mounted) return;
    if (errorMessage != null) {
      _showSnackBar(errorMessage, isError: true);
    } else {
      _showSnackBar(
        nextActive
            ? 'Akun ${worker.name} telah diaktifkan.'
            : 'Akun ${worker.name} telah dinonaktifkan.',
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workersControllerProvider);
    final filtered = state.filteredWorkers;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Worker'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton.icon(
              key: const Key('workers_add_button'),
              onPressed: _openCreateSheet,
              icon: const Icon(
                CupertinoIcons.person_badge_plus,
                size: 18,
              ),
              label: const Text('Tambah'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 860,
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () =>
              ref.read(workersControllerProvider.notifier).loadWorkers(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.sm,
                  AppSpacing.screenMargin,
                  AppSpacing.md,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _WorkerSummaryRow(
                        total: state.totalCount,
                        active: state.activeCount,
                        inactive: state.inactiveCount,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const Key('workers_search_field'),
                        controller: _searchController,
                        onChanged: (value) {
                          ref
                              .read(workersControllerProvider.notifier)
                              .setSearchQuery(value);
                        },
                        decoration: InputDecoration(
                          fillColor: AppColors.surface,
                          hintText: 'Cari nama atau email worker...',
                          prefixIcon: const Icon(
                            CupertinoIcons.search,
                            size: 19,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: state.searchQuery.isNotEmpty
                              ? IconButton(
                                  key: const Key('workers_search_clear'),
                                  tooltip: 'Bersihkan pencarian',
                                  icon: const Icon(
                                    CupertinoIcons.clear_circled_solid,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(
                                          workersControllerProvider.notifier,
                                        )
                                        .setSearchQuery('');
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gutter),
                      CupertinoSlidingSegmentedControl<WorkersStatusFilter>(
                        key: const Key('workers_status_filter'),
                        groupValue: state.filter,
                        backgroundColor: AppColors.secondarySurface,
                        thumbColor: AppColors.surface,
                        onValueChanged: (value) {
                          if (value != null) {
                            ref
                                .read(workersControllerProvider.notifier)
                                .setFilter(value);
                          }
                        },
                        children: {
                          for (final filter in WorkersStatusFilter.values)
                            filter: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 8,
                              ),
                              child: Text(
                                filter.label,
                                style: AppTypography.labelMd(
                                  color: state.filter == filter
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (state.isLoading && state.workers.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: BouncingDotsLoader(dotSize: 9, spacing: 7),
                  ),
                )
              else if (state.errorMessage != null && state.workers.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _WorkersErrorState(
                    message: state.errorMessage!,
                    onRetry: () => ref
                        .read(workersControllerProvider.notifier)
                        .loadWorkers(),
                  ),
                )
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _WorkersEmptyState(
                    hasFilterOrSearch: state.searchQuery.trim().isNotEmpty ||
                        state.filter != WorkersStatusFilter.all,
                    onAddWorker: _openCreateSheet,
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenMargin,
                    0,
                    AppSpacing.screenMargin,
                    AppSpacing.xl,
                  ),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.gutter),
                    itemBuilder: (context, index) {
                      final worker = filtered[index];
                      final isToggling = state.togglingIds.contains(worker.id);
                      return StaggeredListItem(
                        index: index,
                        child: _WorkerTileCard(
                          worker: worker,
                          isToggling: isToggling,
                          onEdit: () => _openEditSheet(worker),
                          onToggleStatus: (nextActive) =>
                              _handleToggleStatus(worker, nextActive),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _WorkerSummaryRow extends StatelessWidget {
  const _WorkerSummaryRow({
    required this.total,
    required this.active,
    required this.inactive,
  });

  final int total;
  final int active;
  final int inactive;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SummaryPill(
            label: 'Total',
            value: '$total',
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryPill(
            label: 'Aktif',
            value: '$active',
            color: AppColors.success,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryPill(
            label: 'Nonaktif',
            value: '$inactive',
            color: AppColors.error,
          ),
        ),
      ],
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gutter,
          vertical: AppSpacing.gutter,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTypography.labelSm(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: AppTypography.headlineMd(color: color).tabular,
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerTileCard extends StatelessWidget {
  const _WorkerTileCard({
    required this.worker,
    required this.isToggling,
    required this.onEdit,
    required this.onToggleStatus,
  });

  final WorkerAccount worker;
  final bool isToggling;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final badgeBackground =
        worker.isActive ? AppColors.successSurface : AppColors.errorSurface;
    final badgeColor = worker.isActive ? AppColors.success : AppColors.error;

    return Card(
      key: Key('worker_card_${worker.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: worker.isActive
                      ? AppColors.secondary
                      : AppColors.textSecondary.withValues(alpha: 0.35),
                  child: Text(
                    worker.initials,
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              worker.name,
                              style: AppTypography.titleSm(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBackground,
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                            ),
                            child: Text(
                              worker.isActive ? 'Aktif' : 'Nonaktif',
                              style: AppTypography.labelSm(color: badgeColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        worker.email,
                        style: AppTypography.labelMd(),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (worker.phone != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          worker.phone!,
                          style: AppTypography.labelSm(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gutter),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                TextButton.icon(
                  key: Key('worker_edit_button_${worker.id}'),
                  onPressed: onEdit,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(
                    CupertinoIcons.pencil,
                    size: 16,
                  ),
                  label: const Text('Ubah Data'),
                ),
                const Spacer(),
                Text(
                  worker.isActive ? 'Akun Aktif' : 'Akun Nonaktif',
                  style: AppTypography.labelMd(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (isToggling)
                  const SizedBox(
                    width: 48,
                    height: 30,
                    child: Center(
                      child: BouncingDotsLoader(
                        dotSize: 5.5,
                        spacing: 4,
                        bounceHeight: 4,
                      ),
                    ),
                  )
                else
                  CupertinoSwitch(
                    key: Key('worker_status_switch_${worker.id}'),
                    value: worker.isActive,
                    activeTrackColor: AppColors.success,
                    onChanged: onToggleStatus,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkersEmptyState extends StatelessWidget {
  const _WorkersEmptyState({
    required this.hasFilterOrSearch,
    required this.onAddWorker,
  });

  final bool hasFilterOrSearch;
  final VoidCallback onAddWorker;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.person_2,
              size: 48,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              hasFilterOrSearch
                  ? 'Worker Tidak Ditemukan'
                  : 'Belum Ada Akun Worker',
              style: AppTypography.titleSm(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              hasFilterOrSearch
                  ? 'Ubah kata kunci pencarian atau filter status untuk melihat worker lainnya.'
                  : 'Tambahkan akun worker agar kasir dapat mulai melayani transaksi di kedai.',
              style: AppTypography.bodyMd(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            if (!hasFilterOrSearch) ...[
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton.icon(
                onPressed: onAddWorker,
                icon: const Icon(CupertinoIcons.add, size: 18),
                label: const Text('Tambah Worker Pertama'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkersErrorState extends StatelessWidget {
  const _WorkersErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.exclamationmark_triangle,
              size: 44,
              color: AppColors.warning,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Gagal Memuat Data Worker',
              style: AppTypography.titleSm(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: AppTypography.bodyMd(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              key: const Key('workers_retry_button'),
              onPressed: onRetry,
              icon: const Icon(CupertinoIcons.refresh, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
