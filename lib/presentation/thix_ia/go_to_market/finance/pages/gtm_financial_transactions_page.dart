// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_financial_transactions_page.dart
//
// NYIKA IA — Go to Market · Finance / Transactions
// Consultation, création et gestion des mouvements financiers (grand livre).
// Les soldes des comptes sont maintenus côté serveur via les transactions posted.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_transaction_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinancialTransactionsPage extends ConsumerStatefulWidget {
  const GtmFinancialTransactionsPage({
    super.key,
    this.initialAccountId,
    this.onOpenAccount,
  });

  final String? initialAccountId;
  final ValueChanged<String>? onOpenAccount;

  @override
  ConsumerState<GtmFinancialTransactionsPage> createState() =>
      _GtmFinancialTransactionsPageState();
}

class _GtmFinancialTransactionsPageState
    extends ConsumerState<GtmFinancialTransactionsPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  String _statusFilter = 'all';
  String? _accountIdFilter;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _accountIdFilter = widget.initialAccountId;
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        final type = switch (_tabController.index) {
          0 => 'all',
          1 => GtmFinancialTransactionModel.income,
          2 => GtmFinancialTransactionModel.expense,
          3 => GtmFinancialTransactionModel.transfer,
          4 => GtmFinancialTransactionModel.adjustment,
          _ => 'all',
        };
        setState(() => _typeFilter = type);
      }
    });
  }

  String _typeFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmFinancialTransactionsProvider);
    ref.invalidate(gtmFinancialAccountsProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : DateTimeRange(
              start: DateTime.now().subtract(const Duration(days: 30)),
              end: DateTime.now(),
            ),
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

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _postTransaction(GtmFinancialTransactionModel t) async {
    if (!t.canPost) return;
    final confirmed = await _confirmAction(
      title: gs(context, 'Comptabiliser la transaction ?', 'Post transaction?', 'Thibitisha muamala?'),
      content: gs(
        context,
        'Cette transaction sera validée et les soldes des comptes seront mis à jour. Cette action est irréversible (sauf contre-passation).',
        'This transaction will be posted and account balances updated. Irreversible (except via reversal).',
        'Muamala huu utathibitishwa na salio za akaunti zitasasishwa. Haiwezi kutenduliwa (isipokuwa kwa kugeuzwa).',
      ),
      confirmLabel: gs(context, 'Comptabiliser', 'Post', 'Thibitisha'),
      confirmColor: gtmMint,
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinanceActionsProvider).postTransaction(
            transactionId: t.id!,
            shopId: t.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Transaction comptabilisée', 'Transaction posted', 'Muamala umethibitishwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _cancelTransaction(GtmFinancialTransactionModel t) async {
    if (!t.canCancel) return;
    final reason = await _showReasonDialog(
      title: gs(context, 'Annuler la transaction', 'Cancel transaction', 'Ghairi muamala'),
      label: gs(context, 'Motif d\'annulation (obligatoire)', 'Cancellation reason (required)', 'Sababu ya kughairi (lazima)'),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;

    try {
      await ref.read(gtmFinanceActionsProvider).cancelTransaction(
            transactionId: t.id!,
            shopId: t.shopId,
            reason: reason.trim(),
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Transaction annulée', 'Transaction cancelled', 'Muamala umeghairiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _reverseTransaction(GtmFinancialTransactionModel t) async {
    if (!t.canReverse) return;
    final reason = await _showReasonDialog(
      title: gs(context, 'Contre-passer la transaction ?', 'Reverse transaction?', 'Geuza muamala?'),
      label: gs(context, 'Motif de la contre-passation (obligatoire)', 'Reversal reason (required)', 'Sababu ya kugeuza (lazima)'),
    );
    if (reason == null || reason.trim().isEmpty || !mounted) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Confirmer la contre-passation', 'Confirm reversal', 'Thibitisha kugeuza'),
      content: gs(
        context,
        'Une contre-écriture sera créée pour annuler l\'impact comptable de cette transaction. La transaction originale sera marquée comme contre-passée.',
        'A reversal entry will be created to cancel the accounting impact. The original will be marked as reversed.',
        'Ingizo la kugeuza litatengenezwa kufuta athari ya k accounting. Asili itawekwa kama iliyogeuzwa.',
      ),
      confirmLabel: gs(context, 'Contre-passer', 'Reverse', 'Geuza'),
      confirmColor: gtmCoral,
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinanceActionsProvider).reverseTransaction(
            transactionId: t.id!,
            shopId: t.shopId,
            reason: reason.trim(),
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Transaction contre-passée', 'Transaction reversed', 'Muamala umegeuzwa'));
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
            style: FilledButton.styleFrom(backgroundColor: gtmIris),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(gs(context, 'Confirmer', 'Confirm', 'Thibitisha')),
          ),
        ],
      ),
    );
  }

  Future<void> _openCreateForm() async {
    final shop = await ref.read(gtmShopProvider.future);
    if (shop == null) {
      _showError(gs(context, 'Boutique introuvable', 'Shop not found', 'Duka halikupatikana'));
      return;
    }
    final accounts = await ref.read(gtmFinancialAccountsProvider.future);
    final activeAccounts = accounts.where((a) => a.isActive).toList();

    if (activeAccounts.isEmpty) {
      _showError(gs(
        context,
        'Créez d\'abord un compte financier',
        'Create a financial account first',
        'Tengeneza akaunti ya fedha kwanza',
      ));
      return;
    }

    if (!mounted) return;
    final result = await showModalBottomSheet<GtmFinancialTransactionModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TransactionFormSheet(
        shopId: shop['id'] as String,
        ownerId: Supabase.instance.client.auth.currentUser?.id ?? '',
        accounts: activeAccounts,
        currency: shop['currency']?.toString() ?? 'USD',
      ),
    );

    if (result == null || !mounted) return;

    try {
      await ref.read(gtmFinanceActionsProvider).createTransaction(result);
      if (!mounted) return;
      _showSuccess(gs(context, 'Transaction créée', 'Transaction created', 'Muamala umetengenezwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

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
    final transactionsAsync = ref.watch(gtmFinancialTransactionsProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);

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
              gs(context, 'Transactions', 'Transactions', 'Miamala'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Grand livre des mouvements financiers',
                'Financial movements ledger',
                'Ledger ya mienendo ya fedha',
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
            Tab(text: gs(context, 'Toutes', 'All', 'Zote')),
            Tab(text: gs(context, 'Revenus', 'Income', 'Mapato')),
            Tab(text: gs(context, 'Dépenses', 'Expenses', 'Matumizi')),
            Tab(text: gs(context, 'Transferts', 'Transfers', 'Uhamisho')),
            Tab(text: gs(context, 'Ajustements', 'Adjustments', 'Marekebisho')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateForm,
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          gs(context, 'Nouvelle transaction', 'New transaction', 'Muamala mpya'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: transactionsAsync.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 180),
              Center(child: CircularProgressIndicator(color: gtmIris)),
            ],
          ),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 100),
              _ErrorView(message: error.toString(), onRetry: _refresh),
            ],
          ),
          data: (transactions) {
            return accountsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
              error: (_, __) => const Center(child: Text('Erreur')),
              data: (accounts) {
                final filtered = _applyFilters(transactions);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _StatsCard(transactions: transactions, accounts: accounts),
                    const SizedBox(height: 14),
                    _SearchAndFilters(
                      searchController: _searchController,
                      onSearchChanged: (_) => setState(() {}),
                      accounts: accounts,
                      selectedAccount: _accountIdFilter,
                      onAccountChanged: (v) => setState(() => _accountIdFilter = v),
                      statusFilter: _statusFilter,
                      onStatusChanged: (v) => setState(() => _statusFilter = v),
                      startDate: _startDate,
                      endDate: _endDate,
                      onPickDate: _pickDateRange,
                      onClearDate: _clearDateRange,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            gs(
                              context,
                              '${filtered.length} transaction(s)',
                              '${filtered.length} transaction(s)',
                              'Miamala ${filtered.length}',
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
                    if (filtered.isEmpty)
                      _EmptyState(hasFilter: transactions.isNotEmpty)
                    else
                      ...filtered.map(
                        (t) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _TransactionCard(
                            transaction: t,
                            accounts: accounts,
                            onPost: () => _postTransaction(t),
                            onCancel: () => _cancelTransaction(t),
                            onReverse: () => _reverseTransaction(t),
                            onOpenAccount: widget.onOpenAccount,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<GtmFinancialTransactionModel> _applyFilters(
    List<GtmFinancialTransactionModel> transactions,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    return transactions.where((t) {
      if (_typeFilter != 'all' && t.transactionType != _typeFilter) return false;
      if (_statusFilter != 'all' && t.status != _statusFilter) return false;
      if (_accountIdFilter != null && _accountIdFilter!.isNotEmpty) {
        if (t.accountId != _accountIdFilter && t.relatedAccountId != _accountIdFilter) {
          return false;
        }
      }
      if (_startDate != null && t.transactionDate.isBefore(_startDate!)) return false;
      if (_endDate != null && t.transactionDate.isAfter(_endDate!.add(const Duration(days: 1)))) return false;
      if (query.isNotEmpty) {
        final haystack = [
          t.description ?? '',
          t.reference ?? '',
          t.externalReference ?? '',
          t.notes ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
  }
}

// =============================================================================
// STATS CARD
// =============================================================================

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.transactions, required this.accounts});
  final List<GtmFinancialTransactionModel> transactions;
  final List<GtmFinancialAccountModel> accounts;

  @override
  Widget build(BuildContext context) {
    final posted = transactions.where((t) => t.isPosted).toList();
    final totalIncome = posted
        .where((t) => t.isIncome)
        .fold<double>(0, (sum, t) => sum + t.amount);
    final totalExpense = posted
        .where((t) => t.isExpense)
        .fold<double>(0, (sum, t) => sum + t.amount);
    final net = totalIncome - totalExpense;

    final pendingCount = transactions.where((t) => t.isPending).length;
    final reversedCount = transactions.where((t) => t.isReversed).length;

    final currency = accounts.isNotEmpty ? accounts.first.currency : 'USD';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5140A8), Color(0xFF7966D5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gtmIris.withOpacity(0.20),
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
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Solde net des transactions', 'Net transaction balance', 'Salio halisi la miamala'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      gtmMoney(net, currency),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _MetricChip(
                label: gs(context, 'Entrées', 'Inflows', 'Mapato'),
                value: gtmMoney(totalIncome, currency),
                color: gtmMint,
              ),
              const SizedBox(width: 8),
              _MetricChip(
                label: gs(context, 'Sorties', 'Outflows', 'Matumizi'),
                value: gtmMoney(totalExpense, currency),
                color: gtmCoral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _StatusBadge(
                label: gs(context, 'En attente', 'Pending', 'Inasubiri'),
                count: pendingCount,
                color: gtmAmber,
              ),
              _StatusBadge(
                label: gs(context, 'Comptabilisées', 'Posted', 'Zimethibitishwa'),
                count: posted.length,
                color: gtmMint,
              ),
              if (reversedCount > 0)
                _StatusBadge(
                  label: gs(context, 'Contre-passées', 'Reversed', 'Zimegeuzwa'),
                  count: reversedCount,
                  color: gtmCoral,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.count, required this.color});
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SEARCH & FILTERS
// =============================================================================

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.searchController,
    required this.onSearchChanged,
    required this.accounts,
    required this.selectedAccount,
    required this.onAccountChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.startDate,
    required this.endDate,
    required this.onPickDate,
    required this.onClearDate,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<GtmFinancialAccountModel> accounts;
  final String? selectedAccount;
  final ValueChanged<String?> onAccountChanged;
  final String statusFilter;
  final ValueChanged<String> onStatusChanged;
  final DateTime? startDate;
  final DateTime? endDate;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: gs(
              context,
              'Rechercher par description, référence...',
              'Search by description, reference...',
              'Tafuta kwa maelezo, marejeleo...',
            ),
            hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      searchController.clear();
                      onSearchChanged('');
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
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: gtmLine),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: selectedAccount,
                    isExpanded: true,
                    hint: Text(
                      gs(context, 'Tous les comptes', 'All accounts', 'Akaunti zote'),
                      style: const TextStyle(fontSize: 11, color: gtmSoft),
                    ),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: gtmSoft),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(gs(context, 'Tous les comptes', 'All accounts', 'Akaunti zote'),
                            style: const TextStyle(fontSize: 11)),
                      ),
                      ...accounts.map((a) => DropdownMenuItem<String?>(
                            value: a.id,
                            child: Text('${a.name} · ${a.currency}',
                                style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: onAccountChanged,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gtmLine),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: statusFilter,
                  isDense: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: gtmSoft),
                  items: [
                    DropdownMenuItem(value: 'all', child: Text(gs(context, 'Tous statuts', 'All', 'Zote'), style: const TextStyle(fontSize: 11))),
                    DropdownMenuItem(value: 'pending', child: Text(gs(context, 'En attente', 'Pending', 'Inasubiri'), style: const TextStyle(fontSize: 11))),
                    DropdownMenuItem(value: 'posted', child: Text(gs(context, 'Comptabilisées', 'Posted', 'Zimethibitishwa'), style: const TextStyle(fontSize: 11))),
                    DropdownMenuItem(value: 'reversed', child: Text(gs(context, 'Contre-passées', 'Reversed', 'Zimegeuzwa'), style: const TextStyle(fontSize: 11))),
                    DropdownMenuItem(value: 'cancelled', child: Text(gs(context, 'Annulées', 'Cancelled', 'Zimeghairiwa'), style: const TextStyle(fontSize: 11))),
                  ],
                  onChanged: (v) {
                    if (v != null) onStatusChanged(v);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onPickDate,
                icon: const Icon(Icons.date_range_rounded, size: 16),
                label: Text(
                  startDate != null && endDate != null
                      ? '${_formatDate(startDate!)} - ${_formatDate(endDate!)}'
                      : gs(context, 'Période', 'Period', 'Kipindi'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: startDate != null ? gtmIris : gtmSoft,
                  side: BorderSide(color: startDate != null ? gtmIris : gtmLine),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            if (startDate != null) ...[
              const SizedBox(width: 8),
              IconButton(
                onPressed: onClearDate,
                icon: const Icon(Icons.close_rounded, size: 18, color: gtmCoral),
              ),
            ],
          ],
        ),
      ],
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

// =============================================================================
// TRANSACTION CARD
// =============================================================================

class _TransactionCard extends StatelessWidget {
  const _TransactionCard({
    required this.transaction,
    required this.accounts,
    required this.onPost,
    required this.onCancel,
    required this.onReverse,
    this.onOpenAccount,
  });

  final GtmFinancialTransactionModel transaction;
  final List<GtmFinancialAccountModel> accounts;
  final VoidCallback onPost;
  final VoidCallback onCancel;
  final VoidCallback onReverse;
  final ValueChanged<String>? onOpenAccount;

  String _accountName(String? id) {
    if (id == null) return '—';
    for (final a in accounts) {
      if (a.id == id) return a.name;
    }
    return 'Compte inconnu';
  }

  IconData _typeIcon() {
    switch (transaction.transactionType) {
      case GtmFinancialTransactionModel.income:
        return Icons.south_west_rounded;
      case GtmFinancialTransactionModel.expense:
        return Icons.north_east_rounded;
      case GtmFinancialTransactionModel.transfer:
        return Icons.swap_horiz_rounded;
      case GtmFinancialTransactionModel.adjustment:
        return Icons.tune_rounded;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  Color _typeColor() {
    switch (transaction.transactionType) {
      case GtmFinancialTransactionModel.income:
        return gtmMint;
      case GtmFinancialTransactionModel.expense:
        return gtmCoral;
      case GtmFinancialTransactionModel.transfer:
        return gtmIris;
      case GtmFinancialTransactionModel.adjustment:
        return gtmAmber;
      default:
        return gtmSoft;
    }
  }

  String _typeLabel(BuildContext context) {
    switch (transaction.transactionType) {
      case GtmFinancialTransactionModel.income:
        return gs(context, 'Revenu', 'Income', 'Mapato');
      case GtmFinancialTransactionModel.expense:
        return gs(context, 'Dépense', 'Expense', 'Matumizi');
      case GtmFinancialTransactionModel.transfer:
        return gs(context, 'Transfert', 'Transfer', 'Uhamisho');
      case GtmFinancialTransactionModel.adjustment:
        return gs(context, 'Ajustement', 'Adjustment', 'Marekebisho');
      default:
        return transaction.transactionType;
    }
  }

  String _statusLabel(BuildContext context) {
    switch (transaction.status) {
      case GtmFinancialTransactionModel.pending:
        return gs(context, 'En attente', 'Pending', 'Inasubiri');
      case GtmFinancialTransactionModel.posted:
        return gs(context, 'Comptabilisée', 'Posted', 'Imethibitishwa');
      case GtmFinancialTransactionModel.reversed:
        return gs(context, 'Contre-passée', 'Reversed', 'Imegeuzwa');
      case GtmFinancialTransactionModel.cancelled:
        return gs(context, 'Annulée', 'Cancelled', 'Imeghairiwa');
      default:
        return transaction.status;
    }
  }

  Color _statusColor() {
    switch (transaction.status) {
      case GtmFinancialTransactionModel.pending:
        return gtmAmber;
      case GtmFinancialTransactionModel.posted:
        return gtmMint;
      case GtmFinancialTransactionModel.reversed:
      case GtmFinancialTransactionModel.cancelled:
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final typeColor = _typeColor();
    final statusColor = _statusColor();
    final isTransfer = transaction.isTransfer;
    final d = transaction.transactionDate;
    final dateStr = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: () => _showDetails(context),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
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
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.12),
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
                          (transaction.description ?? '').isNotEmpty
                              ? transaction.description!
                              : _typeLabel(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: gtmInk,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isTransfer
                              ? '${_accountName(transaction.accountId)} → ${_accountName(transaction.relatedAccountId)}'
                              : _accountName(transaction.accountId),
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
                        '${transaction.flow == GtmFinancialTransactionModel.inflow ? '+' : transaction.flow == GtmFinancialTransactionModel.outflow ? '-' : ''}${gtmMoney(transaction.amount, transaction.currency)}',
                        style: TextStyle(
                          color: typeColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dateStr,
                        style: const TextStyle(color: gtmSoft, fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  _Chip(
                    label: _typeLabel(context),
                    color: typeColor,
                  ),
                  _Chip(
                    label: _statusLabel(context),
                    color: statusColor,
                  ),
                  if (transaction.isReversal)
                    _Chip(
                      label: gs(context, 'Contre-écriture', 'Reversal', 'Kugeuza'),
                      color: gtmCoral,
                      icon: Icons.replay_rounded,
                    ),
                  if (transaction.paymentMethod != null && transaction.paymentMethod!.isNotEmpty)
                    _Chip(
                      label: _paymentMethodLabel(context, transaction.paymentMethod!),
                      color: gtmSoft,
                    ),
                ],
              ),
              if (transaction.canPost || transaction.canCancel || transaction.canReverse) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: gtmLine),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (transaction.canPost)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onPost,
                          icon: const Icon(Icons.check_circle_outline, size: 15),
                          label: Text(
                            gs(context, 'Comptabiliser', 'Post', 'Thibitisha'),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: gtmMint,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    if (transaction.canPost && (transaction.canCancel || transaction.canReverse))
                      const SizedBox(width: 8),
                    if (transaction.canCancel)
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
                    if (transaction.canCancel && transaction.canReverse)
                      const SizedBox(width: 8),
                    if (transaction.canReverse)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReverse,
                          icon: const Icon(Icons.replay_outlined, size: 15),
                          label: Text(
                            gs(context, 'Contre-passer', 'Reverse', 'Geuza'),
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

  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: gtmLine,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  gs(context, 'Détails de la transaction', 'Transaction details', 'Maelezo ya muamala'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: gtmInk),
                ),
                const SizedBox(height: 18),
                _DetailRow(label: gs(context, 'Type', 'Type', 'Aina'), value: _typeLabel(context)),
                _DetailRow(label: gs(context, 'Statut', 'Status', 'Hali'), value: _statusLabel(context)),
                _DetailRow(
                  label: gs(context, 'Montant', 'Amount', 'Kiasi'),
                  value: gtmMoney(transaction.amount, transaction.currency),
                  valueColor: _typeColor(),
                ),
                _DetailRow(label: gs(context, 'Flux', 'Flow', 'Mtiririko'), value: transaction.flow),
                _DetailRow(label: gs(context, 'Compte', 'Account', 'Akaunti'), value: _accountName(transaction.accountId)),
                if (transaction.relatedAccountId != null)
                  _DetailRow(label: gs(context, 'Compte lié', 'Related account', 'Akaunti inayohusiana'), value: _accountName(transaction.relatedAccountId)),
                _DetailRow(label: gs(context, 'Date', 'Date', 'Tarehe'), value: _formatDate(transaction.transactionDate)),
                if ((transaction.description ?? '').isNotEmpty)
                  _DetailRow(label: gs(context, 'Description', 'Description', 'Maelezo'), value: transaction.description!),
                if ((transaction.reference ?? '').isNotEmpty)
                  _DetailRow(label: gs(context, 'Référence', 'Reference', 'Marejeleo'), value: transaction.reference!),
                if ((transaction.externalReference ?? '').isNotEmpty)
                  _DetailRow(label: gs(context, 'Réf. externe', 'External ref', 'Marejeleo ya nje'), value: transaction.externalReference!),
                if ((transaction.notes ?? '').isNotEmpty)
                  _DetailRow(label: gs(context, 'Notes', 'Notes', 'Maelezo'), value: transaction.notes!),
                if (transaction.postedAt != null)
                  _DetailRow(label: gs(context, 'Comptabilisée le', 'Posted at', 'Imethibitishwa'), value: _formatDate(transaction.postedAt!)),
                if (transaction.reversedAt != null)
                  _DetailRow(label: gs(context, 'Contre-passée le', 'Reversed at', 'Imegeuzwa'), value: _formatDate(transaction.reversedAt!)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _paymentMethodLabel(BuildContext context, String method) {
    switch (method) {
      case 'cash':
        return gs(context, 'Espèces', 'Cash', 'Taslimu');
      case 'bank_transfer':
        return gs(context, 'Virement', 'Transfer', 'Uhamisho');
      case 'mobile_money':
        return 'Mobile Money';
      case 'card':
        return gs(context, 'Carte', 'Card', 'Kadi');
      case 'cheque':
        return gs(context, 'Chèque', 'Cheque', 'Hundi');
      default:
        return method;
    }
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: gtmSoft, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: valueColor ?? gtmInk,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// EMPTY & ERROR
// =============================================================================

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilter});
  final bool hasFilter;

  @override
  Widget build(BuildContext context) {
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
            decoration: BoxDecoration(color: gtmBg, borderRadius: BorderRadius.circular(22)),
            child: Icon(
              hasFilter ? Icons.search_off_rounded : Icons.swap_horiz_outlined,
              size: 34,
              color: gtmSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasFilter
                ? gs(context, 'Aucun résultat', 'No results', 'Hakuna matokeo')
                : gs(context, 'Aucune transaction', 'No transactions', 'Hakuna miamala'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilter
                ? gs(context, 'Modifiez vos filtres.', 'Change your filters.', 'Badilisha vichujio vyako.')
                : gs(context, 'Les mouvements financiers apparaîtront ici.', 'Financial movements will appear here.', 'Mienendo ya fedha itaonekana hapa.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: gtmSoft, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: gtmCoral),
          const SizedBox(height: 12),
          Text(
            gs(context, 'Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: gtmSoft)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// TRANSACTION FORM SHEET
// =============================================================================

class _TransactionFormSheet extends StatefulWidget {
  const _TransactionFormSheet({
    required this.shopId,
    required this.ownerId,
    required this.accounts,
    required this.currency,
  });

  final String shopId;
  final String ownerId;
  final List<GtmFinancialAccountModel> accounts;
  final String currency;

  @override
  State<_TransactionFormSheet> createState() => _TransactionFormSheetState();
}

class _TransactionFormSheetState extends State<_TransactionFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _referenceController = TextEditingController();
  final _externalRefController = TextEditingController();
  final _notesController = TextEditingController();

  String _type = GtmFinancialTransactionModel.income;
  String? _accountId;
  String? _relatedAccountId;
  String? _paymentMethod;
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) _accountId = widget.accounts.first.id;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    _referenceController.dispose();
    _externalRefController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _flow {
    switch (_type) {
      case GtmFinancialTransactionModel.income:
        return GtmFinancialTransactionModel.inflow;
      case GtmFinancialTransactionModel.expense:
        return GtmFinancialTransactionModel.outflow;
      default:
        return GtmFinancialTransactionModel.internal;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(gs(context, 'Montant invalide', 'Invalid amount', 'Kiasi si sahihi')),
          backgroundColor: gtmCoral,
        ),
      );
      return;
    }

    if (_type == GtmFinancialTransactionModel.transfer) {
      if (_relatedAccountId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(gs(context, 'Sélectionnez le compte destinataire', 'Select destination account', 'Chagua akaunti ya lengo')),
            backgroundColor: gtmCoral,
          ),
        );
        return;
      }
      if (_accountId == _relatedAccountId) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(gs(context, 'Les deux comptes doivent être différents', 'Both accounts must differ', 'Akaunti mbili lazima ziwe tofauti')),
            backgroundColor: gtmCoral,
          ),
        );
        return;
      }
    }

    final transaction = GtmFinancialTransactionModel(
      shopId: widget.shopId,
      ownerId: widget.ownerId,
      transactionType: _type,
      flow: _flow,
      accountId: _accountId!,
      relatedAccountId: _type == GtmFinancialTransactionModel.transfer ? _relatedAccountId : null,
      amount: amount,
      currency: widget.currency,
      transactionDate: _date,
      description: _descriptionController.text.trim(),
      reference: _referenceController.text.trim().isEmpty ? null : _referenceController.text.trim(),
      externalReference: _externalRefController.text.trim().isEmpty ? null : _externalRefController.text.trim(),
      paymentMethod: _paymentMethod,
      status: GtmFinancialTransactionModel.pending,
      sourceType: 'manual',
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      createdBy: widget.ownerId,
    );

    Navigator.pop(context, transaction);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 22),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                gs(context, 'Nouvelle transaction', 'New transaction', 'Muamala mpya'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: gtmInk),
              ),
              const SizedBox(height: 18),
              Text(
                gs(context, 'Type de mouvement', 'Movement type', 'Aina ya mwendo'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: gtmInk),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _TypeChip(
                    label: gs(context, 'Revenu', 'Income', 'Mapato'),
                    icon: Icons.south_west_rounded,
                    color: gtmMint,
                    selected: _type == GtmFinancialTransactionModel.income,
                    onTap: () => setState(() => _type = GtmFinancialTransactionModel.income),
                  ),
                  _TypeChip(
                    label: gs(context, 'Dépense', 'Expense', 'Matumizi'),
                    icon: Icons.north_east_rounded,
                    color: gtmCoral,
                    selected: _type == GtmFinancialTransactionModel.expense,
                    onTap: () => setState(() => _type = GtmFinancialTransactionModel.expense),
                  ),
                  _TypeChip(
                    label: gs(context, 'Transfert', 'Transfer', 'Uhamisho'),
                    icon: Icons.swap_horiz_rounded,
                    color: gtmIris,
                    selected: _type == GtmFinancialTransactionModel.transfer,
                    onTap: widget.accounts.length >= 2
                        ? () => setState(() => _type = GtmFinancialTransactionModel.transfer)
                        : null,
                    disabled: widget.accounts.length < 2,
                  ),
                  _TypeChip(
                    label: gs(context, 'Ajustement', 'Adjustment', 'Marekebisho'),
                    icon: Icons.tune_rounded,
                    color: gtmAmber,
                    selected: _type == GtmFinancialTransactionModel.adjustment,
                    onTap: () => setState(() => _type = GtmFinancialTransactionModel.adjustment),
                  ),
                ],
              ),
              if (widget.accounts.length < 2)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    gs(context, 'Créez au moins 2 comptes pour les transferts', 'Create at least 2 accounts for transfers', 'Tengeneza angalau akaunti 2 kwa uhamisho'),
                    style: const TextStyle(fontSize: 10, color: gtmSoft),
                  ),
                ),
              const SizedBox(height: 16),
              _InputField(
                controller: _descriptionController,
                label: gs(context, 'Description *', 'Description *', 'Maelezo *'),
                hint: gs(context, 'Ex. : Paiement loyer bureau', 'E.g. Office rent payment', 'Mfano: Malipo ya kodi ya ofisi'),
                icon: Icons.edit_note_rounded,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? gs(context, 'Description requise', 'Description required', 'Maelezo yanahitajika')
                    : null,
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _amountController,
                label: gs(context, 'Montant *', 'Amount *', 'Kiasi *'),
                hint: '0.00',
                icon: Icons.attach_money_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final a = double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (a == null || a <= 0) {
                    return gs(context, 'Montant invalide', 'Invalid amount', 'Kiasi si sahihi');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _AccountDropdown(
                label: _type == GtmFinancialTransactionModel.transfer
                    ? gs(context, 'Compte source *', 'Source account *', 'Akaunti chanzo *')
                    : gs(context, 'Compte *', 'Account *', 'Akaunti *'),
                accounts: widget.accounts,
                value: _accountId,
                onChanged: (v) => setState(() => _accountId = v),
              ),
              if (_type == GtmFinancialTransactionModel.transfer) ...[
                const SizedBox(height: 12),
                _AccountDropdown(
                  label: gs(context, 'Compte destinataire *', 'Destination account *', 'Akaunti ya lengo *'),
                  accounts: widget.accounts.where((a) => a.id != _accountId).toList(),
                  value: _relatedAccountId,
                  onChanged: (v) => setState(() => _relatedAccountId = v),
                ),
              ],
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(13),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: gs(context, 'Date', 'Date', 'Tarehe'),
                    prefixIcon: const Icon(Icons.calendar_today_outlined, size: 19, color: gtmSoft),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: const BorderSide(color: gtmLine),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  child: Text(
                    _formatDate(_date),
                    style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _paymentMethod,
                decoration: InputDecoration(
                  labelText: gs(context, 'Mode de paiement', 'Payment method', 'Njia ya malipo'),
                  prefixIcon: const Icon(Icons.payment_rounded, size: 19, color: gtmSoft),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: gtmLine),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: [
                  DropdownMenuItem<String>(
                    value: null,
                    child: Text(gs(context, 'Non spécifié', 'Not specified', 'Haijabainishwa')),
                  ),
                  for (final m in GtmFinancialTransactionModel.paymentMethods)
                    DropdownMenuItem<String>(value: m, child: Text(_paymentMethodLabel(m))),
                ],
                onChanged: (v) => setState(() => _paymentMethod = v),
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _referenceController,
                label: gs(context, 'Référence interne', 'Internal reference', 'Marejeleo ya ndani'),
                hint: gs(context, 'Ex. : N° facture', 'E.g. Invoice #', 'Mfano: Namba ya ankara'),
                icon: Icons.tag_rounded,
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _externalRefController,
                label: gs(context, 'Référence externe', 'External reference', 'Marejeleo ya nje'),
                hint: gs(context, 'Ex. : N° transaction bancaire', 'E.g. Bank transaction #', 'Mfano: Namba ya muamala wa benki'),
                icon: Icons.link_rounded,
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _notesController,
                label: gs(context, 'Notes', 'Notes', 'Maelezo'),
                maxLines: 3,
                icon: Icons.notes_rounded,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 51,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded, size: 19),
                  label: Text(
                    gs(context, 'Créer la transaction', 'Create transaction', 'Tengeneza muamala'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                gs(
                  context,
                  'La transaction sera créée en statut "En attente". Comptabilisez-la pour impacter les soldes.',
                  'Transaction will be created as "Pending". Post it to impact balances.',
                  'Muamala utatengenezwa kama "Inasubiri". Uthibitishe ili kuathiri salio.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: gtmSoft, fontSize: 10, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _paymentMethodLabel(String method) {
    switch (method) {
      case 'cash':
        return gs(context, 'Espèces', 'Cash', 'Taslimu');
      case 'bank_transfer':
        return gs(context, 'Virement bancaire', 'Bank transfer', 'Uhamisho wa benki');
      case 'mobile_money':
        return 'Mobile Money';
      case 'card':
        return gs(context, 'Carte', 'Card', 'Kadi');
      case 'cheque':
        return gs(context, 'Chèque', 'Cheque', 'Hundi');
      default:
        return gs(context, 'Autre', 'Other', 'Nyingine');
    }
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
    this.disabled = false,
  });
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.15) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : (disabled ? gtmLine.withOpacity(0.5) : gtmLine),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: disabled ? gtmSoft.withOpacity(0.4) : (selected ? color : gtmSoft)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: disabled ? gtmSoft.withOpacity(0.4) : (selected ? color : gtmInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(color: gtmInk, fontSize: 12, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon != null ? Icon(icon, size: 19, color: gtmSoft) : null,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 12),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmCoral),
        ),
      ),
    );
  }
}

class _AccountDropdown extends StatelessWidget {
  const _AccountDropdown({
    required this.label,
    required this.accounts,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<GtmFinancialAccountModel> accounts;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 19, color: gtmSoft),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmLine),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      isExpanded: true,
      items: accounts.map((a) {
        return DropdownMenuItem<String>(
          value: a.id,
          child: Text(
            '${a.name} · ${a.currency}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        );
      }).toList(),
      onChanged: onChanged,
      validator: (v) => v == null ? gs(context, 'Compte requis', 'Account required', 'Akaunti inahitajika') : null,
    );
  }
}
