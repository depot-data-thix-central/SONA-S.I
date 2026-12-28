// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_budget_detail_page.dart
//
// SONA S.I — Go to Market · Finance / Budgets
// Détail d'un budget : consommation, progression temporelle, workflow complet,
// alertes et historique des dépenses liées.
//
// Les montants spentAmount / committedAmount sont maintenus côté serveur
// (triggers sur gtm_expenses). Cette page est en lecture seule sur ces champs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';
import '../models/gtm_expense_model.dart';
import '../providers/gtm_budget_providers.dart';
import '../providers/gtm_expense_providers.dart';

class GtmBudgetDetailPage extends ConsumerStatefulWidget {
  const GtmBudgetDetailPage({
    super.key,
    required this.budgetId,
    this.onEdit,
    this.onOpenExpense,
  });

  final String budgetId;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onOpenExpense;

  @override
  ConsumerState<GtmBudgetDetailPage> createState() =>
      _GtmBudgetDetailPageState();
}

class _GtmBudgetDetailPageState extends ConsumerState<GtmBudgetDetailPage> {
  bool _busy = false;

  Future<void> _refresh() async {
    ref.invalidate(gtmBudgetDetailProvider(widget.budgetId));
    ref.invalidate(gtmBudgetsProvider);
    ref.invalidate(gtmActiveBudgetsProvider);
    ref.invalidate(gtmOverBudgetProvider);
    ref.invalidate(gtmBudgetSummaryProvider);
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _activate(GtmBudgetModel budget) async {
    if (!budget.canActivate) return;
    final ok = await _confirm(
      title: gs(context, 'Activer ce budget ?', 'Activate this budget?', 'Amilisha bajeti hii?'),
      content: gs(
        context,
        'Le budget passera au statut actif et commencera à contrôler les dépenses associées.',
        'The budget will become active and start controlling associated expenses.',
        'Bajeti itakuwa inayotumika na kuanza kudhibiti matumizi yanayohusiana.',
      ),
      confirmLabel: gs(context, 'Activer', 'Activate', 'Amilisha'),
      confirmColor: gtmMint,
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(gtmBudgetActionsProvider).activate(
            budgetId: budget.id!,
            shopId: budget.shopId,
          );
      if (!mounted) return;
      _toast(gs(context, 'Budget activé.', 'Budget activated.', 'Bajeti imeamilishwa.'));
      _refresh();
    });
  }

  Future<void> _complete(GtmBudgetModel budget) async {
    if (!budget.canComplete) return;
    final ok = await _confirm(
      title: gs(context, 'Clôturer ce budget ?', 'Close this budget?', 'Maliza bajeti hii?'),
      content: gs(
        context,
        'Le budget sera clôturé. Aucune nouvelle dépense ne pourra y être rattachée.',
        'The budget will be closed. No new expenses can be attached.',
        'Bajeti itafungwa. Hakuna matumizi mapya yatakayohusishwa.',
      ),
      confirmLabel: gs(context, 'Clôturer', 'Close', 'Maliza'),
      confirmColor: gtmIris,
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(gtmBudgetActionsProvider).complete(
            budgetId: budget.id!,
            shopId: budget.shopId,
          );
      if (!mounted) return;
      _toast(gs(context, 'Budget clôturé.', 'Budget closed.', 'Bajeti imefungwa.'));
      _refresh();
    });
  }

  Future<void> _archive(GtmBudgetModel budget) async {
    if (!budget.canArchive) return;
    final ok = await _confirm(
      title: gs(context, 'Archiver ce budget ?', 'Archive this budget?', 'Hifadhi bajeti hii?'),
      content: gs(
        context,
        'Le budget sera archivé et masqué des listes actives. Il pourra être restauré si besoin.',
        'The budget will be archived and hidden from active lists. It can be restored if needed.',
        'Bajeti itahifadhiwa na kufichwa kwenye orodha zinazotumika. Inaweza kurejeshwa ikiwa inahitajika.',
      ),
      confirmLabel: gs(context, 'Archiver', 'Archive', 'Hifadhi'),
      confirmColor: gtmSoft,
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(gtmBudgetActionsProvider).archive(
            budgetId: budget.id!,
            shopId: budget.shopId,
          );
      if (!mounted) return;
      _toast(gs(context, 'Budget archivé.', 'Budget archived.', 'Bajeti imehifadhiwa.'));
      Navigator.of(context).maybePop(true);
    });
  }

  Future<void> _reopen(GtmBudgetModel budget) async {
    if (!budget.canReopen) return;
    final ok = await _confirm(
      title: gs(context, 'Réactiver ce budget ?', 'Reactivate this budget?', 'Washa tena bajeti hii?'),
      content: gs(
        context,
        'Le budget redeviendra actif et pourra de nouveau contrôler les dépenses.',
        'The budget will become active again and control expenses.',
        'Bajeti itatumika tena na kudhibiti matumizi.',
      ),
      confirmLabel: gs(context, 'Réactiver', 'Reactivate', 'Washa tena'),
      confirmColor: gtmMint,
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(gtmBudgetActionsProvider).reopen(
            budgetId: budget.id!,
            shopId: budget.shopId,
          );
      if (!mounted) return;
      _toast(gs(context, 'Budget réactivé.', 'Budget reactivated.', 'Bajeti imewashwa tena.'));
      _refresh();
    });
  }

  Future<void> _deleteDraft(GtmBudgetModel budget) async {
    if (!budget.canDelete) return;
    final ok = await _confirm(
      title: gs(context, 'Supprimer ce brouillon ?', 'Delete this draft?', 'Futa rasimu hii?'),
      content: gs(
        context,
        'Cette action est irréversible. Le brouillon sera définitivement supprimé.',
        'This action is irreversible. The draft will be permanently deleted.',
        'Kitendo hiki hakiwezi kutenduliwa. Rasimu itafutwa kabisa.',
      ),
      confirmLabel: gs(context, 'Supprimer', 'Delete', 'Futa'),
      confirmColor: gtmCoral,
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(gtmBudgetActionsProvider).deleteDraft(
            budgetId: budget.id!,
            shopId: budget.shopId,
          );
      if (!mounted) return;
      _toast(gs(context, 'Brouillon supprimé.', 'Draft deleted.', 'Rasimu imefutwa.'));
      Navigator.of(context).maybePop(true);
    });
  }

  // ===========================================================================
  // DIALOGS & HELPERS
  // ===========================================================================

  Future<bool?> _confirm({
    required String title,
    required String content,
    required String confirmLabel,
    required Color confirmColor,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(content, style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) _toast(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? gtmCoral : gtmMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _fmtDateShort(DateTime d) {
    const months = [
      'Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin',
      'Juil', 'Aoû', 'Sep', 'Oct', 'Nov', 'Déc',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final budgetAsync = ref.watch(gtmBudgetDetailProvider(widget.budgetId));
    final expensesAsync = ref.watch(gtmExpensesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: gtmInk,
        elevation: 0,
        titleSpacing: 20,
        title: Text(
          gs(context, 'Détail du budget', 'Budget details', 'Maelezo ya bajeti'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: budgetAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
        error: (e, _) => _ErrorView(message: e.toString(), onRetry: _refresh),
        data: (budget) {
          if (budget == null) {
            return _NotFoundView();
          }
          return RefreshIndicator(
            color: gtmIris,
            onRefresh: _refresh,
            child: _BudgetDetailContent(
              budget: budget,
              expensesAsync: expensesAsync,
              busy: _busy,
              onEdit: widget.onEdit,
              onOpenExpense: widget.onOpenExpense,
              onActivate: () => _activate(budget),
              onComplete: () => _complete(budget),
              onArchive: () => _archive(budget),
              onReopen: () => _reopen(budget),
              onDeleteDraft: () => _deleteDraft(budget),
              formatDate: _fmtDate,
              formatDateShort: _fmtDateShort,
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// DETAIL CONTENT
// =============================================================================

class _BudgetDetailContent extends StatelessWidget {
  const _BudgetDetailContent({
    required this.budget,
    required this.expensesAsync,
    required this.busy,
    required this.onActivate,
    required this.onComplete,
    required this.onArchive,
    required this.onReopen,
    required this.onDeleteDraft,
    required this.formatDate,
    required this.formatDateShort,
    this.onEdit,
    this.onOpenExpense,
  });

  final GtmBudgetModel budget;
  final AsyncValue<List<GtmExpenseModel>> expensesAsync;
  final bool busy;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onOpenExpense;
  final VoidCallback onActivate;
  final VoidCallback onComplete;
  final VoidCallback onArchive;
  final VoidCallback onReopen;
  final VoidCallback onDeleteDraft;
  final String Function(DateTime?) formatDate;
  final String Function(DateTime) formatDateShort;

  @override
  Widget build(BuildContext context) {
    // Filtrer les dépenses liées à ce budget (par categoryId si budget catégoriel,
    // sinon toutes les dépenses dans la période du budget).
    final allExpenses = expensesAsync.valueOrNull ?? [];
    final relatedExpenses = _relatedExpenses(allExpenses);

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _HeroCard(budget: budget, formatDate: formatDate),
            const SizedBox(height: 16),

            // Temps vs consommation
            _TimeVsConsumptionCard(budget: budget),
            const SizedBox(height: 16),

            // Consommation financière
            _ConsumptionCard(budget: budget),
            const SizedBox(height: 16),

            // Alertes
            if (budget.alertEnabled || budget.shouldAlert || budget.shouldAutoComplete)
              ...[
                _AlertsSection(budget: budget, formatDate: formatDate),
                const SizedBox(height: 16),
              ],

            // Informations
            _InformationSection(budget: budget, formatDate: formatDate),
            const SizedBox(height: 16),

            // Historique des dépenses liées
            _LinkedExpensesSection(
              expenses: relatedExpenses,
              onOpenExpense: onOpenExpense,
            ),
            const SizedBox(height: 16),

            // Notes
            if ((budget.notes ?? '').trim().isNotEmpty) ...[
              _NotesCard(notes: budget.notes!),
              const SizedBox(height: 16),
            ],

            // Actions
            _ActionsSection(
              budget: budget,
              busy: busy,
              onEdit: onEdit,
              onActivate: onActivate,
              onComplete: onComplete,
              onArchive: onArchive,
              onReopen: onReopen,
              onDeleteDraft: onDeleteDraft,
            ),
          ],
        ),
        if (busy)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.15),
              child: const Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
          ),
      ],
    );
  }

  List<GtmExpenseModel> _relatedExpenses(List<GtmExpenseModel> all) {
    return all.where((e) {
      if (budget.isCategoryBudget) {
        if (e.categoryId != budget.categoryId) return false;
      }
      final d = e.expenseDate;
      if (d.isBefore(budget.startDate)) return false;
      if (d.isAfter(budget.endDate)) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
  }
}

// =============================================================================
// HERO CARD
// =============================================================================

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.budget, required this.formatDate});
  final GtmBudgetModel budget;
  final String Function(DateTime?) formatDate;

  Color _gradientStart() {
    if (budget.isOverBudget) return gtmCoral;
    if (budget.hasExceededAlertThreshold) return gtmAmber;
    if (budget.isActive) return const Color(0xFF5140A8);
    if (budget.isDraft) return const Color(0xFF6F7D8C);
    return const Color(0xFF4A5568);
  }

  Color _gradientEnd() {
    if (budget.isOverBudget) return const Color(0xFF8B2635);
    if (budget.hasExceededAlertThreshold) return const Color(0xFFB8741F);
    if (budget.isActive) return const Color(0xFF7966D5);
    if (budget.isDraft) return const Color(0xFF9AA5B4);
    return const Color(0xFF718096);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_gradientStart(), _gradientEnd()],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _gradientStart().withOpacity(0.25),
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
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _budgetIcon(budget.periodType),
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budget.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${budget.typeLabel} · ${budget.periodLabel}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(status: budget.status, label: budget.statusLabel),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            gtmMoney(budget.budgetAmount, budget.currency),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            gs(context, 'Enveloppe budgétaire', 'Budget envelope', 'Bajeti iliyopangwa'),
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined, color: Colors.white, size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${formatDate(budget.startDate)} → ${formatDate(budget.endDate)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (budget.isCurrentlyValid)
                  _MiniBadge(
                    label: gs(context, 'En cours', 'Ongoing', 'Inaendelea'),
                    color: gtmMint,
                  )
                else if (budget.hasExpired)
                  _MiniBadge(
                    label: gs(context, 'Expiré', 'Expired', 'Imeisha'),
                    color: gtmCoral,
                  )
                else
                  _MiniBadge(
                    label: gs(context, 'À venir', 'Upcoming', 'Ijao'),
                    color: gtmAmber,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _budgetIcon(String periodType) {
    switch (periodType) {
      case GtmBudgetModel.monthly:
        return Icons.calendar_month;
      case GtmBudgetModel.quarterly:
        return Icons.calendar_view_month;
      case GtmBudgetModel.yearly:
        return Icons.calendar_today;
      default:
        return Icons.date_range;
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});
  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = _color();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.25)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Color _color() {
    switch (status) {
      case GtmBudgetModel.active:
        return gtmMint;
      case GtmBudgetModel.draft:
        return gtmSoft;
      case GtmBudgetModel.completed:
        return gtmIris;
      default:
        return gtmSoft;
    }
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.25),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// =============================================================================
// TIME VS CONSUMPTION
// =============================================================================

class _TimeVsConsumptionCard extends StatelessWidget {
  const _TimeVsConsumptionCard({required this.budget});
  final GtmBudgetModel budget;

  @override
  Widget build(BuildContext context) {
    final timeProgress = budget.timeProgressPercentage;
    final spentProgress = budget.spentPercentage;
    final diff = spentProgress - timeProgress;
    final isAhead = diff > 10; // consomme > 10% de plus que le temps écoulé
    final isOnTrack = diff.abs() <= 10;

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
              const Icon(Icons.schedule, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gs(context, 'Progression temporelle', 'Time progression', 'Maendeleo ya muda'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Barre de temps
          _ProgressRow(
            label: gs(context, 'Temps écoulé', 'Time elapsed', 'Muda uliopita'),
            percent: timeProgress,
            color: gtmIris,
          ),
          const SizedBox(height: 10),

          // Barre de consommation
          _ProgressRow(
            label: gs(context, 'Budget consommé', 'Budget consumed', 'Bajeti iliyotumika'),
            percent: spentProgress,
            color: spentProgress >= 100
                ? gtmCoral
                : spentProgress >= 80
                    ? gtmAmber
                    : gtmMint,
          ),
          const SizedBox(height: 14),

          // Indicateur de rythme
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: (isAhead ? gtmCoral : isOnTrack ? gtmMint : gtmIris).withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (isAhead ? gtmCoral : isOnTrack ? gtmMint : gtmIris).withOpacity(0.25),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isAhead
                      ? Icons.trending_up
                      : isOnTrack
                          ? Icons.check_circle_outline
                          : Icons.trending_down,
                  color: isAhead ? gtmCoral : isOnTrack ? gtmMint : gtmIris,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAhead
                        ? gs(
                            context,
                            'Consommation plus rapide que prévu (+${diff.toStringAsFixed(0)}%)',
                            'Consumption faster than expected (+${diff.toStringAsFixed(0)}%)',
                            'Matumizi haraka kuliko ilivyotarajiwa (+${diff.toStringAsFixed(0)}%)',
                          )
                        : isOnTrack
                            ? gs(context, 'Rythme de consommation normal', 'Normal consumption pace', 'Kasi ya kawaida ya matumizi')
                            : gs(
                                context,
                                'Consommation en dessous du rythme (${diff.toStringAsFixed(0)}%)',
                                'Consumption below pace (${diff.toStringAsFixed(0)}%)',
                                'Matumizi chini ya kasi (${diff.toStringAsFixed(0)}%)',
                              ),
                    style: TextStyle(
                      color: isAhead ? gtmCoral : isOnTrack ? gtmMint : gtmIris,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.event, size: 13, color: gtmSoft),
              const SizedBox(width: 5),
              Text(
                budget.daysRemaining > 0
                    ? gs(
                        context,
                        '${budget.daysRemaining} jour(s) restant(s)',
                        '${budget.daysRemaining} day(s) remaining',
                        'Siku ${budget.daysRemaining} zimesalia',
                      )
                    : gs(context, 'Période terminée', 'Period ended', 'Kipindi kimeisha'),
                style: const TextStyle(fontSize: 10.5, color: gtmSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.label,
    required this.percent,
    required this.color,
  });
  final String label;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: gtmSoft, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${percent.toStringAsFixed(1)}%',
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: gtmBg,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// CONSUMPTION CARD
// =============================================================================

class _ConsumptionCard extends StatelessWidget {
  const _ConsumptionCard({required this.budget});
  final GtmBudgetModel budget;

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
          Row(
            children: [
              const Icon(Icons.pie_chart_outline, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gs(context, 'Consommation financière', 'Financial consumption', 'Matumizi ya kifedha'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _AmountRow(
            label: gs(context, 'Enveloppe', 'Envelope', 'Bajeti'),
            amount: budget.budgetAmount,
            currency: budget.currency,
            color: gtmInk,
          ),
          const SizedBox(height: 8),
          _AmountRow(
            label: gs(context, 'Déjà dépensé', 'Already spent', 'Tayari imetumika'),
            amount: budget.spentAmount,
            currency: budget.currency,
            color: gtmCoral,
          ),
          if (budget.committedAmount > 0) ...[
            const SizedBox(height: 8),
            _AmountRow(
              label: gs(context, 'Engagé (en attente)', 'Committed (pending)', 'Kimeahidiwa (kinasubiri)'),
              amount: budget.committedAmount,
              currency: budget.currency,
              color: gtmAmber,
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: gtmLine),
          const SizedBox(height: 12),
          _AmountRow(
            label: budget.availableAmount >= 0
                ? gs(context, 'Disponible', 'Available', 'Inapatikana')
                : gs(context, 'Dépassement', 'Overrun', 'Kuzidi'),
            amount: budget.availableAmount.abs(),
            currency: budget.currency,
            color: budget.availableAmount >= 0 ? gtmMint : gtmCoral,
            bold: true,
            prefix: budget.availableAmount < 0 ? '- ' : '',
          ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    required this.currency,
    required this.color,
    this.bold = false,
    this.prefix = '',
  });
  final String label;
  final double amount;
  final String currency;
  final Color color;
  final bool bold;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: bold ? gtmInk : gtmSoft,
            fontSize: 12,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        Text(
          '$prefix${gtmMoney(amount, currency)}',
          style: TextStyle(
            color: color,
            fontSize: bold ? 14 : 12,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// ALERTS SECTION
// =============================================================================

class _AlertsSection extends StatelessWidget {
  const _AlertsSection({required this.budget, required this.formatDate});
  final GtmBudgetModel budget;
  final String Function(DateTime?) formatDate;

  @override
  Widget build(BuildContext context) {
    final alerts = <_AlertItem>[];

    if (budget.isOverBudget) {
      alerts.add(_AlertItem(
        icon: Icons.error_outline,
        color: gtmCoral,
        title: gs(context, 'Budget dépassé', 'Budget exceeded', 'Bajeti imezidi'),
        description: gs(
          context,
          'Les dépenses ont dépassé l\'enveloppe de ${gtmMoney(budget.budgetAmount, budget.currency)}.',
          'Expenses exceeded the ${gtmMoney(budget.budgetAmount, budget.currency)} envelope.',
          'Matumizi yamezidi bajeti ya ${gtmMoney(budget.budgetAmount, budget.currency)}.',
        ),
      ));
    } else if (budget.hasExceededAlertThreshold) {
      alerts.add(_AlertItem(
        icon: Icons.warning_amber_rounded,
        color: gtmAmber,
        title: gs(context, 'Seuil d\'alerte atteint', 'Alert threshold reached', 'Kiwango cha tahadhari kimefikiwa'),
        description: gs(
          context,
          '${budget.totalUsagePercentage.toStringAsFixed(1)}% consommé (seuil : ${budget.alertThreshold.toStringAsFixed(0)}%).',
          '${budget.totalUsagePercentage.toStringAsFixed(1)}% consumed (threshold: ${budget.alertThreshold.toStringAsFixed(0)}%).',
          '${budget.totalUsagePercentage.toStringAsFixed(1)}% imetumika (kiwango: ${budget.alertThreshold.toStringAsFixed(0)}%).',
        ),
      ));
    }

    if (budget.shouldAutoComplete && !budget.isCompleted) {
      alerts.add(_AlertItem(
        icon: Icons.schedule,
        color: gtmIris,
        title: gs(context, 'Clôture automatique possible', 'Auto-close available', 'Kufunga kiotomatiki kunawezekana'),
        description: gs(
          context,
          'La période est terminée. Vous pouvez clôturer ce budget.',
          'The period has ended. You can close this budget.',
          'Kipindi kimeisha. Unaweza kufunga bajeti hii.',
        ),
      ));
    }

    if (alerts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.notifications_active_outlined, color: gtmAmber, size: 18),
            const SizedBox(width: 8),
            Text(
              gs(context, 'Alertes', 'Alerts', 'Tahadhari'),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...alerts.map((a) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _AlertCard(item: a),
            )),
      ],
    );
  }
}

class _AlertItem {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  const _AlertItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.item});
  final _AlertItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: item.color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: item.color.withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, color: item.color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    color: item.color,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.description,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 11,
                    height: 1.4,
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

// =============================================================================
// INFORMATION SECTION
// =============================================================================

class _InformationSection extends StatelessWidget {
  const _InformationSection({required this.budget, required this.formatDate});
  final GtmBudgetModel budget;
  final String Function(DateTime?) formatDate;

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
          Row(
            children: [
              const Icon(Icons.info_outline, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Text(
                gs(context, 'Informations', 'Information', 'Taarifa'),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _InfoRow(
            label: gs(context, 'Type', 'Type', 'Aina'),
            value: budget.typeLabel,
          ),
          _InfoRow(
            label: gs(context, 'Période', 'Period', 'Kipindi'),
            value: budget.periodLabel,
          ),
          _InfoRow(
            label: gs(context, 'Statut', 'Status', 'Hali'),
            value: budget.statusLabel,
          ),
          _InfoRow(
            label: gs(context, 'Devise', 'Currency', 'Sarafu'),
            value: budget.currency,
          ),
          if (budget.departmentName != null)
            _InfoRow(
              label: gs(context, 'Département', 'Department', 'Idara'),
              value: budget.departmentName!,
            ),
          _InfoRow(
            label: gs(context, 'Alertes', 'Alerts', 'Tahadhari'),
            value: budget.alertEnabled
                ? gs(context, 'Activées (${budget.alertThreshold.toStringAsFixed(0)}%)', 'Enabled (${budget.alertThreshold.toStringAsFixed(0)}%)', 'Zimewashwa (${budget.alertThreshold.toStringAsFixed(0)}%)')
                : gs(context, 'Désactivées', 'Disabled', 'Zimezimwa'),
          ),
          _InfoRow(
            label: gs(context, 'Créé le', 'Created on', 'Imeundwa'),
            value: formatDate(budget.createdAt),
          ),
          if (budget.updatedAt != null)
            _InfoRow(
              label: gs(context, 'Mis à jour', 'Updated', 'Imesasishwa'),
              value: formatDate(budget.updatedAt),
            ),
          if (budget.completedAt != null)
            _InfoRow(
              label: gs(context, 'Clôturé le', 'Closed on', 'Imefungwa'),
              value: formatDate(budget.completedAt),
            ),
          if (budget.archivedAt != null)
            _InfoRow(
              label: gs(context, 'Archivé le', 'Archived on', 'Imehifadhiwa'),
              value: formatDate(budget.archivedAt),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(color: gtmSoft, fontSize: 12),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: gtmInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// LINKED EXPENSES
// =============================================================================

class _LinkedExpensesSection extends StatelessWidget {
  const _LinkedExpensesSection({
    required this.expenses,
    this.onOpenExpense,
  });
  final List<GtmExpenseModel> expenses;
  final ValueChanged<String>? onOpenExpense;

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
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  gs(context, 'Dépenses liées', 'Linked expenses', 'Matumizi yanayohusiana'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: gtmIris.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${expenses.length}',
                  style: const TextStyle(
                    color: gtmIris,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (expenses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  gs(context, 'Aucune dépense liée à ce budget.', 'No expenses linked to this budget.', 'Hakuna matumizi yanayohusiana na bajeti hii.'),
                  style: const TextStyle(color: gtmSoft, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            ...expenses.take(5).map(
                  (e) => _ExpenseMiniTile(
                    expense: e,
                    onTap: e.id != null && onOpenExpense != null
                        ? () => onOpenExpense!(e.id!)
                        : null,
                  ),
                ),
          if (expenses.length > 5)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  '+ ${expenses.length - 5} autre(s) dépense(s)',
                  style: const TextStyle(color: gtmSoft, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExpenseMiniTile extends StatelessWidget {
  const _ExpenseMiniTile({required this.expense, this.onTap});
  final GtmExpenseModel expense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = expense.isPaid
        ? gtmMint
        : expense.isOverdue
            ? gtmCoral
            : gtmAmber;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: gtmBg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.receipt_outlined, color: color, size: 16),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${expense.approvalLabel} · ${expense.paymentLabel}',
                    style: const TextStyle(color: gtmSoft, fontSize: 10),
                  ),
                ],
              ),
            ),
            Text(
              gtmMoney(expense.effectiveTotal, expense.currency),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// NOTES
// =============================================================================

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.notes});
  final String notes;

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
          Row(
            children: [
              const Icon(Icons.sticky_note_2_outlined, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Text(
                gs(context, 'Notes', 'Notes', 'Maelezo'),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            notes,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// ACTIONS SECTION
// =============================================================================

class _ActionsSection extends StatelessWidget {
  const _ActionsSection({
    required this.budget,
    required this.busy,
    required this.onActivate,
    required this.onComplete,
    required this.onArchive,
    required this.onReopen,
    required this.onDeleteDraft,
    this.onEdit,
  });

  final GtmBudgetModel budget;
  final bool busy;
  final VoidCallback? onEdit;
  final VoidCallback onActivate;
  final VoidCallback onComplete;
  final VoidCallback onArchive;
  final VoidCallback onReopen;
  final VoidCallback onDeleteDraft;

  @override
  Widget build(BuildContext context) {
    final canEdit = budget.canEditMetadata && !budget.isArchived;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.bolt_rounded, color: gtmIris, size: 18),
            const SizedBox(width: 8),
            Text(
              gs(context, 'Actions', 'Actions', 'Vitendo'),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Modifier
        if (canEdit && onEdit != null)
          _ActionButton(
            label: gs(context, 'Modifier le budget', 'Edit budget', 'Hariri bajeti'),
            icon: Icons.edit_outlined,
            color: gtmIris,
            onPressed: busy ? null : onEdit,
          ),

        // Workflow actions par statut
        if (budget.canActivate) ...[
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Activer le budget', 'Activate budget', 'Amilisha bajeti'),
            icon: Icons.play_circle_outline,
            color: gtmMint,
            onPressed: busy ? null : onActivate,
          ),
        ],
        if (budget.canComplete) ...[
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Clôturer le budget', 'Close budget', 'Funga bajeti'),
            icon: Icons.check_circle_outline,
            color: gtmIris,
            onPressed: busy ? null : onComplete,
          ),
        ],
        if (budget.canArchive) ...[
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Archiver', 'Archive', 'Hifadhi'),
            icon: Icons.archive_outlined,
            color: gtmSoft,
            onPressed: busy ? null : onArchive,
            outlined: true,
          ),
        ],
        if (budget.canReopen) ...[
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Réactiver', 'Reactivate', 'Washa tena'),
            icon: Icons.replay_outlined,
            color: gtmMint,
            onPressed: busy ? null : onReopen,
            outlined: true,
          ),
        ],
        if (budget.canDelete) ...[
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Supprimer le brouillon', 'Delete draft', 'Futa rasimu'),
            icon: Icons.delete_outline,
            color: gtmCoral,
            onPressed: busy ? null : onDeleteDraft,
            outlined: true,
          ),
        ],
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.outlined = false,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: outlined
          ? OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withOpacity(0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            )
          : FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
    );
  }
}

// =============================================================================
// ERROR & NOT FOUND
// =============================================================================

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
            const Icon(Icons.cloud_off_rounded, color: gtmCoral, size: 42),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Impossible de charger ce budget.', 'Unable to load this budget.', 'Imeshindikana kupakia bajeti hii.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmSoft, fontSize: 11),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFoundView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.pie_chart_outline, color: gtmSoft, size: 46),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Budget introuvable.', 'Budget not found.', 'Bajeti haipatikani.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              gs(
                context,
                'Ce budget a peut-être été supprimé ou vous n\'y avez pas accès.',
                'This budget may have been deleted or you don\'t have access.',
                'Bajeti hii inaweza kuwa imefutwa au huna ufikiaji.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmSoft, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(gs(context, 'Retour', 'Back', 'Rudi')),
            ),
          ],
        ),
      ),
    );
  }
}
