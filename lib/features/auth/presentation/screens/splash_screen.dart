import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/bootstrap/app_bootstrap_provider.dart';
import '../../../../core/widgets/lima_official_logo.dart';
import '../providers/auth_controller.dart';
import '../providers/auth_state.dart';
import '../providers/splash_gate_provider.dart';

/// Animated Splash Screen — LIMA Coffee to Go (Premium Cupertino Minimalist).
///
/// Aturan visual & perilaku:
/// - Latar penuh Soft Lavender Gray (`#F3F2F6`) dengan SafeArea, bersih,
///   simetris, tanpa tombol, menu, indikator loading, form, atau tagline.
/// - Logo resmi LIMA coffee to go berwarna Pure Black (`#000000`) menyatu
///   transparan pada latar `#F3F2F6`.
/// - Urutan animasi per elemen (3.20 detik total, 60fps transform + opacity):
///   - 0.20–0.85s: Huruf "L" splash dari kiri dengan overshoot elastis lembut.
///   - 0.60–1.20s: Huruf "I" jatuh dari atas dengan bantalan (cushion settle).
///   - 1.00–1.60s: Huruf "M" membesar dari titik tengah dengan overshoot ringan.
///   - 1.40–2.05s: Huruf "A" (+ aksen) splash dari kanan dengan overshoot lembut.
///   - 1.85–2.45s: Teks "coffee to go" melangkah masuk dari kiri-bawah.
///   - 2.45–3.20s: Logo tampil utuh & stabil lalu transisi fade lembut ke Login
///     atau halaman utama sesuai hasil validasi sesi.
/// - Mendukung reduced motion (`MediaQuery.disableAnimationsOf(context)`).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const Color surfaceColor = Color(0xFFF3F2F6);
  static const Duration totalDuration = Duration(milliseconds: 3200);
  static const double _totalSeconds = 3.20;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _sessionCheckTriggered = false;
  bool _animationFinished = false;
  bool _reducedMotion = false;
  bool _hasCompletedGate = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SplashScreen.totalDuration,
    )..addStatusListener(_handleAnimationStatus);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _triggerSessionCheck();
      _tryCompleteSplashGate();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    _reducedMotion = disableAnimations;

    if (disableAnimations) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 1.0;
      _animationFinished = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _tryCompleteSplashGate();
      });
    } else if (!_animationFinished && !_controller.isAnimating) {
      _controller.forward(from: 0.0);
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _animationFinished = true;
      _tryCompleteSplashGate();
    }
  }

  void _triggerSessionCheck() {
    if (_sessionCheckTriggered) return;
    _sessionCheckTriggered = true;
    unawaited(_waitBootstrapAndCheckSession());
  }

  Future<void> _waitBootstrapAndCheckSession() async {
    try {
      await ref.read(appBootstrapFutureProvider);
    } catch (_) {
      // Tetap lanjutkan pemeriksaan sesi lokal walau inisialisasi cloud gagal.
    }
    if (!mounted) return;
    final authState = ref.read(authControllerProvider);
    if (authState.status == AuthStatus.unknown) {
      await ref.read(authControllerProvider.notifier).checkSession();
    }
    if (mounted) {
      _tryCompleteSplashGate();
    }
  }

  void _tryCompleteSplashGate() {
    if (!mounted || _hasCompletedGate) return;
    final authStatus = ref.read(authControllerProvider).status;
    if ((_animationFinished || _reducedMotion) &&
        authStatus != AuthStatus.unknown) {
      _hasCompletedGate = true;
      ref.read(splashGateProvider.notifier).markCompleted();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (next.status != AuthStatus.unknown) {
        _tryCompleteSplashGate();
      }
    });

    return Scaffold(
      key: const Key('lima_splash_screen'),
      backgroundColor: SplashScreen.surfaceColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Semantics(
              label: 'LIMA coffee to go',
              image: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 232),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _reducedMotion
                      ? const LimaOfficialLogoImage(
                          key: Key('splash_logo_static'),
                        )
                      : _AnimatedLimaLogo(animation: _controller),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedLimaLogo extends StatelessWidget {
  const _AnimatedLimaLogo({required this.animation});

  final Animation<double> animation;

  static const Curve _easeSoftSpring = Cubic(0.22, 1.0, 0.36, 1.0);

  // Masker proporsi presisi pada aset resmi 1080x1080 LIMA coffee to go
  static const Rect _clipL = Rect.fromLTRB(0.0, 0.0, 0.345, 0.613);
  static const Rect _clipI = Rect.fromLTRB(0.345, 0.0, 0.4287, 0.613);
  static const Rect _clipM = Rect.fromLTRB(0.4287, 0.0, 0.7449, 0.613);
  static const Rect _clipA = Rect.fromLTRB(0.7449, 0.0, 1.0, 0.613);
  static const Rect _clipSub = Rect.fromLTRB(0.0, 0.613, 1.0, 1.0);

  // Transform origin (konversi CSS x%, y% -> Alignment(2x - 1, 2y - 1))
  static const Alignment _originL = Alignment(-0.58, -0.02); // 21%, 49%
  static const Alignment _originI = Alignment(-0.226, -0.02); // 38.7%, 49%
  static const Alignment _originM = Alignment(0.174, -0.02); // 58.7%, 49%
  static const Alignment _originA = Alignment(0.66, -0.02); // 83%, 49%
  static const Alignment _originSub = Alignment(0.0, 0.30); // 50%, 65%

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: const Key('splash_logo_animated'),
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        _LogoPartLayer(
          animation: animation,
          clipFraction: _clipL,
          alignment: _originL,
          evaluator: _evaluateL,
        ),
        _LogoPartLayer(
          animation: animation,
          clipFraction: _clipI,
          alignment: _originI,
          evaluator: _evaluateI,
        ),
        _LogoPartLayer(
          animation: animation,
          clipFraction: _clipM,
          alignment: _originM,
          evaluator: _evaluateM,
        ),
        _LogoPartLayer(
          animation: animation,
          clipFraction: _clipA,
          alignment: _originA,
          evaluator: _evaluateA,
        ),
        _LogoPartLayer(
          animation: animation,
          clipFraction: _clipSub,
          alignment: _originSub,
          evaluator: _evaluateCoffeeToGo,
        ),
      ],
    );
  }

  /// 0.20–0.85 detik | Huruf "L": Splash masuk dari kiri + overshoot elastis lembut.
  static _LayerPose _evaluateL(double seconds) {
    return _evaluateTrack(seconds, const [
      _Keyframe(0.20, opacity: 0.0, dx: -56, dy: 0, sx: 0.76, sy: 1.08),
      _Keyframe(0.58, opacity: 1.0, dx: 5, dy: 0, sx: 1.06, sy: 0.95),
      _Keyframe(0.74, opacity: 1.0, dx: -2, dy: 0, sx: 0.99, sy: 1.01),
      _Keyframe(0.85, opacity: 1.0, dx: 0, dy: 0, sx: 1.0, sy: 1.0),
    ]);
  }

  /// 0.60–1.20 detik | Huruf "I": Jatuh dari atas + bantalan (cushion settle).
  static _LayerPose _evaluateI(double seconds) {
    return _evaluateTrack(seconds, const [
      _Keyframe(0.60, opacity: 0.0, dx: 0, dy: -72, sx: 0.96, sy: 1.08),
      _Keyframe(0.95, opacity: 1.0, dx: 0, dy: 4, sx: 1.04, sy: 0.94),
      _Keyframe(1.10, opacity: 1.0, dx: 0, dy: -2, sx: 0.99, sy: 1.01),
      _Keyframe(1.20, opacity: 1.0, dx: 0, dy: 0, sx: 1.0, sy: 1.0),
    ]);
  }

  /// 1.00–1.60 detik | Huruf "M": Membesar dari titik tengah + overshoot ringan.
  static _LayerPose _evaluateM(double seconds) {
    return _evaluateTrack(seconds, const [
      _Keyframe(1.00, opacity: 0.0, dx: 0, dy: 0, sx: 0.24, sy: 0.24),
      _Keyframe(1.40, opacity: 1.0, dx: 0, dy: 0, sx: 1.06, sy: 1.06),
      _Keyframe(1.60, opacity: 1.0, dx: 0, dy: 0, sx: 1.0, sy: 1.0),
    ]);
  }

  /// 1.40–2.05 detik | Huruf "A" (+ aksen): Splash dari kanan + overshoot lembut.
  static _LayerPose _evaluateA(double seconds) {
    return _evaluateTrack(seconds, const [
      _Keyframe(1.40, opacity: 0.0, dx: 56, dy: 0, sx: 0.76, sy: 1.08),
      _Keyframe(1.78, opacity: 1.0, dx: -5, dy: 0, sx: 1.06, sy: 0.95),
      _Keyframe(1.94, opacity: 1.0, dx: 2, dy: 0, sx: 0.99, sy: 1.01),
      _Keyframe(2.05, opacity: 1.0, dx: 0, dy: 0, sx: 1.0, sy: 1.0),
    ]);
  }

  /// 1.85–2.45 detik | Teks "coffee to go": Melangkah masuk halus dari kiri-bawah.
  static _LayerPose _evaluateCoffeeToGo(double seconds) {
    return _evaluateTrack(seconds, const [
      _Keyframe(1.85, opacity: 0.0, dx: -12, dy: 14, sx: 0.94, sy: 0.94),
      _Keyframe(2.22, opacity: 1.0, dx: 3, dy: -2, sx: 1.015, sy: 1.015),
      _Keyframe(2.45, opacity: 1.0, dx: 0, dy: 0, sx: 1.0, sy: 1.0),
    ]);
  }

  static _LayerPose _evaluateTrack(double seconds, List<_Keyframe> frames) {
    if (seconds <= frames.first.time) {
      return frames.first.toPose();
    }
    if (seconds >= frames.last.time) {
      return frames.last.toPose();
    }
    for (var i = 0; i < frames.length - 1; i++) {
      final start = frames[i];
      final end = frames[i + 1];
      if (seconds >= start.time && seconds <= end.time) {
        final rawT = ((seconds - start.time) / (end.time - start.time))
            .clamp(0.0, 1.0);
        final t = _easeSoftSpring.transform(rawT);
        return _LayerPose(
          opacity: lerpDouble(start.opacity, end.opacity, t)!.clamp(0.0, 1.0),
          dx: lerpDouble(start.dx, end.dx, t)!,
          dy: lerpDouble(start.dy, end.dy, t)!,
          sx: lerpDouble(start.sx, end.sx, t)!,
          sy: lerpDouble(start.sy, end.sy, t)!,
        );
      }
    }
    return frames.last.toPose();
  }
}

class _LogoPartLayer extends StatelessWidget {
  const _LogoPartLayer({
    required this.animation,
    required this.clipFraction,
    required this.alignment,
    required this.evaluator,
  });

  final Animation<double> animation;
  final Rect clipFraction;
  final Alignment alignment;
  final _LayerPose Function(double seconds) evaluator;

  @override
  Widget build(BuildContext context) {
    final clippedLogo = ClipRect(
      clipper: _FractionalRectClipper(clipFraction),
      child: const LimaOfficialLogoImage(),
    );

    return AnimatedBuilder(
      animation: animation,
      child: clippedLogo,
      builder: (context, child) {
        final seconds = animation.value * SplashScreen._totalSeconds;
        final pose = evaluator(seconds);
        return Opacity(
          opacity: pose.opacity,
          child: Transform.translate(
            offset: Offset(pose.dx, pose.dy),
            child: Transform(
              alignment: alignment,
              transform: Matrix4.diagonal3Values(pose.sx, pose.sy, 1.0),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _FractionalRectClipper extends CustomClipper<Rect> {
  const _FractionalRectClipper(this.fraction);

  final Rect fraction;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(
      size.width * fraction.left,
      size.height * fraction.top,
      size.width * fraction.right,
      size.height * fraction.bottom,
    );
  }

  @override
  bool shouldReclip(covariant _FractionalRectClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}

class _Keyframe {
  const _Keyframe(
    this.time, {
    required this.opacity,
    required this.dx,
    required this.dy,
    required this.sx,
    required this.sy,
  });

  final double time;
  final double opacity;
  final double dx;
  final double dy;
  final double sx;
  final double sy;

  _LayerPose toPose() => _LayerPose(
        opacity: opacity,
        dx: dx,
        dy: dy,
        sx: sx,
        sy: sy,
      );
}

class _LayerPose {
  const _LayerPose({
    required this.opacity,
    required this.dx,
    required this.dy,
    required this.sx,
    required this.sy,
  });

  final double opacity;
  final double dx;
  final double dy;
  final double sx;
  final double sy;
}
