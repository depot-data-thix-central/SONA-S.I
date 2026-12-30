
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_commitments_center_page.dart
// NYIKA IA — Go to Market · Recurring Commitments Control Center
// Centre de pilotage des engagements et dépenses récurrentes.
// Réutilise GtmRecurringExpenseModel et les providers existants.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_recurring_expense_model.dart';
import '../providers/gtm_recurring_expense_providers.dart';

class GtmFinanceCommitmentsCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceCommitmentsCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceCommitmentsCenterPage> createState() =>
      _GtmFinanceCommitmentsCenterPageState();
}

class _GtmFinanceCommitmentsCenterPageState
    extends ConsumerState<GtmFinanceCommitmentsCenterPage> {
  String _filter = 'all';
  String _search = '';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmRecurringExpensesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(
            context,
            'Engagements financiers',
            'Financial commitments',
            'Ahadi za kifedha',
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
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(error),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<GtmRecurringExpenseModel> expenses) {
    final active = expenses.where((e) => e.isActive).toList();
    final paused = expenses.where((e) => e.isPaused).toList();
    final due = expenses.where((e) => e.isDue && e.isActive).toList();
    final overdue = expenses.where((e) => e.isOverdue && e.isActive).toList();
    final completed = expenses.where((e) => e.isCompleted).toList();

    final visible = _filtered(expenses);

    final activeByCurrency = _sumByCurrency(active);
    final dueByCurrency = _sumByCurrency(due);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          _heroCard(
            activeCount: active.length,
            overdueCount: overdue.length,
          ),
          const SizedBox(height: 16),
          _metricGrid(
            active: active.length,
            paused: paused.length,
            due: due.length,
            overdue: overdue.length,
            completed: completed.length,
          ),
          const SizedBox(height: 20),
          _currencySummary(
            title: gs(
              context,
              'Engagements actifs par devise',
              'Active commitments by currency',
              'Ahadi zinazotumika kwa sarafu',
            ),
            values: activeByCurrency,
            icon: Icons.account_balance_wallet_outlined,
            color: gtmIris,
          ),
          const SizedBox(height: 10),
          _currencySummary(
            title: gs(
              context,
              'Échéances à traiter',
              'Upcoming commitments',
              'Ahadi zinazohitaji kushughulikiwa',
            ),
            values: dueByCurrency,
            icon: Icons.event_available_rounded,
            color: gtmAmber,
          ),
          const SizedBox(height: 22),
          _sectionTitle(
            gs(
              context,
              'Calendrier des engagements',
              'Commitment schedule',
              'Ratiba ya ahadi',
            ),
          ),
          const SizedBox(height: 10),
          _upcomingSchedule(active),
          const SizedBox(height: 22),
          _sectionTitle(
            gs(
              context,
              'Toutes les dépenses récurrentes',
              'All recurring expenses',
              'Matumizi yote yanayojirudia',
            ),
          ),
          const SizedBox(height: 10),
          _searchField(),
          const SizedBox(height: 10),
          _filterBar(),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            _emptyState()
          else
            ...visible.map(_commitmentCard),
          const SizedBox(height: 18),
          _automationNotice(),
        ],
      ),
    );
  }

  Widget _heroCard({
    required int activeCount,
    required int overdueCount,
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
                Icons.event_repeat_rounded,
                color: Colors.white,
                size: 26,
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  gs(context, 'FINANCE', 'FINANCE', 'FEDHA'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            gs(
              context,
              'Gardez le contrôle de vos engagements',
              'Stay in control of your commitments',
              'Dhibiti ahadi zako za kifedha',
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
              'Visualisez les échéances, les dépenses périodiques et les opérations nécessitant votre attention.',
              'Monitor due dates, periodic expenses and operations that need your attention.',
              'Fuatilia tarehe za malipo na matumizi yanayohitaji umakini wako.',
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
                gs(context, 'Actifs', 'Active', 'Hai'),
              ),
              const SizedBox(width: 22),
              _heroMetric(
                '$overdueCount',
                gs(context, 'En retard', 'Overdue', 'Imechelewa'),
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
            fontSize: 24,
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
    required int paused,
    required int due,
    required int overdue,
    required int completed,
  }) {
    final metrics = [
      _CommitmentMetric(
        gs(context, 'Actifs', 'Active', 'Hai'),
        active,
        Icons.play_circle_outline_rounded,
        gtmMint,
      ),
      _CommitmentMetric(
        gs(context, 'En pause', 'Paused', 'Imesitishwa'),
        paused,
        Icons.pause_circle_outline_rounded,
        gtmAmber,
      ),
      _CommitmentMetric(
        gs(context, 'À échéance', 'Due', 'Inayostahili'),
        due,
        Icons.event_available_rounded,
        gtmIris,
      ),
      _CommitmentMetric(
        gs(context, 'En retard', 'Overdue', 'Imechelewa'),
        overdue,
        Icons.warning_amber_rounded,
        gtmCoral,
      ),
      _CommitmentMetric(
        gs(context, 'Terminés', 'Completed', 'Imekamilika'),
        completed,
        Icons.check_circle_outline_rounded,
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
        final metric = metrics[index];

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
                  color: metric.color.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  metric.icon,
                  color: metric.color,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${metric.value}',
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      metric.label,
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

  Widget _currencySummary({
    required String title,
    required Map<String, double> values,
    required IconData icon,
    required Color color,
  }) {
    return Container(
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
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (values.isEmpty)
            Text(
              gs(context, 'Aucun montant à afficher.',
                  'No amounts to display.', 'Hakuna kiasi cha kuonyesha.'),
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

  Widget _upcomingSchedule(List<GtmRecurringExpenseModel> active) {
    final upcoming = [...active]
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));

    final items = upcoming.take(5).toList();

    if (items.isEmpty) {
      return _emptyMessage(
        gs(
          context,
          'Aucun engagement actif à planifier.',
          'No active commitments to schedule.',
          'Hakuna ahadi hai za kupanga.',
        ),
      );
    }

    return Column(
      children: items.map((expense) {
        final overdue = expense.isOverdue;
        final due = expense.isDue;
        final color = overdue
            ? gtmCoral
            : due
                ? gtmAmber
                : gtmIris;

        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.calendar_month_rounded,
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
                      expense.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: gtmInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatDate(expense.nextDueDate)} · ${expense.frequencyLabel}',
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    gtmMoney(expense.amount, expense.currency),
                    style: const TextStyle(
                      color: gtmInk,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    overdue
                        ? gs(context, 'En retard', 'Overdue', 'Imechelewa')
                        : due
                            ? gs(context, 'À traiter', 'Due', 'Inastahili')
                            : gs(context, 'Programmé', 'Scheduled', 'Imepangwa'),
                    style: TextStyle(
                      color: color,
                      fontSize: 9,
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

  Widget _searchField() {
    return TextField(
      onChanged: (value) => setState(() => _search = value.trim()),
      decoration: InputDecoration(
        hintText: gs(
          context,
          'Rechercher un engagement...',
          'Search a commitment...',
          'Tafuta ahadi...',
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
      'all': 'Tout',
      'active': 'Actifs',
      'due': 'À échéance',
      'overdue': 'En retard',
      'paused': 'En pause',
      'completed': 'Terminés',
      'cancelled': 'Annulés',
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

  List<GtmRecurringExpenseModel> _filtered(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    var result = expenses.where((expense) {
      switch (_filter) {
        case 'active':
          return expense.isActive;
        case 'due':
          return expense.isDue && expense.isActive;
        case 'overdue':
          return expense.isOverdue && expense.isActive;
        case 'paused':
          return expense.isPaused;
        case 'completed':
          return expense.isCompleted;
        case 'cancelled':
          return expense.isCancelled;
        default:
          return true;
      }
    }).toList();

    if (_search.isNotEmpty) {
      final query = _search.toLowerCase();

      result = result.where((expense) {
        return expense.name.toLowerCase().contains(query) ||
            (expense.description ?? '').toLowerCase().contains(query) ||
            (expense.reference ?? '').toLowerCase().contains(query) ||
            expense.frequencyLabel.toLowerCase().contains(query);
      }).toList();
    }

    result.sort((a, b) {
      if (a.isOverdue != b.isOverdue) {
        return a.isOverdue ? -1 : 1;
      }

      return a.nextDueDate.compareTo(b.nextDueDate);
    });

    return result;
  }

  Widget _commitmentCard(GtmRecurringExpenseModel expense) {
    final color = _statusColor(expense);
    final status = expense.statusLabel;

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.event_repeat_rounded,
                  color: color,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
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
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${expense.frequencyLabel} · ${expense.paymentMethodLabel}',
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(status, color),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            gtmMoney(expense.amount, expense.currency),
            style: const TextStyle(
              color: gtmInk,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _detailLine(
            gs(context, 'Prochaine échéance',
                'Next due date', 'Tarehe inayofuata'),
            _formatDate(expense.nextDueDate),
          ),
          const SizedBox(height: 6),
          _detailLine(
            gs(context, 'Début', 'Start date', 'Tarehe ya kuanza'),
            _formatDate(expense.startDate),
          ),
          if (expense.endDate != null) ...[
            const SizedBox(height: 6),
            _detailLine(
              gs(context, 'Fin prévue', 'End date', 'Tarehe ya mwisho'),
              _formatDate(expense.endDate!),
            ),
          ],
          if (expense.hasOccurrenceLimit) ...[
            const SizedBox(height: 6),
            _detailLine(
              gs(context, 'Occurrences restantes',
                  'Remaining occurrences', 'Marudio yaliyobaki'),
              '${expense.remainingOccurrences ?? 0}',
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _smallTag(
                expense.autoGenerate
                    ? gs(context, 'Génération automatique',
                        'Auto-generation', 'Uzalishaji wa kiotomatiki')
                    : gs(context, 'Génération manuelle',
                        'Manual generation', 'Uzalishaji wa mkono'),
                expense.autoGenerate ? gtmMint : gtmSoft,
              ),
              _smallTag(
                expense.requiresApproval
                    ? gs(context, 'Approbation requise',
                        'Approval required', 'Idhini inahitajika')
                    : gs(context, 'Sans approbation',
                        'No approval required', 'Bila idhini'),
                expense.requiresApproval ? gtmAmber : gtmMint,
              ),
            ],
          ),
          if (expense.isActive || expense.isPaused) ...[
            const Divider(height: 22, color: gtmLine),
            Row(
              children: [
                if (expense.isActive)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy || expense.id == null
                          ? null
                          : () => _confirmAction(
                                expense,
                                action: 'pause',
                              ),
                      icon: const Icon(Icons.pause_rounded, size: 17),
                      label: Text(
                        gs(context, 'Mettre en pause',
                            'Pause', 'Sitisha'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: gtmAmber,
                        side: const BorderSide(color: gtmAmber),
                      ),
                    ),
                  ),
                if (expense.isPaused)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy || expense.id == null
                          ? null
                          : () => _confirmAction(
                                expense,
                                action: 'resume',
                              ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 17),
                      label: Text(
                        gs(context, 'Reprendre', 'Resume', 'Endelea'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: gtmMint,
                        side: const BorderSide(color: gtmMint),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy || expense.id == null
                        ? null
                        : () => _confirmAction(
                              expense,
                              action: 'cancel',
                            ),
                    icon: const Icon(Icons.cancel_outlined, size: 17),
                    label: Text(
                      gs(context, 'Annuler', 'Cancel', 'Ghairi'),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: gtmCoral,
                      side: const BorderSide(color: gtmCoral),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 11,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: gtmInk,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(String label, Color color) {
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

  Widget _smallTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Color _statusColor(GtmRecurringExpenseModel expense) {
    if (expense.isOverdue && expense.isActive) return gtmCoral;
    if (expense.isActive && expense.isDue) return gtmAmber;
    if (expense.isActive) return gtmMint;
    if (expense.isPaused) return gtmAmber;
    if (expense.isCompleted) return gtmSoft;
    if (expense.isCancelled) return gtmCoral;
    return gtmIris;
  }

  Map<String, double> _sumByCurrency(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    final totals = <String, double>{};

    for (final expense in expenses) {
      totals.update(
        expense.currency,
        (value) => value + expense.amount,
        ifAbsent: () => expense.amount,
      );
    }

    return totals;
  }

  Future<void> _confirmAction(
    GtmRecurringExpenseModel expense, {
    required String action,
  }) async {
    final title = action == 'pause'
        ? gs(context, 'Mettre en pause ?', 'Pause commitment?',
            'Sitisha ahadi?')
        : action == 'resume'
            ? gs(context, 'Reprendre ?', 'Resume commitment?',
                'Endelea na ahadi?')
            : gs(context, 'Annuler cet engagement ?',
                'Cancel this commitment?', 'Ghairi ahadi hii?');

    final message = action == 'pause'
        ? gs(
            context,
            'La dépense récurrente sera suspendue. Vous pourrez la reprendre plus tard.',
            'This recurring expense will be paused. You can resume it later.',
            'Matumizi haya yatasitishwa. Unaweza kuyaendeleza baadaye.',
          )
        : action == 'resume'
            ? gs(
                context,
                'La dépense récurrente redeviendra active.',
                'This recurring expense will become active again.',
                'Matumizi haya yataanza tena.',
              )
            : gs(
                context,
                'Cette action arrêtera cet engagement récurrent.',
                'This action will stop this recurring commitment.',
                'Hatua hii itasitisha ahadi hii ya mara kwa mara.',
              );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              gs(context, 'Retour', 'Back', 'Rudi'),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              gs(context, 'Confirmer', 'Confirm', 'Thibitisha'),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || expense.id == null) return;

    setState(() => _busy = true);

    try {
      final actions = ref.read(gtmRecurringExpenseActionsProvider);

      switch (action) {
        case 'pause':
          await actions.pause(expense.id!);
          break;
        case 'resume':
          await actions.resume(expense.id!);
          break;
        case 'cancel':
          await actions.cancel(expense.id!);
          break;
      }

      _invalidateRecurringProviders();

      if (mounted) {
        gtmToast(
          context,
          gs(context, 'Opération effectuée.',
              'Operation completed.', 'Operesheni imekamilika.'),
        );
      }
    } catch (error) {
      if (mounted) {
        gtmError(context, error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _invalidateRecurringProviders() {
    ref.invalidate(gtmRecurringExpensesProvider);
    ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
    ref.invalidate(gtmDueRecurringExpensesProvider);
  }

  Future<void> _refresh() async {
    _invalidateRecurringProviders();
    await ref.read(gtmRecurringExpensesProvider.future);
  }

  Widget _automationNotice() {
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
                'La génération effective des dépenses, le calcul des prochaines échéances et la mise à jour des comptes doivent être exécutés et sécurisés côté serveur. Ce centre pilote les engagements existants, mais ne crée pas lui-même les transactions.',
                'Actual expense generation, next due-date calculation and account updates must be executed and secured server-side. This center manages existing commitments but does not create transactions itself.',
                'Uzalishaji wa matumizi, hesabu ya tarehe zinazofuata na masasisho ya akaunti lazima yafanyike kwa usalama upande wa seva.',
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

  Widget _emptyState() {
    return _emptyMessage(
      gs(
        context,
        'Aucun engagement ne correspond à cette recherche.',
        'No commitments match this search.',
        'Hakuna ahadi zinazolingana na utafutaji huu.',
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
            Icons.event_available_outlined,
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
                'Impossible de charger les engagements.',
                'Unable to load commitments.',
                'Imeshindikana kupakia ahadi.',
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

class _CommitmentMetric {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _CommitmentMetric(
    this.label,
    this.value,
    this.icon,
    this.color,
  );
}
