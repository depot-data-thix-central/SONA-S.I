
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_recurring_expenses_page.dart
//
// NYIKA IA — Go to Market · Recurring Expenses
// Liste, filtres, navigation et gestion des dépenses récurrentes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_recurring_expense_model.dart';
import '../providers/gtm_recurring_expense_providers.dart';
import '../widgets/gtm_recurring_expense_card.dart';
import 'gtm_recurring_expense_detail_page.dart';
import 'gtm_recurring_expense_form_page.dart';

class GtmRecurringExpensesPage extends ConsumerStatefulWidget {
  const GtmRecurringExpensesPage({super.key});

  @override
  ConsumerState<GtmRecurringExpensesPage> createState() =>
      _GtmRecurringExpensesPageState();
}

class _GtmRecurringExpensesPageState
    extends ConsumerState<GtmRecurringExpensesPage> {
  String _filter = 'all';
  String _search = '';

  List<GtmRecurringExpenseModel> _filterExpenses(
    List<GtmRecurringExpenseModel> expenses,
  ) {
    return expenses.where((expense) {
      final matchesStatus = switch (_filter) {
        'active' => expense.isActive,
        'paused' => expense.isPaused,
        'completed' => expense.isCompleted,
        'cancelled' => expense.isCancelled,
        _ => true,
      };

      final query = _search.trim().toLowerCase();
      final matchesSearch = query.isEmpty ||
          expense.name.toLowerCase().contains(query) ||
          (expense.description ?? '').toLowerCase().contains(query) ||
          expense.reference.toLowerCase().contains(query);

      return matchesStatus && matchesSearch;
    }).toList();
  }

  Future<void> _changeStatus(
    GtmRecurringExpenseModel expense,
    String status,
  ) async {
    final id = expense.id;
    if (id == null || id.isEmpty) return;

    final shopAsync = ref.read(gtmShopProvider);

    await shopAsync.when(
      data: (shop) async {
        final shopId = shop['id']?.toString();
        if (shopId == null || shopId.isEmpty) return;

        try {
          await gtmDb
              .from('gtm_recurring_expenses')
              .update({
                'status': status,
                'auto_generate': status == 'active'
                    ? expense.autoGenerate
                    : false,
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .eq('id', id)
              .eq('shop_id', shopId);

          if (!mounted) return;

          ref.invalidate(gtmRecurringExpensesProvider);
          ref.invalidate(gtmRecurringExpenseDetailProvider(id));
          ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
          ref.invalidate(gtmDueRecurringExpensesProvider);

          _showMessage(
            status == 'active'
                ? 'Récurrence reprise.'
                : status == 'paused'
                    ? 'Récurrence mise en pause.'
                    : 'Récurrence annulée.',
          );
        } catch (error) {
          if (!mounted) return;
          _showMessage('Impossible de modifier cette récurrence.');
        }
      },
      loading: () async {
        if (mounted) {
          _showMessage('Chargement de la boutique...');
        }
      },
      error: (error, stackTrace) async {
        if (mounted) {
          _showMessage('Impossible de récupérer la boutique.');
        }
      },
    );
  }

  Future<void> _confirmCancel(
    GtmRecurringExpenseModel expense,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Annuler la récurrence ?'),
        content: Text(
          'La dépense récurrente « ${expense.name} » ne sera plus générée automatiquement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: gtmCoral,
            ),
            child: const Text('Annuler la récurrence'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _changeStatus(expense, 'cancelled');
    }
  }

  void _openForm([GtmRecurringExpenseModel? expense]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GtmRecurringExpenseFormPage(
          recurringExpense: expense?.toJson(),
        ),
      ),
    ).then((_) {
      ref.invalidate(gtmRecurringExpensesProvider);
      ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
    });
  }

  void _openDetail(GtmRecurringExpenseModel expense) {
    final id = expense.id;
    if (id == null || id.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GtmRecurringExpenseDetailPage(
          recurringExpenseId: id,
          initialData: expense.toJson(),
        ),
      ),
    ).then((_) {
      ref.invalidate(gtmRecurringExpensesProvider);
      ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () {
              ref.invalidate(gtmRecurringExpensesProvider);
              ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nouvelle récurrence',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: expensesAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: gtmIris),
          ),
          error: (error, stackTrace) => _ErrorState(
            message: 'Impossible de charger les dépenses récurrentes.',
            onRetry: () => ref.invalidate(gtmRecurringExpensesProvider),
          ),
          data: (expenses) {
            final filtered = _filterExpenses(expenses);

            return RefreshIndicator(
              color: gtmIris,
              onRefresh: () async {
                ref.invalidate(gtmRecurringExpensesProvider);
                ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
                await ref.read(gtmRecurringExpensesProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  _Overview(
                    expenses: expenses,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    onChanged: (value) {
                      setState(() => _search = value);
                    },
                    decoration: InputDecoration(
                      hintText: 'Rechercher une dépense...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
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
                        borderSide: const BorderSide(
                          color: gtmIris,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _FilterBar(
                    selected: _filter,
                    onChanged: (value) {
                      setState(() => _filter = value);
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Vos récurrences',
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
                    _EmptyState(
                      hasExpenses: expenses.isNotEmpty,
                      onCreate: () => _openForm(),
                    )
                  else
                    ...filtered.map(
                      (expense) => GtmRecurringExpenseCard(
                        expense: expense,
                        onTap: () => _openDetail(expense),
                        onEdit: () => _openForm(expense),
                        onPause: () => _changeStatus(expense, 'paused'),
                        onResume: () => _changeStatus(expense, 'active'),
                        onCancel: () => _confirmCancel(expense),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.expenses});

  final List<GtmRecurringExpenseModel> expenses;

  @override
  Widget build(BuildContext context) {
    final active = expenses.where((e) => e.isActive).length;
    final paused = expenses.where((e) => e.isPaused).length;
    final completed = expenses.where((e) => e.isCompleted).length;
    final overdue = expenses.where((e) => e.isOverdue).length;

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
          childAspectRatio: 1.8,
          children: [
            _MetricTile(
              label: 'Actives',
              value: '$active',
              icon: Icons.autorenew_rounded,
              color: gtmMint,
            ),
            _MetricTile(
              label: 'En pause',
              value: '$paused',
              icon: Icons.pause_circle_outline_rounded,
              color: gtmAmber,
            ),
            _MetricTile(
              label: 'Terminées',
              value: '$completed',
              icon: Icons.check_circle_outline_rounded,
              color: gtmIris,
            ),
            _MetricTile(
              label: 'En retard',
              value: '$overdue',
              icon: Icons.warning_amber_rounded,
              color: gtmCoral,
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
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
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 10),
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
                  label,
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

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  static const _filters = [
    ('all', 'Toutes'),
    ('active', 'Actives'),
    ('paused', 'En pause'),
    ('completed', 'Terminées'),
    ('cancelled', 'Annulées'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.map((filter) {
          final isSelected = selected == filter.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter.$2),
              selected: isSelected,
              onSelected: (_) => onChanged(filter.$1),
              selectedColor: gtmIris.withValues(alpha: 0.13),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected ? gtmIris : gtmLine,
              ),
              labelStyle: TextStyle(
                color: isSelected ? gtmIris : gtmSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              showCheckmark: false,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasExpenses,
    required this.onCreate,
  });

  final bool hasExpenses;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Icon(
            hasExpenses
                ? Icons.search_off_rounded
                : Icons.event_repeat_rounded,
            size: 42,
            color: gtmSoft,
          ),
          const SizedBox(height: 12),
          Text(
            hasExpenses
                ? 'Aucun résultat'
                : 'Aucune dépense récurrente',
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasExpenses
                ? 'Essayez un autre filtre ou une autre recherche.'
                : 'Créez une récurrence pour suivre vos dépenses périodiques.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 13,
            ),
          ),
          if (!hasExpenses) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Créer une récurrence'),
              style: FilledButton.styleFrom(
                backgroundColor: gtmIris,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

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
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: gtmCoral,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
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
