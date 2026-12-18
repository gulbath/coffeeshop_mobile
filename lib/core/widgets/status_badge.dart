import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';

enum StatusBadgeTone {
  success,
  warning,
  error,
  info,
  neutral,
  primary,
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final StatusBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusBadgeTone.success => (AppColors.successSurface, AppColors.success),
      StatusBadgeTone.warning => (AppColors.warningSurface, AppColors.warning),
      StatusBadgeTone.error => (AppColors.errorSurface, AppColors.error),
      StatusBadgeTone.info => (AppColors.infoSurface, AppColors.info),
      StatusBadgeTone.primary => (
          AppColors.secondarySurface,
          AppColors.primary,
        ),
      StatusBadgeTone.neutral => (
          AppColors.background,
          AppColors.textSecondary,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTypography.labelSm(color: fg),
          ),
        ],
      ),
    );
  }
}
