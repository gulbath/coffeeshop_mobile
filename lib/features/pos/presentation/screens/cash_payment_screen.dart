import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../data/repositories/pos_repository_impl.dart';
import '../../domain/entities/pos_entities.dart';
import '../providers/pos_cart_controller.dart';

class CashPaymentScreen extends ConsumerStatefulWidget {
  const CashPaymentScreen({super.key});

  @override
  ConsumerState<CashPaymentScreen> createState() => _CashPaymentScreenState();
}

class _CashPaymentScreenState extends ConsumerState<CashPaymentScreen> {
  String _rawInput = '';
  bool _isSubmitting = false;
  String? _errorMessage;

  double get _amountReceived => double.tryParse(_rawInput) ?? 0;

  void _appendKey(String value) {
    if (_isSubmitting) return;
    if (_rawInput.length >= 10) return;
    setState(() {
      _errorMessage = null;
      if (_rawInput.isEmpty && (value == '0' || value == '000')) {
        return;
      }
      _rawInput += value;
    });
  }

  void _backspace() {
    if (_isSubmitting || _rawInput.isEmpty) return;
    setState(() {
      _errorMessage = null;
      _rawInput = _rawInput.substring(0, _rawInput.length - 1);
    });
  }

  void _setExactAmount(double amount) {
    if (_isSubmitting) return;
    setState(() {
      _errorMessage = null;
      _rawInput = amount.round().toString();
    });
  }

  Future<void> _submitCashPayment(PosCartState cart) async {
    final total = cart.estimatedTotal;
    if (_amountReceived < total) {
      setState(() {
        _errorMessage =
            'Uang diterima kurang ${FormatRupiah.format(total - _amountReceived)} dari total tagihan.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final tx = await ref.read(posRepositoryProvider).createTransaction(
            items: cart.items
                .map((i) => (productId: i.product.id, quantity: i.quantity))
                .toList(),
            paymentMethod: PaymentMethod.cash,
            amountReceived: _amountReceived,
            discountPercent:
                cart.discountPercent > 0 ? cart.discountPercent : null,
          );
      if (!mounted) return;
      ref.read(posCartControllerProvider.notifier).clearCart();
      context.pushReplacement(
        AppRoutes.receiptPath(tx.id),
        extra: {'fromPayment': true},
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = 'Gagal memproses transaksi tunai. Silakan coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(posCartControllerProvider);
    final total = cart.estimatedTotal;
    final change = _amountReceived - total;
    final isSufficient = _amountReceived >= total && total > 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran Tunai')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screenMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Ringkasan Tagihan & Nominal Diterima
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Total Tagihan (${cart.totalItems} item)',
                                  style: AppTypography.labelMd(),
                                ),
                              ),
                              Text(
                                FormatRupiah.format(total),
                                key: const Key('cash_total_amount'),
                                style: AppTypography.titleSm(
                                  color: AppColors.primary,
                                ).tabular,
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.gutter,
                            ),
                            child: Divider(),
                          ),
                          Text(
                            'Uang Diterima',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            FormatRupiah.format(_amountReceived),
                            key: const Key('cash_received_display'),
                            style: AppTypography.displayLgMobile(
                              color: AppColors.textPrimary,
                            ).tabular,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.gutter,
                              vertical: AppSpacing.sm,
                            ),
                            decoration: BoxDecoration(
                              color: _rawInput.isEmpty
                                  ? AppColors.background
                                  : isSufficient
                                      ? AppColors.successSurface
                                      : AppColors.errorSurface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.input),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    isSufficient ? 'Kembalian' : 'Kurang Bayar',
                                    style: AppTypography.labelMd(
                                      color: _rawInput.isEmpty
                                          ? AppColors.textSecondary
                                          : isSufficient
                                              ? AppColors.success
                                              : AppColors.error,
                                    ),
                                  ),
                                ),
                                Text(
                                  FormatRupiah.format(
                                    isSufficient ? change : (total - _amountReceived),
                                  ),
                                  key: const Key('cash_change_display'),
                                  style: AppTypography.titleSm(
                                    color: _rawInput.isEmpty
                                        ? AppColors.textSecondary
                                        : isSufficient
                                            ? AppColors.success
                                            : AppColors.error,
                                  ).tabular,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.gutter),
                      decoration: BoxDecoration(
                        color: AppColors.errorSurface,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: AppTypography.labelMd(color: AppColors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),

                  // Tombol Nominal Cepat
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('cash_quick_exact'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed:
                              total > 0 ? () => _setExactAmount(total) : null,
                          child: const Text('Uang Pas'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('cash_quick_50k'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _setExactAmount(50000),
                          child: const Text('Rp 50.000'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('cash_quick_100k'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _setExactAmount(100000),
                          child: const Text('Rp 100.000'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // iOS Numeric Keypad Khusus
                  _IosNumericKeypad(
                    onKeyTap: _appendKey,
                    onBackspace: _backspace,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  ElevatedButton(
                    key: const Key('cash_submit_button'),
                    onPressed: (_isSubmitting || cart.isEmpty)
                        ? null
                        : () => _submitCashPayment(cart),
                    child: _isSubmitting
                        ? const BouncingDotsLoader.button()
                        : const Text('Konfirmasi Pembayaran Tunai'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IosNumericKeypad extends StatelessWidget {
  const _IosNumericKeypad({
    required this.onKeyTap,
    required this.onBackspace,
  });

  final ValueChanged<String> onKeyTap;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final rows = const [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['000', '0', 'BACK'],
    ];

    return Column(
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          Row(
            children: [
              for (int c = 0; c < rows[r].length; c++) ...[
                Expanded(
                  child: _KeypadButton(
                    value: rows[r][c],
                    onTap: rows[r][c] == 'BACK'
                        ? onBackspace
                        : () => onKeyTap(rows[r][c]),
                  ),
                ),
                if (c != rows[r].length - 1)
                  const SizedBox(width: AppSpacing.sm),
              ],
            ],
          ),
          if (r != rows.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    required this.value,
    required this.onTap,
  });

  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBack = value == 'BACK';
    return PressableScale(
      child: Material(
        color: isBack ? AppColors.secondarySurface : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          key: Key('keypad_$value'),
          borderRadius: BorderRadius.circular(AppRadius.input),
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Center(
              child: isBack
                  ? const Icon(
                      CupertinoIcons.delete_left,
                      size: 22,
                      color: AppColors.primary,
                    )
                  : Text(
                      value,
                      style: AppTypography.headlineMd().tabular,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
