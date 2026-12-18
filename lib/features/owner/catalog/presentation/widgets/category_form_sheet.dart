import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../domain/entities/product_category.dart';
import '../providers/catalog_controller.dart';

Future<bool?> showCategoryFormSheet(
  BuildContext context, {
  ProductCategory? category,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CategoryFormSheet(category: category),
  );
}

class CategoryFormSheet extends ConsumerStatefulWidget {
  const CategoryFormSheet({super.key, this.category});

  final ProductCategory? category;

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late bool _isActive;

  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
    _descriptionController = TextEditingController(
      text: widget.category?.description ?? '',
    );
    _isActive = widget.category?.isActive ?? true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(catalogControllerProvider.notifier).clearFormError();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final notifier = ref.read(catalogControllerProvider.notifier);
    final ok = _isEditing
        ? await notifier.updateCategory(
            id: widget.category!.id,
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim(),
            isActive: _isActive,
          )
        : await notifier.createCategory(
            name: _nameController.text.trim(),
            description: _descriptionController.text.trim(),
            isActive: _isActive,
          );
    if (ok && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(catalogControllerProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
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
              Text(
                _isEditing ? 'Ubah Kategori' : 'Tambah Kategori',
                style: AppTypography.headlineMd(),
              ),
              if (state.formErrorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  state.formErrorMessage!,
                  style: AppTypography.labelMd(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                'Nama Kategori',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('category_name_field'),
                controller: _nameController,
                enabled: !state.isSubmitting,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Coffee, Non-Coffee, Snack',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama kategori wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Deskripsi (Opsional)',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _descriptionController,
                enabled: !state.isSubmitting,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Keterangan singkat kategori',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Status Aktif',
                      style: AppTypography.bodyMd(),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _isActive,
                    activeTrackColor: AppColors.success,
                    onChanged: state.isSubmitting
                        ? null
                        : (val) => setState(() => _isActive = val),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                key: const Key('category_submit_button'),
                onPressed: state.isSubmitting ? null : _submit,
                child: state.isSubmitting
                    ? const BouncingDotsLoader.button()
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Kategori'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
