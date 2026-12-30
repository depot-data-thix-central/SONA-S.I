
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_recurring_expense_form_page.dart
//
// NYIKA IA — Go to Market · Recurring Expense Form
// Création et modification des dépenses récurrentes.
// La génération automatique des occurrences doit être exécutée côté serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../gtm_core.dart';

class GtmRecurringExpenseFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? recurringExpense;

  const GtmRecurringExpenseFormPage({
    super.key,
    this.recurringExpense,
  });

  @override
  ConsumerState<GtmRecurringExpenseFormPage> createState() =>
      _GtmRecurringExpenseFormPageState();
}

class _GtmRecurringExpenseFormPageState
    extends ConsumerState<GtmRecurringExpenseFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _intervalController = TextEditingController(text: '1');
  final _occurrenceLimitController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  String _currency = 'USD';
  String _frequency = 'monthly';
  String _paymentMethod = 'cash';
  String _status = 'active';

  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  DateTime? _nextDueDate;

  bool _autoGenerate = false;
  bool _requiresApproval = true;
  bool _saving = false;

  bool get _isEditing => widget.recurringExpense != null;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  void _loadExisting() {
    final data = widget.recurringExpense;
    if (data == null) return;

    _nameController.text =
        (data['name'] ?? data['title'] ?? '').toString();
    _descriptionController.text =
        (data['description'] ?? '').toString();
    _amountController.text = (data['amount'] ?? '').toString();
    _intervalController.text = (data['interval'] ?? 1).toString();
    _occurrenceLimitController.text =
        data['occurrence_limit']?.toString() ?? '';
    _referenceController.text =
        (data['reference'] ?? '').toString();
    _notesController.text = (data['notes'] ?? '').toString();

    _currency = (data['currency'] ?? 'USD').toString();
    _frequency = (data['frequency'] ?? 'monthly').toString();
    _paymentMethod =
        (data['payment_method'] ?? 'cash').toString();
    _status = (data['status'] ?? 'active').toString();

    _autoGenerate = data['auto_generate'] == true;
    _requiresApproval = data['requires_approval'] != false;

    _startDate = _parseDate(data['start_date']) ?? DateTime.now();
    _endDate = _parseDate(data['end_date']);
    _nextDueDate = _parseDate(data['next_due_date']);
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null || value.toString().isEmpty) return null;
    return DateTime.tryParse(value.toString());
  }

  String _dateValue(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  Future<void> _pickDate({
    required DateTime initialDate,
    required ValueChanged<DateTime> onSelected,
    DateTime? firstDate,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null && mounted) {
      setState(() => onSelected(picked));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final shopAsync = ref.read(gtmShopProvider);

    shopAsync.when(
      loading: () {},
      error: (error, stack) {
        _showMessage('Impossible de charger la boutique.');
      },
      data: (shop) async {
        final shopId = shop['id']?.toString();
        final user = gtmDb.auth.currentUser;

        if (shopId == null || shopId.isEmpty || user == null) {
          _showMessage('Session ou boutique introuvable.');
          return;
        }

        final amount = double.tryParse(
          _amountController.text.trim().replaceAll(',', '.'),
        );

        final interval = int.tryParse(_intervalController.text.trim());

        if (amount == null || amount <= 0 || interval == null || interval < 1) {
          _showMessage('Vérifiez le montant et l’intervalle.');
          return;
        }

        final limitText = _occurrenceLimitController.text.trim();
        final occurrenceLimit =
            limitText.isEmpty ? null : int.tryParse(limitText);

        if (limitText.isNotEmpty &&
            (occurrenceLimit == null || occurrenceLimit < 1)) {
          _showMessage('La limite doit être un nombre positif.');
          return;
        }

        final payload = <String, dynamic>{
          'shop_id': shopId,
          'owner_id': user.id,
          'name': _nameController.text.trim(),
          'description': _descriptionController.text.trim(),
          'amount': amount,
          'currency': _currency,
          'frequency': _frequency,
          'interval': interval,
          'start_date': _dateValue(_startDate),
          'end_date': _endDate == null ? null : _dateValue(_endDate!),
          'next_due_date': _dateValue(_nextDueDate ?? _startDate),
          'occurrence_limit': occurrenceLimit,
          'status': _status,
          'auto_generate': _autoGenerate,
          'requires_approval': _requiresApproval,
          'payment_method': _paymentMethod,
          'reference': _referenceController.text.trim(),
          'notes': _notesController.text.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        };

        setState(() => _saving = true);

        try {
          if (_isEditing) {
            await gtmDb
                .from('gtm_recurring_expenses')
                .update(payload)
                .eq('id', widget.recurringExpense!['id'])
                .eq('shop_id', shopId);
          } else {
            payload['created_at'] =
                DateTime.now().toUtc().toIso8601String();
            payload['generated_count'] = 0;

            await gtmDb
                .from('gtm_recurring_expenses')
                .insert(payload);
          }

          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _isEditing
                    ? 'Dépense récurrente mise à jour.'
                    : 'Dépense récurrente créée.',
              ),
            ),
          );

          Navigator.of(context).pop(true);
        } catch (error) {
          if (mounted) {
            _showMessage('Enregistrement impossible : $error');
          }
        } finally {
          if (mounted) setState(() => _saving = false);
        }
      },
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _intervalController.dispose();
    _occurrenceLimitController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(
    String label, {
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: gtmInk,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: gtmSoft,
                ),
          ),
        ],
      ),
    );
  }

  Widget _dateTile({
    required String title,
    required DateTime? value,
    required VoidCallback onTap,
    required IconData icon,
    String? emptyLabel,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: gtmLine),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: gtmIris),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value == null
                        ? (emptyLabel ?? 'Non définie')
                        : DateFormat('dd/MM/yyyy').format(value),
                    style: TextStyle(color: gtmSoft),
                  ),
                ],
              ),
            ),
            const Icon(Icons.calendar_month_outlined),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? 'Modifier la récurrence'
              : 'Nouvelle dépense récurrente',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          children: [
            _sectionTitle(
              'Informations générales',
              'Définissez la dépense et son montant.',
            ),
            TextFormField(
              controller: _nameController,
              decoration: _decoration(
                'Nom de la dépense',
                hint: 'Ex. : Loyer du bureau',
                icon: Icons.receipt_long_outlined,
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Le nom est obligatoire.'
                      : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: _decoration(
                'Description',
                hint: 'Informations complémentaires',
                icon: Icons.notes,
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _amountController,
                    decoration: _decoration(
                      'Montant',
                      hint: '0.00',
                      icon: Icons.payments_outlined,
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (value) {
                      final amount = double.tryParse(
                        (value ?? '').trim().replaceAll(',', '.'),
                      );
                      if (amount == null || amount <= 0) {
                        return 'Montant invalide';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: _decoration('Devise'),
                    items: const ['USD', 'CDF', 'TZS', 'KES', 'EUR']
                        .map(
                          (currency) => DropdownMenuItem(
                            value: currency,
                            child: Text(currency),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _currency = value);
                      }
                    },
                  ),
                ),
              ],
            ),

            _sectionTitle(
              'Fréquence et calendrier',
              'Choisissez à quelle fréquence cette dépense revient.',
            ),
            DropdownButtonFormField<String>(
              value: _frequency,
              decoration: _decoration(
                'Fréquence',
                icon: Icons.repeat,
              ),
              items: const [
                DropdownMenuItem(value: 'daily', child: Text('Chaque jour')),
                DropdownMenuItem(value: 'weekly', child: Text('Chaque semaine')),
                DropdownMenuItem(value: 'monthly', child: Text('Chaque mois')),
                DropdownMenuItem(value: 'quarterly', child: Text('Chaque trimestre')),
                DropdownMenuItem(value: 'yearly', child: Text('Chaque année')),
                DropdownMenuItem(value: 'custom', child: Text('Personnalisée')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _frequency = value);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _intervalController,
              decoration: _decoration(
                'Intervalle',
                hint: '1',
                icon: Icons.timelapse,
              ).copyWith(
                helperText: 'Ex. : 2 = tous les 2 mois si la fréquence est mensuelle.',
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                final number = int.tryParse((value ?? '').trim());
                if (number == null || number < 1) {
                  return 'Entrez un intervalle positif.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            _dateTile(
              title: 'Date de début',
              value: _startDate,
              icon: Icons.event_available_outlined,
              onTap: () => _pickDate(
                initialDate: _startDate,
                onSelected: (date) {
                  _startDate = date;
                  if (_nextDueDate == null ||
                      _nextDueDate!.isBefore(date)) {
                    _nextDueDate = date;
                  }
                },
              ),
            ),
            const SizedBox(height: 10),
            _dateTile(
              title: 'Date de fin (facultative)',
              value: _endDate,
              icon: Icons.event_busy_outlined,
              emptyLabel: 'Aucune date de fin',
              onTap: () => _pickDate(
                initialDate: _endDate ?? _startDate,
                firstDate: _startDate,
                onSelected: (date) => _endDate = date,
              ),
            ),
            if (_endDate != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => _endDate = null),
                  icon: const Icon(Icons.close),
                  label: const Text('Retirer la date de fin'),
                ),
              ),
            const SizedBox(height: 10),
            _dateTile(
              title: 'Prochaine échéance',
              value: _nextDueDate ?? _startDate,
              icon: Icons.notifications_active_outlined,
              onTap: () => _pickDate(
                initialDate: _nextDueDate ?? _startDate,
                firstDate: _startDate,
                onSelected: (date) => _nextDueDate = date,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _occurrenceLimitController,
              decoration: _decoration(
                'Nombre maximal d’occurrences',
                hint: 'Illimité si vide',
                icon: Icons.format_list_numbered,
              ),
              keyboardType: TextInputType.number,
            ),

            _sectionTitle(
              'Paiement et validation',
              'Configurez le traitement de chaque occurrence.',
            ),
            DropdownButtonFormField<String>(
              value: _paymentMethod,
              decoration: _decoration(
                'Mode de paiement',
                icon: Icons.account_balance_wallet_outlined,
              ),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Espèces')),
                DropdownMenuItem(
                  value: 'bank_transfer',
                  child: Text('Virement bancaire'),
                ),
                DropdownMenuItem(
                  value: 'mobile_money',
                  child: Text('Mobile Money'),
                ),
                DropdownMenuItem(value: 'card', child: Text('Carte')),
                DropdownMenuItem(value: 'cheque', child: Text('Chèque')),
                DropdownMenuItem(value: 'other', child: Text('Autre')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _paymentMethod = value);
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: _decoration(
                'Statut de la récurrence',
                icon: Icons.toggle_on_outlined,
              ),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('Active')),
                DropdownMenuItem(value: 'paused', child: Text('En pause')),
                DropdownMenuItem(value: 'completed', child: Text('Terminée')),
                DropdownMenuItem(value: 'cancelled', child: Text('Annulée')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Génération automatique',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Autoriser le système à créer les occurrences à échéance. '
                'Nécessite une automatisation serveur opérationnelle.',
              ),
              value: _autoGenerate,
              onChanged: (value) {
                setState(() => _autoGenerate = value);
              },
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Approbation obligatoire',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Les dépenses générées devront être validées.',
              ),
              value: _requiresApproval,
              onChanged: (value) {
                setState(() => _requiresApproval = value);
              },
            ),

            _sectionTitle(
              'Informations complémentaires',
              'Ajoutez une référence et des notes internes.',
            ),
            TextFormField(
              controller: _referenceController,
              decoration: _decoration(
                'Référence',
                hint: 'Contrat, fournisseur ou référence interne',
                icon: Icons.tag,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: _decoration(
                'Notes internes',
                hint: 'Informations réservées à votre équipe',
                icon: Icons.sticky_note_2_outlined,
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 26),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _saving
                      ? 'Enregistrement...'
                      : _isEditing
                          ? 'Enregistrer les modifications'
                          : 'Créer la dépense récurrente',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
