import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../domain/entities/operations_entities.dart';
import '../providers/operations_controller.dart';

class ShopSettingsScreen extends ConsumerStatefulWidget {
  const ShopSettingsScreen({super.key});

  @override
  ConsumerState<ShopSettingsScreen> createState() => _ShopSettingsScreenState();
}

class _ShopSettingsScreenState extends ConsumerState<ShopSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _headerCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _taxPercentCtrl = TextEditingController();
  final _discountPercentCtrl = TextEditingController();

  bool _taxEnabled = false;
  bool _discountEnabled = false;
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(operationsControllerProvider.notifier).loadSettings();
      _hydrateIfReady();
    });
  }

  void _hydrateIfReady() {
    final settings = ref.read(operationsControllerProvider).settings;
    if (settings == null || _hydrated) return;
    _hydrated = true;
    _shopNameCtrl.text = settings.shopName;
    _addressCtrl.text = settings.address;
    _phoneCtrl.text = settings.phone;
    _headerCtrl.text = settings.receiptHeader;
    _footerCtrl.text = settings.receiptFooter;
    _taxEnabled = settings.taxEnabled;
    _taxPercentCtrl.text = settings.taxPercent.toString();
    _discountEnabled = settings.discountEnabled;
    _discountPercentCtrl.text = settings.defaultDiscountPercent.toString();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    _taxPercentCtrl.dispose();
    _discountPercentCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final payload = ShopSettings(
      shopName: _shopNameCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      receiptHeader: _headerCtrl.text.trim(),
      receiptFooter: _footerCtrl.text.trim(),
      taxEnabled: _taxEnabled,
      taxPercent: double.tryParse(_taxPercentCtrl.text.trim()) ?? 0,
      discountEnabled: _discountEnabled,
      defaultDiscountPercent:
          double.tryParse(_discountPercentCtrl.text.trim()) ?? 0,
    );
    final err = await ref
        .read(operationsControllerProvider.notifier)
        .saveSettings(payload);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(err ?? 'Pengaturan kedai berhasil disimpan.'),
          backgroundColor: err != null ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(operationsControllerProvider);
    if (state.settings != null && !_hydrated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _hydrateIfReady());
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Kedai')),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 680,
          child: state.isLoading && state.settings == null
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.screenMargin),
                child: SkeletonListView(itemCount: 3),
              )
            : state.errorMessage != null && state.settings == null
                ? ErrorRetryView(
                    message: state.errorMessage!,
                    onRetry: () => ref
                        .read(operationsControllerProvider.notifier)
                        .loadSettings(),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'PROFIL KEDAI',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Nama Kedai',
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  TextFormField(
                                    key: const Key('settings_shop_name_field'),
                                    controller: _shopNameCtrl,
                                    validator: (v) =>
                                        (v == null || v.trim().isEmpty)
                                            ? 'Nama kedai wajib diisi.'
                                            : null,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    'Alamat Kedai',
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  TextFormField(
                                    controller: _addressCtrl,
                                    maxLines: 2,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    'Nomor Kontak',
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  TextFormField(
                                    controller: _phoneCtrl,
                                    keyboardType: TextInputType.phone,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'STRUK PEMBAYARAN',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Header Struk',
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  TextFormField(controller: _headerCtrl),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    'Footer Struk',
                                    style: AppTypography.labelMd(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  TextFormField(
                                    controller: _footerCtrl,
                                    maxLines: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'PAJAK & DISKON OPSIONAL',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Aktifkan Pajak (PB1 / PPN)',
                                          style: AppTypography.bodyMd(),
                                        ),
                                      ),
                                      CupertinoSwitch(
                                        value: _taxEnabled,
                                        activeTrackColor: AppColors.success,
                                        onChanged: (v) =>
                                            setState(() => _taxEnabled = v),
                                      ),
                                    ],
                                  ),
                                  if (_taxEnabled) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    TextFormField(
                                      controller: _taxPercentCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Persentase Pajak (%)',
                                      ),
                                    ),
                                  ],
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      vertical: AppSpacing.md,
                                    ),
                                    child: Divider(),
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Aktifkan Diskon Transaksi',
                                          style: AppTypography.bodyMd(),
                                        ),
                                      ),
                                      CupertinoSwitch(
                                        value: _discountEnabled,
                                        activeTrackColor: AppColors.success,
                                        onChanged: (v) => setState(
                                          () => _discountEnabled = v,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_discountEnabled) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    TextFormField(
                                      controller: _discountPercentCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: const InputDecoration(
                                        labelText: 'Diskon Default (%)',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ElevatedButton(
                            key: const Key('settings_save_button'),
                            onPressed: state.isSavingSettings ? null : _save,
                            child: state.isSavingSettings
                                ? const BouncingDotsLoader.button()
                                : const Text('Simpan Pengaturan'),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    ),
                  ),
        ),
      ),
    );
  }
}
