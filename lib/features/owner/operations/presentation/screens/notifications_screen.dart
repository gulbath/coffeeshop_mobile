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

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(operationsControllerProvider.notifier).loadNotifications();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(operationsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (state.unreadNotificationsCount > 0)
            TextButton(
              key: const Key('notifications_mark_all_read'),
              onPressed: () => ref
                  .read(operationsControllerProvider.notifier)
                  .markAllNotificationsRead(),
              child: const Text('Baca Semua'),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () => ref
              .read(operationsControllerProvider.notifier)
              .loadNotifications(),
          child: state.isLoading && state.notifications.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.screenMargin),
                  child: SkeletonListView(itemCount: 4),
                )
              : state.errorMessage != null && state.notifications.isEmpty
                  ? ErrorRetryView(
                      message: state.errorMessage!,
                      onRetry: () => ref
                          .read(operationsControllerProvider.notifier)
                          .loadNotifications(),
                    )
                  : state.notifications.isEmpty
                      ? const EmptyState(
                          icon: CupertinoIcons.bell_slash,
                          title: 'Tidak Ada Notifikasi',
                          subtitle:
                              'Peringatan stok menipis dan pemberitahuan penting kedai akan muncul di sini.',
                        )
                      : ListView.separated(
                          padding:
                              const EdgeInsets.all(AppSpacing.screenMargin),
                          itemCount: state.notifications.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.gutter),
                          itemBuilder: (context, index) {
                            final item = state.notifications[index];
                            final isLowStock = item.type == 'low_stock';
                            return StaggeredListItem(
                              index: index,
                              child: Card(
                                key: Key('notification_card_${item.id}'),
                              color: item.isRead
                                  ? AppColors.surface
                                  : AppColors.warningSurface
                                      .withValues(alpha: 0.4),
                              child: InkWell(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.card),
                                onTap: item.isRead
                                    ? null
                                    : () => ref
                                        .read(
                                          operationsControllerProvider.notifier,
                                        )
                                        .markNotificationRead(item.id),
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        isLowStock
                                            ? CupertinoIcons
                                                .exclamationmark_triangle_fill
                                            : CupertinoIcons.bell_fill,
                                        size: 20,
                                        color: isLowStock
                                            ? AppColors.warning
                                            : AppColors.info,
                                      ),
                                      const SizedBox(width: AppSpacing.gutter),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.title,
                                                    style:
                                                        AppTypography.titleSm(),
                                                  ),
                                                ),
                                                if (!item.isRead)
                                                  const StatusBadge(
                                                    label: 'Baru',
                                                    tone: StatusBadgeTone.error,
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.body,
                                              style: AppTypography.bodyMd(),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              FormatRupiah.formatDateTime(
                                                item.createdAt,
                                              ),
                                              style: AppTypography.labelSm(
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }
}
