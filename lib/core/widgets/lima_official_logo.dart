import 'package:material_ui/material_ui.dart';

/// Merender aset logo resmi LIMA coffee to go dengan latar belakang transparan
/// asli (`assets/images/lima_logo_transparent.png`) dalam warna Pure Black
/// (`#000000`) tanpa mengubah proporsi atau tipografi logo resmi.
///
/// Menggunakan PNG transparan siap pakai (bukan `ColorFilter.matrix` runtime)
/// agar 100% stabil di semua GPU Android/iOS/Web tanpa artefak kotak putih
/// maupun overhead `saveLayer`.
class LimaOfficialLogoImage extends StatelessWidget {
  const LimaOfficialLogoImage({
    super.key,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
  });

  static const String assetPath = 'assets/images/lima_logo_transparent.png';

  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
  }
}
