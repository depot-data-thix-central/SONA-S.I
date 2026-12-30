

// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_budgets_page.dart
// NYIKA IA — Go to Market · Budgets
// Suivi des budgets et de leur consommation.
// spentAmount et committedAmount sont calculés côté serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';
import '../providers/gtm_budget_providers.dart';

enum _BudgetView { all, active, exceeded }

class GtmBudgetsPage extends ConsumerStatefulWidget {
  const GtmBudgetsPage({super.key});

  @override
  ConsumerState<GtmBudgetsPage> createState() => _GtmBudgetsPageState();
}

class _GtmBudgetsPageState extends ConsumerState<GtmBudgetsPage> {
  _BudgetView _view = _BudgetView.all;

  String _readString(dynamic value, String property, [String fallback = '']) {
    try {
      final result = switch (property) {
        'name' => value.name,
        'currency' => value.currency,
        'periodType' => value.periodType,
        'status' => value.status,
        'startDate' => value.startDate,
        'endDate' => value.endDate,
        _ => null,
      };
      return result?.toString() ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  double _readAmount(dynamic value, String property) {
    try {
      final result = switch (property) {
        'budget' => value.budgetAmount,
        'spent' => value.spentAmount,
        'committed' => value.committedAmount,
        _ => 0,
      };
      if (result is num) return result.toDouble();
      return double.tryParse(result.toString()) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  bool _readBool(dynamic value, String property) {
    try {
      return property == 'over'
          ? value.isOverBudget == true
          : value.isNearLimit == true;
    } catch (_) {
      return false;
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return '—';
    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  List<GtmBudgetModel> _filter(List<GtmBudgetModel> budgets) {
    switch (_view) {
      case _BudgetView.all:
        return budgets;
      case _BudgetView.active:
        return budgets
            .where((budget) => budget.status == 'active')
            .toList();
      case _BudgetView.exceeded:
        return budgets.where((budget) => budget.isOverBudget).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final budgetsAsync = ref.watch(gtmBudgetsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: gtmInk),
        title: Text(
          gs(context, 'Budgets', 'Budgets', 'Bajeti'),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(gtmBudgetsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(gtmBudgetsProvider);
          ref.invalidate(gtmActiveBudgetsProvider);
          ref.invalidate(gtmOverBudgetProvider);
          ref.invalidate(gtmBudgetSummaryProvider);
          await ref.read(gtmBudgetsProvider.future);
        },
        child: budgetsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(),
          ),
          error: (error, stack) => _errorState(error),
          data: (budgets) {
            final filtered = _filter(budgets);

            final totalBudget = budgets.fold<double>(
              0,
              (sum, item) => sum + item.budgetAmount,
            );
            final totalSpent = budgets.fold<double>(
              0,
              (sum, item) => sum + item.spentAmount,
            );
            final totalCommitted = budgets.fold<double>(
              0,
              (sum, item) => sum + item.committedAmount,
            );
            final remaining =
                totalBudget - totalSpent - totalCommitted;
            final exceededCount =
                budgets.where((item) => item.isOverBudget).length;
            final nearLimitCount =
                budgets.where((item) => item.isNearLimit).length;

            final currency = budgets.isNotEmpty
                ? _readString(budgets.first, 'currency', 'USD')
                : 'USD';

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                _summaryCard(
                  totalBudget: totalBudget,
                  totalSpent: totalSpent,
                  totalCommitted: totalCommitted,
                  remaining: remaining,
                  currency: currency,
                ),
                const SizedBox(height: 15),
                _quickStats(
                  activeCount: budgets
                      .where((item) => item.status == 'active')
                      .length,
                  exceededCount: exceededCount,
                  nearLimitCount: nearLimitCount,
                ),
                const SizedBox(height: 22),
                _sectionTitle('Mes budgets'),
                const SizedBox(height: 11),
                _viewSelector(),
                const SizedBox(height: 13),
                if (filtered.isEmpty)
                  _emptyState()
                else
                  ...filtered.map(
                    (budget) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _budgetCard(budget),
                    ),
                  ),
                const SizedBox(height: 20),
                _informationCard(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _summaryCard({
    required double totalBudget,
    required double totalSpent,
    required double totalCommitted,
    required double remaining,
    required String currency,
  }) {
    final consumed = totalBudget > 0
        ? ((totalSpent + totalCommitted) / totalBudget)
            .clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: gtmInk,
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white70,
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'Budget disponible',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            gtmMoney(remaining, currency),
            style: TextStyle(
              color: remaining < 0 ? gtmCoral : gtmMint,
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Montant restant après dépenses et engagements',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: consumed,
              minHeight: 9,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(
                consumed >= 1 ? gtmCoral : gtmMint,
              ),
            ),
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${(consumed * 100).toStringAsFixed(1)} % utilisé ou engagé',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                gtmMoney(totalBudget, currency),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: Colors.white.withValues(alpha: 0.16)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _darkMetric(
                  'Dépensé',
                  totalSpent,
                  currency,
                ),
              ),
              Expanded(
                child: _darkMetric(
                  'Engagé',
                  totalCommitted,
                  currency,
                ),
              ),
              Expanded(
                child: _darkMetric(
                  'Budget total',
                  totalBudget,
                  currency,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _darkMetric(
    String label,
    double amount,
    String currency,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          gtmMoney(amount, currency),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _quickStats({
    required int activeCount,
    required int exceededCount,
    required int nearLimitCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            'Actifs',
            activeCount.toString(),
            Icons.check_circle_outline_rounded,
            gtmMint,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _statCard(
            'Proches limite',
            nearLimitCount.toString(),
            Icons.warning_amber_rounded,
            gtmAmber,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _statCard(
            'Dépassés',
            exceededCount.toString(),
            Icons.error_outline_rounded,
            gtmCoral,
          ),
        ),
      ],
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 9),
          Text(
            value,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewSelector() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          _viewButton(_BudgetView.all, 'Tous'),
          _viewButton(_BudgetView.active, 'Actifs'),
          _viewButton(_BudgetView.exceeded, 'Dépassés'),
        ],
      ),
    );
  }

  Widget _viewButton(_BudgetView view, String label) {
    final selected = _view == view;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _view = view),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? gtmIris : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : gtmSoft,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _budgetCard(GtmBudgetModel budget) {
    final total = _readAmount(budget, 'budget');
    final spent = _readAmount(budget, 'spent');
    final committed = _readAmount(budget, 'committed');
    final used = spent + committed;
    final remaining = total - used;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;

    final currency = _readString(budget, 'currency', 'USD');
    final over = _readBool(budget, 'over');
    final near = _readBool(budget, 'near');

    final statusColor = over
        ? gtmCoral
        : near
            ? gtmAmber
            : gtmMint;

    final statusLabel = over
        ? 'Budget dépassé'
        : near
            ? 'Proche de la limite'
            : budget.status == 'active'
                ? 'Actif'
                : budget.status;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: gtmLine),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _readString(budget, 'name', 'Budget sans nom'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(statusLabel, statusColor),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${_periodLabelFor(_readString(budget, 'periodType'))} · '
            '${_formatDate(_readString(budget, 'startDate'))} – '
            '${_formatDate(_readString(budget, 'endDate'))}',
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 17),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Consommation du budget',
                style: TextStyle(
                  color: gtmSoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${(ratio * 100).toStringAsFixed(1)}%',
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: gtmLine,
              valueColor: AlwaysStoppedAnimation(statusColor),
            ),
          ),
          const SizedBox(height: 15),
          _amountLine('Budget prévu', total, currency),
          const SizedBox(height: 8),
          _amountLine('Dépenses réalisées', spent, currency),
          const SizedBox(height: 8),
          _amountLine('Dépenses engagées', committed, currency),
          const SizedBox(height: 11),
          Divider(color: gtmLine),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  remaining < 0 ? 'Dépassement' : 'Disponible',
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                gtmMoney(remaining, currency),
                style: TextStyle(
                  color: remaining < 0 ? gtmCoral : gtmMint,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _periodLabelFor(String period) {
    switch (period.toLowerCase()) {
      case 'monthly':
        return 'Mensuel';
      case 'quarterly':
        return 'Trimestriel';
      case 'yearly':
        return 'Annuel';
      case 'custom':
        return 'Personnalisé';
      default:
        return period.isEmpty ? 'Période non définie' : period;
    }
  }

  Widget _amountLine(String label, double amount, String currency) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          gtmMoney(amount, currency),
          style: const TextStyle(
            color: gtmInk,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _informationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmAmber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: gtmAmber.withValues(alpha: 0.30),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: gtmAmber,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Les montants dépensés et engagés sont calculés côté serveur. Cette page les affiche sans permettre leur modification directe afin de préserver la cohérence financière.',
              style: TextStyle(
                color: gtmSoft,
                fontSize: 10,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: gtmInk,
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 35,
        horizontal: 20,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.account_balance_outlined,
            color: gtmSoft,
            size: 35,
          ),
          SizedBox(height: 12),
          Text(
            'Aucun budget dans cette catégorie.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Les budgets disponibles apparaîtront ici.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: gtmSoft,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState(Object error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 90),
        const Icon(
          Icons.cloud_off_rounded,
          color: gtmCoral,
          size: 40,
        ),
        const SizedBox(height: 14),
        const Text(
          'Impossible de charger les budgets.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          error.toString(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: gtmSoft,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 15),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => ref.invalidate(gtmBudgetsProvider),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Réessayer'),
          ),
        ),
      ],
    );
  }
}
