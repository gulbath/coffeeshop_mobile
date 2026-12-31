import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../stock/widgets/inventory_design_tokens.dart';
import '../models/category_model.dart';
import '../providers/product_providers.dart';
import '../repositories/product_repository.dart';
import 'ios_toggle_switch.dart';

/// Membuka Bottom Sheet Tambah atau Ubah Kategori Menu.
Future<void> showCategoryFormSheet(
  BuildContext context, {
  CategoryModel? existingCategory,
  int linkedProductCount = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CategoryFormSheet(
      existingCategory: existingCategory,
      linkedProductCount: linkedProductCount,
    ),
  );
}

/// Bottom Sheet Tambah/Edit Kategori + Toggle Aktif/Nonaktif + Hapus Kategori
/// (dengan dialog penolakan jika kategori masih dipakai produk aktif maupun nonaktif).
class CategoryFormSheet extends ConsumerStatefulWidget {
  const CategoryFormSheet({
    super.key,
    this.existingCategory,
    this.linkedProductCount = 0,
  });

  final CategoryModel? existingCategory;
  final int linkedProductCount;

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late bool _isActive;
  bool _isSubmitting = false;

  bool get _isEditing => widget.existingCategory != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingCategory?.name ?? '',
    );
    _isActive = widget.existingCategory?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    setState(() => _isSubmitting = true);

    try {
      final notifier = ref.read(categoriesProvider.notifier);
      if (_isEditing) {
        await notifier.updateCategory(
          widget.existingCategory!.copyWith(
            name: name,
            isActive: _isActive,
          ),
        );
      } else {
        await notifier.addCategory(
          name: name,
          isActive: _isActive,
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
                ? 'Kategori "$name" berhasil diperbarui.'
                : 'Kategori "$name" berhasil ditambahkan.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on ProductRepositoryException catch (e) {
      if (!mounted) return;
      await _showErrorDialog(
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
    final category = widget.existingCategory;
    if (category == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: InventoryColors.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: Text('Hapus Kategori?', style: InventoryTextStyles.navTitle()),
        content: Text(
          'Kategori "${category.name}" akan dihapus permanen dari daftar kategori menu.',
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
      await ref.read(categoriesProvider.notifier).deleteCategory(category.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: InventoryColors.primaryEspresso,
          content: Text(
            'Kategori "${category.name}" telah dihapus.',
            style: InventoryTextStyles.text(color: Colors.white),
          ),
        ),
      );
    } on ProductRepositoryException catch (e) {
      if (!mounted) return;
      await _showErrorDialog(
        title: 'Kategori Tidak Dapat Dihapus',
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
                      _isEditing ? 'Ubah Kategori' : 'Tambah Kategori',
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

              // Nama Kategori
              Text(
                'Nama Kategori',
                style: InventoryTextStyles.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                style: InventoryTextStyles.text(fontSize: 15),
                decoration: buildInventoryInputDecoration(
                  hintText: 'Contoh: Signature, Manual Brew',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama kategori wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Status Aktif/Nonaktif
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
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
                            'Status Kategori Aktif',
                            style: InventoryTextStyles.text(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isActive
                                ? 'Ditampilkan pada filter katalog & POS'
                                : 'Disembunyikan sementara dari menu aktif',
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

              if (_isEditing && widget.linkedProductCount > 0) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: InventoryColors.warmBeige,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: InventoryColors.warmIconBrown,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Kategori ini digunakan oleh ${widget.linkedProductCount} produk dan dilindungi dari penghapusan.',
                          style: InventoryTextStyles.text(
                            fontSize: 12,
                            color: InventoryColors.warmIconBrown,
                            height: 16 / 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // Tombol Simpan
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
                          _isEditing ? 'Simpan Perubahan' : 'Simpan Kategori',
                          style: InventoryTextStyles.text(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),

              // Tombol Hapus (mode Edit)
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
                      'Hapus Kategori',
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
