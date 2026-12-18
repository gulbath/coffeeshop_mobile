import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/motion_widgets.dart';
import '../../domain/entities/pos_entities.dart';
import '../providers/pos_cart_controller.dart';

class PosCartPanel extends ConsumerWidget {
  const PosCartPanel({
    super.key,
    required this.onPayCash,
    required this.onPayQris,
    this.isCreatingQris = false,
    this.isBottomSheet = false,
  });

  final VoidCallback onPayCash;
  final VoidCallback onPayQris;
  final bool isCreatingQris;
  final bool isBottomSheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(posCartControllerProvider);
    final notifier = ref.read(posCartControllerProvider.notifier);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(AppRadius.xl))
            : null,
        border: isBottomSheet
            ? null
            : const Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isBottomSheet)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Keranjang (${cart.totalItems})',
                    style: AppTypography.titleSm(),
                  ),
                ),
                if (!cart.isEmpty)
                  TextButton(
                    key: const Key('pos_clear_cart_button'),
                    onPressed: notifier.clearCart,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    child: const Text('Kosongkan'),
                  ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: cart.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            CupertinoIcons.cart,
                            size: 38,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Keranjang Masih Kosong',
                            style: AppTypography.titleSm(),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ketuk menu di katalog untuk menambahkan pesanan.',
                            style: AppTypography.labelMd(),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 18),
                    itemBuilder: (context, index) {
                      final item = cart.items[index];
                      return _CartLineTile(
                        item: item,
                        onDecrement: () => notifier.decrement(item.product.id),
                        onIncrement: () => notifier.increment(item.product.id),
                        onRemove: () => notifier.removeItem(item.product.id),
                      );
                    },
                  ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SummaryRow(
                  label: 'Subtotal',
                  value: FormatRupiah.format(cart.subtotal),
                ),
                if (cart.estimatedDiscount > 0) ...[
                  const SizedBox(height: 4),
                  _SummaryRow(
                    label: 'Diskon (${cart.discountPercent.toStringAsFixed(0)}%)',
                    value: '-${FormatRupiah.format(cart.estimatedDiscount)}',
                    valueColor: AppColors.error,
                  ),
                ],
                if (cart.taxEnabled && cart.taxPercent > 0) ...[
                  const SizedBox(height: 4),
                  _SummaryRow(
                    label: 'Estimasi Pajak (${cart.taxPercent.toStringAsFixed(0)}%)',
                    value: FormatRupiah.format(cart.estimatedTax),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Divider(),
                ),
                _SummaryRow(
                  label: 'Estimasi Total',
                  value: FormatRupiah.format(cart.estimatedTotal),
                  isBold: true,
                ),
                const SizedBox(height: 4),
                Text(
                  'Total akhir dihitung resmi oleh server saat pembayaran.',
                  style: AppTypography.labelSm(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        key: const Key('pos_pay_cash_button'),
                        onPressed:
                            (cart.isEmpty || isCreatingQris) ? null : onPayCash,
                        icon: const Icon(
                          CupertinoIcons.money_dollar_circle,
                          size: 18,
                        ),
                        label: const Text('Tunai'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('pos_pay_qris_button'),
                        onPressed:
                            (cart.isEmpty || isCreatingQris) ? null : onPayQris,
                        icon: isCreatingQris
                            ? const BouncingDotsLoader.button(
                                color: AppColors.primary,
                              )
                            : const Icon(CupertinoIcons.qrcode, size: 18),
                        label: const Text('QRIS'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartLineTile extends StatelessWidget {
  const _CartLineTile({
    required this.item,
    required this.onDecrement,
    required this.onIncrement,
    required this.onRemove,
  });

  final CartItem item;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.product.name,
                style: AppTypography.labelLg(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                '${FormatRupiah.format(item.product.price)} × ${item.quantity}',
                style: AppTypography.labelSm(color: AppColors.textSecondary)
                    .tabular,
              ),
              Text(
                FormatRupiah.format(item.lineSubtotal),
                style: AppTypography.labelMd(color: AppColors.primary).tabular,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _QtyButton(
              key: Key('cart_dec_${item.product.id}'),
              icon: CupertinoIcons.minus,
              onTap: onDecrement,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '${item.quantity}',
                key: Key('cart_qty_${item.product.id}'),
                style: AppTypography.labelLg().tabular,
              ),
            ),
            _QtyButton(
              key: Key('cart_inc_${item.product.id}'),
              icon: CupertinoIcons.plus,
              onTap: onIncrement,
            ),
            IconButton(
              key: Key('cart_remove_${item.product.id}'),
              tooltip: 'Hapus item',
              padding: const EdgeInsets.only(left: 4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: const Icon(
                CupertinoIcons.trash,
                size: 16,
                color: AppColors.error,
              ),
              onPressed: onRemove,
            ),
          ],
        ),
      ],
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    super.key,
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Material(
        color: AppColors.secondarySurface,
        borderRadius: BorderRadius.circular(AppRadius.base),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.base),
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(icon, size: 15, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: isBold ? AppTypography.titleSm() : AppTypography.labelMd(),
          ),
        ),
        Text(
          value,
          style: (isBold
                  ? AppTypography.titleSm(
                      color: valueColor ?? AppColors.primary,
                    )
                  : AppTypography.labelLg(
                      color: valueColor ?? AppColors.textPrimary,
                    ))
              .tabular,
        ),
      ],
    );
  }
}
