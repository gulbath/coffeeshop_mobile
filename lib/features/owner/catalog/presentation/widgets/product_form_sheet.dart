import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/image_upload_helper.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/product_category.dart';
import '../providers/catalog_controller.dart';

Future<bool?> showProductFormSheet(
  BuildContext context, {
  required List<ProductCategory> categories,
  Product? product,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ProductFormSheet(
      categories: categories,
      product: product,
    ),
  );
}

class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({
    super.key,
    required this.categories,
    this.product,
  });

  final List<ProductCategory> categories;
  final Product? product;

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _skuController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;

  int? _selectedCategoryId;
  late bool _isAvailable;
  late bool _isActive;
  SelectedUploadImage? _pickedImage;
  String? _imageError;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product?.name ?? '');
    _skuController = TextEditingController(text: widget.product?.sku ?? '');
    _priceController = TextEditingController(
      text: widget.product != null
          ? widget.product!.price.round().toString()
          : '',
    );
    _descriptionController = TextEditingController(
      text: widget.product?.description ?? '',
    );
    _selectedCategoryId = widget.product?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    _isAvailable = widget.product?.isAvailable ?? true;
    _isActive = widget.product?.isActive ?? true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(catalogControllerProvider.notifier).clearFormError();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _imageError = null);
    try {
      final image = await ImageUploadHelper.pickValidatedImage();
      if (image != null && mounted) {
        setState(() => _pickedImage = image);
      }
    } on ImageUploadValidationException catch (error) {
      if (mounted) setState(() => _imageError = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _imageError = 'Gagal memilih foto produk.');
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) {
      setState(() => _imageError = 'Pilih kategori produk terlebih dahulu.');
      return;
    }

    final price = double.tryParse(
          _priceController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
        ) ??
        0;

    final notifier = ref.read(catalogControllerProvider.notifier);
    final ok = _isEditing
        ? await notifier.updateProduct(
            id: widget.product!.id,
            categoryId: _selectedCategoryId!,
            name: _nameController.text.trim(),
            price: price,
            sku: _skuController.text.trim(),
            description: _descriptionController.text.trim(),
            isAvailable: _isAvailable,
            isActive: _isActive,
            image: _pickedImage,
          )
        : await notifier.createProduct(
            categoryId: _selectedCategoryId!,
            name: _nameController.text.trim(),
            price: price,
            sku: _skuController.text.trim(),
            description: _descriptionController.text.trim(),
            isAvailable: _isAvailable,
            image: _pickedImage,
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
                _isEditing ? 'Ubah Produk' : 'Tambah Produk',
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

              // Foto Produk tervalidasi
              Row(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _pickedImage != null
                        ? Image.memory(_pickedImage!.bytes, fit: BoxFit.cover)
                        : (widget.product?.localImageBytes != null
                            ? Image.memory(
                                widget.product!.localImageBytes!,
                                fit: BoxFit.cover,
                              )
                            : const Icon(
                                CupertinoIcons.photo,
                                color: AppColors.secondaryDark,
                              )),
                  ),
                  const SizedBox(width: AppSpacing.gutter),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: state.isSubmitting ? null : _pickImage,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                          ),
                          icon: const Icon(CupertinoIcons.camera, size: 16),
                          label: Text(
                            _pickedImage == null
                                ? 'Pilih Foto Produk'
                                : 'Ganti Foto',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _pickedImage != null
                              ? _pickedImage!.fileName
                              : 'Format JPG/PNG/WEBP, maks. 2 MB',
                          style: AppTypography.labelSm(
                            color: _imageError != null
                                ? AppColors.error
                                : AppColors.textSecondary,
                          ),
                        ),
                        if (_imageError != null)
                          Text(
                            _imageError!,
                            style: AppTypography.labelSm(color: AppColors.error),
                          ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.md),
              Text(
                'Kategori',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<int>(
                key: const Key('product_category_dropdown'),
                isExpanded: true,
                initialValue: _selectedCategoryId,
                items: [
                  for (final cat in widget.categories)
                    DropdownMenuItem(
                      value: cat.id,
                      child: Text(cat.name),
                    ),
                ],
                onChanged: state.isSubmitting
                    ? null
                    : (val) => setState(() => _selectedCategoryId = val),
                decoration: const InputDecoration(
                  hintText: 'Pilih kategori',
                ),
                validator: (val) =>
                    val == null ? 'Kategori wajib dipilih.' : null,
              ),

              const SizedBox(height: AppSpacing.md),
              Text(
                'Nama Produk',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('product_name_field'),
                controller: _nameController,
                enabled: !state.isSubmitting,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Caramel Macchiato',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama produk wajib diisi.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Harga Jual (Rp)',
                          style: AppTypography.labelMd(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextFormField(
                          key: const Key('product_price_field'),
                          controller: _priceController,
                          enabled: !state.isSubmitting,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: '25000',
                          ),
                          validator: (value) {
                            final parsed = double.tryParse(
                              (value ?? '').replaceAll(RegExp(r'[^0-9.]'), ''),
                            );
                            if (parsed == null || parsed <= 0) {
                              return 'Harga harus > 0.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gutter),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SKU (Opsional)',
                          style: AppTypography.labelMd(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextFormField(
                          controller: _skuController,
                          enabled: !state.isSubmitting,
                          decoration: const InputDecoration(
                            hintText: 'COF-010',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                  hintText: 'Catatan rasa atau komposisi singkat',
                ),
              ),

              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tersedia untuk Dijual di POS',
                      style: AppTypography.bodyMd(),
                    ),
                  ),
                  CupertinoSwitch(
                    value: _isAvailable,
                    activeTrackColor: AppColors.success,
                    onChanged: state.isSubmitting
                        ? null
                        : (val) => setState(() => _isAvailable = val),
                  ),
                ],
              ),
              if (_isEditing) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Status Produk Aktif',
                        style: AppTypography.bodyMd(),
                      ),
                    ),
                    CupertinoSwitch(
                      value: _isActive,
                      activeTrackColor: AppColors.primary,
                      onChanged: state.isSubmitting
                          ? null
                          : (val) => setState(() => _isActive = val),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                key: const Key('product_submit_button'),
                onPressed: state.isSubmitting ? null : _submit,
                child: state.isSubmitting
                    ? const BouncingDotsLoader.button()
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Produk'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
