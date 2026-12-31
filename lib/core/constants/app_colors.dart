import 'package:material_ui/material_ui.dart';

/// Palet warna resmi Design System LIMA Coffee (Apple iOS 18 Minimalis & Clean).
///
/// Seluruh modul fitur wajib menggunakan konstanta di file ini agar tampilan
/// konsisten di seluruh aplikasi tanpa warna hardcoded duplikat.
abstract final class AppColors {
  // ---- Permukaan & Garis ----

  /// Background kanvas utama halaman (`#F4F4F8`).
  static const Color background = Color(0xFFF4F4F8);

  /// Permukaan kartu, modal, dan input field (`#FFFFFF`).
  static const Color surface = Color(0xFFFFFFFF);

  /// Hairline border & divider 1px tanpa drop shadow tebal (`#E8E8EE`).
  static const Color border = Color(0xFFE8E8EE);

  /// Alias hairline divider yang selaras dengan [border].
  static const Color divider = Color(0xFFE8E8EE);

  // ---- Brand LIMA Coffee ----

  /// Warna primer & tombol utama: Deep Espresso (`#291B16`).
  static const Color primary = Color(0xFF291B16);

  /// Aksen container ikon & permukaan lembut: Warm Beige (`#EFECE9`).
  static const Color warmBeige = Color(0xFFEFECE9);

  /// Border lembut untuk container berlatar [warmBeige].
  static const Color warmBeigeBorder = Color(0xFFE0D8D0);

  /// Aksen ikon & sorotan hangat: Roasted Brown (`#7D4825`).
  static const Color roastedBrown = Color(0xFF7D4825);

  // ---- Teks ----

  /// Teks utama kontras tinggi (`#1A1311`).
  static const Color textPrimary = Color(0xFF1A1311);

  /// Teks sekunder / subjudul (`#6E6E73`).
  static const Color textSecondary = Color(0xFF6E6E73);

  /// Teks placeholder & muted (`#AEAEB2`).
  static const Color textMuted = Color(0xFFAEAEB2);

  // ---- Semantik iOS ----

  /// Status sukses / stok aman / aktif (`#34C759`).
  static const Color success = Color(0xFF34C759);

  /// Latar lembut status sukses (`#EAF9EE`).
  static const Color successSoft = Color(0xFFEAF9EE);

  /// Teks kontras tinggi di atas [successSoft].
  static const Color successText = Color(0xFF166E32);

  /// Status peringatan / stok menipis (`#FF9500`).
  static const Color warning = Color(0xFFFF9500);

  /// Latar lembut status peringatan (`#FFF5E5`).
  static const Color warningSoft = Color(0xFFFFF5E5);

  /// Teks kontras tinggi di atas [warningSoft].
  static const Color warningText = Color(0xFFA85300);

  /// Status bahaya / stok habis / destruktif (`#FF3B30`).
  static const Color danger = Color(0xFFFF3B30);

  /// Latar lembut status bahaya (`#FFEBEA`).
  static const Color dangerSoft = Color(0xFFFFEBEA);

  /// Teks kontras tinggi di atas [dangerSoft].
  static const Color dangerText = Color(0xFFC91D14);

  /// Status info / aksi tautan iOS (`#007AFF`).
  static const Color info = Color(0xFF007AFF);

  /// Latar lembut status info (`#E8F2FF`).
  static const Color infoSoft = Color(0xFFE8F2FF);

  /// Teks kontras tinggi di atas [infoSoft].
  static const Color infoText = Color(0xFF0066D6);

  /// Latar lembut status netral / nonaktif.
  static const Color neutralSoft = Color(0xFFEFECE9);
}
