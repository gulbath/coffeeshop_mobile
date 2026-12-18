import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/roast_ledger_logo.dart';
import '../providers/auth_controller.dart';
import '../providers/auth_state.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authState = ref.read(authControllerProvider);
      if (authState.status == AuthStatus.unknown) {
        ref.read(authControllerProvider.notifier).checkSession();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const RoastLedgerLogo(size: 96),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  AppConfig.appName,
                  style: AppTypography.brandWordmark(fontSize: 30),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Memeriksa sesi akun...',
                  style: AppTypography.bodyMd(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                const BouncingDotsLoader(
                  dotSize: 9,
                  spacing: 7,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}