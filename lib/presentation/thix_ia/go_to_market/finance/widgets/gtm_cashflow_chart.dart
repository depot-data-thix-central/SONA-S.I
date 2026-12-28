
// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_cashflow_chart.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../gtm_core.dart';

/// ---------------------------------------------------------------------------
/// Cashflow chart point
/// ---------------------------------------------------------------------------

class GtmCashflowChartPoint {
  const GtmCashflowChartPoint({
    required this.label,
    required this.inflows,
    required this.outflows,
    required this.closingBalance,
  });

  final String label;
  final double inflows;
  final double outflows;
  final double closingBalance;

  double get netFlow => inflows - outflows;
}

/// ---------------------------------------------------------------------------
/// Cashflow chart
/// ---------------------------------------------------------------------------

class GtmCashflowChart extends StatelessWidget {
  const GtmCashflowChart({
    super.key,
    required this.points,
    required this.currency,
    this.title = 'Flux de trésorerie',
    this.subtitle = 'Entrées, sorties et solde disponible',
    this.loading = false,
    this.showBalance = true,
    this.height = 260,
  });

  final List<GtmCashflowChartPoint> points;
  final String currency;
  final String title;
  final String subtitle;
  final bool loading;
  final bool showBalance;
  final double height;

  static const Color _inflowColor = Color(0xFF16A887);
  static const Color _outflowColor = Color(0xFFE47775);
  static const Color _balanceColor = Color(0xFF6555D9);

  double get _maximumFlow {
    if (points.isEmpty) return 100;

    var maximum = 0.0;

    for (final point in points) {
      if (point.inflows > maximum) maximum = point.inflows;
      if (point.outflows > maximum) maximum = point.outflows;
    }

    return maximum <= 0 ? 100 : maximum * 1.25;
  }

  double get _maximumBalance {
    if (points.isEmpty) return 100;

    var maximum = 0.0;

    for (final point in points) {
      final value = point.closingBalance.abs();
      if (value > maximum) maximum = value;
    }

    return maximum <= 0 ? 100 : maximum * 1.2;
  }

  String _formatAxis(double value) {
    final absolute = value.abs();

    if (absolute >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)}B';
    }
    if (absolute >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (absolute >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }

    return value.toStringAsFixed(0);
  }

  Widget _legend(String label, Color color) {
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

  Widget _emptyState() {
    return const SizedBox(
      height: 180,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              color: Color(0xFFB8C0CE),
              size: 36,
            ),
            SizedBox(height: 9),
            Text(
              'Aucune donnée de trésorerie disponible',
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

  Widget _flowChart() {
    final maxY = _maximumFlow;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          groupsSpace: points.length > 10 ? 12 : 20,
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
                final label = rodIndex == 0 ? 'Entrées' : 'Sorties';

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

                  if (points.length > 8 && index.isOdd) {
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

            return BarChartGroupData(
              x: index,
              barsSpace: 4,
              barRods: [
                BarChartRodData(
                  toY: point.inflows < 0 ? 0 : point.inflows,
                  color: _inflowColor,
                  width: 9,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(5),
                  ),
                ),
                BarChartRodData(
                  toY: point.outflows < 0 ? 0 : point.outflows,
                  color: _outflowColor,
                  width: 9,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(5),
                  ),
                ),
              ],
            );
          }),
        ),
        duration: const Duration(milliseconds: 350),
      ),
    );
  }

  Widget _balanceChart() {
    final maxY = _maximumBalance;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: -maxY,
          maxY: maxY,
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
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF172033),
              tooltipRoundedRadius: 10,
              getTooltipItems: (spots) {
                return spots.map((spot) {
                  return LineTooltipItem(
                    gtmMoney(spot.y, currency),
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList();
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
                interval: maxY / 2,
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

                  if (points.length > 8 && index.isOdd) {
                    return const SizedBox.shrink();
                  }

                  return Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      points[index].label,
                      style: const TextStyle(
                        color: Color(0xFF929BAD),
                        fontSize: 9,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                points.length,
                (index) => FlSpot(
                  index.toDouble(),
                  points[index].closingBalance,
                ),
              ),
              isCurved: true,
              color: _balanceColor,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: points.length <= 12,
              ),
              belowBarData: BarAreaData(
                show: true,
                color: _balanceColor.withOpacity(.08),
              ),
            ),
          ],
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
              if (showBalance)
                _legend('Solde de clôture', _balanceColor)
              else ...[
                _legend('Entrées', _inflowColor),
                _legend('Sorties', _outflowColor),
              ],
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
          else if (points.isEmpty)
            _emptyState()
          else if (showBalance)
            _balanceChart()
          else
            _flowChart(),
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
