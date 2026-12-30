// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_expense_detail_page.dart
//
// NYIKA IA — Go to Market · Expenses & Finance
// Expense Detail Page : détails, workflow complet, historique des paiements.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';

class GtmExpenseDetailPage extends ConsumerStatefulWidget {
  const GtmExpenseDetailPage({
    super.key,
    required this.expenseId,
    this.onEdit,
  });

  final String expenseId;
  final VoidCallback? onEdit;

  @override
  ConsumerState<GtmExpenseDetailPage> createState() => _GtmExpenseDetailPageState();
}

class _GtmExpenseDetailPageState extends ConsumerState<GtmExpenseDetailPage> {
  bool _isLoading = false;

  Future<void> _refresh() async {
    ref.invalidate(gtmExpenseDetailProvider(widget.expenseId));
    ref.invalidate(gtmExpensePaymentsProvider(widget.expenseId));
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmExpenseStatsProvider);
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _submitExpense(GtmExpenseModel expense) async {
    if (!expense.canSubmit) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Soumettre pour approbation ?', 'Submit for approval?', 'Wasilisha kwa idhini?'),
      content: gs(
        context,
        'Cette dépense passera du statut brouillon à en attente d\'approbation.',
        'This expense will change from draft to pending approval.',
        'Matumizi haya yatabadilika kutoka rasimu hadi kusubiri idhini.',
      ),
      confirmLabel: gs(context, 'Soumettre', 'Submit', 'Wasilisha'),
      confirmColor: gtmAmber,
    );

    if (confirmed != true || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).submit(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Dépense soumise', 'Expense submitted', 'Matumizi yamewasilishwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _approveExpense(GtmExpenseModel expense) async {
    if (!expense.canApprove) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Approuver cette dépense ?', 'Approve this expense?', 'Idhinisha matumizi haya?'),
      content: gs(
        context,
        'Cette action validera la dépense. Le paiement reste une opération distincte.',
        'This action approves the expense. Payment remains a separate operation.',
        'Hatua hii itaidhinisha matumizi. Malipo ni hatua tofauti.',
      ),
      confirmLabel: gs(context, 'Approuver', 'Approve', 'Idhinisha'),
      confirmColor: gtmMint,
    );

    if (confirmed != true || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).approve(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Dépense approuvée', 'Expense approved', 'Matumizi yameidhinishwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _rejectExpense(GtmExpenseModel expense) async {
    if (!expense.canReject) return;

    final reason = await _showRejectDialog();
    if (reason == null || reason.trim().isEmpty || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).reject(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
            reason: reason.trim(),
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Dépense rejetée', 'Expense rejected', 'Matumizi yamekataliwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _reopenExpense(GtmExpenseModel expense) async {
    if (!expense.canReopen) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Rouvrir cette dépense ?', 'Reopen this expense?', 'Fungua tena matumizi haya?'),
      content: gs(
        context,
        'Cette dépense rejetée repassera en brouillon pour modification.',
        'This rejected expense will return to draft for editing.',
        'Matumizi haya yaliyokataliwa yatarudi kwenye rasimu kwa kuhaririwa.',
      ),
      confirmLabel: gs(context, 'Rouvrir', 'Reopen', 'Fungua tena'),
      confirmColor: gtmIris,
    );

    if (confirmed != true || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).reopen(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Dépense rouverte', 'Expense reopened', 'Matumizi yamefunguliwa tena'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cancelExpense(GtmExpenseModel expense) async {
    if (!expense.canCancel) return;

    final reason = await _showReasonDialog(
      title: gs(context, 'Annuler la dépense', 'Cancel expense', 'Ghairi matumizi'),
      label: gs(context, 'Motif d\'annulation', 'Cancellation reason', 'Sababu ya kughairi'),
    );

    if (reason == null || reason.trim().isEmpty || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).cancel(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
            reason: reason.trim(),
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Dépense annulée', 'Expense cancelled', 'Matumizi yameghairiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteDraft(GtmExpenseModel expense) async {
    if (!expense.canDelete) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Supprimer ce brouillon ?', 'Delete this draft?', 'Futa rasimu hii?'),
      content: gs(
        context,
        'Cette opération est définitive. Le brouillon sera supprimé.',
        'This operation is permanent. The draft will be deleted.',
        'Operesheni hii ni ya kudumu. Rasimu itafutwa.',
      ),
      confirmLabel: gs(context, 'Supprimer', 'Delete', 'Futa'),
      confirmColor: gtmCoral,
    );

    if (confirmed != true || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).deleteDraft(
            expenseId: expense.id!,
            shopId: shop['id'] as String,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Brouillon supprimé', 'Draft deleted', 'Rasimu imefutwa'));

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _recordPayment(GtmExpenseModel expense) async {
    if (!expense.canPay) return;

    final result = await _showPaymentDialog(expense);
    if (result == null || !mounted) return;

    try {
      setState(() => _isLoading = true);
      final shop = await ref.read(gtmShopProvider.future);
      if (shop == null) throw Exception('Boutique introuvable');

      await ref.read(gtmExpenseActionsProvider).recordPayment(
            expenseId: expense.id!,
            amount: result.amount,
            accountId: result.accountId,
            paymentMethod: result.method,
            reference: result.reference,
          );

      if (!mounted) return;
      _showSuccess(gs(context, 'Paiement enregistré', 'Payment recorded', 'Malipo yamerekodiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  Future<String?> _showRejectDialog() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          gs(context, 'Rejeter la dépense', 'Reject expense', 'Kataa matumizi'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              gs(
                context,
                'Indiquez le motif du rejet (obligatoire).',
                'Please provide a rejection reason (required).',
                'Taja sababu ya kukataa (lazima).',
              ),
              style: const TextStyle(fontSize: 12, color: gtmSoft),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: gs(context, 'Motif du rejet...', 'Rejection reason...', 'Sababu ya kukataa...'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmCoral),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(gs(context, 'Rejeter', 'Reject', 'Kataa')),
          ),
        ],
      ),
    );
  }

  Future<String?> _showReasonDialog({
    required String title,
    required String label,
  }) {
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

  Future<_PaymentInput?> _showPaymentDialog(GtmExpenseModel expense) {
    final amountController =
        TextEditingController(text: expense.balanceDue.toStringAsFixed(2));
    final referenceController = TextEditingController();
    String selectedMethod = 'cash';
    String? selectedAccountId;

    return showDialog<_PaymentInput>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            gs(context, 'Enregistrer un paiement', 'Record payment', 'Rekodi malipo'),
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
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        gs(context, 'Solde restant', 'Remaining balance', 'Salio lililosalia'),
                        style: const TextStyle(fontSize: 12, color: gtmSoft),
                      ),
                      Text(
                        gtmMoney(expense.balanceDue, expense.currency),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: gtmInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: gs(context, 'Montant', 'Amount', 'Kiasi'),
                    suffixText: expense.currency,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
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
                  gs(context, 'Mode de paiement', 'Payment method', 'Njia ya malipo'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final method in GtmExpenseModel.paymentMethods)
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
                      loading: () => const CircularProgressIndicator(),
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
                              child: Text(account.name),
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
    if (!mounted) return;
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
    if (!mounted) return;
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
    final expenseAsync = ref.watch(gtmExpenseDetailProvider(widget.expenseId));
    final paymentsAsync = ref.watch(gtmExpensePaymentsProvider(widget.expenseId));

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: gtmInk,
        elevation: 0,
        title: Text(
          gs(context, 'Détail de la dépense', 'Expense details', 'Maelezo ya gharama'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
          ),
        ],
      ),
      body: expenseAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
        error: (error, _) => _ErrorView(
          message: error.toString(),
          onRetry: _refresh,
        ),
        data: (expense) {
          if (expense == null) {
            return _EmptyView(
              message: gs(
                context,
                'Cette dépense est introuvable.',
                'This expense could not be found.',
                'Gharama hii haikupatikana.',
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: _ExpenseDetailContent(
              expense: expense,
              paymentsAsync: paymentsAsync.whenData((v) => v ?? const <Map<String, dynamic>>[]),
              isLoading: _isLoading,
              onEdit: widget.onEdit,
              onSubmit: () => _submitExpense(expense),
              onApprove: () => _approveExpense(expense),
              onReject: () => _rejectExpense(expense),
              onReopen: () => _reopenExpense(expense),
              onCancel: () => _cancelExpense(expense),
              onDeleteDraft: () => _deleteDraft(expense),
              onRecordPayment: () => _recordPayment(expense),
            ),
          );
        },
      ),
    );
  }
}

class _ExpenseDetailContent extends StatelessWidget {
  const _ExpenseDetailContent({
    required this.expense,
    required this.paymentsAsync,
    required this.isLoading,
    this.onEdit,
    required this.onSubmit,
    required this.onApprove,
    required this.onReject,
    required this.onReopen,
    required this.onCancel,
    required this.onDeleteDraft,
    required this.onRecordPayment,
  });

  final GtmExpenseModel expense;
  final AsyncValue<List<Map<String, dynamic>>> paymentsAsync;
  final bool isLoading;
  final VoidCallback? onEdit;
  final VoidCallback onSubmit;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onReopen;
  final VoidCallback onCancel;
  final VoidCallback onDeleteDraft;
  final VoidCallback onRecordPayment;

  String _date(DateTime? value) {
    if (value == null) return '—';
    return '${value.day.toString().padLeft(2, '0')}/'
        '${value.month.toString().padLeft(2, '0')}/'
        '${value.year}';
  }

  Color _approvalColor() {
    if (expense.isApproved) return gtmMint;
    if (expense.isRejected) return gtmCoral;
    if (expense.isDraft) return gtmSoft;
    return gtmAmber;
  }

  String _approvalLabel(BuildContext context) {
    if (expense.isApproved) {
      return gs(context, 'Approuvée', 'Approved', 'Imeidhinishwa');
    }
    if (expense.isRejected) {
      return gs(context, 'Rejetée', 'Rejected', 'Imekataliwa');
    }
    if (expense.isDraft) {
      return gs(context, 'Brouillon', 'Draft', 'Rasimu');
    }
    return gs(context, 'En attente', 'Pending', 'Inasubiri');
  }

  String _paymentLabel(BuildContext context) {
    switch (expense.paymentStatus) {
      case GtmExpenseModel.paymentPaid:
        return gs(context, 'Payée', 'Paid', 'Imelipwa');
      case GtmExpenseModel.paymentPartiallyPaid:
        return gs(context, 'Partiellement payée', 'Partially paid', 'Imelipwa sehemu');
      case GtmExpenseModel.paymentOverdue:
        return gs(context, 'En retard', 'Overdue', 'Imechelewa');
      case GtmExpenseModel.paymentCancelled:
        return gs(context, 'Annulée', 'Cancelled', 'Imeghairiwa');
      default:
        return gs(context, 'Non payée', 'Unpaid', 'Haijalipwa');
    }
  }

  Color _paymentColor() {
    if (expense.isPaid) return gtmMint;
    if (expense.isOverdue) return gtmCoral;
    return gtmAmber;
  }

  @override
  Widget build(BuildContext context) {
    final currency = expense.currency;
    final total = expense.effectiveTotal;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header card
          _AmountHeader(
            title: expense.title,
            amount: gtmMoney(total, currency),
            reference: expense.reference,
            recurring: expense.isRecurring,
            isLoading: isLoading,
          ),
          const SizedBox(height: 18),

          // Status tiles
          Row(
            children: [
              Expanded(
                child: _StatusTile(
                  label: gs(context, 'Validation', 'Approval', 'Uidhinishaji'),
                  value: _approvalLabel(context),
                  color: _approvalColor(),
                  icon: Icons.verified_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatusTile(
                  label: gs(context, 'Paiement', 'Payment', 'Malipo'),
                  value: _paymentLabel(context),
                  color: _paymentColor(),
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          // General info
          _Section(
            title: gs(context, 'Informations générales', 'General information', 'Taarifa za jumla'),
            children: [
              _InfoRow(
                label: gs(context, 'Date de dépense', 'Expense date', 'Tarehe ya gharama'),
                value: _date(expense.expenseDate),
                icon: Icons.calendar_today_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Date limite', 'Due date', 'Tarehe ya mwisho'),
                value: _date(expense.dueDate),
                icon: Icons.event_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Date de paiement', 'Payment date', 'Tarehe ya malipo'),
                value: _date(expense.paymentDate),
                icon: Icons.payments_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Fournisseur', 'Supplier', 'Mtoa huduma'),
                value: expense.supplierName ?? '—',
                icon: Icons.store_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Référence', 'Reference', 'Rejea'),
                value: expense.reference ?? '—',
                icon: Icons.tag_outlined,
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Financial breakdown
          _Section(
            title: gs(context, 'Détail financier', 'Financial breakdown', 'Muhtasari wa fedha'),
            children: [
              _InfoRow(
                label: gs(context, 'Montant de base', 'Base amount', 'Kiasi cha msingi'),
                value: gtmMoney(expense.amount, currency),
                icon: Icons.receipt_long_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Taxes', 'Taxes', 'Kodi'),
                value: gtmMoney(expense.taxAmount, currency),
                icon: Icons.percent_outlined,
              ),
              const Divider(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      gs(context, 'Total', 'Total', 'Jumla'),
                      style: const TextStyle(
                        color: gtmInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      gtmMoney(total, currency),
                      style: const TextStyle(
                        color: gtmIris,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                      ),
                    ),
                  ],
                ),
              ),
              if (expense.isPartiallyPaid) ...[
                const Divider(height: 22),
                _InfoRow(
                  label: gs(context, 'Déjà payé', 'Already paid', 'Tayari imelipwa'),
                  value: gtmMoney(expense.amountPaid, currency),
                  icon: Icons.check_circle_outline,
                ),
                _InfoRow(
                  label: gs(context, 'Solde restant', 'Remaining balance', 'Salio lililosalia'),
                  value: gtmMoney(expense.balanceDue, currency),
                  icon: Icons.schedule_outlined,
                  valueColor: gtmCoral,
                ),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // Payment and tracking
          _Section(
            title: gs(context, 'Paiement et suivi', 'Payment and tracking', 'Malipo na ufuatiliaji'),
            children: [
              _InfoRow(
                label: gs(context, 'Mode de paiement', 'Payment method', 'Njia ya malipo'),
                value: _paymentMethodLabel(context, expense.paymentMethod),
                icon: Icons.credit_card_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Compte financier', 'Financial account', 'Akaunti ya fedha'),
                value: expense.accountId ?? '—',
                icon: Icons.account_balance_outlined,
              ),
              _InfoRow(
                label: gs(context, 'Créée le', 'Created on', 'Limetengenezwa'),
                value: _date(expense.createdAt),
                icon: Icons.add_circle_outline,
              ),
              _InfoRow(
                label: gs(context, 'Dernière mise à jour', 'Last updated', 'Limesasishwa'),
                value: _date(expense.updatedAt),
                icon: Icons.update_outlined,
              ),
            ],
          ),

          // Description
          if ((expense.description ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _TextSection(
              title: gs(context, 'Description', 'Description', 'Maelezo'),
              content: expense.description!,
            ),
          ],

          // Internal notes
          if ((expense.notes ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _TextSection(
              title: gs(context, 'Notes internes', 'Internal notes', 'Maelezo ya ndani'),
              content: expense.notes!,
            ),
          ],

          // Rejection reason
          if ((expense.rejectedReason ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _TextSection(
              title: gs(context, 'Motif du rejet', 'Rejection reason', 'Sababu ya kukataliwa'),
              content: expense.rejectedReason!,
              accent: gtmCoral,
            ),
          ],

          // Attachment
          if ((expense.attachmentUrl ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            _AttachmentCard(
              url: expense.attachmentUrl!,
              onView: () {
                final uri = Uri.parse(expense.attachmentUrl!);
                launchUrl(uri, mode: LaunchMode.externalApplication);
              },
            ),
          ],

          // Payment history
          const SizedBox(height: 22),
          _PaymentHistorySection(paymentsAsync: paymentsAsync.whenData((v) => v ?? const <Map<String, dynamic>>[]), currency: currency),

          // Action buttons
          const SizedBox(height: 22),
          _buildActionButtons(context),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        // Draft actions
        if (expense.isDraft) ...[
          _ActionButton(
            label: gs(context, 'Soumettre pour approbation', 'Submit for approval', 'Wasilisha kwa idhini'),
            icon: Icons.send_outlined,
            color: gtmAmber,
            onPressed: isLoading ? null : onSubmit,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (onEdit != null)
                Expanded(
                  child: _ActionButton(
                    label: gs(context, 'Modifier', 'Edit', 'Hariri'),
                    icon: Icons.edit_outlined,
                    color: gtmIris,
                    onPressed: isLoading ? null : onEdit,
                    outlined: true,
                  ),
                ),
              if (onEdit != null) const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  label: gs(context, 'Supprimer', 'Delete', 'Futa'),
                  icon: Icons.delete_outline,
                  color: gtmCoral,
                  onPressed: isLoading ? null : onDeleteDraft,
                  outlined: true,
                ),
              ),
            ],
          ),
        ],

        // Pending actions
        if (expense.isPending) ...[
          _ActionButton(
            label: gs(context, 'Approuver la dépense', 'Approve expense', 'Idhinisha gharama'),
            icon: Icons.check_circle_outline,
            color: gtmMint,
            onPressed: isLoading ? null : onApprove,
          ),
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Rejeter la dépense', 'Reject expense', 'Kataa gharama'),
            icon: Icons.cancel_outlined,
            color: gtmCoral,
            outlined: true,
            onPressed: isLoading ? null : onReject,
          ),
        ],

        // Approved actions
        if (expense.isApproved && !expense.isPaid) ...[
          _ActionButton(
            label: gs(context, 'Enregistrer un paiement', 'Record payment', 'Rekodi malipo'),
            icon: Icons.payments_outlined,
            color: gtmMint,
            onPressed: isLoading ? null : onRecordPayment,
          ),
          const SizedBox(height: 10),
          _ActionButton(
            label: gs(context, 'Annuler la dépense', 'Cancel expense', 'Ghairi gharama'),
            icon: Icons.block_outlined,
            color: gtmCoral,
            outlined: true,
            onPressed: isLoading ? null : onCancel,
          ),
        ],

        // Rejected actions
        if (expense.isRejected) ...[
          _ActionButton(
            label: gs(context, 'Rouvrir la dépense', 'Reopen expense', 'Fungua tena gharama'),
            icon: Icons.replay_outlined,
            color: gtmIris,
            onPressed: isLoading ? null : onReopen,
          ),
        ],
      ],
    );
  }

  String _paymentMethodLabel(BuildContext context, String? method) {
    switch (method) {
      case GtmExpenseModel.methodCash:
        return gs(context, 'Espèces', 'Cash', 'Taslimu');
      case GtmExpenseModel.methodBankTransfer:
        return gs(context, 'Virement bancaire', 'Bank transfer', 'Uhamisho wa benki');
      case GtmExpenseModel.methodMobileMoney:
        return 'Mobile Money';
      case GtmExpenseModel.methodCard:
        return gs(context, 'Carte bancaire', 'Bank card', 'Kadi ya benki');
      case GtmExpenseModel.methodCheque:
        return gs(context, 'Chèque', 'Cheque', 'Hundi');
      case GtmExpenseModel.methodOther:
        return gs(context, 'Autre', 'Other', 'Nyingine');
      default:
        return '—';
    }
  }
}

// =============================================================================
// HELPER WIDGETS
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

class _AmountHeader extends StatelessWidget {
  const _AmountHeader({
    required this.title,
    required this.amount,
    this.reference,
    required this.recurring,
    required this.isLoading,
  });

  final String title;
  final String amount;
  final String? reference;
  final bool recurring;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [gtmInk, Color(0xFF5140A8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 15),
              Text(
                amount,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (reference != null && reference!.trim().isNotEmpty)
                    _HeaderTag(label: reference!),
                  if (recurring)
                    _HeaderTag(
                      label: gs(context, 'Récurrente', 'Recurring', 'Linalojirudia'),
                      icon: Icons.repeat,
                    ),
                ],
              ),
            ],
          ),
        ),
        if (isLoading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.3),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _HeaderTag extends StatelessWidget {
  const _HeaderTag({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 9),
          Text(
            label,
            style: const TextStyle(color: gtmSoft, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.icon,
    this.valueColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: gtmSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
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

class _TextSection extends StatelessWidget {
  const _TextSection({
    required this.title,
    required this.content,
    this.accent = gtmIris,
  });

  final String title;
  final String content;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            content,
            style: const TextStyle(
              color: gtmInk,
              height: 1.5,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentCard extends StatelessWidget {
  const _AttachmentCard({required this.url, required this.onView});

  final String url;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onView,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gtmLine),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: gtmIris.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.attach_file, color: gtmIris, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gs(context, 'Justificatif disponible', 'Attachment available', 'Faili linapatikana'),
                    style: const TextStyle(
                      color: gtmInk,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.open_in_new, color: gtmSoft, size: 18),
          ],
        ),
      ),
    );
  }
}

class _PaymentHistorySection extends StatelessWidget {
  const _PaymentHistorySection({
    required this.paymentsAsync,
    required this.currency,
  });

  final AsyncValue<List<Map<String, dynamic>>> paymentsAsync;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return paymentsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const SizedBox.shrink(),
      data: (payments) {
        if (payments.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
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
                  const Icon(Icons.history, color: gtmIris, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      gs(
                        context,
                        'Historique des paiements',
                        'Payment history',
                        'Historia ya malipo',
                      ),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: gtmIris.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${payments.length}',
                      style: const TextStyle(
                        color: gtmIris,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...payments.map((payment) => _PaymentTile(payment: payment, currency: currency)),
            ],
          ),
        );
      },
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.payment, required this.currency});

  final Map<String, dynamic> payment;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final amount = (payment['amount'] as num?)?.toDouble() ?? 0;
    final method = payment['payment_method'] as String? ?? 'other';
    final reference = payment['reference'] as String?;
    final date = payment['payment_date'] != null
        ? DateTime.parse(payment['payment_date'] as String)
        : null;

    final dateStr = date != null
        ? '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'
        : '—';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: gtmMint.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.payments_outlined, color: gtmMint, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _methodLabel(context, method),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: gtmInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reference ?? dateStr,
                  style: const TextStyle(fontSize: 10, color: gtmSoft),
                ),
              ],
            ),
          ),
          Text(
            gtmMoney(amount, currency),
            style: const TextStyle(
              color: gtmMint,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  String _methodLabel(BuildContext context, String method) {
    return switch (method) {
      'cash' => gs(context, 'Espèces', 'Cash', 'Taslimu'),
      'bank_transfer' => gs(context, 'Virement', 'Transfer', 'Uhamisho'),
      'mobile_money' => 'Mobile Money',
      'card' => gs(context, 'Carte', 'Card', 'Kadi'),
      'cheque' => gs(context, 'Chèque', 'Cheque', 'Hundi'),
      _ => gs(context, 'Autre', 'Other', 'Nyingine'),
    };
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
              icon: Icon(icon, size: 19),
              label: Text(label),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            )
          : FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 19),
              label: Text(label),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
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
            const Icon(Icons.error_outline, color: gtmCoral, size: 42),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Impossible de charger cette dépense.', 'Unable to load this expense.', 'Imeshindikana kupakia gharama hii.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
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

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.receipt_long_outlined, color: gtmSoft, size: 46),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
