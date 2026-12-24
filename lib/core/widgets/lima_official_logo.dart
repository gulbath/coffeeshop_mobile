import 'package:material_ui/material_ui.dart';

/// Merender aset logo resmi LIMA coffee to go (`assets/images/lima_logo.png`)
/// dalam warna Pure Black (`#000000`) dengan latar putih diubah menjadi
/// transparan secara halus (luminance-to-alpha), sehingga menyatu sempurna
/// pada latar Soft Lavender Gray (`#F3F2F6`) maupun Pure White (`#FFFFFF`)
/// tanpa mengubah proporsi atau tipografi logo resmi.
class LimaOfficialLogoImage extends StatelessWidget {
  const LimaOfficialLogoImage({
    super.key,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
  });

  static const String assetPath = 'assets/images/lima_logo.png';

  /// Mengubah piksel putih menjadi transparan penuh dan piksel hitam tetap
  /// Pure Black (`#000000`) dengan anti-aliasing tepi yang halus.
  static const ColorFilter pureBlackTransparentFilter = ColorFilter.matrix(
    <double>[
      0, 0, 0, 0, 0,
      0, 0, 0, 0, 0,
      0, 0, 0, 0, 0,
      -0.299, -0.587, -0.114, 0, 255,
    ],
  );

  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return ColorFiltered(
      colorFilter: pureBlackTransparentFilter,
      child: Image.asset(
        assetPath,
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
  }
}
