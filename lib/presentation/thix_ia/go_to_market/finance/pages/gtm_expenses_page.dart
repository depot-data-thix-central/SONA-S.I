// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_expenses_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../widgets/gtm_expense_card.dart';

class GtmExpensesPage extends ConsumerStatefulWidget {
  const GtmExpensesPage({
    super.key,
    this.onCreateExpense,
    this.onOpenExpense,
    this.onOpenCategories,
  });

  final VoidCallback? onCreateExpense;
  final ValueChanged<GtmExpenseModel>? onOpenExpense;
  final VoidCallback? onOpenCategories;

  @override
  ConsumerState<GtmExpensesPage> createState() => _GtmExpensesPageState();
}

class _GtmExpensesPageState extends ConsumerState<GtmExpensesPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  String _selectedStatus = 'all';
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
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
      2 => 'approved',
      3 => 'paid',
      4 => 'overdue',
      _ => 'all',
    };
    setState(() => _selectedStatus = status);
    _applyFilters();
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmExpenseStatsProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  void _applyFilters() {
    ref.read(gtmExpenseFiltersProvider.notifier).state = GtmExpenseFilters(
      approvalStatus: _selectedStatus == 'all' ||
              _selectedStatus == 'paid' ||
              _selectedStatus == 'overdue'
          ? null
          : _selectedStatus,
      paymentStatus: _selectedStatus == 'paid'
          ? 'paid'
          : _selectedStatus == 'overdue'
              ? 'overdue'
              : null,
      startDate: _startDate,
      endDate: _endDate,
      query: _searchController.text.trim().isEmpty
          ? null
          : _searchController.text.trim(),
    );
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
      _applyFilters();
    }
  }

  void _clearDateRange() {
    setState(() {
      _startDate = null;
      _endDate = null;
    });
    _applyFilters();
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _submitExpense(GtmExpenseModel expense) async {
    if (!expense.canSubmit) return;
    try {
      await ref.read(gtmExpenseActionsProvider).submit(
            expenseId: expense.id!,
            shopId: expense.shopId,
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense soumise', 'Expense submitted', 'Matumizi yamewasilishwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _approveExpense(GtmExpenseModel expense) async {
    if (!expense.canApprove) return;
    final confirmed = await _confirmAction(
      title: gs(context, 'Approuver la dépense ?', 'Approve expense?', 'Idhinisha matumizi?'),
      content: gs(
        context,
        'Cette dépense sera marquée comme approuvée et pourra être payée.',
        'This expense will be marked as approved and can be paid.',
        'Matumizi haya yataidhinishwa na yanaweza kulipwa.',
      ),
      confirmLabel: gs(context, 'Approuver', 'Approve', 'Idhinisha'),
      confirmColor: gtmMint,
    );
    if (confirmed != true) return;

    try {
      await ref.read(gtmExpenseActionsProvider).approve(
            expenseId: expense.id!,
            shopId: expense.shopId,
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense approuvée', 'Expense approved', 'Matumizi yameidhinishwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _rejectExpense(GtmExpenseModel expense) async {
    if (!expense.canReject) return;

    final reason = await _showRejectDialog();
    if (reason == null || reason.trim().isEmpty) return;

    try {
      await ref.read(gtmExpenseActionsProvider).reject(
            expenseId: expense.id!,
            shopId: expense.shopId,
            reason: reason.trim(),
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense rejetée', 'Expense rejected', 'Matumizi yamekataliwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _reopenExpense(GtmExpenseModel expense) async {
    if (!expense.canReopen) return;
    final confirmed = await _confirmAction(
      title: gs(context, 'Rouvrir la dépense ?', 'Reopen expense?', 'Fungua upya matumizi?'),
      content: gs(
        context,
        'Cette dépense rejetée repassera en brouillon pour modification.',
        'This rejected expense will return to draft for editing.',
        'Matumizi haya yaliyokataliwa yatarudi kwenye rasimu kwa kuhaririwa.',
      ),
      confirmLabel: gs(context, 'Rouvrir', 'Reopen', 'Fungua upya'),
      confirmColor: gtmIris,
    );
    if (confirmed != true) return;

    try {
      await ref.read(gtmExpenseActionsProvider).reopen(
            expenseId: expense.id!,
            shopId: expense.shopId,
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense rouverte', 'Expense reopened', 'Matumizi yamefunguliwa upya'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _cancelExpense(GtmExpenseModel expense) async {
    if (!expense.canCancel) return;

    final reason = await _showReasonDialog(
      title: gs(context, 'Annuler la dépense', 'Cancel expense', 'Ghairi matumizi'),
      label: gs(context, 'Motif d\'annulation', 'Cancellation reason', 'Sababu ya kughairi'),
    );
    if (reason == null || reason.trim().isEmpty) return;

    try {
      await ref.read(gtmExpenseActionsProvider).cancel(
            expenseId: expense.id!,
            shopId: expense.shopId,
            reason: reason.trim(),
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense annulée', 'Expense cancelled', 'Matumizi yameghairiwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _deleteDraft(GtmExpenseModel expense) async {
    if (!expense.canDelete) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Supprimer la dépense ?', 'Delete expense?', 'Futa matumizi?'),
      content: gs(
        context,
        'Cette action est définitive. Le brouillon sera supprimé.',
        'This action is permanent. The draft will be deleted.',
        'Kitendo hiki ni cha kudumu. Rasimu itafutwa.',
      ),
      confirmLabel: gs(context, 'Supprimer', 'Delete', 'Futa'),
      confirmColor: gtmCoral,
    );
    if (confirmed != true) return;

    try {
      await ref.read(gtmExpenseActionsProvider).deleteDraft(
            expenseId: expense.id!,
            shopId: expense.shopId,
          );
      if (mounted) {
        _showSuccess(gs(context, 'Dépense supprimée', 'Expense deleted', 'Matumizi yamefutwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _recordPayment(GtmExpenseModel expense) async {
    if (!expense.canPay) return;

    final result = await _showPaymentDialog(expense);
    if (result == null) return;

    try {
      await ref.read(gtmExpenseActionsProvider).recordPayment(
            expenseId: expense.id!,
            amount: result.amount,
            accountId: result.accountId,
            paymentMethod: result.method,
            reference: result.reference,
          );
      if (mounted) {
        _showSuccess(gs(context, 'Paiement enregistré', 'Payment recorded', 'Malipo yamerekodiwa'));
      }
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  // ===========================================================================
  // DIALOGS
  // ===========================================================================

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
        content: Text(content, style: const TextStyle(fontSize: 13)),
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

  Future<_PaymentInput?> _showPaymentDialog(GtmExpenseModel expense) {
    final amountController =
        TextEditingController(text: expense.balanceDue.toStringAsFixed(2));
    final referenceController = TextEditingController();
    String selectedMethod = 'cash';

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
                Text(
                  '${gs(context, 'Solde restant', 'Remaining balance', 'Salio lililosalia')}: ${gtmMoney(expense.balanceDue, expense.currency)}',
                  style: const TextStyle(fontSize: 12, color: gtmSoft),
                ),
                const SizedBox(height: 12),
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
                if (amount == null || amount <= 0) return;
                Navigator.pop(
                  ctx,
                  _PaymentInput(
                    amount: amount,
                    accountId: '',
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
  // SNACKBARS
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
      ),
    );
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(gtmExpensesProvider);
    final statsAsync = ref.watch(gtmExpenseStatsProvider);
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
              gs(context, 'Dépenses', 'Expenses', 'Matumizi'),
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: gtmInk,
              ),
            ),
            Text(
              gs(
                context,
                'Gérez et suivez vos dépenses',
                'Manage and track your expenses',
                'Dhibiti na fuatilia matumizi yako',
              ),
              style: const TextStyle(
                fontSize: 11,
                color: gtmSoft,
                fontWeight: FontWeight.w500,
              ),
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
          isScrollable: false,
          labelColor: gtmIris,
          unselectedLabelColor: gtmSoft,
          indicatorColor: gtmIris,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          tabs: [
            Tab(text: gs(context, 'Toutes', 'All', 'Zote')),
            Tab(text: gs(context, 'En attente', 'Pending', 'Zinasubiri')),
            Tab(text: gs(context, 'Approuvées', 'Approved', 'Zimeidhinishwa')),
            Tab(text: gs(context, 'Payées', 'Paid', 'Zimelipwa')),
            Tab(text: gs(context, 'En retard', 'Overdue', 'Zimechelewa')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onCreateExpense,
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          gs(context, 'Nouvelle dépense', 'New expense', 'Matumizi mapya'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            _buildStatsCard(statsAsync.whenData((v) => v ?? const <String, dynamic>{}), currency),
            const SizedBox(height: 14),
            _buildSearchAndFilters(),
            const SizedBox(height: 14),
            expensesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator(color: gtmIris)),
              ),
              error: (error, _) => _buildErrorCard(error.toString()),
              data: (expenses) {
                if (expenses.isEmpty) {
                  return _buildEmptyState();
                }
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            gs(
                              context,
                              '${expenses.length} dépense(s)',
                              '${expenses.length} expense(s)',
                              'Matumizi ${expenses.length}',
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
                    ...expenses.map(
                      (expense) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GtmExpenseCard(
                          expense: expense,
                          onTap: () => widget.onOpenExpense?.call(expense),
                          onLongPress: () => _showActionsSheet(expense),
                          showActions: expense.approvalStatus == 'pending',
                          onApprove: () => _approveExpense(expense),
                          onReject: () => _rejectExpense(expense),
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
    final paidAmount = (stats['paid_amount'] as num?)?.toDouble() ?? 0;
    final pendingAmount = (stats['pending_amount'] as num?)?.toDouble() ?? 0;
    final approvedCount = (stats['approved_count'] as num?)?.toInt() ?? 0;
    final pendingCount = (stats['pending_count'] as num?)?.toInt() ?? 0;
    final overdueCount = (stats['overdue_count'] as num?)?.toInt() ?? 0;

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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: gtmCoral.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long_rounded, color: gtmCoral, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Total des dépenses', 'Total expenses', 'Jumla ya matumizi'),
                      style: const TextStyle(fontSize: 11, color: gtmSoft),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      gtmMoney(totalAmount, currency),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: gtmInk,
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
              _buildStatChip(
                gs(context, 'Payé', 'Paid', 'Lipelipwa'),
                gtmMoney(paidAmount, currency),
                gtmMint,
              ),
              const SizedBox(width: 8),
              _buildStatChip(
                gs(context, 'En attente', 'Pending', 'Inasubiri'),
                gtmMoney(pendingAmount, currency),
                gtmAmber,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildCountBadge(
                gs(context, 'Approuvées', 'Approved', 'Imeidhinishwa'),
                approvedCount,
                gtmMint,
              ),
              const SizedBox(width: 8),
              _buildCountBadge(
                gs(context, 'En attente', 'Pending', 'Inasubiri'),
                pendingCount,
                gtmAmber,
              ),
              const SizedBox(width: 8),
              if (overdueCount > 0)
                _buildCountBadge(
                  gs(context, 'En retard', 'Overdue', 'Imechelewa'),
                  overdueCount,
                  gtmCoral,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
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
          onChanged: (_) => _applyFilters(),
          decoration: InputDecoration(
            hintText: gs(
              context,
              'Rechercher une dépense, un fournisseur...',
              'Search expense, supplier...',
              'Tafuta matumizi, msambazaji...',
            ),
            hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      _applyFilters();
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
              borderSide: const BorderSide(color: gtmIris, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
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
                  side: BorderSide(
                    color: _startDate != null ? gtmIris : gtmLine,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            if (_startDate != null) ...[
              const SizedBox(width: 8),
              IconButton(
                onPressed: _clearDateRange,
                icon: const Icon(Icons.close_rounded, size: 18, color: gtmCoral),
                tooltip: gs(context, 'Effacer la période', 'Clear period', 'Futa kipindi'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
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
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 34,
              color: gtmSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            gs(
              context,
              'Aucune dépense',
              'No expenses',
              'Hakuna matumizi',
            ),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: gtmInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            gs(
              context,
              'Commencez par enregistrer votre première dépense.',
              'Start by recording your first expense.',
              'Anza kwa kurekodi matumizi yako ya kwanza.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: gtmSoft, height: 1.4),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: widget.onCreateExpense,
            icon: const Icon(Icons.add_rounded),
            label: Text(gs(context, 'Créer une dépense', 'Create expense', 'Tengeneza matumizi')),
            style: FilledButton.styleFrom(
              backgroundColor: gtmIris,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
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
            gs(
              context,
              'Erreur de chargement',
              'Loading error',
              'Hitilafu ya kupakia',
            ),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: gtmInk,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: gtmSoft),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
            style: OutlinedButton.styleFrom(
              foregroundColor: gtmIris,
              side: const BorderSide(color: gtmIris),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showActionsSheet(GtmExpenseModel expense) {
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
              decoration: BoxDecoration(
                color: gtmLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: gtmInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    gtmMoney(expense.effectiveTotal, expense.currency),
                    style: const TextStyle(
                      fontSize: 13,
                      color: gtmSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (expense.canEdit)
              _actionTile(
                icon: Icons.edit_rounded,
                label: gs(context, 'Modifier', 'Edit', 'Hariri'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onOpenExpense?.call(expense);
                },
              ),
            if (expense.canSubmit)
              _actionTile(
                icon: Icons.send_rounded,
                label: gs(context, 'Soumettre pour approbation', 'Submit for approval', 'Wasilisha kwa idhini'),
                color: gtmAmber,
                onTap: () {
                  Navigator.pop(ctx);
                  _submitExpense(expense);
                },
              ),
            if (expense.canApprove)
              _actionTile(
                icon: Icons.check_circle_rounded,
                label: gs(context, 'Approuver', 'Approve', 'Idhinisha'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _approveExpense(expense);
                },
              ),
            if (expense.canReject)
              _actionTile(
                icon: Icons.cancel_rounded,
                label: gs(context, 'Rejeter', 'Reject', 'Kataa'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _rejectExpense(expense);
                },
              ),
            if (expense.canReopen)
              _actionTile(
                icon: Icons.replay_rounded,
                label: gs(context, 'Rouvrir', 'Reopen', 'Fungua upya'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  _reopenExpense(expense);
                },
              ),
            if (expense.canPay)
              _actionTile(
                icon: Icons.payments_rounded,
                label: gs(context, 'Enregistrer un paiement', 'Record payment', 'Rekodi malipo'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _recordPayment(expense);
                },
              ),
            if (expense.canCancel && !expense.isDraft)
              _actionTile(
                icon: Icons.block_rounded,
                label: gs(context, 'Annuler', 'Cancel', 'Ghairi'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _cancelExpense(expense);
                },
              ),
            if (expense.canDelete)
              _actionTile(
                icon: Icons.delete_outline_rounded,
                label: gs(context, 'Supprimer', 'Delete', 'Futa'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteDraft(expense);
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
      title: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      onTap: onTap,
    );
  }
}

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
