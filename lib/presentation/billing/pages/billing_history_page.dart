
 // lib/presentation/billing/pages/billing_history_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/billing_provider.dart';

enum BillingHistoryTab {
  all,
  payments,
  invoices,
  refunds,
}

class BillingHistoryPage extends ConsumerStatefulWidget {
  const BillingHistoryPage({super.key});

  @override
  ConsumerState<BillingHistoryPage> createState() =>
      _BillingHistoryPageState();
}

class _BillingHistoryPageState
    extends ConsumerState<BillingHistoryPage> {
  final TextEditingController _searchController =
      TextEditingController();

  BillingHistoryTab _selectedTab = BillingHistoryTab.all;
  String _selectedStatus = 'all';

  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadHistory();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    if (_isRefreshing) return;

    setState(() => _isRefreshing = true);

    try {
      final notifier = ref.read(billingNotifierProvider.notifier);

      await Future.wait<void>(<Future<void>>[
        notifier.loadTransactions(),
        notifier.loadPaymentAttempts(),
        notifier.loadInvoices(),
        notifier.loadRefunds(),
      ]);
    } catch (_) {
      // Les erreurs sont remontées par le provider.
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Map<String, dynamic>? _toMap(dynamic value) {
    if (value == null) return null;

    if (value is Map<String, dynamic>) return value;

    if (value is Map) return Map<String, dynamic>.from(value);

    try {
      return Map<String, dynamic>.from(value.toJson() as Map);
    } catch (_) {
      return null;
    }
  }

  String _string(
    Map<String, dynamic>? map,
    String key, {
    String fallback = '—',
  }) {
    final value = map?[key];

    if (value == null) return fallback;

    final result = value.toString().trim();

    return result.isEmpty ? fallback : result;
  }

  num? _number(
    Map<String, dynamic>? map,
    String key,
  ) {
    final value = map?[key];

    if (value is num) return value;

    if (value is String) return num.tryParse(value);

    return null;
  }

  String _money(num? amount, String currency) {
    if (amount == null) return 'Montant indisponible';

    return '${amount.toStringAsFixed(2)} $currency';
  }

  String _date(dynamic value) {
    if (value == null) return 'Date inconnue';

    DateTime? date;

    if (value is DateTime) {
      date = value;
    } else if (value is String) {
      date = DateTime.tryParse(value);
    }

    if (date == null) return 'Date inconnue';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'success':
      case 'succeeded':
      case 'completed':
        return 'Réussi';

      case 'pending':
        return 'En attente';

      case 'processing':
        return 'En traitement';

      case 'failed':
        return 'Échoué';

      case 'cancelled':
      case 'canceled':
        return 'Annulé';

      case 'refunded':
        return 'Remboursé';

      case 'partially_refunded':
        return 'Partiellement remboursé';

      case 'issued':
        return 'Émise';

      case 'draft':
        return 'Brouillon';

      case 'overdue':
        return 'En retard';

      case 'void':
      case 'voided':
        return 'Annulée';

      default:
        return status.isEmpty ? 'Inconnu' : status;
    }
  }

  Color _statusColor(BuildContext context, String status) {
    final colors = Theme.of(context).colorScheme;

    switch (status.toLowerCase()) {
      case 'paid':
      case 'success':
      case 'succeeded':
      case 'completed':
      case 'issued':
        return Colors.green;

      case 'pending':
      case 'processing':
      case 'overdue':
        return Colors.orange;

      case 'failed':
      case 'cancelled':
      case 'canceled':
      case 'void':
      case 'voided':
        return colors.error;

      default:
        return colors.onSurfaceVariant;
    }
  }

  bool _matchesSearch(Map<String, dynamic>? data) {
    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) return true;

    final searchable = [
      data?['id'],
      data?['reference'],
      data?['transaction_id'],
      data?['invoice_number'],
      data?['payment_method'],
      data?['provider'],
      data?['description'],
    ].whereType<Object>().join(' ').toLowerCase();

    return searchable.contains(query);
  }

  bool _matchesStatus(Map<String, dynamic>? data) {
    if (_selectedStatus == 'all') return true;

    return _string(data, 'status', fallback: '')
            .toLowerCase() ==
        _selectedStatus;
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(billingNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historique de facturation'),
        actions: [
          IconButton(
            onPressed: _isRefreshing ? null : _loadHistory,
            tooltip: 'Actualiser',
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _buildError(error.toString()),
        data: (state) => _buildContent(context, state),
      ),
    );
  }

  Widget _buildContent(BuildContext context, BillingState state) {
    final payments = state.transactions;
    final invoices = state.invoices;
    final refunds = state.refunds;

    final paymentMaps = payments.map(_toMap).whereType<Map<String, dynamic>>();
    final invoiceMaps = invoices.map(_toMap).whereType<Map<String, dynamic>>();
    final refundMaps = refunds.map(_toMap).whereType<Map<String, dynamic>>();

    return RefreshIndicator(
      onRefresh: _loadHistory,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _buildHeader(context, payments.length, invoices.length),
          const SizedBox(height: 20),
          _buildSearch(),
          const SizedBox(height: 16),
          _buildTabs(context),
          const SizedBox(height: 14),
          _buildStatusFilter(context),
          const SizedBox(height: 20),
          if (_selectedTab == BillingHistoryTab.all ||
              _selectedTab == BillingHistoryTab.payments)
            ..._buildPaymentSection(context, paymentMaps.toList()),
          if (_selectedTab == BillingHistoryTab.all ||
              _selectedTab == BillingHistoryTab.invoices)
            ..._buildInvoiceSection(context, invoiceMaps.toList()),
          if (_selectedTab == BillingHistoryTab.all ||
              _selectedTab == BillingHistoryTab.refunds)
            ..._buildRefundSection(context, refundMaps.toList()),
          if (_selectedTab == BillingHistoryTab.all &&
              payments.isEmpty &&
              invoices.isEmpty &&
              refunds.isEmpty)
            _emptyState(context),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    int paymentCount,
    int invoiceCount,
  ) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Vos opérations',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$paymentCount transaction(s) · $invoiceCount facture(s)',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Rechercher une référence, facture...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  Widget _buildTabs(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _tab('Tout', BillingHistoryTab.all),
          _tab('Paiements', BillingHistoryTab.payments),
          _tab('Factures', BillingHistoryTab.invoices),
          _tab('Remboursements', BillingHistoryTab.refunds),
        ],
      ),
    );
  }

  Widget _tab(String label, BillingHistoryTab tab) {
    final selected = _selectedTab == tab;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _selectedTab = tab);
        },
        selectedColor: colors.primaryContainer,
      ),
    );
  }

  Widget _buildStatusFilter(BuildContext context) {
    const statuses = {
      'all': 'Tous les statuts',
      'paid': 'Réussi',
      'pending': 'En attente',
      'processing': 'En traitement',
      'failed': 'Échoué',
      'refunded': 'Remboursé',
      'overdue': 'En retard',
    };

    return DropdownButtonFormField<String>(
      value: _selectedStatus,
      decoration: const InputDecoration(
        labelText: 'Filtrer par statut',
        prefixIcon: Icon(Icons.filter_list),
        border: OutlineInputBorder(),
      ),
      items: statuses.entries.map((entry) {
        return DropdownMenuItem(
          value: entry.key,
          child: Text(entry.value),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;

        setState(() => _selectedStatus = value);
      },
    );
  }

  List<Widget> _buildPaymentSection(
    BuildContext context,
    List<Map<String, dynamic>> payments,
  ) {
    final filtered = payments.where((item) {
      return _matchesSearch(item) && _matchesStatus(item);
    }).toList();

    return [
      _sectionTitle('Transactions et paiements'),
      if (filtered.isEmpty)
        _emptyCategory(context, 'Aucun paiement correspondant.')
      else
        ...filtered.map(
          (item) => _historyCard(
            context,
            data: item,
            type: 'payment',
          ),
        ),
      const SizedBox(height: 22),
    ];
  }

  List<Widget> _buildInvoiceSection(
    BuildContext context,
    List<Map<String, dynamic>> invoices,
  ) {
    final filtered = invoices.where((item) {
      return _matchesSearch(item) && _matchesStatus(item);
    }).toList();

    return [
      _sectionTitle('Factures'),
      if (filtered.isEmpty)
        _emptyCategory(context, 'Aucune facture correspondante.')
      else
        ...filtered.map(
          (item) => _historyCard(
            context,
            data: item,
            type: 'invoice',
          ),
        ),
      const SizedBox(height: 22),
    ];
  }

  List<Widget> _buildRefundSection(
    BuildContext context,
    List<Map<String, dynamic>> refunds,
  ) {
    final filtered = refunds.where((item) {
      return _matchesSearch(item) && _matchesStatus(item);
    }).toList();

    return [
      _sectionTitle('Remboursements'),
      if (filtered.isEmpty)
        _emptyCategory(context, 'Aucun remboursement correspondant.')
      else
        ...filtered.map(
          (item) => _historyCard(
            context,
            data: item,
            type: 'refund',
          ),
        ),
    ];
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _historyCard(
    BuildContext context, {
    required Map<String, dynamic> data,
    required String type,
  }) {
    final colors = Theme.of(context).colorScheme;

    final status = _string(data, 'status', fallback: 'unknown');

    final reference = _string(
      data,
      type == 'invoice' ? 'invoice_number' : 'reference',
      fallback: _string(data, 'id', fallback: 'Opération'),
    );

    final amount = _number(
      data,
      type == 'invoice' ? 'total_amount' : 'amount',
    );

    final currency = _string(data, 'currency', fallback: 'USD');

    final date = data['created_at'] ??
        data['issued_at'] ??
        data['created_date'];

    final method = _string(
      data,
      'payment_method',
      fallback: _string(data, 'provider', fallback: ''),
    );

    final icon = switch (type) {
      'invoice' => Icons.description_outlined,
      'refund' => Icons.currency_exchange,
      _ => Icons.payments_outlined,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(icon, color: colors.onPrimaryContainer),
        ),
        title: Text(
          reference,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_date(date)),
              if (method.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(method),
              ],
              const SizedBox(height: 5),
              Text(
                _statusLabel(status),
                style: TextStyle(
                  color: _statusColor(context, status),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        trailing: Text(
          _money(amount, currency),
          textAlign: TextAlign.end,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _emptyCategory(BuildContext context, String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          const Text(
            'Aucune opération pour le moment',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 7),
          Text(
            'Vos paiements et factures apparaîtront ici.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44),
            const SizedBox(height: 14),
            const Text(
              'Impossible de charger l’historique',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loadHistory,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
