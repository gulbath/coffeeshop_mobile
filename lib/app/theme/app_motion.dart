import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Standar gerak (Motion System) RoastLedger:
/// 1. Easing: selalu ease-out (tidak pernah linear).
/// 2. Stagger: jeda ±50 ms per item list.
/// 3. Press: scale 0.96 lalu spring balik ke 1.0.
/// 4. Durasi: 200–300 ms (tidak pernah 1 detik).
/// 5. Origin: menu muncul langsung dari koordinat tombol yang di-tap.
class AppMotion {
  const AppMotion._();

  // 1. Easing (ease-out, bukan linear)
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeOutEmphasized = Curves.easeOutQuart;
  static const Curve easeOutSoft = Curves.easeOut;

  // 2. Stagger (±50 ms per item)
  static const Duration staggerStep = Duration(milliseconds: 50);
  static const int maxStaggerIndex = 8;

  static Duration staggerDelay(int index) {
    final clamped = index.clamp(0, maxStaggerIndex);
    return Duration(milliseconds: clamped * staggerStep.inMilliseconds);
  }

  // 3. Press (scale 0.96 + spring balik)
  static const double pressScale = 0.96;
  static const Duration pressDownDuration = Duration(milliseconds: 90);
  static const SpringDescription pressReleaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 460.0,
    damping: 24.0,
  );

  // 4. Durasi standar (200–300 ms)
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration menuOpen = Duration(milliseconds: 220);
  static const Duration menuClose = Duration(milliseconds: 200);
  static const Duration screenFade = Duration(milliseconds: 350);

  // 5. Origin menu scale start
  static const double originMenuInitialScale = 0.86;

  /// Transisi fade lembut (350 ms ease-out) khusus perpindahan dari Splash
  /// menuju halaman Login / halaman utama. Mendukung reduced motion.
  static CustomTransitionPage<T> buildFadePage<T>({
    required GoRouterState state,
    required Widget child,
    Duration duration = screenFade,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      transitionDuration: duration,
      reverseTransitionDuration: fast,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.disableAnimationsOf(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: easeOutSoft,
          reverseCurve: easeOutSoft,
        );
        return FadeTransition(
          opacity: curved,
          child: child,
        );
      },
    );
  }

  /// Transisi halaman GoRouter standar: 240 ms ease-out (tanpa linear).
  static CustomTransitionPage<T> buildPage<T>({
    required GoRouterState state,
    required Widget child,
    Duration duration = normal,
    Duration reverseDuration = fast,
  }) {
    return CustomTransitionPage<T>(
      key: state.pageKey,
      transitionDuration: duration,
      reverseTransitionDuration: reverseDuration,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: easeOut,
          reverseCurve: easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
