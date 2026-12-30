// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_profit_loss_page.dart
//
// NYIKA IA — Go to Market · Finance
// Compte de résultat : revenus, dépenses, bénéfice net et ratios financiers.
// Comparaisons temporelles et analyse par catégorie.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';

class GtmProfitLossPage extends ConsumerStatefulWidget {
  const GtmProfitLossPage({super.key});

  @override
  ConsumerState<GtmProfitLossPage> createState() => _GtmProfitLossPageState();
}

class _GtmProfitLossPageState extends ConsumerState<GtmProfitLossPage> {
  _PeriodFilter _period = _PeriodFilter.thisMonth;
  bool _showComparison = true;

  Future<void> _refresh() async {
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmRevenuesProvider);
    ref.invalidate(gtmExpenseCategoriesProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmExpensesProvider);
    final revenuesAsync = ref.watch(gtmRevenuesProvider);
    final categoriesAsync = ref.watch(gtmExpenseCategoriesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: gtmInk,
        elevation: 0,
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              gs(context, 'Compte de résultat', 'Profit & Loss', 'Faida na hasara'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Analyse de rentabilité financière',
                'Financial profitability analysis',
                'Uchambuzi wa faida ya kifedha',
              ),
              style: const TextStyle(fontSize: 11, color: gtmSoft, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _PeriodSelector(
              selected: _period,
              onChanged: (p) => setState(() => _period = p),
            ),
            const SizedBox(height: 18),
            expensesAsync.when(
              loading: () => const _LoadingCard(),
              error: (error, _) => _ErrorCard(message: error.toString(), onRetry: _refresh),
              data: (expenses) {
                return revenuesAsync.when(
                  loading: () => const _LoadingCard(),
                  error: (error, _) => _ErrorCard(message: error.toString(), onRetry: _refresh),
                  data: (revenues) {
                    return categoriesAsync.when(
                      loading: () => const _LoadingCard(),
                      error: (error, _) => _ErrorCard(message: error.toString(), onRetry: _refresh),
                      data: (categories) {
                        final data = _computePLData(
                          expenses: expenses,
                          revenues: revenues,
                          categories: categories,
                          period: _period,
                          withComparison: _showComparison,
                        );
                        return _buildContent(data);
                      },
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(_PLData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HeroCard(data: data),
        const SizedBox(height: 18),
        _KeyMetricsGrid(data: data),
        const SizedBox(height: 18),
        _ComparisonToggle(
          showComparison: _showComparison,
          onChanged: (v) => setState(() => _showComparison = v),
        ),
        if (_showComparison && data.previous != null) ...[
          const SizedBox(height: 12),
          _ComparisonCard(current: data, previous: data.previous!),
        ],
        const SizedBox(height: 18),
        _SectionTitle(
          title: gs(context, 'Détail des opérations', 'Operations breakdown', 'Muhtasari wa shughuli'),
          subtitle: gs(context, 'Répartition par catégorie', 'Breakdown by category', 'Mgawanyo kwa kategoria'),
        ),
        const SizedBox(height: 12),
        _RevenueExpenseChart(data: data),
        const SizedBox(height: 16),
        _CategoryBreakdown(data: data),
        const SizedBox(height: 18),
        _SectionTitle(
          title: gs(context, 'Top dépenses', 'Top expenses', 'Matumizi makuu'),
          subtitle: gs(context, 'Les 5 dépenses les plus importantes', 'Top 5 largest expenses', 'Matumizi 5 makubwa zaidi'),
        ),
        const SizedBox(height: 12),
        _TopExpensesList(expenses: data.topExpenses),
        const SizedBox(height: 18),
        _FinancialRatios(data: data),
        const SizedBox(height: 18),
        _AccountingNotice(),
      ],
    );
  }

  _PLData _computePLData({
    required List<GtmExpenseModel> expenses,
    required List<GtmRevenueModel> revenues,
    required List<GtmExpenseCategoryModel> categories,
    required _PeriodFilter period,
    required bool withComparison,
  }) {
    final now = DateTime.now();
    final dateRange = period.getDateRange(now);
    final previousRange = withComparison ? period.getPreviousDateRange(now) : null;

    // Filtrer les dépenses et revenus pour la période courante
    final currentExpenses = expenses.where((e) {
      final date = e.expenseDate;
      return !date.isBefore(dateRange.start) && !date.isAfter(dateRange.end);
    }).toList();

    final currentRevenues = revenues.where((r) {
      final date = r.revenueDate;
      return !date.isBefore(dateRange.start) && !date.isAfter(dateRange.end);
    }).toList();

    // Filtrer pour la période précédente
    List<GtmExpenseModel>? previousExpenses;
    List<GtmRevenueModel>? previousRevenues;
    if (previousRange != null) {
      previousExpenses = expenses.where((e) {
        final date = e.expenseDate;
        return !date.isBefore(previousRange.start) && !date.isAfter(previousRange.end);
      }).toList();

      previousRevenues = revenues.where((r) {
        final date = r.revenueDate;
        return !date.isBefore(previousRange.start) && !date.isAfter(previousRange.end);
      }).toList();
    }

    // Calculer les totaux
    final totalRevenue = currentRevenues.fold<double>(0, (sum, r) => sum + r.amount);
    final totalExpenses = currentExpenses.fold<double>(0, (sum, e) => sum + e.amount);
    final netProfit = totalRevenue - totalExpenses;
    final grossMargin = totalRevenue > 0 ? (netProfit / totalRevenue) * 100 : 0.0;

    // Breakdown par catégorie
    final categoryBreakdown = <String, _CategoryData>{};
    for (final expense in currentExpenses) {
      final categoryId = expense.categoryId ?? 'uncategorized';
      final category = categories.firstWhere(
        (c) => c.id == categoryId,
        orElse: () => GtmExpenseCategoryModel(shopId: '', 
          id: categoryId,
          name: gs(context, 'Non catégorisé', 'Uncategorized', 'Haijawekwa kategoria'),
          color: '#6F7D8C',
        ),
      );

      if (!categoryBreakdown.containsKey(categoryId)) {
        categoryBreakdown[categoryId] = _CategoryData(
          category: category,
          total: 0,
          count: 0,
        );
      }

      categoryBreakdown[categoryId] = _CategoryData(
        category: categoryBreakdown[categoryId]!.category,
        total: categoryBreakdown[categoryId]!.total + expense.amount,
        count: categoryBreakdown[categoryId]!.count + 1,
      );
    }

    final sortedCategories = categoryBreakdown.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    // Top 5 dépenses
    final topExpenses = currentExpenses
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final top5 = topExpenses.take(5).toList();

    // Données précédentes pour comparaison
    _PLData? previousData;
    if (previousExpenses != null && previousRevenues != null) {
      final prevRevenue = previousRevenues.fold<double>(0, (sum, r) => sum + r.amount);
      final prevExpenses = previousExpenses.fold<double>(0, (sum, e) => sum + e.amount);
      final prevProfit = prevRevenue - prevExpenses;
      final prevMargin = prevRevenue > 0 ? (prevProfit / prevRevenue) * 100 : 0.0;

      previousData = _PLData(
        totalRevenue: prevRevenue,
        totalExpenses: prevExpenses,
        netProfit: prevProfit,
        grossMargin: prevMargin,
        categoryBreakdown: sortedCategories,
        topExpenses: [],
        periodLabel: period.getPreviousLabel(now, context),
      );
    }

    return _PLData(
      totalRevenue: totalRevenue,
      totalExpenses: totalExpenses,
      netProfit: netProfit,
      grossMargin: grossMargin,
      categoryBreakdown: sortedCategories,
      topExpenses: top5,
      periodLabel: period.getLabel(now, context),
      previous: previousData,
      currency: currentExpenses.isNotEmpty
          ? currentExpenses.first.currency
          : currentRevenues.isNotEmpty
              ? currentRevenues.first.currency
              : 'USD',
    );
  }
}

// =============================================================================
// DATA MODELS
// =============================================================================

class _PLData {
  final double totalRevenue;
  final double totalExpenses;
  final double netProfit;
  final double grossMargin;
  final List<_CategoryData> categoryBreakdown;
  final List<GtmExpenseModel> topExpenses;
  final String periodLabel;
  final _PLData? previous;
  final String currency;

  const _PLData({
    required this.totalRevenue,
    required this.totalExpenses,
    required this.netProfit,
    required this.grossMargin,
    required this.categoryBreakdown,
    required this.topExpenses,
    required this.periodLabel,
    this.previous,
    this.currency = 'USD',
  });

  bool get isProfitable => netProfit >= 0;
  double get expenseRatio => totalRevenue > 0 ? (totalExpenses / totalRevenue) * 100 : 0.0;
}

class _CategoryData {
  final GtmExpenseCategoryModel category;
  final double total;
  final int count;

  const _CategoryData({
    required this.category,
    required this.total,
    required this.count,
  });
}

enum _PeriodFilter {
  thisWeek,
  thisMonth,
  thisQuarter,
  thisYear,
  lastMonth,
}

extension _PeriodFilterX on _PeriodFilter {
  String getLabel(DateTime now, BuildContext context) {
    switch (this) {
      case _PeriodFilter.thisWeek:
        return gs(context, 'Cette semaine', 'This week', 'Wiki hii');
      case _PeriodFilter.thisMonth:
        final monthNames = [
          'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
          'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
        ];
        return '${monthNames[now.month - 1]} ${now.year}';
      case _PeriodFilter.thisQuarter:
        final quarter = ((now.month - 1) ~/ 3) + 1;
        return 'Q$quarter ${now.year}';
      case _PeriodFilter.thisYear:
        return '${now.year}';
      case _PeriodFilter.lastMonth:
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final year = now.month == 1 ? now.year - 1 : now.year;
        final monthNames = [
          'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
          'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
        ];
        return '${monthNames[lastMonth - 1]} $year';
    }
  }

  String getPreviousLabel(DateTime now, BuildContext context) {
    switch (this) {
      case _PeriodFilter.thisWeek:
        return gs(context, 'Semaine dernière', 'Last week', 'Wiki iliyopita');
      case _PeriodFilter.thisMonth:
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final year = now.month == 1 ? now.year - 1 : now.year;
        final monthNames = [
          'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
          'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
        ];
        return '${monthNames[lastMonth - 1]} $year';
      case _PeriodFilter.thisQuarter:
        final currentQuarter = ((now.month - 1) ~/ 3) + 1;
        final prevQuarter = currentQuarter == 1 ? 4 : currentQuarter - 1;
        final year = currentQuarter == 1 ? now.year - 1 : now.year;
        return 'Q$prevQuarter $year';
      case _PeriodFilter.thisYear:
        return '${now.year - 1}';
      case _PeriodFilter.lastMonth:
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final prevMonth = lastMonth == 1 ? 12 : lastMonth - 1;
        final year = lastMonth == 1 ? now.year - 1 : now.year;
        final monthNames = [
          'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
          'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
        ];
        return '${monthNames[prevMonth - 1]} $year';
    }
  }

  ({DateTime start, DateTime end}) getDateRange(DateTime now) {
    switch (this) {
      case _PeriodFilter.thisWeek:
        final weekday = now.weekday;
        final start = now.subtract(Duration(days: weekday - 1));
        return (start: DateTime(start.year, start.month, start.day), end: now);
      case _PeriodFilter.thisMonth:
        return (
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
        );
      case _PeriodFilter.thisQuarter:
        final quarter = ((now.month - 1) ~/ 3) + 1;
        final startMonth = (quarter - 1) * 3 + 1;
        return (
          start: DateTime(now.year, startMonth, 1),
          end: DateTime(now.year, startMonth + 3, 0, 23, 59, 59),
        );
      case _PeriodFilter.thisYear:
        return (
          start: DateTime(now.year, 1, 1),
          end: DateTime(now.year, 12, 31, 23, 59, 59),
        );
      case _PeriodFilter.lastMonth:
        final lastMonth = now.month == 1 ? 12 : now.month - 1;
        final year = now.month == 1 ? now.year - 1 : now.year;
        return (
          start: DateTime(year, lastMonth, 1),
          end: DateTime(year, lastMonth + 1, 0, 23, 59, 59),
        );
    }
  }

  ({DateTime start, DateTime end})? getPreviousDateRange(DateTime now) {
    switch (this) {
      case _PeriodFilter.thisWeek:
        final currentRange = getDateRange(now);
        final prevEnd = currentRange.start.subtract(const Duration(days: 1));
        final prevStart = prevEnd.subtract(const Duration(days: 6));
        return (start: prevStart, end: prevEnd);
      case _PeriodFilter.thisMonth:
      case _PeriodFilter.lastMonth:
        final currentRange = getDateRange(now);
        final prevEnd = currentRange.start.subtract(const Duration(days: 1));
        final prevStart = DateTime(prevEnd.year, prevEnd.month, 1);
        return (start: prevStart, end: prevEnd);
      case _PeriodFilter.thisQuarter:
        final currentRange = getDateRange(now);
        final prevEnd = currentRange.start.subtract(const Duration(days: 1));
        final prevQuarterMonth = prevEnd.month - 2;
        final prevStart = DateTime(prevEnd.year, prevQuarterMonth, 1);
        return (start: prevStart, end: prevEnd);
      case _PeriodFilter.thisYear:
        final prevYear = now.year - 1;
        return (
          start: DateTime(prevYear, 1, 1),
          end: DateTime(prevYear, 12, 31, 23, 59, 59),
        );
    }
  }
}

// =============================================================================
// WIDGETS
// =============================================================================

class _PeriodSelector extends StatelessWidget {
  BuildContext get context => throw UnimplementedError();
  const _PeriodSelector({required this.selected, required this.onChanged});
  final _PeriodFilter selected;
  final ValueChanged<_PeriodFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: _PeriodFilter.values.map((period) {
          final isSelected = period == selected;
          return Expanded(
            child: InkWell(
              onTap: () => onChanged(period),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? gtmIris : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _periodShortLabel(period),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : gtmSoft,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  String _periodShortLabel(_PeriodFilter period) {
    switch (period) {
      case _PeriodFilter.thisWeek:
        return gs(context, 'Semaine', 'Week', 'Wiki');
      case _PeriodFilter.thisMonth:
        return gs(context, 'Mois', 'Month', 'Mwezi');
      case _PeriodFilter.thisQuarter:
        return gs(context, 'Trimestre', 'Quarter', 'Robo');
      case _PeriodFilter.thisYear:
        return gs(context, 'Année', 'Year', 'Mwaka');
      case _PeriodFilter.lastMonth:
        return gs(context, 'Mois -1', 'Last month', 'Mwezi -1');
    }
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.data});
  final _PLData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: data.isProfitable
              ? [const Color(0xFF0FAF8F), const Color(0xFF23C4A0)]
              : [const Color(0xFFD45C70), const Color(0xFFE67389)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: (data.isProfitable ? gtmMint : gtmCoral).withOpacity(0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  data.isProfitable ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.periodLabel,
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      gs(
                        context,
                        data.isProfitable ? 'Bénéfice net' : 'Perte nette',
                        data.isProfitable ? 'Net profit' : 'Net loss',
                        data.isProfitable ? 'Faida halisi' : 'Hasara halisi',
                      ),
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            gtmMoney(data.netProfit, data.currency),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.20),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${data.grossMargin.toStringAsFixed(1)}% ${gs(context, 'de marge', 'margin', 'faida')}',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyMetricsGrid extends StatelessWidget {
  const _KeyMetricsGrid({required this.data});
  final _PLData data;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _MetricCard(
          label: gs(context, 'Revenus', 'Revenue', 'Mapato'),
          value: gtmMoney(data.totalRevenue, data.currency),
          icon: Icons.trending_up_rounded,
          color: gtmMint,
        ),
        _MetricCard(
          label: gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
          value: gtmMoney(data.totalExpenses, data.currency),
          icon: Icons.trending_down_rounded,
          color: gtmCoral,
        ),
        _MetricCard(
          label: gs(context, 'Ratio dépenses', 'Expense ratio', 'Uwiano wa matumizi'),
          value: '${data.expenseRatio.toStringAsFixed(1)}%',
          icon: Icons.pie_chart_outline_rounded,
          color: gtmIris,
        ),
        _MetricCard(
          label: gs(context, 'Marge brute', 'Gross margin', 'Faida ghafi'),
          value: '${data.grossMargin.toStringAsFixed(1)}%',
          icon: Icons.analytics_outlined,
          color: data.isProfitable ? gtmMint : gtmCoral,
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(color: gtmSoft, fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparisonToggle extends StatelessWidget {
  const _ComparisonToggle({required this.showComparison, required this.onChanged});
  final bool showComparison;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.compare_arrows_rounded, color: gtmIris, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Comparer avec la période précédente',
                'Compare with previous period',
                'Linganisha na kipindi kilichopita',
              ),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gtmInk),
            ),
          ),
          Switch.adaptive(
            value: showComparison,
            onChanged: onChanged,
            activeColor: gtmIris,
          ),
        ],
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.current, required this.previous});
  final _PLData current;
  final _PLData previous;

  @override
  Widget build(BuildContext context) {
    final revenueChange = _computeChange(current.totalRevenue, previous.totalRevenue);
    final expenseChange = _computeChange(current.totalExpenses, previous.totalExpenses);
    final profitChange = _computeChange(current.netProfit, previous.netProfit);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Évolution vs ${previous.periodLabel}', 'Evolution vs ${previous.periodLabel}', 'Mabadiliko vs ${previous.periodLabel}'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 14),
          _ComparisonRow(
            label: gs(context, 'Revenus', 'Revenue', 'Mapato'),
            change: revenueChange,
            color: gtmMint,
          ),
          const SizedBox(height: 10),
          _ComparisonRow(
            label: gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
            change: expenseChange,
            color: gtmCoral,
            invertColor: true,
          ),
          const SizedBox(height: 10),
          _ComparisonRow(
            label: gs(context, 'Bénéfice', 'Profit', 'Faida'),
            change: profitChange,
            color: gtmIris,
          ),
        ],
      ),
    );
  }

  double _computeChange(double current, double previous) {
    if (previous == 0) return current > 0 ? 100.0 : 0.0;
    return ((current - previous) / previous) * 100;
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.change,
    required this.color,
    this.invertColor = false,
  });

  final String label;
  final double change;
  final Color color;
  final bool invertColor;

  @override
  Widget build(BuildContext context) {
    final isPositive = invertColor ? change < 0 : change > 0;
    final displayColor = isPositive ? gtmMint : gtmCoral;
    final icon = isPositive ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: gtmSoft),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: displayColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: displayColor),
              const SizedBox(width: 3),
              Text(
                '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: displayColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11, color: gtmSoft),
        ),
      ],
    );
  }
}

class _RevenueExpenseChart extends StatelessWidget {
  const _RevenueExpenseChart({required this.data});
  final _PLData data;

  @override
  Widget build(BuildContext context) {
    if (data.categoryBreakdown.isEmpty) {
      return const SizedBox.shrink();
    }

    final totalExpenses = data.categoryBreakdown.fold<double>(0, (sum, c) => sum + c.total);
    final topCategories = data.categoryBreakdown.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Répartition des dépenses', 'Expense breakdown', 'Mgawanyo wa matumizi'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sections: topCategories.map((cat) {
                  final percentage = (cat.total / totalExpenses) * 100;
                  final color = Color(int.parse(cat.category.color.replaceFirst('#', '0xFF')));
                  return PieChartSectionData(
                    value: cat.total,
                    color: color,
                    radius: 50,
                    title: '${percentage.toStringAsFixed(0)}%',
                    titleStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  );
                }).toList(),
                sectionsSpace: 2,
                centerSpaceRadius: 40,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...topCategories.map((cat) {
            final color = Color(int.parse(cat.category.color.replaceFirst('#', '0xFF')));
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cat.category.name,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: gtmInk),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    gtmMoney(cat.total, data.currency),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: gtmInk),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.data});
  final _PLData data;

  @override
  Widget build(BuildContext context) {
    if (data.categoryBreakdown.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gtmLine),
        ),
        child: Column(
          children: [
            const Icon(Icons.category_outlined, size: 48, color: gtmSoft),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Aucune dépense catégorisée', 'No categorized expenses', 'Hakuna matumizi yaliyowekwa kategoria'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: gtmInk),
            ),
            const SizedBox(height: 6),
            Text(
              gs(
                context,
                'Ajoutez des catégories à vos dépenses pour voir cette analyse.',
                'Add categories to your expenses to see this analysis.',
                'Ongeza kategoria kwenye matumizi yako kuona uchambuzi huu.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: gtmSoft, height: 1.4),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Détail par catégorie', 'Category details', 'Maelezo kwa kategoria'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 12),
          ...data.categoryBreakdown.map((cat) => _CategoryRow(category: cat, currency: data.currency)),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.currency});
  final _CategoryData category;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final color = Color(int.parse(category.category.color.replaceFirst('#', '0xFF')));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.category_outlined, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.category.name,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gtmInk),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${category.count} ${gs(context, 'transaction(s)', 'transaction(s)', 'miamala')}',
                  style: const TextStyle(fontSize: 10, color: gtmSoft),
                ),
              ],
            ),
          ),
          Text(
            gtmMoney(category.total, currency),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: gtmInk),
          ),
        ],
      ),
    );
  }
}

class _TopExpensesList extends StatelessWidget {
  const _TopExpensesList({required this.expenses});
  final List<GtmExpenseModel> expenses;

  @override
  Widget build(BuildContext context) {
    if (expenses.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...expenses.asMap().entries.map((entry) {
            final index = entry.key;
            final expense = entry.value;
            return Padding(
              padding: EdgeInsets.only(bottom: index < expenses.length - 1 ? 12 : 0),
              child: _TopExpenseRow(rank: index + 1, expense: expense),
            );
          }),
        ],
      ),
    );
  }
}

class _TopExpenseRow extends StatelessWidget {
  const _TopExpenseRow({required this.rank, required this.expense});
  final int rank;
  final GtmExpenseModel expense;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: rank <= 3 ? gtmAmber.withOpacity(0.15) : gtmBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: rank <= 3 ? gtmAmber : gtmSoft,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                expense.title,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gtmInk),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                _formatDate(expense.expenseDate),
                style: const TextStyle(fontSize: 10, color: gtmSoft),
              ),
            ],
          ),
        ),
        Text(
          gtmMoney(expense.amount, expense.currency),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: gtmCoral),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class _FinancialRatios extends StatelessWidget {
  const _FinancialRatios({required this.data});
  final _PLData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Ratios financiers', 'Financial ratios', 'Viwango vya kifedha'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 14),
          _RatioRow(
            label: gs(context, 'Marge brute', 'Gross margin', 'Faida ghafi'),
            value: '${data.grossMargin.toStringAsFixed(1)}%',
            color: data.isProfitable ? gtmMint : gtmCoral,
          ),
          const SizedBox(height: 10),
          _RatioRow(
            label: gs(context, 'Ratio de dépenses', 'Expense ratio', 'Uwiano wa matumizi'),
            value: '${data.expenseRatio.toStringAsFixed(1)}%',
            color: data.expenseRatio < 80 ? gtmMint : data.expenseRatio < 100 ? gtmAmber : gtmCoral,
          ),
          const SizedBox(height: 10),
          _RatioRow(
            label: gs(context, 'Dépenses par transaction', 'Expense per transaction', 'Matumizi kwa muamala'),
            value: data.topExpenses.isNotEmpty
                ? gtmMoney(data.totalExpenses / data.topExpenses.length, data.currency)
                : '—',
            color: gtmIris,
          ),
        ],
      ),
    );
  }
}

class _RatioRow extends StatelessWidget {
  const _RatioRow({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: gtmSoft)),
        Text(
          value,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color),
        ),
      ],
    );
  }
}

class _AccountingNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmIris.withOpacity(0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: gtmIris, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Ce compte de résultat est calculé à partir des dépenses approuvées et des revenus comptabilisés. Il ne tient pas compte du COGS (coût des marchandises vendues) ni des charges non catégorisées.',
                'This P&L is calculated from approved expenses and posted revenues. It does not account for COGS (Cost of Goods Sold) or uncategorized charges.',
                'Faida na hasara hii imehesabiwa kutoka kwa matumizi yaliyoidhinishwa na mapato yaliyothibitishwa. Haijumuisha COGS (gharama ya bidhaa zilizouzwa) wala gharama zisizowekwa kategoria.',
              ),
              style: const TextStyle(color: gtmInk, fontSize: 10.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: const Center(child: CircularProgressIndicator(color: gtmIris)),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: gtmCoral.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmCoral.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: gtmCoral),
          const SizedBox(height: 12),
          Text(
            gs(context, 'Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: gtmSoft)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
          ),
        ],
      ),
    );
  }
}
