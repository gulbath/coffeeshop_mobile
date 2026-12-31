import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ingredient_model.dart';
import '../providers/stock_providers.dart';
import '../repositories/stock_repository.dart';
import 'ingredient_card.dart';
import 'inventory_design_tokens.dart';

/// Mode operasi pada Bottom Sheet Update Stok.
enum StockUpdateMode {
  restock('Stok Masuk (+)'),
  opname('Penyesuaian / Opname');

  const StockUpdateMode(this.label);

  final String label;
}

/// Membuka Bottom Sheet Update Stok (dipakai di `StockScreen` dan Quick Restock Notifikasi).
Future<bool?> showStockUpdateSheet(
  BuildContext context, {
  required IngredientModel ingredient,
  StockUpdateMode initialMode = StockUpdateMode.restock,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => StockUpdateSheet(
      ingredient: ingredient,
      initialMode: initialMode,
    ),
  );
}

/// Bottom Sheet Update Stok dengan tab `Stok Masuk (+)` dan `Penyesuaian / Opname`,
/// dilengkapi catatan wajib, preview hasil stok, dan validasi stok tidak boleh negatif.
class StockUpdateSheet extends ConsumerStatefulWidget {
  const StockUpdateSheet({
    super.key,
    required this.ingredient,
    this.initialMode = StockUpdateMode.restock,
  });

  final IngredientModel ingredient;
  final StockUpdateMode initialMode;

  @override
  ConsumerState<StockUpdateSheet> createState() => _StockUpdateSheetState();
}

class _StockUpdateSheetState extends ConsumerState<StockUpdateSheet> {
  final _formKey = GlobalKey<FormState>();

  late StockUpdateMode _mode;
  late final TextEditingController _qtyController;
  late final TextEditingController _noteController;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _qtyController = TextEditingController(
      text: _mode == StockUpdateMode.opname
          ? _plainNumber(widget.ingredient.currentStock)
          : '',
    );
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _plainNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  void _switchMode(StockUpdateMode nextMode) {
    if (_mode == nextMode) return;
    setState(() {
      _mode = nextMode;
      _qtyController.text = nextMode == StockUpdateMode.opname
          ? _plainNumber(widget.ingredient.currentStock)
          : '';
    });
  }

  List<double> get _quickRestockPresets {
    return switch (widget.ingredient.unit) {
      IngredientUnit.pcs => const <double>[10, 25, 50, 100],
      IngredientUnit.gr => const <double>[100, 250, 500, 1000],
      IngredientUnit.ml => const <double>[250, 500, 1000, 2000],
    };
  }

  List<String> get _noteSuggestions {
    return switch (_mode) {
      StockUpdateMode.restock => const <String>[
          'Restok supplier',
          'Belanja harian kedai',
          'Pengisian stok cepat',
        ],
      StockUpdateMode.opname => const <String>[
          'Stock opname harian',
          'Koreksi selisih timbangan',
          'Bahan rusak / tumpah',
        ],
    };
  }

  double? _computeProjectedStock() {
    final parsed = InventoryFormatters.parseNumber(_qtyController.text);
    if (parsed == null) return null;
    if (_mode == StockUpdateMode.restock) {
      if (parsed <= 0) return null;
      return widget.ingredient.currentStock + parsed;
    }
    if (parsed < 0) return null;
    return parsed;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final parsedQty = InventoryFormatters.parseNumber(_qtyController.text)!;
    final note = _noteController.text.trim();

    setState(() => _isSubmitting = true);
    try {
      final notifier = ref.read(stockProvider.notifier);
      if (_mode == StockUpdateMode.restock) {
        await notifier.addStockIn(
          ingredientId: widget.ingredient.id,
          qty: parsedQty,
          note: note,
        );
      } else {
        await notifier.adjustStockOpname(
          ingredientId: widget.ingredient.id,
          newStock: parsedQty,
          note: note,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            _mode == StockUpdateMode.restock
                ? 'Restok ${widget.ingredient.name} (+${InventoryFormatters.quantity(parsedQty, widget.ingredient.unit)}) berhasil.'
                : 'Opname ${widget.ingredient.name} diperbarui menjadi ${InventoryFormatters.quantity(parsedQty, widget.ingredient.unit)}.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on StockRepositoryException catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: InventoryColors.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Gagal Memperbarui Stok',
            style: InventoryTextStyles.navTitle(),
          ),
          content: Text(
            e.message,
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
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final projectedStock = _computeProjectedStock();
    final projectedStatus = projectedStock == null
        ? null
        : widget.ingredient.copyWith(currentStock: projectedStock).status;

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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.ingredient.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: InventoryTextStyles.navTitle(),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: <Widget>[
                            Text(
                              'Saat ini: ${InventoryFormatters.quantity(widget.ingredient.currentStock, widget.ingredient.unit)}',
                              style: InventoryTextStyles.numericSecondary(),
                            ),
                            const SizedBox(width: 8),
                            StockStatusBadge(status: widget.ingredient.status),
                          ],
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
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(
                      Icons.cancel_rounded,
                      color: InventoryColors.textSecondary,
                      size: 24,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Segmented Control Mode (Stok Masuk vs Penyesuaian/Opname)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: InventoryColors.warmBeige,
                  borderRadius:
                      BorderRadius.circular(InventoryRadii.segmentContainer),
                ),
                child: Row(
                  children: StockUpdateMode.values.map((mode) {
                    final isSelected = mode == _mode;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => _switchMode(mode),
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
                            mode.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
              const SizedBox(height: 16),

              // Input Jumlah
              Text(
                _mode == StockUpdateMode.restock
                    ? 'Jumlah Stok Masuk'
                    : 'Stok Fisik Aktual (Opname)',
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _qtyController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                style: InventoryTextStyles.numericPrimary(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                decoration: buildInventoryInputDecoration(
                  hintText: _mode == StockUpdateMode.restock
                      ? 'Masukkan jumlah tambahan'
                      : 'Masukkan stok hasil hitung fisik',
                  prefixText: _mode == StockUpdateMode.restock ? '+ ' : null,
                  suffixText: widget.ingredient.unit.label,
                ),
                validator: (value) {
                  final parsed = InventoryFormatters.parseNumber(value ?? '');
                  if (parsed == null) {
                    return 'Masukkan jumlah angka yang valid.';
                  }
                  if (_mode == StockUpdateMode.restock && parsed <= 0) {
                    return 'Jumlah stok masuk harus lebih dari 0.';
                  }
                  if (_mode == StockUpdateMode.opname && parsed < 0) {
                    return 'Stok hasil opname tidak boleh negatif.';
                  }
                  return null;
                },
              ),

              // Preset tombol cepat untuk Stok Masuk
              if (_mode == StockUpdateMode.restock) ...<Widget>[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickRestockPresets.map((preset) {
                    return GestureDetector(
                      onTap: () {
                        final current =
                            InventoryFormatters.parseNumber(_qtyController.text) ??
                                0;
                        _qtyController.text = _plainNumber(current + preset);
                        setState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: InventoryColors.cardSurface,
                          borderRadius:
                              BorderRadius.circular(InventoryRadii.pill),
                          border: Border.all(
                            color: InventoryColors.cardBorder,
                          ),
                        ),
                        child: Text(
                          '+${InventoryFormatters.quantity(preset, widget.ingredient.unit)}',
                          style: InventoryTextStyles.numericSecondary(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: InventoryColors.safeText,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],

              // Preview Proyeksi Stok Akhir
              if (projectedStock != null && projectedStatus != null) ...<Widget>[
                const SizedBox(height: 14),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Estimasi Stok Baru',
                            style: InventoryTextStyles.text(
                              fontSize: 12,
                              color: InventoryColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            InventoryFormatters.quantity(
                              projectedStock,
                              widget.ingredient.unit,
                            ),
                            style: InventoryTextStyles.numericPrimary(
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      StockStatusBadge(status: projectedStatus),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Catatan Wajib
              Text(
                'Catatan (Wajib)',
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _noteController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
                style: InventoryTextStyles.text(fontSize: 14),
                decoration: buildInventoryInputDecoration(
                  hintText: _mode == StockUpdateMode.restock
                      ? 'Contoh: Restok dari supplier mingguan'
                      : 'Contoh: Hasil stock opname tutup shift',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Catatan mutasi stok wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // Saran cepat catatan
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _noteSuggestions.map((suggestion) {
                  return GestureDetector(
                    onTap: () {
                      _noteController.text = suggestion;
                      setState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: InventoryColors.warmBeige,
                        borderRadius:
                            BorderRadius.circular(InventoryRadii.pill),
                      ),
                      child: Text(
                        suggestion,
                        style: InventoryTextStyles.text(
                          fontSize: 12,
                          color: InventoryColors.primaryEspresso,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Tombol Konfirmasi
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
                          _mode == StockUpdateMode.restock
                              ? 'Konfirmasi Stok Masuk'
                              : 'Simpan Penyesuaian Stok',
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
