import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../providers/profile_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    final currentUser = ref.read(authControllerProvider).user;
    _nameController = TextEditingController(text: currentUser?.name ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(profileControllerProvider.notifier).clearErrors();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitName() async {
    FocusScope.of(context).unfocus();
    if (!(_nameFormKey.currentState?.validate() ?? false)) return;

    final success = await ref
        .read(profileControllerProvider.notifier)
        .updateName(_nameController.text.trim());

    if (success && mounted) {
      _showSnackBar('Nama profil berhasil diperbarui.');
    }
  }

  Future<void> _submitPassword() async {
    FocusScope.of(context).unfocus();
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;

    final success = await ref
        .read(profileControllerProvider.notifier)
        .updatePassword(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
          newPasswordConfirmation: _confirmPasswordController.text,
        );

    if (success && mounted) {
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _showSnackBar('Kata sandi berhasil diperbarui.');
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Sesi Anda akan diakhiri dan Anda perlu masuk kembali untuk mengakses aplikasi.',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final profileState = ref.watch(profileControllerProvider);
    final user = authState.user;
    final isOwner = user?.role == UserRole.owner;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Akun'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              key: const Key('profile_scroll_view'),
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                // Header Profil: Avatar Inisial + Nama + Email + Badge Role Read-Only
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        CircleAvatar(
                          key: const Key('profile_avatar'),
                          radius: 34,
                          backgroundColor: isOwner
                              ? AppColors.primary
                              : AppColors.secondary,
                          child: Text(
                            user?.initials ?? '?',
                            style: AppTypography.headlineMd(
                              color: AppColors.textOnPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.gutter),
                        Text(
                          user?.name ?? '-',
                          key: const Key('profile_display_name'),
                          style: AppTypography.headlineMd(),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? '-',
                          style: AppTypography.bodyMd(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.gutter),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.center,
                          children: [
                            Container(
                              key: const Key('profile_role_badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isOwner
                                    ? AppColors.secondarySurface
                                    : AppColors.infoSurface,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.full,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isOwner
                                        ? CupertinoIcons.star_fill
                                        : CupertinoIcons.person_fill,
                                    size: 13,
                                    color: isOwner
                                        ? AppColors.primary
                                        : AppColors.info,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Role: ${user?.role.label ?? '-'}',
                                    style: AppTypography.labelSm(
                                      color: isOwner
                                          ? AppColors.primary
                                          : AppColors.info,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: (user?.isActive ?? true)
                                    ? AppColors.successSurface
                                    : AppColors.errorSurface,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.full,
                                ),
                              ),
                              child: Text(
                                (user?.isActive ?? true) ? 'Aktif' : 'Nonaktif',
                                style: AppTypography.labelSm(
                                  color: (user?.isActive ?? true)
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const _SectionHeading(title: 'INFORMASI AKUN'),
                const SizedBox(height: AppSpacing.sm),

                // Form Ubah Nama
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Form(
                      key: _nameFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (profileState.profileErrorMessage != null) ...[
                            _InlineErrorBanner(
                              message: profileState.profileErrorMessage!,
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          Text(
                            'Nama Lengkap',
                            style: AppTypography.labelMd(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          TextFormField(
                            key: const Key('profile_name_field'),
                            controller: _nameController,
                            enabled: !profileState.isUpdatingProfile,
                            textInputAction: TextInputAction.done,
                            textCapitalization: TextCapitalization.words,
                            onFieldSubmitted: (_) => _submitName(),
                            decoration: InputDecoration(
                              hintText: 'Masukkan nama lengkap',
                              errorText:
                                  profileState.firstProfileFieldError('name'),
                              prefixIcon: const Icon(
                                CupertinoIcons.person,
                                size: 19,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty) {
                                return 'Nama tidak boleh kosong.';
                              }
                              if (text.length < 2) {
                                return 'Nama minimal 2 karakter.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              const Icon(
                                CupertinoIcons.lock_fill,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  isOwner
                                      ? 'Role (${user?.role.label ?? '-'}) dan email bersifat read-only.'
                                      : 'Role (Worker), email, dan kata sandi dikelola oleh Owner.',
                                  style: AppTypography.labelSm(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ElevatedButton(
                            key: const Key('profile_save_name_button'),
                            onPressed: profileState.isUpdatingProfile
                                ? null
                                : _submitName,
                            child: profileState.isUpdatingProfile
                                ? const BouncingDotsLoader.button()
                                : const Text('Simpan Nama'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),
                const _SectionHeading(title: 'KEAMANAN & KATA SANDI'),
                const SizedBox(height: AppSpacing.sm),

                if (isOwner)
                  // Form Ubah Kata Sandi (Khusus Owner)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Form(
                        key: _passwordFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (profileState.passwordErrorMessage != null) ...[
                              _InlineErrorBanner(
                                message: profileState.passwordErrorMessage!,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            Text(
                              'Kata Sandi Saat Ini',
                              style: AppTypography.labelMd(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextFormField(
                              key: const Key('profile_current_password_field'),
                              controller: _currentPasswordController,
                              enabled: !profileState.isUpdatingPassword,
                              obscureText: _obscureCurrent,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: 'Masukkan kata sandi saat ini',
                                errorText: profileState.firstPasswordFieldError(
                                  'current_password',
                                ),
                                prefixIcon: const Icon(
                                  CupertinoIcons.lock,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureCurrent
                                      ? 'Tampilkan kata sandi'
                                      : 'Sembunyikan kata sandi',
                                  icon: Icon(
                                    _obscureCurrent
                                        ? CupertinoIcons.eye
                                        : CupertinoIcons.eye_slash,
                                    size: 19,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureCurrent = !_obscureCurrent;
                                    });
                                  },
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Kata sandi saat ini wajib diisi.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Kata Sandi Baru',
                              style: AppTypography.labelMd(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextFormField(
                              key: const Key('profile_new_password_field'),
                              controller: _newPasswordController,
                              enabled: !profileState.isUpdatingPassword,
                              obscureText: _obscureNew,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: 'Minimal 8 karakter',
                                errorText: profileState
                                    .firstPasswordFieldError('password'),
                                prefixIcon: const Icon(
                                  CupertinoIcons.lock_rotation,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureNew
                                      ? 'Tampilkan kata sandi baru'
                                      : 'Sembunyikan kata sandi baru',
                                  icon: Icon(
                                    _obscureNew
                                        ? CupertinoIcons.eye
                                        : CupertinoIcons.eye_slash,
                                    size: 19,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureNew = !_obscureNew;
                                    });
                                  },
                                ),
                              ),
                              validator: (value) {
                                final text = value ?? '';
                                if (text.isEmpty) {
                                  return 'Kata sandi baru wajib diisi.';
                                }
                                if (text.length < 8) {
                                  return 'Kata sandi baru minimal 8 karakter.';
                                }
                                if (text == _currentPasswordController.text) {
                                  return 'Kata sandi baru harus berbeda dari kata sandi saat ini.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'Konfirmasi Kata Sandi Baru',
                              style: AppTypography.labelMd(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextFormField(
                              key: const Key('profile_confirm_password_field'),
                              controller: _confirmPasswordController,
                              enabled: !profileState.isUpdatingPassword,
                              obscureText: _obscureConfirm,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submitPassword(),
                              decoration: InputDecoration(
                                hintText: 'Ulangi kata sandi baru',
                                errorText: profileState.firstPasswordFieldError(
                                  'password_confirmation',
                                ),
                                prefixIcon: const Icon(
                                  CupertinoIcons.lock_shield,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirm
                                      ? 'Tampilkan konfirmasi kata sandi'
                                      : 'Sembunyikan konfirmasi kata sandi',
                                  icon: Icon(
                                    _obscureConfirm
                                        ? CupertinoIcons.eye
                                        : CupertinoIcons.eye_slash,
                                    size: 19,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscureConfirm = !_obscureConfirm;
                                    });
                                  },
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Konfirmasi kata sandi wajib diisi.';
                                }
                                if (value != _newPasswordController.text) {
                                  return 'Konfirmasi kata sandi tidak cocok.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton(
                              key: const Key('profile_save_password_button'),
                              onPressed: profileState.isUpdatingPassword
                                  ? null
                                  : _submitPassword,
                              child: profileState.isUpdatingPassword
                                  ? const BouncingDotsLoader.button(
                                      color: AppColors.primary,
                                    )
                                  : const Text('Ubah Kata Sandi'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Card(
                    key: const Key('profile_worker_security_notice'),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            CupertinoIcons.lock_shield_fill,
                            size: 20,
                            color: AppColors.secondaryDark,
                          ),
                          const SizedBox(width: AppSpacing.gutter),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kredensial Dikelola oleh Owner',
                                  style: AppTypography.labelLg(),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Email, kata sandi, dan pendaftaran akun Worker diatur sepenuhnya oleh Owner. Hubungi Owner kedai jika Anda perlu mengubah email atau mengatur ulang kata sandi.',
                                  style: AppTypography.bodyMd(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: AppSpacing.lg),
                const _SectionHeading(title: 'TENTANG APLIKASI'),
                const SizedBox(height: AppSpacing.sm),

                // Info Versi Aplikasi
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.info_circle,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.gutter),
                        Expanded(
                          child: Text(
                            'Versi Aplikasi',
                            style: AppTypography.bodyMd(),
                          ),
                        ),
                        Text(
                          'v${AppConfig.appVersion} (${AppConfig.appBuildNumber})',
                          key: const Key('profile_app_version'),
                          style: AppTypography.labelMd(
                            color: AppColors.textSecondary,
                          ).tabular,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Tombol Logout Destruktif
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    side: BorderSide(
                      color: AppColors.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: InkWell(
                    key: const Key('profile_logout_button'),
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    onTap: authState.isSubmitting ? null : _confirmLogout,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 15,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (authState.isSubmitting)
                            const BouncingDotsLoader.button(
                              color: AppColors.error,
                            )
                          else ...[
                            const Icon(
                              CupertinoIcons.square_arrow_right,
                              size: 20,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'Keluar dari Akun',
                              style: AppTypography.labelLg(
                                color: AppColors.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xs),
      child: Text(
        title,
        style: AppTypography.labelSm(color: AppColors.textSecondary),
      ),
    );
  }
}

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      decoration: BoxDecoration(
        color: AppColors.errorSurface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.35),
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
