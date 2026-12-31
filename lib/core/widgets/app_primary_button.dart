import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../theme/app_typography.dart';

/// Variasi tampilan tombol aksi pada [AppPrimaryButton].
enum AppButtonVariant {
  /// Tombol utama Deep Espresso (`#291B16`) dengan teks putih.
  primary,

  /// Tombol sekunder Warm Beige (`#EFECE9`) dengan teks utama.
  secondary,

  /// Tombol destruktif Merah iOS (`#FF3B30`) dengan teks putih.
  destructive,
}

/// Tombol aksi standar LIMA Coffee (tinggi `50px`, radius `14px`) dengan
/// dukungan `isLoading`, `icon`, serta varian `primary`, `secondary`, dan `destructive`.
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isFullWidth = true,
  });

  /// Konstruktor praktis untuk varian sekunder (`#EFECE9`).
  const AppPrimaryButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.isFullWidth = true,
  }) : variant = AppButtonVariant.secondary;

  /// Konstruktor praktis untuk varian destruktif (`#FF3B30`).
  const AppPrimaryButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.isFullWidth = true,
  }) : variant = AppButtonVariant.destructive;

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool isFullWidth;

  @override
  Widget build(BuildContext context) {
    final (Color bgColor, Color fgColor) = switch (variant) {
      AppButtonVariant.primary => (AppColors.primary, Colors.white),
      AppButtonVariant.secondary => (
          AppColors.warmBeige,
          AppColors.textPrimary,
        ),
      AppButtonVariant.destructive => (AppColors.danger, Colors.white),
    };

    final button = SizedBox(
      height: 50,
      width: isFullWidth ? double.infinity : null,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          disabledBackgroundColor: bgColor.withValues(alpha: 0.45),
          disabledForegroundColor: fgColor.withValues(alpha: 0.75),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.borderMd,
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: fgColor,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 19, color: fgColor),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 15,
                        color: fgColor,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    return button;
  }
}
