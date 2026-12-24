import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/router.dart';
import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/utils/image_upload_helper.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../../core/widgets/product_image_frame.dart';
import '../../../inventory/data/repositories/inventory_repository_impl.dart';
import '../../../inventory/domain/entities/inventory_entities.dart';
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

class _DraftRecipeRow {
  const _DraftRecipeRow({
    required this.ingredient,
    required this.quantity,
  });

  final Ingredient ingredient;
  final double quantity;

  double get lineCost => ingredient.costPerUnit * quantity;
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
  final TextEditingController _recipeQtyController = TextEditingController();

  // Langkah 0 = Susun Resep (wajib saat tambah produk baru), Langkah 1 = Detail & Foto.
  late int _currentStep;

  // Data Resep (wajib untuk produk baru)
  bool _isLoadingIngredients = false;
  List<Ingredient> _ingredients = const [];
  int? _selectedIngredientId;
  final List<_DraftRecipeRow> _recipeRows = [];
  String? _recipeError;

  // Data Detail Produk
  int? _selectedCategoryId;
  late bool _isAvailable;
  late bool _isActive;
  SelectedUploadImage? _pickedImage;
  String? _imageError;

  bool get _isEditing => widget.product != null;

  double get _draftHpp =>
      _recipeRows.fold<double>(0, (sum, row) => sum + row.lineCost);

  double get _parsedPrice =>
      double.tryParse(
        _priceController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
      ) ??
      0;

  @override
  void initState() {
    super.initState();
    _currentStep = _isEditing ? 1 : 0;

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
      if (!mounted) return;
      ref.read(catalogControllerProvider.notifier).clearFormError();
      if (!_isEditing) {
        _loadIngredients();
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _recipeQtyController.dispose();
    super.dispose();
  }

  Future<void> _loadIngredients() async {
    setState(() {
      _isLoadingIngredients = true;
      _recipeError = null;
    });
    try {
      final list =
          await ref.read(inventoryRepositoryProvider).getIngredients();
      if (!mounted) return;
      setState(() {
        _ingredients = list;
        _selectedIngredientId = list.isNotEmpty ? list.first.id : null;
        _isLoadingIngredients = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingIngredients = false;
        _recipeError = 'Gagal memuat daftar bahan baku dari stok.';
      });
    }
  }

  void _addRecipeIngredient() {
    setState(() => _recipeError = null);
    final ingId = _selectedIngredientId;
    if (ingId == null) {
      setState(() => _recipeError = 'Pilih bahan baku terlebih dahulu.');
      return;
    }

    final qty = double.tryParse(
      _recipeQtyController.text.trim().replaceAll(',', '.'),
    );
    if (qty == null || qty <= 0) {
      setState(
        () => _recipeError = 'Masukkan takaran bahan yang valid (harus > 0).',
      );
      return;
    }

    final ingredient =
        _ingredients.where((item) => item.id == ingId).firstOrNull;
    if (ingredient == null) return;

    final existingIdx =
        _recipeRows.indexWhere((row) => row.ingredient.id == ingId);
    setState(() {
      if (existingIdx != -1) {
        _recipeRows[existingIdx] = _DraftRecipeRow(
          ingredient: ingredient,
          quantity: qty,
        );
      } else {
        _recipeRows.add(_DraftRecipeRow(ingredient: ingredient, quantity: qty));
      }
      _recipeQtyController.clear();
    });
  }

  void _proceedToProductDetails() {
    if (_recipeRows.isEmpty) {
      setState(() {
        _recipeError =
            'Masukkan minimal 1 bahan baku resep terlebih dahulu sebelum membuat produk.';
      });
      return;
    }
    setState(() {
      _recipeError = null;
      _currentStep = 1;
    });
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
    if (!_isEditing && _recipeRows.isEmpty) {
      setState(() {
        _currentStep = 0;
        _recipeError =
            'Masukkan minimal 1 bahan baku resep terlebih dahulu sebelum membuat produk.';
      });
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedCategoryId == null) {
      setState(() => _imageError = 'Pilih kategori produk terlebih dahulu.');
      return;
    }

    final price = _parsedPrice;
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
            recipeItems: _recipeRows
                .map(
                  (row) => (
                    ingredientId: row.ingredient.id,
                    quantity: row.quantity,
                  ),
                )
                .toList(),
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

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            bottomInset + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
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
                  _isEditing ? 'Ubah Produk' : 'Tambah Produk Baru',
                  style: AppTypography.headlineMd(),
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _StepIndicatorBar(currentStep: _currentStep),
                ],
                if (state.formErrorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.errorSurface,
                      borderRadius: BorderRadius.circular(AppRadius.base),
                    ),
                    child: Text(
                      state.formErrorMessage!,
                      style: AppTypography.labelMd(color: AppColors.error),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (_currentStep == 0 && !_isEditing)
                  _buildRecipeStep(context, state)
                else
                  _buildDetailsStep(context, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecipeStep(BuildContext context, CatalogState state) {
    final selectedIngredient = _ingredients
        .where((i) => i.id == _selectedIngredientId)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          decoration: BoxDecoration(
            color: AppColors.secondarySurface.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(
              color: AppColors.secondary.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.list_bullet_below_rectangle,
                size: 18,
                color: AppColors.secondaryDark,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Susun resep bahan baku terlebih dahulu sebelum mengisi detail menu agar HPP dan pemotongan stok otomatis akurat.',
                  style: AppTypography.labelSm(color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isLoadingIngredients)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(child: CupertinoActivityIndicator()),
          )
        else if (_ingredients.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warningSurface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.exclamationmark_triangle_fill,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Belum Ada Bahan Baku di Stok',
                        style: AppTypography.labelLg(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Tambahkan minimal 1 bahan baku di menu Stok terlebih dahulu agar Anda dapat menyusun resep dan membuat produk baru.',
                  style: AppTypography.labelMd(color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop(false);
                    context.go(AppRoutes.ownerInventory);
                  },
                  icon: const Icon(CupertinoIcons.layers_fill, size: 17),
                  label: const Text('Buka Menu Stok & Bahan Baku'),
                ),
              ],
            ),
          )
        else ...[
          Text(
            'Pilih Bahan Baku',
            style: AppTypography.labelMd(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          DropdownButtonFormField<int>(
            key: const Key('product_recipe_ingredient_dropdown'),
            isExpanded: true,
            initialValue: _selectedIngredientId,
            items: [
              for (final ing in _ingredients)
                DropdownMenuItem(
                  value: ing.id,
                  child: Text(
                    '${ing.name} (${ing.unit.label} • ${FormatRupiah.format(ing.costPerUnit)})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (val) => setState(() => _selectedIngredientId = val),
            decoration: const InputDecoration(hintText: 'Pilih bahan baku'),
          ),
          const SizedBox(height: AppSpacing.gutter),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Takaran per 1 Porsi (${selectedIngredient?.unit.label ?? 'unit'})',
                      style: AppTypography.labelMd(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextField(
                      key: const Key('product_recipe_qty_field'),
                      controller: _recipeQtyController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        hintText: selectedIngredient?.unit == IngredientUnit.pcs
                            ? 'Contoh: 1'
                            : 'Contoh: 18',
                      ),
                      onSubmitted: (_) => _addRecipeIngredient(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  key: const Key('product_recipe_add_button'),
                  onPressed: _addRecipeIngredient,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(CupertinoIcons.add, size: 16),
                  label: const Text('Tambah'),
                ),
              ),
            ],
          ),
          if (_recipeError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _recipeError!,
              key: const Key('product_recipe_error_text'),
              style: AppTypography.labelMd(color: AppColors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (_recipeRows.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                'Belum ada bahan ditambahkan ke resep. Tambahkan minimal 1 bahan baku di atas.',
                style: AppTypography.labelMd(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            Container(
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  for (int i = 0; i < _recipeRows.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _recipeRows[i].ingredient.name,
                                  style: AppTypography.labelLg(),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${FormatRupiah.formatQuantity(_recipeRows[i].quantity, _recipeRows[i].ingredient.unit.label)} × ${FormatRupiah.format(_recipeRows[i].ingredient.costPerUnit)}',
                                  style: AppTypography.labelSm(
                                    color: AppColors.textSecondary,
                                  ).tabular,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            FormatRupiah.format(_recipeRows[i].lineCost),
                            style: AppTypography.labelMd(
                              color: AppColors.primary,
                            ).tabular,
                          ),
                          IconButton(
                            tooltip: 'Hapus bahan dari resep',
                            onPressed: () =>
                                setState(() => _recipeRows.removeAt(i)),
                            icon: const Icon(
                              CupertinoIcons.trash,
                              size: 16,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != _recipeRows.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.secondarySurface,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Estimasi HPP (${_recipeRows.length} bahan)',
                      style: AppTypography.labelMd(color: AppColors.primary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    FormatRupiah.format(_draftHpp),
                    style: AppTypography.titleSm(color: AppColors.primary)
                        .tabular,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          ElevatedButton.icon(
            key: const Key('product_recipe_next_button'),
            onPressed: _proceedToProductDetails,
            icon: const Icon(CupertinoIcons.arrow_right, size: 17),
            label: const Text('Lanjut ke Detail Produk'),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailsStep(BuildContext context, CatalogState state) {
    final effectiveHpp =
        _isEditing ? (widget.product?.estimatedHpp ?? 0.0) : _draftHpp;
    final margin = _parsedPrice - effectiveHpp;
    final marginPct = _parsedPrice <= 0 ? 0.0 : (margin / _parsedPrice) * 100;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_isEditing) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gutter,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppColors.successSurface,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Resep siap: ${_recipeRows.length} bahan • HPP ${FormatRupiah.format(_draftHpp)}',
                      style: AppTypography.labelMd(color: AppColors.primary)
                          .tabular,
                    ),
                  ),
                  TextButton(
                    onPressed: state.isSubmitting
                        ? null
                        : () => setState(() => _currentStep = 0),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Ubah Resep'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // Pratinjau & Unggah Foto Produk yang proporsional (16:10 cover)
          Text(
            'Foto Produk',
            style: AppTypography.labelMd(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Stack(
            children: [
              SizedBox(
                height: 168,
                width: double.infinity,
                child: ProductImageFrame(
                  localImageBytes:
                      _pickedImage?.bytes ?? widget.product?.localImageBytes,
                  imageUrl: _pickedImage == null ? widget.product?.imageUrl : null,
                  borderRadius: AppRadius.card,
                  placeholderIconSize: 42,
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_pickedImage != null) ...[
                      Material(
                        color: AppColors.primary.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: InkWell(
                          onTap: state.isSubmitting
                              ? null
                              : () => setState(() => _pickedImage = null),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  CupertinoIcons.xmark,
                                  size: 13,
                                  color: AppColors.textOnPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Batal',
                                  style: AppTypography.labelSm(
                                    color: AppColors.textOnPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Material(
                      color: AppColors.surface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: InkWell(
                        onTap: state.isSubmitting ? null : _pickImage,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.camera_fill,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                (_pickedImage != null ||
                                        widget.product?.localImageBytes !=
                                            null ||
                                        (widget.product?.imageUrl?.isNotEmpty ??
                                            false))
                                    ? 'Ganti Foto'
                                    : 'Pilih Foto',
                                style: AppTypography.labelSm(
                                  color: AppColors.primary,
                                ).copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _imageError ??
                (_pickedImage != null
                    ? 'Terpilih: ${_pickedImage!.fileName}'
                    : 'Format JPG/PNG/WEBP, maks. 2 MB • Otomatis menyesuaikan bingkai menu'),
            style: AppTypography.labelSm(
              color: _imageError != null
                  ? AppColors.error
                  : AppColors.textSecondary,
            ),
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
            decoration: const InputDecoration(hintText: 'Pilih kategori'),
            validator: (val) => val == null ? 'Kategori wajib dipilih.' : null,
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
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(hintText: '25000'),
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
                      decoration: const InputDecoration(hintText: 'COF-010'),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (_parsedPrice > 0 && effectiveHpp > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  margin >= 0
                      ? CupertinoIcons.graph_circle_fill
                      : CupertinoIcons.exclamationmark_circle_fill,
                  size: 14,
                  color: margin >= 0 ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Estimasi Margin: ${FormatRupiah.format(margin)} (${marginPct.toStringAsFixed(0)}%)',
                    style: AppTypography.labelSm(
                      color: margin >= 0 ? AppColors.success : AppColors.error,
                    ).tabular,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],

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
          Row(
            children: [
              if (!_isEditing) ...[
                OutlinedButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () => setState(() => _currentStep = 0),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: const Text('Kembali'),
                ),
                const SizedBox(width: AppSpacing.gutter),
              ],
              Expanded(
                child: ElevatedButton(
                  key: const Key('product_submit_button'),
                  onPressed: state.isSubmitting ? null : _submit,
                  child: state.isSubmitting
                      ? const BouncingDotsLoader.button()
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Produk'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepIndicatorBar extends StatelessWidget {
  const _StepIndicatorBar({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StepPill(
            stepNumber: 1,
            label: 'Resep (Wajib)',
            isActive: currentStep == 0,
            isCompleted: currentStep > 0,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StepPill(
            stepNumber: 2,
            label: 'Detail & Foto',
            isActive: currentStep == 1,
            isCompleted: false,
          ),
        ),
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.stepNumber,
    required this.label,
    required this.isActive,
    required this.isCompleted,
  });

  final int stepNumber;
  final String label;
  final bool isActive;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive
        ? AppColors.primary
        : isCompleted
            ? AppColors.successSurface
            : AppColors.secondarySurface;
    final fgColor = isActive
        ? AppColors.textOnPrimary
        : isCompleted
            ? AppColors.success
            : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.base),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isCompleted
                ? CupertinoIcons.checkmark_circle_fill
                : (stepNumber == 1
                    ? CupertinoIcons.list_bullet
                    : CupertinoIcons.cube_box),
            size: 14,
            color: fgColor,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$stepNumber. $label',
              style: AppTypography.labelSm(color: fgColor).copyWith(
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
