import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../stock/providers/stock_providers.dart';
import '../../stock/widgets/inventory_design_tokens.dart';
import '../../stock/widgets/stock_update_sheet.dart';
import '../models/app_notification_model.dart';
import '../providers/notification_providers.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_empty_state.dart';

/// Layar utama modul Notifikasi Peringatan Stok & Quick Restock (Fase 6 — LIMA Coffee).
///
/// - **Empty State**: Persis mengikuti desain Figma `Notifikasi` (`6:1858`).
/// - **Alert List State**: Daftar kartu peringatan terurut terbaru, tombol
///   `Tandai Semua Dibaca`, indikator belum dibaca, dan ketuk kartu langsung
///   membuka Bottom Sheet Restock Cepat dari modul `stock`.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({
    super.key,
    this.showBackButton,
    this.onBackTap,
  });

  /// Mengontrol tampilan tombol kembali di kiri top bar.
  /// Jika `null`, otomatis tampil ketika `Navigator.canPop(context)` bernilai `true`.
  final bool? showBackButton;
  final VoidCallback? onBackTap;

  Future<void> _handleNotificationTap(
    BuildContext context,
    WidgetRef ref,
    AppNotificationModel notification,
  ) async {
    if (!notification.isRead) {
      await ref.read(notificationsProvider.notifier).markAsRead(notification.id);
    }

    if (!context.mounted) return;
    final ingredient = ref.read(ingredientMapProvider)[notification.ingredientId];
    if (ingredient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'Data bahan baku terkait tidak ditemukan di inventaris.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
      return;
    }

    await showStockUpdateSheet(
      context,
      ingredient: ingredient,
      initialMode: StockUpdateMode.restock,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final ingredientMap = ref.watch(ingredientMapProvider);
    final canPop = showBackButton ?? Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: InventoryColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            // Top Navigation Bar (sesuai Figma `6:1859`)
            _NotificationsTopBar(
              showBackButton: canPop,
              onBackTap: onBackTap ?? () => Navigator.of(context).maybePop(),
            ),

            // Konten Utama: Empty State atau Alert List State
            Expanded(
              child: notificationsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator.adaptive(),
                ),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Gagal memuat notifikasi: $err',
                      textAlign: TextAlign.center,
                      style: InventoryTextStyles.text(
                        color: InventoryColors.criticalText,
                      ),
                    ),
                  ),
                ),
                data: (notifications) {
                  if (notifications.isEmpty) {
                    return const NotificationEmptyState();
                  }

                  return Column(
                    children: <Widget>[
                      // Action Bar: Jumlah Belum Dibaca + "Tandai Semua Dibaca"
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              unreadCount > 0
                                  ? '$unreadCount belum dibaca'
                                  : 'Semua sudah dibaca',
                              style: InventoryTextStyles.numericSecondary(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: unreadCount == 0
                                  ? null
                                  : () => ref
                                      .read(notificationsProvider.notifier)
                                      .markAllAsRead(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.done_all_rounded,
                                      size: 16,
                                      color: unreadCount == 0
                                          ? InventoryColors.textSecondary
                                              .withValues(alpha: 0.5)
                                          : InventoryColors.iosBlue,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Tandai Semua Dibaca',
                                      style: InventoryTextStyles.text(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: unreadCount == 0
                                            ? InventoryColors.textSecondary
                                                .withValues(alpha: 0.5)
                                            : InventoryColors.iosBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Daftar Kartu Peringatan Terurut Terbaru
                      Expanded(
                        child: RefreshIndicator(
                          color: InventoryColors.primaryEspresso,
                          onRefresh: () =>
                              ref.read(notificationsProvider.notifier).refresh(),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: notifications.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final notification = notifications[index];
                              return NotificationCard(
                                notification: notification,
                                ingredient:
                                    ingredientMap[notification.ingredientId],
                                onTap: () => _handleNotificationTap(
                                  context,
                                  ref,
                                  notification,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationsTopBar extends StatelessWidget {
  const _NotificationsTopBar({
    required this.showBackButton,
    required this.onBackTap,
  });

  final bool showBackButton;
  final VoidCallback onBackTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            if (showBackButton)
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onBackTap,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 19,
                      color: InventoryColors.textPrimary,
                    ),
                  ),
                ),
              ),
            Center(
              child: Text(
                'Notifikasi',
                style: InventoryTextStyles.navTitle(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
