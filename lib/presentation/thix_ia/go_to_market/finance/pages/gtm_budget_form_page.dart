import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/gtm_finance_providers.dart';
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_budget_form_page.dart
//
// NYIKA IA — Go to Market · Finance / Budgets
// Formulaire de création/édition de budget avec validation complète,
// préréglages de période, sélection de catégorie et workflow avancé.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../providers/gtm_budget_providers.dart';
import '../providers/gtm_expense_providers.dart';

class GtmBudgetFormPage extends ConsumerStatefulWidget {
  const GtmBudgetFormPage({
    super.key,
    this.budget,
  });

  /// Si fourni, mode édition. Sinon, mode création.
  final GtmBudgetModel? budget;

  @override
  ConsumerState<GtmBudgetFormPage> createState() => _GtmBudgetFormPageState();
}

class _GtmBudgetFormPageState extends ConsumerState<GtmBudgetFormPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _currencyController = TextEditingController();
  final _thresholdController = TextEditingController();
  final _notesController = TextEditingController();

  // State
  String _periodType = GtmBudgetModel.monthly;
  String _status = GtmBudgetModel.draft;
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 30));
  String? _categoryId;
  String? _departmentId;
  String _departmentName = '';
  bool _alertEnabled = true;
  double _alertThreshold = 80;

  bool _isSaving = false;
  bool _hasChanges = false;

  bool get _isEditing => widget.budget != null;

  @override
  void initState() {
    super.initState();
    _currencyController.text = 'USD';

    if (_isEditing) {
      final b = widget.budget!;
      _nameController.text = b.name;
      _descriptionController.text = b.description ?? '';
      _amountController.text = b.budgetAmount.toStringAsFixed(2);
      _currencyController.text = b.currency;
      _thresholdController.text = b.alertThreshold.toStringAsFixed(0);
      _notesController.text = b.notes ?? '';
      _periodType = b.periodType;
      _status = b.status;
      _startDate = b.startDate;
      _endDate = b.endDate;
      _categoryId = b.categoryId;
      _departmentId = b.departmentId;
      _departmentName = b.departmentName ?? '';
      _alertEnabled = b.alertEnabled;
      _alertThreshold = b.alertThreshold;
    } else {
      // Préréglage par défaut : mois en cours
      _applyPeriodPreset(GtmBudgetModel.monthly);
    }

    // Listeners pour détecter les changements
    _nameController.addListener(_markChanged);
    _descriptionController.addListener(_markChanged);
    _amountController.addListener(_markChanged);
    _notesController.addListener(_markChanged);
  }

  void _markChanged() {
    if (!_hasChanges) {
      setState(() => _hasChanges = true);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _currencyController.dispose();
    _thresholdController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double _parseAmount(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;
  }

  void _applyPeriodPreset(String periodType) {
    final now = DateTime.now();
    setState(() {
      _periodType = periodType;
      switch (periodType) {
        case GtmBudgetModel.monthly:
          _startDate = DateTime(now.year, now.month, 1);
          _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
          break;
        case GtmBudgetModel.quarterly:
          final quarter = ((now.month - 1) ~/ 3) + 1;
          final startMonth = (quarter - 1) * 3 + 1;
          _startDate = DateTime(now.year, startMonth, 1);
          _endDate = DateTime(now.year, startMonth + 3, 0, 23, 59, 59);
          break;
        case GtmBudgetModel.yearly:
          _startDate = DateTime(now.year, 1, 1);
          _endDate = DateTime(now.year, 12, 31, 23, 59, 59);
          break;
        case GtmBudgetModel.custom:
          _startDate = now;
          _endDate = now.add(const Duration(days: 30));
          break;
      }
    });
  }

  Future<void> _selectDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: gs(
        context,
        isStart ? 'Date de début' : 'Date de fin',
        isStart ? 'Start date' : 'End date',
        isStart ? 'Tarehe ya kuanza' : 'Tarehe ya mwisho',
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

    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 30));
        }
      } else {
        _endDate = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
        if (_startDate.isAfter(_endDate)) {
          _startDate = picked;
        }
      }
      _periodType = GtmBudgetModel.custom;
    });
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _periodLabel(String type) {
    switch (type) {
      case GtmBudgetModel.monthly:
        return gs(context, 'Mensuel', 'Monthly', 'Kila mwezi');
      case GtmBudgetModel.quarterly:
        return gs(context, 'Trimestriel', 'Quarterly', 'Kila robo');
      case GtmBudgetModel.yearly:
        return gs(context, 'Annuel', 'Yearly', 'Kila mwaka');
      case GtmBudgetModel.custom:
        return gs(context, 'Personnalisé', 'Custom', 'Maalum');
      default:
        return type;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case GtmBudgetModel.draft:
        return gs(context, 'Brouillon', 'Draft', 'Rasimu');
      case GtmBudgetModel.active:
        return gs(context, 'Actif', 'Active', 'Inatumika');
      case GtmBudgetModel.completed:
        return gs(context, 'Clôturé', 'Completed', 'Imekamilika');
      case GtmBudgetModel.archived:
        return gs(context, 'Archivé', 'Archived', 'Imehifadhiwa');
      default:
        return status;
    }
  }

  Future<void> _save({bool activate = false}) async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final shop = await ref.read(gtmShopProvider.future);
    if (!mounted) return;

    final shopId = shop?['id']?.toString();
    if (shopId == null || shopId.isEmpty) {
      _showError(gs(
        context,
        'Boutique introuvable',
        'Shop not found',
        'Duka halikupatikana',
      ));
      return;
    }

    final amount = _parseAmount(_amountController.text);
    final threshold = _parseAmount(_thresholdController.text);

    final budget = GtmBudgetModel(
      id: widget.budget?.id,
      shopId: shopId,
      ownerId: widget.budget?.ownerId ?? shop?['owner_id']?.toString() ?? '',
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      periodType: _periodType,
      status: activate ? GtmBudgetModel.active : (_isEditing ? widget.budget!.status : _status),
      startDate: _startDate,
      endDate: _endDate,
      budgetAmount: amount,
      currency: _currencyController.text.trim().toUpperCase(),
      categoryId: _categoryId,
      departmentId: _departmentId,
      departmentName: _departmentName.isEmpty ? null : _departmentName,
      spentAmount: widget.budget?.spentAmount ?? 0,
      committedAmount: widget.budget?.committedAmount ?? 0,
      alertEnabled: _alertEnabled,
      alertThreshold: threshold,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      createdBy: widget.budget?.createdBy ?? Supabase.instance.client.auth.currentUser?.id,
      createdAt: widget.budget?.createdAt,
      updatedAt: widget.budget?.updatedAt,
    );

    final errors = budget.validate();
    if (errors.isNotEmpty) {
      _showError(errors.join('\n'));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final actions = ref.read(gtmBudgetActionsProvider);

      if (_isEditing) {
        await actions.update(budget);
      } else {
        await actions.create(budget);
      }

      if (!mounted) return;

      _showSuccess(
        activate
            ? gs(context, 'Budget créé et activé', 'Budget created and activated', 'Bajeti imetengenezwa na kuamilishwa')
            : gs(context, 'Budget enregistré', 'Budget saved', 'Bajeti imehifadhiwa'),
      );

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      _showError('${gs(context, "Erreur", "Error", "Hitilafu")}: $error');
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

  Future<bool> _confirmDiscard() async {
    if (!_hasChanges) return true;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          gs(context, 'Abandonner les modifications ?', 'Discard changes?', 'Acha mabadiliko?'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          gs(
            context,
            'Les modifications non enregistrées seront perdues.',
            'Unsaved changes will be lost.',
            'Mabadiliko ambayo hayajahifadhiwa yatapotea.',
          ),
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(gs(context, 'Continuer', 'Continue', 'Endelea')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmCoral),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(gs(context, 'Abandonner', 'Discard', 'Acha')),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(gtmExpenseCategoriesProvider);
    final canEditFinancials = !_isEditing || widget.budget!.canEditFinancials;

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: gtmBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: gtmInk,
          elevation: 0,
          title: Text(
            _isEditing
                ? gs(context, 'Modifier le budget', 'Edit budget', 'Hariri bajeti')
                : gs(context, 'Nouveau budget', 'New budget', 'Bajeti mpya'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          actions: [
            if (_isEditing && widget.budget!.canDelete)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: gtmCoral),
                tooltip: gs(context, 'Supprimer', 'Delete', 'Futa'),
                onPressed: () => _confirmDelete(),
              ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
            children: [
              _buildIntro(),
              const SizedBox(height: 20),

              _sectionTitle(
                context,
                gs(context, 'Informations générales', 'General information', 'Taarifa za jumla'),
                Icons.account_balance_wallet_outlined,
              ),
              const SizedBox(height: 12),

              _InputField(
                controller: _nameController,
                label: gs(context, 'Nom du budget *', 'Budget name *', 'Jina la bajeti *'),
                hint: gs(context, 'Ex. : Budget marketing Q1', 'E.g. Marketing budget Q1', 'Mfano: Bajeti ya masoko Q1'),
                icon: Icons.edit_note_rounded,
                requiredField: true,
                maxLength: 80,
                enabled: canEditFinancials,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return gs(context, 'Nom requis', 'Name required', 'Jina linahitajika');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              _InputField(
                controller: _descriptionController,
                label: gs(context, 'Description', 'Description', 'Maelezo'),
                hint: gs(context, 'Objectif et portée du budget...', 'Budget purpose and scope...', 'Lengo na upeo wa bajeti...'),
                icon: Icons.notes_rounded,
                maxLines: 3,
                enabled: canEditFinancials,
              ),
              const SizedBox(height: 22),

              _sectionTitle(
                context,
                gs(context, 'Période et montant', 'Period and amount', 'Kipindi na kiasi'),
                Icons.calendar_month_outlined,
              ),
              const SizedBox(height: 12),

              _buildPeriodSelector(),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _DateField(
                      label: gs(context, 'Date de début', 'Start date', 'Tarehe ya kuanza'),
                      date: _startDate,
                      onTap: canEditFinancials ? () => _selectDate(isStart: true) : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DateField(
                      label: gs(context, 'Date de fin', 'End date', 'Tarehe ya mwisho'),
                      date: _endDate,
                      onTap: canEditFinancials ? () => _selectDate(isStart: false) : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: _InputField(
                      controller: _amountController,
                      label: gs(context, 'Montant du budget *', 'Budget amount *', 'Kiasi cha bajeti *'),
                      hint: '0.00',
                      icon: Icons.attach_money_rounded,
                      requiredField: true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      enabled: canEditFinancials,
                      validator: (v) {
                        final amount = _parseAmount(v ?? '');
                        if (amount <= 0) {
                          return gs(context, 'Montant invalide', 'Invalid amount', 'Kiasi si sahihi');
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InputField(
                      controller: _currencyController,
                      label: gs(context, 'Devise', 'Currency', 'Sarafu'),
                      hint: 'USD',
                      icon: Icons.currency_exchange_rounded,
                      enabled: canEditFinancials,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 3,
                    ),
                  ),
                ],
              ),

              if (!_isEditing) ...[
                const SizedBox(height: 12),
                _buildStatusSelector(),
              ],

              const SizedBox(height: 22),

              _sectionTitle(
                context,
                gs(context, 'Classification', 'Classification', 'Uainishaji'),
                Icons.category_outlined,
              ),
              const SizedBox(height: 12),

              _buildCategorySelector(categoriesAsync, canEditFinancials),
              const SizedBox(height: 12),

              _InputField(
                controller: TextEditingController(text: _departmentName),
                label: gs(context, 'Département (optionnel)', 'Department (optional)', 'Idara (hiari)'),
                hint: gs(context, 'Ex. : Marketing, Ventes, IT', 'E.g. Marketing, Sales, IT', 'Mfano: Masoko, Mauzo, IT'),
                icon: Icons.business_outlined,
                enabled: canEditFinancials,
                onChanged: (v) => setState(() => _departmentName = v),
              ),

              const SizedBox(height: 22),

              _sectionTitle(
                context,
                gs(context, 'Alertes', 'Alerts', 'Tahadhari'),
                Icons.notifications_outlined,
              ),
              const SizedBox(height: 12),

              _buildAlertsCard(),

              const SizedBox(height: 22),

              _sectionTitle(
                context,
                gs(context, 'Notes internes', 'Internal notes', 'Maelezo ya ndani'),
                Icons.sticky_note_2_outlined,
              ),
              const SizedBox(height: 12),

              _InputField(
                controller: _notesController,
                label: gs(context, 'Notes', 'Notes', 'Maelezo'),
                hint: gs(context, 'Informations complémentaires...', 'Additional information...', 'Taarifa za ziada...'),
                icon: Icons.notes_rounded,
                maxLines: 4,
              ),

              const SizedBox(height: 22),

              _buildLivePreview(),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          gs(context, 'Supprimer ce budget ?', 'Delete this budget?', 'Futa bajeti hii?'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          gs(
            context,
            'Cette action est irréversible. Le budget et tout son historique seront supprimés.',
            'This action cannot be undone. The budget and its history will be deleted.',
            'Kitendo hiki hakiwezi kutenduliwa. Bajeti na historia yake itafutwa.',
          ),
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmCoral),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(gs(context, 'Supprimer', 'Delete', 'Futa')),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmBudgetActionsProvider).delete(
            budgetId: widget.budget!.id!,
            shopId: widget.budget!.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Budget supprimé', 'Budget deleted', 'Bajeti imefutwa'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Widget _buildIntro() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(0.07),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmIris.withOpacity(0.13)),
      ),
      child: Row(
        children: [
          const Icon(Icons.pie_chart_outline_rounded, color: gtmIris, size: 29),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isEditing
                  ? gs(
                      context,
                      'Modifiez les paramètres de ce budget. Les montants dépensés et engagés sont calculés automatiquement.',
                      'Edit this budget settings. Spent and committed amounts are calculated automatically.',
                      'Hariri mipangilio ya bajeti hii. Kiasi kilichotumika na kilichowekwa huhesabiwa kiotomatiki.',
                    )
                  : gs(
                      context,
                      'Créez un budget pour contrôler vos dépenses sur une période donnée.',
                      'Create a budget to control your expenses over a given period.',
                      'Tengeneza bajeti ili kudhibiti matumizi yako kwa kipindi fulani.',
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

  Widget _buildPeriodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gs(context, 'Type de période', 'Period type', 'Aina ya kipindi'),
          style: const TextStyle(color: gtmSoft, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GtmBudgetModel.monthly,
            GtmBudgetModel.quarterly,
            GtmBudgetModel.yearly,
            GtmBudgetModel.custom,
          ].map((type) {
            final selected = _periodType == type;
            return ChoiceChip(
              label: Text(_periodLabel(type)),
              selected: selected,
              onSelected: (_) => _applyPeriodPreset(type),
              selectedColor: gtmIris.withOpacity(0.12),
              backgroundColor: gtmBg,
              side: BorderSide(color: selected ? gtmIris : gtmLine),
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmSoft,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
              showCheckmark: false,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStatusSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gs(context, 'Statut initial', 'Initial status', 'Hali ya awali'),
          style: const TextStyle(color: gtmSoft, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GtmBudgetModel.draft,
            GtmBudgetModel.active,
          ].map((status) {
            final selected = _status == status;
            return ChoiceChip(
              label: Text(_statusLabel(status)),
              selected: selected,
              onSelected: (_) => setState(() => _status = status),
              selectedColor: gtmIris.withOpacity(0.12),
              backgroundColor: gtmBg,
              side: BorderSide(color: selected ? gtmIris : gtmLine),
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmSoft,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
              showCheckmark: false,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildCategorySelector(
    AsyncValue<List<GtmExpenseCategoryModel>> categoriesAsync,
    bool enabled,
  ) {
    return categoriesAsync.when(
      loading: () => _SelectorContainer(
        icon: Icons.category_outlined,
        child: Text(
          gs(context, 'Chargement des catégories...', 'Loading categories...', 'Inapakia kategoria...'),
          style: const TextStyle(color: gtmSoft, fontSize: 11),
        ),
      ),
      error: (_, __) => _SelectorContainer(
        icon: Icons.error_outline_rounded,
        child: Text(
          gs(context, 'Catégories indisponibles', 'Categories unavailable', 'Kategoria hazipatikani'),
          style: const TextStyle(color: gtmCoral, fontSize: 11),
        ),
      ),
      data: (categories) {
        final activeCategories = categories.where((c) => c.isActive && !c.isSubcategory).toList();

        return _SelectorContainer(
          icon: Icons.category_outlined,
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: activeCategories.any((c) => c.id == _categoryId) ? _categoryId : null,
              isExpanded: true,
              hint: Text(
                gs(context, 'Budget global (aucune catégorie)', 'Global budget (no category)', 'Bajeti ya jumla (hakuna kategoria)'),
                style: const TextStyle(color: gtmSoft, fontSize: 11),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: null,
                  child: Text(
                    gs(context, 'Budget global', 'Global budget', 'Bajeti ya jumla'),
                    style: const TextStyle(color: gtmInk, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                ...activeCategories.map((category) {
                  return DropdownMenuItem<String>(
                    value: category.id,
                    child: Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Color(int.parse(category.color.replaceFirst('#', '0xFF'))),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            category.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: gtmInk,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              onChanged: enabled
                  ? (value) => setState(() => _categoryId = value)
                  : null,
            ),
          ),
        );
      },
    );
  }

  Widget _buildAlertsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              gs(context, 'Activer les alertes', 'Enable alerts', 'Wezesha tahadhari'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: gtmInk),
            ),
            subtitle: Text(
              gs(
                context,
                'Recevoir une notification quand le seuil est atteint.',
                'Get notified when threshold is reached.',
                'Pokea arifa wakati kiwango kinapofikiwa.',
              ),
              style: const TextStyle(fontSize: 10.5, color: gtmSoft),
            ),
            value: _alertEnabled,
            activeColor: gtmIris,
            onChanged: (v) => setState(() => _alertEnabled = v),
          ),
          if (_alertEnabled) ...[
            const Divider(height: 20),
            Text(
              gs(context, 'Seuil d\'alerte (%)', 'Alert threshold (%)', 'Kiwango cha tahadhari (%)'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: gtmInk),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [50, 70, 80, 90, 100].map((threshold) {
                final selected = _alertThreshold == threshold.toDouble();
                return ChoiceChip(
                  label: Text('$threshold%'),
                  selected: selected,
                  onSelected: (_) => setState(() => _alertThreshold = threshold.toDouble()),
                  selectedColor: gtmIris.withOpacity(0.12),
                  backgroundColor: gtmBg,
                  side: BorderSide(color: selected ? gtmIris : gtmLine),
                  labelStyle: TextStyle(
                    color: selected ? gtmIris : gtmSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                  showCheckmark: false,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLivePreview() {
    final amount = _parseAmount(_amountController.text);
    if (amount <= 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Aperçu', 'Preview', 'Hakiki'),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: gtmSoft),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                gs(context, 'Budget total', 'Total budget', 'Bajeti jumla'),
                style: const TextStyle(fontSize: 12, color: gtmInk),
              ),
              Text(
                gtmMoney(amount, _currencyController.text),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: gtmIris),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                gs(context, 'Seuil d\'alerte', 'Alert threshold', 'Kiwango cha tahadhari'),
                style: const TextStyle(fontSize: 12, color: gtmInk),
              ),
              Text(
                gtmMoney(amount * _alertThreshold / 100, _currencyController.text),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmAmber),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                gs(context, 'Période', 'Period', 'Kipindi'),
                style: const TextStyle(fontSize: 12, color: gtmInk),
              ),
              Text(
                '${_formatDate(_startDate)} - ${_formatDate(_endDate)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: gtmSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: gtmLine, width: 1)),
      ),
      child: Row(
        children: [
          if (!_isEditing)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _save(activate: false),
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: gtmIris),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: Text(
                  gs(context, 'Brouillon', 'Draft', 'Rasimu'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: gtmIris,
                  side: BorderSide(color: gtmIris.withOpacity(0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          if (!_isEditing) const SizedBox(width: 10),
          Expanded(
            flex: _isEditing ? 1 : 2,
            child: FilledButton.icon(
              onPressed: _isSaving ? null : () => _save(activate: !_isEditing),
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(_isEditing ? Icons.save_rounded : Icons.check_circle_outline, size: 18),
              label: Text(
                _isSaving
                    ? gs(context, 'Enregistrement...', 'Saving...', 'Inahifadhi...')
                    : _isEditing
                        ? gs(context, 'Mettre à jour', 'Update', 'Sasisha')
                        : gs(context, 'Créer et activer', 'Create and activate', 'Tengeneza na amilisha'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: gtmMint,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// HELPER WIDGETS
// =============================================================================

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.requiredField = false,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.sentences,
    this.onChanged,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final bool requiredField;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final bool enabled;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      enabled: enabled,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      validator: validator ??
          (requiredField
              ? (value) {
                  if (value == null || value.trim().isEmpty) {
                    return gs(context, 'Ce champ est obligatoire', 'This field is required', 'Sehemu hii inahitajika');
                  }
                  return null;
                }
              : null),
      style: TextStyle(
        color: enabled ? gtmInk : gtmSoft,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 11),
        hintStyle: const TextStyle(color: gtmSoft, fontSize: 11),
        prefixIcon: icon != null ? Icon(icon, color: gtmSoft, size: 19) : null,
        filled: true,
        fillColor: enabled ? Colors.white : gtmBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: gtmLine),
        ),
        disabledBorder: OutlineInputBorder(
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
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined, color: gtmSoft, size: 19),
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
        ),
        child: Text(
          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
          style: const TextStyle(color: gtmInk, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _SelectorContainer extends StatelessWidget {
  const _SelectorContainer({required this.icon, required this.child});
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
}
