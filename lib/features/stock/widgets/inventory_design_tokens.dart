import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/core_widgets.dart';
import '../models/ingredient_model.dart';

/// Adapter token desain untuk modul Katalog, Resep & Inventaris (Anggota 2).
///
/// Sudah tersambung ke Design System resmi `lib/core/` (`AppColors`, `AppRadius`,
/// `AppFormatters`) sembari mempertahankan tampilan UI yang identik dengan desain Figma LIMA.
abstract final class InventoryColors {
  // Permukaan & Garis (terhubung ke AppColors)
  static const Color canvas = AppColors.background;
  static const Color cardSurface = AppColors.surface;
  static const Color cardBorder = AppColors.border;
  static const Color hairlineDivider = Color(0xFFEBEBF0);
  static const Color inputBorder = Color(0xFFE5E5EA);
  static const Color segmentActiveBorder = Color(0x99E0E0E5);

  // Brand LIMA Coffee (terhubung ke AppColors)
  static const Color primaryEspresso = AppColors.primary;
  static const Color warmBeige = AppColors.warmBeige;
  static const Color warmBeigeBorder = AppColors.warmBeigeBorder;
  static const Color warmIconBrown = AppColors.roastedBrown;

  // Teks & Aksi iOS (dipertahankan persis sesuai Figma)
  static const Color textPrimary = Color(0xFF1C1C1E);
  static const Color textSecondary = Color(0xFF67676B);
  static const Color iosBlue = AppColors.infoText;
  static const Color iosBlueBg = AppColors.infoSoft;

  // Semantik Status Stok (terhubung ke AppColors)
  static const Color safeAccent = AppColors.success;
  static const Color safeText = AppColors.successText;
  static const Color safeBg = Color(0xFFE8F8EE);

  static const Color warningAccent = AppColors.warning;
  static const Color warningText = AppColors.warningText;
  static const Color warningBg = Color(0xFFFFF4E5);

  static const Color criticalAccent = AppColors.danger;
  static const Color criticalText = Color(0xFFD70015);
  static const Color criticalBg = Color(0xFFFDECEC);
}

/// Konstanta radius & spasi (terhubung ke [AppRadius]).
abstract final class InventoryRadii {
  static const double card = AppRadius.lg;
  static const double input = AppRadius.md;
  static const double segmentContainer = AppRadius.md;
  static const double segmentThumb = AppRadius.sm;
  static const double sheet = 22;
  static const double pill = AppRadius.pill;
}

/// Helper tipografi berbasis `Instrument Sans` (sesuai desain Figma LIMA Coffee)
/// dengan `AppTypography.tabularFontFeatures` wajib untuk seluruh angka & nominal.
abstract final class InventoryTextStyles {
  static TextStyle text({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = InventoryColors.textPrimary,
    double? height,
    bool tabular = false,
  }) {
    return GoogleFonts.instrumentSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      fontFeatures: tabular ? AppTypography.tabularFontFeatures : null,
    );
  }

  static TextStyle navTitle() => text(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: InventoryColors.textPrimary,
        height: 24 / 18,
      );

  static TextStyle navAction({Color color = InventoryColors.iosBlue}) => text(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: color,
        height: 20 / 15,
      );

  static TextStyle cardTitle() => text(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: InventoryColors.textPrimary,
        height: 20 / 15,
      );

  static TextStyle numericPrimary({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w700,
    Color color = InventoryColors.textPrimary,
  }) =>
      text(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: 20 / fontSize,
        tabular: true,
      );

  static TextStyle numericSecondary({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w400,
    Color color = InventoryColors.textSecondary,
  }) =>
      text(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: 18 / fontSize,
        tabular: true,
      );

  static TextStyle badge({required Color color}) => text(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: color,
        height: 15 / 12,
        tabular: true,
      );
}

/// Helper pemformatan angka, Rupiah, kuantitas stok, dan tanggal lokal Indonesia
/// (mendelegasikan ke [AppFormatters] di `lib/core/utils/formatters.dart` agar bebas `LocaleDataException`).
abstract final class InventoryFormatters {
  /// Memformat angka dengan pemisah ribuan Indonesia (contoh: `2.500` atau `12.5`).
  static String number(double value) => formatStock(value, '');

  /// Memformat nominal Rupiah (contoh: `Rp 280`, `Rp 28.000`, `-Rp 2.500`).
  static String rupiah(double amount, {bool withDecimals = false}) {
    if (withDecimals && amount != amount.roundToDouble()) {
      final isNegative = amount < 0;
      final formatted = formatStock(amount.abs(), '');
      return isNegative ? '-Rp $formatted' : 'Rp $formatted';
    }
    return formatRupiah(amount);
  }

  /// Memformat kuantitas beserta satuannya (contoh: `2.500 gr`).
  static String quantity(double value, IngredientUnit unit) {
    return formatStock(value, unit.label);
  }

  /// Memformat harga modal per satuan (contoh: `Rp 280 / gr`).
  static String costPerUnit(double cost, IngredientUnit unit) {
    return '${rupiah(cost, withDecimals: cost < 100)} / ${unit.label}';
  }

  /// Memformat waktu singkat untuk riwayat mutasi & notifikasi (aman tanpa locale init).
  static String shortDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final local = dateTime.toLocal();
    final timeStr =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

    final isToday =
        now.year == local.year && now.month == local.month && now.day == local.day;
    if (isToday) return 'Hari ini, $timeStr';

    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = yesterday.year == local.year &&
        yesterday.month == local.month &&
        yesterday.day == local.day;
    if (isYesterday) return 'Kemarin, $timeStr';

    return formatDateTimeId(local);
  }

  /// Parsing angka fleksibel dari input pengguna (mendukung koma maupun titik desimal).
  static double? parseNumber(String raw) {
    final cleaned = raw.trim().replaceAll(' ', '');
    if (cleaned.isEmpty) return null;

    if (cleaned.contains(',') && cleaned.contains('.')) {
      return double.tryParse(cleaned.replaceAll('.', '').replaceAll(',', '.'));
    }
    if (cleaned.contains(',')) {
      return double.tryParse(cleaned.replaceAll(',', '.'));
    }
    return double.tryParse(cleaned);
  }
}

/// Helper visual status stok (warna badge, warna teks, label lengkap sesuai Figma).
extension StockStatusVisual on StockStatus {
  String get badgeLabel => switch (this) {
        StockStatus.safe => 'Stok Aman',
        StockStatus.low => 'Stok Menipis',
        StockStatus.outOfStock => 'Stok Habis',
      };

  Color get badgeBg => switch (this) {
        StockStatus.safe => InventoryColors.safeBg,
        StockStatus.low => InventoryColors.warningBg,
        StockStatus.outOfStock => InventoryColors.criticalBg,
      };

  Color get badgeText => switch (this) {
        StockStatus.safe => InventoryColors.safeText,
        StockStatus.low => InventoryColors.warningText,
        StockStatus.outOfStock => InventoryColors.criticalText,
      };
}

/// Dekorasi standar input field bergaya iOS 18.
InputDecoration buildInventoryInputDecoration({
  required String hintText,
  String? prefixText,
  String? suffixText,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    hintText: hintText,
    hintStyle: InventoryTextStyles.text(
      fontSize: 15,
      color: InventoryColors.textSecondary,
    ),
    prefixText: prefixText,
    prefixStyle: InventoryTextStyles.numericSecondary(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: InventoryColors.textSecondary,
    ),
    suffixText: suffixText,
    suffixStyle: InventoryTextStyles.numericSecondary(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: InventoryColors.textSecondary,
    ),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: InventoryColors.cardSurface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(InventoryRadii.input),
      borderSide: const BorderSide(color: InventoryColors.inputBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(InventoryRadii.input),
      borderSide: const BorderSide(color: InventoryColors.inputBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(InventoryRadii.input),
      borderSide: const BorderSide(
        color: InventoryColors.primaryEspresso,
        width: 1.4,
      ),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(InventoryRadii.input),
      borderSide: const BorderSide(color: InventoryColors.criticalAccent),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(InventoryRadii.input),
      borderSide: const BorderSide(
        color: InventoryColors.criticalAccent,
        width: 1.4,
      ),
    ),
  );
}
