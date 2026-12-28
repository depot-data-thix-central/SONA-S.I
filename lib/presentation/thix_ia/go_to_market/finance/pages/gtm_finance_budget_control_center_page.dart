
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_budget_control_center_page.dart
// SONA S.I — Go to Market · Budget Control Center
// Pilotage des budgets, consommations, engagements et dépassements.
// Les montants dépensés et engagés proviennent des données serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';
import '../providers/gtm_budget_providers.dart';

class GtmFinanceBudgetControlCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceBudgetControlCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceBudgetControlCenterPage> createState() =>
      _GtmFinanceBudgetControlCenterPageState();
}

class _GtmFinanceBudgetControlCenterPageState
    extends ConsumerState<GtmFinanceBudgetControlCenterPage> {
  String _filter = 'all';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final budgetsAsync = ref.watch(gtmBudgetsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(
            context,
            'Contrôle des budgets',
            'Budget control',
            'Udhibiti wa bajeti',
          ),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: budgetsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(error),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<GtmBudgetModel> budgets) {
    final active = budgets.where((b) => b.status == 'active').toList();
    final drafts = budgets.where((b) => b.status == 'draft').toList();
    final completed =
        budgets.where((b) => b.status == 'completed').toList();
    final archived = budgets.where((b) => b.status == 'archived').toList();

    final overBudget = budgets.where((b) => b.isOverBudget).toList();
    final nearLimit = budgets.where((b) {
      return b.isNearLimit && !b.isOverBudget;
    }).toList();

    final totalByCurrency = _sumByCurrency(active, (b) => b.budgetAmount);
    final spentByCurrency = _sumByCurrency(active, (b) => b.spentAmount);
    final committedByCurrency =
        _sumByCurrency(active, (b) => b.committedAmount);

    final visible = _filteredBudgets(budgets);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          _heroCard(
            activeCount: active.length,
            overBudgetCount: overBudget.length,
          ),
          const SizedBox(height: 16),
          _metricGrid(
            active: active.length,
            drafts: drafts.length,
            overBudget: overBudget.length,
            nearLimit: nearLimit.length,
            completed: completed.length,
            archived: archived.length,
          ),
          const SizedBox(height: 20),
          _sectionTitle(
            gs(
              context,
              'Vue financière des budgets actifs',
              'Active budget overview',
              'Muhtasari wa bajeti zinazotumika',
            ),
          ),
          const SizedBox(height: 10),
          _currencyPanel(
            title: gs(context, 'Budgets alloués', 'Allocated budgets',
                'Bajeti zilizotengwa'),
            values: totalByCurrency,
            color: gtmIris,
            icon: Icons.account_balance_wallet_outlined,
          ),
          const SizedBox(height: 9),
          _currencyPanel(
            title: gs(context, 'Dépenses consommées', 'Spent',
                'Matumizi yaliyotumika'),
            values: spentByCurrency,
            color: gtmCoral,
            icon: Icons.payments_outlined,
          ),
          const SizedBox(height: 9),
          _currencyPanel(
            title: gs(context, 'Engagements réservés', 'Committed',
                'Ahadi zilizotengwa'),
            values: committedByCurrency,
            color: gtmAmber,
            icon: Icons.pending_actions_rounded,
          ),
          const SizedBox(height: 21),
          _sectionTitle(
            gs(
              context,
              'Budgets nécessitant une attention',
              'Budgets needing attention',
              'Bajeti zinazohitaji umakini',
            ),
          ),
          const SizedBox(height: 10),
          if (overBudget.isEmpty && nearLimit.isEmpty)
            _emptyMessage(
              gs(
                context,
                'Aucun dépassement ou seuil critique détecté.',
                'No over-budget or near-limit items detected.',
                'Hakuna bajeti iliyozidi au inayokaribia kikomo.',
              ),
            )
          else ...[
            ...overBudget.map(
              (budget) => _alertBudgetCard(budget, isOver: true),
            ),
            ...nearLimit.map(
              (budget) => _alertBudgetCard(budget, isOver: false),
            ),
          ],
          const SizedBox(height: 21),
          _sectionTitle(
            gs(context, 'Analyse des budgets', 'Budget analysis',
                'Uchambuzi wa bajeti'),
          ),
          const SizedBox(height: 10),
          _searchField(),
          const SizedBox(height: 10),
          _filterBar(),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            _emptyMessage(
              gs(
                context,
                'Aucun budget ne correspond à votre recherche.',
                'No budgets match your search.',
                'Hakuna bajeti zinazolingana na utafutaji wako.',
              ),
            )
          else
            ...visible.map(_budgetCard),
          const SizedBox(height: 18),
          _accountingNotice(),
        ],
      ),
    );
  }

  Widget _heroCard({
    required int activeCount,
    required int overBudgetCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [gtmInk, Color(0xFF303B64)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pie_chart_outline_rounded,
                color: Colors.white,
                size: 27,
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Text(
                  'BUDGET INTELLIGENCE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            gs(
              context,
              'Maîtrisez chaque allocation financière',
              'Control every financial allocation',
              'Dhibiti kila mgao wa fedha',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            gs(
              context,
              'Suivez les dépenses, les engagements et les écarts par rapport aux budgets approuvés.',
              'Track spending, commitments and variances against approved budgets.',
              'Fuatilia matumizi na tofauti dhidi ya bajeti zilizoidhinishwa.',
            ),
            style: const TextStyle(
              color: Colors.white70,
              height: 1.45,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              _heroMetric(
                '$activeCount',
                gs(context, 'Budgets actifs', 'Active budgets',
                    'Bajeti hai'),
              ),
              const SizedBox(width: 25),
              _heroMetric(
                '$overBudgetCount',
                gs(context, 'Dépassements', 'Over budget',
                    'Zilizozidi bajeti'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _metricGrid({
    required int active,
    required int drafts,
    required int overBudget,
    required int nearLimit,
    required int completed,
    required int archived,
  }) {
    final metrics = [
      _BudgetMetric(
        gs(context, 'Actifs', 'Active', 'Hai'),
        active,
        Icons.play_circle_outline_rounded,
        gtmMint,
      ),
      _BudgetMetric(
        gs(context, 'Brouillons', 'Drafts', 'Rasimu'),
        drafts,
        Icons.edit_note_rounded,
        gtmSoft,
      ),
      _BudgetMetric(
        gs(context, 'Dépassés', 'Over budget', 'Zilizozidi'),
        overBudget,
        Icons.warning_amber_rounded,
        gtmCoral,
      ),
      _BudgetMetric(
        gs(context, 'Proches du seuil', 'Near limit', 'Karibu na kikomo'),
        nearLimit,
        Icons.speed_rounded,
        gtmAmber,
      ),
      _BudgetMetric(
        gs(context, 'Terminés', 'Completed', 'Imekamilika'),
        completed,
        Icons.check_circle_outline_rounded,
        gtmMint,
      ),
      _BudgetMetric(
        gs(context, 'Archivés', 'Archived', 'Zilizohifadhiwa'),
        archived,
        Icons.archive_outlined,
        gtmSoft,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: metrics.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.75,
      ),
      itemBuilder: (context, index) {
        final item = metrics[index];

        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(item.icon, color: item.color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.value}',
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _currencyPanel({
    required String title,
    required Map<String, double> values,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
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
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (values.isEmpty)
            Text(
              gs(context, 'Aucune donnée disponible.',
                  'No data available.', 'Hakuna taarifa zilizopo.'),
              style: const TextStyle(color: gtmSoft, fontSize: 11),
            )
          else
            ...values.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          color: gtmSoft,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      gtmMoney(entry.value, entry.key),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _alertBudgetCard(
    GtmBudgetModel budget, {
    required bool isOver,
  }) {
    final color = isOver ? gtmCoral : gtmAmber;
    final consumed = budget.spentAmount + budget.committedAmount;
    final ratio = budget.budgetAmount <= 0
        ? 0.0
        : (consumed / budget.budgetAmount).clamp(0.0, 1.5);

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(
            isOver
                ? Icons.warning_amber_rounded
                : Icons.notifications_active_outlined,
            color: color,
            size: 23,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  budget.name,
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isOver
                      ? gs(context, 'Budget dépassé',
                          'Budget exceeded', 'Bajeti imezidi')
                      : gs(context, 'Seuil de vigilance atteint',
                          'Warning threshold reached',
                          'Kiwango cha tahadhari kimefikiwa'),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: ratio.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: gtmLine,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${(ratio * 100).toStringAsFixed(0)}%',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _budgetCard(GtmBudgetModel budget) {
    final consumed = budget.spentAmount + budget.committedAmount;
    final remaining = budget.budgetAmount - consumed;
    final ratio = budget.budgetAmount <= 0
        ? 0.0
        : consumed / budget.budgetAmount;

    final color = budget.isOverBudget
        ? gtmCoral
        : budget.isNearLimit
            ? gtmAmber
            : gtmMint;

    final category = budget.categoryId?.isNotEmpty == true
        ? budget.categoryId!
        : budget.departmentName?.isNotEmpty == true
            ? budget.departmentName!
            : gs(context, 'Général', 'General', 'Jumla');

    return InkWell(
      onTap: budget.id == null
          ? null
          : () => Navigator.pushNamed(
                context,
                '/gtm/finance/budget-detail',
                arguments: budget.id,
              ),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: gtmLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.pie_chart_outline_rounded,
                    color: color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        budget.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: gtmInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$category · ${budget.periodType}',
                        style: const TextStyle(
                          color: gtmSoft,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusBadge(budget.status),
              ],
            ),
            const SizedBox(height: 15),
            Text(
              gtmMoney(budget.budgetAmount, budget.currency),
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w900,
                fontSize: 19,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              gs(context, 'Budget total', 'Total budget', 'Bajeti jumla'),
              style: const TextStyle(color: gtmSoft, fontSize: 10),
            ),
            const SizedBox(height: 13),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: gtmLine,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 10),
            _amountLine(
              gs(context, 'Dépensé', 'Spent', 'Imetumika'),
              gtmMoney(budget.spentAmount, budget.currency),
            ),
            const SizedBox(height: 6),
            _amountLine(
              gs(context, 'Engagé', 'Committed', 'Imeahidiwa'),
              gtmMoney(budget.committedAmount, budget.currency),
            ),
            const SizedBox(height: 6),
            _amountLine(
              gs(context, 'Disponible estimé', 'Estimated available',
                  'Kiasi kinachopatikana'),
              gtmMoney(remaining, budget.currency),
              valueColor: remaining < 0 ? gtmCoral : gtmMint,
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_formatDate(budget.startDate)} – ${_formatDate(budget.endDate)}',
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                    ),
                  ),
                ),
                Text(
                  '${(ratio * 100).toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            if (budget.alertEnabled) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    size: 14,
                    color: gtmAmber,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${gs(context, 'Alerte activée', 'Alert enabled', 'Tahadhari imewashwa')} · ${budget.alertThreshold}%',
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final color = switch (status) {
      'active' => gtmMint,
      'draft' => gtmSoft,
      'completed' => gtmIris,
      'archived' => gtmAmber,
      _ => gtmSoft,
    };

    final label = switch (status) {
      'active' => gs(context, 'Actif', 'Active', 'Hai'),
      'draft' => gs(context, 'Brouillon', 'Draft', 'Rasimu'),
      'completed' => gs(context, 'Terminé', 'Completed', 'Imekamilika'),
      'archived' => gs(context, 'Archivé', 'Archived', 'Imehifadhiwa'),
      _ => status,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _amountLine(
    String label,
    String value, {
    Color valueColor = gtmInk,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: gtmSoft, fontSize: 11),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (value) => setState(() => _search = value.trim()),
      decoration: InputDecoration(
        hintText: gs(
          context,
          'Rechercher un budget...',
          'Search a budget...',
          'Tafuta bajeti...',
        ),
        prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmIris, width: 1.4),
        ),
      ),
    );
  }

  Widget _filterBar() {
    const filters = <String, String>{
      'all': 'Tous',
      'active': 'Actifs',
      'over': 'Dépassés',
      'near': 'Proches du seuil',
      'draft': 'Brouillons',
      'completed': 'Terminés',
      'archived': 'Archivés',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.entries.map((entry) {
          final selected = _filter == entry.key;

          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: selected,
              onSelected: (_) => setState(() => _filter = entry.key),
              selectedColor: gtmIris.withValues(alpha: .13),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? gtmIris : gtmLine,
              ),
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmInk,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<GtmBudgetModel> _filteredBudgets(
    List<GtmBudgetModel> budgets,
  ) {
    var result = budgets.where((budget) {
      switch (_filter) {
        case 'active':
          return budget.status == 'active';
        case 'over':
          return budget.isOverBudget;
        case 'near':
          return budget.isNearLimit && !budget.isOverBudget;
        case 'draft':
          return budget.status == 'draft';
        case 'completed':
          return budget.status == 'completed';
        case 'archived':
          return budget.status == 'archived';
        default:
          return true;
      }
    }).toList();

    if (_search.isNotEmpty) {
      final query = _search.toLowerCase();

      result = result.where((budget) {
        return budget.name.toLowerCase().contains(query) ||
            (budget.description ?? '').toLowerCase().contains(query) ||
            (budget.departmentName ?? '').toLowerCase().contains(query) ||
            (budget.categoryId ?? '').toLowerCase().contains(query);
      }).toList();
    }

    result.sort((a, b) {
      if (a.isOverBudget != b.isOverBudget) {
        return a.isOverBudget ? -1 : 1;
      }
      if (a.isNearLimit != b.isNearLimit) {
        return a.isNearLimit ? -1 : 1;
      }
      return a.startDate.compareTo(b.startDate);
    });

    return result;
  }

  Map<String, double> _sumByCurrency(
    List<GtmBudgetModel> budgets,
    double Function(GtmBudgetModel) selector,
  ) {
    final result = <String, double>{};

    for (final budget in budgets) {
      result.update(
        budget.currency,
        (value) => value + selector(budget),
        ifAbsent: () => selector(budget),
      );
    }

    return result;
  }

  Widget _accountingNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmAmber.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: gtmAmber.withValues(alpha: .25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: gtmAmber,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              gs(
                context,
                'Les dépenses consommées et les engagements sont des valeurs maintenues par le système financier. Les engagements ne doivent pas être confondus avec les paiements effectués. Le disponible affiché est une estimation calculée à partir du budget, des dépenses et des engagements.',
                'Spent and committed amounts are maintained by the financial system. Commitments must not be confused with completed payments. Available balance is an estimate based on budget, spending and commitments.',
                'Matumizi na ahadi hutunzwa na mfumo wa fedha. Ahadi hazipaswi kuchanganywa na malipo yaliyokamilika.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 11,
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
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _emptyMessage(String message) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.pie_chart_outline_rounded,
            color: gtmSoft,
            size: 32,
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmBudgetsProvider);
    ref.invalidate(gtmActiveBudgetsProvider);
    ref.invalidate(gtmOverBudgetProvider);
    ref.invalidate(gtmBudgetSummaryProvider);

    await ref.read(gtmBudgetsProvider.future);
  }

  Widget _errorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: gtmCoral,
              size: 38,
            ),
            const SizedBox(height: 12),
            Text(
              gs(
                context,
                'Impossible de charger les budgets.',
                'Unable to load budgets.',
                'Imeshindikana kupakia bajeti.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                gs(context, 'Réessayer', 'Retry', 'Jaribu tena'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetMetric {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _BudgetMetric(
    this.label,
    this.value,
    this.icon,
    this.color,
  );
}
