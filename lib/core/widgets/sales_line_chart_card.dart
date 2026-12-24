import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import '../../app/theme/app_typography.dart';
import '../../features/owner/dashboard/domain/entities/owner_dashboard_summary.dart';
import '../utils/format_rupiah.dart';

class SalesLineChartCard extends StatelessWidget {
  const SalesLineChartCard({
    super.key,
    required this.points,
    this.title = 'Tren Penjualan',
    this.subtitle = 'Pendapatan transaksi lunas',
  });

  final List<SalesChartPoint> points;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final maxRevenue = points.fold<double>(
      0,
      (maxVal, p) => p.revenue > maxVal ? p.revenue : maxVal,
    );
    final totalRevenue = points.fold<double>(0, (sum, p) => sum + p.revenue);
    final totalTx = points.fold<int>(0, (sum, p) => sum + p.transactionsCount);
    final safeMaxY = maxRevenue <= 0 ? 100000.0 : (maxRevenue * 1.22);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.gutter,
              runSpacing: AppSpacing.sm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.titleSm()),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.labelMd(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (points.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          CupertinoIcons.chart_bar_alt_fill,
                          size: 14,
                          color: AppColors.secondaryDark,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${FormatRupiah.format(totalRevenue)} • $totalTx trx',
                            style: AppTypography.labelSm(
                              color: AppColors.primary,
                            ).copyWith(fontWeight: FontWeight.w600).tabular,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (points.isEmpty)
              SizedBox(
                height: 180,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        child: const Icon(
                          CupertinoIcons.graph_square,
                          size: 20,
                          color: AppColors.secondaryDark,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Belum ada data grafik pada periode ini.',
                        style: AppTypography.bodyMd(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 224,
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: safeMaxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: safeMaxY / 4,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: AppColors.border.withValues(alpha: 0.8),
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 64,
                          interval: safeMaxY / 4,
                          getTitlesWidget: (value, meta) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                FormatRupiah.compact(value),
                                style: AppTypography.labelSm(
                                  color: AppColors.textSecondary,
                                ).tabular,
                                textAlign: TextAlign.right,
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 30,
                          getTitlesWidget: (value, meta) {
                            final idx = value.round();
                            if (idx < 0 || idx >= points.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                points[idx].label,
                                style: AppTypography.labelSm(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      handleBuiltInTouches: true,
                      touchTooltipData: LineTouchTooltipData(
                        tooltipBorderRadius: BorderRadius.circular(
                          AppRadius.input,
                        ),
                        getTooltipColor: (_) => AppColors.primary,
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final idx = spot.x.round();
                            final point = idx >= 0 && idx < points.length
                                ? points[idx]
                                : null;
                            final txInfo = point != null
                                ? '\n${point.transactionsCount} transaksi'
                                : '';
                            return LineTooltipItem(
                              '${point?.label ?? ''}\n${FormatRupiah.format(spot.y)}$txInfo',
                              AppTypography.labelSm(
                                color: AppColors.textOnPrimary,
                              ).tabular,
                            );
                          }).toList();
                        },
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (int i = 0; i < points.length; i++)
                            FlSpot(i.toDouble(), points[i].revenue),
                        ],
                        isCurved: true,
                        preventCurveOverShooting: true,
                        curveSmoothness: 0.28,
                        color: AppColors.secondary,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                            radius: 3.5,
                            color: AppColors.primary,
                            strokeWidth: 2,
                            strokeColor: AppColors.surface,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.secondary.withValues(alpha: 0.22),
                              AppColors.secondary.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
