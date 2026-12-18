import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/theme/app_colors.dart';
import '../../../../../app/theme/app_tokens.dart';
import '../../../../../app/theme/app_typography.dart';
import '../../../../../core/utils/format_rupiah.dart';
import '../../../../../core/widgets/empty_state.dart';
import '../../../../../core/widgets/error_retry_view.dart';
import '../../../../../core/widgets/ios_content_frame.dart';
import '../../../../../core/widgets/loading_skeleton.dart';
import '../../../../../core/widgets/motion_widgets.dart';
import '../../../../../core/widgets/sales_line_chart_card.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../providers/finance_controller.dart';
import '../widgets/expense_sheets.dart';

enum _FinanceSegment { report, expenses }

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  _FinanceSegment _segment = _FinanceSegment.report;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(financeControllerProvider.notifier).loadAll();
      }
    });
  }

  Future<void> _pickCustomRange(FinanceState state) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(
        start: state.startDate,
        end: state.endDate,
      ),
    );
    if (picked != null && mounted) {
      await ref
          .read(financeControllerProvider.notifier)
          .setCustomDateRange(picked.start, picked.end);
    }
  }

  Future<void> _export({required bool asPdf}) async {
    final msg = await ref
        .read(financeControllerProvider.notifier)
        .exportReport(asPdf: asPdf);
    if (mounted) _showSnack(msg);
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
    final state = ref.watch(financeControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keuangan & Laporan'),
        actions: [
          if (_segment == _FinanceSegment.expenses)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: TextButton.icon(
                key: const Key('finance_add_expense_button'),
                onPressed: () async {
                  final saved = await showExpenseFormSheet(
                    context,
                    categories: state.categories,
                  );
                  if (saved == true && mounted) {
                    _showSnack('Pengeluaran berhasil dicatat.');
                  }
                },
                icon: const Icon(CupertinoIcons.add_circled, size: 18),
                label: const Text('Catat'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: IosContentFrame(
          child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () =>
              ref.read(financeControllerProvider.notifier).loadAll(),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              CupertinoSlidingSegmentedControl<_FinanceSegment>(
                key: const Key('finance_segment_control'),
                groupValue: _segment,
                backgroundColor: AppColors.secondarySurface,
                thumbColor: AppColors.surface,
                onValueChanged: (val) {
                  if (val != null) setState(() => _segment = val);
                },
                children: {
                  _FinanceSegment.report: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Laporan Keuangan',
                      style: AppTypography.labelMd(
                        color: _segment == _FinanceSegment.report
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  _FinanceSegment.expenses: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Pengeluaran (${state.expenses.length})',
                      style: AppTypography.labelMd(
                        color: _segment == _FinanceSegment.expenses
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                },
              ),
              const SizedBox(height: AppSpacing.md),

              // Filter Rentang Tanggal Bersama
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final preset in [
                      ReportDatePreset.today,
                      ReportDatePreset.last7Days,
                      ReportDatePreset.last30Days,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(preset.label),
                          selected: state.preset == preset,
                          onSelected: (_) => ref
                              .read(financeControllerProvider.notifier)
                              .selectPreset(preset),
                        ),
                      ),
                    ChoiceChip(
                      label: Text(
                        state.preset == ReportDatePreset.custom
                            ? '${FormatRupiah.formatDate(state.startDate)} – ${FormatRupiah.formatDate(state.endDate)}'
                            : 'Pilih Tanggal',
                      ),
                      selected: state.preset == ReportDatePreset.custom,
                      onSelected: (_) => _pickCustomRange(state),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              if (state.isLoading && state.report == null)
                const SkeletonListView(itemCount: 4, itemHeight: 90)
              else if (state.errorMessage != null && state.report == null)
                ErrorRetryView(
                  message: state.errorMessage!,
                  onRetry: () =>
                      ref.read(financeControllerProvider.notifier).loadAll(),
                )
              else if (_segment == _FinanceSegment.report)
                _buildReportSection(state)
              else
                _buildExpensesSection(state),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildReportSection(FinanceState state) {
    final report = state.report;
    if (report == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero Kartu Laba Bersih
        Card(
          color: AppColors.primary,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ESTIMASI LABA BERSIH',
                  style: AppTypography.labelSm(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  FormatRupiah.format(report.netProfit),
                  key: const Key('finance_net_profit_value'),
                  style: AppTypography.displayLgMobile(
                    color: AppColors.textOnPrimary,
                  ).tabular,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${FormatRupiah.formatDate(report.startDate)} – ${FormatRupiah.formatDate(report.endDate)} • ${report.totalTransactions} transaksi lunas',
                  style: AppTypography.labelMd(
                    color: AppColors.textOnPrimary.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Rincian Laba Rugi: Pendapatan Lunas - HPP = Laba Kotor - Pengeluaran = Laba Bersih
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rincian Laba Rugi', style: AppTypography.titleSm()),
                const SizedBox(height: AppSpacing.gutter),
                _PnlRow(
                  label: 'Pendapatan Lunas',
                  value: FormatRupiah.format(report.paidRevenue),
                  valueColor: AppColors.textPrimary,
                ),
                const SizedBox(height: AppSpacing.sm),
                _PnlRow(
                  label: '(-) Harga Pokok Penjualan (HPP)',
                  value: '-${FormatRupiah.format(report.totalHpp)}',
                  valueColor: AppColors.error,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Divider(),
                ),
                _PnlRow(
                  label: 'Laba Kotor',
                  value: FormatRupiah.format(report.grossProfit),
                  isBold: true,
                ),
                const SizedBox(height: AppSpacing.sm),
                _PnlRow(
                  label: '(-) Pengeluaran Operasional',
                  value: '-${FormatRupiah.format(report.totalExpenses)}',
                  valueColor: AppColors.error,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Divider(),
                ),
                _PnlRow(
                  label: 'Laba Bersih',
                  value: FormatRupiah.format(report.netProfit),
                  isBold: true,
                  valueColor: report.netProfit >= 0
                      ? AppColors.success
                      : AppColors.error,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Ringkasan Metode Pembayaran (Tunai vs QRIS)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Metode Pembayaran (Tunai vs QRIS)',
                  style: AppTypography.titleSm(),
                ),
                const SizedBox(height: AppSpacing.gutter),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        Expanded(
                          flex: report.cashPercentage.round().clamp(1, 99),
                          child: Container(color: AppColors.primary),
                        ),
                        Expanded(
                          flex: report.qrisPercentage.round().clamp(1, 99),
                          child: Container(color: AppColors.secondary),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.gutter),
                Row(
                  children: [
                    Expanded(
                      child: _PaymentMethodCol(
                        label: 'Tunai (${report.cashPercentage.toStringAsFixed(0)}%)',
                        amount: FormatRupiah.format(report.cashTotal),
                        countText: '${report.cashCount} transaksi',
                        dotColor: AppColors.primary,
                      ),
                    ),
                    Expanded(
                      child: _PaymentMethodCol(
                        label: 'QRIS (${report.qrisPercentage.toStringAsFixed(0)}%)',
                        amount: FormatRupiah.format(report.qrisTotal),
                        countText: '${report.qrisCount} transaksi',
                        dotColor: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Grafik Penjualan
        SalesLineChartCard(
          points: report.salesChart,
          title: 'Grafik Penjualan',
          subtitle: 'Perkembangan pendapatan pada rentang terpilih',
        ),
        const SizedBox(height: AppSpacing.md),

        // Tombol Ekspor PDF & CSV
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                key: const Key('finance_export_pdf_button'),
                onPressed: state.isExporting ? null : () => _export(asPdf: true),
                icon: const Icon(CupertinoIcons.doc_richtext, size: 18),
                label: const Text('Ekspor PDF'),
              ),
            ),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('finance_export_csv_button'),
                onPressed:
                    state.isExporting ? null : () => _export(asPdf: false),
                icon: const Icon(CupertinoIcons.table, size: 18),
                label: const Text('Ekspor CSV'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  Widget _buildExpensesSection(FinanceState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Pengeluaran Periode Ini',
                        style: AppTypography.labelSm(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        FormatRupiah.format(state.totalFilteredExpenses),
                        style: AppTypography.headlineMd(color: AppColors.error)
                            .tabular,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 68)),
              onPressed: () => showExpenseCategoriesSheet(context),
              icon: const Icon(CupertinoIcons.tag, size: 17),
              label: const Text('Kategori'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gutter),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: const Text('Semua Kategori'),
                  selected: state.selectedExpenseCategoryId == null,
                  onSelected: (_) => ref
                      .read(financeControllerProvider.notifier)
                      .setExpenseCategoryFilter(null),
                ),
              ),
              for (final cat in state.categories)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(cat.name),
                    selected: state.selectedExpenseCategoryId == cat.id,
                    onSelected: (_) => ref
                        .read(financeControllerProvider.notifier)
                        .setExpenseCategoryFilter(cat.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (state.expenses.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.money_dollar_circle,
            title: 'Belum Ada Pengeluaran',
            subtitle:
                'Catat pengeluaran operasional kedai untuk perhitungan laba bersih otomatis.',
          )
        else
          for (int i = 0; i < state.expenses.length; i++) ...[
            StaggeredListItem(
              index: i,
              child: Card(
                key: Key('expense_card_${state.expenses[i].id}'),
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          state.expenses[i].title,
                          style: AppTypography.titleSm(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        FormatRupiah.format(state.expenses[i].amount),
                        style: AppTypography.labelLg(color: AppColors.error)
                            .tabular,
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${state.expenses[i].categoryName} • ${FormatRupiah.formatDate(state.expenses[i].expenseDate)}',
                          style: AppTypography.labelMd(),
                        ),
                        if (state.expenses[i].notes != null)
                          Text(
                            state.expenses[i].notes!,
                            style: AppTypography.labelSm(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (state.expenses[i].hasReceipt) ...[
                          const SizedBox(height: 4),
                          const StatusBadge(
                            label: 'Ada Bukti Foto',
                            tone: StatusBadgeTone.info,
                            icon: CupertinoIcons.paperclip,
                          ),
                        ],
                      ],
                    ),
                  ),
                  trailing: OriginMenuButton<String>(
                    key: Key('expense_menu_${state.expenses[i].id}'),
                    tooltip: 'Opsi Pengeluaran',
                    icon: const Icon(
                      CupertinoIcons.ellipsis_vertical,
                      size: 18,
                    ),
                    actions: const [
                      OriginMenuAction(
                        value: 'edit',
                        label: 'Ubah Pengeluaran',
                        icon: CupertinoIcons.pencil,
                      ),
                      OriginMenuAction(
                        value: 'delete',
                        label: 'Hapus',
                        icon: CupertinoIcons.trash,
                        isDestructive: true,
                      ),
                    ],
                    onSelected: (action) async {
                      final expense = state.expenses[i];
                      if (action == 'edit') {
                        final saved = await showExpenseFormSheet(
                          context,
                          categories: state.categories,
                          expense: expense,
                        );
                        if (saved == true && mounted) {
                          _showSnack('Pengeluaran diperbarui.');
                        }
                      } else if (action == 'delete') {
                        final err = await ref
                            .read(financeControllerProvider.notifier)
                            .deleteExpense(expense.id);
                        if (mounted) {
                          _showSnack(
                            err ?? 'Pengeluaran dihapus.',
                            isError: err != null,
                          );
                        }
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.gutter),
          ],
      ],
    );
  }
}

class _PnlRow extends StatelessWidget {
  const _PnlRow({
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
            style: isBold ? AppTypography.labelLg() : AppTypography.bodyMd(),
          ),
        ),
        Text(
          value,
          style: (isBold
                  ? AppTypography.titleSm(
                      color: valueColor ?? AppColors.textPrimary,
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

class _PaymentMethodCol extends StatelessWidget {
  const _PaymentMethodCol({
    required this.label,
    required this.amount,
    required this.countText,
    required this.dotColor,
  });

  final String label;
  final String amount;
  final String countText;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(label, style: AppTypography.labelMd()),
          ],
        ),
        const SizedBox(height: 4),
        Text(amount, style: AppTypography.titleSm().tabular),
        Text(
          countText,
          style: AppTypography.labelSm(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
