import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../products/models/hpp_calculator.dart';
import '../models/ingredient_model.dart';
import '../providers/stock_providers.dart';
import '../repositories/stock_repository.dart';
import 'inventory_design_tokens.dart';

/// Menampilkan Bottom Sheet Tambah atau Edit Bahan Baku.
Future<void> showIngredientFormSheet(
  BuildContext context, {
  IngredientModel? existingIngredient,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => IngredientFormSheet(
      existingIngredient: existingIngredient,
    ),
  );
}

/// Bottom Sheet Tambah/Edit Bahan Baku dengan kalkulator bantu harga kemasan
/// (input harga beli & isi kemasan -> otomatis menghitung `costPerUnit`).
class IngredientFormSheet extends ConsumerStatefulWidget {
  const IngredientFormSheet({super.key, this.existingIngredient});

  final IngredientModel? existingIngredient;

  @override
  ConsumerState<IngredientFormSheet> createState() =>
      _IngredientFormSheetState();
}

class _IngredientFormSheetState extends ConsumerState<IngredientFormSheet> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _stockController;
  late final TextEditingController _minStockController;
  late final TextEditingController _costPerUnitController;
  late final TextEditingController _packagePriceController;
  late final TextEditingController _packageQtyController;

  late IngredientUnit _selectedUnit;
  bool _showPackageCalculator = false;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existingIngredient != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existingIngredient;
    _selectedUnit = item?.unit ?? IngredientUnit.gr;
    _nameController = TextEditingController(text: item?.name ?? '');
    _stockController = TextEditingController(
      text: item == null ? '' : _plainNumber(item.currentStock),
    );
    _minStockController = TextEditingController(
      text: item == null ? '' : _plainNumber(item.minStock),
    );
    _costPerUnitController = TextEditingController(
      text: item == null ? '' : _plainNumber(item.costPerUnit),
    );
    _packagePriceController = TextEditingController();
    _packageQtyController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _costPerUnitController.dispose();
    _packagePriceController.dispose();
    _packageQtyController.dispose();
    super.dispose();
  }

  String _plainNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  void _recalculateFromPackage() {
    final price = InventoryFormatters.parseNumber(_packagePriceController.text);
    final qty = InventoryFormatters.parseNumber(_packageQtyController.text);
    if (price == null || qty == null || price <= 0 || qty <= 0) {
      setState(() {});
      return;
    }

    final unitCost = HppCalculator.calculateCostPerUnit(
      packagePrice: price,
      packageQuantity: qty,
    );
    final formatted = unitCost == unitCost.roundToDouble()
        ? unitCost.toInt().toString()
        : unitCost.toStringAsFixed(2);
    _costPerUnitController.text = formatted;
    setState(() {});
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final currentStock =
        InventoryFormatters.parseNumber(_stockController.text) ?? 0;
    final minStock =
        InventoryFormatters.parseNumber(_minStockController.text) ?? 0;
    final costPerUnit =
        InventoryFormatters.parseNumber(_costPerUnitController.text) ?? 0;

    setState(() => _isSubmitting = true);

    try {
      final notifier = ref.read(stockProvider.notifier);
      if (_isEditing) {
        final updated = widget.existingIngredient!.copyWith(
          name: name,
          unit: _selectedUnit,
          currentStock: currentStock,
          minStock: minStock,
          costPerUnit: costPerUnit,
        );
        await notifier.updateIngredient(updated);
      } else {
        await notifier.addIngredient(
          name: name,
          unit: _selectedUnit,
          currentStock: currentStock,
          minStock: minStock,
          costPerUnit: costPerUnit,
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
                ? 'Bahan "$name" berhasil diperbarui.'
                : 'Bahan "$name" berhasil ditambahkan.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on StockRepositoryException catch (e) {
      if (!mounted) return;
      await _showCupertinoErrorDialog(
        title: 'Tidak Dapat Menyimpan',
        message: e.message,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final item = widget.existingIngredient;
    if (item == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: InventoryColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text(
          'Hapus Bahan Baku?',
          style: InventoryTextStyles.navTitle(),
        ),
        content: Text(
          'Bahan "${item.name}" akan dihapus permanen dari inventaris.',
          style: InventoryTextStyles.text(
            fontSize: 14,
            color: InventoryColors.textSecondary,
            height: 20 / 14,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: InventoryTextStyles.text(
                fontWeight: FontWeight.w600,
                color: InventoryColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Hapus',
              style: InventoryTextStyles.text(
                fontWeight: FontWeight.w700,
                color: InventoryColors.criticalText,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(stockProvider.notifier).deleteIngredient(item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'Bahan "${item.name}" telah dihapus.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on StockRepositoryException catch (e) {
      if (!mounted) return;
      await _showCupertinoErrorDialog(
        title: 'Gagal Menghapus Bahan',
        message: e.message,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _showCupertinoErrorDialog({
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
            height: 20 / 14,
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
    final parsedCost =
        InventoryFormatters.parseNumber(_costPerUnitController.text);
    final costChanged = _isEditing &&
        parsedCost != null &&
        parsedCost != widget.existingIngredient!.costPerUnit;

    return Container(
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
                      _isEditing ? 'Ubah Bahan Baku' : 'Tambah Bahan Baku',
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

              // Nama Bahan Baku
              _FieldLabel(label: 'Nama Bahan Baku'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: InventoryTextStyles.text(fontSize: 15),
                decoration: buildInventoryInputDecoration(
                  hintText: 'Contoh: Biji Kopi Arabika',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama bahan baku wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Satuan (gr / ml / pcs)
              _FieldLabel(label: 'Satuan Ukur'),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: InventoryColors.warmBeige,
                  borderRadius:
                      BorderRadius.circular(InventoryRadii.segmentContainer),
                ),
                child: Row(
                  children: IngredientUnit.values.map((unit) {
                    final isSelected = unit == _selectedUnit;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedUnit = unit),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? InventoryColors.cardSurface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              InventoryRadii.segmentThumb,
                            ),
                            border: isSelected
                                ? Border.all(
                                    color: InventoryColors.segmentActiveBorder,
                                  )
                                : null,
                          ),
                          child: Text(
                            unit.label,
                            style: InventoryTextStyles.text(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: isSelected
                                  ? InventoryColors.primaryEspresso
                                  : InventoryColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),

              // Stok Awal & Stok Minimum
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _FieldLabel(
                          label: _isEditing ? 'Stok Saat Ini' : 'Stok Awal',
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _stockController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: InventoryTextStyles.numericPrimary(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: buildInventoryInputDecoration(
                            hintText: '0',
                            suffixText: _selectedUnit.label,
                          ),
                          validator: (value) {
                            final parsed =
                                InventoryFormatters.parseNumber(value ?? '');
                            if (parsed == null) return 'Wajib angka';
                            if (parsed < 0) return 'Min 0';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _FieldLabel(label: 'Stok Minimum'),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _minStockController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: InventoryTextStyles.numericPrimary(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: buildInventoryInputDecoration(
                            hintText: '0',
                            suffixText: _selectedUnit.label,
                          ),
                          validator: (value) {
                            final parsed =
                                InventoryFormatters.parseNumber(value ?? '');
                            if (parsed == null) return 'Wajib angka';
                            if (parsed < 0) return 'Min 0';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Kalkulator Bantu Harga Kemasan
              Container(
                decoration: BoxDecoration(
                  color: InventoryColors.warmBeige,
                  borderRadius: BorderRadius.circular(InventoryRadii.input),
                  border: Border.all(color: InventoryColors.warmBeigeBorder),
                ),
                child: Column(
                  children: <Widget>[
                    InkWell(
                      borderRadius: BorderRadius.circular(InventoryRadii.input),
                      onTap: () => setState(
                        () => _showPackageCalculator = !_showPackageCalculator,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.calculate_outlined,
                              size: 18,
                              color: InventoryColors.warmIconBrown,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Kalkulator Harga Kemasan',
                                style: InventoryTextStyles.text(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: InventoryColors.primaryEspresso,
                                ),
                              ),
                            ),
                            Icon(
                              _showPackageCalculator
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: InventoryColors.warmIconBrown,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_showPackageCalculator) ...<Widget>[
                      const Divider(
                        height: 1,
                        color: InventoryColors.warmBeigeBorder,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Masukkan harga beli & isi 1 kemasan untuk menghitung harga pokok per ${_selectedUnit.label} secara otomatis.',
                              style: InventoryTextStyles.text(
                                fontSize: 12,
                                color: InventoryColors.textSecondary,
                                height: 16 / 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: TextField(
                                    controller: _packagePriceController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    onChanged: (_) => _recalculateFromPackage(),
                                    style: InventoryTextStyles.numericPrimary(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: buildInventoryInputDecoration(
                                      hintText: 'Harga beli',
                                      prefixText: 'Rp ',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _packageQtyController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    onChanged: (_) => _recalculateFromPackage(),
                                    style: InventoryTextStyles.numericPrimary(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: buildInventoryInputDecoration(
                                      hintText: 'Isi kemasan',
                                      suffixText: _selectedUnit.label,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Harga Pokok per Satuan
              _FieldLabel(label: 'Harga Pokok per ${_selectedUnit.label}'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _costPerUnitController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                style: InventoryTextStyles.numericPrimary(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: buildInventoryInputDecoration(
                  hintText: '0',
                  prefixText: 'Rp ',
                  suffixText: '/ ${_selectedUnit.label}',
                ),
                validator: (value) {
                  final parsed = InventoryFormatters.parseNumber(value ?? '');
                  if (parsed == null) return 'Harga pokok wajib berupa angka.';
                  if (parsed < 0) return 'Harga pokok tidak boleh negatif.';
                  return null;
                },
              ),
              if (costChanged) ...<Widget>[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: InventoryColors.iosBlueBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: InventoryColors.iosBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Perubahan harga pokok otomatis menghitung ulang HPP semua produk yang memakai bahan ini.',
                          style: InventoryTextStyles.text(
                            fontSize: 12,
                            color: InventoryColors.iosBlue,
                            height: 16 / 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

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
                  onPressed: _isSubmitting ? null : _submit,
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
                          _isEditing ? 'Simpan Perubahan' : 'Simpan Bahan Baku',
                          style: InventoryTextStyles.text(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),

              // Tombol Hapus (khusus mode Edit)
              if (_isEditing) ...<Widget>[
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: InventoryColors.criticalText,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(InventoryRadii.input),
                      ),
                    ),
                    onPressed: _isSubmitting ? null : _confirmDelete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: Text(
                      'Hapus Bahan Baku',
                      style: InventoryTextStyles.text(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: InventoryColors.criticalText,
                      ),
                    ),
                  ),
                ),
              ],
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
      style: InventoryTextStyles.text(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: InventoryColors.textPrimary,
      ),
    );
  }
}
