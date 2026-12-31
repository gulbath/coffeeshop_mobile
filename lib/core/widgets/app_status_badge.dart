import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../theme/app_typography.dart';

/// Varian semantik warna untuk [AppStatusBadge].
enum AppBadgeVariant {
  /// Hijau iOS (Aktif, Tersedia, Aman).
  success,

  /// Oranye iOS (Menipis, Peringatan).
  warning,

  /// Merah iOS (Habis, Kritis).
  danger,

  /// Netral Warm Beige (Nonaktif, Arsip).
  neutral,

  /// Biru iOS (Info).
  info,
}

/// Pill badge semantik untuk menampilkan status (Aktif, Nonaktif, Aman, Menipis, Habis).
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    super.key,
    required this.label,
    this.variant = AppBadgeVariant.neutral,
    this.icon,
  });

  const AppStatusBadge.success({
    super.key,
    required this.label,
    this.icon,
  }) : variant = AppBadgeVariant.success;

  const AppStatusBadge.warning({
    super.key,
    required this.label,
    this.icon,
  }) : variant = AppBadgeVariant.warning;

  const AppStatusBadge.danger({
    super.key,
    required this.label,
    this.icon,
  }) : variant = AppBadgeVariant.danger;

  const AppStatusBadge.neutral({
    super.key,
    required this.label,
    this.icon,
  }) : variant = AppBadgeVariant.neutral;

  final String label;
  final AppBadgeVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (Color bgColor, Color fgColor) = switch (variant) {
      AppBadgeVariant.success => (AppColors.successSoft, AppColors.successText),
      AppBadgeVariant.warning => (AppColors.warningSoft, AppColors.warningText),
      AppBadgeVariant.danger => (AppColors.dangerSoft, AppColors.dangerText),
      AppBadgeVariant.neutral => (
          AppColors.neutralSoft,
          AppColors.textSecondary,
        ),
      AppBadgeVariant.info => (AppColors.infoSoft, AppColors.infoText),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.borderPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fgColor),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: AppTypography.label.copyWith(
              fontSize: 12,
              height: 15 / 12,
              color: fgColor,
              fontFeatures: AppTypography.tabularFontFeatures,
            ),
          ),
        ],
      ),
    );
  }
}
