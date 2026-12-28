
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_revenues_page.dart
//
// SONA S.I — Go to Market · Revenues
// Gestion des revenus, suivi des montants reçus et des soldes à encaisser.
// Les encaissements liés aux factures ne doivent pas créer de doublons.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_revenue_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmRevenuesPage extends ConsumerStatefulWidget {
  const GtmRevenuesPage({super.key});

  @override
  ConsumerState<GtmRevenuesPage> createState() => _GtmRevenuesPageState();
}

class _GtmRevenuesPageState extends ConsumerState<GtmRevenuesPage> {
  String _filter = 'all';

  Future<void> _refresh() async {
    ref.invalidate(gtmRevenuesProvider);
    await ref.read(gtmRevenuesProvider.future);
  }

  List<GtmRevenueModel> _filtered(List<GtmRevenueModel> revenues) {
    if (_filter == 'all') return revenues;
    if (_filter == 'outstanding') {
      return revenues.where((r) => r.hasOutstandingBalance).toList();
    }
    return revenues.where((r) => r.status == _filter).toList();
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'sale':
        return 'Vente';
      case 'service':
        return 'Service';
      case 'investment':
        return 'Investissement';
      case 'refund':
        return 'Remboursement';
      default:
        return 'Autre';
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'En attente';
      case 'partially_received':
        return 'Partiellement reçu';
      case 'received':
        return 'Reçu';
      case 'overdue':
        return 'En retard';
      case 'cancelled':
        return 'Annulé';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'received':
        return gtmMint;
      case 'partially_received':
      case 'pending':
        return gtmAmber;
      case 'overdue':
      case 'cancelled':
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  Future<void> _openCreateForm(Map<String, dynamic> shop) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _GtmRevenueFormSheet(
        shopId: shop['id']?.toString() ?? '',
        onSubmit: (revenue) async {
          try {
            await ref.read(gtmFinanceActionsProvider).createRevenue(revenue);

            if (!mounted) return;

            Navigator.of(sheetContext).pop();
            gtmToast(context, 'Revenu enregistré.');
            ref.invalidate(gtmRevenuesProvider);
          } catch (e) {
            if (!mounted) return;
            gtmError(context, e);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(gtmShopProvider);
    final revenuesAsync = ref.watch(gtmRevenuesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        foregroundColor: gtmInk,
        elevation: 0,
        title: const Text(
          'Revenus',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: shopAsync.when(
        data: (shop) => FloatingActionButton.extended(
          onPressed: () => _openCreateForm(shop),
          backgroundColor: gtmIris,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Ajouter un revenu'),
        ),
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
            children: [
              _intro(),
              const SizedBox(height: 16),
              revenuesAsync.when(
                data: (revenues) => _summary(revenues),
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 20),
              _filters(),
              const SizedBox(height: 15),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Historique des revenus',
                      style: TextStyle(
                        color: gtmInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  revenuesAsync.when(
                    data: (items) => Text(
                      '${_filtered(items).length} résultat(s)',
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 11,
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              revenuesAsync.when(
                data: (revenues) {
                  final items = _filtered(revenues);

                  if (items.isEmpty) return _empty();

                  return Column(
                    children: items
                        .map(
                          (revenue) => Padding(
                            padding: const EdgeInsets.only(bottom: 11),
                            child: _revenueCard(revenue),
                          ),
                        )
                        .toList(),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.all(35),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => _error(error),
              ),
              const SizedBox(height: 12),
              _accountingNotice(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _intro() {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF29265F), Color(0xFF5149A4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.trending_up_rounded,
            color: Colors.white,
            size: 30,
          ),
          SizedBox(height: 13),
          Text(
            'Suivi des revenus',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Centralisez les revenus de votre activité et suivez '
            'ce qui a été reçu ou reste à encaisser.',
            style: TextStyle(
              color: Color(0xFFDCD9FF),
              height: 1.45,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(List<GtmRevenueModel> revenues) {
    double total = 0;
    double received = 0;
    double outstanding = 0;

    for (final revenue in revenues) {
      if (revenue.status == 'cancelled') continue;
      total += revenue.effectiveTotal;
      received += revenue.receivedAmount;
      outstanding += revenue.outstandingAmount;
    }

    final currency = revenues.isNotEmpty ? revenues.first.currency : 'USD';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _metric(
                title: 'Revenus enregistrés',
                value: gtmMoney(total, currency),
                icon: Icons.account_balance_wallet_outlined,
                color: gtmIris,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _metric(
                title: 'Montant reçu',
                value: gtmMoney(received, currency),
                icon: Icons.check_circle_outline_rounded,
                color: gtmMint,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _metric(
          title: 'Reste à encaisser',
          value: gtmMoney(outstanding, currency),
          icon: Icons.hourglass_bottom_rounded,
          color: gtmAmber,
          fullWidth: true,
        ),
      ],
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 11),
          Text(
            title,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters() {
    final options = [
      ('all', 'Tout'),
      ('pending', 'En attente'),
      ('partially_received', 'Partiels'),
      ('received', 'Reçus'),
      ('overdue', 'En retard'),
      ('outstanding', 'À encaisser'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((option) {
          final selected = _filter == option.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: ChoiceChip(
              label: Text(option.$2),
              selected: selected,
              onSelected: (_) => setState(() => _filter = option.$1),
              selectedColor: gtmIris.withValues(alpha: 0.13),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? gtmIris : gtmLine,
              ),
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmSoft,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _revenueCard(GtmRevenueModel revenue) {
    final statusColor = _statusColor(revenue.status);

    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: () => _showDetails(revenue),
      child: Container(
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
                Expanded(
                  child: Text(
                    revenue.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  gtmMoney(revenue.effectiveTotal, revenue.currency),
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  _typeLabel(revenue.revenueType),
                  style: const TextStyle(
                    color: gtmIris,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                if (revenue.customerName != null &&
                    revenue.customerName!.isNotEmpty)
                  Expanded(
                    child: Text(
                      '· ${revenue.customerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 11,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                Text(
                  _dateLabel(revenue.revenueDate),
                  style: const TextStyle(
                    color: gtmSoft,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: revenue.collectionPercentage.clamp(0.0, 1.0),
                backgroundColor: gtmBg,
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Reçu : ${gtmMoney(revenue.receivedAmount, revenue.currency)}',
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  _statusLabel(revenue.status),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if (revenue.invoiceId != null) ...[
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 13,
                    color: gtmSoft,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Associé à une facture',
                    style: TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDetails(GtmRevenueModel revenue) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(25),
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Détails du revenu',
                      style: TextStyle(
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
              const SizedBox(height: 10),
              _detailLine('Titre', revenue.title),
              _detailLine('Type', _typeLabel(revenue.revenueType)),
              _detailLine(
                'Montant total',
                gtmMoney(revenue.effectiveTotal, revenue.currency),
              ),
              _detailLine(
                'Montant reçu',
                gtmMoney(revenue.receivedAmount, revenue.currency),
              ),
              _detailLine(
                'Reste à encaisser',
                gtmMoney(revenue.outstandingAmount, revenue.currency),
              ),
              _detailLine('Statut', _statusLabel(revenue.status)),
              _detailLine('Date du revenu', _dateLabel(revenue.revenueDate)),
              if (revenue.dueDate != null)
                _detailLine('Échéance', _dateLabel(revenue.dueDate!)),
              if (revenue.customerName != null)
                _detailLine('Client', revenue.customerName!),
              if (revenue.reference != null)
                _detailLine('Référence', revenue.reference!),
              if (revenue.invoiceId != null)
                _detailLine('Facture liée', revenue.invoiceId!),
              if (revenue.description != null &&
                  revenue.description!.isNotEmpty)
                _detailLine('Description', revenue.description!),
              if (revenue.notes != null && revenue.notes!.isNotEmpty)
                _detailLine('Notes', revenue.notes!),
              const SizedBox(height: 14),
              const Text(
                'Les montants reçus sont mis à jour à partir des '
                'encaissements validés. Ils ne sont pas modifiables '
                'depuis cette fiche.',
                style: TextStyle(
                  color: gtmSoft,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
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

  Widget _accountingNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmIris.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmIris.withValues(alpha: 0.15)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: gtmIris,
            size: 19,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Attention : un revenu issu d’une facture ne doit pas '
              'être créé une seconde fois lors de son paiement. '
              'Le paiement constitue un encaissement, pas un nouveau revenu.',
              style: TextStyle(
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

  Widget _empty() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 30,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.trending_up_rounded,
            color: gtmSoft,
            size: 38,
          ),
          SizedBox(height: 12),
          Text(
            'Aucun revenu trouvé',
            style: TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Les revenus correspondant à ce filtre apparaîtront ici.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: gtmSoft,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _error(Object error) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Impossible de charger les revenus.',
            style: TextStyle(
              color: gtmCoral,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            error.toString(),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 11,
            ),
          ),
          TextButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime date) {
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _GtmRevenueFormSheet extends StatefulWidget {
  const _GtmRevenueFormSheet({
    required this.shopId,
    required this.onSubmit,
  });

  final String shopId;
  final Future<void> Function(GtmRevenueModel revenue) onSubmit;

  @override
  State<_GtmRevenueFormSheet> createState() => _GtmRevenueFormSheetState();
}

class _GtmRevenueFormSheetState extends State<_GtmRevenueFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _taxController = TextEditingController(text: '0');
  final _customerController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  String _revenueType = 'other';
  String _currency = 'USD';
  DateTime _revenueDate = DateTime.now();
  DateTime? _dueDate;
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _taxController.dispose();
    _customerController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool dueDate}) async {
    final initial = dueDate ? (_dueDate ?? _revenueDate) : _revenueDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      if (dueDate) {
        _dueDate = picked;
      } else {
        _revenueDate = picked;
      }
    });
  }

  double? _number(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = _number(_amountController.text);
    final tax = _number(_taxController.text) ?? 0;

    if (amount == null || amount <= 0 || tax < 0) {
      gtmToast(context, 'Vérifiez les montants saisis.');
      return;
    }

    final userId = gtmDb.auth.currentUser?.id;

    final revenue = GtmRevenueModel(
      shopId: widget.shopId,
      ownerId: userId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      revenueType: _revenueType,
      amount: amount,
      taxAmount: tax,
      currency: _currency,
      revenueDate: _revenueDate,
      dueDate: _dueDate,
      customerName: _customerController.text.trim().isEmpty
          ? null
          : _customerController.text.trim(),
      reference: _referenceController.text.trim().isEmpty
          ? null
          : _referenceController.text.trim(),
      status: 'pending',
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdBy: userId,
    );

    setState(() => _saving = true);

    try {
      await widget.onSubmit(revenue);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(25),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Nouveau revenu',
                        style: TextStyle(
                          color: gtmInk,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _label('Nature du revenu'),
                DropdownButtonFormField<String>(
                  value: _revenueType,
                  isExpanded: true,
                  decoration: _decoration(
                    'Type de revenu',
                    Icons.category_outlined,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'other',
                      child: Text('Autre revenu'),
                    ),
                    DropdownMenuItem(
                      value: 'service',
                      child: Text('Prestation de service'),
                    ),
                    DropdownMenuItem(
                      value: 'investment',
                      child: Text('Investissement'),
                    ),
                    DropdownMenuItem(
                      value: 'sale',
                      child: Text('Vente'),
                    ),
                    DropdownMenuItem(
                      value: 'refund',
                      child: Text('Remboursement'),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _revenueType = value);
                          }
                        },
                ),
                const SizedBox(height: 14),
                _label('Intitulé'),
                TextFormField(
                  controller: _titleController,
                  decoration: _decoration(
                    'Ex. Prestation de conseil',
                    Icons.edit_note_rounded,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'L’intitulé est obligatoire.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _label('Description (facultatif)'),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: _decoration(
                    'Description du revenu',
                    Icons.notes_rounded,
                  ),
                ),
                const SizedBox(height: 14),
                _label('Montant hors taxe'),
                TextFormField(
                  controller: _amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _decoration(
                    '0.00',
                    Icons.payments_outlined,
                  ),
                  validator: (value) {
                    final amount = _number(value ?? '');
                    if (amount == null || amount <= 0) {
                      return 'Entrez un montant valide.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _label('Taxe'),
                TextFormField(
                  controller: _taxController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _decoration(
                    '0.00',
                    Icons.percent_rounded,
                  ),
                  validator: (value) {
                    final tax = _number(value ?? '');
                    if (tax == null || tax < 0) {
                      return 'Entrez une taxe valide.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                _label('Devise'),
                DropdownButtonFormField<String>(
                  value: _currency,
                  decoration: _decoration(
                    'Devise',
                    Icons.currency_exchange_rounded,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'USD', child: Text('USD')),
                    DropdownMenuItem(value: 'CDF', child: Text('CDF')),
                    DropdownMenuItem(value: 'TZS', child: Text('TZS')),
                    DropdownMenuItem(value: 'KES', child: Text('KES')),
                    DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                    DropdownMenuItem(value: 'ZMW', child: Text('ZMW')),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _currency = value);
                          }
                        },
                ),
                const SizedBox(height: 14),
                _label('Date du revenu'),
                _dateField(
                  _revenueDate,
                  () => _pickDate(dueDate: false),
                ),
                const SizedBox(height: 14),
                _label('Date limite d’encaissement (facultatif)'),
                _dateField(
                  _dueDate,
                  () => _pickDate(dueDate: true),
                  placeholder: 'Aucune échéance définie',
                ),
                const SizedBox(height: 14),
                _label('Client (facultatif)'),
                TextFormField(
                  controller: _customerController,
                  decoration: _decoration(
                    'Nom du client',
                    Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 14),
                _label('Référence (facultatif)'),
                TextFormField(
                  controller: _referenceController,
                  decoration: _decoration(
                    'Référence interne',
                    Icons.tag_rounded,
                  ),
                ),
                const SizedBox(height: 14),
                _label('Notes (facultatif)'),
                TextFormField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: _decoration(
                    'Informations complémentaires',
                    Icons.sticky_note_2_outlined,
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: gtmAmber.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Text(
                    'Ce formulaire enregistre un revenu à encaisser. '
                    'Le montant reçu sera actualisé séparément lors '
                    'de la validation d’un encaissement.',
                    style: TextStyle(
                      color: gtmInk,
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 51,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: gtmIris,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _saving ? 'Enregistrement...' : 'Enregistrer le revenu',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        text,
        style: const TextStyle(
          color: gtmInk,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _dateField(
    DateTime? date,
    VoidCallback onTap, {
    String placeholder = 'Choisir une date',
  }) {
    final label = date == null
        ? placeholder
        : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';

    return InkWell(
      onTap: _saving ? null : onTap,
      borderRadius: BorderRadius.circular(13),
      child: InputDecorator(
        decoration: _decoration(
          placeholder,
          Icons.calendar_today_rounded,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: date == null ? gtmSoft : gtmInk,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 19, color: gtmSoft),
      filled: true,
      fillColor: gtmBg,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 14,
      ),
      hintStyle: const TextStyle(
        color: gtmSoft,
        fontSize: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: gtmLine),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: gtmLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: gtmIris, width: 1.4),
      ),
    );
  }
}
