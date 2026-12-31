import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';

/// Hirarki tipografi LIMA Coffee berbasis font **Inter** (`google_fonts`).
///
/// Gunakan variasi `numeric*` (dengan [tabularFontFeatures]) untuk seluruh
/// harga (Rp), stok, HPP, margin, dan laporan keuangan agar kolom angka sejajar presisi.
abstract final class AppTypography {
  /// Fitur OpenType wajib untuk angka tabular agar lebar tiap digit seragam.
  static const List<FontFeature> tabularFontFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Judul besar hero / angka ringkasan utama (`28px` Bold).
  static TextStyle get display => GoogleFonts.inter(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 34 / 28,
        letterSpacing: -0.4,
        color: AppColors.textPrimary,
      );

  /// Judul halaman / section utama (`20px` Bold).
  static TextStyle get titleLarge => GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 26 / 20,
        letterSpacing: -0.2,
        color: AppColors.textPrimary,
      );

  /// Judul kartu / header modal / AppBar (`16px` SemiBold).
  static TextStyle get titleMedium => GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 22 / 16,
        letterSpacing: -0.1,
        color: AppColors.textPrimary,
      );

  /// Teks paragraf utama & input form (`15px` Regular).
  static TextStyle get bodyLarge => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 22 / 15,
        color: AppColors.textPrimary,
      );

  /// Teks isi standar & subjudul kartu (`14px` Regular).
  static TextStyle get bodyMedium => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        color: AppColors.textPrimary,
      );

  /// Keterangan sekunder & timestamp (`12px` Regular).
  static TextStyle get caption => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        color: AppColors.textSecondary,
      );

  /// Label field, tab, chip, & tombol ringkas (`13px` SemiBold).
  static TextStyle get label => GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: AppColors.textPrimary,
      );

  // ---- Variasi Angka Tabular (Wajib untuk Nominal & Stok) ----

  /// Angka besar (omzet, total keranjang POS, KPI Beranda — `22px` Bold).
  static TextStyle get numericLarge => GoogleFonts.inter(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 28 / 22,
        letterSpacing: -0.3,
        color: AppColors.textPrimary,
        fontFeatures: tabularFontFeatures,
      );

  /// Angka menengah (harga produk, total HPP, jumlah stok utama — `15px` Bold).
  static TextStyle get numericMedium => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 20 / 15,
        color: AppColors.textPrimary,
        fontFeatures: tabularFontFeatures,
      );

  /// Angka kecil (stok minimum, harga/unit, persentase margin — `13px` SemiBold).
  static TextStyle get numericSmall => GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: AppColors.textPrimary,
        fontFeatures: tabularFontFeatures,
      );

  /// Menghasilkan [TextTheme] lengkap untuk dipasang pada [ThemeData].
  static TextTheme textTheme() {
    return GoogleFonts.interTextTheme().copyWith(
      displaySmall: display,
      titleLarge: titleLarge,
      titleMedium: titleMedium,
      bodyLarge: bodyLarge,
      bodyMedium: bodyMedium,
      bodySmall: caption,
      labelLarge: label,
      labelMedium: label.copyWith(fontSize: 12),
    );
  }
}
