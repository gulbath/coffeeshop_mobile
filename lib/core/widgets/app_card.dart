import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';

/// Kartu permukaan standar LIMA Coffee (putih `#FFFFFF`, hairline border 1px `#E8E8EE`,
/// radius `16px`, tanpa drop shadow tebal) dengan opsional [onTap] ink feedback halus.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.card,
    this.margin,
    this.onTap,
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.borderRadius = AppRadius.borderLg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color borderColor;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: backgroundColor,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor, width: 1),
    );

    Widget content = onTap == null
        ? Container(
            decoration: decoration,
            padding: padding,
            child: child,
          )
        : Material(
            color: Colors.transparent,
            borderRadius: borderRadius,
            child: InkWell(
              onTap: onTap,
              borderRadius: borderRadius,
              splashColor: AppColors.warmBeige.withValues(alpha: 0.65),
              highlightColor: AppColors.warmBeige.withValues(alpha: 0.4),
              child: Ink(
                decoration: decoration,
                padding: padding,
                child: child,
              ),
            ),
          );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }
    return content;
  }
}
