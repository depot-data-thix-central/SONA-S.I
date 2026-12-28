// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_home_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_cashflow_model.dart';
import '../models/gtm_budget_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';
import '../providers/gtm_budget_providers.dart';
import '../providers/gtm_financial_report_providers.dart';
import '../widgets/gtm_finance_summary_cards.dart';
import '../widgets/gtm_finance_chart.dart';
import '../widgets/gtm_account_balance_card.dart';
import '../widgets/gtm_budget_progress_card.dart';
import '../widgets/gtm_financial_alert_card.dart';

/// Période d'analyse sélectionnable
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
        return gs(context, 'Tous les temps', 'All time', 'Wakati wote');
    }
  }

  ({DateTime? start, DateTime? end}) range() {
    final now = DateTime.now();
    switch (this) {
      case GtmFinancePeriod.thisMonth:
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month + 1, 1)
            .subtract(const Duration(seconds: 1));
        return (start: start, end: end);
      case GtmFinancePeriod.lastMonth:
        final start = DateTime(now.year, now.month - 1, 1);
        final end = DateTime(now.year, now.month, 1)
            .subtract(const Duration(seconds: 1));
        return (start: start, end: end);
      case GtmFinancePeriod.thisQuarter:
        final qMonth = ((now.month - 1) ~/ 3) * 3 + 1;
        final start = DateTime(now.year, qMonth, 1);
        final end = DateTime(now.year, qMonth + 3, 1)
            .subtract(const Duration(seconds: 1));
        return (start: start, end: end);
      case GtmFinancePeriod.thisYear:
        final start = DateTime(now.year, 1, 1);
        final end = DateTime(now.year + 1, 1, 1)
            .subtract(const Duration(seconds: 1));
        return (start: start, end: end);
      case GtmFinancePeriod.allTime:
        return (start: null, end: null);
    }
  }
}

final gtmFinancePeriodProvider =
    StateProvider<GtmFinancePeriod>((ref) => GtmFinancePeriod.thisMonth);

class GtmFinanceHomePage extends ConsumerWidget {
  const GtmFinanceHomePage({
    super.key,
    this.onOpenExpenses,
    this.onOpenAccounts,
    this.onOpenTransactions,
    this.onOpenRevenues,
    this.onOpenCashflow,
    this.onOpenBudgets,
    this.onOpenReports,
  });

  final VoidCallback? onOpenExpenses;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenTransactions;
  final VoidCallback? onOpenRevenues;
  final VoidCallback? onOpenCashflow;
  final VoidCallback? onOpenBudgets;
  final VoidCallback? onOpenReports;

  Future<void> _refresh(WidgetRef ref) async {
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopAsync = ref.watch(gtmShopProvider);
    final selectedPeriod = ref.watch(gtmFinancePeriodProvider);
    final periodRange = selectedPeriod.range();

    final expensesAsync = ref.watch(gtmExpensesProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);
    final revenuesAsync = ref.watch(gtmRevenuesProvider);
    final cashflowsAsync = ref.watch(gtmCashflowsProvider);
    final budgetsAsync = ref.watch(gtmActiveBudgetsProvider);
    final overBudgetsAsync = ref.watch(gtmOverBudgetProvider);

    final currency = shopAsync.value?['currency']?.toString() ?? 'USD';

    // Filtrer par période sélectionnée
    final allExpenses = expensesAsync.value ?? <GtmExpenseModel>[];
    final allRevenues = revenuesAsync.value ?? <GtmRevenueModel>[];

    final expenses = _filterByPeriod(
      allExpenses,
      (e) => e.expenseDate,
      periodRange,
    );
    final revenues = _filterByPeriod(
      allRevenues,
      (r) => r.revenueDate,
      periodRange,
    );

    final accounts = accountsAsync.value ?? <GtmFinancialAccountModel>[];
    final cashflows = cashflowsAsync.value ?? <GtmCashflowModel>[];
    final budgets = budgetsAsync.value ?? <GtmBudgetModel>[];
    final overBudgets = overBudgetsAsync.value ?? <GtmBudgetModel>[];

    // Calculs financiers utilisant les bons champs des modèles
    final totalExpenses = expenses.fold<double>(
      0,
      (sum, item) => sum + item.effectiveTotal,
    );
    final totalRevenue = revenues.fold<double>(
      0,
      (sum, item) => sum + item.effectiveTotal,
    );
    final totalReceived = revenues.fold<double>(
      0,
      (sum, item) => sum + item.receivedAmount,
    );
    final totalPaid = expenses.fold<double>(
      0,
      (sum, item) => sum + item.amountPaid,
    );
    final totalBalance = accounts
        .where((account) => account.isActive && account.includeInCashflow)
        .fold<double>(
          0,
          (sum, account) => sum + account.currentBalance,
        );

    final netResult = totalRevenue - totalExpenses;
    final cashResult = totalReceived - totalPaid;

    final latestCashflow = cashflows.isNotEmpty ? cashflows.first : null;

    // Comptages par statut
    final pendingExpenses = expenses.where((e) => e.isPending).length;
    final overdueExpenses = expenses.where((e) => e.isOverdue).length;
    final approvedUnpaid = expenses
        .where((e) => e.isApproved && !e.isPaid)
        .length;

    final hasLoading = expensesAsync.isLoading ||
        accountsAsync.isLoading ||
        revenuesAsync.isLoading ||
        cashflowsAsync.isLoading ||
        budgetsAsync.isLoading;

    final hasError = expensesAsync.hasError ||
        accountsAsync.hasError ||
        revenuesAsync.hasError ||
        cashflowsAsync.hasError ||
        budgetsAsync.hasError;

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
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: gtmInk,
              ),
            ),
            Text(
              gs(
                context,
                'Vue financière de votre entreprise',
                'Your business financial overview',
                'Muhtasari wa fedha za biashara yako',
              ),
              style: TextStyle(
                fontSize: 11,
                color: gtmSoft,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: () => _refresh(ref),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: () => _refresh(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            _buildWelcomeCard(context),

            const SizedBox(height: 18),

            _buildPeriodSelector(context, ref),

            const SizedBox(height: 18),

            _buildSectionTitle(
              context,
              gs(context, 'Vue d'ensemble', 'Overview', 'Muhtasari'),
              gs(
                context,
                'Les principaux indicateurs financiers',
                'Your key financial indicators',
                'Viashiria muhimu vya fedha',
              ),
            ),

            const SizedBox(height: 12),

            if (hasLoading && expenses.isEmpty && accounts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: CircularProgressIndicator(color: gtmIris),
                ),
              )
            else
              GtmFinanceSummaryCards(
                cards: [
                  GtmFinanceSummaryCard(
                    title: gs(context, 'Revenus', 'Revenue', 'Mapato'),
                    value: gtmMoney(totalRevenue, currency),
                    subtitle: gs(
                      context,
                      '${revenues.length} enregistrement(s)',
                      '${revenues.length} record(s)',
                      'Rekodi ${revenues.length}',
                    ),
                    icon: Icons.trending_up_rounded,
                    color: gtmMint,
                  ),
                  GtmFinanceSummaryCard(
                    title: gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
                    value: gtmMoney(totalExpenses, currency),
                    subtitle: gs(
                      context,
                      '${expenses.length} dépense(s)',
                      '${expenses.length} expense(s)',
                      'Matumizi ${expenses.length}',
                    ),
                    icon: Icons.trending_down_rounded,
                    color: gtmCoral,
                  ),
                  GtmFinanceSummaryCard(
                    title: gs(context, 'Trésorerie', 'Cash balance', 'Salio'),
                    value: gtmMoney(totalBalance, currency),
                    subtitle: gs(
                      context,
                      '${accounts.where((a) => a.isActive).length} compte(s) actif(s)',
                      '${accounts.where((a) => a.isActive).length} active account(s)',
                      'Akaunti ${accounts.where((a) => a.isActive).length} zinazotumika',
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                    color: gtmIris,
                  ),
                  GtmFinanceSummaryCard(
                    title: gs(context, 'Résultat net', 'Net result', 'Matokeo'),
                    value: gtmMoney(netResult, currency),
                    subtitle: netResult >= 0
                        ? gs(context, 'Bénéfice', 'Profit', 'Faida')
                        : gs(context, 'Perte', 'Loss', 'Hasara'),
                    icon: Icons.insights_rounded,
                    color: netResult >= 0 ? gtmMint : gtmCoral,
                  ),
                ],
              ),

            if (hasError) ...[
              const SizedBox(height: 12),
              _buildErrorCard(context),
            ],

            const SizedBox(height: 24),

            _buildSectionTitle(
              context,
              gs(context, 'Analyse financière', 'Financial analysis', 'Uchambuzi wa fedha'),
              gs(
                context,
                'Lecture rapide de votre activité',
                'A quick look at your activity',
                'Muhtasari wa shughuli zako',
              ),
            ),

            const SizedBox(height: 12),

            _buildProfitCard(
              context,
              revenue: totalRevenue,
              expenses: totalExpenses,
              result: netResult,
              cashResult: cashResult,
              currency: currency,
            ),

            const SizedBox(height: 24),

            _buildSectionTitle(
              context,
              gs(context, 'Alertes financières', 'Financial alerts', 'Tahadhari za fedha'),
              gs(
                context,
                'Les éléments qui nécessitent votre attention',
                'Items that need your attention',
                'Mambo yanayohitaji uangalizi',
              ),
            ),

            const SizedBox(height: 12),

            if (overdueExpenses > 0)
              GtmFinancialAlertCard(
                title: gs(
                  context,
                  '$overdueExpenses dépense(s) en retard',
                  '$overdueExpenses overdue expense(s)',
                  'Matumizi $overdueExpenses yamechelewa',
                ),
                description: gs(
                  context,
                  'Des factures fournisseurs ont dépassé leur date d\'échéance.',
                  'Supplier invoices have passed their due date.',
                  'Ankara za wauzaji zimepita tarehe ya mwisho.',
                ),
                level: GtmFinancialAlertLevel.critical,
                icon: Icons.warning_amber_rounded,
                actionLabel: gs(
                  context,
                  'Voir les dépenses',
                  'View expenses',
                  'Angalia matumizi',
                ),
                onAction: onOpenExpenses,
              ),

            if (overBudgets.isNotEmpty) ...[
              if (overdueExpenses > 0) const SizedBox(height: 12),
              GtmFinancialAlertCard(
                title: gs(
                  context,
                  'Budget dépassé',
                  'Budget exceeded',
                  'Bajeti imezidi',
                ),
                description: gs(
                  context,
                  '${overBudgets.length} budget(s) dépassent leur limite prévue.',
                  '${overBudgets.length} budget(s) are over their planned limit.',
                  'Bajeti ${overBudgets.length} zimezidi kiwango.',
                ),
                level: GtmFinancialAlertLevel.critical,
                icon: Icons.account_balance_wallet_outlined,
                actionLabel: gs(
                  context,
                  'Voir les budgets',
                  'View budgets',
                  'Angalia bajeti',
                ),
                onAction: onOpenBudgets,
              ),
            ],

            if (pendingExpenses > 0) ...[
              const SizedBox(height: 12),
              GtmFinancialAlertCard(
                title: gs(
                  context,
                  '$pendingExpenses dépense(s) en attente',
                  '$pendingExpenses pending expense(s)',
                  'Matumizi $pendingExpenses yanasubiri',
                ),
                description: gs(
                  context,
                  'Des dépenses attendent votre approbation.',
                  'Some expenses are waiting for your approval.',
                  'Matumizi mengine yanasubiri idhini yako.',
                ),
                level: GtmFinancialAlertLevel.warning,
                icon: Icons.pending_actions_rounded,
                actionLabel: gs(
                  context,
                  'Approuver',
                  'Approve',
                  'Idhinisha',
                ),
                onAction: onOpenExpenses,
              ),
            ],

            if (accounts.any((account) => account.hasNegativeBalance)) ...[
              const SizedBox(height: 12),
              GtmFinancialAlertCard(
                title: gs(
                  context,
                  'Solde négatif détecté',
                  'Negative balance detected',
                  'Salio hasi limegunduliwa',
                ),
                description: gs(
                  context,
                  'Au moins un compte financier présente un solde négatif.',
                  'At least one financial account has a negative balance.',
                  'Angalau akaunti moja ina salio hasi.',
                ),
                level: GtmFinancialAlertLevel.warning,
                icon: Icons.warning_amber_rounded,
                actionLabel: gs(
                  context,
                  'Voir les comptes',
                  'View accounts',
                  'Angalia akaunti',
                ),
                onAction: onOpenAccounts,
              ),
            ],

            if (overdueExpenses == 0 &&
                overBudgets.isEmpty &&
                pendingExpenses == 0 &&
                !accounts.any((a) => a.hasNegativeBalance)) ...[
              GtmFinancialAlertCard(
                title: gs(
                  context,
                  'Tout est en ordre',
                  'Everything is in order',
                  'Kila kitu ni sawa',
                ),
                description: gs(
                  context,
                  'Aucune alerte financière pour cette période.',
                  'No financial alerts for this period.',
                  'Hakuna tahadhari za fedha kwa kipindi hiki.',
                ),
                level: GtmFinancialAlertLevel.success,
              ),
            ],

            const SizedBox(height: 24),

            _buildSectionTitle(
              context,
              gs(context, 'Comptes financiers', 'Financial accounts', 'Akaunti za fedha'),
              gs(
                context,
                'Caisse, banque et mobile money',
                'Cash, bank and mobile money',
                'Fedha taslimu, benki na simu',
              ),
              actionLabel: gs(context, 'Tout voir', 'View all', 'Angalia zote'),
              onAction: onOpenAccounts,
            ),

            const SizedBox(height: 12),

            if (accountsAsync.isLoading && accounts.isEmpty)
              _buildLoadingCard(context)
            else if (accounts.isEmpty)
              _buildEmptyCard(
                context,
                icon: Icons.account_balance_outlined,
                title: gs(
                  context,
                  'Aucun compte financier',
                  'No financial accounts',
                  'Hakuna akaunti za fedha',
                ),
                description: gs(
                  context,
                  'Ajoutez votre caisse, votre banque ou votre compte mobile money.',
                  'Add your cash, bank or mobile money account.',
                  'Ongeza akaunti yako ya fedha, benki au simu.',
                ),
                actionLabel: gs(
                  context,
                  'Configurer les comptes',
                  'Set up accounts',
                  'Sanidi akaunti',
                ),
                onAction: onOpenAccounts,
              )
            else
              ...accounts.take(3).map(
                    (account) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GtmAccountBalanceCard(
                        account: account,
                      ),
                    ),
                  ),

            const SizedBox(height: 18),

            _buildSectionTitle(
              context,
              gs(context, 'Budgets actifs', 'Active budgets', 'Bajeti zinazoendelea'),
              gs(
                context,
                'Suivi des dépenses par rapport aux limites',
                'Track spending against budget limits',
                'Fuatilia matumizi dhidi ya bajeti',
              ),
              actionLabel: gs(context, 'Tout voir', 'View all', 'Angalia zote'),
              onAction: onOpenBudgets,
            ),

            const SizedBox(height: 12),

            if (budgetsAsync.isLoading && budgets.isEmpty)
              _buildLoadingCard(context)
            else if (budgets.isEmpty)
              _buildEmptyCard(
                context,
                icon: Icons.pie_chart_outline_rounded,
                title: gs(
                  context,
                  'Aucun budget actif',
                  'No active budgets',
                  'Hakuna bajeti inayotumika',
                ),
                description: gs(
                  context,
                  'Créez un budget pour mieux contrôler vos dépenses.',
                  'Create a budget to better control your expenses.',
                  'Tengeneza bajeti ili kudhibiti matumizi.',
                ),
                actionLabel: gs(
                  context,
                  'Créer un budget',
                  'Create a budget',
                  'Tengeneza bajeti',
                ),
                onAction: onOpenBudgets,
              )
            else
              ...budgets.take(3).map(
                    (budget) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GtmBudgetProgressCard(
                        budget: budget,
                      ),
                    ),
                  ),

            const SizedBox(height: 18),

            _buildSectionTitle(
              context,
              gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko wa fedha'),
              gs(
                context,
                'Dernière situation enregistrée',
                'Latest recorded position',
                'Hali ya mwisho iliyorekodiwa',
              ),
              actionLabel: gs(context, 'Détails', 'Details', 'Maelezo'),
              onAction: onOpenCashflow,
            ),

            const SizedBox(height: 12),

            if (cashflowsAsync.isLoading && latestCashflow == null)
              _buildLoadingCard(context)
            else if (latestCashflow == null)
              _buildEmptyCard(
                context,
                icon: Icons.waterfall_chart_rounded,
                title: gs(
                  context,
                  'Aucune donnée de trésorerie',
                  'No cash flow data',
                  'Hakuna taarifa za mtiririko wa fedha',
                ),
                description: gs(
                  context,
                  'Les données apparaîtront après le calcul de vos flux financiers.',
                  'Data will appear after your financial flows are calculated.',
                  'Taarifa zitaonekana baada ya kukokotoa mtiririko wa fedha.',
                ),
                actionLabel: gs(
                  context,
                  'Voir la trésorerie',
                  'View cash flow',
                  'Angalia mtiririko',
                ),
                onAction: onOpenCashflow,
              )
            else
              _buildCashflowCard(
                context,
                cashflow: latestCashflow,
                currency: currency,
              ),

            const SizedBox(height: 24),

            _buildSectionTitle(
              context,
              gs(context, 'Accès rapide', 'Quick access', 'Ufikiaji wa haraka'),
              gs(
                context,
                'Gérez chaque partie de vos finances',
                'Manage every part of your finances',
                'Dhibiti kila sehemu ya fedha zako',
              ),
            ),

            const SizedBox(height: 12),

            _buildQuickActions(context),

            const SizedBox(height: 24),

            _buildSectionTitle(
              context,
              gs(context, 'Rapports financiers', 'Financial reports', 'Ripoti za fedha'),
              gs(
                context,
                'Consultez vos analyses et documents',
                'Review your analyses and documents',
                'Angalia uchambuzi na nyaraka zako',
              ),
              actionLabel: gs(context, 'Ouvrir', 'Open', 'Fungua'),
              onAction: onOpenReports,
            ),

            const SizedBox(height: 12),

            _buildReportsCard(context),
          ],
        ),
      ),
    );
  }

  /// Filtre les éléments par période selon leur date
  List<T> _filterByPeriod<T>(
    List<T> items,
    DateTime Function(T) dateGetter,
    ({DateTime? start, DateTime? end}) range,
  ) {
    if (range.start == null && range.end == null) return items;
    return items.where((item) {
      final date = dateGetter(item);
      if (range.start != null && date.isBefore(range.start!)) return false;
      if (range.end != null && date.isAfter(range.end!)) return false;
      return true;
    }).toList();
  }

  Widget _buildPeriodSelector(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(gtmFinancePeriodProvider);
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
              onTap: () =>
                  ref.read(gtmFinancePeriodProvider.notifier).state = period,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? gtmIris : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  period.label(context),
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

  Widget _buildWelcomeCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5140A8), Color(0xFF7966D5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gtmIris.withOpacity(0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gs(
                    context,
                    'Contrôlez vos finances.',
                    'Take control of your finances.',
                    'Dhibiti fedha zako.',
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  gs(
                    context,
                    'Suivez vos revenus, dépenses, comptes et budgets depuis un seul espace.',
                    'Track revenue, expenses, accounts and budgets in one place.',
                    'Fuatilia mapato, matumizi, akaunti na bajeti sehemu moja.',
                  ),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.82),
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.account_balance_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    BuildContext context,
    String title,
    String subtitle, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: gtmSoft,
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: gtmIris,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProfitCard(
    BuildContext context, {
    required double revenue,
    required double expenses,
    required double result,
    required double cashResult,
    required String currency,
  }) {
    final margin = revenue > 0 ? (result / revenue) * 100 : 0.0;
    final positive = result >= 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                color: gtmIris,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gs(
                    context,
                    'Performance financière',
                    'Financial performance',
                    'Utendaji wa fedha',
                  ),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Revenus', 'Revenue', 'Mapato'),
                  gtmMoney(revenue, currency),
                  gtmMint,
                ),
              ),
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
                  gtmMoney(expenses, currency),
                  gtmCoral,
                ),
              ),
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Résultat', 'Result', 'Matokeo'),
                  gtmMoney(result, currency),
                  positive ? gtmMint : gtmCoral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: gtmLine, height: 1),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: Text(
                  gs(context, 'Marge nette', 'Net margin', 'Faida halisi'),
                  style: TextStyle(
                    color: gtmSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${margin.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: positive ? gtmMint : gtmCoral,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: revenue > 0
                  ? (result.abs() / revenue).clamp(0.0, 1.0)
                  : 0,
              minHeight: 7,
              backgroundColor: gtmBg,
              valueColor: AlwaysStoppedAnimation<Color>(
                positive ? gtmMint : gtmCoral,
              ),
            ),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 16,
                  color: cashResult >= 0 ? gtmMint : gtmCoral,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    gs(
                      context,
                      'Flux de trésorerie réel',
                      'Actual cash flow',
                      'Mtiririko halisi wa fedha',
                    ),
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 11,
                    ),
                  ),
                ),
                Text(
                  gtmMoney(cashResult, currency),
                  style: TextStyle(
                    color: cashResult >= 0 ? gtmMint : gtmCoral,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text(
            gs(
              context,
              'Le résultat net comptabilise toutes les écritures. Le flux de trésorerie ne reflète que les encaissements et décaissements effectifs.',
              'Net result accounts for all entries. Cash flow reflects actual receipts and disbursements only.',
              'Matokeo halisi yanajumuisha miamala yote. Mtiririko wa fedha unaonyesha mapokeo na malipo halisi pekee.',
            ),
            style: TextStyle(
              color: gtmSoft,
              fontSize: 10,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricColumn(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: gtmSoft,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildCashflowCard(
    BuildContext context, {
    required GtmCashflowModel cashflow,
    required String currency,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  gs(
                    context,
                    'Solde de clôture',
                    'Closing balance',
                    'Salio la mwisho',
                  ),
                  style: TextStyle(
                    color: gtmSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                gtmMoney(cashflow.closingBalance, currency),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Entrées', 'Inflows', 'Mapato'),
                  gtmMoney(cashflow.actualInflows, currency),
                  gtmMint,
                ),
              ),
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Sorties', 'Outflows', 'Matumizi'),
                  gtmMoney(cashflow.actualOutflows, currency),
                  gtmCoral,
                ),
              ),
              Expanded(
                child: _metricColumn(
                  context,
                  gs(context, 'Solde initial', 'Opening balance', 'Salio la mwanzo'),
                  gtmMoney(cashflow.openingBalance, currency),
                  gtmIris,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    final actions = [
      _QuickAction(
        title: gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
        icon: Icons.receipt_long_rounded,
        color: gtmCoral,
        onTap: onOpenExpenses,
      ),
      _QuickAction(
        title: gs(context, 'Revenus', 'Revenue', 'Mapato'),
        icon: Icons.trending_up_rounded,
        color: gtmMint,
        onTap: onOpenRevenues,
      ),
      _QuickAction(
        title: gs(context, 'Transactions', 'Transactions', 'Miamala'),
        icon: Icons.swap_horiz_rounded,
        color: gtmIris,
        onTap: onOpenTransactions,
      ),
      _QuickAction(
        title: gs(context, 'Budgets', 'Budgets', 'Bajeti'),
        icon: Icons.pie_chart_outline_rounded,
        color: gtmAmber,
        onTap: onOpenBudgets,
      ),
      _QuickAction(
        title: gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko'),
        icon: Icons.waterfall_chart_rounded,
        color: gtmIris,
        onTap: onOpenCashflow,
      ),
      _QuickAction(
        title: gs(context, 'Rapports', 'Reports', 'Ripoti'),
        icon: Icons.analytics_outlined,
        color: gtmMint,
        onTap: onOpenReports,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.12,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: action.onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: gtmLine),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: action.color.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      action.icon,
                      color: action.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    action.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReportsCard(BuildContext context) {
    return InkWell(
      onTap: onOpenReports,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gtmLine),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: gtmIris.withOpacity(0.09),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.description_outlined,
                color: gtmIris,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gs(
                      context,
                      'Centre de rapports',
                      'Reports centre',
                      'Kituo cha ripoti',
                    ),
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    gs(
                      context,
                      'Résultats, trésorerie, dépenses et budgets.',
                      'Results, cash flow, expenses and budgets.',
                      'Matokeo, mtiririko, matumizi na bajeti.',
                    ),
                    style: TextStyle(
                      color: gtmSoft,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: gtmSoft,
              size: 15,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: gtmIris,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: gtmSoft, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: gtmSoft,
                    fontSize: 10.5,
                    height: 1.4,
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 7),
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: gtmIris,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      actionLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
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

  Widget _buildErrorCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: gtmCoral.withOpacity(0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmCoral.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: gtmCoral,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              gs(
                context,
                'Certaines données financières n'ont pas pu être chargées.',
                'Some financial data could not be loaded.',
                'Baadhi ya taarifa za fedha hazikuweza kupakiwa.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction({
    required this.title,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
}
