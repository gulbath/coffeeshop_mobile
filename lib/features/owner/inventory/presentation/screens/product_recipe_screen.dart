import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/errors/api_exception.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../data/repositories/inventory_repository_impl.dart';
import '../../domain/entities/inventory_entities.dart';

class ProductRecipeScreen extends ConsumerStatefulWidget {
  const ProductRecipeScreen({
    super.key,
    required this.productId,
  });

  final int productId;

  @override
  ConsumerState<ProductRecipeScreen> createState() =>
      _ProductRecipeScreenState();
}

class _ProductRecipeScreenState extends ConsumerState<ProductRecipeScreen> {
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  ProductRecipe? _recipe;
  List<Ingredient> _allIngredients = const [];
  List<RecipeItem> _draftItems = const [];

  int? _selectedIngredientId;
  final _quantityController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final repo = ref.read(inventoryRepositoryProvider);
      final results = await Future.wait([
        repo.getProductRecipe(widget.productId),
        repo.getIngredients(),
      ]);
      final recipe = results[0] as ProductRecipe;
      final ingredients = results[1] as List<Ingredient>;
      if (!mounted) return;
      setState(() {
        _recipe = recipe;
        _allIngredients = ingredients;
        _draftItems = List.of(recipe.items);
        _selectedIngredientId =
            ingredients.isNotEmpty ? ingredients.first.id : null;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal memuat resep produk.';
        });
      }
    }
  }

  double get _liveHpp =>
      _draftItems.fold<double>(0, (sum, item) => sum + item.lineCost);

  double get _sellingPrice => _recipe?.sellingPrice ?? 0;

  double get _liveGrossMargin => _sellingPrice - _liveHpp;

  double get _liveGrossMarginPercent =>
      _sellingPrice <= 0 ? 0 : (_liveGrossMargin / _sellingPrice) * 100;

  void _addIngredientToRecipe() {
    final qty = double.tryParse(_quantityController.text.trim()) ?? 0;
    if (_selectedIngredientId == null || qty <= 0) {
      _showSnack('Pilih bahan dan masukkan takaran lebih dari 0.', isError: true);
      return;
    }

    final ingredient = _allIngredients
        .where((i) => i.id == _selectedIngredientId)
        .firstOrNull;
    if (ingredient == null) return;

    setState(() {
      final existingIdx = _draftItems
          .indexWhere((item) => item.ingredientId == ingredient.id);
      final newItem = RecipeItem(
        ingredientId: ingredient.id,
        ingredientName: ingredient.name,
        unit: ingredient.unit,
        quantity: qty,
        costPerUnit: ingredient.costPerUnit,
      );
      if (existingIdx >= 0) {
        _draftItems[existingIdx] = newItem;
      } else {
        _draftItems = [..._draftItems, newItem];
      }
      _quantityController.clear();
    });
  }

  void _removeItem(int ingredientId) {
    setState(() {
      _draftItems =
          _draftItems.where((i) => i.ingredientId != ingredientId).toList();
    });
  }

  Future<void> _saveRecipe() async {
    setState(() => _isSaving = true);
    try {
      final saved = await ref
          .read(inventoryRepositoryProvider)
          .saveProductRecipe(
            productId: widget.productId,
            items: _draftItems
                .map(
                  (i) => (ingredientId: i.ingredientId, quantity: i.quantity),
                )
                .toList(),
          );
      if (!mounted) return;
      setState(() {
        _recipe = saved;
        _draftItems = List.of(saved.items);
        _isSaving = false;
      });
      _showSnack('Resep produk & estimasi HPP berhasil disimpan.');
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showSnack(error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        _showSnack('Gagal menyimpan resep produk.', isError: true);
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_recipe?.productName ?? 'Resep Produk'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.screenMargin),
                child: SkeletonListView(itemCount: 3),
              )
            : _errorMessage != null
                ? ErrorRetryView(message: _errorMessage!, onRetry: _loadData)
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    children: [
                      // Estimasi HPP & Margin Kotor Real-Time
                      Card(
                        color: AppColors.primary,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ESTIMASI HPP & MARGIN PER 1 PORSI',
                                style: AppTypography.labelSm(
                                  color: AppColors.textOnPrimary
                                      .withValues(alpha: 0.75),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricCol(
                                      label: 'Harga Jual',
                                      value: FormatRupiah.format(_sellingPrice),
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricCol(
                                      label: 'Estimasi HPP',
                                      value: FormatRupiah.format(_liveHpp),
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricCol(
                                      label: 'Margin Kotor',
                                      value:
                                          '${FormatRupiah.format(_liveGrossMargin)} (${_liveGrossMarginPercent.toStringAsFixed(0)}%)',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Tambah Komposisi Bahan
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Tambah Bahan ke Resep',
                                style: AppTypography.titleSm(),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              DropdownButtonFormField<int>(
                                key: const Key('recipe_ingredient_dropdown'),
                                isExpanded: true,
                                initialValue: _selectedIngredientId,
                                items: [
                                  for (final ing in _allIngredients)
                                    DropdownMenuItem(
                                      value: ing.id,
                                      child: Text(
                                        '${ing.name} (${ing.unit.label})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (val) => setState(
                                  () => _selectedIngredientId = val,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('recipe_quantity_field'),
                                      controller: _quantityController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: 'Takaran per porsi (mis. 18)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  ElevatedButton(
                                    key: const Key('recipe_add_item_button'),
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(96, 48),
                                    ),
                                    onPressed: _addIngredientToRecipe,
                                    child: const Text('Tambah'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      Text(
                        'KOMPOSISI RESEP (${_draftItems.length} BAHAN)',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_draftItems.isEmpty)
                        const EmptyState(
                          icon: CupertinoIcons.list_bullet,
                          title: 'Belum Ada Bahan di Resep',
                          subtitle:
                              'Tambahkan komposisi bahan agar stok otomatis terpotong saat transaksi POS.',
                        )
                      else
                        Card(
                          child: Column(
                            children: [
                              for (int i = 0; i < _draftItems.length; i++) ...[
                                ListTile(
                                  title: Text(
                                    _draftItems[i].ingredientName,
                                    style: AppTypography.titleSm(),
                                  ),
                                  subtitle: Text(
                                    '${FormatRupiah.formatQuantity(_draftItems[i].quantity, _draftItems[i].unit.label)} × ${FormatRupiah.format(_draftItems[i].costPerUnit)}',
                                    style: AppTypography.labelMd().tabular,
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        FormatRupiah.format(
                                          _draftItems[i].lineCost,
                                        ),
                                        style: AppTypography.labelLg().tabular,
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus bahan',
                                        icon: const Icon(
                                          CupertinoIcons.trash,
                                          size: 18,
                                          color: AppColors.error,
                                        ),
                                        onPressed: () => _removeItem(
                                          _draftItems[i].ingredientId,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (i != _draftItems.length - 1)
                                  const Divider(indent: 16),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.lg),
                      ElevatedButton(
                        key: const Key('recipe_save_button'),
                        onPressed: _isSaving ? null : _saveRecipe,
                        child: _isSaving
                            ? const BouncingDotsLoader.button()
                            : const Text('Simpan Resep Produk'),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  const _MetricCol({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelSm(
            color: AppColors.textOnPrimary.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.labelLg(color: AppColors.textOnPrimary).tabular,
        ),
      ],
    );
  }
}
