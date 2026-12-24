import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/lima_official_logo.dart';
import '../providers/auth_controller.dart';

/// Halaman Login — LIMA Coffee to Go (Premium Cupertino Minimalist).
///
/// Mengikuti spesifikasi warna & tata letak resmi:
/// - Latar layar: Soft Lavender Gray (`#F3F2F6`) dengan SafeArea & margin 24px.
/// - Kartu formulir & lencana logo: Pure White (`#FFFFFF`) + bayangan ambient lembut.
/// - Warna utama (judul merek, label, tombol utama, fokus): Deep Coffee Brown (`#2B1B16`).
/// - Teks sekunder & ikon input: Muted Gray (`#92909A`) / `#2B1B16` opasitas 70%.
/// - Transisi masuk halus 350ms ease-out (fade-in + geser vertikal 6px) + dukungan reduced motion.
/// - Tanpa tombol registrasi, lupa kata sandi, atau login media sosial.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  static const Color surfaceColor = Color(0xFFF3F2F6);
  static const Color cardColor = Color(0xFFFFFFFF);
  static const Color primaryColor = Color(0xFF2B1B16);
  static const Color mutedGrayColor = Color(0xFF92909A);

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  late final AnimationController _enterController;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  bool _obscurePassword = true;
  bool _hasStartedEnterAnimation = false;

  static TextStyle? _cachedInstrumentSans;
  static TextStyle get _fontBase =>
      _cachedInstrumentSans ??= GoogleFonts.instrumentSans();

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    final curved = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 6),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _enterController.value = 1.0;
      _hasStartedEnterAnimation = true;
    } else if (!_hasStartedEnterAnimation) {
      _hasStartedEnterAnimation = true;
      _enterController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final secondaryInk = LoginScreen.primaryColor.withValues(alpha: 0.70);

    return Scaffold(
      key: const Key('lima_login_screen'),
      backgroundColor: LoginScreen.surfaceColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 40,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: AnimatedBuilder(
                animation: _enterController,
                builder: (context, child) {
                  if (reduceMotion || _enterController.isCompleted) {
                    return child!;
                  }
                  return Opacity(
                    opacity: _fadeAnimation.value,
                    child: Transform.translate(
                      offset: _slideAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Merek (Terpusat)
                    Column(
                      children: [
                        Container(
                          key: const Key('login_logo_badge'),
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            color: LoginScreen.cardColor,
                            borderRadius: BorderRadius.circular(48),
                            border: Border.all(
                              color: LoginScreen.primaryColor
                                  .withValues(alpha: 0.06),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: LoginScreen.primaryColor
                                    .withValues(alpha: 0.06),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Semantics(
                                label: 'LIMA coffee to go',
                                image: true,
                                child: const LimaOfficialLogoImage(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          AppConfig.appName.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: _fontBase.copyWith(
                            fontSize: 28,
                            height: 34 / 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 28 * 0.08,
                            color: LoginScreen.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sistem Manajemen Operasional Kedai',
                          textAlign: TextAlign.center,
                          style: _fontBase.copyWith(
                            fontSize: 13,
                            height: 18 / 13,
                            fontWeight: FontWeight.w400,
                            color: secondaryInk,
                          ),
                        ),
                      ],
                    ),
                    if (AppConfig.isMockApiEnabled) ...[
                      const SizedBox(height: 16),
                      _MockDebugHintBanner(
                        onSelectAccount: (email, password) {
                          _emailController.text = email;
                          _passwordController.text = password;
                          ref.read(authControllerProvider.notifier).clearError();
                        },
                      ),
                    ],
                    const SizedBox(height: 24),
                    // Kartu Formulir Login
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: LoginScreen.cardColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: LoginScreen.primaryColor
                                .withValues(alpha: 0.05),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (authState.errorMessage != null) ...[
                              _ErrorBanner(message: authState.errorMessage!),
                              const SizedBox(height: 16),
                            ],
                            _CupertinoLoginField(
                              fieldKey: const Key('login_email_field'),
                              label: 'Email',
                              hintText: 'Email akun',
                              controller: _emailController,
                              focusNode: _emailFocusNode,
                              enabled: !authState.isSubmitting,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              prefixIcon: Icons.mail_outline_rounded,
                              serverError: emailServerError,
                              reduceMotion: reduceMotion,
                              fontBase: _fontBase,
                              onSubmitted: (_) {
                                _passwordFocusNode.requestFocus();
                              },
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
                            const SizedBox(height: 16),
                            _CupertinoLoginField(
                              fieldKey: const Key('login_password_field'),
                              label: 'Kata Sandi',
                              hintText: 'Kata sandi',
                              controller: _passwordController,
                              focusNode: _passwordFocusNode,
                              enabled: !authState.isSubmitting,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              prefixIcon: Icons.lock_outline_rounded,
                              serverError: passwordServerError,
                              reduceMotion: reduceMotion,
                              fontBase: _fontBase,
                              onSubmitted: (_) => _submit(),
                              suffixIcon: _PasswordToggleButton(
                                buttonKey: const Key('login_toggle_password'),
                                obscurePassword: _obscurePassword,
                                reduceMotion: reduceMotion,
                                onPressed: authState.isSubmitting
                                    ? null
                                    : () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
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
                            const SizedBox(height: 24),
                            _PrimaryLoginButton(
                              buttonKey: const Key('login_submit_button'),
                              label: 'Masuk',
                              isLoading: authState.isSubmitting,
                              reduceMotion: reduceMotion,
                              fontBase: _fontBase,
                              onPressed: authState.isSubmitting ? null : _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Catatan Kaki (Terpusat di bawah kartu)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Akses akun dikelola oleh Owner. Hubungi pemilik kedai jika terkendala login.',
                        textAlign: TextAlign.center,
                        style: _fontBase.copyWith(
                          fontSize: 13,
                          height: 18 / 13,
                          fontWeight: FontWeight.w400,
                          color: secondaryInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CupertinoLoginField extends StatefulWidget {
  const _CupertinoLoginField({
    required this.fieldKey,
    required this.label,
    required this.hintText,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.prefixIcon,
    required this.reduceMotion,
    required this.fontBase,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.serverError,
    this.suffixIcon,
    this.validator,
    this.onSubmitted,
  });

  final Key fieldKey;
  final String label;
  final String hintText;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final IconData prefixIcon;
  final bool reduceMotion;
  final TextStyle fontBase;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final String? serverError;
  final Widget? suffixIcon;
  final String? Function(String? value)? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_CupertinoLoginField> createState() => _CupertinoLoginFieldState();
}

class _CupertinoLoginFieldState extends State<_CupertinoLoginField> {
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _isFocused = widget.focusNode.hasFocus;
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _CupertinoLoginField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChange);
      _isFocused = widget.focusNode.hasFocus;
      widget.focusNode.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (!mounted) return;
    setState(() {
      _isFocused = widget.focusNode.hasFocus;
    });
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (fieldState) {
        final effectiveError = fieldState.errorText ?? widget.serverError;
        final hasError = effectiveError != null && effectiveError.isNotEmpty;

        final borderColor = hasError
            ? AppColors.error
            : _isFocused
                ? LoginScreen.primaryColor
                : Colors.transparent;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.label,
              style: widget.fontBase.copyWith(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w500,
                color: LoginScreen.primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            AnimatedContainer(
              duration: widget.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: LoginScreen.surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: borderColor,
                  width: 2,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Row(
                children: [
                  Icon(
                    widget.prefixIcon,
                    size: 20,
                    color: _isFocused
                        ? LoginScreen.primaryColor
                        : LoginScreen.mutedGrayColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: widget.fieldKey,
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      enabled: widget.enabled,
                      obscureText: widget.obscureText,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      autocorrect: false,
                      autofillHints: widget.autofillHints,
                      onChanged: (value) {
                        fieldState.didChange(value);
                      },
                      onSubmitted: widget.onSubmitted,
                      cursorColor: LoginScreen.primaryColor,
                      style: widget.fontBase.copyWith(
                        fontSize: 15,
                        height: 22 / 15,
                        fontWeight: FontWeight.w400,
                        color: LoginScreen.primaryColor,
                      ),
                      decoration: InputDecoration(
                        hintText: widget.hintText,
                        hintStyle: widget.fontBase.copyWith(
                          fontSize: 15,
                          height: 22 / 15,
                          fontWeight: FontWeight.w400,
                          color: LoginScreen.mutedGrayColor,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        constraints: const BoxConstraints(minHeight: 44),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  if (widget.suffixIcon != null) ...[
                    const SizedBox(width: 4),
                    widget.suffixIcon!,
                  ],
                ],
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  effectiveError,
                  style: widget.fontBase.copyWith(
                    fontSize: 12,
                    height: 16 / 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PasswordToggleButton extends StatelessWidget {
  const _PasswordToggleButton({
    required this.buttonKey,
    required this.obscurePassword,
    required this.reduceMotion,
    required this.onPressed,
  });

  final Key buttonKey;
  final bool obscurePassword;
  final bool reduceMotion;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: obscurePassword
          ? 'Tampilkan kata sandi'
          : 'Sembunyikan kata sandi',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: buttonKey,
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeOut,
              child: Icon(
                obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                key: ValueKey<bool>(obscurePassword),
                size: 20,
                color: LoginScreen.mutedGrayColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryLoginButton extends StatefulWidget {
  const _PrimaryLoginButton({
    required this.buttonKey,
    required this.label,
    required this.isLoading,
    required this.reduceMotion,
    required this.fontBase,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool isLoading;
  final bool reduceMotion;
  final TextStyle fontBase;
  final VoidCallback? onPressed;

  @override
  State<_PrimaryLoginButton> createState() => _PrimaryLoginButtonState();
}

class _PrimaryLoginButtonState extends State<_PrimaryLoginButton> {
  bool _isPressed = false;
  bool _isHovered = false;

  void _setPressed(bool value) {
    if (_isPressed == value || !mounted) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null && !widget.isLoading;
    final duration = widget.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 250);

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: widget.label,
      child: MouseRegion(
        cursor:
            isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          key: widget.buttonKey,
          behavior: HitTestBehavior.opaque,
          onTapDown: isEnabled ? (_) => _setPressed(true) : null,
          onTapUp: isEnabled ? (_) => _setPressed(false) : null,
          onTapCancel: isEnabled ? () => _setPressed(false) : null,
          onTap: isEnabled ? widget.onPressed : null,
          child: AnimatedScale(
            scale: (_isPressed && !widget.reduceMotion) ? 0.98 : 1.0,
            duration: duration,
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              opacity: !isEnabled
                  ? 0.72
                  : _isHovered
                      ? 0.92
                      : 1.0,
              duration: duration,
              curve: Curves.easeOut,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: LoginScreen.primaryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: widget.isLoading
                    ? const BouncingDotsLoader.button()
                    : Text(
                        widget.label,
                        style: widget.fontBase.copyWith(
                          fontSize: 15,
                          height: 20 / 15,
                          fontWeight: FontWeight.w600,
                          color: LoginScreen.cardColor,
                        ),
                      ),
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
        borderRadius: BorderRadius.circular(12),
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
              style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w500,
                color: AppColors.error,
              ),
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.info.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                CupertinoIcons.wrench_fill,
                size: 15,
                color: AppColors.info,
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Mode Mock Debug Aktif (Tanpa Backend)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.info,
                  ),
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
