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
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_retry_view.dart';
import '../../../../core/widgets/ios_content_frame.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/repositories/pos_repository_impl.dart';
import '../../domain/entities/pos_entities.dart';

enum _TxHistoryFilter {
  all,
  paid,
  pending,
  failed;

  String get label => switch (this) {
        _TxHistoryFilter.all => 'Semua',
        _TxHistoryFilter.paid => 'Lunas',
        _TxHistoryFilter.pending => 'Pending',
        _TxHistoryFilter.failed => 'Gagal',
      };

  String? get apiStatus => switch (this) {
        _TxHistoryFilter.all => null,
        _TxHistoryFilter.paid => 'paid',
        _TxHistoryFilter.pending => 'pending',
        _TxHistoryFilter.failed => 'failed',
      };
}

class TransactionHistoryScreen extends ConsumerStatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  ConsumerState<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState
    extends ConsumerState<TransactionHistoryScreen> {
  final _searchController = TextEditingController();
  _TxHistoryFilter _filter = _TxHistoryFilter.all;
  List<PosTransaction> _transactions = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final list = await ref.read(posRepositoryProvider).getTransactions(
            search: _searchController.text.trim(),
            status: _filter.apiStatus,
          );
      if (!mounted) return;
      setState(() {
        _transactions = list;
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
          _errorMessage = 'Gagal memuat riwayat transaksi.';
        });
      }
    }
  }

  String _dateGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Hari Ini';
    if (diff == 1) return 'Kemarin';
    return FormatRupiah.formatDate(date);
  }

  Map<String, List<PosTransaction>> _groupByDate(List<PosTransaction> list) {
    final grouped = <String, List<PosTransaction>>{};
    for (final tx in list) {
      final label = _dateGroupLabel(tx.createdAt);
      grouped.putIfAbsent(label, () => []).add(tx);
    }
    return grouped;
  }

  void _openDetailSheet(PosTransaction tx) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _TransactionDetailSheet(
        tx: tx,
        onOpenReceipt: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.receiptPath(tx.id));
        },
        onContinueQris: () {
          Navigator.of(sheetContext).pop();
          context.push(AppRoutes.posQrisPaymentPath(tx.id), extra: tx);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _groupByDate(_transactions);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Transaksi')),
      body: SafeArea(
        child: IosContentFrame(
          maxWidth: 860,
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadTransactions,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              TextField(
                key: const Key('tx_history_search_field'),
                controller: _searchController,
                onChanged: (_) => _loadTransactions(),
                decoration: const InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Cari nomor invoice...',
                  prefixIcon: Icon(
                    CupertinoIcons.search,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.gutter),
              CupertinoSlidingSegmentedControl<_TxHistoryFilter>(
                key: const Key('tx_history_status_filter'),
                groupValue: _filter,
                backgroundColor: AppColors.secondarySurface,
                thumbColor: AppColors.surface,
                onValueChanged: (val) {
                  if (val != null) {
                    setState(() => _filter = val);
                    _loadTransactions();
                  }
                },
                children: {
                  for (final f in _TxHistoryFilter.values)
                    f: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        f.label,
                        style: AppTypography.labelMd(
                          color: _filter == f
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                },
              ),
              const SizedBox(height: AppSpacing.md),

              if (_isLoading && _transactions.isEmpty)
                const SkeletonListView(itemCount: 4)
              else if (_errorMessage != null && _transactions.isEmpty)
                ErrorRetryView(
                  message: _errorMessage!,
                  onRetry: _loadTransactions,
                )
              else if (_transactions.isEmpty)
                const EmptyState(
                  icon: CupertinoIcons.doc_text,
                  title: 'Belum Ada Transaksi',
                  subtitle:
                      'Transaksi kasir sesuai filter pencarian akan tampil di sini.',
                )
              else
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.xs,
                      bottom: AppSpacing.sm,
                    ),
                    child: Text(
                      entry.key.toUpperCase(),
                      style: AppTypography.labelSm(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (int i = 0; i < entry.value.length; i++) ...[
                          _HistoryRow(
                            tx: entry.value[i],
                            onTap: () => _openDetailSheet(entry.value[i]),
                          ),
                          if (i != entry.value.length - 1)
                            const Divider(indent: 16),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.tx, required this.onTap});

  final PosTransaction tx;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = switch (tx.status) {
      TransactionStatus.paid => StatusBadgeTone.success,
      TransactionStatus.pending => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };

    return ListTile(
      key: Key('tx_history_item_${tx.id}'),
      onTap: onTap,
      title: Text(tx.invoiceNumber, style: AppTypography.labelLg().tabular),
      subtitle: Text(
        '${tx.paymentMethod.label} • ${tx.workerName ?? 'Kasir'} • ${FormatRupiah.formatDateTime(tx.createdAt)}',
        style: AppTypography.labelSm(color: AppColors.textSecondary),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            FormatRupiah.format(tx.totalAmount),
            style: AppTypography.labelLg().tabular,
          ),
          const SizedBox(height: 2),
          StatusBadge(label: tx.status.label, tone: tone),
        ],
      ),
    );
  }
}

class _TransactionDetailSheet extends StatelessWidget {
  const _TransactionDetailSheet({
    required this.tx,
    required this.onOpenReceipt,
    required this.onContinueQris,
  });

  final PosTransaction tx;
  final VoidCallback onOpenReceipt;
  final VoidCallback onContinueQris;

  @override
  Widget build(BuildContext context) {
    final tone = switch (tx.status) {
      TransactionStatus.paid => StatusBadgeTone.success,
      TransactionStatus.pending => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    tx.invoiceNumber,
                    style: AppTypography.titleSm().tabular,
                  ),
                ),
                StatusBadge(label: tx.status.label, tone: tone),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${tx.paymentMethod.label} • ${tx.workerName ?? 'Kasir'} • ${FormatRupiah.formatDateTime(tx.createdAt)}',
              style: AppTypography.labelMd(),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Divider(),
            ),
            Text(
              'SNAPSHOT ITEM SAAT TRANSAKSI',
              style: AppTypography.labelSm(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final item in tx.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.productName, style: AppTypography.bodyMd()),
                          Text(
                            '${item.quantity} × ${FormatRupiah.format(item.unitPrice)}',
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ).tabular,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      FormatRupiah.format(item.subtotal),
                      style: AppTypography.labelLg().tabular,
                    ),
                  ],
                ),
              ),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(child: Text('Total', style: AppTypography.titleSm())),
                Text(
                  FormatRupiah.format(tx.totalAmount),
                  style: AppTypography.titleSm(color: AppColors.primary).tabular,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (tx.status == TransactionStatus.paid)
              ElevatedButton.icon(
                key: const Key('tx_detail_open_receipt'),
                onPressed: onOpenReceipt,
                icon: const Icon(CupertinoIcons.doc_text, size: 18),
                label: const Text('Lihat & Bagikan Struk'),
              )
            else if (tx.status == TransactionStatus.pending &&
                tx.paymentMethod == PaymentMethod.qris)
              ElevatedButton.icon(
                onPressed: onContinueQris,
                icon: const Icon(CupertinoIcons.qrcode, size: 18),
                label: const Text('Buka QRIS & Cek Status'),
              ),
          ],
        ),
      ),
    );
  }
}
