import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../stock/models/ingredient_model.dart';
import '../../stock/providers/stock_providers.dart';
import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/hpp_calculator.dart';
import '../models/product_model.dart';
import '../models/recipe_item_model.dart';
import '../providers/product_providers.dart';
import '../repositories/product_repository.dart';

/// Draft satu baris bahan resep sebelum disimpan ke repository.
class RecipeDraftEntry {
  RecipeDraftEntry({
    required this.id,
    required this.ingredientId,
    required double quantityUsed,
  }) : controller = TextEditingController(
          text: quantityUsed == quantityUsed.roundToDouble()
              ? quantityUsed.toInt().toString()
              : quantityUsed.toString(),
        );

  final String id;
  final String ingredientId;
  final TextEditingController controller;

  double get parsedQuantity =>
      InventoryFormatters.parseNumber(controller.text) ?? 0.0;

  RecipeItemModel toRecipeItem(String productId) {
    return RecipeItemModel(
      id: id,
      productId: productId,
      ingredientId: ingredientId,
      quantityUsed: parsedQuantity,
    );
  }

  void dispose() => controller.dispose();
}

/// Membuka Bottom Sheet Editor Resep HPP secara langsung dari tombol `Resep` pada kartu produk.
Future<void> showRecipeEditorSheet(
  BuildContext context, {
  required ProductModel product,
  required List<RecipeItemModel> initialRecipes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _StandaloneRecipeEditorSheet(
      product: product,
      initialRecipes: initialRecipes,
    ),
  );
}

/// Bagian reusable Editor Resep HPP yang menampilkan kalkulasi **Total HPP**,
/// **Estimasi Laba Kotor**, dan **Margin %** secara *real-time* saat bahan ditambah/diubah.
class RecipeEditorSection extends StatelessWidget {
  const RecipeEditorSection({
    super.key,
    required this.sellingPrice,
    required this.entries,
    required this.allIngredients,
    required this.ingredientMap,
    required this.onAddIngredient,
    required this.onRemoveEntry,
    required this.onQuantityChanged,
  });

  final double sellingPrice;
  final List<RecipeDraftEntry> entries;
  final List<IngredientModel> allIngredients;
  final Map<String, IngredientModel> ingredientMap;
  final ValueChanged<IngredientModel> onAddIngredient;
  final ValueChanged<int> onRemoveEntry;
  final VoidCallback onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final draftRecipeModels = entries
        .map(
          (entry) => RecipeItemModel(
            id: entry.id,
            productId: 'draft',
            ingredientId: entry.ingredientId,
            quantityUsed: entry.parsedQuantity,
          ),
        )
        .toList();

    final summary = HppCalculator.calculateSummary(
      sellingPrice: sellingPrice,
      recipeItems: draftRecipeModels,
      ingredientMap: ingredientMap,
    );

    final usedIds = entries.map((e) => e.ingredientId).toSet();
    final availableToAdd =
        allIngredients.where((item) => !usedIds.contains(item.id)).toList();

    final isLoss = summary.grossProfit < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Header Bagian Resep + Tombol Tambah Bahan
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              'Komposisi Resep & HPP',
              style: InventoryTextStyles.text(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: availableToAdd.isEmpty
                  ? null
                  : () => _openIngredientPicker(context, availableToAdd),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 18,
                      color: availableToAdd.isEmpty
                          ? InventoryColors.textSecondary
                          : InventoryColors.iosBlue,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Tambah Bahan',
                      style: InventoryTextStyles.text(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: availableToAdd.isEmpty
                            ? InventoryColors.textSecondary
                            : InventoryColors.iosBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Kartu Ringkasan Real-Time: Total HPP, Estimasi Laba Kotor, Margin %
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: InventoryColors.warmBeige,
            borderRadius: BorderRadius.circular(InventoryRadii.input),
            border: Border.all(color: InventoryColors.warmBeigeBorder),
          ),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Total HPP Produk',
                    style: InventoryTextStyles.text(
                      fontSize: 13,
                      color: InventoryColors.textSecondary,
                    ),
                  ),
                  Text(
                    InventoryFormatters.rupiah(summary.totalHpp),
                    style: InventoryTextStyles.numericPrimary(
                      fontSize: 15,
                      color: InventoryColors.primaryEspresso,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Estimasi Laba Kotor',
                    style: InventoryTextStyles.text(
                      fontSize: 13,
                      color: InventoryColors.textSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        InventoryFormatters.rupiah(summary.grossProfit),
                        style: InventoryTextStyles.numericPrimary(
                          fontSize: 15,
                          color: isLoss
                              ? InventoryColors.criticalText
                              : InventoryColors.safeText,
                        ),
                      ),
                      if (sellingPrice > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isLoss
                                ? InventoryColors.criticalBg
                                : InventoryColors.safeBg,
                            borderRadius:
                                BorderRadius.circular(InventoryRadii.pill),
                          ),
                          child: Text(
                            '${summary.marginPercentage.toStringAsFixed(1)}%',
                            style: InventoryTextStyles.badge(
                              color: isLoss
                                  ? InventoryColors.criticalText
                                  : InventoryColors.safeText,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Daftar Baris Bahan Resep
        if (entries.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            decoration: BoxDecoration(
              color: InventoryColors.cardSurface,
              borderRadius: BorderRadius.circular(InventoryRadii.input),
              border: Border.all(color: InventoryColors.cardBorder),
            ),
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 24,
                  color: InventoryColors.warmIconBrown,
                ),
                const SizedBox(height: 6),
                Text(
                  'Belum ada bahan resep',
                  style: InventoryTextStyles.text(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ketuk "+ Tambah Bahan" untuk menyusun takaran dan menghitung HPP otomatis.',
                  textAlign: TextAlign.center,
                  style: InventoryTextStyles.text(
                    fontSize: 12,
                    color: InventoryColors.textSecondary,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              final ingredient = ingredientMap[entry.ingredientId];
              final unitLabel = ingredient?.unit.label ?? '';
              final unitCost = ingredient?.costPerUnit ?? 0.0;
              final subtotal = HppCalculator.calculateIngredientCost(
                quantityUsed: entry.parsedQuantity,
                costPerUnit: unitCost,
              );

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: InventoryColors.cardSurface,
                  borderRadius: BorderRadius.circular(InventoryRadii.input),
                  border: Border.all(color: InventoryColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                ingredient?.name ??
                                    'Bahan #${entry.ingredientId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: InventoryTextStyles.text(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (ingredient != null)
                                Text(
                                  InventoryFormatters.costPerUnit(
                                    ingredient.costPerUnit,
                                    ingredient.unit,
                                  ),
                                  style: InventoryTextStyles.numericSecondary(
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 30,
                            minHeight: 30,
                          ),
                          onPressed: () => onRemoveEntry(index),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: InventoryColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        SizedBox(
                          width: 132,
                          child: TextFormField(
                            controller: entry.controller,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => onQuantityChanged(),
                            style: InventoryTextStyles.numericPrimary(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: buildInventoryInputDecoration(
                              hintText: 'Takaran',
                              suffixText: unitLabel,
                            ),
                            validator: (value) {
                              final parsed =
                                  InventoryFormatters.parseNumber(value ?? '');
                              if (parsed == null || parsed <= 0) {
                                return '> 0';
                              }
                              return null;
                            },
                          ),
                        ),
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              'Biaya bahan',
                              style: InventoryTextStyles.text(
                                fontSize: 11,
                                color: InventoryColors.textSecondary,
                              ),
                            ),
                            Text(
                              InventoryFormatters.rupiah(subtotal),
                              style: InventoryTextStyles.numericPrimary(
                                fontSize: 14,
                                color: InventoryColors.warmIconBrown,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _openIngredientPicker(
    BuildContext context,
    List<IngredientModel> availableIngredients,
  ) async {
    final selected = await showModalBottomSheet<IngredientModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _IngredientPickerSheet(
        ingredients: availableIngredients,
      ),
    );
    if (selected != null) {
      onAddIngredient(selected);
    }
  }
}

class _IngredientPickerSheet extends StatefulWidget {
  const _IngredientPickerSheet({required this.ingredients});

  final List<IngredientModel> ingredients;

  @override
  State<_IngredientPickerSheet> createState() => _IngredientPickerSheetState();
}

class _IngredientPickerSheetState extends State<_IngredientPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.ingredients.where((item) {
      if (_query.trim().isEmpty) return true;
      return item.name.toLowerCase().contains(_query.trim().toLowerCase());
    }).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      decoration: const BoxDecoration(
        color: InventoryColors.canvas,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(InventoryRadii.sheet),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: InventoryColors.warmBeigeBorder,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Pilih Bahan dari Inventaris',
                  style: InventoryTextStyles.navTitle(),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.cancel_rounded,
                  color: InventoryColors.textSecondary,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            style: InventoryTextStyles.text(fontSize: 14),
            decoration: buildInventoryInputDecoration(
              hintText: 'Cari bahan baku...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: InventoryColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Tidak ada bahan baku yang cocok.',
                      style: InventoryTextStyles.text(
                        color: InventoryColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return InkWell(
                        borderRadius:
                            BorderRadius.circular(InventoryRadii.input),
                        onTap: () => Navigator.of(context).pop(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: InventoryColors.cardSurface,
                            borderRadius:
                                BorderRadius.circular(InventoryRadii.input),
                            border: Border.all(
                              color: InventoryColors.cardBorder,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.name,
                                      style: InventoryTextStyles.text(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Stok: ${InventoryFormatters.quantity(item.currentStock, item.unit)}',
                                      style:
                                          InventoryTextStyles.numericSecondary(
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                InventoryFormatters.costPerUnit(
                                  item.costPerUnit,
                                  item.unit,
                                ),
                                style: InventoryTextStyles.numericSecondary(
                                  fontWeight: FontWeight.w600,
                                  color: InventoryColors.warmIconBrown,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _StandaloneRecipeEditorSheet extends ConsumerStatefulWidget {
  const _StandaloneRecipeEditorSheet({
    required this.product,
    required this.initialRecipes,
  });

  final ProductModel product;
  final List<RecipeItemModel> initialRecipes;

  @override
  ConsumerState<_StandaloneRecipeEditorSheet> createState() =>
      _StandaloneRecipeEditorSheetState();
}

class _StandaloneRecipeEditorSheetState
    extends ConsumerState<_StandaloneRecipeEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final List<RecipeDraftEntry> _entries;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _entries = widget.initialRecipes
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
    for (final entry in _entries) {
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
      _entries.add(
        RecipeDraftEntry(
          id: 'rec-${DateTime.now().microsecondsSinceEpoch}-${_entries.length}',
          ingredientId: ingredient.id,
          quantityUsed: defaultQty,
        ),
      );
    });
  }

  void _removeEntry(int index) {
    setState(() {
      final removed = _entries.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final items = _entries
          .map((entry) => entry.toRecipeItem(widget.product.id))
          .toList();

      final updated =
          await ref.read(recipesProvider.notifier).saveRecipeForProduct(
                productId: widget.product.id,
                recipeItems: items,
              );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'Resep "${updated.name}" disimpan (HPP: ${InventoryFormatters.rupiah(updated.hpp)}).',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on ProductRepositoryException catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: InventoryColors.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Gagal Menyimpan Resep',
            style: InventoryTextStyles.navTitle(),
          ),
          content: Text(
            e.message,
            style: InventoryTextStyles.text(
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
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final allIngredients =
        ref.watch(stockProvider).asData?.value ?? const <IngredientModel>[];
    final ingredientMap = ref.watch(ingredientMapProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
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
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Resep: ${widget.product.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: InventoryTextStyles.navTitle(),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Harga jual: ${InventoryFormatters.rupiah(widget.product.price)}',
                          style: InventoryTextStyles.numericSecondary(),
                        ),
                      ],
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
              RecipeEditorSection(
                sellingPrice: widget.product.price,
                entries: _entries,
                allIngredients: allIngredients,
                ingredientMap: ingredientMap,
                onAddIngredient: _addIngredient,
                onRemoveEntry: _removeEntry,
                onQuantityChanged: () => setState(() {}),
              ),
              const SizedBox(height: 20),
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
                  onPressed: _isSubmitting ? null : _save,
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
                          'Simpan Resep & Perbarui HPP',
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
