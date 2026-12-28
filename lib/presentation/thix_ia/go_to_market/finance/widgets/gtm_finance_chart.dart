
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_finance_chart.dart

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../gtm_core.dart';

class GtmFinanceChartPoint {
  const GtmFinanceChartPoint({
    required this.label,
    required this.revenue,
    required this.expenses,
  });

  final String label;
  final double revenue;
  final double expenses;

  double get profit => revenue - expenses;
}

class GtmFinanceChart extends StatelessWidget {
  const GtmFinanceChart({
    super.key,
    required this.points,
    this.title = 'Revenus et dépenses',
    this.subtitle = 'Évolution de votre activité financière',
    this.currency = 'USD',
    this.loading = false,
    this.showProfit = false,
    this.height = 250,
  });

  final List<GtmFinanceChartPoint> points;
  final String title;
  final String subtitle;
  final String currency;
  final bool loading;
  final bool showProfit;
  final double height;

  static const Color _revenueColor = Color(0xFF16A887);
  static const Color _expenseColor = Color(0xFFE47775);
  static const Color _profitColor = Color(0xFF6555D9);

  double get _maximumValue {
    if (points.isEmpty) return 100;

    var maximum = 0.0;

    for (final point in points) {
      if (point.revenue > maximum) maximum = point.revenue;
      if (point.expenses > maximum) maximum = point.expenses;
      if (showProfit && point.profit > maximum) {
        maximum = point.profit;
      }
    }

    if (maximum <= 0) return 100;
    return maximum * 1.25;
  }

  String _formatAxis(double value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)}B';
    }
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toStringAsFixed(0);
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF788196),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildChart() {
    if (points.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 36,
                color: Color(0xFFB8C0CE),
              ),
              SizedBox(height: 8),
              Text(
                'Aucune donnée financière disponible',
                style: TextStyle(
                  color: Color(0xFF929BAD),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final maxY = _maximumValue;
    final groupSpacing = points.length > 10 ? 12.0 : 20.0;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          groupsSpace: groupSpacing,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxY / 4,
            getDrawingHorizontalLine: (value) {
              return FlLine(
                color: gtmLine,
                strokeWidth: 1,
              );
            },
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF172033),
              tooltipRoundedRadius: 10,
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final point = points[group.x.toInt()];

                final label = rodIndex == 0
                    ? 'Revenus'
                    : rodIndex == 1
                        ? 'Dépenses'
                        : 'Résultat';

                return BarTooltipItem(
                  '$label\n${gtmMoney(rod.toY, currency)}',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 45,
                interval: maxY / 4,
                getTitlesWidget: (value, meta) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: Text(
                      _formatAxis(value),
                      style: const TextStyle(
                        color: Color(0xFF929BAD),
                        fontSize: 9,
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();

                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }

                  if (points.length > 8 && index % 2 != 0) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      points[index].label,
                      maxLines: 1,
                      style: const TextStyle(
                        color: Color(0xFF929BAD),
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(points.length, (index) {
            final point = points[index];

            final rods = <BarChartRodData>[
              BarChartRodData(
                toY: point.revenue < 0 ? 0 : point.revenue,
                color: _revenueColor,
                width: showProfit ? 7 : 11,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
              ),
              BarChartRodData(
                toY: point.expenses < 0 ? 0 : point.expenses,
                color: _expenseColor,
                width: showProfit ? 7 : 11,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
              ),
            ];

            if (showProfit) {
              rods.add(
                BarChartRodData(
                  toY: point.profit < 0 ? 0 : point.profit,
                  color: _profitColor,
                  width: 7,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(5),
                  ),
                ),
              );
            }

            return BarChartGroupData(
              x: index,
              barsSpace: 3,
              barRods: rods,
            );
          }),
        ),
        duration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gtmLine),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.025),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF172033),
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF929BAD),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _legendItem('Revenus', _revenueColor),
              _legendItem('Dépenses', _expenseColor),
              if (showProfit)
                _legendItem('Résultat', _profitColor),
            ],
          ),
          const SizedBox(height: 15),
          if (loading)
            SizedBox(
              height: height,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            )
          else
            _buildChart(),
          const SizedBox(height: 5),
          Text(
            'Montants en $currency',
            style: const TextStyle(
              color: Color(0xFF929BAD),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
