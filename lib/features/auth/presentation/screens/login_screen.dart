import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/roast_ledger_logo.dart';
import '../providers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final notifier = ref.read(authControllerProvider.notifier);
    notifier.clearError();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    await notifier.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final emailServerError = authState.firstFieldError('email');
    final passwordServerError = authState.firstFieldError('password');

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: RoastLedgerLogo(size: 88),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    AppConfig.appName,
                    textAlign: TextAlign.center,
                    style: AppTypography.brandWordmark(fontSize: 30),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sistem Manajemen Operasional Kedai',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (AppConfig.isMockApiEnabled) ...[
                    const SizedBox(height: AppSpacing.md),
                    _MockDebugHintBanner(
                      onSelectAccount: (email, password) {
                        _emailController.text = email;
                        _passwordController.text = password;
                        ref.read(authControllerProvider.notifier).clearError();
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (authState.errorMessage != null) ...[
                              _ErrorBanner(message: authState.errorMessage!),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            Text(
                              'Email',
                              style: AppTypography.labelMd(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              key: const Key('login_email_field'),
                              controller: _emailController,
                              enabled: !authState.isSubmitting,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: InputDecoration(
                                hintText: 'Email akun',
                                errorText: emailServerError,
                                prefixIcon: const Icon(
                                  CupertinoIcons.mail,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.isEmpty) {
                                  return 'Email wajib diisi.';
                                }
                                final emailPattern = RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                );
                                if (!emailPattern.hasMatch(text)) {
                                  return 'Format email tidak valid.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Kata Sandi',
                              style: AppTypography.labelMd(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              key: const Key('login_password_field'),
                              controller: _passwordController,
                              enabled: !authState.isSubmitting,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                hintText: 'Kata sandi',
                                errorText: passwordServerError,
                                prefixIcon: const Icon(
                                  CupertinoIcons.lock,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                                suffixIcon: IconButton(
                                  key: const Key('login_toggle_password'),
                                  tooltip: _obscurePassword
                                      ? 'Tampilkan kata sandi'
                                      : 'Sembunyikan kata sandi',
                                  icon: Icon(
                                    _obscurePassword
                                        ? CupertinoIcons.eye
                                        : CupertinoIcons.eye_slash,
                                    size: 20,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Kata sandi wajib diisi.';
                                }
                                if (value.length < 6) {
                                  return 'Kata sandi minimal 6 karakter.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            ElevatedButton(
                              key: const Key('login_submit_button'),
                              onPressed:
                                  authState.isSubmitting ? null : _submit,
                              child: authState.isSubmitting
                                  ? const BouncingDotsLoader.button()
                                  : const Text('Masuk'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Akses akun dikelola oleh Owner. Hubungi pemilik kedai jika terkendala login.',
                    textAlign: TextAlign.center,
                    style: AppTypography.labelMd(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.gutter,
      ),
      decoration: BoxDecoration(
        color: AppColors.errorSurface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            CupertinoIcons.exclamationmark_circle_fill,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppTypography.labelMd(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _MockDebugHintBanner extends StatelessWidget {
  const _MockDebugHintBanner({required this.onSelectAccount});

  final void Function(String email, String password) onSelectAccount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: AppColors.info.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.wrench_fill,
                size: 15,
                color: AppColors.info,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Mode Mock Debug Aktif (Tanpa Backend)',
                  style: AppTypography.labelMd(color: AppColors.info),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              ActionChip(
                label: const Text('Isi Owner'),
                onPressed: () => onSelectAccount('owner@kedai.id', 'secret123'),
              ),
              ActionChip(
                label: const Text('Isi Worker'),
                onPressed: () =>
                    onSelectAccount('worker@kedai.id', 'secret123'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}