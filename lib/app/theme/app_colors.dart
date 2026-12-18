import 'package:material_ui/material_ui.dart';

class AppColors {
  const AppColors._();

  // Brand & Primary Actions (RoastLedger)
  static const Color primary = Color(0xFF2C1E1A);
  static const Color primaryDark = Color(0xFF130805);
  static const Color secondary = Color(0xFFC67C4E);
  static const Color secondaryDark = Color(0xFF8D4E24);

  // Neutral Surfaces & Canvas (iOS Grouped Light)
  static const Color background = Color(0xFFF2F2F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color secondarySurface = Color(0xFFEFECE9);
  static const Color border = Color(0xFFE5E5EA);

  // Text Hierarchy
  static const Color textPrimary = Color(0xFF1C1C1E);
  static const Color textSecondary = Color(0xFF8E8E93);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Semantic iOS Indicators
  static const Color success = Color(0xFF34C759);
  static const Color warning = Color(0xFFFF9500);
  static const Color error = Color(0xFFFF3B30);
  static const Color info = Color(0xFF007AFF);

  // Semantic Tinted Backgrounds (12% opacity)
  static Color get successSurface => success.withValues(alpha: 0.12);
  static Color get warningSurface => warning.withValues(alpha: 0.12);
  static Color get errorSurface => error.withValues(alpha: 0.12);
  static Color get infoSurface => info.withValues(alpha: 0.12);
}
