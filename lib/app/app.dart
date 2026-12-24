import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_config.dart';
import '../features/auth/presentation/providers/auth_controller.dart';
import 'router.dart';
import 'theme/app_theme.dart';

/// ScrollBehavior bergaya asli iPhone: BouncingScrollPhysics halus tanpa glow Android,
/// mendukung gestur sentuh, mouse drag, dan trackpad dengan mulus.
class IosSmoothScrollBehavior extends MaterialScrollBehavior {
  const IosSmoothScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      decelerationRate: ScrollDecelerationRate.normal,
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

class CoffeeShopApp extends ConsumerStatefulWidget {
  const CoffeeShopApp({super.key});

  @override
  ConsumerState<CoffeeShopApp> createState() => _CoffeeShopAppState();
}

class _CoffeeShopAppState extends ConsumerState<CoffeeShopApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF3F2F6),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Background -> Foreground / kembali dari App Switcher:
    // Jangan pernah memutar ulang Splash Screen; pertahankan halaman terakhir
    // dan validasi ulang sesi secara senyap bila pengguna sedang login.
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(authControllerProvider.notifier).revalidateActiveSession(),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      scrollBehavior: const IosSmoothScrollBehavior(),
      routerConfig: router,
    );
  }
}
