// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_expense_form_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';

class GtmExpenseFormPage extends ConsumerStatefulWidget {
  const GtmExpenseFormPage({
    super.key,
    this.expense,
    this.initialDate,
  });

  /// Si fourni, mode édition. Sinon, mode création.
  final GtmExpenseModel? expense;
  final DateTime? initialDate;

  @override
  ConsumerState<GtmExpenseFormPage> createState() => _GtmExpenseFormPageState();
}

class _GtmExpenseFormPageState extends ConsumerState<GtmExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _taxController = TextEditingController(text: '0');
  final _supplierController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  // State
  DateTime? _expenseDate;
  DateTime? _dueDate;
  String? _categoryId;
  String? _accountId;
  String? _paymentMethod;
  String _approvalStatus = GtmExpenseModel.approvalDraft;
  bool _isRecurring = false;
  String? _attachmentUrl;

  bool _isSaving = false;

  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();
    _expenseDate =
        widget.expense?.expenseDate ?? widget.initialDate ?? DateTime.now();
    _dueDate = widget.expense?.dueDate;

    if (_isEditing) {
      final e = widget.expense!;
      _titleController.text = e.title;
      _descriptionController.text = e.description ?? '';
      _amountController.text = e.amount.toStringAsFixed(2);
      _taxController.text = e.taxAmount.toStringAsFixed(2);
      _supplierController.text = e.supplierName ?? '';
      _referenceController.text = e.reference ?? '';
      _notesController.text = e.notes ?? '';
      _categoryId = e.categoryId;
      _accountId = e.accountId;
      _paymentMethod = e.paymentMethod;
      _approvalStatus = e.approvalStatus;
      _isRecurring = e.isRecurring;
      _attachmentUrl = e.attachmentUrl;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _taxController.dispose();
    _supplierController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double _parseAmount(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;
  }

  double get _amount => _parseAmount(_amountController.text);
  double get _tax => _parseAmount(_taxController.text);
  double get _total => _amount + _tax;

  Future<void> _selectDate({required bool dueDate}) async {
    final initial = dueDate
        ? (_dueDate ?? _expenseDate ?? DateTime.now())
        : (_expenseDate ?? DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: dueDate
          ? gs(context, 'Date d’échéance', 'Due date', 'Tarehe ya mwisho')
          : gs(context, 'Date de dépense', 'Expense date',
              'Tarehe ya matumizi'),
      cancelText: gs(context, 'Annuler', 'Cancel', 'Ghairi'),
      confirmText: gs(context, 'Confirmer', 'Confirm', 'Thibitisha'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF5140A8)),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      if (dueDate) {
        _dueDate = picked;
      } else {
        _expenseDate = picked;
      }
    });
  }

  String _dateLabel(DateTime? date) {
    if (date == null) {
      return gs(context, 'Non définie', 'Not set', 'Haijawekwa');
    }
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _save({bool submitForApproval = false}) async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    final shop = await ref.read(gtmShopProvider.future);
    if (!mounted) return;

    final shopId = shop?['id']?.toString();
    if (shopId == null || shopId.isEmpty) {
      _showError(
        gs(
          context,
          'Impossible d’identifier votre boutique.',
          'Unable to identify your shop.',
          'Imeshindikana kutambua duka lako.',
        ),
      );
      return;
    }

    final currency = shop?['currency']?.toString() ?? 'USD';
    final currentUserId = Supabase.instance.client.auth.currentUser?.id ?? '';

    final expense = GtmExpenseModel(
      id: widget.expense?.id,
      shopId: shopId,
      ownerId: widget.expense?.ownerId ?? currentUserId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      amount: _amount,
      taxAmount: _tax,
      currency: currency,
      expenseDate: _expenseDate ?? DateTime.now(),
      dueDate: _dueDate,
      categoryId: _categoryId,
      accountId: _accountId,
      supplierName: _supplierController.text.trim().isEmpty
          ? null
          : _supplierController.text.trim(),
      reference: _referenceController.text.trim().isEmpty
          ? null
          : _referenceController.text.trim(),
      paymentMethod: _paymentMethod ?? 'cash',
      approvalStatus: submitForApproval
          ? GtmExpenseModel.approvalPending
          : _approvalStatus,
      paymentStatus:
          widget.expense?.paymentStatus ?? GtmExpenseModel.paymentUnpaid,
      amountPaid: widget.expense?.amountPaid ?? 0,
      isRecurring: _isRecurring,
      attachmentUrl: _attachmentUrl,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: widget.expense?.createdAt,
      updatedAt: widget.expense?.updatedAt,
    );

    final errors = expense.validate();
    if (errors != null && errors.isNotEmpty) {
      _showError(errors);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final actions = ref.read(gtmExpenseActionsProvider);

      if (_isEditing) {
        await actions.update(expense);
      } else {
        await actions.create(expense);
      }

      if (!mounted) return;

      _showSuccess(
        _isEditing
            ? gs(
                context,
                'Dépense mise à jour avec succès.',
                'Expense updated successfully.',
                'Matumizi yamesasishwa kikamilifu.',
              )
            : gs(
                context,
                submitForApproval
                    ? 'Dépense soumise pour approbation.'
                    : 'Dépense enregistrée en brouillon.',
                submitForApproval
                    ? 'Expense submitted for approval.'
                    : 'Expense saved as draft.',
                submitForApproval
                    ? 'Matumizi yamewasilishwa kwa idhini.'
                    : 'Matumizi yamehifadhiwa kama rasimu.',
              ),
      );

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (!mounted) return;
      _showError(
        '${gs(context, 'Erreur lors de l’enregistrement', 'Error while saving', 'Hitilafu wakati wa kuhifadhi')}: $error',
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmCoral,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(gtmExpenseCategoriesProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: gtmInk,
        elevation: 0,
        title: Text(
          _isEditing
              ? gs(context, 'Modifier la dépense', 'Edit expense',
                  'Hariri matumizi')
              : gs(context, 'Nouvelle dépense', 'New expense',
                  'Matumizi mapya'),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: gtmInk,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
          children: [
            _buildIntro(context),
            const SizedBox(height: 20),
            _sectionTitle(
              context,
              gs(context, 'Informations générales', 'General information',
                  'Taarifa za jumla'),
              Icons.receipt_long_outlined,
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _titleController,
              label: gs(context, 'Intitulé de la dépense', 'Expense title',
                  'Jina la matumizi'),
              hint: gs(context, 'Ex. : Loyer du bureau', 'E.g. Office rent',
                  'Mfano: Kodi ya ofisi'),
              icon: Icons.edit_note_rounded,
              requiredField: true,
              maxLength: 120,
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _descriptionController,
              label: gs(context, 'Description', 'Description', 'Maelezo'),
              hint: gs(context, 'Détaillez la nature de cette dépense...',
                  'Describe this expense...', 'Eleza matumizi haya...'),
              icon: Icons.notes_rounded,
              maxLines: 3,
            ),
            const SizedBox(height: 22),
            _sectionTitle(
              context,
              gs(context, 'Montant et taxes', 'Amount and taxes',
                  'Kiasi na kodi'),
              Icons.payments_outlined,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _textField(
                    controller: _amountController,
                    label: gs(context, 'Montant', 'Amount', 'Kiasi'),
                    hint: '0.00',
                    icon: Icons.attach_money_rounded,
                    requiredField: true,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      final amount = _parseAmount(value ?? '');
                      if (value == null || value.trim().isEmpty) {
                        return gs(context, 'Montant requis', 'Amount required',
                            'Kiasi kinahitajika');
                      }
                      if (amount <= 0) {
                        return gs(context, 'Montant invalide',
                            'Invalid amount', 'Kiasi si sahihi');
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _textField(
                    controller: _taxController,
                    label: gs(context, 'Taxes', 'Tax', 'Kodi'),
                    hint: '0.00',
                    icon: Icons.percent_rounded,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      final tax = _parseAmount(value ?? '');
                      if (tax < 0) {
                        return gs(context, 'Valeur invalide', 'Invalid value',
                            'Thamani si sahihi');
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildTotalCard(context),
            const SizedBox(height: 22),
            _sectionTitle(
              context,
              gs(context, 'Dates', 'Dates', 'Tarehe'),
              Icons.calendar_month_outlined,
            ),
            const SizedBox(height: 12),
            _dateSelector(
              context,
              title: gs(context, 'Date de la dépense', 'Expense date',
                  'Tarehe ya matumizi'),
              date: _expenseDate,
              onTap: () => _selectDate(dueDate: false),
              requiredDate: true,
            ),
            const SizedBox(height: 10),
            _dateSelector(
              context,
              title: gs(context, 'Date d’échéance (facultative)',
                  'Due date (optional)', 'Tarehe ya mwisho (hiari)'),
              date: _dueDate,
              onTap: () => _selectDate(dueDate: true),
              onClear: _dueDate == null
                  ? null
                  : () => setState(() => _dueDate = null),
            ),
            const SizedBox(height: 22),
            _sectionTitle(
              context,
              gs(context, 'Catégorisation', 'Categorization', 'Uainishaji'),
              Icons.category_outlined,
            ),
            const SizedBox(height: 12),
            _buildCategorySelector(context, categoriesAsync),
            const SizedBox(height: 12),
            _buildAccountSelector(context, accountsAsync),
            const SizedBox(height: 22),
            _sectionTitle(
              context,
              gs(context, 'Paiement et fournisseur', 'Payment and supplier',
                  'Malipo na msambazaji'),
              Icons.account_balance_wallet_outlined,
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _supplierController,
              label: gs(context, 'Nom du fournisseur', 'Supplier name',
                  'Jina la msambazaji'),
              hint: gs(context, 'Nom de la personne ou entreprise',
                  'Person or company name', 'Jina la mtu au kampuni'),
              icon: Icons.storefront_outlined,
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _referenceController,
              label: gs(context, 'Référence', 'Reference',
                  'Nambari ya kumbukumbu'),
              hint: gs(
                  context,
                  'Facture, reçu ou numéro de référence',
                  'Invoice, receipt or reference number',
                  'Ankara, risiti au nambari ya kumbukumbu'),
              icon: Icons.tag_rounded,
            ),
            const SizedBox(height: 12),
            _buildPaymentMethodSelector(context),
            const SizedBox(height: 22),
            if (!_isEditing) ...[
              _sectionTitle(
                context,
                gs(context, 'Validation et suivi', 'Approval and tracking',
                    'Uidhinishaji na ufuatiliaji'),
                Icons.fact_check_outlined,
              ),
              const SizedBox(height: 12),
              _buildApprovalSelector(context),
              const SizedBox(height: 12),
            ],
            _buildRecurringSwitch(context),
            const SizedBox(height: 22),
            _sectionTitle(
              context,
              gs(context, 'Notes internes', 'Internal notes',
                  'Maelezo ya ndani'),
              Icons.sticky_note_2_outlined,
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _notesController,
              label: gs(context, 'Notes', 'Notes', 'Maelezo'),
              hint: gs(context, 'Informations complémentaires...',
                  'Additional information...', 'Taarifa za ziada...'),
              icon: Icons.notes_rounded,
              maxLines: 4,
            ),
            const SizedBox(height: 24),
            _buildActionButtons(context),
            const SizedBox(height: 10),
            Text(
              gs(
                context,
                'La dépense sera enregistrée avec le statut de validation choisi. Son paiement devra être enregistré séparément.',
                'The expense will be saved with the selected approval status. Its payment must be recorded separately.',
                'Matumizi yatahifadhiwa kwa hali ya uidhinishaji uliyochagua. Malipo yake yatarekodiwa tofauti.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 10,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntro(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(0.07),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmIris.withOpacity(0.13)),
      ),
      child: Row(
        children: [
          const Icon(Icons.add_card_rounded, color: gtmIris, size: 29),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              gs(
                context,
                'Enregistrez une charge pour suivre les coûts et la rentabilité de votre entreprise.',
                'Record an expense to track costs and business profitability.',
                'Rekodi matumizi ili kufuatilia gharama na faida ya biashara yako.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: gtmIris, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: gtmInk,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool requiredField = false,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: validator ??
          (requiredField
              ? (value) {
                  if (value == null || value.trim().isEmpty) {
                    return gs(context, 'Ce champ est obligatoire',
                        'This field is required', 'Sehemu hii inahitajika');
                  }
                  return null;
                }
              : null),
      style: const TextStyle(
        color: gtmInk,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 11),
        hintStyle: TextStyle(color: gtmSoft.withOpacity(0.65), fontSize: 11),
        prefixIcon: Icon(icon, color: gtmSoft, size: 19),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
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
          borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmCoral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmCoral, width: 1.3),
        ),
      ),
    );
  }

  Widget _buildTotalCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: gtmInk,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.calculate_outlined, color: Colors.white70, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(context, 'Total de la dépense', 'Expense total',
                  'Jumla ya matumizi'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${_total.toStringAsFixed(2)} ${widget.expense?.currency ?? 'USD'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateSelector(
    BuildContext context, {
    required String title,
    required DateTime? date,
    required VoidCallback onTap,
    bool requiredDate = false,
    VoidCallback? onClear,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined,
                  color: gtmSoft, size: 19),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: gtmSoft, fontSize: 10),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _dateLabel(date),
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded,
                      color: gtmSoft, size: 17),
                  visualDensity: VisualDensity.compact,
                )
              else
                const Icon(Icons.chevron_right_rounded, color: gtmSoft),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySelector(
    BuildContext context,
    AsyncValue<List<GtmExpenseCategoryModel>> categoriesAsync,
  ) {
    return categoriesAsync.when(
      loading: () => _selectorContainer(
        context,
        icon: Icons.category_outlined,
        child: Text(
          gs(context, 'Chargement des catégories...', 'Loading categories...',
              'Inapakia kategoria...'),
          style: const TextStyle(color: gtmSoft, fontSize: 11),
        ),
      ),
      error: (_, __) => _selectorContainer(
        context,
        icon: Icons.error_outline_rounded,
        child: Text(
          gs(context, 'Catégories indisponibles', 'Categories unavailable',
              'Kategoria hazipatikani'),
          style: const TextStyle(color: gtmCoral, fontSize: 11),
        ),
      ),
      data: (categories) {
        final activeCategories = categories.where((c) => c.isActive).toList();

        return _selectorContainer(
          context,
          icon: Icons.category_outlined,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: activeCategories.any((c) => c.id == _categoryId)
                  ? _categoryId
                  : null,
              isExpanded: true,
              hint: Text(
                gs(
                    context,
                    'Sélectionner une catégorie (facultatif)',
                    'Select a category (optional)',
                    'Chagua kategoria (hiari)'),
                style: const TextStyle(color: gtmSoft, fontSize: 11),
              ),
              items: activeCategories.map((category) {
                return DropdownMenuItem<String>(
                  value: category.id,
                  child: Text(
                    category.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) => setState(() => _categoryId = value),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAccountSelector(
    BuildContext context,
    AsyncValue<List<GtmFinancialAccountModel>> accountsAsync,
  ) {
    return accountsAsync.when(
      loading: () => _selectorContainer(
        context,
        icon: Icons.account_balance_outlined,
        child: Text(
          gs(context, 'Chargement des comptes...', 'Loading accounts...',
              'Inapakia akaunti...'),
          style: const TextStyle(color: gtmSoft, fontSize: 11),
        ),
      ),
      error: (_, __) => _selectorContainer(
        context,
        icon: Icons.error_outline_rounded,
        child: Text(
          gs(context, 'Comptes indisponibles', 'Accounts unavailable',
              'Akaunti hazipatikani'),
          style: const TextStyle(color: gtmCoral, fontSize: 11),
        ),
      ),
      data: (accounts) {
        final activeAccounts = accounts.where((a) => a.isActive).toList();

        return _selectorContainer(
          context,
          icon: Icons.account_balance_outlined,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: activeAccounts.any((a) => a.id == _accountId)
                  ? _accountId
                  : null,
              isExpanded: true,
              hint: Text(
                gs(
                    context,
                    'Sélectionner un compte (facultatif)',
                    'Select an account (optional)',
                    'Chagua akaunti (hiari)'),
                style: const TextStyle(color: gtmSoft, fontSize: 11),
              ),
              items: activeAccounts.map((account) {
                return DropdownMenuItem<String>(
                  value: account.id,
                  child: Text(
                    account.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) => setState(() => _accountId = value),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPaymentMethodSelector(BuildContext context) {
    final methods = <String, String>{
      'cash': gs(context, 'Espèces', 'Cash', 'Taslimu'),
      'bank_transfer': gs(context, 'Virement bancaire', 'Bank transfer',
          'Uhamisho wa benki'),
      'mobile_money':
          gs(context, 'Mobile Money', 'Mobile money', 'Pesa kwa simu'),
      'card': gs(context, 'Carte', 'Card', 'Kadi'),
      'cheque': gs(context, 'Chèque', 'Cheque', 'Hundi'),
      'other': gs(context, 'Autre', 'Other', 'Nyingine'),
    };

    return _selectorContainer(
      context,
      icon: Icons.payment_rounded,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: methods.containsKey(_paymentMethod) ? _paymentMethod : null,
          isExpanded: true,
          hint: Text(
            gs(context, 'Mode de paiement (facultatif)',
                'Payment method (optional)', 'Njia ya malipo (hiari)'),
            style: const TextStyle(color: gtmSoft, fontSize: 11),
          ),
          items: methods.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(
                entry.value,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(),
          onChanged: (value) => setState(() => _paymentMethod = value),
        ),
      ),
    );
  }

  Widget _buildApprovalSelector(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Statut initial de validation',
                'Initial approval status', 'Hali ya awali ya uidhinishaji'),
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _approvalChoice(
                context,
                value: GtmExpenseModel.approvalDraft,
                label: gs(context, 'Brouillon', 'Draft', 'Rasimu'),
              ),
              _approvalChoice(
                context,
                value: GtmExpenseModel.approvalPending,
                label: gs(context, 'En attente', 'Pending', 'Inasubiri'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _approvalChoice(
    BuildContext context, {
    required String value,
    required String label,
  }) {
    final selected = _approvalStatus == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _approvalStatus = value),
      selectedColor: gtmIris.withOpacity(0.12),
      backgroundColor: gtmBg,
      side: BorderSide(color: selected ? gtmIris : gtmLine),
      labelStyle: TextStyle(
        color: selected ? gtmIris : gtmSoft,
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
      ),
      showCheckmark: false,
    );
  }

  Widget _buildRecurringSwitch(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.repeat_rounded, color: gtmIris, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gs(context, 'Dépense récurrente', 'Recurring expense',
                      'Matumizi yanayojirudia'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  gs(
                      context,
                      'Cette dépense se répète régulièrement.',
                      'This expense repeats regularly.',
                      'Matumizi haya hujirudia mara kwa mara.'),
                  style: const TextStyle(color: gtmSoft, fontSize: 10),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _isRecurring,
            activeColor: gtmIris,
            onChanged: (value) => setState(() => _isRecurring = value),
          ),
        ],
      ),
    );
  }

  Widget _selectorContainer(
    BuildContext context, {
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Icon(icon, color: gtmSoft, size: 19),
          const SizedBox(width: 11),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    if (_isEditing) {
      // Mode édition : un seul bouton de mise à jour
      return SizedBox(
        height: 53,
        child: ElevatedButton(
          onPressed: _isSaving ? null : () => _save(),
          style: ElevatedButton.styleFrom(
            backgroundColor: gtmIris,
            foregroundColor: Colors.white,
            disabledBackgroundColor: gtmIris.withOpacity(0.5),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            elevation: 0,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.save_rounded, size: 19),
                    const SizedBox(width: 9),
                    Text(
                      gs(context, 'Mettre à jour', 'Update', 'Sasisha'),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
        ),
      );
    }

    // Mode création : deux boutons (brouillon + soumettre)
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 53,
            child: OutlinedButton(
              onPressed: _isSaving ? null : () => _save(),
              style: OutlinedButton.styleFrom(
                foregroundColor: gtmIris,
                side: BorderSide(color: gtmIris.withOpacity(0.35)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                          color: gtmIris, strokeWidth: 2),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.save_outlined, size: 19),
                        const SizedBox(width: 9),
                        Text(
                          gs(context, 'Brouillon', 'Draft', 'Rasimu'),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 53,
            child: ElevatedButton(
              onPressed:
                  _isSaving ? null : () => _save(submitForApproval: true),
              style: ElevatedButton.styleFrom(
                backgroundColor: gtmMint,
                foregroundColor: Colors.white,
                disabledBackgroundColor: gtmMint.withOpacity(0.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.send_rounded, size: 19),
                        const SizedBox(width: 9),
                        Text(
                          gs(context, 'Soumettre', 'Submit', 'Wasilisha'),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
