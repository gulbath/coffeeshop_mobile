import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../../../core/utils/receipt_pdf_builder.dart';
import '../../../../core/utils/report_export_helper.dart';
import '../../../../core/widgets/error_retry_view.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/repositories/pos_repository_impl.dart';
import '../../domain/entities/pos_entities.dart';

class ReceiptScreen extends ConsumerStatefulWidget {
  const ReceiptScreen({
    super.key,
    required this.transactionId,
    this.fromPayment = false,
  });

  final int transactionId;
  final bool fromPayment;

  @override
  ConsumerState<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends ConsumerState<ReceiptScreen> {
  DigitalReceipt? _receipt;
  bool _isLoading = true;
  bool _isBusyPdf = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadReceipt();
  }

  Future<void> _loadReceipt() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final receipt = await ref
          .read(posRepositoryProvider)
          .getTransactionReceipt(widget.transactionId);
      if (!mounted) return;
      setState(() {
        _receipt = receipt;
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
          _errorMessage = 'Gagal memuat struk transaksi.';
        });
      }
    }
  }

  Future<void> _sharePdf(DigitalReceipt receipt) async {
    setState(() => _isBusyPdf = true);
    try {
      final bytes = await ReceiptPdfBuilder.buildPdfBytes(receipt);
      final fileName = 'struk-${receipt.invoiceNumber}.pdf';
      await ReportExportHelper.saveAndShareBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'application/pdf',
        shareText: 'Struk Pembayaran ${receipt.invoiceNumber}',
      );
      if (mounted) {
        _showSnack('Struk PDF $fileName siap dibagikan.');
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Gagal membuat atau membagikan struk PDF.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isBusyPdf = false);
    }
  }

  Future<void> _printReceipt(DigitalReceipt receipt) async {
    setState(() => _isBusyPdf = true);
    try {
      await Printing.layoutPdf(
        name: 'Struk-${receipt.invoiceNumber}',
        onLayout: (_) => ReceiptPdfBuilder.buildPdfBytes(receipt),
      );
    } catch (_) {
      if (mounted) {
        _showSnack(
          'Cetak langsung tidak tersedia di perangkat ini. Gunakan Bagikan Struk PDF.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusyPdf = false);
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
    final receipt = _receipt;

    return Scaffold(
      appBar: AppBar(title: const Text('Struk Digital')),
      body: SafeArea(
        child: _isLoading && receipt == null
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.screenMargin),
                child: SkeletonListView(itemCount: 3),
              )
            : _errorMessage != null && receipt == null
                ? ErrorRetryView(
                    message: _errorMessage!,
                    onRetry: _loadReceipt,
                  )
                : receipt == null
                    ? const SizedBox.shrink()
                    : Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(
                              AppSpacing.screenMargin,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.fromPayment) ...[
                                  Container(
                                    padding: const EdgeInsets.all(AppSpacing.md),
                                    decoration: BoxDecoration(
                                      color: AppColors.successSurface,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.card,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          CupertinoIcons
                                              .checkmark_seal_fill,
                                          size: 28,
                                          color: AppColors.success,
                                        ),
                                        const SizedBox(width: AppSpacing.gutter),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Pembayaran Berhasil!',
                                                style: AppTypography.titleSm(
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              Text(
                                                'Transaksi tercatat lunas di server.',
                                                style: AppTypography.labelMd(
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                ],

                                // Kartu Preview Struk Digital
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(AppSpacing.lg),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          receipt.shopName,
                                          textAlign: TextAlign.center,
                                          style: AppTypography.headlineMd(),
                                        ),
                                        if (receipt.shopAddress.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            receipt.shopAddress,
                                            textAlign: TextAlign.center,
                                            style: AppTypography.labelSm(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                        if (receipt.shopPhone.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            receipt.shopPhone,
                                            textAlign: TextAlign.center,
                                            style: AppTypography.labelSm(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                        if (receipt
                                            .receiptHeader.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            receipt.receiptHeader,
                                            textAlign: TextAlign.center,
                                            style: AppTypography.labelMd(
                                              color: AppColors.secondaryDark,
                                            ),
                                          ),
                                        ],
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: AppSpacing.md,
                                          ),
                                          child: Divider(),
                                        ),
                                        _ReceiptMetaRow(
                                          label: 'Invoice',
                                          value: receipt.invoiceNumber,
                                        ),
                                        _ReceiptMetaRow(
                                          label: 'Tanggal',
                                          value: FormatRupiah.formatDateTime(
                                            receipt.createdAt,
                                          ),
                                        ),
                                        _ReceiptMetaRow(
                                          label: 'Kasir',
                                          value: receipt.workerName,
                                        ),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Pembayaran',
                                                style: AppTypography.labelMd(),
                                              ),
                                            ),
                                            StatusBadge(
                                              label:
                                                  '${receipt.paymentMethod.label} • ${receipt.status.label}',
                                              tone: receipt.status ==
                                                      TransactionStatus.paid
                                                  ? StatusBadgeTone.success
                                                  : StatusBadgeTone.warning,
                                            ),
                                          ],
                                        ),
                                        const Padding(
                                          padding: EdgeInsets.symmetric(
                                            vertical: AppSpacing.md,
                                          ),
                                          child: Divider(),
                                        ),
                                        for (final item in receipt.items) ...[
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      item.productName,
                                                      style: AppTypography
                                                          .labelLg(),
                                                    ),
                                                    Text(
                                                      '${item.quantity} × ${FormatRupiah.format(item.unitPrice)}',
                                                      style:
                                                          AppTypography.labelSm(
                                                        color: AppColors
                                                            .textSecondary,
                                                      ).tabular,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                FormatRupiah.format(
                                                  item.subtotal,
                                                ),
                                                style: AppTypography.labelLg()
                                                    .tabular,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                        ],
                                        const Divider(),
                                        const SizedBox(height: AppSpacing.sm),
                                        _ReceiptMetaRow(
                                          label: 'Subtotal',
                                          value: FormatRupiah.format(
                                            receipt.subtotal,
                                          ),
                                        ),
                                        if (receipt.discountAmount > 0)
                                          _ReceiptMetaRow(
                                            label: 'Diskon',
                                            value:
                                                '-${FormatRupiah.format(receipt.discountAmount)}',
                                          ),
                                        if (receipt.taxAmount > 0)
                                          _ReceiptMetaRow(
                                            label: 'Pajak',
                                            value: FormatRupiah.format(
                                              receipt.taxAmount,
                                            ),
                                          ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'TOTAL',
                                                style: AppTypography.titleSm(),
                                              ),
                                            ),
                                            Text(
                                              FormatRupiah.format(
                                                receipt.totalAmount,
                                              ),
                                              key: const Key(
                                                'receipt_total_amount',
                                              ),
                                              style: AppTypography.headlineMd(
                                                color: AppColors.primary,
                                              ).tabular,
                                            ),
                                          ],
                                        ),
                                        if (receipt.paymentMethod ==
                                                PaymentMethod.cash &&
                                            receipt.amountReceived != null) ...[
                                          const SizedBox(height: AppSpacing.sm),
                                          _ReceiptMetaRow(
                                            label: 'Uang Diterima',
                                            value: FormatRupiah.format(
                                              receipt.amountReceived!,
                                            ),
                                          ),
                                          _ReceiptMetaRow(
                                            label: 'Kembalian',
                                            value: FormatRupiah.format(
                                              receipt.changeAmount ?? 0,
                                            ),
                                          ),
                                        ],
                                        if (receipt
                                            .receiptFooter.isNotEmpty) ...[
                                          const Padding(
                                            padding: EdgeInsets.symmetric(
                                              vertical: AppSpacing.md,
                                            ),
                                            child: Divider(),
                                          ),
                                          Text(
                                            receipt.receiptFooter,
                                            textAlign: TextAlign.center,
                                            style: AppTypography.labelMd(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),

                                // Aksi PDF & Cetak Thermal/Sistem
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        key: const Key(
                                          'receipt_share_pdf_button',
                                        ),
                                        onPressed: _isBusyPdf
                                            ? null
                                            : () => _sharePdf(receipt),
                                        icon: const Icon(
                                          CupertinoIcons.share,
                                          size: 18,
                                        ),
                                        label: const Text('Bagikan PDF'),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.gutter),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        key: const Key('receipt_print_button'),
                                        onPressed: _isBusyPdf
                                            ? null
                                            : () => _printReceipt(receipt),
                                        icon: const Icon(
                                          CupertinoIcons.printer,
                                          size: 18,
                                        ),
                                        label: const Text('Cetak Struk'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Format struk PDF dioptimalkan untuk kertas thermal 80mm serta kompatibel dengan layanan cetak sistem & printer jaringan.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.labelSm(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextButton(
                                  key: const Key('receipt_done_button'),
                                  onPressed: () => context.pop(),
                                  child: const Text('Selesai'),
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

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.labelMd())),
          Text(
            value,
            style: AppTypography.labelMd(color: AppColors.textPrimary).tabular,
          ),
        ],
      ),
    );
  }
}
