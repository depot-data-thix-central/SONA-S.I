// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_financial_report_form_page.dart
import 'package:supabase_flutter/supabase_flutter.dart';
//
// NYIKA IA — Go to Market · Finance / Reports
// Formulaire de création/édition de rapports financiers avec filtres avancés.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_report_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_financial_report_providers.dart';
import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinancialReportFormPage extends ConsumerStatefulWidget {
  const GtmFinancialReportFormPage({
    super.key,
    this.report,
  });

  final GtmFinancialReportModel? report;

  @override
  ConsumerState<GtmFinancialReportFormPage> createState() =>
      _GtmFinancialReportFormPageState();
}

class _GtmFinancialReportFormPageState
    extends ConsumerState<GtmFinancialReportFormPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();

  // State
  String _reportType = 'financial_summary';
  String _periodType = 'monthly';
  DateTime _periodStart = DateTime.now();
  DateTime _periodEnd = DateTime.now();
  String _currency = 'USD';
  List<String> _categoryIds = [];
  List<String> _accountIds = [];
  List<String> _departmentIds = [];
  bool _includePending = false;
  bool _includeCancelled = false;
  String _exportFormat = 'pdf';

  bool _isSaving = false;

  bool get _isEditing => widget.report != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final r = widget.report!;
      _titleController.text = r.title;
      _descriptionController.text = r.description ?? '';
      _notesController.text = r.notes ?? '';
      _reportType = r.reportType;
      _periodType = r.periodType;
      _periodStart = r.periodStart;
      _periodEnd = r.periodEnd;
      _currency = r.currency;
      _categoryIds = List.from(r.categoryIds);
      _accountIds = List.from(r.accountIds);
      _departmentIds = List.from(r.departmentIds);
      _includePending = r.includePending;
      _includeCancelled = r.includeCancelled;
      _exportFormat = r.exportFormat;
    } else {
      // Valeurs par défaut pour un nouveau rapport
      _setDefaultPeriod();
    }
  }

  void _setDefaultPeriod() {
    final now = DateTime.now();
    switch (_periodType) {
      case 'monthly':
        _periodStart = DateTime(now.year, now.month, 1);
        _periodEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        break;
      case 'quarterly':
        final quarter = ((now.month - 1) ~/ 3) + 1;
        final startMonth = (quarter - 1) * 3 + 1;
        _periodStart = DateTime(now.year, startMonth, 1);
        _periodEnd = DateTime(now.year, startMonth + 3, 0, 23, 59, 59);
        break;
      case 'yearly':
        _periodStart = DateTime(now.year, 1, 1);
        _periodEnd = DateTime(now.year, 12, 31, 23, 59, 59);
        break;
      default:
        _periodStart = DateTime(now.year, now.month, 1);
        _periodEnd = now;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate({required bool isStart}) async {
    final initial = isStart ? _periodStart : _periodEnd;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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

    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _periodStart = picked;
          if (_periodEnd.isBefore(_periodStart)) {
            _periodEnd = _periodStart.add(const Duration(days: 30));
          }
        } else {
          _periodEnd = picked;
          if (_periodStart.isAfter(_periodEnd)) {
            _periodStart = _periodEnd.subtract(const Duration(days: 30));
          }
        }
        _periodType = 'custom';
      });
    }
  }

  Future<void> _save() async {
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

    if (_periodEnd.isBefore(_periodStart)) {
      _showError(gs(
        context,
        'La date de fin doit être postérieure à la date de début',
        'End date must be after start date',
        'Tarehe ya mwisho lazima iwe baada ya tarehe ya kuanza',
      ));
      return;
    }

    final currentUserId =
        Supabase.instance.client.auth.currentUser?.id;

    final ownerId = widget.report?.ownerId ?? currentUserId;

    if (ownerId == null || ownerId.trim().isEmpty) {
      _showError(gs(
        context,
        'Session utilisateur invalide. Reconnectez-vous avant de continuer.',
        'Invalid user session. Please sign in again.',
        'Kipindi cha mtumiaji si sahihi. Tafadhali ingia tena.',
      ));
      return;
    }

    final report = GtmFinancialReportModel(
      id: widget.report?.id,
      shopId: shopId,
      ownerId: ownerId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      reportType: _reportType,
      periodType: _periodType,
      periodStart: _periodStart,
      periodEnd: _periodEnd,
      currency: _currency,
      categoryIds: _categoryIds,
      accountIds: _accountIds,
      departmentIds: _departmentIds,
      includePending: _includePending,
      includeCancelled: _includeCancelled,
      status: widget.report?.status ?? 'draft',
      exportFormat: _exportFormat,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      createdBy: widget.report?.createdBy ?? ownerId,
      createdAt: widget.report?.createdAt,
      updatedAt: widget.report?.updatedAt,
      generatedAt: widget.report?.generatedAt,
      fileUrl: widget.report?.fileUrl,
      fileSize: widget.report?.fileSize,
    );

    final errors = report.validate();
    if (errors.isNotEmpty) {
      _showError(errors.join('\n'));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final actions = ref.read(gtmFinancialReportActionsProvider);

      if (_isEditing) {
        await actions.update(report);
      } else {
        await actions.create(report);
      }

      if (!mounted) return;

      _showSuccess(
        _isEditing
            ? gs(context, 'Rapport mis à jour', 'Report updated', 'Ripoti imesasishwa')
            : gs(context, 'Rapport créé', 'Report created', 'Ripoti imetengenezwa'),
      );

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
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

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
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
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isEditing
                  ? gs(context, 'Modifier le rapport', 'Edit report', 'Hariri ripoti')
                  : gs(context, 'Nouveau rapport', 'New report', 'Ripoti mpya'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Configurez les paramètres de votre rapport financier',
                'Configure your financial report settings',
                'Sanidi mipangilio ya ripoti yako ya fedha',
              ),
              style: const TextStyle(fontSize: 11, color: gtmSoft, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            _buildIntroCard(),
            const SizedBox(height: 20),

            _sectionTitle(
              context,
              gs(context, 'Informations générales', 'General information', 'Taarifa za jumla'),
              Icons.description_outlined,
            ),
            const SizedBox(height: 12),

            _InputField(
              controller: _titleController,
              label: gs(context, 'Titre du rapport *', 'Report title *', 'Kichwa cha ripoti *'),
              hint: gs(context, 'Ex. : Rapport mensuel janvier 2026', 'E.g. Monthly report January 2026', 'Mfano: Ripoti ya mwezi Januari 2026'),
              icon: Icons.edit_note_rounded,
              requiredField: true,
              maxLength: 120,
            ),
            const SizedBox(height: 12),

            _InputField(
              controller: _descriptionController,
              label: gs(context, 'Description', 'Description', 'Maelezo'),
              hint: gs(context, 'Décrivez l\'objectif de ce rapport...', 'Describe the purpose of this report...', 'Eleza lengo la ripoti hii...'),
              icon: Icons.notes_rounded,
              maxLines: 3,
            ),
            const SizedBox(height: 22),

            _sectionTitle(
              context,
              gs(context, 'Type et période', 'Type and period', 'Aina na kipindi'),
              Icons.tune_rounded,
            ),
            const SizedBox(height: 12),

            _buildReportTypeSelector(),
            const SizedBox(height: 12),

            _buildPeriodSelector(),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _DateField(
                    label: gs(context, 'Date de début *', 'Start date *', 'Tarehe ya kuanza *'),
                    date: _periodStart,
                    onTap: () => _selectDate(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DateField(
                    label: gs(context, 'Date de fin *', 'End date *', 'Tarehe ya mwisho *'),
                    date: _periodEnd,
                    onTap: () => _selectDate(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            _buildCurrencySelector(),
            const SizedBox(height: 22),

            _sectionTitle(
              context,
              gs(context, 'Filtres (optionnel)', 'Filters (optional)', 'Vichujio (hiari)'),
              Icons.filter_list_rounded,
            ),
            const SizedBox(height: 12),

            categoriesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (categories) => _buildMultiSelectField(
                label: gs(context, 'Catégories de dépenses', 'Expense categories', 'Makundi ya matumizi'),
                icon: Icons.category_outlined,
                items: categories.where((c) => c.isActive && !c.isSubcategory).toList(),
                selectedIds: _categoryIds,
                onChanged: (ids) => setState(() => _categoryIds = ids),
                itemLabel: (c) => (c as dynamic).name.toString(),
                itemId: (c) => (c as dynamic).id.toString(),
              ),
            ),
            const SizedBox(height: 12),

            accountsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (accounts) => _buildMultiSelectField(
                label: gs(context, 'Comptes financiers', 'Financial accounts', 'Akaunti za fedha'),
                icon: Icons.account_balance_outlined,
                items: accounts.where((a) => a.isActive).toList(),
                selectedIds: _accountIds,
                onChanged: (ids) => setState(() => _accountIds = ids),
                itemLabel: (a) => '${a.name} (${a.currency})',
                itemId: (a) => a.id!,
              ),
            ),
            const SizedBox(height: 12),

            _InputField(
              controller: TextEditingController(text: _departmentIds.join(', ')),
              label: gs(context, 'Départements (IDs séparés par virgules)', 'Departments (comma-separated IDs)', 'Idara (ID zilizotenganishwa na koma)'),
              hint: gs(context, 'Ex. : dept1, dept2', 'E.g. dept1, dept2', 'Mfano: dept1, dept2'),
              icon: Icons.business_outlined,
              onChanged: (value) {
                setState(() {
                  _departmentIds = value.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
                });
              },
            ),
            const SizedBox(height: 22),

            _sectionTitle(
              context,
              gs(context, 'Options d\'inclusion', 'Inclusion options', 'Chaguzi za kujumuisha'),
              Icons.checklist_rounded,
            ),
            const SizedBox(height: 12),

            _buildSwitchTile(
              title: gs(context, 'Inclure les transactions en attente', 'Include pending transactions', 'Jumuisha miamala inayosubiri'),
              subtitle: gs(
                context,
                'Les transactions non encore comptabilisées seront incluses.',
                'Unposted transactions will be included.',
                'Miamala ambayo haijathibitishwa itajumuishwa.',
              ),
              value: _includePending,
              onChanged: (v) => setState(() => _includePending = v),
            ),
            _buildSwitchTile(
              title: gs(context, 'Inclure les transactions annulées', 'Include cancelled transactions', 'Jumuisha miamala iliyoghairiwa'),
              subtitle: gs(
                context,
                'Les transactions annulées ou contre-passées seront incluses.',
                'Cancelled or reversed transactions will be included.',
                'Miamala iliyoghairiwa au iliyogeuzwa itajumuishwa.',
              ),
              value: _includeCancelled,
              onChanged: (v) => setState(() => _includeCancelled = v),
            ),
            const SizedBox(height: 22),

            _sectionTitle(
              context,
              gs(context, 'Format d\'exportation', 'Export format', 'Muundo wa kuuza nje'),
              Icons.file_download_outlined,
            ),
            const SizedBox(height: 12),

            _buildExportFormatSelector(),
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
            const SizedBox(height: 24),

            _buildPreviewCard(),
            const SizedBox(height: 24),

            SizedBox(
              height: 53,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(_isEditing ? Icons.save_rounded : Icons.add_rounded, size: 19),
                label: Text(
                  _isSaving
                      ? gs(context, 'Enregistrement...', 'Saving...', 'Inahifadhi...')
                      : _isEditing
                          ? gs(context, 'Mettre à jour', 'Update', 'Sasisha')
                          : gs(context, 'Créer le rapport', 'Create report', 'Tengeneza ripoti'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: gtmIris,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: gtmIris.withOpacity(0.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              gs(
                context,
                'Le rapport sera créé en statut brouillon. Vous pourrez le générer depuis la liste des rapports.',
                'The report will be created as draft. You can generate it from the reports list.',
                'Ripoti itatengenezwa kama rasimu. Unaweza kuitengeneza kutoka kwenye orodha ya ripoti.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmSoft, fontSize: 10, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gtmIris.withOpacity(0.07),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmIris.withOpacity(0.13)),
      ),
      child: Row(
        children: [
          const Icon(Icons.assessment_outlined, color: gtmIris, size: 29),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              gs(
                context,
                'Créez des rapports financiers personnalisés pour analyser la performance de votre entreprise.',
                'Create custom financial reports to analyze your business performance.',
                'Tengeneza ripoti za fedha maalum kuchambua utendaji wa biashara yako.',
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

  Widget _buildReportTypeSelector() {
    final types = [
      ('financial_summary', gs(context, 'Synthèse financière', 'Financial summary', 'Muhtasari wa fedha'), Icons.insights_rounded),
      ('income_statement', gs(context, 'Compte de résultat', 'Income statement', 'Taarifa ya mapato'), Icons.account_balance_outlined),
      ('balance_sheet', gs(context, 'Bilan', 'Balance sheet', 'Karatasi ya usawa'), Icons.balance_outlined),
      ('cashflow', gs(context, 'Flux de trésorerie', 'Cash flow', 'Mtiririko wa fedha'), Icons.waterfall_chart_rounded),
      ('expense_summary', gs(context, 'Synthèse dépenses', 'Expense summary', 'Muhtasari wa matumizi'), Icons.receipt_long_outlined),
      ('revenue_summary', gs(context, 'Synthèse revenus', 'Revenue summary', 'Muhtasari wa mapato'), Icons.trending_up_rounded),
      ('budget_vs_actual', gs(context, 'Budget vs Réel', 'Budget vs Actual', 'Bajeti dhidi ya Halisi'), Icons.compare_arrows_rounded),
      ('custom', gs(context, 'Personnalisé', 'Custom', 'Maalum'), Icons.tune_rounded),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: types.map((type) {
        final isSelected = _reportType == type.$1;
        return InkWell(
          onTap: () => setState(() => _reportType = type.$1),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? gtmIris.withOpacity(0.12) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? gtmIris : gtmLine,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(type.$3, size: 16, color: isSelected ? gtmIris : gtmSoft),
                const SizedBox(width: 6),
                Text(
                  type.$2,
                  style: TextStyle(
                    color: isSelected ? gtmIris : gtmInk,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPeriodSelector() {
    final periods = [
      ('daily', gs(context, 'Jour', 'Day', 'Siku'), Icons.today_rounded),
      ('weekly', gs(context, 'Semaine', 'Week', 'Wiki'), Icons.date_range_rounded),
      ('monthly', gs(context, 'Mois', 'Month', 'Mwezi'), Icons.calendar_month_rounded),
      ('quarterly', gs(context, 'Trimestre', 'Quarter', 'Robo'), Icons.calendar_view_month_rounded),
      ('yearly', gs(context, 'Année', 'Year', 'Mwaka'), Icons.calendar_today_rounded),
      ('custom', gs(context, 'Personnalisé', 'Custom', 'Maalum'), Icons.tune_rounded),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: periods.map((period) {
        final isSelected = _periodType == period.$1;
        return ChoiceChip(
          label: Text(period.$2),
          selected: isSelected,
          onSelected: (_) {
            setState(() {
              _periodType = period.$1;
              if (period.$1 != 'custom') {
                _setDefaultPeriod();
              }
            });
          },
          selectedColor: gtmIris.withOpacity(0.12),
          backgroundColor: Colors.white,
          side: BorderSide(color: isSelected ? gtmIris : gtmLine),
          labelStyle: TextStyle(
            color: isSelected ? gtmIris : gtmSoft,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
          showCheckmark: false,
        );
      }).toList(),
    );
  }

  Widget _buildCurrencySelector() {
    final currencies = ['USD', 'EUR', 'CDF', 'XOF', 'XAF', 'RWF', 'BIF', 'KES', 'TZS', 'UGX', 'ZMW', 'NGN', 'GHS'];

    return DropdownButtonFormField<String>(
      value: currencies.contains(_currency) ? _currency : 'USD',
      decoration: InputDecoration(
        labelText: gs(context, 'Devise *', 'Currency *', 'Sarafu *'),
        prefixIcon: const Icon(Icons.monetization_on_outlined, color: gtmSoft, size: 19),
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
          borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.3),
        ),
      ),
      items: currencies.map((c) {
        return DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)));
      }).toList(),
      onChanged: (v) {
        if (v != null) setState(() => _currency = v);
      },
    );
  }

  Widget _buildMultiSelectField<T>({
    required String label,
    required IconData icon,
    required List<T> items,
    required List<String> selectedIds,
    required ValueChanged<List<String>> onChanged,
    required String Function(T) itemLabel,
    required String Function(T) itemId,
  }) {
    return InkWell(
      onTap: () => _showMultiSelectDialog(
        label: label,
        items: items,
        selectedIds: selectedIds,
        onChanged: onChanged,
        itemLabel: itemLabel,
        itemId: itemId,
      ),
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: gtmSoft, size: 19),
          suffixIcon: Icon(
            selectedIds.isEmpty ? Icons.add_circle_outline : Icons.edit_outlined,
            color: gtmIris,
            size: 19,
          ),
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
          selectedIds.isEmpty
              ? gs(context, 'Aucun sélectionné', 'None selected', 'Hakuna iliyochaguliwa')
              : '${selectedIds.length} ${gs(context, 'sélectionné(s)', 'selected', 'zimechaguliwa')}',
          style: TextStyle(
            color: selectedIds.isEmpty ? gtmSoft : gtmInk,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _showMultiSelectDialog<T>({
    required String label,
    required List<T> items,
    required List<String> selectedIds,
    required ValueChanged<List<String>> onChanged,
    required String Function(T) itemLabel,
    required String Function(T) itemId,
  }) async {
    final tempSelected = List<String>.from(selectedIds);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final id = itemId(item);
              final isSelected = tempSelected.contains(id);

              return CheckboxListTile(
                value: isSelected,
                title: Text(itemLabel(item), style: const TextStyle(fontSize: 13)),
                onChanged: (checked) {
                  setState(() {
                    if (checked == true) {
                      tempSelected.add(id);
                    } else {
                      tempSelected.remove(id);
                    }
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: gtmIris,
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: gtmIris),
            onPressed: () {
              onChanged(tempSelected);
              Navigator.pop(ctx);
            },
            child: Text(gs(context, 'Confirmer', 'Confirm', 'Thibitisha')),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: gtmInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: gtmSoft, fontSize: 10.5, height: 1.4),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: gtmIris,
          ),
        ],
      ),
    );
  }

  Widget _buildExportFormatSelector() {
    final formats = [
      ('pdf', 'PDF', Icons.picture_as_pdf_outlined, gtmCoral),
      ('xlsx', 'Excel', Icons.table_chart_outlined, gtmMint),
      ('csv', 'CSV', Icons.description_outlined, gtmAmber),
      ('json', 'JSON', Icons.code_outlined, gtmIris),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: formats.map((format) {
        final isSelected = _exportFormat == format.$1;
        return InkWell(
          onTap: () => setState(() => _exportFormat = format.$1),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? format.$4.withOpacity(0.12) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? format.$4 : gtmLine,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(format.$3, size: 16, color: isSelected ? format.$4 : gtmSoft),
                const SizedBox(width: 6),
                Text(
                  format.$2,
                  style: TextStyle(
                    color: isSelected ? format.$4 : gtmInk,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPreviewCard() {
    final days = _periodEnd.difference(_periodStart).inDays + 1;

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
          Row(
            children: [
              const Icon(Icons.preview_outlined, color: gtmIris, size: 18),
              const SizedBox(width: 8),
              Text(
                gs(context, 'Aperçu du rapport', 'Report preview', 'Hakiki ya ripoti'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PreviewRow(
            label: gs(context, 'Type', 'Type', 'Aina'),
            value: _reportTypeLabel(),
          ),
          _PreviewRow(
            label: gs(context, 'Période', 'Period', 'Kipindi'),
            value: '${_formatDate(_periodStart)} → ${_formatDate(_periodEnd)} ($days ${gs(context, 'jours', 'days', 'siku')})',
          ),
          _PreviewRow(
            label: gs(context, 'Devise', 'Currency', 'Sarafu'),
            value: _currency,
          ),
          _PreviewRow(
            label: gs(context, 'Catégories', 'Categories', 'Makundi'),
            value: _categoryIds.isEmpty
                ? gs(context, 'Toutes', 'All', 'Zote')
                : '${_categoryIds.length} ${gs(context, 'sélectionnée(s)', 'selected', 'zimechaguliwa')}',
          ),
          _PreviewRow(
            label: gs(context, 'Comptes', 'Accounts', 'Akaunti'),
            value: _accountIds.isEmpty
                ? gs(context, 'Tous', 'All', 'Zote')
                : '${_accountIds.length} ${gs(context, 'sélectionné(s)', 'selected', 'zimechaguliwa')}',
          ),
          _PreviewRow(
            label: gs(context, 'Format', 'Format', 'Muundo'),
            value: _exportFormat.toUpperCase(),
          ),
        ],
      ),
    );
  }

  String _reportTypeLabel() {
    switch (_reportType) {
      case 'financial_summary':
        return gs(context, 'Synthèse financière', 'Financial summary', 'Muhtasari wa fedha');
      case 'income_statement':
        return gs(context, 'Compte de résultat', 'Income statement', 'Taarifa ya mapato');
      case 'balance_sheet':
        return gs(context, 'Bilan', 'Balance sheet', 'Karatasi ya usawa');
      case 'cashflow':
        return gs(context, 'Flux de trésorerie', 'Cash flow', 'Mtiririko wa fedha');
      case 'expense_summary':
        return gs(context, 'Synthèse dépenses', 'Expense summary', 'Muhtasari wa matumizi');
      case 'revenue_summary':
        return gs(context, 'Synthèse revenus', 'Revenue summary', 'Muhtasari wa mapato');
      case 'budget_vs_actual':
        return gs(context, 'Budget vs Réel', 'Budget vs Actual', 'Bajeti dhidi ya Halisi');
      default:
        return gs(context, 'Personnalisé', 'Custom', 'Maalum');
    }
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
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final bool requiredField;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: requiredField
          ? (value) {
              if (value == null || value.trim().isEmpty) {
                return gs(context, 'Ce champ est obligatoire', 'This field is required', 'Sehemu hii inahitajika');
              }
              return null;
            }
          : null,
      style: const TextStyle(color: gtmInk, fontSize: 12, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 11),
        hintStyle: const TextStyle(color: gtmSoft, fontSize: 11),
        prefixIcon: icon != null ? Icon(icon, color: gtmSoft, size: 19) : null,
        filled: true,
        fillColor: Colors.white,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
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
  final VoidCallback onTap;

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

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: gtmSoft, fontSize: 11)),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(color: gtmInk, fontSize: 11, fontWeight: FontWeight.w700),
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
