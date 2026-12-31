import 'package:material_ui/material_ui.dart';

/// Skala spasi & padding standar LIMA Coffee (grid 4pt gaya iOS 18).
abstract final class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;

  /// Padding horizontal standar setiap layar (`16px` kiri & kanan).
  static const EdgeInsets pageHorizontal =
      EdgeInsets.symmetric(horizontal: lg);

  /// Padding standar konten halaman (`16px` di semua sisi).
  static const EdgeInsets page = EdgeInsets.all(lg);

  /// Padding standar halaman dengan ruang bawah lebih lega untuk list scrollable.
  static const EdgeInsets listPage = EdgeInsets.fromLTRB(lg, sm, lg, xxl);

  /// Padding internal standar untuk [AppCard].
  static const EdgeInsets card = EdgeInsets.all(lg);

  /// Padding standar untuk konten Bottom Sheet.
  static const EdgeInsets bottomSheet = EdgeInsets.fromLTRB(lg, md, lg, xxl);
}

/// Konstanta sudut membulat (squircle/rounded) LIMA Coffee.
abstract final class AppRadius {
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 16.0;
  static const double xl = 18.0;
  static const double pill = 999.0;

  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderPill =
      BorderRadius.all(Radius.circular(pill));

  static const BorderRadius sheetTop = BorderRadius.vertical(
    top: Radius.circular(xl),
  );
}
