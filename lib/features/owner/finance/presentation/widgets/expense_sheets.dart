import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/utils/image_upload_helper.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../catalog/domain/entities/product.dart';
import '../../domain/entities/finance_entities.dart';
import '../providers/finance_controller.dart';

Future<bool?> showExpenseFormSheet(
  BuildContext context, {
  required List<ExpenseCategory> categories,
  ExpenseItem? expense,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ExpenseFormSheet(
      categories: categories,
      expense: expense,
    ),
  );
}

Future<void> showExpenseCategoriesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ExpenseCategoriesSheet(),
  );
}

class _ExpenseFormSheet extends ConsumerStatefulWidget {
  const _ExpenseFormSheet({
    required this.categories,
    this.expense,
  });

  final List<ExpenseCategory> categories;
  final ExpenseItem? expense;

  @override
  ConsumerState<_ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends ConsumerState<_ExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;
  int? _categoryId;
  late DateTime _expenseDate;
  SelectedUploadImage? _receiptImage;
  String? _imageError;

  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.expense?.title ?? '');
    _amountController = TextEditingController(
      text: widget.expense != null
          ? widget.expense!.amount.round().toString()
          : '',
    );
    _notesController = TextEditingController(text: widget.expense?.notes ?? '');
    _categoryId = widget.expense?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    _expenseDate = widget.expense?.expenseDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) {
      setState(() => _expenseDate = picked);
    }
  }

  Future<void> _pickReceipt() async {
    setState(() => _imageError = null);
    try {
      final img = await ImageUploadHelper.pickValidatedImage();
      if (img != null && mounted) setState(() => _receiptImage = img);
    } on ImageUploadValidationException catch (e) {
      if (mounted) setState(() => _imageError = e.message);
    } catch (_) {
      if (mounted) setState(() => _imageError = 'Gagal memilih bukti foto.');
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_categoryId == null) return;
    final amount = double.tryParse(
          _amountController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
        ) ??
        0;
    final notifier = ref.read(financeControllerProvider.notifier);
    final ok = _isEditing
        ? await notifier.updateExpense(
            id: widget.expense!.id,
            categoryId: _categoryId!,
            title: _titleController.text.trim(),
            amount: amount,
            expenseDate: _expenseDate,
            notes: _notesController.text.trim(),
            receiptImage: _receiptImage,
          )
        : await notifier.createExpense(
            categoryId: _categoryId!,
            title: _titleController.text.trim(),
            amount: amount,
            expenseDate: _expenseDate,
            notes: _notesController.text.trim(),
            receiptImage: _receiptImage,
          );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeControllerProvider);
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
                _isEditing ? 'Ubah Pengeluaran' : 'Catat Pengeluaran',
                style: AppTypography.headlineMd(),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Kategori Pengeluaran',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _categoryId,
                items: [
                  for (final cat in widget.categories)
                    DropdownMenuItem(value: cat.id, child: Text(cat.name)),
                ],
                onChanged: state.isSubmitting
                    ? null
                    : (val) => setState(() => _categoryId = val),
                validator: (val) => val == null ? 'Kategori wajib dipilih.' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Keterangan Pengeluaran',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                key: const Key('expense_title_field'),
                controller: _titleController,
                enabled: !state.isSubmitting,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Beli Es Batu Kristal',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Keterangan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nominal (Rp)',
                          style: AppTypography.labelMd(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextFormField(
                          key: const Key('expense_amount_field'),
                          controller: _amountController,
                          enabled: !state.isSubmitting,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(hintText: '50000'),
                          validator: (v) {
                            final parsed = double.tryParse(
                              (v ?? '').replaceAll(RegExp(r'[^0-9.]'), ''),
                            );
                            if (parsed == null || parsed <= 0) {
                              return 'Nominal > 0.';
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
                          'Tanggal',
                          style: AppTypography.labelMd(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        OutlinedButton.icon(
                          onPressed: state.isSubmitting ? null : _pickDate,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: const Icon(CupertinoIcons.calendar, size: 17),
                          label: Text(FormatRupiah.formatDate(_expenseDate)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Catatan (Opsional)',
                style: AppTypography.labelMd(color: AppColors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _notesController,
                enabled: !state.isSubmitting,
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'Nomor nota / detail'),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: state.isSubmitting ? null : _pickReceipt,
                icon: const Icon(CupertinoIcons.paperclip, size: 17),
                label: Text(
                  _receiptImage != null
                      ? 'Bukti: ${_receiptImage!.fileName}'
                      : 'Lampirkan Bukti Foto (Opsional)',
                ),
              ),
              if (_imageError != null) ...[
                const SizedBox(height: 4),
                Text(
                  _imageError!,
                  style: AppTypography.labelSm(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                key: const Key('expense_submit_button'),
                onPressed: state.isSubmitting ? null : _submit,
                child: state.isSubmitting
                    ? const BouncingDotsLoader.button()
                    : Text(
                        _isEditing
                            ? 'Simpan Perubahan'
                            : 'Simpan Pengeluaran',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpenseCategoriesSheet extends ConsumerStatefulWidget {
  const _ExpenseCategoriesSheet();

  @override
  ConsumerState<_ExpenseCategoriesSheet> createState() =>
      _ExpenseCategoriesSheetState();
}

class _ExpenseCategoriesSheetState
    extends ConsumerState<_ExpenseCategoriesSheet> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    final ok = await ref
        .read(financeControllerProvider.notifier)
        .createExpenseCategory(name);
    if (ok && mounted) _nameController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(financeControllerProvider);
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
          Text('Kategori Pengeluaran', style: AppTypography.headlineMd()),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    hintText: 'Tambah kategori baru...',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(88, 48)),
                onPressed: state.isSubmitting ? null : _add,
                child: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final cat in state.categories)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                CupertinoIcons.tag_fill,
                size: 18,
                color: AppColors.secondaryDark,
              ),
              title: Text(cat.name, style: AppTypography.bodyMd()),
            ),
        ],
      ),
    );
  }
}
