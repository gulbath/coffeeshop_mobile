import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';

/// Indikator loading bergaya Bouncing Dots halus dengan kurva ease-out
/// dan jeda stagger antar titik, dibungkus [RepaintBoundary] agar bebas lag.
class BouncingDotsLoader extends StatefulWidget {
  const BouncingDotsLoader({
    super.key,
    this.color = AppColors.primary,
    this.dotSize = 8,
    this.spacing = 6,
    this.bounceHeight,
    this.dotCount = 3,
  });

  /// Preset ringkas untuk di dalam tombol (ElevatedButton / OutlinedButton).
  const BouncingDotsLoader.button({
    super.key,
    this.color = AppColors.textOnPrimary,
  })  : dotSize = 6.5,
        spacing = 5,
        bounceHeight = 5.5,
        dotCount = 3;

  final Color color;
  final double dotSize;
  final double spacing;
  final double? bounceHeight;
  final int dotCount;

  @override
  State<BouncingDotsLoader> createState() => _BouncingDotsLoaderState();
}

class _BouncingDotsLoaderState extends State<BouncingDotsLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _bounceProgressForDot(int index) {
    // Stagger fase tiap titik (~18% siklus) lalu easing ease-out saat naik & turun.
    final phaseShift = index * 0.18;
    final t = (_controller.value - phaseShift) % 1.0;
    const activeWindow = 0.56;
    if (t < 0 || t > activeWindow) return 0;

    final local = t / activeWindow; // 0.0 -> 1.0
    if (local <= 0.5) {
      return AppMotion.easeOut.transform(local * 2.0);
    }
    return 1.0 - AppMotion.easeOut.transform((local - 0.5) * 2.0);
  }

  @override
  Widget build(BuildContext context) {
    final maxBounce = widget.bounceHeight ?? (widget.dotSize * 0.8);

    return RepaintBoundary(
      child: SizedBox(
        height: widget.dotSize + maxBounce,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (int i = 0; i < widget.dotCount; i++) ...[
                  _buildDot(i, maxBounce),
                  if (i != widget.dotCount - 1)
                    SizedBox(width: widget.spacing),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildDot(int index, double maxBounce) {
    final progress = _bounceProgressForDot(index);
    final dy = -progress * maxBounce;
    final scale = 0.88 + (0.20 * math.sin(progress * math.pi / 2));
    final opacity = 0.45 + (0.55 * progress);

    return Transform.translate(
      offset: Offset(0, dy),
      child: Transform.scale(
        scale: scale,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Container(
            width: widget.dotSize,
            height: widget.dotSize,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
