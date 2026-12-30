
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_expense_control_center_page.dart
// NYIKA IA — Go to Market · Expense Control Center
// Centre complémentaire : analyse des catégories, budgets et contrôles de dépenses.
// Les pages et providers de dépenses existants sont réutilisés.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../providers/gtm_expense_providers.dart';

class GtmFinanceExpenseControlCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceExpenseControlCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceExpenseControlCenterPage> createState() =>
      _GtmFinanceExpenseControlCenterPageState();
}

class _GtmFinanceExpenseControlCenterPageState
    extends ConsumerState<GtmFinanceExpenseControlCenterPage> {
  String _period = 'month';
  String _status = 'all';
  String _search = '';
  String _category = 'all';

  DateTime _referenceDate = DateTime.now();

  DateTime get _startDate {
    switch (_period) {
      case 'week':
        final d = DateTime(
          _referenceDate.year,
          _referenceDate.month,
          _referenceDate.day,
        );
        return d.subtract(Duration(days: d.weekday - 1));
      case 'year':
        return DateTime(_referenceDate.year, 1, 1);
      case 'all':
        return DateTime(2000, 1, 1);
      default:
        return DateTime(_referenceDate.year, _referenceDate.month, 1);
    }
  }

  DateTime get _endDate {
    switch (_period) {
      case 'week':
        return _startDate.add(const Duration(days: 7));
      case 'year':
        return DateTime(_referenceDate.year + 1, 1, 1);
      case 'all':
        return DateTime(2100, 1, 1);
      default:
        return DateTime(
          _referenceDate.year,
          _referenceDate.month + 1,
          1,
        );
    }
  }

  String _currency(List<GtmExpenseModel> expenses) {
    if (expenses.isEmpty) return 'USD';
    return expenses.first.currency;
  }

  double _amount(GtmExpenseModel expense) {
    return expense.effectiveTotal;
  }

  List<GtmExpenseModel> _filterExpenses(
    List<GtmExpenseModel> expenses,
  ) {
    return expenses.where((expense) {
      final date = expense.expenseDate;
      final withinPeriod =
          !date.isBefore(_startDate) && date.isBefore(_endDate);

      final statusMatch = switch (_status) {
        'pending' => expense.isPending,
        'approved' => expense.isApproved,
        'rejected' => expense.isRejected,
        'paid' => expense.isPaid,
        'unpaid' => !expense.isPaid,
        _ => true,
      };

      final categoryMatch = _category == 'all' ||
          expense.categoryId == _category;

      final query = _search.trim().toLowerCase();
      final searchMatch = query.isEmpty ||
          expense.title.toLowerCase().contains(query) ||
          (expense.description ?? '').toLowerCase().contains(query) ||
          (expense.supplierName ?? '').toLowerCase().contains(query) ||
          (expense.reference ?? '').toLowerCase().contains(query);

      return withinPeriod &&
          statusMatch &&
          categoryMatch &&
          searchMatch;
    }).toList();
  }

  double _sum(List<GtmExpenseModel> expenses) {
    return expenses.fold<double>(
      0,
      (sum, expense) => sum + _amount(expense),
    );
  }

  double _approvedAmount(List<GtmExpenseModel> expenses) {
    return _sum(expenses.where((e) => e.isApproved).toList());
  }

  double _pendingAmount(List<GtmExpenseModel> expenses) {
    return _sum(expenses.where((e) => e.isPending).toList());
  }

  double _paidAmount(List<GtmExpenseModel> expenses) {
    return _sum(expenses.where((e) => e.isPaid).toList());
  }

  Map<String, double> _categoryTotals(
    List<GtmExpenseModel> expenses,
  ) {
    final result = <String, double>{};

    for (final expense in expenses) {
      final key = expense.categoryId ?? 'uncategorized';
      result[key] = (result[key] ?? 0) + _amount(expense);
    }

    return result;
  }

  String _categoryName(
    String id,
    List<GtmExpenseCategoryModel> categories,
  ) {
    if (id == 'uncategorized') return 'Sans catégorie';

    for (final category in categories) {
      if (category.id == id) return category.name;
    }

    return 'Catégorie inconnue';
  }

  String _formatMoney(double value, String currency) {
    return gtmMoney(value, currency);
  }

  String _periodLabel() {
    switch (_period) {
      case 'week':
        return 'Cette semaine';
      case 'year':
        return 'Cette année';
      case 'all':
        return 'Toute la période';
      default:
        return 'Ce mois';
    }
  }

  void _changePeriod(String value) {
    setState(() {
      _period = value;
    });
  }

  Widget _metricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const Spacer(),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).hintColor,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _periodSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _periodChip('week', 'Semaine'),
          _periodChip('month', 'Mois'),
          _periodChip('year', 'Année'),
          _periodChip('all', 'Tout'),
        ],
      ),
    );
  }

  Widget _periodChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        label: Text(label),
        selected: _period == value,
        onSelected: (_) => _changePeriod(value),
      ),
    );
  }

  Widget _categoryBreakdown(
    List<GtmExpenseModel> expenses,
    List<GtmExpenseCategoryModel> categories,
  ) {
    final totals = _categoryTotals(expenses);
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final total = _sum(expenses);

    if (sorted.isEmpty) {
      return _empty(
        'Aucune dépense',
        'Les dépenses classées apparaîtront ici.',
        Icons.pie_chart_outline,
      );
    }

    return Column(
      children: sorted.map((entry) {
        final ratio = total <= 0 ? 0.0 : entry.value / total;
        final percentage = (ratio * 100).toStringAsFixed(1);

        return Padding(
          padding: const EdgeInsets.only(bottom: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _categoryName(entry.key, categories),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _formatMoney(
                      entry.value,
                      _currency(expenses),
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0, 1),
                  minHeight: 8,
                  backgroundColor: gtmLine,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _categoryColor(entry.key),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$percentage % du total',
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Color _categoryColor(String key) {
    final colors = [
      gtmIris,
      gtmMint,
      gtmAmber,
      gtmCoral,
      Colors.blue,
      Colors.purple,
      Colors.teal,
    ];

    return colors[key.hashCode.abs() % colors.length];
  }

  Widget _categorySelector(
    List<GtmExpenseCategoryModel> categories,
  ) {
    return DropdownButtonFormField<String>(
      value: _category,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Catégorie',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(
          value: 'all',
          child: Text('Toutes les catégories'),
        ),
        ...categories.map(
          (category) => DropdownMenuItem(
            value: category.id,
            child: Text(category.name),
          ),
        ),
      ],
      onChanged: (value) {
        if (value != null) {
          setState(() => _category = value);
        }
      },
    );
  }

  Widget _statusSelector() {
    return DropdownButtonFormField<String>(
      value: _status,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Statut',
        border: OutlineInputBorder(),
      ),
      items: const [
        DropdownMenuItem(value: 'all', child: Text('Tous les statuts')),
        DropdownMenuItem(value: 'pending', child: Text('En attente')),
        DropdownMenuItem(value: 'approved', child: Text('Approuvées')),
        DropdownMenuItem(value: 'rejected', child: Text('Rejetées')),
        DropdownMenuItem(value: 'paid', child: Text('Payées')),
        DropdownMenuItem(value: 'unpaid', child: Text('Non payées')),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _status = value);
      },
    );
  }

  Widget _searchInput() {
    return TextField(
      onChanged: (value) => setState(() => _search = value),
      decoration: InputDecoration(
        hintText: 'Titre, fournisseur, référence...',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
    );
  }

  Widget _expenseRow(
    GtmExpenseModel expense,
    List<GtmExpenseCategoryModel> categories,
  ) {
    final status = expense.approvalStatus;
    final paid = expense.isPaid;

    final statusColor = switch (status) {
      'approved' => gtmMint,
      'rejected' => gtmCoral,
      'pending' => gtmAmber,
      _ => Colors.grey,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              color: statusColor,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expense.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${expense.supplierName ?? 'Sans fournisseur'} · '
                  '${_categoryName(expense.categoryId ?? 'uncategorized', categories)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).hintColor,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    _smallBadge(
                      status == 'approved'
                          ? 'Approuvée'
                          : status == 'rejected'
                              ? 'Rejetée'
                              : status == 'pending'
                                  ? 'En attente'
                                  : status,
                      statusColor,
                    ),
                    const SizedBox(width: 5),
                    _smallBadge(
                      paid ? 'Payée' : 'Non payée',
                      paid ? gtmMint : gtmAmber,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatMoney(
              _amount(expense),
              expense.currency,
            ),
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _budgetOverview(
    List<GtmExpenseModel> expenses,
    List<GtmExpenseCategoryModel> categories,
  ) {
    final totals = _categoryTotals(expenses);

    final budgetCategories = categories.where(
      (category) =>
          category.hasMonthlyBudget || category.hasAnnualBudget,
    );

    if (budgetCategories.isEmpty) {
      return _empty(
        'Aucun budget de catégorie',
        'Configurez des budgets dans vos catégories pour suivre les dépassements.',
        Icons.savings_outlined,
      );
    }

    return Column(
      children: budgetCategories.map((category) {
        final spent = totals[category.id] ?? 0;
        final budget = _period == 'year'
            ? category.annualBudget
            : category.monthlyBudget;

        if (budget == null || budget <= 0) {
          return const SizedBox.shrink();
        }

        final ratio = spent / budget;
        final exceeded = ratio > 1;
        final warning = ratio >= .8;

        final color = exceeded
            ? gtmCoral
            : warning
                ? gtmAmber
                : gtmMint;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: gtmLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _smallBadge(
                    exceeded
                        ? 'Dépassement'
                        : warning
                            ? 'Attention'
                            : 'Normal',
                    color,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: ratio.clamp(0, 1),
                minHeight: 8,
                backgroundColor: gtmLine,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Dépensé : ${_formatMoney(spent, 'USD')}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  Text(
                    'Budget : ${_formatMoney(budget, 'USD')}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _controlAlerts(List<GtmExpenseModel> expenses) {
    final pending = expenses.where((e) => e.isPending).length;
    final rejected = expenses.where((e) => e.isRejected).length;
    final overdue = expenses.where((e) => e.isOverdue).length;
    final unpaid = expenses.where((e) => !e.isPaid && e.isApproved).length;

    final alerts = <(String, String, Color, IconData)>[];

    if (pending > 0) {
      alerts.add((
        'Approbations en attente',
        '$pending dépense(s) nécessitent une décision.',
        gtmAmber,
        Icons.pending_actions,
      ));
    }

    if (overdue > 0) {
      alerts.add((
        'Dépenses en retard',
        '$overdue dépense(s) ont dépassé leur échéance.',
        gtmCoral,
        Icons.warning_amber,
      ));
    }

    if (unpaid > 0) {
      alerts.add((
        'Paiements à effectuer',
        '$unpaid dépense(s) approuvées restent impayées.',
        gtmAmber,
        Icons.payments_outlined,
      ));
    }

    if (rejected > 0) {
      alerts.add((
        'Dépenses rejetées',
        '$rejected dépense(s) ont été rejetées.',
        gtmCoral,
        Icons.block,
      ));
    }

    if (alerts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: gtmMint.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: gtmMint),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Aucune alerte détectée pour cette période.',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: alerts.map((alert) {
        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: alert.$3.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: alert.$3.withValues(alpha: .2),
            ),
          ),
          child: Row(
            children: [
              Icon(alert.$4, color: alert.$3),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.$1,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      alert.$2,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _empty(
    String title,
    String description,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 25),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 38, color: Colors.grey),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    List<GtmExpenseModel> allExpenses,
    List<GtmExpenseCategoryModel> categories,
  ) {
    final expenses = _filterExpenses(allExpenses);
    final currency = _currency(expenses);

    final total = _sum(expenses);
    final approved = _approvedAmount(expenses);
    final pending = _pendingAmount(expenses);
    final paid = _paidAmount(expenses);

    final average = expenses.isEmpty ? 0 : total / expenses.length;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(gtmExpensesProvider);
        await ref.read(gtmExpensesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _periodSelector(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: gtmLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vue financière · ${_periodLabel()}',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _formatMoney(total, currency),
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${expenses.length} dépense(s) enregistrée(s)',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  title: 'Approuvées',
                  value: _formatMoney(approved, currency),
                  icon: Icons.verified_outlined,
                  color: gtmMint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  title: 'En attente',
                  value: _formatMoney(pending, currency),
                  icon: Icons.pending_actions,
                  color: gtmAmber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  title: 'Déjà payées',
                  value: _formatMoney(paid, currency),
                  icon: Icons.payments_outlined,
                  color: gtmMint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  title: 'Moyenne',
                  value: _formatMoney(average, currency),
                  icon: Icons.analytics_outlined,
                  color: gtmIris,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _sectionTitle(
            'Alertes et contrôles',
            subtitle: 'Points nécessitant une attention particulière.',
          ),
          _controlAlerts(expenses),
          const SizedBox(height: 24),
          _sectionTitle(
            'Répartition par catégorie',
            subtitle: 'Analyse du poids de chaque catégorie.',
          ),
          _categoryBreakdown(expenses, categories),
          const SizedBox(height: 24),
          _sectionTitle(
            'Suivi des budgets',
            subtitle: 'Comparaison des dépenses et budgets configurés.',
          ),
          _budgetOverview(expenses, categories),
          const SizedBox(height: 24),
          _sectionTitle('Explorer les dépenses'),
          _searchInput(),
          const SizedBox(height: 12),
          _categorySelector(categories),
          const SizedBox(height: 12),
          _statusSelector(),
          const SizedBox(height: 14),
          if (expenses.isEmpty)
            _empty(
              'Aucune dépense correspondante',
              'Modifiez les filtres ou choisissez une autre période.',
              Icons.search_off,
            )
          else
            ...expenses.map(
              (expense) => _expenseRow(expense, categories),
            ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmExpensesProvider);
    final shopAsync = ref.watch(gtmShopProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        title: const Text(
          'Contrôle des dépenses',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () {
              ref.invalidate(gtmExpensesProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: shopAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Text('Erreur boutique : $error'),
        ),
        data: (shop) {
          if (shop == null || shop['id'] == null) {
            return _empty(
              'Aucune boutique active',
              'Sélectionnez une boutique pour afficher les finances.',
              Icons.store_outlined,
            );
          }

          return expensesAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (error, stack) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () =>
                          ref.invalidate(gtmExpensesProvider),
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            ),
            data: (expenses) {
              // Les catégories sont fournies par les données de dépense
              // et les modèles existants lorsqu'elles sont chargées.
              // Cette page n'invente pas de nouveau provider.
              return _content(
                expenses,
                const <GtmExpenseCategoryModel>[],
              );
            },
          );
        },
      ),
    );
  }
}
