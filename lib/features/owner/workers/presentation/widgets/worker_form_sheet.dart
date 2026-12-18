import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../domain/entities/worker_account.dart';
import '../providers/workers_controller.dart';

Future<bool?> showWorkerFormSheet(
  BuildContext context, {
  WorkerAccount? worker,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => WorkerFormSheet(worker: worker),
  );
}

class WorkerFormSheet extends ConsumerStatefulWidget {
  const WorkerFormSheet({
    super.key,
    this.worker,
  });

  final WorkerAccount? worker;

  bool get isEditing => worker != null;

  @override
  ConsumerState<WorkerFormSheet> createState() => _WorkerFormSheetState();
}

class _WorkerFormSheetState extends ConsumerState<WorkerFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final _passwordController = TextEditingController();
  final _passwordConfirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.worker?.name ?? '');
    _emailController = TextEditingController(text: widget.worker?.email ?? '');
    _phoneController = TextEditingController(text: widget.worker?.phone ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(workersControllerProvider.notifier).clearFormErrors();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final notifier = ref.read(workersControllerProvider.notifier);
    notifier.clearFormErrors();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final bool success;
    if (widget.isEditing) {
      final rawPassword = _passwordController.text;
      success = await notifier.updateWorker(
        id: widget.worker!.id,
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: rawPassword.isEmpty ? null : rawPassword,
        passwordConfirmation:
            rawPassword.isEmpty ? null : _passwordConfirmController.text,
      );
    } else {
      success = await notifier.createWorker(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        password: _passwordController.text,
        passwordConfirmation: _passwordConfirmController.text,
      );
    }

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workersControllerProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        bottomInset + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.isEditing ? 'Ubah Data Worker' : 'Tambah Worker',
                      style: AppTypography.headlineMd(),
                    ),
                  ),
                  IconButton(
                    key: const Key('worker_form_close_button'),
                    tooltip: 'Tutup',
                    icon: const Icon(
                      CupertinoIcons.xmark_circle_fill,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: state.isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gutter,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: Row(
                  children: [
                    const Icon(
                      CupertinoIcons.shield_lefthalf_fill,
                      size: 16,
                      color: AppColors.secondaryDark,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Peran dikunci sebagai Worker oleh sistem.',
                        style: AppTypography.labelMd(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (state.formErrorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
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
                          state.formErrorMessage!,
                          style: AppTypography.labelMd(color: AppColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              _FieldLabel(label: 'Nama Lengkap'),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('worker_form_name_field'),
                controller: _nameController,
                enabled: !state.isSubmitting,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Contoh: Budi Santoso',
                  errorText: state.firstFieldError('name'),
                  prefixIcon: const Icon(
                    CupertinoIcons.person,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Nama lengkap wajib diisi.';
                  }
                  if (text.length < 2) {
                    return 'Nama minimal 2 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _FieldLabel(label: 'Email'),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('worker_form_email_field'),
                controller: _emailController,
                enabled: !state.isSubmitting,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: 'worker@kedai.id',
                  errorText: state.firstFieldError('email'),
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
                  final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                  if (!emailPattern.hasMatch(text)) {
                    return 'Format email tidak valid.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _FieldLabel(label: 'No. Telepon (Opsional)'),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('worker_form_phone_field'),
                controller: _phoneController,
                enabled: !state.isSubmitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: '08123456789',
                  errorText: state.firstFieldError('phone'),
                  prefixIcon: const Icon(
                    CupertinoIcons.phone,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _FieldLabel(
                label: widget.isEditing
                    ? 'Kata Sandi Baru (Opsional)'
                    : 'Kata Sandi',
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('worker_form_password_field'),
                controller: _passwordController,
                enabled: !state.isSubmitting,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: widget.isEditing
                      ? 'Kosongkan jika tidak ingin mengubah'
                      : 'Minimal 8 karakter',
                  errorText: state.firstFieldError('password'),
                  prefixIcon: const Icon(
                    CupertinoIcons.lock,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    icon: Icon(
                      _obscurePassword
                          ? CupertinoIcons.eye
                          : CupertinoIcons.eye_slash,
                      size: 19,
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
                  final text = value ?? '';
                  if (!widget.isEditing && text.isEmpty) {
                    return 'Kata sandi wajib diisi.';
                  }
                  if (text.isNotEmpty && text.length < 8) {
                    return 'Kata sandi minimal 8 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _FieldLabel(
                label: widget.isEditing
                    ? 'Konfirmasi Kata Sandi Baru'
                    : 'Konfirmasi Kata Sandi',
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('worker_form_password_confirm_field'),
                controller: _passwordConfirmController,
                enabled: !state.isSubmitting,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Ulangi kata sandi',
                  errorText: state.firstFieldError('password_confirmation'),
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
                  final password = _passwordController.text;
                  final confirm = value ?? '';
                  if (password.isNotEmpty && confirm != password) {
                    return 'Konfirmasi kata sandi tidak cocok.';
                  }
                  if (!widget.isEditing && confirm.isEmpty) {
                    return 'Konfirmasi kata sandi wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.xl),
              ElevatedButton(
                key: const Key('worker_form_submit_button'),
                onPressed: state.isSubmitting ? null : _submit,
                child: state.isSubmitting
                    ? const BouncingDotsLoader.button()
                    : Text(
                        widget.isEditing
                            ? 'Simpan Perubahan'
                            : 'Simpan Worker',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTypography.labelMd(color: AppColors.textPrimary),
    );
  }
}
