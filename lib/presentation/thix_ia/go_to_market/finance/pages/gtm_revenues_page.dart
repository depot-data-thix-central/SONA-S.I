// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_revenues_page.dart
//
// SONA S.I — Go to Market · Finance / Revenues
// Gestion des revenus : création, workflow (reçu/annulé), paiements, historique.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../gtm_core.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmRevenuesPage extends ConsumerStatefulWidget {
  const GtmRevenuesPage({
    super.key,
    this.onCreateRevenue,
    this.onOpenRevenue,
  });

  final VoidCallback? onCreateRevenue;
  final ValueChanged<GtmRevenueModel>? onOpenRevenue;

  @override
  ConsumerState<GtmRevenuesPage> createState() => _GtmRevenuesPageState();
}

class _GtmRevenuesPageState extends ConsumerState<GtmRevenuesPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  String _statusFilter = 'all';
  String _typeFilter = 'all';
  DateTime? _startDate;
  DateTime? _endDate;
  double? _minAmount;
  double? _maxAmount;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        _onTabChanged(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    final status = switch (index) {
      0 => 'all',
      1 => 'pending',
      2 => 'received',
      3 => 'partially_received',
      4 => 'overdue',
      _ => 'all',
    };
    setState(() => _statusFilter = status);
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmRevenuesProvider);
    ref.invalidate(gtmRevenueStatsProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF5140A8)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  void _clearDateRange() {
    setState(() {
      _startDate = null;
      _endDate = null;
    });
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _statusFilter = 'all';
      _typeFilter = 'all';
      _startDate = null;
      _endDate = null;
      _minAmount = null;
      _maxAmount = null;
    });
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _markAsReceived(GtmRevenueModel revenue) async {
    if (!revenue.canMarkReceived) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Marquer comme reçu ?', 'Mark as received?', 'Weka kama imepokelewa?'),
      content: gs(
        context,
        'Ce revenu sera marqué comme intégralement encaissé. La date de réception sera enregistrée.',
        'This revenue will be marked as fully received. The reception date will be recorded.',
        'Mapato haya yatawekwa kama yamepokelewa kikamilifu. Tarehe ya mapokezi itarekodiwa.',
      ),
      confirmLabel: gs(context, 'Marquer reçu', 'Mark received', 'Weka imepokelewa'),
      confirmColor: gtmMint,
    );

    if (confirmed != true || !mounted) return;

    try {
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmFinanceActionsProvider).markRevenueAsReceived(
            revenueId: revenue.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Revenu marqué comme reçu', 'Revenue marked as received', 'Mapato yamewekwa kama yamepokelewa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _cancelRevenue(GtmRevenueModel revenue) async {
    if (!revenue.canCancel) return;

    final reason = await _showReasonDialog(
      title: gs(context, 'Annuler le revenu', 'Cancel revenue', 'Ghairi mapato'),
      label: gs(context, 'Motif d\'annulation (obligatoire)', 'Cancellation reason (required)', 'Sababu ya kughairi (lazima)'),
    );

    if (reason == null || reason.trim().isEmpty || !mounted) return;

    try {
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmFinanceActionsProvider).cancelRevenue(
            revenueId: revenue.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Revenu annulé', 'Revenue cancelled', 'Mapato yameghairiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _recordPayment(GtmRevenueModel revenue) async {
    if (!revenue.canMarkReceived || revenue.isFullyReceived) return;

    final result = await _showPaymentDialog(revenue);
    if (result == null || !mounted) return;

    try {
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmFinanceActionsProvider).recordRevenuePayment(
            revenueId: revenue.id!,
            shopId: shop['id'] as String,
            amount: result.amount,
            accountId: result.accountId,
            paymentMethod: result.method,
            reference: result.reference,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Encaissement enregistré', 'Payment recorded', 'Malipo yamerekodiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _deleteRevenue(GtmRevenueModel revenue) async {
    if (revenue.isReceived || revenue.isCancelled) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Supprimer ce revenu ?', 'Delete this revenue?', 'Futa mapato haya?'),
      content: gs(
        context,
        'Cette opération est définitive. Le revenu sera supprimé.',
        'This operation is permanent. The revenue will be deleted.',
        'Operesheni hii ni ya kudumu. Mapato yatafutwa.',
      ),
      confirmLabel: gs(context, 'Supprimer', 'Delete', 'Futa'),
      confirmColor: gtmCoral,
    );

    if (confirmed != true || !mounted) return;

    try {
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmFinanceActionsProvider).deleteRevenue(
            revenueId: revenue.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Revenu supprimé', 'Revenue deleted', 'Mapato yamefutwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  // ===========================================================================
  // DIALOGS
  // ===========================================================================

  Future<bool?> _confirmAction({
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

  Future<String?> _showReasonDialog({required String title, required String label}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: label,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmCoral),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(gs(context, 'Confirmer', 'Confirm', 'Thibitisha')),
          ),
        ],
      ),
    );
  }

  Future<_PaymentInput?> _showPaymentDialog(GtmRevenueModel revenue) {
    final amountController =
        TextEditingController(text: revenue.outstandingAmount.toStringAsFixed(2));
    final referenceController = TextEditingController();
    String selectedMethod = 'cash';
    String? selectedAccountId;

    return showDialog<_PaymentInput>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            gs(context, 'Enregistrer un encaissement', 'Record payment', 'Rekodi mapokezi'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: gtmBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            gs(context, 'Total', 'Total', 'Jumla'),
                            style: const TextStyle(fontSize: 12, color: gtmSoft),
                          ),
                          Text(
                            gtmMoney(revenue.effectiveTotal, revenue.currency),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: gtmInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            gs(context, 'Déjà reçu', 'Already received', 'Tayari imepokelewa'),
                            style: const TextStyle(fontSize: 12, color: gtmSoft),
                          ),
                          Text(
                            gtmMoney(revenue.receivedAmount, revenue.currency),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: gtmMint,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            gs(context, 'Reste à encaisser', 'Remaining', 'Lililosalia'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: gtmInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            gtmMoney(revenue.outstandingAmount, revenue.currency),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: gtmCoral,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: gs(context, 'Montant encaissé', 'Amount received', 'Kiasi kilichopokelewa'),
                    suffixText: revenue.currency,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [25, 50, 75, 100].map((pct) {
                    return OutlinedButton(
                      onPressed: () {
                        final value = revenue.outstandingAmount * pct / 100;
                        amountController.text = value.toStringAsFixed(2);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: const BorderSide(color: gtmLine),
                      ),
                      child: Text('$pct%', style: const TextStyle(fontSize: 11)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: referenceController,
                  decoration: InputDecoration(
                    labelText: gs(context, 'Référence (optionnel)', 'Reference (optional)', 'Marejeleo (hiari)'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  gs(context, 'Mode d\'encaissement', 'Payment method', 'Njia ya mapokezi'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final method in GtmRevenueModel.paymentMethods)
                      ChoiceChip(
                        label: Text(_methodLabel(method)),
                        selected: selectedMethod == method,
                        onSelected: (_) => setState(() => selectedMethod = method),
                        selectedColor: gtmIris.withOpacity(0.15),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Consumer(
                  builder: (ctx, ref, _) {
                    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);
                    return accountsAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const Text('Erreur'),
                      data: (accounts) {
                        final activeAccounts = accounts.where((a) => a.isActive).toList();
                        return DropdownButtonFormField<String>(
                          value: selectedAccountId,
                          decoration: InputDecoration(
                            labelText: gs(context, 'Compte (optionnel)', 'Account (optional)', 'Akaunti (hiari)'),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          items: activeAccounts.map((account) {
                            return DropdownMenuItem(
                              value: account.id,
                              child: Text('${account.name} · ${account.currency}'),
                            );
                          }).toList(),
                          onChanged: (value) => setState(() => selectedAccountId = value),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: gtmMint),
              onPressed: () {
                final amount = double.tryParse(amountController.text.replaceAll(',', '.'));
                if (amount == null || amount <= 0) {
                  _showError(gs(context, 'Montant invalide', 'Invalid amount', 'Kiasi si sahihi'));
                  return;
                }
                if (amount > revenue.outstandingAmount + 0.01) {
                  _showError(gs(
                    context,
                    'Le montant dépasse le reste à encaisser',
                    'Amount exceeds remaining balance',
                    'Kiasi kinazidi salio lililosalia',
                  ));
                  return;
                }
                Navigator.pop(
                  ctx,
                  _PaymentInput(
                    amount: amount,
                    accountId: selectedAccountId ?? '',
                    method: selectedMethod,
                    reference: referenceController.text.trim().isEmpty
                        ? null
                        : referenceController.text.trim(),
                  ),
                );
              },
              child: Text(gs(context, 'Enregistrer', 'Record', 'Rekodi')),
            ),
          ],
        ),
      ),
    );
  }

  String _methodLabel(String method) {
    return switch (method) {
      'cash' => gs(context, 'Espèces', 'Cash', 'Taslimu'),
      'bank_transfer' => gs(context, 'Virement', 'Transfer', 'Uhamisho'),
      'mobile_money' => gs(context, 'Mobile', 'Mobile', 'Simu'),
      'card' => gs(context, 'Carte', 'Card', 'Kadi'),
      'cheque' => gs(context, 'Chèque', 'Cheque', 'Hundi'),
      _ => method,
    };
  }

  // ===========================================================================
  // FEEDBACK
  // ===========================================================================

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmCoral,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final revenuesAsync = ref.watch(gtmRevenuesProvider);
    final statsAsync = ref.watch(gtmRevenueStatsProvider);
    final shopAsync = ref.watch(gtmShopProvider);

    final currency = shopAsync.value?['currency']?.toString() ?? 'USD';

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
              gs(context, 'Revenus', 'Revenue', 'Mapato'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Suivez vos encaissements et revenus',
                'Track your receipts and revenue',
                'Fuatilia mapokezi na mapato yako',
              ),
              style: const TextStyle(fontSize: 11, color: gtmSoft, fontWeight: FontWeight.w500),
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
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: gtmIris,
          unselectedLabelColor: gtmSoft,
          indicatorColor: gtmIris,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          tabs: [
            Tab(text: gs(context, 'Tous', 'All', 'Zote')),
            Tab(text: gs(context, 'En attente', 'Pending', 'Zinasubiri')),
            Tab(text: gs(context, 'Reçus', 'Received', 'Zimepokelewa')),
            Tab(text: gs(context, 'Partiels', 'Partial', 'Sehemu')),
            Tab(text: gs(context, 'En retard', 'Overdue', 'Zimechelewa')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onCreateRevenue,
        backgroundColor: gtmMint,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          gs(context, 'Nouveau revenu', 'New revenue', 'Mapato mapya'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            _buildStatsCard(statsAsync, currency),
            const SizedBox(height: 14),
            _buildSearchAndFilters(),
            const SizedBox(height: 14),
            revenuesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: gtmIris)),
              ),
              error: (error, _) => _buildErrorCard(error.toString()),
              data: (revenues) {
                final filtered = _applyFilters(revenues);

                if (filtered.isEmpty && revenues.isEmpty) {
                  return _buildEmptyState(hasFilter: false);
                }

                if (filtered.isEmpty) {
                  return _buildEmptyState(hasFilter: true);
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            gs(
                              context,
                              '${filtered.length} revenu(s)',
                              '${filtered.length} revenue(s)',
                              'Mapato ${filtered.length}',
                            ),
                            style: const TextStyle(
                              color: gtmSoft,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...filtered.map(
                      (revenue) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RevenueCard(
                          revenue: revenue,
                          onTap: () => widget.onOpenRevenue?.call(revenue),
                          onLongPress: () => _showActionsSheet(revenue),
                          onMarkReceived: () => _markAsReceived(revenue),
                          onRecordPayment: () => _recordPayment(revenue),
                          onCancel: () => _cancelRevenue(revenue),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<GtmRevenueModel> _applyFilters(List<GtmRevenueModel> revenues) {
    final query = _searchController.text.trim().toLowerCase();
    return revenues.where((r) {
      // Filtre statut
      if (_statusFilter != 'all' && r.status != _statusFilter) return false;

      // Filtre type
      if (_typeFilter != 'all' && r.revenueType != _typeFilter) return false;

      // Filtre dates
      if (_startDate != null && r.revenueDate.isBefore(_startDate!)) return false;
      if (_endDate != null && r.revenueDate.isAfter(_endDate!.add(const Duration(days: 1)))) return false;

      // Filtre montants
      if (_minAmount != null && r.effectiveTotal < _minAmount!) return false;
      if (_maxAmount != null && r.effectiveTotal > _maxAmount!) return false;

      // Recherche
      if (query.isNotEmpty) {
        final haystack = [
          r.title,
          r.description ?? '',
          r.customerName ?? '',
          r.reference ?? '',
          r.externalReference ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }

      return true;
    }).toList()
      ..sort((a, b) => b.revenueDate.compareTo(a.revenueDate));
  }

  Widget _buildStatsCard(
    AsyncValue<Map<String, dynamic>> statsAsync,
    String currency,
  ) {
    final stats = statsAsync.valueOrNull;
    if (stats == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gtmLine),
        ),
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: gtmIris),
          ),
        ),
      );
    }

    final totalAmount = (stats['total_amount'] as num?)?.toDouble() ?? 0;
    final receivedAmount = (stats['received_amount'] as num?)?.toDouble() ?? 0;
    final pendingAmount = (stats['pending_amount'] as num?)?.toDouble() ?? 0;
    final totalRevenues = (stats['total_revenues'] as num?)?.toInt() ?? 0;
    final receivedCount = (stats['received_count'] as num?)?.toInt() ?? 0;
    final overdueCount = (stats['overdue_count'] as num?)?.toInt() ?? 0;
    final collectionRate = totalAmount > 0 ? (receivedAmount / totalAmount * 100) : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0FAF8F), Color(0xFF23C4A0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: gtmMint.withOpacity(0.20),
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.trending_up_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Total des revenus', 'Total revenue', 'Jumla ya mapato'),
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      gtmMoney(totalAmount, currency),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatChip(
                label: gs(context, 'Encaissé', 'Received', 'Yamepokelewa'),
                value: gtmMoney(receivedAmount, currency),
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(width: 8),
              _StatChip(
                label: gs(context, 'En attente', 'Pending', 'Yanasubiri'),
                value: gtmMoney(pendingAmount, currency),
                icon: Icons.schedule_outlined,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _CountBadge(label: gs(context, 'Total', 'Total', 'Jumla'), count: totalRevenues, color: Colors.white),
              const SizedBox(width: 8),
              _CountBadge(label: gs(context, 'Reçus', 'Received', 'Zimepokelewa'), count: receivedCount, color: Colors.white),
              const SizedBox(width: 8),
              if (overdueCount > 0)
                _CountBadge(
                  label: gs(context, 'En retard', 'Overdue', 'Zimechelewa'),
                  count: overdueCount,
                  color: gtmCoral,
                ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${collectionRate.toStringAsFixed(0)}% ${gs(context, 'collecté', 'collected', 'limekusanywa')}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: gs(
              context,
              'Rechercher un revenu, client, référence...',
              'Search revenue, client, reference...',
              'Tafuta mapato, mteja, marejeleo...',
            ),
            hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  )
                : null,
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
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _TypeFilterChip(
                value: _typeFilter,
                onChanged: (v) => setState(() => _typeFilter = v),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _pickDateRange,
                icon: const Icon(Icons.date_range_rounded, size: 16),
                label: Text(
                  _startDate != null && _endDate != null
                      ? '${_formatDate(_startDate!)} - ${_formatDate(_endDate!)}'
                      : gs(context, 'Période', 'Period', 'Kipindi'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _startDate != null ? gtmIris : gtmSoft,
                  side: BorderSide(color: _startDate != null ? gtmIris : gtmLine),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              ),
              if (_startDate != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  onPressed: _clearDateRange,
                  icon: const Icon(Icons.close_rounded, size: 18, color: gtmCoral),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
        ),
        if (_hasActiveFilters) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _clearAllFilters,
              icon: const Icon(Icons.clear_all_rounded, size: 16),
              label: Text(
                gs(context, 'Effacer les filtres', 'Clear filters', 'Futa vichujio'),
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ],
    );
  }

  bool get _hasActiveFilters {
    return _searchController.text.isNotEmpty ||
        _typeFilter != 'all' ||
        _startDate != null ||
        _endDate != null;
  }

  Widget _buildEmptyState({required bool hasFilter}) {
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
            child: Icon(
              hasFilter ? Icons.search_off_rounded : Icons.trending_up_outlined,
              size: 34,
              color: gtmSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasFilter
                ? gs(context, 'Aucun résultat', 'No results', 'Hakuna matokeo')
                : gs(context, 'Aucun revenu', 'No revenue', 'Hakuna mapato'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilter
                ? gs(context, 'Modifiez vos filtres ou votre recherche.', 'Change your filters or search.', 'Badilisha vichujio au utafutaji wako.')
                : gs(context, 'Commencez par enregistrer votre premier revenu.', 'Start by recording your first revenue.', 'Anza kwa kurekodi mapato yako ya kwanza.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: gtmSoft, height: 1.4),
          ),
          const SizedBox(height: 20),
          if (hasFilter)
            OutlinedButton.icon(
              onPressed: _clearAllFilters,
              icon: const Icon(Icons.clear_all_rounded, size: 16),
              label: Text(gs(context, 'Effacer les filtres', 'Clear filters', 'Futa vichujio')),
            )
          else
            FilledButton.icon(
              onPressed: widget.onCreateRevenue,
              icon: const Icon(Icons.add_rounded),
              label: Text(gs(context, 'Créer un revenu', 'Create revenue', 'Tengeneza mapato')),
              style: FilledButton.styleFrom(
                backgroundColor: gtmMint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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

  void _showActionsSheet(GtmRevenueModel revenue) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    revenue.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: gtmInk),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    gtmMoney(revenue.effectiveTotal, revenue.currency),
                    style: const TextStyle(fontSize: 13, color: gtmSoft, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (revenue.canEdit)
              _actionTile(
                icon: Icons.edit_rounded,
                label: gs(context, 'Modifier', 'Edit', 'Hariri'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onOpenRevenue?.call(revenue);
                },
              ),
            if (revenue.canMarkReceived && !revenue.isFullyReceived)
              _actionTile(
                icon: Icons.payments_rounded,
                label: gs(context, 'Enregistrer un encaissement', 'Record payment', 'Rekodi mapokezi'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _recordPayment(revenue);
                },
              ),
            if (revenue.canMarkReceived && revenue.isFullyReceived)
              _actionTile(
                icon: Icons.check_circle_rounded,
                label: gs(context, 'Marquer comme reçu', 'Mark as received', 'Weka kama imepokelewa'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _markAsReceived(revenue);
                },
              ),
            if (revenue.canCancel)
              _actionTile(
                icon: Icons.block_rounded,
                label: gs(context, 'Annuler', 'Cancel', 'Ghairi'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _cancelRevenue(revenue);
                },
              ),
            if (!revenue.isReceived && !revenue.isCancelled)
              _actionTile(
                icon: Icons.delete_outline_rounded,
                label: gs(context, 'Supprimer', 'Delete', 'Futa'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteRevenue(revenue);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
      onTap: onTap,
    );
  }
}

// =============================================================================
// HELPER CLASSES
// =============================================================================

class _PaymentInput {
  final double amount;
  final String accountId;
  final String method;
  final String? reference;

  const _PaymentInput({
    required this.amount,
    required this.accountId,
    required this.method,
    this.reference,
  });
}

// =============================================================================
// REVENUE CARD
// =============================================================================

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({
    required this.revenue,
    this.onTap,
    this.onLongPress,
    required this.onMarkReceived,
    required this.onRecordPayment,
    required this.onCancel,
  });

  final GtmRevenueModel revenue;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onMarkReceived;
  final VoidCallback onRecordPayment;
  final VoidCallback onCancel;

  Color _typeColor() {
    switch (revenue.revenueType) {
      case GtmRevenueModel.sale:
        return gtmIris;
      case GtmRevenueModel.service:
        return const Color(0xFF3478C8);
      case GtmRevenueModel.investment:
        return gtmAmber;
      case GtmRevenueModel.refund:
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  IconData _typeIcon() {
    switch (revenue.revenueType) {
      case GtmRevenueModel.sale:
        return Icons.shopping_cart_outlined;
      case GtmRevenueModel.service:
        return Icons.build_outlined;
      case GtmRevenueModel.investment:
        return Icons.trending_up_outlined;
      case GtmRevenueModel.refund:
        return Icons.refresh_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  String _typeLabel(BuildContext context) {
    return revenue.typeLabel;
  }

  String _dateLabel() {
    final d = revenue.revenueDate;
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final typeColor = _typeColor();
    final progress = revenue.collectionPercentage / 100;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: revenue.isOverdue ? gtmCoral.withOpacity(0.4) : gtmLine,
              width: revenue.isOverdue ? 1.3 : 1,
            ),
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
                      color: typeColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(_typeIcon(), color: typeColor, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          revenue.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: gtmInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          revenue.customerName?.isNotEmpty == true
                              ? revenue.customerName!
                              : (revenue.description ?? _typeLabel(context)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: gtmSoft, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        gtmMoney(revenue.effectiveTotal, revenue.currency),
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: gtmInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _dateLabel(),
                        style: const TextStyle(color: gtmSoft, fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: gtmBg,
                  valueColor: AlwaysStoppedAnimation<Color>(typeColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      gs(
                        context,
                        'Reçu : ${gtmMoney(revenue.receivedAmount, revenue.currency)}',
                        'Received: ${gtmMoney(revenue.receivedAmount, revenue.currency)}',
                        'Yamepokelewa: ${gtmMoney(revenue.receivedAmount, revenue.currency)}',
                      ),
                      style: const TextStyle(color: gtmSoft, fontSize: 10),
                    ),
                  ),
                  Text(
                    '${revenue.collectionPercentage.toStringAsFixed(0)}%',
                    style: TextStyle(
                      color: typeColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  _StatusChip(
                    label: _typeLabel(context),
                    color: typeColor,
                  ),
                  _StatusChip(
                    label: revenue.statusLabel,
                    color: _statusColor(revenue.status),
                  ),
                  if (revenue.isRecurring)
                    _StatusChip(
                      label: gs(context, 'Récurrent', 'Recurring', 'Linalojirudia'),
                      color: gtmIris,
                      icon: Icons.repeat,
                    ),
                  if (revenue.isOverdue)
                    _StatusChip(
                      label: gs(context, '${revenue.daysOverdue}j retard', '${revenue.daysOverdue}d late', 'Siku ${revenue.daysOverdue}'),
                      color: gtmCoral,
                      icon: Icons.warning_amber_rounded,
                    ),
                ],
              ),
              // Quick actions pour les revenus en attente
              if (revenue.isPending && !revenue.isFullyReceived) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onRecordPayment,
                        icon: const Icon(Icons.payments_outlined, size: 15),
                        label: Text(
                          gs(context, 'Encaisser', 'Collect', 'Pokea'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: gtmMint,
                          side: BorderSide(color: gtmMint.withOpacity(0.4)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onCancel,
                        icon: const Icon(Icons.block_outlined, size: 15),
                        label: Text(
                          gs(context, 'Annuler', 'Cancel', 'Ghairi'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: gtmCoral,
                          side: BorderSide(color: gtmCoral.withOpacity(0.4)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case GtmRevenueModel.received:
        return gtmMint;
      case GtmRevenueModel.partiallyReceived:
        return gtmAmber;
      case GtmRevenueModel.overdue:
        return gtmCoral;
      case GtmRevenueModel.cancelled:
        return gtmSoft;
      default:
        return gtmSoft;
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 9, color: Colors.white70),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _TypeFilterChip extends StatelessWidget {
  const _TypeFilterChip({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  static const _types = [
    ('all', 'Tous types', 'All types', 'Aina zote'),
    (GtmRevenueModel.sale, 'Ventes', 'Sales', 'Mauzo'),
    (GtmRevenueModel.service, 'Services', 'Services', 'Huduma'),
    (GtmRevenueModel.investment, 'Investissements', 'Investments', 'Uwekezaji'),
    (GtmRevenueModel.refund, 'Remboursements', 'Refunds', 'Marejesho'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gtmLine),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: gtmSoft),
          style: const TextStyle(color: gtmInk, fontSize: 11, fontWeight: FontWeight.w700),
          items: _types.map((t) {
            return DropdownMenuItem<String>(
              value: t.$1,
              child: Text(gs(context, t.$2, t.$3, t.$4)),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
