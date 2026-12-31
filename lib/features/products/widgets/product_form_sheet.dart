import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../stock/models/ingredient_model.dart';
import '../../stock/providers/stock_providers.dart';
import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/recipe_item_model.dart';
import '../providers/product_providers.dart';
import '../repositories/product_repository.dart';
import 'ios_toggle_switch.dart';
import 'recipe_editor_section.dart';

/// Membuka Bottom Sheet Form Produk & Editor Resep HPP terintegrasi.
Future<void> showProductFormSheet(
  BuildContext context, {
  ProductModel? existingProduct,
  List<RecipeItemModel> initialRecipes = const <RecipeItemModel>[],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ProductFormSheet(
      existingProduct: existingProduct,
      initialRecipes: initialRecipes,
    ),
  );
}

/// Bottom Sheet Tambah/Edit Produk lengkap dengan Editor Resep HPP
/// yang menghitung Total HPP dan Estimasi Laba Kotor secara real-time sebelum disimpan.
class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({
    super.key,
    this.existingProduct,
    this.initialRecipes = const <RecipeItemModel>[],
  });

  final ProductModel? existingProduct;
  final List<RecipeItemModel> initialRecipes;

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _imageUrlController;
  late final List<RecipeDraftEntry> _recipeEntries;

  String? _selectedCategoryId;
  late bool _isActive;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existingProduct != null;

  @override
  void initState() {
    super.initState();
    final product = widget.existingProduct;
    _nameController = TextEditingController(text: product?.name ?? '');
    _priceController = TextEditingController(
      text: product == null
          ? ''
          : (product.price == product.price.roundToDouble()
              ? product.price.toInt().toString()
              : product.price.toString()),
    );
    _imageUrlController = TextEditingController(text: product?.imageUrl ?? '');
    _selectedCategoryId = product?.categoryId;
    _isActive = product?.isActive ?? true;

    _recipeEntries = widget.initialRecipes
        .map(
          (item) => RecipeDraftEntry(
            id: item.id,
            ingredientId: item.ingredientId,
            quantityUsed: item.quantityUsed,
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _imageUrlController.dispose();
    for (final entry in _recipeEntries) {
      entry.dispose();
    }
    super.dispose();
  }

  void _addIngredient(IngredientModel ingredient) {
    final defaultQty = switch (ingredient.unit) {
      IngredientUnit.pcs => 1.0,
      IngredientUnit.gr => 15.0,
      IngredientUnit.ml => 100.0,
    };
    setState(() {
      _recipeEntries.add(
        RecipeDraftEntry(
          id: 'rec-${DateTime.now().microsecondsSinceEpoch}-${_recipeEntries.length}',
          ingredientId: ingredient.id,
          quantityUsed: defaultQty,
        ),
      );
    });
  }

  void _removeRecipeEntry(int index) {
    setState(() {
      final removed = _recipeEntries.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _submit(List<CategoryModel> categories) async {
    if (!_formKey.currentState!.validate()) return;

    final categoryId =
        _selectedCategoryId ?? (categories.isNotEmpty ? categories.first.id : null);
    if (categoryId == null) {
      await _showErrorDialog(
        title: 'Kategori Belum Tersedia',
        message: 'Tambahkan minimal satu kategori sebelum membuat produk.',
      );
      return;
    }

    final name = _nameController.text.trim();
    final price = InventoryFormatters.parseNumber(_priceController.text) ?? 0;
    final rawImage = _imageUrlController.text.trim();
    final imageUrl = rawImage.isEmpty ? null : rawImage;

    setState(() => _isSubmitting = true);

    try {
      final notifier = ref.read(productsProvider.notifier);
      if (_isEditing) {
        final existing = widget.existingProduct!;
        final recipeItems = _recipeEntries
            .map((entry) => entry.toRecipeItem(existing.id))
            .toList();
        await notifier.updateProduct(
          existing.copyWith(
            categoryId: categoryId,
            name: name,
            price: price,
            isActive: _isActive,
            imageUrl: imageUrl,
            clearImageUrl: imageUrl == null,
          ),
          recipeItems: recipeItems,
        );
      } else {
        final newId = 'prod-${DateTime.now().microsecondsSinceEpoch}';
        final recipeItems = _recipeEntries
            .map((entry) => entry.toRecipeItem(newId))
            .toList();
        await notifier.addProduct(
          id: newId,
          categoryId: categoryId,
          name: name,
          price: price,
          isActive: _isActive,
          imageUrl: imageUrl,
          recipeItems: recipeItems,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            _isEditing
                ? 'Produk "$name" berhasil diperbarui.'
                : 'Produk "$name" berhasil ditambahkan.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on ProductRepositoryException catch (e) {
      if (!mounted) return;
      await _showErrorDialog(
        title: 'Gagal Menyimpan Produk',
        message: e.message,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showErrorDialog({
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: InventoryColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text(title, style: InventoryTextStyles.navTitle()),
        content: Text(
          message,
          style: InventoryTextStyles.text(
            fontSize: 14,
            color: InventoryColors.textSecondary,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Mengerti',
              style: InventoryTextStyles.text(
                fontWeight: FontWeight.w600,
                color: InventoryColors.iosBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? const <CategoryModel>[];
    final allIngredients =
        ref.watch(stockProvider).asData?.value ?? const <IngredientModel>[];
    final ingredientMap = ref.watch(ingredientMapProvider);

    final effectiveCategoryId =
        _selectedCategoryId ?? (categories.isNotEmpty ? categories.first.id : null);
    final currentPrice =
        InventoryFormatters.parseNumber(_priceController.text) ?? 0.0;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: InventoryColors.canvas,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(InventoryRadii.sheet),
        ),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Drag Handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: InventoryColors.warmBeigeBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _isEditing ? 'Ubah Produk' : 'Tambah Produk Baru',
                      style: InventoryTextStyles.navTitle(),
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.cancel_rounded,
                      color: InventoryColors.textSecondary,
                      size: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Nama Produk
              _Label('Nama Produk'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: InventoryTextStyles.text(fontSize: 15),
                decoration: buildInventoryInputDecoration(
                  hintText: 'Contoh: Aren Latte',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama produk wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Kategori Produk
              _Label('Kategori'),
              const SizedBox(height: 6),
              if (categories.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: InventoryColors.warningBg,
                    borderRadius: BorderRadius.circular(InventoryRadii.input),
                  ),
                  child: Text(
                    'Belum ada kategori. Tambahkan kategori terlebih dahulu di Tab Kategori.',
                    style: InventoryTextStyles.text(
                      fontSize: 12,
                      color: InventoryColors.warningText,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories.map((category) {
                    final isSelected = category.id == effectiveCategoryId;
                    return GestureDetector(
                      onTap: () =>
                          setState(() => _selectedCategoryId = category.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? InventoryColors.primaryEspresso
                              : InventoryColors.warmBeige,
                          borderRadius:
                              BorderRadius.circular(InventoryRadii.pill),
                        ),
                        child: Text(
                          category.name,
                          style: InventoryTextStyles.text(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? Colors.white
                                : InventoryColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 14),

              // Harga Jual
              _Label('Harga Jual'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _priceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                style: InventoryTextStyles.numericPrimary(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                decoration: buildInventoryInputDecoration(
                  hintText: '28000',
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  final parsed = InventoryFormatters.parseNumber(value ?? '');
                  if (parsed == null) return 'Harga jual wajib berupa angka.';
                  if (parsed < 0) return 'Harga jual tidak boleh negatif.';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // URL Gambar (Opsional)
              _Label('URL Gambar (Opsional)'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _imageUrlController,
                keyboardType: TextInputType.url,
                style: InventoryTextStyles.text(fontSize: 14),
                decoration: buildInventoryInputDecoration(
                  hintText: 'https://...',
                ),
              ),
              const SizedBox(height: 14),

              // Toggle Status Aktif / Tersedia
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: InventoryColors.cardSurface,
                  borderRadius: BorderRadius.circular(InventoryRadii.input),
                  border: Border.all(color: InventoryColors.cardBorder),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Status Produk Tersedia',
                            style: InventoryTextStyles.text(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _isActive
                                ? 'Aktif dan tampil di layar kasir (POS)'
                                : 'Nonaktif sementara dari layar kasir',
                            style: InventoryTextStyles.text(
                              fontSize: 12,
                              color: InventoryColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IosToggleSwitch(
                      value: _isActive,
                      onChanged: (next) => setState(() => _isActive = next),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Editor Resep HPP Real-Time
              RecipeEditorSection(
                sellingPrice: currentPrice,
                entries: _recipeEntries,
                allIngredients: allIngredients,
                ingredientMap: ingredientMap,
                onAddIngredient: _addIngredient,
                onRemoveEntry: _removeRecipeEntry,
                onQuantityChanged: () => setState(() {}),
              ),
              const SizedBox(height: 22),

              // Tombol Simpan Utama
              SizedBox(
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: InventoryColors.primaryEspresso,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(InventoryRadii.input),
                    ),
                  ),
                  onPressed: _isSubmitting ? null : () => _submit(categories),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
                          style: InventoryTextStyles.text(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: InventoryTextStyles.text(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
