// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_cashflow_page.dart
//
// NYIKA IA — Go to Market · Finance / Cash Flow
// Page de trésorerie : flux réels, prévisionnels, historique et alertes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_cashflow_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_finance_providers.dart';

/// Période de visualisation du cash flow
enum GtmCashflowPeriod {
  daily,
  weekly,
  monthly,
  quarterly,
  yearly,
}

extension GtmCashflowPeriodX on GtmCashflowPeriod {
  String label(BuildContext context) {
    switch (this) {
      case GtmCashflowPeriod.daily:
        return gs(context, 'Jour', 'Day', 'Siku');
      case GtmCashflowPeriod.weekly:
        return gs(context, 'Semaine', 'Week', 'Wiki');
      case GtmCashflowPeriod.monthly:
        return gs(context, 'Mois', 'Month', 'Mwezi');
      case GtmCashflowPeriod.quarterly:
        return gs(context, 'Trimestre', 'Quarter', 'Robo');
      case GtmCashflowPeriod.yearly:
        return gs(context, 'Année', 'Year', 'Mwaka');
    }
  }

  String apiValue() {
    switch (this) {
      case GtmCashflowPeriod.daily:
        return 'daily';
      case GtmCashflowPeriod.weekly:
        return 'weekly';
      case GtmCashflowPeriod.monthly:
        return 'monthly';
      case GtmCashflowPeriod.quarterly:
        return 'quarterly';
      case GtmCashflowPeriod.yearly:
        return 'yearly';
    }
  }
}

final gtmCashflowPeriodProvider =
    StateProvider<GtmCashflowPeriod>((ref) => GtmCashflowPeriod.monthly);

class GtmCashflowPage extends ConsumerStatefulWidget {
  const GtmCashflowPage({
    super.key,
    this.onOpenTransactions,
    this.onOpenAccounts,
  });

  final VoidCallback? onOpenTransactions;
  final VoidCallback? onOpenAccounts;

  @override
  ConsumerState<GtmCashflowPage> createState() => _GtmCashflowPageState();
}

class _GtmCashflowPageState extends ConsumerState<GtmCashflowPage> {
  Future<void> _refresh() async {
    ref.invalidate(gtmCashflowsProvider);
    ref.invalidate(gtmFinancialAccountsProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  String _formatPeriod(GtmCashflowModel cf) {
    return '${_formatDate(cf.periodStart)} — ${_formatDate(cf.periodEnd)}';
  }

  @override
  Widget build(BuildContext context) {
    final selectedPeriod = ref.watch(gtmCashflowPeriodProvider);
    final cashflowsAsync = ref.watch(gtmCashflowsProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);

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
              gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko wa fedha'),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: gtmInk,
              ),
            ),
            Text(
              gs(
                context,
                'Suivi des flux de trésorerie',
                'Cash flow monitoring',
                'Ufuatiliaji wa mtiririko wa fedha',
              ),
              style: const TextStyle(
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
            _buildHeroCard(context),
            const SizedBox(height: 18),
            _buildPeriodSelector(context),
            const SizedBox(height: 18),
            cashflowsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: gtmIris)),
              ),
              error: (error, _) => _buildErrorCard(error.toString()),
              data: (cashflows) {
                if (cashflows.isEmpty) {
                  return _buildEmptyState();
                }

                final filtered = cashflows
                    .where((cf) => cf.periodType == selectedPeriod.apiValue())
                    .toList()
                  ..sort((a, b) => b.periodStart.compareTo(a.periodStart));

                final current = filtered.isNotEmpty ? filtered.first : null;
                final previous = filtered.length > 1 ? filtered[1] : null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (current != null) ...[
                      _buildCurrentPeriodCard(context, current, previous),
                      const SizedBox(height: 16),
                      _buildInflowsOutflowsCard(context, current),
                      const SizedBox(height: 16),
                      _buildAccountsSummary(context, accountsAsync, current),
                      const SizedBox(height: 16),
                      if (current.inflows.isNotEmpty || current.outflows.isNotEmpty)
                        _buildBreakdownCard(context, current),
                    ],
                    const SizedBox(height: 22),
                    _buildSectionTitle(
                      context,
                      gs(context, 'Historique des périodes', 'Period history', 'Historia ya vipindi'),
                      gs(
                        context,
                        'Évolution de votre trésorerie',
                        'Evolution of your cash flow',
                        'Mabadiliko ya mtiririko wako',
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      _buildNoPeriodData(context, selectedPeriod)
                    else
                      ...filtered.map(
                        (cf) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _buildHistoryCard(context, cf),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            _buildAccountingNotice(),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // HERO CARD
  // ===========================================================================

  Widget _buildHeroCard(BuildContext context) {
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
                    'Visualisez vos flux.',
                    'See your cash flows.',
                    'Ona mtiririko wako.',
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
                    'Suivez les entrées, sorties et soldes sur chaque période pour anticiper vos besoins de liquidité.',
                    'Track inflows, outflows and balances per period to anticipate liquidity needs.',
                    'Fuatilia mapato, matumizi na salio kwa kila kipindi ili kutabiri mahitaji ya fedha.',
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
              Icons.waterfall_chart_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PERIOD SELECTOR
  // ===========================================================================

  Widget _buildPeriodSelector(BuildContext context) {
    final selected = ref.watch(gtmCashflowPeriodProvider);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: GtmCashflowPeriod.values.map((period) {
          final isSelected = period == selected;
          return Expanded(
            child: InkWell(
              onTap: () =>
                  ref.read(gtmCashflowPeriodProvider.notifier).state = period,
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

  // ===========================================================================
  // CURRENT PERIOD CARD
  // ===========================================================================

  Widget _buildCurrentPeriodCard(
    BuildContext context,
    GtmCashflowModel current,
    GtmCashflowModel? previous,
  ) {
    final net = current.netCashflow;
    final isPositive = net >= 0;
    final trend = _computeTrend(current, previous);

    return Container(
      padding: const EdgeInsets.all(18),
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
              Container(
                width: 38,
                height: 38,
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
                      gs(context, 'Flux net de la période', 'Net cash flow of period', 'Mtiririko halisi wa kipindi'),
                      style: const TextStyle(color: gtmSoft, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatPeriod(current),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (trend != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: (trend >= 0 ? gtmMint : gtmCoral).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        trend >= 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                        color: trend >= 0 ? gtmMint : gtmCoral,
                        size: 13,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${trend.abs().toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: trend >= 0 ? gtmMint : gtmCoral,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            gtmMoney(net, current.currency),
            style: TextStyle(
              color: isPositive ? gtmMint : gtmCoral,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MetricBox(
                  label: gs(context, 'Ouverture', 'Opening', 'Mwanzo'),
                  value: gtmMoney(current.openingBalance, current.currency),
                  color: gtmIris,
                  icon: Icons.play_circle_outline,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricBox(
                  label: gs(context, 'Clôture', 'Closing', 'Mwisho'),
                  value: gtmMoney(current.closingBalance, current.currency),
                  color: gtmInk,
                  icon: Icons.stop_circle_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double? _computeTrend(GtmCashflowModel current, GtmCashflowModel? previous) {
    if (previous == null) return null;
    final currentNet = current.netCashflow;
    final previousNet = previous.netCashflow;
    if (previousNet == 0) return null;
    return ((currentNet - previousNet) / previousNet.abs()) * 100;
  }

  // ===========================================================================
  // INFLOWS / OUTFLOWS
  // ===========================================================================

  Widget _buildInflowsOutflowsCard(BuildContext context, GtmCashflowModel cf) {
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
            gs(context, 'Entrées et sorties', 'Inflows and outflows', 'Mapato na matumizi'),
            style: const TextStyle(
              color: gtmInk,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _FlowTile(
                  label: gs(context, 'Entrées réelles', 'Actual inflows', 'Mapato halisi'),
                  value: cf.actualInflows,
                  currency: cf.currency,
                  color: gtmMint,
                  icon: Icons.arrow_downward_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FlowTile(
                  label: gs(context, 'Sorties réelles', 'Actual outflows', 'Matumizi halisi'),
                  value: cf.actualOutflows,
                  currency: cf.currency,
                  color: gtmCoral,
                  icon: Icons.arrow_upward_rounded,
                ),
              ),
            ],
          ),
          if (cf.projectedInflows > 0 || cf.projectedOutflows > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _FlowTile(
                    label: gs(context, 'Entrées prévues', 'Projected inflows', 'Mapato yanayotarajiwa'),
                    value: cf.projectedInflows,
                    currency: cf.currency,
                    color: gtmIris.withOpacity(0.7),
                    icon: Icons.trending_up_rounded,
                    dashed: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FlowTile(
                    label: gs(context, 'Sorties prévues', 'Projected outflows', 'Matumizi yanayotarajiwa'),
                    value: cf.projectedOutflows,
                    currency: cf.currency,
                    color: gtmAmber.withOpacity(0.8),
                    icon: Icons.trending_down_rounded,
                    dashed: true,
                  ),
                ),
              ],
            ),
          ],
          if (cf.internalTransfersIn > 0 || cf.internalTransfersOut > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: gtmBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.swap_horiz_rounded, color: gtmSoft, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          gs(context, 'Transferts internes', 'Internal transfers', 'Uhamisho wa ndani'),
                          style: const TextStyle(
                            color: gtmSoft,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '↓ ${gtmMoney(cf.internalTransfersIn, cf.currency)}',
                        style: const TextStyle(
                          color: gtmInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '↑ ${gtmMoney(cf.internalTransfersOut, cf.currency)}',
                        style: const TextStyle(
                          color: gtmInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // ACCOUNTS SUMMARY
  // ===========================================================================

  Widget _buildAccountsSummary(
    BuildContext context,
    AsyncValue<List<GtmFinancialAccountModel>> accountsAsync,
    GtmCashflowModel current,
  ) {
    return accountsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (accounts) {
        final activeAccounts = accounts.where((a) => a.isActive).toList();
        if (activeAccounts.isEmpty) return const SizedBox.shrink();

        final totalBalance = activeAccounts.fold<double>(
          0,
          (sum, a) => sum + a.currentBalance,
        );
        final negativeCount = activeAccounts.where((a) => a.hasNegativeBalance).length;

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
                  const Icon(Icons.account_balance_wallet_outlined, color: gtmIris, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      gs(context, 'État des comptes', 'Accounts status', 'Hali ya akaunti'),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (widget.onOpenAccounts != null)
                    TextButton(
                      onPressed: widget.onOpenAccounts,
                      style: TextButton.styleFrom(
                        foregroundColor: gtmIris,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        gs(context, 'Voir', 'View', 'Angalia'),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: gs(context, 'Solde total', 'Total balance', 'Salio jumla'),
                      value: gtmMoney(totalBalance, current.currency),
                      color: totalBalance >= 0 ? gtmMint : gtmCoral,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStat(
                      label: gs(context, 'Comptes actifs', 'Active accounts', 'Akaunti zinazotumika'),
                      value: '${activeAccounts.length}',
                      color: gtmIris,
                    ),
                  ),
                  if (negativeCount > 0) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStat(
                        label: gs(context, 'Négatifs', 'Negative', 'Hasi'),
                        value: '$negativeCount',
                        color: gtmCoral,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // BREAKDOWN
  // ===========================================================================

  Widget _buildBreakdownCard(BuildContext context, GtmCashflowModel cf) {
    final allEntries = [...cf.inflows, ...cf.outflows]
      ..sort((a, b) => b.date.compareTo(a.date));

    if (allEntries.isEmpty) return const SizedBox.shrink();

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
              const Icon(Icons.list_alt_rounded, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gs(context, 'Détail des mouvements', 'Movement details', 'Maelezo ya mienendo'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${allEntries.length}',
                style: const TextStyle(
                  color: gtmSoft,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...allEntries.take(5).map((entry) => _EntryTile(entry: entry, currency: cf.currency)),
          if (allEntries.length > 5) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: widget.onOpenTransactions,
                child: Text(
                  gs(
                    context,
                    'Voir tous les mouvements (${allEntries.length})',
                    'View all movements (${allEntries.length})',
                    'Angalia mienendo yote (${allEntries.length})',
                  ),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // HISTORY CARD
  // ===========================================================================

  Widget _buildHistoryCard(BuildContext context, GtmCashflowModel cf) {
    final net = cf.netCashflow;
    final isPositive = net >= 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showPeriodDetails(context, cf),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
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
                      _formatPeriod(cf),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      gs(
                        context,
                        'Entrées ${gtmMoney(cf.actualInflows, cf.currency)} · Sorties ${gtmMoney(cf.actualOutflows, cf.currency)}',
                        'Inflows ${gtmMoney(cf.actualInflows, cf.currency)} · Outflows ${gtmMoney(cf.actualOutflows, cf.currency)}',
                        'Mapato ${gtmMoney(cf.actualInflows, cf.currency)} · Matumizi ${gtmMoney(cf.actualOutflows, cf.currency)}',
                      ),
                      style: const TextStyle(color: gtmSoft, fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    gtmMoney(net, cf.currency),
                    style: TextStyle(
                      color: isPositive ? gtmMint : gtmCoral,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 11,
                    color: gtmSoft.withOpacity(0.5),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPeriodDetails(BuildContext context, GtmCashflowModel cf) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PeriodDetailsSheet(cf: cf, formatDate: _formatDate),
    );
  }

  // ===========================================================================
  // SECTION TITLE
  // ===========================================================================

  Widget _buildSectionTitle(BuildContext context, String title, String subtitle) {
    return Column(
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
          style: const TextStyle(
            color: gtmSoft,
            fontSize: 10.5,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // EMPTY / ERROR
  // ===========================================================================

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.waterfall_chart_rounded,
              size: 34,
              color: gtmSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            gs(
              context,
              'Aucune donnée de trésorerie',
              'No cash flow data',
              'Hakuna taarifa za mtiririko wa fedha',
            ),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(
            gs(
              context,
              'Les périodes calculées apparaîtront ici dès que des transactions seront comptabilisées.',
              'Computed periods will appear here once transactions are posted.',
              'Vipindi vilivyokokotolewa vitaonekana hapa baada ya miamala kuthibitishwa.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: gtmSoft, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildNoPeriodData(BuildContext context, GtmCashflowPeriod period) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: gtmSoft, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Aucune donnée pour la période "${period.label(context)}". Essayez une autre période.',
                'No data for the "${period.label(context)}" period. Try another period.',
                'Hakuna taarifa kwa kipindi "${period.label(context)}". Jaribu kipindi kingine.',
              ),
              style: const TextStyle(color: gtmSoft, fontSize: 11, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String error) {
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
          Text(error, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: gtmSoft)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountingNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(0.05),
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
                'Les transferts entre comptes n\'affectent pas le solde global de trésorerie. Seules les entrées et sorties réelles (revenus et dépenses validés) modifient votre situation nette.',
                'Transfers between accounts do not affect the overall cash balance. Only actual inflows and outflows (posted revenue and expenses) change your net position.',
                'Uhamisho kati ya akaunti hauathiri salio la jumla. Mapato na matumizi halisi pekee ndiyo hubadilisha hali yako halisi.',
              ),
              style: const TextStyle(color: gtmSoft, fontSize: 10.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// HELPER WIDGETS
// =============================================================================

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: gtmSoft, fontSize: 10),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: gtmInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlowTile extends StatelessWidget {
  const _FlowTile({
    required this.label,
    required this.value,
    required this.currency,
    required this.color,
    required this.icon,
    this.dashed = false,
  });

  final String label;
  final double value;
  final String currency;
  final Color color;
  final IconData icon;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: dashed
            ? Border.all(color: color.withOpacity(0.3), style: BorderStyle.solid)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            gtmMoney(value, currency),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: gtmInk,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: gtmSoft, fontSize: 9.5)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.currency});

  final dynamic entry; // GtmCashflowEntry
  final String currency;

  @override
  Widget build(BuildContext context) {
    final isInflow = entry.amount > 0;
    final color = isInflow ? gtmMint : gtmCoral;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isInflow ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: color,
              size: 15,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (entry.description as String?) ?? (entry.category as String?),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _shortDate(entry.date as DateTime),
                  style: const TextStyle(color: gtmSoft, fontSize: 10),
                ),
              ],
            ),
          ),
          Text(
            '${isInflow ? '+' : '-'} ${gtmMoney((entry.amount as double).abs(), currency)}',
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  String _shortDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }
}

// =============================================================================
// PERIOD DETAILS SHEET
// =============================================================================

class _PeriodDetailsSheet extends StatelessWidget {
  const _PeriodDetailsSheet({required this.cf, required this.formatDate});

  final GtmCashflowModel cf;
  final String Function(DateTime) formatDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: gtmLine,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              gs(context, 'Détails de la période', 'Period details', 'Maelezo ya kipindi'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            const SizedBox(height: 4),
            Text(
              '${formatDate(cf.periodStart)} — ${formatDate(cf.periodEnd)}',
              style: const TextStyle(color: gtmSoft, fontSize: 12),
            ),
            const SizedBox(height: 20),
            _DetailLine(
              label: gs(context, 'Solde d\'ouverture', 'Opening balance', 'Salio la mwanzo'),
              value: gtmMoney(cf.openingBalance, cf.currency),
            ),
            _DetailLine(
              label: gs(context, 'Entrées réelles', 'Actual inflows', 'Mapato halisi'),
              value: gtmMoney(cf.actualInflows, cf.currency),
              valueColor: gtmMint,
            ),
            _DetailLine(
              label: gs(context, 'Sorties réelles', 'Actual outflows', 'Matumizi halisi'),
              value: gtmMoney(cf.actualOutflows, cf.currency),
              valueColor: gtmCoral,
            ),
            if (cf.projectedInflows > 0 || cf.projectedOutflows > 0) ...[
              const Divider(height: 24),
              Text(
                gs(context, 'Prévisions', 'Forecasts', 'Makadirio'),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              _DetailLine(
                label: gs(context, 'Entrées prévues', 'Projected inflows', 'Mapato yanayotarajiwa'),
                value: gtmMoney(cf.projectedInflows, cf.currency),
                valueColor: gtmIris,
              ),
              _DetailLine(
                label: gs(context, 'Sorties prévues', 'Projected outflows', 'Matumizi yanayotarajiwa'),
                value: gtmMoney(cf.projectedOutflows, cf.currency),
                valueColor: gtmAmber,
              ),
            ],
            if (cf.internalTransfersIn > 0 || cf.internalTransfersOut > 0) ...[
              const Divider(height: 24),
              Text(
                gs(context, 'Transferts internes', 'Internal transfers', 'Uhamisho wa ndani'),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              _DetailLine(
                label: gs(context, 'Entrants', 'In', 'Kuingia'),
                value: gtmMoney(cf.internalTransfersIn, cf.currency),
              ),
              _DetailLine(
                label: gs(context, 'Sortants', 'Out', 'Kutoka'),
                value: gtmMoney(cf.internalTransfersOut, cf.currency),
              ),
            ],
            const Divider(height: 24),
            _DetailLine(
              label: gs(context, 'Flux net réel', 'Actual net flow', 'Mtiririko halisi'),
              value: gtmMoney(cf.netCashflow, cf.currency),
              valueColor: cf.netCashflow >= 0 ? gtmMint : gtmCoral,
              bold: true,
            ),
            _DetailLine(
              label: gs(context, 'Solde de clôture', 'Closing balance', 'Salio la mwisho'),
              value: gtmMoney(cf.closingBalance, cf.currency),
              valueColor: cf.closingBalance >= 0 ? gtmMint : gtmCoral,
              bold: true,
            ),
            _DetailLine(
              label: gs(context, 'Clôture prévisionnelle', 'Projected closing', 'Mwisho unaotarajiwa'),
              value: gtmMoney(cf.projectedClosingBalance, cf.currency),
              valueColor: gtmIris,
            ),
            const SizedBox(height: 16),
            if ((cf.notes ?? '').trim().isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: gtmBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  cf.notes!,
                  style: const TextStyle(color: gtmInk, fontSize: 11, height: 1.4),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: gtmSoft,
                fontSize: 12,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? gtmInk,
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
