
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_recurring_center_page.dart
//
// NYIKA IA — Go to Market · Finance Recurring Center
// Centre consolidé : récurrences, calendrier, échéances et suivi des générations.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_recurring_expense_model.dart';
import '../providers/gtm_recurring_expense_providers.dart';
import 'gtm_recurring_expense_detail_page.dart';
import 'gtm_recurring_expense_form_page.dart';

class GtmFinanceRecurringCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceRecurringCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceRecurringCenterPage> createState() =>
      _GtmFinanceRecurringCenterPageState();
}

class _GtmFinanceRecurringCenterPageState
    extends ConsumerState<GtmFinanceRecurringCenterPage> {
  int _section = 0;
  String _filter = 'all';
  String _search = '';
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDate;

  Future<void> _refresh() async {
    ref.invalidate(gtmRecurringExpensesProvider);
    ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
    ref.invalidate(gtmDueRecurringExpensesProvider);
    await ref.read(gtmRecurringExpensesProvider.future);
  }

  List<GtmRecurringExpenseModel> _filterExpenses(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    return expenses.where((expense) {
      final matchesStatus = switch (_filter) {
        'active' => expense.isActive,
        'paused' => expense.isPaused,
        'completed' => expense.isCompleted,
        'cancelled' => expense.isCancelled,
        'due' => expense.isDue || expense.isOverdue,
        _ => true,
      };

      final query = _search.trim().toLowerCase();
      final matchesSearch = query.isEmpty ||
          expense.name.toLowerCase().contains(query) ||
          (expense.description ?? '').toLowerCase().contains(query);

      return matchesStatus && matchesSearch;
    }).toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
  }

  Future<void> _changeStatus(
    GtmRecurringExpenseModel expense,
    String status,
  ) async {
    final id = expense.id;
    if (id == null || id.isEmpty) return;

    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();

      if (shopId == null || shopId.isEmpty) {
        _message('Boutique introuvable.');
        return;
      }

      await gtmDb
          .from('gtm_recurring_expenses')
          .update({
            'status': status,
            'auto_generate':
                status == 'active' ? expense.autoGenerate : false,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .eq('shop_id', shopId);

      if (!mounted) return;

      await _refresh();

      _message(
        status == 'active'
            ? 'Récurrence activée.'
            : status == 'paused'
                ? 'Récurrence mise en pause.'
                : 'Récurrence annulée.',
      );
    } catch (error) {
      if (!mounted) return;
      _message('Impossible de modifier cette récurrence.');
    }
  }

  Future<void> _confirmCancel(
    GtmRecurringExpenseModel expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Annuler la récurrence ?'),
        content: Text(
          'La dépense « ${expense.name} » ne sera plus générée automatiquement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmCoral),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _changeStatus(expense, 'cancelled');
    }
  }

  Future<void> _openForm([GtmRecurringExpenseModel? expense]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GtmRecurringExpenseFormPage(
          recurringExpense: expense?.toJson(),
        ),
      ),
    );

    if (mounted) await _refresh();
  }

  Future<void> _openDetail(GtmRecurringExpenseModel expense) async {
    final id = expense.id;
    if (id == null || id.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GtmRecurringExpenseDetailPage(
          recurringExpenseId: id,
          initialData: expense.toJson(),
        ),
      ),
    );

    if (mounted) await _refresh();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _monthLabel(DateTime date) {
    const months = [
      'Janvier',
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmRecurringExpensesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Dépenses récurrentes',
          style: TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
          const SizedBox(width: 5),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nouvelle récurrence',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: expensesAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: gtmIris),
          ),
          error: (_, __) => _RecurringError(onRetry: _refresh),
          data: (expenses) {
            final filtered = _filterExpenses(expenses);

            return RefreshIndicator(
              color: gtmIris,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: [
                  _RecurringOverview(expenses: expenses),
                  const SizedBox(height: 18),
                  _SectionSwitcher(
                    selected: _section,
                    onChanged: (value) => setState(() {
                      _section = value;
                    }),
                  ),
                  const SizedBox(height: 18),
                  if (_section == 0)
                    _buildListSection(filtered, expenses)
                  else if (_section == 1)
                    _buildCalendarSection(expenses)
                  else
                    _buildHistorySection(expenses),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildListSection(
    List<GtmRecurringExpenseModel> filtered,
    List<GtmRecurringExpenseModel> all,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (value) => setState(() => _search = value),
          decoration: InputDecoration(
            hintText: 'Rechercher une récurrence...',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: gtmLine),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: gtmLine),
            ),
          ),
        ),
        const SizedBox(height: 13),
        _RecurringFilters(
          selected: _filter,
          onChanged: (value) => setState(() => _filter = value),
        ),
        const SizedBox(height: 17),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Toutes les récurrences',
                style: TextStyle(
                  color: gtmInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              '${filtered.length} résultat(s)',
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _RecurringEmpty(
            hasExpenses: all.isNotEmpty,
            onCreate: () => _openForm(),
          )
        else
          ...filtered.map(
            (expense) => _RecurringCard(
              expense: expense,
              onTap: () => _openDetail(expense),
              onEdit: () => _openForm(expense),
              onPause: () => _changeStatus(expense, 'paused'),
              onResume: () => _changeStatus(expense, 'active'),
              onCancel: () => _confirmCancel(expense),
            ),
          ),
      ],
    );
  }

  Widget _buildCalendarSection(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    final monthExpenses = expenses.where((expense) {
      return expense.nextDueDate.year == _visibleMonth.year &&
          expense.nextDueDate.month == _visibleMonth.month;
    }).toList();

    final selectedExpenses = _selectedDate == null
        ? monthExpenses
        : monthExpenses.where((expense) {
            return expense.nextDueDate.year == _selectedDate!.year &&
                expense.nextDueDate.month == _selectedDate!.month &&
                expense.nextDueDate.day == _selectedDate!.day;
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() {
                _visibleMonth = DateTime(
                  _visibleMonth.year,
                  _visibleMonth.month - 1,
                );
                _selectedDate = null;
              }),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                _monthLabel(_visibleMonth),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            IconButton(
              onPressed: () => setState(() {
                _visibleMonth = DateTime(
                  _visibleMonth.year,
                  _visibleMonth.month + 1,
                );
                _selectedDate = null;
              }),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _RecurringCalendar(
          month: _visibleMonth,
          expenses: expenses,
          selectedDate: _selectedDate,
          onSelect: (date) => setState(() => _selectedDate = date),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                _selectedDate == null
                    ? 'Échéances du mois'
                    : 'Échéances du ${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              '${selectedExpenses.length}',
              style: const TextStyle(
                color: gtmSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (selectedExpenses.isEmpty)
          const _RecurringEmpty(
            hasExpenses: true,
            onCreate: null,
            message: 'Aucune échéance pour cette sélection.',
          )
        else
          ...selectedExpenses.map(
            (expense) => _RecurringCard(
              expense: expense,
              onTap: () => _openDetail(expense),
              onEdit: () => _openForm(expense),
              onPause: () => _changeStatus(expense, 'paused'),
              onResume: () => _changeStatus(expense, 'active'),
              onCancel: () => _confirmCancel(expense),
            ),
          ),
      ],
    );
  }

  Widget _buildHistorySection(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    final sorted = [...expenses]
      ..sort((a, b) {
        final aDate = a.lastGeneratedAt ?? a.createdAt;
        final bDate = b.lastGeneratedAt ?? b.createdAt;
        return bDate.compareTo(aDate);
      });

    final totalGenerated = expenses.fold<int>(
      0,
      (sum, expense) => sum + expense.generatedCount,
    );

    final totalWithGeneration = expenses
        .where((expense) => expense.generatedCount > 0)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Suivi des générations',
          style: TextStyle(
            color: gtmInk,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _HistoryMetric(
                title: 'Occurrences générées',
                value: '$totalGenerated',
                icon: Icons.autorenew_rounded,
                color: gtmIris,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _HistoryMetric(
                title: 'Récurrences exécutées',
                value: '$totalWithGeneration',
                icon: Icons.check_circle_outline_rounded,
                color: gtmMint,
              ),
            ),
          ],
        ),
        const SizedBox(height: 17),
        const Text(
          'Activité par récurrence',
          style: TextStyle(
            color: gtmInk,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        if (sorted.isEmpty)
          const _RecurringEmpty(
            hasExpenses: false,
            onCreate: null,
            message: 'Aucune activité disponible.',
          )
        else
          ...sorted.map(
            (expense) => _GenerationHistoryTile(
              expense: expense,
              onTap: () => _openDetail(expense),
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: gtmAmber.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: gtmAmber, size: 19),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Ce suivi présente les compteurs et dates de dernière génération '
                  'enregistrés sur chaque récurrence. Le journal détaillé de chaque '
                  'occurrence nécessitera une table d’historique dédiée côté SQL.',
                  style: TextStyle(
                    color: gtmInk,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// VUE D'ENSEMBLE
// -----------------------------------------------------------------------------

class _RecurringOverview extends StatelessWidget {
  const _RecurringOverview({required this.expenses});

  final List<GtmRecurringExpenseModel> expenses;

  @override
  Widget build(BuildContext context) {
    final active = expenses.where((e) => e.isActive).length;
    final paused = expenses.where((e) => e.isPaused).length;
    final due = expenses.where((e) => e.isDue || e.isOverdue).length;
    final generated = expenses.fold<int>(
      0,
      (sum, item) => sum + item.generatedCount,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vue d’ensemble',
          style: TextStyle(
            color: gtmInk,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.85,
          children: [
            _RecurringMetric(
              title: 'Actives',
              value: '$active',
              icon: Icons.autorenew_rounded,
              color: gtmMint,
            ),
            _RecurringMetric(
              title: 'En pause',
              value: '$paused',
              icon: Icons.pause_circle_outline_rounded,
              color: gtmAmber,
            ),
            _RecurringMetric(
              title: 'À échéance',
              value: '$due',
              icon: Icons.event_busy_rounded,
              color: gtmCoral,
            ),
            _RecurringMetric(
              title: 'Générations',
              value: '$generated',
              icon: Icons.repeat_rounded,
              color: gtmIris,
            ),
          ],
        ),
      ],
    );
  }
}

class _RecurringMetric extends StatelessWidget {
  const _RecurringMetric({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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

class _SectionSwitcher extends StatelessWidget {
  const _SectionSwitcher({
    required this.selected,
    required this.onChanged,
  });

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Liste', 'Calendrier', 'Historique'];
    const icons = [
      Icons.list_alt_rounded,
      Icons.calendar_month_rounded,
      Icons.history_rounded,
    ];

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final active = selected == index;

          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                decoration: BoxDecoration(
                  color: active ? gtmIris : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Icon(
                      icons[index],
                      size: 18,
                      color: active ? Colors.white : gtmSoft,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      labels[index],
                      style: TextStyle(
                        color: active ? Colors.white : gtmSoft,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _RecurringFilters extends StatelessWidget {
  const _RecurringFilters({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  static const filters = [
    ('all', 'Toutes'),
    ('active', 'Actives'),
    ('paused', 'En pause'),
    ('due', 'À échéance'),
    ('completed', 'Terminées'),
    ('cancelled', 'Annulées'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((item) {
          final active = selected == item.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(item.$2),
              selected: active,
              onSelected: (_) => onChanged(item.$1),
              showCheckmark: false,
              backgroundColor: Colors.white,
              selectedColor: gtmIris.withValues(alpha: 0.13),
              side: BorderSide(color: active ? gtmIris : gtmLine),
              labelStyle: TextStyle(
                color: active ? gtmIris : gtmSoft,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// CARTE DE RÉCURRENCE
// -----------------------------------------------------------------------------

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.expense,
    required this.onTap,
    required this.onEdit,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
  });

  final GtmRecurringExpenseModel expense;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onCancel;

  Color get _statusColor {
    if (expense.isActive) return gtmMint;
    if (expense.isPaused) return gtmAmber;
    if (expense.isCompleted) return gtmIris;
    return gtmCoral;
  }

  String get _statusLabel {
    if (expense.isActive) return 'Active';
    if (expense.isPaused) return 'En pause';
    if (expense.isCompleted) return 'Terminée';
    return 'Annulée';
  }

  String _date(DateTime value) {
    final date = value.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: gtmLine),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: gtmIris.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.event_repeat_rounded,
                      color: gtmIris,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expense.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: gtmInk,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          expense.frequencyLabel,
                          style: const TextStyle(
                            color: gtmSoft,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _RecurringStatusBadge(
                    label: _statusLabel,
                    color: _statusColor,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                gtmMoney(expense.amount, expense.currency),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: _RecurringInfo(
                      icon: Icons.calendar_today_outlined,
                      label: 'Prochaine échéance',
                      value: _date(expense.nextDueDate),
                    ),
                  ),
                  Expanded(
                    child: _RecurringInfo(
                      icon: Icons.repeat_rounded,
                      label: 'Générations',
                      value: expense.hasOccurrenceLimit
                          ? '${expense.generatedCount}/${expense.occurrenceLimit}'
                          : '${expense.generatedCount}',
                    ),
                  ),
                ],
              ),
              if (expense.isDue || expense.isOverdue) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: (expense.isOverdue ? gtmCoral : gtmAmber)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 17,
                        color: expense.isOverdue ? gtmCoral : gtmAmber,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          expense.isOverdue
                              ? 'Échéance dépassée'
                              : 'Échéance à traiter',
                          style: TextStyle(
                            color: expense.isOverdue ? gtmCoral : gtmAmber,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      expense.autoGenerate
                          ? 'Génération automatique activée'
                          : 'Génération manuelle',
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Modifier',
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: gtmSoft,
                      size: 19,
                    ),
                  ),
                  if (expense.isActive)
                    IconButton(
                      tooltip: 'Mettre en pause',
                      onPressed: onPause,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.pause_circle_outline_rounded,
                        color: gtmAmber,
                        size: 20,
                      ),
                    ),
                  if (expense.isPaused)
                    IconButton(
                      tooltip: 'Reprendre',
                      onPressed: onResume,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.play_circle_outline_rounded,
                        color: gtmMint,
                        size: 20,
                      ),
                    ),
                  if (!expense.isTerminal)
                    IconButton(
                      tooltip: 'Annuler',
                      onPressed: onCancel,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        color: gtmCoral,
                        size: 19,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecurringStatusBadge extends StatelessWidget {
  const _RecurringStatusBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _RecurringInfo extends StatelessWidget {
  const _RecurringInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: gtmSoft, size: 13),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: gtmSoft,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: gtmInk,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// CALENDRIER MENSUEL
// -----------------------------------------------------------------------------

class _RecurringCalendar extends StatelessWidget {
  const _RecurringCalendar({
    required this.month,
    required this.expenses,
    required this.selectedDate,
    required this.onSelect,
  });

  final DateTime month;
  final List<GtmRecurringExpenseModel> expenses;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onSelect;

  bool _hasDueOn(DateTime date) {
    return expenses.any((expense) {
      final due = expense.nextDueDate;
      return due.year == date.year &&
          due.month == date.month &&
          due.day == date.day;
    });
  }

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = firstWeekday - 1;
    final cellCount = ((leading + daysInMonth + 6) ~/ 7) * 7;

    const weekdays = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Row(
            children: weekdays
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: const TextStyle(
                          color: gtmSoft,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 4,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - leading + 1;

              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }

              final date = DateTime(month.year, month.month, dayNumber);
              final isSelected = selectedDate != null &&
                  selectedDate!.year == date.year &&
                  selectedDate!.month == date.month &&
                  selectedDate!.day == date.day;
              final isToday = DateUtils.isSameDay(date, DateTime.now());
              final hasDue = _hasDueOn(date);

              return InkWell(
                onTap: () => onSelect(date),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? gtmIris
                        : isToday
                            ? gtmIris.withValues(alpha: 0.08)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isToday && !isSelected
                        ? Border.all(color: gtmIris)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNumber',
                        style: TextStyle(
                          color: isSelected ? Colors.white : gtmInk,
                          fontSize: 12,
                          fontWeight: isSelected || isToday
                              ? FontWeight.w900
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: hasDue
                              ? (isSelected ? Colors.white : gtmCoral)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 9),
          const Row(
            children: [
              Icon(Icons.circle, size: 7, color: gtmCoral),
              SizedBox(width: 6),
              Text(
                'Une ou plusieurs échéances',
                style: TextStyle(
                  color: gtmSoft,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// HISTORIQUE ET ÉTATS
// -----------------------------------------------------------------------------

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 9),
          Text(
            value,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _GenerationHistoryTile extends StatelessWidget {
  const _GenerationHistoryTile({
    required this.expense,
    required this.onTap,
  });

  final GtmRecurringExpenseModel expense;
  final VoidCallback onTap;

  String _date(DateTime? date) {
    if (date == null) return 'Aucune génération';
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final lastGenerated = expense.lastGeneratedAt;

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: gtmLine),
      ),
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFECEBFA),
          child: Icon(
            Icons.history_rounded,
            color: gtmIris,
          ),
        ),
        title: Text(
          expense.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          'Dernière génération : ${_date(lastGenerated)}',
          style: const TextStyle(
            color: gtmSoft,
            fontSize: 10,
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${expense.generatedCount}',
              style: const TextStyle(
                color: gtmInk,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Text(
              'occurrence(s)',
              style: TextStyle(
                color: gtmSoft,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringEmpty extends StatelessWidget {
  const _RecurringEmpty({
    required this.hasExpenses,
    required this.onCreate,
    this.message,
  });

  final bool hasExpenses;
  final VoidCallback? onCreate;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.event_repeat_rounded,
            color: gtmSoft,
            size: 40,
          ),
          const SizedBox(height: 11),
          Text(
            message ??
                (hasExpenses
                    ? 'Aucun résultat correspondant.'
                    : 'Aucune dépense récurrente.'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (onCreate != null && !hasExpenses) ...[
            const SizedBox(height: 13),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Créer une récurrence'),
              style: FilledButton.styleFrom(backgroundColor: gtmIris),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecurringError extends StatelessWidget {
  const _RecurringError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: gtmCoral,
              size: 42,
            ),
            const SizedBox(height: 12),
            const Text(
              'Impossible de charger les dépenses récurrentes.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
