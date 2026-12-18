import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Tipografi RoastLedger bergaya Apple iOS Human Interface Guidelines (SF Pro / Inter).
/// Base style di-cache sekali agar tidak memicu alokasi font berulang saat scroll.
class AppTypography {
  const AppTypography._();

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  static const List<String> _iosFontFallback = [
    '.AppleSystemUIFont',
    'SF Pro Text',
    'SF Pro Display',
    '-apple-system',
    'BlinkMacSystemFont',
    'Inter',
    'sans-serif',
  ];

  static TextStyle? _cachedBase;
  static TextStyle? _cachedBrandBase;

  static TextStyle get _brandBase {
    return _cachedBrandBase ??= GoogleFonts.unbounded(
      fontWeight: FontWeight.w800,
    );
  }

  /// Tipografi wordmark khusus merek "LIMA" — tegas, geometris, dan estetik.
  static TextStyle brandWordmark({
    double fontSize = 26,
    double? letterSpacing,
    Color color = AppColors.primary,
  }) =>
      _brandBase.copyWith(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: letterSpacing ?? (fontSize * 0.11),
        height: 1.15,
        color: color,
      );

  static TextStyle get _base {
    if (_cachedBase != null) return _cachedBase!;
    final isApplePlatform = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (isApplePlatform) {
      _cachedBase = const TextStyle(
        fontFamily: '.AppleSystemUIFont',
        fontFamilyFallback: _iosFontFallback,
      );
    } else {
      _cachedBase = GoogleFonts.inter().copyWith(
        fontFamilyFallback: _iosFontFallback,
      );
    }
    return _cachedBase!;
  }

  // iOS Large Title (34pt Bold, tight Apple tracking)
  static TextStyle displayLg({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 41 / 34,
        letterSpacing: -0.45,
        color: color,
      );

  // iOS Title 1 (28pt Bold)
  static TextStyle displayLgMobile({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 34 / 28,
        letterSpacing: -0.38,
        color: color,
      );

  static TextStyle headlineLg({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 34 / 28,
        letterSpacing: -0.36,
        color: color,
      );

  // iOS Title 2 (22pt SemiBold)
  static TextStyle headlineMd({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 28 / 22,
        letterSpacing: -0.26,
        color: color,
      );

  // iOS Headline (17pt SemiBold, -0.41 tracking)
  static TextStyle titleSm({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        height: 22 / 17,
        letterSpacing: -0.35,
        color: color,
      );

  // iOS Body (17pt Regular)
  static TextStyle bodyLg({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w400,
        height: 22 / 17,
        letterSpacing: -0.35,
        color: color,
      );

  // iOS Subhead / Callout (15pt Regular)
  static TextStyle bodyMd({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 20 / 15,
        letterSpacing: -0.22,
        color: color,
      );

  // iOS Subhead SemiBold (15pt SemiBold)
  static TextStyle labelLg({Color color = AppColors.textPrimary}) =>
      _base.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 20 / 15,
        letterSpacing: -0.22,
        color: color,
      );

  // iOS Footnote (13pt Medium)
  static TextStyle labelMd({Color color = AppColors.textSecondary}) =>
      _base.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 18 / 13,
        letterSpacing: -0.08,
        color: color,
      );

  // iOS Caption 2 (11pt Medium)
  static TextStyle labelSm({Color color = AppColors.textSecondary}) =>
      _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 13 / 11,
        letterSpacing: 0.06,
        color: color,
      );

  static TextTheme get textTheme => TextTheme(
        displayLarge: displayLg(),
        headlineLarge: headlineLg(),
        headlineMedium: headlineMd(),
        titleSmall: titleSm(),
        bodyLarge: bodyLg(),
        bodyMedium: bodyMd(),
        labelLarge: labelLg(),
        labelMedium: labelMd(),
        labelSmall: labelSm(),
      );
}

extension TabularTextStyleX on TextStyle {
  TextStyle get tabular => copyWith(
        fontFeatures: AppTypography.tabularFeatures,
      );
}
