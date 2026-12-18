import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_controller.dart';

Future<bool?> showIngredientFormSheet(
  BuildContext context, {
  Ingredient? ingredient,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _IngredientFormSheet(ingredient: ingredient),
  );
}

Future<bool?> showRestockSheet(
  BuildContext context, {
  required Ingredient ingredient,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _RestockSheet(ingredient: ingredient),
  );
}

Future<bool?> showStockAdjustmentSheet(
  BuildContext context, {
  required Ingredient ingredient,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _StockAdjustmentSheet(ingredient: ingredient),
  );
}

class _IngredientFormSheet extends ConsumerStatefulWidget {
  const _IngredientFormSheet({this.ingredient});
  final Ingredient? ingredient;

  @override
  ConsumerState<_IngredientFormSheet> createState() =>
      _IngredientFormSheetState();
}

class _IngredientFormSheetState extends ConsumerState<_IngredientFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _stockController;
  late final TextEditingController _minStockController;
  late final TextEditingController _costController;
  late IngredientUnit _unit;

  bool get _isEditing => widget.ingredient != null;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.ingredient?.name ?? '');
    _stockController = TextEditingController(
      text: widget.ingredient != null
          ? widget.ingredient!.currentStock.toString()
          : '0',
    );
    _minStockController = TextEditingController(
      text: widget.ingredient != null
          ? widget.ingredient!.minStock.toString()
          : '',
    );
    _costController = TextEditingController(
      text: widget.ingredient != null
          ? widget.ingredient!.costPerUnit.toString()
          : '',
    );
    _unit = widget.ingredient?.unit ?? IngredientUnit.gram;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _costController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final notifier = ref.read(inventoryControllerProvider.notifier);
    final minStock = double.tryParse(_minStockController.text.trim()) ?? 0;
    final costPerUnit = double.tryParse(_costController.text.trim()) ?? 0;
    final currentStock = double.tryParse(_stockController.text.trim()) ?? 0;

    final ok = _isEditing
        ? await notifier.updateIngredient(
            id: widget.ingredient!.id,
            name: _nameController.text.trim(),
            unit: _unit,
            minStock: minStock,
            costPerUnit: costPerUnit,
          )
        : await notifier.createIngredient(
            name: _nameController.text.trim(),
            unit: _unit,
            currentStock: currentStock,
            minStock: minStock,
            costPerUnit: costPerUnit,
          );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return _SheetContainer(
      bottomInset: bottomInset,
      title: _isEditing ? 'Ubah Bahan Baku' : 'Tambah Bahan Baku',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.formErrorMessage != null) ...[
              Text(
                state.formErrorMessage!,
                style: AppTypography.labelMd(color: AppColors.error),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(
              'Nama Bahan Baku',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('ingredient_name_field'),
              controller: _nameController,
              enabled: !state.isSubmitting,
              decoration: const InputDecoration(
                hintText: 'Contoh: Biji Kopi Arabica',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Nama bahan wajib diisi.'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Satuan',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            CupertinoSlidingSegmentedControl<IngredientUnit>(
              groupValue: _unit,
              backgroundColor: AppColors.secondarySurface,
              thumbColor: AppColors.surface,
              onValueChanged: state.isSubmitting
                  ? (_) {}
                  : (val) {
                      if (val != null) setState(() => _unit = val);
                    },
              children: {
                for (final unit in IngredientUnit.values)
                  unit: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(unit.label),
                  ),
              },
            ),
            const SizedBox(height: AppSpacing.md),
            if (!_isEditing) ...[
              Text(
                'Stok Awal (${_unit.label})',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('ingredient_initial_stock_field'),
                controller: _stockController,
                enabled: !state.isSubmitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: '1000'),
                validator: (v) {
                  final parsed = double.tryParse(v?.trim() ?? '');
                  if (parsed == null || parsed < 0) return 'Stok minimal 0.';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stok Minimum',
                        style: AppTypography.labelMd(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        key: const Key('ingredient_min_stock_field'),
                        controller: _minStockController,
                        enabled: !state.isSubmitting,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(hintText: '500'),
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Tidak valid.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.gutter),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Biaya / ${_unit.label} (Rp)',
                        style: AppTypography.labelMd(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        key: const Key('ingredient_cost_field'),
                        controller: _costController,
                        enabled: !state.isSubmitting,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(hintText: '320'),
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Tidak valid.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              key: const Key('ingredient_submit_button'),
              onPressed: state.isSubmitting ? null : _submit,
              child: state.isSubmitting
                  ? const BouncingDotsLoader.button()
                  : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Bahan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestockSheet extends ConsumerStatefulWidget {
  const _RestockSheet({required this.ingredient});
  final Ingredient ingredient;

  @override
  ConsumerState<_RestockSheet> createState() => _RestockSheetState();
}

class _RestockSheetState extends ConsumerState<_RestockSheet> {
  final _formKey = GlobalKey<FormState>();
  final _qtyController = TextEditingController();
  late final TextEditingController _costController;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _costController = TextEditingController(
      text: widget.ingredient.costPerUnit.toString(),
    );
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final qty = double.tryParse(_qtyController.text.trim()) ?? 0;
    final cost = double.tryParse(_costController.text.trim());
    final ok = await ref
        .read(inventoryControllerProvider.notifier)
        .restockIngredient(
          ingredientId: widget.ingredient.id,
          quantity: qty,
          unitCost: cost,
          notes: _notesController.text.trim(),
        );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);
    final ing = widget.ingredient;

    return _SheetContainer(
      bottomInset: MediaQuery.of(context).viewInsets.bottom,
      title: 'Tambah Stok (Restock)',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${ing.name} • Stok saat ini: ${FormatRupiah.formatQuantity(ing.currentStock, ing.unit.label)}',
              style: AppTypography.labelMd(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Jumlah Masuk (${ing.unit.label})',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('restock_quantity_field'),
              controller: _qtyController,
              enabled: !state.isSubmitting,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(hintText: 'Contoh: 1000'),
              validator: (v) {
                final parsed = double.tryParse(v?.trim() ?? '');
                if (parsed == null || parsed <= 0) {
                  return 'Jumlah restock harus lebih dari 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Biaya per ${ing.unit.label} (Opsional)',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _costController,
              enabled: !state.isSubmitting,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Catatan Supplier (Opsional)',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _notesController,
              enabled: !state.isSubmitting,
              decoration: const InputDecoration(
                hintText: 'Contoh: Supplier pagi / nota #12',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              key: const Key('restock_submit_button'),
              onPressed: state.isSubmitting ? null : _submit,
              child: state.isSubmitting
                  ? const BouncingDotsLoader.button()
                  : const Text('Simpan Restock'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockAdjustmentSheet extends ConsumerStatefulWidget {
  const _StockAdjustmentSheet({required this.ingredient});
  final Ingredient ingredient;

  @override
  ConsumerState<_StockAdjustmentSheet> createState() =>
      _StockAdjustmentSheetState();
}

class _StockAdjustmentSheetState
    extends ConsumerState<_StockAdjustmentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _newStockController;
  final _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _newStockController = TextEditingController(
      text: widget.ingredient.currentStock.toString(),
    );
  }

  @override
  void dispose() {
    _newStockController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final newStock = double.tryParse(_newStockController.text.trim()) ?? 0;
    final ok = await ref
        .read(inventoryControllerProvider.notifier)
        .adjustIngredientStock(
          ingredientId: widget.ingredient.id,
          newStock: newStock,
          reason: _reasonController.text.trim(),
        );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inventoryControllerProvider);
    final ing = widget.ingredient;

    return _SheetContainer(
      bottomInset: MediaQuery.of(context).viewInsets.bottom,
      title: 'Penyesuaian Stok',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${ing.name} • Stok tercatat: ${FormatRupiah.formatQuantity(ing.currentStock, ing.unit.label)}',
              style: AppTypography.labelMd(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Stok Fisik Aktual (${ing.unit.label})',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('adjustment_stock_field'),
              controller: _newStockController,
              enabled: !state.isSubmitting,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                final parsed = double.tryParse(v?.trim() ?? '');
                if (parsed == null || parsed < 0) {
                  return 'Stok aktual tidak boleh negatif.';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Alasan Penyesuaian (Wajib)',
              style: AppTypography.labelMd(color: AppColors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: const Key('adjustment_reason_field'),
              controller: _reasonController,
              enabled: !state.isSubmitting,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Contoh: Stock opname mingguan / tumpah / kedaluwarsa',
              ),
              validator: (v) {
                if (v == null || v.trim().length < 4) {
                  return 'Alasan penyesuaian wajib diisi (minimal 4 karakter).';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              key: const Key('adjustment_submit_button'),
              onPressed: state.isSubmitting ? null : _submit,
              child: state.isSubmitting
                  ? const BouncingDotsLoader.button()
                  : const Text('Simpan Penyesuaian'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetContainer extends StatelessWidget {
  const _SheetContainer({
    required this.bottomInset,
    required this.title,
    required this.child,
  });

  final double bottomInset;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
            Text(title, style: AppTypography.headlineMd()),
            const SizedBox(height: AppSpacing.md),
            child,
          ],
        ),
      ),
    );
  }
}
