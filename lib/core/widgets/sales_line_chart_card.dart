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
    final safeMaxY = maxRevenue <= 0 ? 100000.0 : (maxRevenue * 1.2);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTypography.titleSm()),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: AppTypography.labelMd(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            if (points.isEmpty)
              SizedBox(
                height: 160,
                child: Center(
                  child: Text(
                    'Belum ada data grafik pada periode ini.',
                    style: AppTypography.bodyMd(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: safeMaxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: safeMaxY / 4,
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: AppColors.border,
                        strokeWidth: 1,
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
                              padding: const EdgeInsets.only(right: 6),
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
                          reservedSize: 28,
                          getTitlesWidget: (value, meta) {
                            final idx = value.round();
                            if (idx < 0 || idx >= points.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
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
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => AppColors.primary,
                        getTooltipItems: (touchedSpots) {
                          return touchedSpots.map((spot) {
                            final idx = spot.x.round();
                            final point =
                                idx >= 0 && idx < points.length
                                    ? points[idx]
                                    : null;
                            return LineTooltipItem(
                              '${point?.label ?? ''}\n${FormatRupiah.format(spot.y)}',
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
                        curveSmoothness: 0.25,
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
                          color: AppColors.secondary.withValues(alpha: 0.14),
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
