import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

/// Logo resmi LIMA coffee to go dalam bingkai bulat penuh (bukan kotak)
/// dengan border hairline dan bayangan lembut bergaya iOS.
class RoastLedgerLogo extends StatelessWidget {
  const RoastLedgerLogo({
    super.key,
    this.size = 72,
    this.showShadow = true,
  });

  final double size;
  final bool showShadow;

  static const String assetPath = 'assets/images/lima_logo.png';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.border,
          width: size >= 64 ? 1.2 : 0.9,
        ),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: AppColors.primaryDark.withValues(alpha: 0.12),
                  blurRadius: size * 0.24,
                  offset: Offset(0, size * 0.08),
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Padding(
          padding: EdgeInsets.all(size * 0.04),
          child: Image.asset(
            assetPath,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) => Center(
              child: Text(
                'LIMA',
                style: AppTypography.brandWordmark(
                  fontSize: size * 0.22,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ikon cangkir kopi vektor minimal bergaya SF Symbols untuk placeholder menu.
class CoffeeCupGlyph extends StatelessWidget {
  const CoffeeCupGlyph({
    super.key,
    this.size = 28,
    this.color = AppColors.secondaryDark,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CoffeeGlyphPainter(
          cupColor: color,
          accentColor: color.withValues(alpha: 0.72),
        ),
      ),
    );
  }
}

class _CoffeeGlyphPainter extends CustomPainter {
  const _CoffeeGlyphPainter({
    required this.cupColor,
    required this.accentColor,
  });

  final Color cupColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const pad = 0.08;
    final innerW = w * (1 - pad * 2);
    final innerH = h * (1 - pad * 2);
    final left = w * pad;
    final top = h * pad;

    final strokeWidth = (innerW * 0.085).clamp(1.4, 4.2);

    final steamPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 0.85
      ..strokeCap = StrokeCap.round;

    final steam1 = Path()
      ..moveTo(left + innerW * 0.36, top + innerH * 0.30)
      ..quadraticBezierTo(
        left + innerW * 0.30,
        top + innerH * 0.18,
        left + innerW * 0.39,
        top + innerH * 0.08,
      );
    final steam2 = Path()
      ..moveTo(left + innerW * 0.56, top + innerH * 0.28)
      ..quadraticBezierTo(
        left + innerW * 0.62,
        top + innerH * 0.16,
        left + innerW * 0.53,
        top + innerH * 0.05,
      );
    canvas.drawPath(steam1, steamPaint);
    canvas.drawPath(steam2, steamPaint);

    final cupRect = Rect.fromLTWH(
      left + innerW * 0.14,
      top + innerH * 0.38,
      innerW * 0.58,
      innerH * 0.44,
    );
    final cupRRect = RRect.fromRectAndCorners(
      cupRect,
      topLeft: Radius.circular(innerW * 0.07),
      topRight: Radius.circular(innerW * 0.07),
      bottomLeft: Radius.circular(innerW * 0.24),
      bottomRight: Radius.circular(innerW * 0.24),
    );
    canvas.drawRRect(
      cupRRect,
      Paint()
        ..color = cupColor
        ..style = PaintingStyle.fill,
    );

    final handleRect = Rect.fromLTWH(
      cupRect.right - innerW * 0.04,
      cupRect.top + innerH * 0.06,
      innerW * 0.22,
      innerH * 0.26,
    );
    canvas.drawArc(
      handleRect,
      -1.55,
      3.1,
      false,
      Paint()
        ..color = cupColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawLine(
      Offset(left + innerW * 0.16, top + innerH * 0.93),
      Offset(left + innerW * 0.72, top + innerH * 0.93),
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CoffeeGlyphPainter oldDelegate) {
    return oldDelegate.cupColor != cupColor ||
        oldDelegate.accentColor != accentColor;
  }
}
