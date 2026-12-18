import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';

/// Memberikan efek tekan scale 0.96 lalu spring balik secara fisika saat dilepas.
/// Menggunakan [Listener] agar tidak bentrok dengan [InkWell] / tombol di dalamnya.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = AppMotion.pressScale,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent _) {
    if (!widget.enabled) return;
    _controller.animateTo(
      widget.pressedScale,
      duration: AppMotion.pressDownDuration,
      curve: AppMotion.easeOut,
    );
  }

  void _springBack() {
    if (!mounted) return;
    final simulation = SpringSimulation(
      AppMotion.pressReleaseSpring,
      _controller.value,
      1.0,
      0.0,
    );
    _controller.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerUp: (_) => _springBack(),
      onPointerCancel: (_) => _springBack(),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Transform.scale(
          scale: _controller.value,
          alignment: Alignment.center,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Animasi masuk list bertahap (stagger ±50 ms per item, durasi 240 ms, ease-out).
class StaggeredListItem extends StatefulWidget {
  const StaggeredListItem({
    super.key,
    required this.index,
    required this.child,
    this.duration = AppMotion.normal,
    this.slideOffsetY = 10,
  });

  final int index;
  final Widget child;
  final Duration duration;
  final double slideOffsetY;

  @override
  State<StaggeredListItem> createState() => _StaggeredListItemState();
}

class _StaggeredListItemState extends State<StaggeredListItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeOut,
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(curved);
    _translateY =
        Tween<double>(begin: widget.slideOffsetY, end: 0).animate(curved);

    final delay = AppMotion.staggerDelay(widget.index);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _translateY.value),
            child: child,
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

class OriginMenuAction<T> {
  const OriginMenuAction({
    required this.value,
    required this.label,
    this.icon,
    this.isDestructive = false,
  });

  final T value;
  final String label;
  final IconData? icon;
  final bool isDestructive;
}

/// Tombol menu yang memunculkan popover langsung dari titik asal tombol yang di-tap
/// dengan kurva ease-out (220 ms) dan efek press scale 0.96 + spring balik.
class OriginMenuButton<T> extends StatelessWidget {
  const OriginMenuButton({
    super.key,
    required this.actions,
    required this.onSelected,
    this.icon = const Icon(CupertinoIcons.ellipsis),
    this.tooltip = 'Menu',
  });

  final List<OriginMenuAction<T>> actions;
  final ValueChanged<T> onSelected;
  final Widget icon;
  final String tooltip;

  Future<void> _open(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final topLeft = box.localToGlobal(Offset.zero);
    final anchorRect = topLeft & box.size;

    final result = await showOriginAnchoredMenu<T>(
      context: buttonContext,
      anchorRect: anchorRect,
      actions: actions,
    );
    if (result != null) {
      onSelected(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Builder(
        builder: (btnContext) => IconButton(
          tooltip: tooltip,
          icon: icon,
          onPressed: () => _open(btnContext),
        ),
      ),
    );
  }
}

/// Menampilkan menu popover yang tumbuh tepat dari [anchorRect] (tombol yang di-tap).
Future<T?> showOriginAnchoredMenu<T>({
  required BuildContext context,
  required Rect anchorRect,
  required List<OriginMenuAction<T>> actions,
  double menuWidth = 216,
}) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    _OriginAnchoredMenuRoute<T>(
      anchorRect: anchorRect,
      actions: actions,
      menuWidth: menuWidth,
    ),
  );
}

class _OriginAnchoredMenuRoute<T> extends PopupRoute<T> {
  _OriginAnchoredMenuRoute({
    required this.anchorRect,
    required this.actions,
    required this.menuWidth,
  });

  final Rect anchorRect;
  final List<OriginMenuAction<T>> actions;
  final double menuWidth;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.14);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Tutup menu';

  @override
  Duration get transitionDuration => AppMotion.menuOpen;

  @override
  Duration get reverseTransitionDuration => AppMotion.menuClose;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final estimatedHeight = (actions.length * 46.0) + 16.0;

    final openRightAligned = anchorRect.left + menuWidth > screen.width - 12;
    final left = openRightAligned
        ? (anchorRect.right - menuWidth)
            .clamp(12.0, screen.width - menuWidth - 12.0)
        : anchorRect.left.clamp(12.0, screen.width - menuWidth - 12.0);

    final openAbove =
        anchorRect.bottom + estimatedHeight + 8 > screen.height - padding.bottom;
    final top = openAbove
        ? (anchorRect.top - estimatedHeight - 6)
            .clamp(padding.top + 8, screen.height - estimatedHeight - 8)
        : (anchorRect.bottom + 6)
            .clamp(padding.top + 8, screen.height - estimatedHeight - 8);

    // Alignment skala berasal tepat dari sudut yang menempel pada tombol yang di-tap
    final Alignment originAlignment = switch ((openAbove, openRightAligned)) {
      (false, true) => Alignment.topRight,
      (false, false) => Alignment.topLeft,
      (true, true) => Alignment.bottomRight,
      (true, false) => Alignment.bottomLeft,
    };

    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.easeOut,
      reverseCurve: AppMotion.easeOut,
    );

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: menuWidth,
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              alignment: originAlignment,
              scale: Tween<double>(
                begin: AppMotion.originMenuInitialScale,
                end: 1.0,
              ).animate(curved),
              child: Material(
                color: AppColors.surface,
                elevation: 8,
                shadowColor: Colors.black.withValues(alpha: 0.14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        PressableScale(
                          child: InkWell(
                            onTap: () =>
                                Navigator.of(context).pop(actions[i].value),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  if (actions[i].icon != null) ...[
                                    Icon(
                                      actions[i].icon,
                                      size: 18,
                                      color: actions[i].isDestructive
                                          ? AppColors.error
                                          : AppColors.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.gutter),
                                  ],
                                  Expanded(
                                    child: Text(
                                      actions[i].label,
                                      style: AppTypography.bodyMd(
                                        color: actions[i].isDestructive
                                            ? AppColors.error
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (i != actions.length - 1)
                          const Divider(height: 1, indent: 14, endIndent: 14),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
