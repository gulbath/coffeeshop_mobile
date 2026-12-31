import 'package:material_ui/material_ui.dart';

import '../../stock/models/ingredient_model.dart';
import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/app_notification_model.dart';

/// Kartu peringatan stok pada `NotificationsScreen`.
///
/// Menampilkan tingkat keparahan (`Kritis` / `Peringatan`), indikator belum dibaca,
/// pesan sisa stok, waktu notifikasi, serta aksi ketuk langsung menuju Quick Restock.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    this.ingredient,
    required this.onTap,
  });

  final AppNotificationModel notification;
  final IngredientModel? ingredient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCritical = notification.severity == NotificationSeverity.critical;
    final badgeBg =
        isCritical ? InventoryColors.criticalBg : InventoryColors.warningBg;
    final badgeFg =
        isCritical ? InventoryColors.criticalText : InventoryColors.warningText;
    final iconData = isCritical
        ? Icons.error_outline_rounded
        : Icons.warning_amber_rounded;

    final isUnread = !notification.isRead;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(InventoryRadii.card),
        child: Ink(
          decoration: BoxDecoration(
            color: InventoryColors.cardSurface,
            borderRadius: BorderRadius.circular(InventoryRadii.card),
            border: Border.all(
              color: isUnread
                  ? (isCritical
                      ? InventoryColors.criticalAccent.withValues(alpha: 0.35)
                      : InventoryColors.warningAccent.withValues(alpha: 0.35))
                  : InventoryColors.cardBorder,
              width: 1,
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Ikon Severity
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(iconData, size: 22, color: badgeFg),
              ),
              const SizedBox(width: 12),

              // Isi Notifikasi
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Baris 1: Judul + Badge Severity + Indikator Belum Dibaca
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              if (isUnread) ...<Widget>[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: InventoryColors.iosBlue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  notification.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: InventoryTextStyles.text(
                                    fontSize: 15,
                                    fontWeight: isUnread
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: InventoryColors.textPrimary,
                                    height: 20 / 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius:
                                BorderRadius.circular(InventoryRadii.pill),
                          ),
                          child: Text(
                            notification.severity.label,
                            style: InventoryTextStyles.badge(color: badgeFg),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Pesan
                    Text(
                      notification.message,
                      style: InventoryTextStyles.text(
                        fontSize: 13,
                        color: InventoryColors.textSecondary,
                        height: 18 / 13,
                        tabular: true,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Hairline Divider
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: InventoryColors.hairlineDivider,
                    ),
                    const SizedBox(height: 10),

                    // Footer: Waktu + Aksi Restok Cepat
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          InventoryFormatters.shortDateTime(
                            notification.createdAt,
                          ),
                          style: InventoryTextStyles.numericSecondary(
                            fontSize: 12,
                          ),
                        ),
                        if (ingredient != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 16,
                                color: InventoryColors.safeText,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Restok Cepat',
                                style: InventoryTextStyles.text(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: InventoryColors.safeText,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
