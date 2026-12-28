// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_home_page.dart
//
// SONA S.I — Go to Market · Finance Dashboard
// Tableau de bord financier avancé : KPIs, graphiques, insights, prévisions.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_cashflow_model.dart';
import '../models/gtm_budget_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';
import '../providers/gtm_budget_providers.dart';
import '../providers/gtm_financial_report_providers.dart';

// =============================================================================
// PERIOD ENUM & EXTENSION
// =============================================================================

enum GtmFinancePeriod {
  thisMonth,
  lastMonth,
  thisQuarter,
  thisYear,
  allTime,
}

extension GtmFinancePeriodX on GtmFinancePeriod {
  String label(BuildContext context) {
    switch (this) {
      case GtmFinancePeriod.thisMonth:
        return gs(context, 'Ce mois', 'This month', 'Mwezi huu');
      case GtmFinancePeriod.lastMonth:
        return gs(context, 'Mois dernier', 'Last month', 'Mwezi uliopita');
      case GtmFinancePeriod.thisQuarter:
        return gs(context, 'Ce trimestre', 'This quarter', 'Robo hii');
      case GtmFinancePeriod.thisYear:
        return gs(context, 'Cette année', 'This year', 'Mwaka huu');
      case GtmFinancePeriod.allTime:
        return gs(context, 'Tout', 'All time', 'Wakati wote');
    }
  }

  String shortLabel(BuildContext context) {
    switch (this) {
      case GtmFinancePeriod.thisMonth:
        return gs(context, 'Mois', 'Month', 'Mwezi');
      case GtmFinancePeriod.lastMonth:
        return gs(context, 'M-1', 'M-1', 'M-1');
      case GtmFinancePeriod.thisQuarter:
        return gs(context, 'Trim.', 'Qtr', 'Robo');
      case GtmFinancePeriod.thisYear:
        return gs(context, 'Année', 'Year', 'Mwaka');
      case GtmFinancePeriod.allTime:
        return gs(context, 'Tout', 'All', 'Zote');
    }
  }

  ({DateTime start, DateTime end}) range() {
    final now = DateTime.now();
    switch (this) {
      case GtmFinancePeriod.thisMonth:
        return (
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
        );
      case GtmFinancePeriod.lastMonth:
        return (
          start: DateTime(now.year, now.month - 1, 1),
          end: DateTime(now.year, now.month, 0, 23, 59, 59),
        );
      case GtmFinancePeriod.thisQuarter:
        final q = ((now.month - 1) ~/ 3) + 1;
        final startMonth = (q - 1) * 3 + 1;
        return (
          start: DateTime(now.year, startMonth, 1),
          end: DateTime(now.year, startMonth + 3, 0, 23, 59, 59),
        );
      case GtmFinancePeriod.thisYear:
        return (
          start: DateTime(now.year, 1, 1),
          end: DateTime(now.year, 12, 31, 23, 59, 59),
        );
      case GtmFinancePeriod.allTime:
        return (
          start: DateTime(2000),
          end: DateTime(now.year + 1, 12, 31, 23, 59, 59),
        );
    }
  }

  ({DateTime start, DateTime end}) previousRange() {
    final current = range();
    final duration = current.end.difference(current.start);
    return (
      start: current.start.subtract(duration),
      end: current.start.subtract(const Duration(seconds: 1)),
    );
  }
}

// =============================================================================
// PROVIDERS
// =============================================================================

final gtmFinancePeriodProvider =
    StateProvider<GtmFinancePeriod>((ref) => GtmFinancePeriod.thisMonth);

final gtmFinanceCompareProvider = StateProvider<bool>((ref) => true);

final gtmFinanceInsightsProvider = FutureProvider<List<_Insight>>((ref) async {
  final expenses = await ref.watch(gtmExpensesProvider.future);
  final revenues = await ref.watch(gtmRevenuesProvider.future);
  final accounts = await ref.watch(gtmFinancialAccountsProvider.future);
  final budgets = await ref.watch(gtmActiveBudgetsProvider.future);
  final period = ref.watch(gtmFinancePeriodProvider);

  final insights = <_Insight>[];
  final range = period.range();

  // Filtrer par période
  final periodExpenses = expenses.where((e) {
    final d = e.expenseDate;
    return !d.isBefore(range.start) && !d.isAfter(range.end);
  }).toList();

  final periodRevenues = revenues.where((r) {
    final d = r.revenueDate;
    return !d.isBefore(range.start) && !d.isAfter(range.end);
  }).toList();

  // Insight 1: Burn rate
  final totalExpenses = periodExpenses.fold<double>(0, (s, e) => s + e.effectiveTotal);
  final days = range.end.difference(range.start).inDays + 1;
  final burnRate = days > 0 ? totalExpenses / days : 0.0;
  
  if (burnRate > 0) {
    final totalBalance = accounts.where((a) => a.isActive && a.includeInCashflow)
        .fold<double>(0, (s, a) => s + a.currentBalance);
    final runway = burnRate > 0 ? (totalBalance / burnRate).floor() : 999;
    
    if (runway < 30) {
      insights.add(_Insight(
        type: _InsightType.warning,
        title: 'Runway critique',
        message: 'Votre trésorerie ne couvre que $runway jours au rythme actuel.',
        action: 'Réduire les dépenses',
      ));
    } else if (runway < 90) {
      insights.add(_Insight(
        type: _InsightType.info,
        title: 'Runway à surveiller',
        message: '$runway jours de trésorerie restants au rythme actuel.',
        action: 'Voir les prévisions',
      ));
    }
  }

  // Insight 2: Taux de recouvrement
  final totalRevenue = periodRevenues.fold<double>(0, (s, r) => s + r.effectiveTotal);
  final totalReceived = periodRevenues.fold<double>(0, (s, r) => s + r.receivedAmount);
  final collectionRate = totalRevenue > 0 ? (totalReceived / totalRevenue) * 100 : 0.0;

  if (collectionRate < 70 && totalRevenue > 0) {
    insights.add(_Insight(
      type: _InsightType.warning,
      title: 'Recouvrement faible',
      message: '${collectionRate.toStringAsFixed(0)}% seulement des revenus ont été encaissés.',
      action: 'Relancer les clients',
    ));
  }

  // Insight 3: Budgets dépassés
  final overBudgets = budgets.where((b) => b.isOverBudget).length;
  if (overBudgets > 0) {
    insights.add(_Insight(
      type: _InsightType.critical,
      title: 'Budgets dépassés',
      message: '$overBudgets budget(s) ont dépassé leur limite.',
      action: 'Voir les budgets',
    ));
  }

  // Insight 4: Croissance
  final prevRange = period.previousRange();
  final prevExpenses = expenses.where((e) {
    final d = e.expenseDate;
    return !d.isBefore(prevRange.start) && !d.isAfter(prevRange.end);
  }).fold<double>(0, (s, e) => s + e.effectiveTotal);

  if (prevExpenses > 0) {
    final growth = ((totalExpenses - prevExpenses) / prevExpenses) * 100;
    if (growth > 30) {
      insights.add(_Insight(
        type: _InsightType.warning,
        title: 'Hausse des dépenses',
        message: '+${growth.toStringAsFixed(0)}% vs période précédente.',
        action: 'Analyser les causes',
      ));
    } else if (growth < -20) {
      insights.add(_Insight(
        type: _InsightType.success,
        title: 'Économies réalisées',
        message: '${growth.toStringAsFixed(0)}% vs période précédente.',
        action: null,
      ));
    }
  }

  return insights;
});

// =============================================================================
// DATA CLASSES
// =============================================================================

enum _InsightType { info, success, warning, critical }

class _Insight {
  final _InsightType type;
  final String title;
  final String message;
  final String? action;

  const _Insight({
    required this.type,
    required this.title,
    required this.message,
    this.action,
  });

  Color get color {
    switch (type) {
      case _InsightType.info:
        return gtmIris;
      case _InsightType.success:
        return gtmMint;
      case _InsightType.warning:
        return gtmAmber;
      case _InsightType.critical:
        return gtmCoral;
    }
  }

  IconData get icon {
    switch (type) {
      case _InsightType.info:
        return Icons.lightbulb_outline;
      case _InsightType.success:
        return Icons.check_circle_outline;
      case _InsightType.warning:
        return Icons.warning_amber_rounded;
      case _InsightType.critical:
        return Icons.error_outline;
    }
  }
}

class _DashboardData {
  final double totalRevenue;
  final double totalExpenses;
  final double totalReceived;
  final double totalPaid;
  final double totalBalance;
  final double netResult;
  final double cashResult;
  final double margin;
  final double collectionRate;
  final double burnRate;
  final int runway;
  final int expenseCount;
  final int revenueCount;
  final int accountCount;
  final int pendingExpenses;
  final int overdueExpenses;
  final List<_MonthlyPoint> monthlySeries;
  final List<_CategoryBreakdown> categoryBreakdown;
  final List<GtmFinancialAccountModel> accounts;
  final List<GtmBudgetModel> budgets;
  final List<GtmBudgetModel> overBudgets;
  final GtmCashflowModel? latestCashflow;

  const _DashboardData({
    required this.totalRevenue,
    required this.totalExpenses,
    required this.totalReceived,
    required this.totalPaid,
    required this.totalBalance,
    required this.netResult,
    required this.cashResult,
    required this.margin,
    required this.collectionRate,
    required this.burnRate,
    required this.runway,
    required this.expenseCount,
    required this.revenueCount,
    required this.accountCount,
    required this.pendingExpenses,
    required this.overdueExpenses,
    required this.monthlySeries,
    required this.categoryBreakdown,
    required this.accounts,
    required this.budgets,
    required this.overBudgets,
    this.latestCashflow,
  });

  bool get isProfitable => netResult >= 0;
  bool get hasCashflow => cashResult != 0;
}

class _MonthlyPoint {
  final DateTime month;
  final double revenue;
  final double expenses;
  final double net;

  const _MonthlyPoint({
    required this.month,
    required this.revenue,
    required this.expenses,
    required this.net,
  });

  String get label {
    const months = ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Jun', 'Jul', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc'];
    return months[month.month - 1];
  }
}

class _CategoryBreakdown {
  final String name;
  final String color;
  final double amount;
  final double percentage;

  const _CategoryBreakdown({
    required this.name,
    required this.color,
    required this.amount,
    required this.percentage,
  });
}

// =============================================================================
// MAIN PAGE
// =============================================================================

class GtmFinanceHomePage extends ConsumerStatefulWidget {
  const GtmFinanceHomePage({
    super.key,
    this.onOpenExpenses,
    this.onOpenAccounts,
    this.onOpenTransactions,
    this.onOpenRevenues,
    this.onOpenCashflow,
    this.onOpenBudgets,
    this.onOpenReports,
    this.onOpenProfitLoss,
  });

  final VoidCallback? onOpenExpenses;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenTransactions;
  final VoidCallback? onOpenRevenues;
  final VoidCallback? onOpenCashflow;
  final VoidCallback? onOpenBudgets;
  final VoidCallback? onOpenReports;
  final VoidCallback? onOpenProfitLoss;

  @override
  ConsumerState<GtmFinanceHomePage> createState() => _GtmFinanceHomePageState();
}

class _GtmFinanceHomePageState extends ConsumerState<GtmFinanceHomePage> {
  Future<void> _refresh() async {
    ref.invalidate(gtmShopProvider);
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmExpenseCountProvider);
    ref.invalidate(gtmFinancialAccountsProvider);
    ref.invalidate(gtmAllFinancialAccountsProvider);
    ref.invalidate(gtmFinancialTransactionsProvider);
    ref.invalidate(gtmRevenuesProvider);
    ref.invalidate(gtmCashflowsProvider);
    ref.invalidate(gtmActiveBudgetsProvider);
    ref.invalidate(gtmOverBudgetProvider);
    ref.invalidate(gtmBudgetSummaryProvider);
    ref.invalidate(gtmGeneratedFinancialReportsProvider);
    ref.invalidate(gtmFinancialReportCountsProvider);
    ref.invalidate(gtmFinanceInsightsProvider);
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(gtmShopProvider);
    final period = ref.watch(gtmFinancePeriodProvider);
    final showCompare = ref.watch(gtmFinanceCompareProvider);

    final expensesAsync = ref.watch(gtmExpensesProvider);
    final revenuesAsync = ref.watch(gtmRevenuesProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);
    final cashflowsAsync = ref.watch(gtmCashflowsProvider);
    final budgetsAsync = ref.watch(gtmActiveBudgetsProvider);
    final overBudgetsAsync = ref.watch(gtmOverBudgetProvider);
    final categoriesAsync = ref.watch(gtmExpenseCategoriesProvider);
    final insightsAsync = ref.watch(gtmFinanceInsightsProvider);

    final currency = shopAsync.value?['currency']?.toString() ?? 'USD';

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
              gs(context, 'Finance', 'Finance', 'Fedha'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(context, 'Tableau de bord financier', 'Financial dashboard', 'Dashibodi ya fedha'),
              style: const TextStyle(fontSize: 11, color: gtmSoft, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: showCompare
                ? gs(context, 'Masquer comparaison', 'Hide comparison', 'Ficha ulinganisho')
                : gs(context, 'Comparer', 'Compare', 'Linganisha'),
            onPressed: () => ref.read(gtmFinanceCompareProvider.notifier).state = !showCompare,
            icon: Icon(showCompare ? Icons.compare_arrows : Icons.compare_arrows_outlined),
          ),
          IconButton(
            tooltip: gs(context, 'Exporter', 'Export', 'Hamisha'),
            onPressed: () => _showExportSheet(context),
            icon: const Icon(Icons.download_rounded),
          ),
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
        child: expensesAsync.when(
          loading: () => const _LoadingView(),
          error: (e, _) => _ErrorView(message: e.toString(), onRetry: _refresh),
          data: (expenses) {
            return revenuesAsync.when(
              loading: () => const _LoadingView(),
              error: (e, _) => _ErrorView(message: e.toString(), onRetry: _refresh),
              data: (revenues) {
                return accountsAsync.when(
                  loading: () => const _LoadingView(),
                  error: (e, _) => _ErrorView(message: e.toString(), onRetry: _refresh),
                  data: (accounts) {
                    return categoriesAsync.when(
                      loading: () => const _LoadingView(),
                      error: (e, _) => _ErrorView(message: e.toString(), onRetry: _refresh),
                      data: (categories) {
                        final data = _computeDashboardData(
                          expenses: expenses,
                          revenues: revenues,
                          accounts: accounts,
                          cashflows: cashflowsAsync.valueOrNull ?? [],
                          budgets: budgetsAsync.valueOrNull ?? [],
                          overBudgets: overBudgetsAsync.valueOrNull ?? [],
                          categories: categories,
                          period: period,
                        );

                        return _buildContent(
                          context,
                          data,
                          currency,
                          period,
                          showCompare,
                          insightsAsync.valueOrNull ?? [],
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    _DashboardData data,
    String currency,
    GtmFinancePeriod period,
    bool showCompare,
    List<_Insight> insights,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // Hero
        _HeroCard(data: data, currency: currency),
        const SizedBox(height: 16),

        // Period selector
        _PeriodSelector(selected: period),
        const SizedBox(height: 16),

        // Insights
        if (insights.isNotEmpty) ...[
          _InsightsSection(insights: insights),
          const SizedBox(height: 16),
        ],

        // KPIs
        _KPIGrid(data: data, currency: currency, showCompare: showCompare),
        const SizedBox(height: 16),

        // Charts
        _SectionTitle(
          title: gs(context, 'Évolution', 'Evolution', 'Mabadiliko'),
          subtitle: gs(context, 'Revenus vs dépenses sur 6 mois', 'Revenue vs expenses over 6 months', 'Mapato dhidi ya matumizi kwa miezi 6'),
        ),
        const SizedBox(height: 12),
        _EvolutionChart(series: data.monthlySeries, currency: currency),
        const SizedBox(height: 16),

        // Category breakdown
        if (data.categoryBreakdown.isNotEmpty) ...[
          _SectionTitle(
            title: gs(context, 'Répartition des dépenses', 'Expense breakdown', 'Mgawanyo wa matumizi'),
            subtitle: gs(context, 'Par catégorie', 'By category', 'Kwa kategoria'),
          ),
          const SizedBox(height: 12),
          _CategoryBreakdownCard(breakdown: data.categoryBreakdown, currency: currency),
          const SizedBox(height: 16),
        ],

        // Accounts
        _SectionTitle(
          title: gs(context, 'Comptes financiers', 'Financial accounts', 'Akaunti za fedha'),
          subtitle: gs(context, 'Soldes en temps réel', 'Real-time balances', 'Salio la wakati halisi'),
          action: gs(context, 'Tout voir', 'View all', 'Angalia zote'),
          onAction: widget.onOpenAccounts,
        ),
        const SizedBox(height: 12),
        if (data.accounts.isEmpty)
          _EmptyCard(
            icon: Icons.account_balance_outlined,
            title: gs(context, 'Aucun compte', 'No accounts', 'Hakuna akaunti'),
            description: gs(context, 'Configurez vos comptes financiers', 'Set up your financial accounts', 'Sanidi akaunti zako za fedha'),
            action: gs(context, 'Configurer', 'Set up', 'Sanidi'),
            onAction: widget.onOpenAccounts,
          )
        else
          ...data.accounts.take(3).map((a) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AccountMiniCard(account: a),
              )),
        const SizedBox(height: 16),

        // Budgets
        _SectionTitle(
          title: gs(context, 'Budgets actifs', 'Active budgets', 'Bajeti zinazotumika'),
          subtitle: gs(context, 'Suivi de consommation', 'Consumption tracking', 'Ufuatiliaji wa matumizi'),
          action: gs(context, 'Tout voir', 'View all', 'Angalia zote'),
          onAction: widget.onOpenBudgets,
        ),
        const SizedBox(height: 12),
        if (data.budgets.isEmpty)
          _EmptyCard(
            icon: Icons.pie_chart_outline,
            title: gs(context, 'Aucun budget', 'No budgets', 'Hakuna bajeti'),
            description: gs(context, 'Créez des budgets pour contrôler vos dépenses', 'Create budgets to control expenses', 'Tengeneza bajeti kudhibiti matumizi'),
            action: gs(context, 'Créer', 'Create', 'Tengeneza'),
            onAction: widget.onOpenBudgets,
          )
        else
          ...data.budgets.take(3).map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _BudgetMiniCard(budget: b),
              )),
        const SizedBox(height: 16),

        // Cashflow
        _SectionTitle(
          title: gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko wa fedha'),
          subtitle: gs(context, 'Dernière situation', 'Latest position', 'Hali ya mwisho'),
          action: gs(context, 'Détails', 'Details', 'Maelezo'),
          onAction: widget.onOpenCashflow,
        ),
        const SizedBox(height: 12),
        if (data.latestCashflow != null)
          _CashflowMiniCard(cashflow: data.latestCashflow!, currency: currency)
        else
          _EmptyCard(
            icon: Icons.waterfall_chart_rounded,
            title: gs(context, 'Aucune donnée', 'No data', 'Hakuna data'),
            description: gs(context, 'Les flux apparaîtront après comptabilisation', 'Flows will appear after posting', 'Mtiririko utaonekana baada ya kuthibitisha'),
            action: gs(context, 'Voir', 'View', 'Angalia'),
            onAction: widget.onOpenCashflow,
          ),
        const SizedBox(height: 16),

        // Quick actions
        _SectionTitle(
          title: gs(context, 'Accès rapide', 'Quick access', 'Ufikiaji wa haraka'),
          subtitle: gs(context, 'Naviguez vers les modules', 'Navigate to modules', 'Nenda kwenye moduli'),
        ),
        const SizedBox(height: 12),
        _QuickActionsGrid(
          onOpenExpenses: widget.onOpenExpenses,
          onOpenRevenues: widget.onOpenRevenues,
          onOpenTransactions: widget.onOpenTransactions,
          onOpenBudgets: widget.onOpenBudgets,
          onOpenCashflow: widget.onOpenCashflow,
          onOpenReports: widget.onOpenReports,
          onOpenProfitLoss: widget.onOpenProfitLoss,
        ),
        const SizedBox(height: 16),

        // Reports
        _SectionTitle(
          title: gs(context, 'Rapports', 'Reports', 'Ripoti'),
          subtitle: gs(context, 'Analyses et exports', 'Analysis and exports', 'Uchambuzi na uhamishaji'),
          action: gs(context, 'Ouvrir', 'Open', 'Fungua'),
          onAction: widget.onOpenReports,
        ),
        const SizedBox(height: 12),
        _ReportsCard(onTap: widget.onOpenReports),
      ],
    );
  }

  _DashboardData _computeDashboardData({
    required List<GtmExpenseModel> expenses,
    required List<GtmRevenueModel> revenues,
    required List<GtmFinancialAccountModel> accounts,
    required List<GtmCashflowModel> cashflows,
    required List<GtmBudgetModel> budgets,
    required List<GtmBudgetModel> overBudgets,
    required List<GtmExpenseCategoryModel> categories,
    required GtmFinancePeriod period,
  }) {
    final range = period.range();
    final prevRange = period.previousRange();

    // Filtrer par période
    final periodExpenses = expenses.where((e) {
      final d = e.expenseDate;
      return !d.isBefore(range.start) && !d.isAfter(range.end);
    }).toList();

    final periodRevenues = revenues.where((r) {
      final d = r.revenueDate;
      return !d.isBefore(range.start) && !d.isAfter(range.end);
    }).toList();

    // Totaux
    final totalRevenue = periodRevenues.fold<double>(0, (s, r) => s + r.effectiveTotal);
    final totalExpenses = periodExpenses.fold<double>(0, (s, e) => s + e.effectiveTotal);
    final totalReceived = periodRevenues.fold<double>(0, (s, r) => s + r.receivedAmount);
    final totalPaid = periodExpenses.fold<double>(0, (s, e) => s + e.amountPaid);
    final totalBalance = accounts.where((a) => a.isActive && a.includeInCashflow)
        .fold<double>(0, (s, a) => s + a.currentBalance);

    final netResult = totalRevenue - totalExpenses;
    final cashResult = totalReceived - totalPaid;
    final margin = totalRevenue > 0 ? (netResult / totalRevenue) * 100 : 0.0;
    final collectionRate = totalRevenue > 0 ? (totalReceived / totalRevenue) * 100 : 0.0;

    // Burn rate & runway
    final days = range.end.difference(range.start).inDays + 1;
    final burnRate = days > 0 ? totalExpenses / days : 0.0;
    final runway = burnRate > 0 ? (totalBalance / burnRate).floor() : 999;

    // Comptages
    final pendingExpenses = periodExpenses.where((e) => e.isPending).length;
    final overdueExpenses = periodExpenses.where((e) => e.isOverdue).length;

    // Série mensuelle (6 derniers mois)
    final now = DateTime.now();
    final monthlySeries = <_MonthlyPoint>[];
    for (int i = 5; i >= 0; i--) {
      final monthDate = DateTime(now.year, now.month - i, 1);
      final monthStart = DateTime(monthDate.year, monthDate.month, 1);
      final monthEnd = DateTime(monthDate.year, monthDate.month + 1, 0, 23, 59, 59);

      final monthRevenues = revenues
          .where((r) => !r.revenueDate.isBefore(monthStart) && !r.revenueDate.isAfter(monthEnd))
          .fold<double>(0, (s, r) => s + r.effectiveTotal);

      final monthExpenses = expenses
          .where((e) => !e.expenseDate.isBefore(monthStart) && !e.expenseDate.isAfter(monthEnd))
          .fold<double>(0, (s, e) => s + e.effectiveTotal);

      monthlySeries.add(_MonthlyPoint(
        month: monthDate,
        revenue: monthRevenues,
        expenses: monthExpenses,
        net: monthRevenues - monthExpenses,
      ));
    }

    // Breakdown par catégorie
    final categoryMap = <String, double>{};
    for (final e in periodExpenses) {
      final catId = e.categoryId ?? 'uncategorized';
      categoryMap[catId] = (categoryMap[catId] ?? 0) + e.effectiveTotal;
    }

    final categoryBreakdown = categoryMap.entries.map((entry) {
      final cat = categories.firstWhere(
        (c) => c.id == entry.key,
        orElse: () => GtmExpenseCategoryModel(shopId: '', 
          id: entry.key,
          name: gs(context, 'Non catégorisé', 'Uncategorized', 'Haijawekwa kategoria'),
          color: '#6F7D8C',
        ),
      );
      return _CategoryBreakdown(
        name: cat.name,
        color: cat.color,
        amount: entry.value,
        percentage: totalExpenses > 0 ? (entry.value / totalExpenses) * 100 : 0,
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    // Latest cashflow
    final sortedCashflows = [...cashflows]..sort((a, b) => b.periodStart.compareTo(a.periodStart));
    final latestCashflow = sortedCashflows.isNotEmpty ? sortedCashflows.first : null;

    return _DashboardData(
      totalRevenue: totalRevenue,
      totalExpenses: totalExpenses,
      totalReceived: totalReceived,
      totalPaid: totalPaid,
      totalBalance: totalBalance,
      netResult: netResult,
      cashResult: cashResult,
      margin: margin,
      collectionRate: collectionRate,
      burnRate: burnRate,
      runway: runway,
      expenseCount: periodExpenses.length,
      revenueCount: periodRevenues.length,
      accountCount: accounts.where((a) => a.isActive).length,
      pendingExpenses: pendingExpenses,
      overdueExpenses: overdueExpenses,
      monthlySeries: monthlySeries,
      categoryBreakdown: categoryBreakdown.take(5).toList(),
      accounts: accounts.where((a) => a.isActive).toList(),
      budgets: budgets.where((b) => b.isActive).toList(),
      overBudgets: overBudgets,
      latestCashflow: latestCashflow,
    );
  }

  void _showExportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                gs(context, 'Exporter le dashboard', 'Export dashboard', 'Hamisha dashibodi'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: gtmInk),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf, color: gtmCoral),
              title: Text(gs(context, 'Rapport PDF', 'PDF report', 'Ripoti ya PDF')),
              subtitle: Text(gs(context, 'Document complet avec graphiques', 'Full document with charts', 'Hati kamili na chati')),
              onTap: () {
                Navigator.pop(ctx);
                _showSuccess(gs(context, 'Export PDF en cours...', 'PDF export in progress...', 'Uhamishaji wa PDF unaendelea...'));
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart, color: gtmMint),
              title: Text(gs(context, 'Feuille Excel', 'Excel sheet', 'Laha ya Excel')),
              subtitle: Text(gs(context, 'Données brutes pour analyse', 'Raw data for analysis', 'Data ghafi kwa uchambuzi')),
              onTap: () {
                Navigator.pop(ctx);
                _showSuccess(gs(context, 'Export Excel en cours...', 'Excel export in progress...', 'Uhamishaji wa Excel unaendelea...'));
              },
            ),
            ListTile(
              leading: const Icon(Icons.image, color: gtmIris),
              title: Text(gs(context, 'Capture d\'écran', 'Screenshot', 'Picha ya skrini')),
              subtitle: Text(gs(context, 'Image du dashboard', 'Dashboard image', 'Picha ya dashibodi')),
              onTap: () {
                Navigator.pop(ctx);
                _showSuccess(gs(context, 'Capture en cours...', 'Capturing...', 'Inapiga picha...'));
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

// =============================================================================
// HERO CARD
// =============================================================================

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.data, required this.currency});
  final _DashboardData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: data.isProfitable
              ? [const Color(0xFF0FAF8F), const Color(0xFF23C4A0)]
              : [const Color(0xFF5140A8), const Color(0xFF7966D5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: (data.isProfitable ? gtmMint : gtmIris).withOpacity(0.25),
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
                      gs(context, 'Résultat net', 'Net result', 'Matokeo halisi'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      gtmMoney(data.netResult, currency),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${data.margin.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeroMetric(
                  label: gs(context, 'Revenus', 'Revenue', 'Mapato'),
                  value: gtmMoney(data.totalRevenue, currency),
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroMetric(
                  label: gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
                  value: gtmMoney(data.totalExpenses, currency),
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroMetric(
                  label: gs(context, 'Trésorerie', 'Cash', 'Fedha'),
                  value: gtmMoney(data.totalBalance, currency),
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white70, size: 16),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 9.5),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// PERIOD SELECTOR
// =============================================================================

class _PeriodSelector extends ConsumerWidget {
  const _PeriodSelector({required this.selected});
  final GtmFinancePeriod selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: GtmFinancePeriod.values.map((period) {
          final isSelected = period == selected;
          return Expanded(
            child: InkWell(
              onTap: () => ref.read(gtmFinancePeriodProvider.notifier).state = period,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? gtmIris : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  period.shortLabel(context),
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
}

// =============================================================================
// INSIGHTS SECTION
// =============================================================================

class _InsightsSection extends StatelessWidget {
  const _InsightsSection({required this.insights});
  final List<_Insight> insights;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.auto_awesome, color: gtmIris, size: 18),
            const SizedBox(width: 8),
            Text(
              gs(context, 'Insights intelligents', 'Smart insights', 'Maarifa ya akili'),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...insights.map((insight) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _InsightCard(insight: insight),
            )),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});
  final _Insight insight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: insight.color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: insight.color.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(insight.icon, color: insight.color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: TextStyle(
                    color: insight.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  insight.message,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                if (insight.action != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    insight.action!,
                    style: TextStyle(
                      color: insight.color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KPI GRID
// =============================================================================

class _KPIGrid extends StatelessWidget {
  const _KPIGrid({required this.data, required this.currency, required this.showCompare});
  final _DashboardData data;
  final String currency;
  final bool showCompare;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.5,
      children: [
        _KPICard(
          label: gs(context, 'Taux de recouvrement', 'Collection rate', 'Kiwango cha ukusanyaji'),
          value: '${data.collectionRate.toStringAsFixed(0)}%',
          icon: Icons.payments_outlined,
          color: data.collectionRate >= 80 ? gtmMint : data.collectionRate >= 50 ? gtmAmber : gtmCoral,
          subtitle: gs(context, 'Revenus encaissés', 'Revenue collected', 'Mapato yaliyokusanywa'),
        ),
        _KPICard(
          label: gs(context, 'Burn rate', 'Burn rate', 'Kiwango cha kuchoma'),
          value: '${gtmMoney(data.burnRate, currency)}/j',
          icon: Icons.local_fire_department_outlined,
          color: gtmCoral,
          subtitle: gs(context, 'Dépenses moyennes/jour', 'Avg expenses/day', 'Wastani wa matumizi/siku'),
        ),
        _KPICard(
          label: gs(context, 'Runway', 'Runway', 'Njia ya kukimbia'),
          value: data.runway >= 999 ? '∞' : '${data.runway}j',
          icon: Icons.flight_takeoff_rounded,
          color: data.runway >= 90 ? gtmMint : data.runway >= 30 ? gtmAmber : gtmCoral,
          subtitle: gs(context, 'Jours de trésorerie', 'Days of cash', 'Siku za fedha'),
        ),
        _KPICard(
          label: gs(context, 'Marge nette', 'Net margin', 'Faida halisi'),
          value: '${data.margin.toStringAsFixed(1)}%',
          icon: Icons.pie_chart_outline,
          color: data.isProfitable ? gtmMint : gtmCoral,
          subtitle: gs(context, 'Rentabilité', 'Profitability', 'Faida'),
        ),
      ],
    );
  }
}

class _KPICard extends StatelessWidget {
  const _KPICard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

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
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const Spacer(),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: const TextStyle(color: gtmSoft, fontSize: 9.5),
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

// =============================================================================
// EVOLUTION CHART
// =============================================================================

class _EvolutionChart extends StatelessWidget {
  const _EvolutionChart({required this.series, required this.currency});
  final List<_MonthlyPoint> series;
  final String currency;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) return const SizedBox.shrink();

    final maxY = series.fold<double>(0, (max, p) {
      return math.max(max, math.max(p.revenue, p.expenses));
    }) * 1.2;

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
          Row(
            children: [
              _LegendDot(color: gtmMint, label: gs(context, 'Revenus', 'Revenue', 'Mapato')),
              const SizedBox(width: 16),
              _LegendDot(color: gtmCoral, label: gs(context, 'Dépenses', 'Expenses', 'Matumizi')),
              const SizedBox(width: 16),
              _LegendDot(color: gtmIris, label: gs(context, 'Net', 'Net', 'Halisi')),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 4,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: gtmLine,
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          _formatCompact(value),
                          style: const TextStyle(color: gtmSoft, fontSize: 9),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= series.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            series[index].label,
                            style: const TextStyle(color: gtmSoft, fontSize: 9),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (series.length - 1).toDouble(),
                minY: 0,
                maxY: maxY,
                lineBarsData: [
                  // Revenue line
                  LineChartBarData(
                    spots: series.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.revenue)).toList(),
                    isCurved: true,
                    color: gtmMint,
                    barWidth: 2.5,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: gtmMint.withOpacity(0.1),
                    ),
                  ),
                  // Expenses line
                  LineChartBarData(
                    spots: series.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.expenses)).toList(),
                    isCurved: true,
                    color: gtmCoral,
                    barWidth: 2.5,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: gtmCoral.withOpacity(0.1),
                    ),
                  ),
                  // Net line
                  LineChartBarData(
                    spots: series.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.net)).toList(),
                    isCurved: true,
                    color: gtmIris,
                    barWidth: 2,
                    dashArray: [5, 5],
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatCompact(double value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(0)}K';
    return value.toStringAsFixed(0);
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: gtmSoft, fontSize: 10, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// =============================================================================
// CATEGORY BREAKDOWN
// =============================================================================

class _CategoryBreakdownCard extends StatelessWidget {
  const _CategoryBreakdownCard({required this.breakdown, required this.currency});
  final List<_CategoryBreakdown> breakdown;
  final String currency;

  @override
  Widget build(BuildContext context) {
    if (breakdown.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 180,
            child: PieChart(
              PieChartData(
                sections: breakdown.map((cat) {
                  final color = Color(int.parse(cat.color.replaceFirst('#', '0xFF')));
                  return PieChartSectionData(
                    value: cat.amount,
                    color: color,
                    radius: 50,
                    title: '${cat.percentage.toStringAsFixed(0)}%',
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  );
                }).toList(),
                sectionsSpace: 2,
                centerSpaceRadius: 35,
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...breakdown.map((cat) {
            final color = Color(int.parse(cat.color.replaceFirst('#', '0xFF')));
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cat.name,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: gtmInk),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    gtmMoney(cat.amount, currency),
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

// =============================================================================
// MINI CARDS
// =============================================================================

class _AccountMiniCard extends StatelessWidget {
  const _AccountMiniCard({required this.account});
  final GtmFinancialAccountModel account;

  @override
  Widget build(BuildContext context) {
    final color = account.accountType == 'cash'
        ? gtmMint
        : account.accountType == 'bank'
            ? gtmIris
            : account.accountType == 'mobile_money'
                ? gtmAmber
                : gtmSoft;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              account.accountType == 'cash'
                  ? Icons.payments_outlined
                  : account.accountType == 'bank'
                      ? Icons.account_balance_outlined
                      : account.accountType == 'mobile_money'
                          ? Icons.phone_android_outlined
                          : Icons.account_balance_wallet_outlined,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: gtmInk),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  account.currency,
                  style: const TextStyle(fontSize: 10, color: gtmSoft),
                ),
              ],
            ),
          ),
          Text(
            gtmMoney(account.currentBalance, account.currency),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: account.hasNegativeBalance ? gtmCoral : gtmInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetMiniCard extends StatelessWidget {
  const _BudgetMiniCard({required this.budget});
  final GtmBudgetModel budget;

  @override
  Widget build(BuildContext context) {
    final progress = budget.spentPercentage;
    final color = progress >= 100 ? gtmCoral : progress >= 80 ? gtmAmber : gtmMint;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  budget.name,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: gtmInk),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${progress.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (progress / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: gtmBg,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                gtmMoney(budget.spentAmount, budget.currency),
                style: const TextStyle(fontSize: 10, color: gtmSoft),
              ),
              Text(
                gtmMoney(budget.budgetAmount, budget.currency),
                style: const TextStyle(fontSize: 10, color: gtmSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CashflowMiniCard extends StatelessWidget {
  const _CashflowMiniCard({required this.cashflow, required this.currency});
  final GtmCashflowModel cashflow;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final net = cashflow.netCashflow;
    final isPositive = net >= 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (isPositive ? gtmMint : gtmCoral).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isPositive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                  color: isPositive ? gtmMint : gtmCoral,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Flux net', 'Net flow', 'Mtiririko halisi'),
                      style: const TextStyle(fontSize: 11, color: gtmSoft),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      gtmMoney(net, currency),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: isPositive ? gtmMint : gtmCoral,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _CashflowMetric(
                  label: gs(context, 'Entrées', 'Inflows', 'Mapato'),
                  value: gtmMoney(cashflow.actualInflows, currency),
                  color: gtmMint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CashflowMetric(
                  label: gs(context, 'Sorties', 'Outflows', 'Matumizi'),
                  value: gtmMoney(cashflow.actualOutflows, currency),
                  color: gtmCoral,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CashflowMetric extends StatelessWidget {
  const _CashflowMetric({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 9.5, color: color, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// QUICK ACTIONS
// =============================================================================

class _QuickActionsGrid extends StatelessWidget {
  const _QuickActionsGrid({
    this.onOpenExpenses,
    this.onOpenRevenues,
    this.onOpenTransactions,
    this.onOpenBudgets,
    this.onOpenCashflow,
    this.onOpenReports,
    this.onOpenProfitLoss,
  });

  final VoidCallback? onOpenExpenses;
  final VoidCallback? onOpenRevenues;
  final VoidCallback? onOpenTransactions;
  final VoidCallback? onOpenBudgets;
  final VoidCallback? onOpenCashflow;
  final VoidCallback? onOpenReports;
  final VoidCallback? onOpenProfitLoss;

  @override
  Widget build(BuildContext context) {
    final actions = [
      _QuickAction(gs(context, 'Dépenses', 'Expenses', 'Matumizi'), Icons.receipt_long_rounded, gtmCoral, onOpenExpenses),
      _QuickAction(gs(context, 'Revenus', 'Revenue', 'Mapato'), Icons.trending_up_rounded, gtmMint, onOpenRevenues),
      _QuickAction(gs(context, 'Transactions', 'Transactions', 'Miamala'), Icons.swap_horiz_rounded, gtmIris, onOpenTransactions),
      _QuickAction(gs(context, 'Budgets', 'Budgets', 'Bajeti'), Icons.pie_chart_outline, gtmAmber, onOpenBudgets),
      _QuickAction(gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko'), Icons.waterfall_chart_rounded, gtmIris, onOpenCashflow),
      _QuickAction(gs(context, 'Résultat', 'P&L', 'Faida'), Icons.insights_rounded, gtmMint, onOpenProfitLoss),
      _QuickAction(gs(context, 'Rapports', 'Reports', 'Ripoti'), Icons.analytics_outlined, gtmIris, onOpenReports),
      _QuickAction(gs(context, 'Comptes', 'Accounts', 'Akaunti'), Icons.account_balance_outlined, gtmSoft, onOpenExpenses),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.95,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: action.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gtmLine),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: action.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(action.icon, color: action.color, size: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    action.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: gtmInk),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuickAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _QuickAction(this.label, this.icon, this.color, this.onTap);
}

// =============================================================================
// REPORTS CARD
// =============================================================================

class _ReportsCard extends StatelessWidget {
  const _ReportsCard({this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gtmLine),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: gtmIris.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.description_outlined, color: gtmIris, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gs(context, 'Centre de rapports', 'Reports centre', 'Kituo cha ripoti'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    gs(context, 'Analyses, exports et documents', 'Analysis, exports and documents', 'Uchambuzi, uhamishaji na hati'),
                    style: const TextStyle(fontSize: 10.5, color: gtmSoft),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: gtmSoft, size: 14),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SECTION TITLE
// =============================================================================

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.action,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? action;
  final VoidCallback? onAction;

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
                title,
                style: const TextStyle(color: gtmInk, fontSize: 14, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: gtmSoft, fontSize: 10.5, height: 1.4),
              ),
            ],
          ),
        ),
        if (action != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: gtmIris,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(action!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          ),
      ],
    );
  }
}

// =============================================================================
// EMPTY / ERROR / LOADING
// =============================================================================

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: gtmSoft, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: gtmInk)),
                const SizedBox(height: 3),
                Text(description, style: const TextStyle(fontSize: 10.5, color: gtmSoft, height: 1.4)),
                if (action != null && onAction != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: gtmIris,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(action!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          height: 140,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: gtmLine),
          ),
          child: const Center(child: CircularProgressIndicator(color: gtmIris)),
        ),
        const SizedBox(height: 16),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gtmLine),
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: List.generate(4, (index) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: gtmLine),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: gtmCoral),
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
      ),
    );
  }
}
