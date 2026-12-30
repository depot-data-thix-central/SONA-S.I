// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_expenses_center_page.dart
//
// NYIKA IA — Go to Market · Finance Expenses Center
// Dépenses, approbations, paiements, alertes, analyses et export.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../providers/gtm_expense_providers.dart';

// À vérifier : doit correspondre à la valeur « payée » de votre base.
const String _paymentPaid = 'paid';
const int _pageSize = 30;

const Map<String, String> _paymentMethods = {
  'cash': 'Espèces',
  'bank_transfer': 'Virement bancaire',
  'mobile_money': 'Mobile Money',
  'card': 'Carte',
  'cheque': 'Chèque',
  'other': 'Autre',
};

String _fmtDate(DateTime? value) {
  if (value == null) return 'Non définie';
  final d = value.toLocal();
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String _nowIso() => DateTime.now().toUtc().toIso8601String();

bool _isCommitted(GtmExpenseModel e) => !e.isDraft && !_isRejected(e);

bool _isRejected(GtmExpenseModel e) =>
    e.approvalStatus == GtmExpenseModel.approvalRejected;

bool _isApproved(GtmExpenseModel e) =>
    e.approvalStatus == GtmExpenseModel.approvalApproved;

bool _isOverdue(GtmExpenseModel e) =>
    !e.isPaid &&
    _isCommitted(e) &&
    e.dueDate != null &&
    _day(e.dueDate!).isBefore(_day(DateTime.now()));

bool _isDueSoon(GtmExpenseModel e) {
  if (e.isPaid || !_isCommitted(e) || e.dueDate == null) return false;
  final days = _day(e.dueDate!).difference(_day(DateTime.now())).inDays;
  return days >= 0 && days <= 7;
}

Map<String, double> _sumByCurrency(Iterable<GtmExpenseModel> items) {
  final totals = <String, double>{};
  for (final e in items) {
    totals[e.currency] = (totals[e.currency] ?? 0) + e.effectiveTotal;
  }
  return totals;
}

String _totalsLabel(Iterable<GtmExpenseModel> items) {
  final totals = _sumByCurrency(items);
  if (totals.isEmpty) return gtmMoney(0.0, 'USD');
  return totals.entries.map((t) => gtmMoney(t.value, t.key)).join('\n');
}

(String, Color) _statusOf(GtmExpenseModel e) {
  switch (e.approvalStatus) {
    case GtmExpenseModel.approvalApproved:
      return ('Approuvée', gtmMint);
    case GtmExpenseModel.approvalRejected:
      return ('Rejetée', gtmCoral);
    case GtmExpenseModel.approvalDraft:
      return ('Brouillon', gtmSoft);
    default:
      return ('En attente', gtmAmber);
  }
}

class GtmFinanceExpensesCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceExpensesCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceExpensesCenterPage> createState() =>
      _GtmFinanceExpensesCenterPageState();
}

class _GtmFinanceExpensesCenterPageState
    extends ConsumerState<GtmFinanceExpensesCenterPage> {
  final _searchController = TextEditingController();
  final Set<String> _selected = {};

  String _filter = 'all';
  String _search = '';
  String _period = 'all';
  String _sort = 'date_desc';
  String? _categoryId;
  DateTimeRange? _range;
  int _visible = _pageSize;
  bool _busy = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmExpenseCountProvider);
    ref.invalidate(_expenseCategoriesProvider);
    try {
      await ref.read(gtmExpensesProvider.future);
    } catch (_) {
      // L'état d'erreur est affiché par la page.
    }
  }

  void _setView(VoidCallback change) {
    setState(() {
      change();
      _visible = _pageSize;
      _selected.clear();
    });
  }

  bool _inPeriod(DateTime date) {
    final d = _day(date.toLocal());
    final now = DateTime.now();
    switch (_period) {
      case 'month':
        return d.year == now.year && d.month == now.month;
      case 'last_month':
        final last = DateTime(now.year, now.month - 1);
        return d.year == last.year && d.month == last.month;
      case 'year':
        return d.year == now.year;
      case 'custom':
        final r = _range;
        if (r == null) return true;
        return !d.isBefore(_day(r.start)) && !d.isAfter(_day(r.end));
      default:
        return true;
    }
  }

  /// Période + catégorie (base des indicateurs et analyses).
  List<GtmExpenseModel> _scope(List<GtmExpenseModel> all) => all
      .where((e) =>
          _inPeriod(e.expenseDate) &&
          (_categoryId == null || e.categoryId == _categoryId))
      .toList();

  List<GtmExpenseModel> _filtered(
    List<GtmExpenseModel> scope,
    Map<String, String> categories,
  ) {
    final query = _search.trim().toLowerCase();

    final result = scope.where((e) {
      final matchesStatus = switch (_filter) {
        'pending' => e.isPending,
        'approved' => _isApproved(e),
        'rejected' => _isRejected(e),
        'draft' => e.isDraft,
        'paid' => e.isPaid,
        'unpaid' => !e.isPaid && _isCommitted(e),
        'overdue' => _isOverdue(e),
        'soon' => _isDueSoon(e),
        'recurring' => e.isRecurring,
        'no_receipt' => (e.attachmentUrl ?? '').trim().isEmpty,
        _ => true,
      };
      if (!matchesStatus) return false;
      if (query.isEmpty) return true;

      return [
        e.title,
        e.description,
        e.supplierName,
        e.reference,
        e.notes,
        categories[e.categoryId],
      ].any((v) => (v ?? '').toLowerCase().contains(query));
    }).toList();

    result.sort((a, b) => switch (_sort) {
          'date_asc' => a.expenseDate.compareTo(b.expenseDate),
          'amount_desc' => b.effectiveTotal.compareTo(a.effectiveTotal),
          'amount_asc' => a.effectiveTotal.compareTo(b.effectiveTotal),
          'due' => (a.dueDate ?? DateTime(2200))
              .compareTo(b.dueDate ?? DateTime(2200)),
          _ => b.expenseDate.compareTo(a.expenseDate),
        });

    return result;
  }

  Future<String> _shopId() async {
    final shop = await ref.read(gtmShopProvider.future);
    final id = shop['id']?.toString();
    if (id == null || id.isEmpty) throw Exception('Boutique introuvable.');
    return id;
  }

  /// Retourne false si aucune ligne n'a réellement été modifiée.
  Future<bool> _update(
    GtmExpenseModel expense,
    Map<String, dynamic> values, {
    String? requiredStatus,
  }) async {
    final id = expense.id;
    if (id == null || id.isEmpty) return false;

    var query = gtmDb
        .from('gtm_expenses')
        .update({...values, 'updated_at': _nowIso()})
        .eq('id', id)
        .eq('shop_id', await _shopId());

    if (requiredStatus != null) {
      query = query.eq('approval_status', requiredStatus);
    }

    final rows = await query.select('id');
    return rows.isNotEmpty;
  }

  Future<void> _run(
    List<GtmExpenseModel> items,
    Map<String, dynamic> values, {
    String? requiredStatus,
    required String success,
  }) async {
    if (_busy || items.isEmpty) {
      if (items.isEmpty) _message('Aucune dépense éligible.');
      return;
    }
    setState(() => _busy = true);

    var done = 0;
    for (final item in items) {
      try {
        if (await _update(item, values, requiredStatus: requiredStatus)) {
          done++;
        }
      } catch (error) {
        debugPrint('GTM expense update: $error');
      }
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _selected.clear();
    });
    await _refresh();

    final failed = items.length - done;
    _message(failed == 0
        ? '$success ($done)'
        : '$done réussie(s), $failed échec(s). Vérifiez vos droits.');
  }

  Future<bool> _confirm(String title, String body) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _approve(List<GtmExpenseModel> items) async {
    final eligible = items.where((e) => e.isPending).toList();
    if (eligible.isNotEmpty &&
        !await _confirm(
          'Approuver ${eligible.length} dépense(s) ?',
          _totalsLabel(eligible),
        )) {
      return;
    }
    await _run(
      eligible,
      {
        'approval_status': GtmExpenseModel.approvalApproved,
        'approved_by': gtmDb.auth.currentUser?.id,
        'approved_at': _nowIso(),
        'rejected_reason': null,
      },
      requiredStatus: GtmExpenseModel.approvalPending,
      success: 'Approbation effectuée',
    );
  }

  Future<void> _reject(List<GtmExpenseModel> items) async {
    final eligible = items.where((e) => e.isPending).toList();
    if (eligible.isEmpty) {
      _message('Aucune dépense en attente.');
      return;
    }

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _TextPromptDialog(
        title: 'Motif du rejet',
        label: 'Motif (obligatoire)',
        action: 'Rejeter',
        maxLines: 3,
      ),
    );
    if (reason == null || !mounted) return;

    await _run(
      eligible,
      {
        'approval_status': GtmExpenseModel.approvalRejected,
        'rejected_reason': reason,
        'approved_by': gtmDb.auth.currentUser?.id,
        'approved_at': _nowIso(),
      },
      requiredStatus: GtmExpenseModel.approvalPending,
      success: 'Rejet effectué',
    );
  }

  Future<void> _markPaid(List<GtmExpenseModel> items) async {
    final eligible = items.where((e) => _isApproved(e) && !e.isPaid).toList();
    if (eligible.isNotEmpty &&
        !await _confirm(
          'Marquer ${eligible.length} dépense(s) comme payée(s) ?',
          _totalsLabel(eligible),
        )) {
      return;
    }
    await _run(
      eligible,
      {'payment_status': _paymentPaid},
      requiredStatus: GtmExpenseModel.approvalApproved,
      success: 'Paiement enregistré',
    );
  }

  Future<void> _cancelPayment(GtmExpenseModel e) async {
    if (!await _confirm('Annuler le paiement ?', e.title)) return;
    await _run(
      [e],
      {'payment_status': GtmExpenseModel.paymentUnpaid},
      success: 'Paiement annulé',
    );
  }

  Future<void> _submit(GtmExpenseModel e) => _run(
        [e],
        {
          'approval_status': GtmExpenseModel.approvalPending,
          'rejected_reason': null,
          'approved_by': null,
          'approved_at': null,
        },
        success: 'Dépense soumise',
      );

  Future<void> _delete(GtmExpenseModel e) async {
    final id = e.id;
    if (id == null || !e.isDraft) return;
    if (!await _confirm('Supprimer le brouillon ?', e.title)) return;

    try {
      final rows = await gtmDb
          .from('gtm_expenses')
          .delete()
          .eq('id', id)
          .eq('shop_id', await _shopId())
          .eq('approval_status', GtmExpenseModel.approvalDraft)
          .select('id');

      if (!mounted) return;
      await _refresh();
      _message(rows.isEmpty ? 'Suppression refusée.' : 'Brouillon supprimé.');
    } catch (_) {
      _message('Impossible de supprimer ce brouillon.');
    }
  }

  Future<void> _openForm([
    GtmExpenseModel? expense,
    bool duplicate = false,
  ]) async {
    if (expense != null && expense.isPaid && !duplicate) {
      _message('Annulez d’abord le paiement avant de modifier.');
      return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExpenseFormSheet(
        expense: expense,
        duplicate: duplicate,
        existing: ref.read(gtmExpensesProvider).valueOrNull ?? const [],
      ),
    );

    if (saved == true && mounted) {
      await _refresh();
      _message('Dépense enregistrée.');
    }
  }

  Future<void> _openSheet(Widget child) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (_) => child,
      );

  Future<void> _copy(String text, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: text));
    _message(confirmation);
  }

  Future<void> _exportCsv(
    List<GtmExpenseModel> items,
    Map<String, String> categories,
  ) async {
    if (items.isEmpty) {
      _message('Rien à exporter.');
      return;
    }

    String cell(Object? value) {
      var text = (value ?? '').toString();
      // Protection contre l'injection de formules dans les tableurs.
      if (RegExp(r'^[=+\-@]').hasMatch(text)) text = "'$text";
      return '"${text.replaceAll('"', '""')}"';
    }

    final rows = <List<Object?>>[
      [
        'Date', 'Intitulé', 'Catégorie', 'Fournisseur', 'Référence',
        'Montant HT', 'Taxes', 'Total', 'Devise', 'Statut', 'Paiement',
        'Échéance',
      ],
      for (final e in items)
        [
          _fmtDate(e.expenseDate),
          e.title,
          categories[e.categoryId],
          e.supplierName,
          e.reference,
          e.amount,
          e.taxAmount,
          e.effectiveTotal,
          e.currency,
          _statusOf(e).$1,
          e.isPaid ? 'Payée' : 'Non payée',
          e.dueDate == null ? '' : _fmtDate(e.dueDate),
        ],
    ];

    await _copy(
      rows.map((r) => r.map(cell).join(';')).join('\n'),
      'CSV de ${items.length} ligne(s) copié. Collez-le dans un tableur.',
    );
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _range,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    _setView(() {
      _range = picked;
      _period = 'custom';
    });
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(value),
        behavior: SnackBarBehavior.floating,
      ));
  }

  void _toggle(GtmExpenseModel e) {
    final id = e.id;
    if (id == null) return;
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _action(
    String action,
    GtmExpenseModel e,
    Map<String, String> categories,
  ) {
    switch (action) {
      case 'detail':
        _openSheet(_ExpenseDetail(
          expense: e,
          category: categories[e.categoryId],
          onCopyLink: () =>
              _copy(e.attachmentUrl ?? '', 'Lien du justificatif copié.'),
        ));
      case 'edit':
        _openForm(e);
      case 'duplicate':
        _openForm(e, true);
      case 'submit':
        _submit(e);
      case 'approve':
        _approve([e]);
      case 'reject':
        _reject([e]);
      case 'pay':
        _markPaid([e]);
      case 'unpay':
        _cancelPayment(e);
      case 'delete':
        _delete(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmExpensesProvider);
    final categoryRows =
        ref.watch(_expenseCategoriesProvider).valueOrNull ?? const [];
    final categories = <String, String>{
      for (final c in categoryRows)
        c['id'].toString(): c['name']?.toString() ?? 'Catégorie',
    };

    final all = expensesAsync.valueOrNull ?? const <GtmExpenseModel>[];
    final scope = _scope(all);
    final filtered = _filtered(scope, categories);
    final selection =
        filtered.where((e) => _selected.contains(e.id)).toList();

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          selection.isEmpty
              ? 'Dépenses'
              : '${selection.length} sélectionnée(s)',
          style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w900),
        ),
        actions: selection.isEmpty
            ? [
                IconButton(
                  tooltip: 'Analyses',
                  onPressed: () => _openSheet(_ExpenseAnalytics(
                    expenses: scope,
                    all: all,
                    categories: categories,
                  )),
                  icon: const Icon(Icons.insights_rounded, color: gtmInk),
                ),
                IconButton(
                  tooltip: 'Exporter en CSV',
                  onPressed: () => _exportCsv(filtered, categories),
                  icon: const Icon(Icons.ios_share_rounded, color: gtmInk),
                ),
                IconButton(
                  tooltip: 'Catégories',
                  onPressed: () async {
                    await _openSheet(const _ExpenseCategoriesSheet());
                    if (mounted) await _refresh();
                  },
                  icon: const Icon(Icons.category_outlined, color: gtmInk),
                ),
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, color: gtmInk),
                ),
              ]
            : [
                IconButton(
                  tooltip: 'Tout sélectionner',
                  onPressed: () => setState(() => _selected.addAll(
                      filtered.map((e) => e.id).whereType<String>())),
                  icon: const Icon(Icons.select_all_rounded, color: gtmInk),
                ),
                IconButton(
                  tooltip: 'Approuver',
                  onPressed: _busy ? null : () => _approve(selection),
                  icon: const Icon(Icons.check_circle_outline,
                      color: gtmMint),
                ),
                IconButton(
                  tooltip: 'Rejeter',
                  onPressed: _busy ? null : () => _reject(selection),
                  icon: const Icon(Icons.cancel_outlined, color: gtmCoral),
                ),
                IconButton(
                  tooltip: 'Marquer payées',
                  onPressed: _busy ? null : () => _markPaid(selection),
                  icon: const Icon(Icons.payments_outlined, color: gtmIris),
                ),
                IconButton(
                  tooltip: 'Annuler la sélection',
                  onPressed: () => setState(_selected.clear),
                  icon: const Icon(Icons.close_rounded, color: gtmInk),
                ),
              ],
      ),
      floatingActionButton: selection.isNotEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: gtmIris,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nouvelle dépense'),
            ),
      body: SafeArea(
        child: expensesAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: gtmIris),
          ),
          error: (_, __) => Center(
            child: OutlinedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.cloud_off_rounded, color: gtmCoral),
              label: const Text('Chargement impossible. Réessayer'),
            ),
          ),
          data: (_) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: RefreshIndicator(
                color: gtmIris,
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                  children: [
                    if (_busy) const LinearProgressIndicator(color: gtmIris),
                    _chips(
                      const {
                        'all': 'Tout',
                        'month': 'Ce mois',
                        'last_month': 'Mois dernier',
                        'year': 'Cette année',
                        'custom': 'Personnalisé',
                      },
                      _period,
                      (value) => value == 'custom'
                          ? _pickRange()
                          : _setView(() => _period = value),
                    ),
                    const SizedBox(height: 12),
                    _ExpenseOverview(
                      expenses: scope,
                      onFilter: (value) => _setView(() => _filter = value),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => _setView(() => _search = v),
                      decoration: InputDecoration(
                        hintText: 'Titre, fournisseur, référence...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  _setView(() => _search = '');
                                },
                              ),
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: gtmLine),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: gtmIris),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _chips(
                      const {
                        'all': 'Toutes',
                        'pending': 'En attente',
                        'approved': 'Approuvées',
                        'rejected': 'Rejetées',
                        'draft': 'Brouillons',
                        'unpaid': 'Non payées',
                        'paid': 'Payées',
                        'overdue': 'En retard',
                        'soon': 'Sous 7 jours',
                        'recurring': 'Récurrentes',
                        'no_receipt': 'Sans justificatif',
                      },
                      _filter,
                      (v) => _setView(() => _filter = v),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DropdownButton<String?>(
                          value: categories.containsKey(_categoryId)
                              ? _categoryId
                              : null,
                          underline: const SizedBox.shrink(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Toutes catégories'),
                            ),
                            for (final c in categories.entries)
                              DropdownMenuItem<String?>(
                                value: c.key,
                                child: Text(c.value),
                              ),
                          ],
                          onChanged: (v) => _setView(() => _categoryId = v),
                        ),
                        DropdownButton<String>(
                          value: _sort,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                                value: 'date_desc',
                                child: Text('Plus récentes')),
                            DropdownMenuItem(
                                value: 'date_asc',
                                child: Text('Plus anciennes')),
                            DropdownMenuItem(
                                value: 'amount_desc',
                                child: Text('Montant décroissant')),
                            DropdownMenuItem(
                                value: 'amount_asc',
                                child: Text('Montant croissant')),
                            DropdownMenuItem(
                                value: 'due', child: Text('Échéance')),
                          ],
                          onChanged: (v) {
                            if (v != null) _setView(() => _sort = v);
                          },
                        ),
                        Text(
                          '${filtered.length} résultat(s)',
                          style: const TextStyle(color: gtmSoft, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Aucune dépense trouvée.\nModifiez vos filtres.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: gtmSoft),
                        ),
                      ),
                    for (final e in filtered.take(_visible))
                      _ExpenseCard(
                        key: ValueKey(e.id),
                        expense: e,
                        category: categories[e.categoryId],
                        selected: _selected.contains(e.id),
                        onTap: () => _selected.isEmpty
                            ? _action('detail', e, categories)
                            : _toggle(e),
                        onLongPress: () => _toggle(e),
                        onAction: (a) => _action(a, e, categories),
                      ),
                    if (filtered.length > _visible)
                      TextButton(
                        onPressed: () =>
                            setState(() => _visible += _pageSize),
                        child: Text(
                          'Afficher plus (${filtered.length - _visible})',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chips(
    Map<String, String> options,
    String selected,
    ValueChanged<String> onChanged,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in options.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(option.value),
                selected: selected == option.key,
                onSelected: (_) => onChanged(option.key),
                showCheckmark: false,
                backgroundColor: Colors.white,
                selectedColor: gtmIris.withValues(alpha: 0.13),
                side: BorderSide(
                  color: selected == option.key ? gtmIris : gtmLine,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// VUE D'ENSEMBLE
// -----------------------------------------------------------------------------

class _ExpenseOverview extends StatelessWidget {
  const _ExpenseOverview({required this.expenses, required this.onFilter});

  final List<GtmExpenseModel> expenses;
  final ValueChanged<String> onFilter;

  @override
  Widget build(BuildContext context) {
    final committed = expenses.where(_isCommitted).toList();
    final unpaid = committed.where((e) => !e.isPaid).toList();
    final overdue = expenses.where(_isOverdue).toList();
    final soon = expenses.where(_isDueSoon).length;
    final pending = expenses.where((e) => e.isPending).length;

    final metrics = [
      ('pending', 'En attente', pending, Icons.hourglass_top_rounded, gtmAmber),
      ('unpaid', 'Non payées', unpaid.length, Icons.payments_outlined, gtmIris),
      ('overdue', 'En retard', overdue.length, Icons.warning_amber_rounded,
          gtmCoral),
      ('soon', 'Sous 7 jours', soon, Icons.event_outlined, gtmMint),
    ];

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [gtmIris, Color(0xFF343B88)],
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total engagé (hors brouillons et rejets)',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                _totalsLabel(committed),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Reste à payer : '
                '${_totalsLabel(unpaid).replaceAll('\n', ' · ')}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth > 650 ? 4 : 2;
            final width = (box.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final m in metrics)
                  SizedBox(
                    width: width,
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: gtmLine),
                      ),
                      child: ListTile(
                        dense: true,
                        onTap: () => onFilter(m.$1),
                        leading: Icon(m.$4, color: m.$5, size: 21),
                        title: Text(
                          '${m.$3}',
                          style: const TextStyle(
                            color: gtmInk,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        subtitle: Text(m.$2, maxLines: 1),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// CARTE ET DÉTAIL
// -----------------------------------------------------------------------------

class _ExpenseCard extends StatelessWidget {
  const _ExpenseCard({
    super.key,
    required this.expense,
    required this.category,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onAction,
  });

  final GtmExpenseModel expense;
  final String? category;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final (label, color) = _statusOf(e);
    final overdue = _isOverdue(e);
    final actions = <String, String>{
      'detail': 'Voir le détail',
      if (!e.isPaid) 'edit': 'Modifier',
      'duplicate': 'Dupliquer',
      if (e.isDraft || _isRejected(e)) 'submit': 'Soumettre',
      if (e.isPending) 'approve': 'Approuver',
      if (e.isPending) 'reject': 'Rejeter',
      if (_isApproved(e) && !e.isPaid) 'pay': 'Marquer payée',
      if (e.isPaid) 'unpay': 'Annuler le paiement',
      if (e.isDraft) 'delete': 'Supprimer',
    };

    return Card(
      elevation: 0,
      color: selected ? gtmIris.withValues(alpha: 0.08) : Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected
              ? gtmIris
              : overdue
                  ? gtmCoral
                  : gtmLine,
        ),
      ),
      child: ListTile(
        onTap: onTap,
        onLongPress: onLongPress,
        contentPadding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        title: Text(
          e.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w800),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                _fmtDate(e.expenseDate),
                if (category != null) category!,
                if ((e.supplierName ?? '').isNotEmpty) e.supplierName!,
              ].join(' · '),
              style: const TextStyle(color: gtmSoft, fontSize: 11),
            ),
            const SizedBox(height: 5),
            Text(
              gtmMoney(e.effectiveTotal, e.currency),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _Badge(label, color),
                _Badge(
                  e.isPaid ? 'Payée' : 'Non payée',
                  e.isPaid ? gtmMint : gtmSoft,
                ),
                if (overdue) const _Badge('En retard', gtmCoral),
                if (e.isRecurring) const _Badge('Récurrente', gtmIris),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: onAction,
          itemBuilder: (_) => [
            for (final a in actions.entries)
              PopupMenuItem(value: a.key, child: Text(a.value)),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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

class _ExpenseDetail extends StatelessWidget {
  const _ExpenseDetail({
    required this.expense,
    required this.category,
    required this.onCopyLink,
  });

  final GtmExpenseModel expense;
  final String? category;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final rows = <String, String?>{
      'Montant': gtmMoney(e.amount, e.currency),
      'Taxes / frais': gtmMoney(e.taxAmount, e.currency),
      'Total': gtmMoney(e.effectiveTotal, e.currency),
      'Statut': _statusOf(e).$1,
      'Paiement': e.isPaid ? 'Payée' : 'Non payée',
      'Mode': _paymentMethods[e.paymentMethod] ?? e.paymentMethod,
      'Date': _fmtDate(e.expenseDate),
      'Échéance': _fmtDate(e.dueDate),
      'Catégorie': category,
      'Fournisseur': e.supplierName,
      'Référence': e.reference,
      'Description': e.description,
      'Notes': e.notes,
    };

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            e.title,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          for (final row in rows.entries)
            if ((row.value ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(row.key,
                          style: const TextStyle(color: gtmSoft)),
                    ),
                    Expanded(
                      child: SelectableText(
                        row.value!,
                        style: const TextStyle(color: gtmInk),
                      ),
                    ),
                  ],
                ),
              ),
          if ((e.attachmentUrl ?? '').trim().isNotEmpty)
            OutlinedButton.icon(
              onPressed: onCopyLink,
              icon: const Icon(Icons.attach_file_rounded),
              label: const Text('Copier le lien du justificatif'),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ANALYSES
// -----------------------------------------------------------------------------

class _ExpenseAnalytics extends StatefulWidget {
  const _ExpenseAnalytics({
    required this.expenses,
    required this.all,
    required this.categories,
  });

  final List<GtmExpenseModel> expenses;
  final List<GtmExpenseModel> all;
  final Map<String, String> categories;

  @override
  State<_ExpenseAnalytics> createState() => _ExpenseAnalyticsState();
}

class _ExpenseAnalyticsState extends State<_ExpenseAnalytics> {
  String? _currency;

  @override
  Widget build(BuildContext context) {
    final currencies =
        widget.all.map((e) => e.currency).toSet().toList()..sort();
    if (currencies.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Aucune donnée à analyser.')),
      );
    }
    final currency = _currency ?? currencies.first;

    bool match(GtmExpenseModel e) =>
        e.currency == currency && _isCommitted(e);

    final byCategory = <String, double>{};
    final bySupplier = <String, double>{};
    for (final e in widget.expenses.where(match)) {
      final category = widget.categories[e.categoryId] ?? 'Sans catégorie';
      byCategory[category] = (byCategory[category] ?? 0) + e.effectiveTotal;
      final supplier = (e.supplierName ?? '').trim();
      if (supplier.isNotEmpty) {
        bySupplier[supplier] =
            (bySupplier[supplier] ?? 0) + e.effectiveTotal;
      }
    }

    final now = DateTime.now();
    final trend = <String, double>{};
    for (var i = 5; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i);
      trend['${month.month.toString().padLeft(2, '0')}/${month.year}'] =
          widget.all.where((e) {
        final d = e.expenseDate.toLocal();
        return match(e) && d.year == month.year && d.month == month.month;
      }).fold<double>(0, (sum, e) => sum + e.effectiveTotal);
    }

    List<MapEntry<String, double>> top(Map<String, double> map) =>
        (map.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(6)
            .toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final c in currencies)
                ChoiceChip(
                  label: Text(c),
                  selected: c == currency,
                  onSelected: (_) => setState(() => _currency = c),
                ),
            ],
          ),
          ..._section('6 derniers mois', trend.entries.toList(), currency),
          ..._section('Par catégorie', top(byCategory), currency),
          ..._section('Principaux fournisseurs', top(bySupplier), currency),
        ],
      ),
    );
  }

  List<Widget> _section(
    String title,
    List<MapEntry<String, double>> data,
    String currency,
  ) {
    final max = data.fold<double>(0, (m, e) => e.value > m ? e.value : m);

    return [
      const SizedBox(height: 20),
      Text(
        title,
        style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w900),
      ),
      if (data.isEmpty)
        const Text('Aucune donnée.', style: TextStyle(color: gtmSoft)),
      for (final entry in data) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: Text(entry.key)),
            Text(gtmMoney(entry.value, currency)),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: max <= 0 ? 0 : entry.value / max,
          minHeight: 7,
          color: gtmIris,
          backgroundColor: gtmLine,
          borderRadius: BorderRadius.circular(8),
        ),
      ],
    ];
  }
}

// -----------------------------------------------------------------------------
// FORMULAIRE
// -----------------------------------------------------------------------------

class _ExpenseFormSheet extends ConsumerStatefulWidget {
  const _ExpenseFormSheet({
    required this.expense,
    required this.duplicate,
    required this.existing,
  });

  final GtmExpenseModel? expense;
  final bool duplicate;
  final List<GtmExpenseModel> existing;

  @override
  ConsumerState<_ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends ConsumerState<_ExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _c = {};

  DateTime _date = DateTime.now();
  DateTime? _dueDate;
  String? _categoryId;
  String _method = 'cash';
  String _status = GtmExpenseModel.approvalPending;
  bool _recurring = false;
  bool _saving = false;

  bool get _editing => widget.expense != null && !widget.duplicate;

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    final values = <String, String>{
      'title': e?.title ?? '',
      'description': e?.description ?? '',
      'amount': e?.amount.toString() ?? '',
      'tax': e?.taxAmount.toString() ?? '0',
      'currency': e?.currency ?? 'USD',
      'supplier': e?.supplierName ?? '',
      'reference': widget.duplicate ? '' : e?.reference ?? '',
      'attachment': widget.duplicate ? '' : e?.attachmentUrl ?? '',
      'notes': e?.notes ?? '',
    };
    for (final v in values.entries) {
      _c[v.key] = TextEditingController(text: v.value);
    }

    if (e == null) return;
    _categoryId = e.categoryId;
    _method = e.paymentMethod;
    _recurring = e.isRecurring;

    if (widget.duplicate) {
      _status = GtmExpenseModel.approvalDraft;
    } else {
      _date = e.expenseDate;
      _dueDate = e.dueDate;
      _status = e.isDraft
          ? GtmExpenseModel.approvalDraft
          : GtmExpenseModel.approvalPending;
    }
  }

  @override
  void dispose() {
    for (final controller in _c.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _c[key]!.text.trim();

  String? _optional(String key) => _text(key).isEmpty ? null : _text(key);

  double _number(String key) => double.tryParse(
        _text(key).replaceAll(' ', '').replaceAll(',', '.'),
      ) ??
      0;

  Future<void> _pickDate({required bool due}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: due ? (_dueDate ?? _date) : _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => due ? _dueDate = picked : _date = picked);
  }

  Future<bool> _alert(String message, {bool confirm = false}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          if (confirm)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vérifier'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirm ? 'Enregistrer quand même' : 'Compris'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    if (_dueDate != null && _day(_dueDate!).isBefore(_day(_date))) {
      await _alert('L’échéance précède la date de la dépense.');
      return;
    }

    final amount = _number('amount');
    final tax = _number('tax');
    final currency = _text('currency').toUpperCase();
    final reference = _text('reference').toLowerCase();
    final supplier = _text('supplier').toLowerCase();

    final isDuplicate = reference.isNotEmpty &&
        widget.existing.any((e) =>
            (!_editing || e.id != widget.expense!.id) &&
            (e.reference ?? '').trim().toLowerCase() == reference &&
            (e.supplierName ?? '').trim().toLowerCase() == supplier);

    if (isDuplicate &&
        !await _alert(
          'Une dépense porte déjà cette référence pour ce fournisseur.',
          confirm: true,
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _saving = true);

    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();
      final userId = gtmDb.auth.currentUser?.id;
      if (shopId == null || shopId.isEmpty || userId == null) {
        throw Exception('Boutique ou utilisateur introuvable.');
      }

      final data = <String, dynamic>{
        'title': _text('title'),
        'description': _optional('description'),
        'amount': amount,
        'tax_amount': tax,
        'total_amount': amount + tax,
        'currency': currency,
        'expense_date': _date.toIso8601String().split('T').first,
        'due_date': _dueDate?.toIso8601String().split('T').first,
        'category_id': _categoryId,
        'supplier_name': _optional('supplier'),
        'reference': _optional('reference'),
        'payment_method': _method,
        'approval_status': _status,
        'is_recurring': _recurring,
        'attachment_url': _optional('attachment'),
        'notes': _optional('notes'),
        'updated_at': _nowIso(),
      };

      if (_editing) {
        // Toute modification exige une nouvelle validation.
        final rows = await gtmDb
            .from('gtm_expenses')
            .update({
              ...data,
              'approved_by': null,
              'approved_at': null,
              'rejected_reason': null,
            })
            .eq('id', widget.expense!.id!)
            .eq('shop_id', shopId)
            .select('id');
        if (rows.isEmpty) throw Exception('Modification refusée.');
      } else {
        await gtmDb.from('gtm_expenses').insert({
          ...data,
          'shop_id': shopId,
          'owner_id': userId,
          'payment_status': GtmExpenseModel.paymentUnpaid,
          'created_at': _nowIso(),
        });
      }

      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      debugPrint('GTM expense save: $error');
      if (mounted) {
        setState(() => _saving = false);
        await _alert('Impossible d’enregistrer cette dépense.');
      }
    }
  }

  Widget _field(
    String key,
    String label, {
    bool required = false,
    bool numeric = false,
    int maxLines = 1,
    String? Function(String)? check,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _c[key],
        maxLines: maxLines,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        onChanged: numeric || key == 'currency'
            ? (_) => setState(() {})
            : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          final text = (value ?? '').trim();
          if (text.isEmpty) {
            return required ? 'Ce champ est obligatoire.' : null;
          }
          if (numeric) {
            final n = double.tryParse(
              text.replaceAll(' ', '').replaceAll(',', '.'),
            );
            if (n == null || !n.isFinite || n < 0) {
              return 'Montant invalide.';
            }
          }
          return check?.call(text);
        },
      ),
    );
  }

  Widget _dateField(String label, DateTime? value, bool due) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(_fmtDate(value)),
      onTap: () => _pickDate(due: due),
      trailing: due && value != null
          ? IconButton(
              onPressed: () => setState(() => _dueDate = null),
              icon: const Icon(Icons.close_rounded),
            )
          : const Icon(Icons.calendar_month_outlined),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(_expenseCategoriesProvider).valueOrNull ?? const [];
    final methods = {
      ..._paymentMethods,
      if (!_paymentMethods.containsKey(_method)) _method: _method,
    };
    final needsRevalidation = _editing &&
        (_isApproved(widget.expense!) || _isRejected(widget.expense!));

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _editing ? 'Modifier la dépense' : 'Nouvelle dépense',
                        style: const TextStyle(
                          color: gtmInk,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                if (needsRevalidation)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'La modification annule la décision précédente.',
                      style: TextStyle(color: gtmAmber),
                    ),
                  ),
                _field('title', 'Intitulé', required: true),
                _field('description', 'Description', maxLines: 2),
                _field(
                  'amount',
                  'Montant',
                  required: true,
                  numeric: true,
                  check: (_) => _number('amount') <= 0
                      ? 'Le montant doit dépasser 0.'
                      : null,
                ),
                _field(
                  'currency',
                  'Devise (USD, CDF...)',
                  required: true,
                  check: (v) => RegExp(r'^[A-Za-z]{3}$').hasMatch(v)
                      ? null
                      : 'Code à 3 lettres.',
                ),
                _field('tax', 'Taxes / frais', numeric: true),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Total : ${gtmMoney(
                      _number('amount') + _number('tax'),
                      _text('currency').toUpperCase(),
                    )}',
                    style: const TextStyle(
                      color: gtmInk,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                DropdownButtonFormField<String?>(
                  value: categories.any(
                    (c) => c['id']?.toString() == _categoryId,
                  )
                      ? _categoryId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Catégorie',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sans catégorie'),
                    ),
                    for (final c in categories)
                      DropdownMenuItem<String?>(
                        value: c['id']?.toString(),
                        child: Text(c['name']?.toString() ?? 'Catégorie'),
                      ),
                  ],
                  // Conserve la catégorie tant que la liste n'est pas chargée.
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                _field('supplier', 'Fournisseur / bénéficiaire'),
                _field('reference', 'Référence / facture'),
                _dateField('Date de la dépense', _date, false),
                _dateField('Date limite de paiement', _dueDate, true),
                DropdownButtonFormField<String>(
                  value: _method,
                  decoration: const InputDecoration(
                    labelText: 'Mode de paiement',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final m in methods.entries)
                      DropdownMenuItem(value: m.key, child: Text(m.value)),
                  ],
                  onChanged: (v) => setState(() => _method = v ?? _method),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _status,
                  decoration: const InputDecoration(
                    labelText: 'Statut',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: GtmExpenseModel.approvalDraft,
                      child: Text('Brouillon'),
                    ),
                    DropdownMenuItem(
                      value: GtmExpenseModel.approvalPending,
                      child: Text('En attente'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _status = v ?? _status),
                ),
                const SizedBox(height: 12),
                _field(
                  'attachment',
                  'Lien du justificatif',
                  check: (v) {
                    final uri = Uri.tryParse(v);
                    return uri != null &&
                            uri.scheme == 'https' &&
                            uri.host.isNotEmpty
                        ? null
                        : 'Entrez un lien https valide.';
                  },
                ),
                _field('notes', 'Notes internes', maxLines: 3),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _recurring,
                  activeColor: gtmIris,
                  title: const Text('Dépense récurrente'),
                  onChanged: (v) => setState(() => _recurring = v),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label:
                      Text(_saving ? 'Enregistrement...' : 'Enregistrer'),
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// CATÉGORIES
// -----------------------------------------------------------------------------

final _expenseCategoriesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);
  final shopId = shop['id']?.toString();
  if (shopId == null || shopId.isEmpty) return [];

  final rows = await gtmDb
      .from('gtm_expense_categories')
      .select()
      .eq('shop_id', shopId)
      .eq('is_active', true)
      .order('sort_order', ascending: true);

  return List<Map<String, dynamic>>.from(rows);
});

class _ExpenseCategoriesSheet extends ConsumerStatefulWidget {
  const _ExpenseCategoriesSheet();

  @override
  ConsumerState<_ExpenseCategoriesSheet> createState() =>
      _ExpenseCategoriesSheetState();
}

class _ExpenseCategoriesSheetState
    extends ConsumerState<_ExpenseCategoriesSheet> {
  bool _saving = false;
  String? _error;

  Future<void> _write(Future<void> Function(String shopId) action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();
      if (shopId == null) throw Exception('Boutique introuvable.');
      await action(shopId);
      if (mounted) ref.invalidate(_expenseCategoriesProvider);
    } catch (_) {
      if (mounted) setState(() => _error = 'Opération impossible.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _add() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _TextPromptDialog(
        title: 'Nouvelle catégorie',
        label: 'Nom',
        action: 'Créer',
      ),
    );
    if (name == null || !mounted) return;

    await _write((shopId) async {
      await gtmDb.from('gtm_expense_categories').insert({
        'shop_id': shopId,
        'owner_id': gtmDb.auth.currentUser!.id,
        'name': name,
        'is_system': false,
        'is_active': true,
        'sort_order': 100,
        'created_at': _nowIso(),
        'updated_at': _nowIso(),
      });
    });
  }

  Future<void> _deactivate(String id) => _write((shopId) async {
        await gtmDb
            .from('gtm_expense_categories')
            .update({'is_active': false, 'updated_at': _nowIso()})
            .eq('id', id)
            .eq('shop_id', shopId);
      });

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_expenseCategoriesProvider);

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        children: [
          const Text(
            'Catégories de dépenses',
            style: TextStyle(
              color: gtmInk,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: gtmCoral)),
          Expanded(
            child: async.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: gtmIris),
              ),
              error: (_, __) => const Center(
                child: Text('Impossible de charger les catégories.'),
              ),
              data: (categories) => ListView(
                children: [
                  for (final c in categories)
                    ListTile(
                      leading: const Icon(Icons.category_outlined,
                          color: gtmIris),
                      title: Text(c['name']?.toString() ?? 'Catégorie'),
                      trailing: c['is_system'] == true
                          ? const Icon(Icons.lock_outline_rounded, size: 18)
                          : IconButton(
                              tooltip: 'Désactiver',
                              onPressed: _saving
                                  ? null
                                  : () => _deactivate(c['id'].toString()),
                              icon: const Icon(Icons.remove_circle_outline,
                                  color: gtmCoral),
                            ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: _saving ? null : _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajouter une catégorie'),
              style: FilledButton.styleFrom(
                backgroundColor: gtmIris,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DIALOGUE DE SAISIE
// -----------------------------------------------------------------------------

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.action,
    this.maxLines = 1,
  });

  final String title;
  final String label;
  final String action;
  final int maxLines;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: widget.maxLines,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: widget.label,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Retour'),
        ),
        FilledButton(
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.action),
        ),
      ],
    );
  }
}
