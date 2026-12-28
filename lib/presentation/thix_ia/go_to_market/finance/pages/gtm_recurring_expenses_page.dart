
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_recurring_expenses_page.dart
// SONA S.I — Go to Market · Recurring Expenses

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';

class GtmRecurringExpensesPage extends ConsumerStatefulWidget {
  const GtmRecurringExpensesPage({super.key});

  @override
  ConsumerState<GtmRecurringExpensesPage> createState() =>
      _GtmRecurringExpensesPageState();
}

class _GtmRecurringExpensesPageState
    extends ConsumerState<GtmRecurringExpensesPage> {
  String _filter = 'all';
  bool _processing = false;

  Future<List<Row_>> _loadExpenses(String shopId) async {
    final response = await gtmDb
        .from('gtm_recurring_expenses')
        .select()
        .eq('shop_id', shopId)
        .order('next_due_date', ascending: true);

    return (response as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(gtmShopProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(
            context,
            'Dépenses récurrentes',
            'Recurring expenses',
            'Matumizi ya mara kwa mara',
          ),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: shopAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: gtmIris),
        ),
        error: (error, stack) => _errorView(error),
        data: (shop) {
          if (shop == null || shop['id'] == null) {
            return _emptyShop();
          }

          final shopId = shop['id'].toString();

          return FutureBuilder<List<Row_>>(
            future: _loadExpenses(shopId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: gtmIris),
                );
              }

              if (snapshot.hasError) {
                return _errorView(snapshot.error!);
              }

              final expenses = snapshot.data ?? [];
              return _buildContent(shopId, expenses);
            },
          );
        },
      ),
    );
  }

  Widget _buildContent(String shopId, List<Row_> expenses) {
    final activeCount =
        expenses.where((e) => e['status'] == 'active').length;
    final pausedCount =
        expenses.where((e) => e['status'] == 'paused').length;
    final completedCount =
        expenses.where((e) => e['status'] == 'completed').length;

    final filtered = expenses.where((expense) {
      if (_filter == 'all') return true;
      return expense['status'] == _filter;
    }).toList();

    return RefreshIndicator(
      color: gtmIris,
      onRefresh: () async {
        setState(() {});
        await _loadExpenses(shopId);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        children: [
          _summary(
            total: expenses.length,
            active: activeCount,
            paused: pausedCount,
            completed: completedCount,
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  gs(
                    context,
                    'Vos récurrences',
                    'Your recurring expenses',
                    'Matumizi yako ya mara kwa mara',
                  ),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${filtered.length}',
                style: const TextStyle(
                  color: gtmIris,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _filters(),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            _emptyList()
          else
            ...filtered.map(
              (expense) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RecurringExpenseCard(
                  expense: expense,
                  processing: _processing,
                  onToggle: () => _toggleStatus(expense, shopId),
                ),
              ),
            ),
          const SizedBox(height: 12),
          _informationCard(),
        ],
      ),
    );
  }

  Widget _summary({
    required int total,
    required int active,
    required int paused,
    required int completed,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [gtmIris, gtmIris.withOpacity(.82)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(21),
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
                        'Total des récurrences',
                        'Total recurring expenses',
                        'Jumla ya matumizi ya mara kwa mara',
                      ),
                      style: TextStyle(
                        color: Colors.white.withOpacity(.85),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '$total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 31,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      gs(
                        context,
                        'Charges programmées',
                        'Scheduled expenses',
                        'Matumizi yaliyopangwa',
                      ),
                      style: TextStyle(
                        color: Colors.white.withOpacity(.8),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 57,
                height: 57,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.15),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.autorenew_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _metric(
                gs(context, 'Actives', 'Active', 'Hai'),
                active,
                gtmMint,
                Icons.play_circle_outline_rounded,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _metric(
                gs(context, 'En pause', 'Paused', 'Yamesitishwa'),
                paused,
                gtmAmber,
                Icons.pause_circle_outline_rounded,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _metric(
                gs(context, 'Terminées', 'Completed', 'Yamekamilika'),
                completed,
                gtmSoft,
                Icons.check_circle_outline_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metric(
    String label,
    int value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(11),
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
            '$value',
            style: const TextStyle(
              color: gtmInk,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final filters = [
      ('all', gs(context, 'Toutes', 'All', 'Yote')),
      ('active', gs(context, 'Actives', 'Active', 'Hai')),
      ('paused', gs(context, 'En pause', 'Paused', 'Yamesitishwa')),
      ('completed', gs(context, 'Terminées', 'Completed', 'Yamekamilika')),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((item) {
          final selected = _filter == item.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(25),
              onTap: () => setState(() => _filter = item.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? gtmIris.withOpacity(.10)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: selected ? gtmIris : gtmLine,
                  ),
                ),
                child: Text(
                  item.$2,
                  style: TextStyle(
                    color: selected ? gtmIris : gtmSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _toggleStatus(Row_ expense, String shopId) async {
    if (_processing) return;

    final id = expense['id']?.toString();
    final currentStatus = expense['status']?.toString();

    if (id == null || currentStatus == null) return;

    if (currentStatus != 'active' && currentStatus != 'paused') return;

    final nextStatus =
        currentStatus == 'active' ? 'paused' : 'active';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          gs(context, 'Confirmation', 'Confirmation', 'Uthibitisho'),
        ),
        content: Text(
          nextStatus == 'paused'
              ? gs(
                  context,
                  'Mettre cette récurrence en pause ?',
                  'Pause this recurring expense?',
                  'Sitisha matumizi haya ya mara kwa mara?',
                )
              : gs(
                  context,
                  'Réactiver cette récurrence ?',
                  'Resume this recurring expense?',
                  'Washa tena matumizi haya ya mara kwa mara?',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: gtmIris),
            child: Text(gs(context, 'Confirmer', 'Confirm', 'Thibitisha')),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _processing = true);

    try {
      await gtmDb
          .from('gtm_recurring_expenses')
          .update({
            'status': nextStatus,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id)
          .eq('shop_id', shopId);

      if (!mounted) return;

      gtmToast(
        context,
        nextStatus == 'paused'
            ? gs(context, 'Récurrence mise en pause.', 'Recurring expense paused.', 'Matumizi yamesitishwa.')
            : gs(context, 'Récurrence réactivée.', 'Recurring expense resumed.', 'Matumizi yamewashwa tena.'),
      );

      setState(() {});
    } catch (error) {
      if (mounted) gtmError(context, error);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Widget _emptyList() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.autorenew_rounded,
            color: gtmSoft,
            size: 39,
          ),
          const SizedBox(height: 12),
          Text(
            gs(
              context,
              'Aucune récurrence trouvée',
              'No recurring expenses found',
              'Hakuna matumizi ya mara kwa mara yaliyopatikana',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            gs(
              context,
              'Les dépenses récurrentes apparaîtront ici.',
              'Your recurring expenses will appear here.',
              'Matumizi yako ya mara kwa mara yataonekana hapa.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _informationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(.06),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmIris.withOpacity(.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: gtmIris,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Les dépenses récurrentes permettent de programmer des charges périodiques. La création des dépenses et leur génération automatique seront gérées par les prochains écrans et traitements serveur.',
                'Recurring expenses let you schedule periodic costs. Expense creation and automatic generation will be handled by the upcoming screens and server processes.',
                'Matumizi ya mara kwa mara hukuwezesha kupanga gharama za vipindi. Uundaji wa matumizi na utengenezaji wa kiotomatiki utashughulikiwa na kurasa na mifumo ya seva itakayofuata.',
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

  Widget _errorView(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: gtmCoral,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              gs(
                context,
                'Impossible de charger les dépenses récurrentes.',
                'Unable to load recurring expenses.',
                'Imeshindikana kupakia matumizi ya mara kwa mara.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 10,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => setState(() {}),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
              style: FilledButton.styleFrom(backgroundColor: gtmIris),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyShop() {
    return Center(
      child: Text(
        gs(
          context,
          'Aucune boutique active.',
          'No active shop.',
          'Hakuna duka linalotumika.',
        ),
        style: const TextStyle(color: gtmSoft),
      ),
    );
  }
}

class _RecurringExpenseCard extends StatelessWidget {
  final Row_ expense;
  final bool processing;
  final VoidCallback onToggle;

  const _RecurringExpenseCard({
    required this.expense,
    required this.processing,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final status = expense['status']?.toString() ?? 'unknown';
    final active = status == 'active';
    final paused = status == 'paused';

    final color = active
        ? gtmMint
        : paused
            ? gtmAmber
            : gtmSoft;

    final title = expense['name']?.toString() ??
        expense['title']?.toString() ??
        gs(context, 'Dépense récurrente', 'Recurring expense', 'Matumizi ya mara kwa mara');

    final amount = expense['amount'];
    final currency = expense['currency']?.toString() ?? 'USD';

    final frequency = expense['frequency']?.toString() ?? 'monthly';
    final interval = expense['interval'] ?? 1;

    final nextDue = expense['next_due_date']?.toString();
    final paymentMethod = expense['payment_method']?.toString();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: gtmIris.withOpacity(.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.autorenew_rounded,
                  color: gtmIris,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: gtmInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _frequencyLabel(context, frequency, interval),
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(context, status),
                  style: TextStyle(
                    color: color,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Montant prévu', 'Scheduled amount', 'Kiasi kilichopangwa'),
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${gtmMoney(amount, currency)} $currency',
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (active || paused)
                OutlinedButton.icon(
                  onPressed: processing ? null : onToggle,
                  icon: Icon(
                    active
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 16,
                  ),
                  label: Text(
                    active
                        ? gs(context, 'Pause', 'Pause', 'Sitisha')
                        : gs(context, 'Reprendre', 'Resume', 'Endelea'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: active ? gtmAmber : gtmMint,
                    side: BorderSide(
                      color: active ? gtmAmber : gtmMint,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: gtmLine),
          const SizedBox(height: 11),
          Row(
            children: [
              const Icon(
                Icons.event_available_outlined,
                color: gtmSoft,
                size: 15,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${gs(context, 'Prochaine échéance', 'Next due date', 'Tarehe inayofuata')}: ${_formatDate(nextDue)}',
                  style: const TextStyle(
                    color: gtmSoft,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (paymentMethod != null && paymentMethod.isNotEmpty) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                const Icon(
                  Icons.payment_rounded,
                  color: gtmSoft,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  _paymentLabel(context, paymentMethod),
                  style: const TextStyle(
                    color: gtmSoft,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
          if (expense['auto_generate'] == true) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                const Icon(
                  Icons.auto_mode_rounded,
                  color: gtmMint,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  gs(
                    context,
                    'Génération automatique activée',
                    'Automatic generation enabled',
                    'Utengenezaji wa kiotomatiki umewashwa',
                  ),
                  style: const TextStyle(
                    color: gtmMint,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _frequencyLabel(
    BuildContext context,
    String frequency,
    Object interval,
  ) {
    final count = int.tryParse(interval.toString()) ?? 1;

    switch (frequency) {
      case 'daily':
        return count == 1
            ? gs(context, 'Chaque jour', 'Every day', 'Kila siku')
            : gs(context, 'Tous les $count jours', 'Every $count days', 'Kila siku $count');
      case 'weekly':
        return count == 1
            ? gs(context, 'Chaque semaine', 'Every week', 'Kila wiki')
            : gs(context, 'Toutes les $count semaines', 'Every $count weeks', 'Kila wiki $count');
      case 'quarterly':
        return gs(context, 'Chaque trimestre', 'Every quarter', 'Kila robo mwaka');
      case 'yearly':
        return gs(context, 'Chaque année', 'Every year', 'Kila mwaka');
      case 'custom':
        return gs(context, 'Fréquence personnalisée', 'Custom frequency', 'Marudio maalum');
      default:
        return count == 1
            ? gs(context, 'Chaque mois', 'Every month', 'Kila mwezi')
            : gs(context, 'Tous les $count mois', 'Every $count months', 'Kila miezi $count');
    }
  }

  static String _statusLabel(BuildContext context, String status) {
    switch (status) {
      case 'active':
        return gs(context, 'Active', 'Active', 'Hai');
      case 'paused':
        return gs(context, 'En pause', 'Paused', 'Imesitishwa');
      case 'completed':
        return gs(context, 'Terminée', 'Completed', 'Imekamilika');
      case 'cancelled':
        return gs(context, 'Annulée', 'Cancelled', 'Imefutwa');
      default:
        return status;
    }
  }

  static String _paymentLabel(BuildContext context, String method) {
    switch (method) {
      case 'cash':
        return gs(context, 'Espèces', 'Cash', 'Pesa taslimu');
      case 'bank_transfer':
        return gs(context, 'Virement bancaire', 'Bank transfer', 'Uhamisho wa benki');
      case 'mobile_money':
        return gs(context, 'Mobile Money', 'Mobile money', 'Pesa kwa simu');
      case 'card':
        return gs(context, 'Carte', 'Card', 'Kadi');
      case 'cheque':
        return gs(context, 'Chèque', 'Cheque', 'Hundi');
      default:
        return method;
    }
  }

  static String _formatDate(String? value) {
    if (value == null || value.isEmpty) return '—';

    final date = DateTime.tryParse(value);
    if (date == null) return '—';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }
}
