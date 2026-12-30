
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_recurring_expense_detail_page.dart
//
// NYIKA IA — Go to Market · Recurring Expense Detail
// Détail, consultation et gestion d'une dépense récurrente.
// Les occurrences et leur génération restent gérées côté serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../gtm_core.dart';
import 'gtm_recurring_expense_form_page.dart';

class GtmRecurringExpenseDetailPage extends ConsumerStatefulWidget {
  final String recurringExpenseId;
  final Map<String, dynamic>? initialData;

  const GtmRecurringExpenseDetailPage({
    super.key,
    required this.recurringExpenseId,
    this.initialData,
  });

  @override
  ConsumerState<GtmRecurringExpenseDetailPage> createState() =>
      _GtmRecurringExpenseDetailPageState();
}

class _GtmRecurringExpenseDetailPageState
    extends ConsumerState<GtmRecurringExpenseDetailPage> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _working = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _data = widget.initialData;
    _load();
  }

  String _date(dynamic value) {
    if (value == null || value.toString().isEmpty) return 'Non définie';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    return DateFormat('dd/MM/yyyy').format(parsed);
  }

  String _money(dynamic value, dynamic currency) {
    final amount = double.tryParse(value?.toString() ?? '') ?? 0;
    final formatted = NumberFormat('#,##0.00').format(amount);
    return '$formatted ${currency ?? 'USD'}';
  }

  String _frequencyLabel(String value) {
    switch (value) {
      case 'daily':
        return 'Quotidienne';
      case 'weekly':
        return 'Hebdomadaire';
      case 'monthly':
        return 'Mensuelle';
      case 'quarterly':
        return 'Trimestrielle';
      case 'yearly':
        return 'Annuelle';
      case 'custom':
        return 'Personnalisée';
      default:
        return value;
    }
  }

  String _statusLabel(String value) {
    switch (value) {
      case 'active':
        return 'Active';
      case 'paused':
        return 'En pause';
      case 'completed':
        return 'Terminée';
      case 'cancelled':
        return 'Annulée';
      default:
        return value;
    }
  }

  Color _statusColor(String value) {
    switch (value) {
      case 'active':
        return gtmMint;
      case 'paused':
        return gtmAmber;
      case 'completed':
        return Colors.blueGrey;
      case 'cancelled':
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  Future<void> _load() async {
    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();

      if (shopId == null || shopId.isEmpty) {
        throw Exception('Boutique introuvable.');
      }

      final result = await gtmDb
          .from('gtm_recurring_expenses')
          .select()
          .eq('id', widget.recurringExpenseId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (!mounted) return;

      if (result == null) {
        setState(() {
          _error = 'Cette dépense récurrente est introuvable.';
          _loading = false;
        });
        return;
      }

      setState(() {
        _data = Map<String, dynamic>.from(result);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _changeStatus(String status) async {
    final data = _data;
    if (data == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          status == 'paused' ? 'Mettre en pause ?' : 'Réactiver ?',
        ),
        content: Text(
          status == 'paused'
              ? 'La génération des prochaines occurrences sera suspendue.'
              : 'La récurrence sera réactivée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _working = true);

    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();

      if (shopId == null) throw Exception('Boutique introuvable.');

      await gtmDb
          .from('gtm_recurring_expenses')
          .update({
            'status': status,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', widget.recurringExpenseId)
          .eq('shop_id', shopId);

      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'paused'
                  ? 'Récurrence mise en pause.'
                  : 'Récurrence réactivée.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) _message('Modification impossible : $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _cancelRecurrence() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cette récurrence ?'),
        content: const Text(
          'La récurrence sera marquée comme annulée. '
          'Les dépenses déjà générées ne seront pas supprimées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Retour'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: gtmCoral,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler la récurrence'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _working = true);

    try {
      final shop = await ref.read(gtmShopProvider.future);
      final shopId = shop['id']?.toString();

      if (shopId == null) throw Exception('Boutique introuvable.');

      await gtmDb
          .from('gtm_recurring_expenses')
          .update({
            'status': 'cancelled',
            'auto_generate': false,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', widget.recurringExpenseId)
          .eq('shop_id', shopId);

      await _load();

      if (mounted) {
        _message('Récurrence annulée.');
      }
    } catch (error) {
      if (mounted) _message('Annulation impossible : $error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _edit() async {
    if (_data == null || _working) return;

    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => GtmRecurringExpenseFormPage(
          recurringExpense: _data,
        ),
      ),
    );

    if (result == true) {
      await _load();
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: gtmInk,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _info(
    String label,
    String value, {
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 19, color: gtmSoft),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: gtmSoft,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value.isEmpty ? 'Non renseigné' : value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: gtmInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(String label, bool value, IconData icon) {
    return _info(
      label,
      value ? 'Activé' : 'Désactivé',
      icon: icon,
    );
  }

  Widget _buildContent() {
    final data = _data!;
    final status = (data['status'] ?? 'active').toString();
    final title =
        (data['name'] ?? data['title'] ?? 'Dépense récurrente').toString();
    final currency = data['currency'] ?? 'USD';
    final frequency = (data['frequency'] ?? 'monthly').toString();
    final interval = data['interval'] ?? 1;

    final canPause = status == 'active';
    final canActivate = status == 'paused';
    final canCancel = status == 'active' || status == 'paused';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                gtmIris,
                gtmIris.withValues(alpha: 0.78),
              ],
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
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _money(data['amount'], currency),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  Chip(
                    backgroundColor: Colors.white,
                    label: Text(
                      _statusLabel(status),
                      style: TextStyle(
                        color: _statusColor(status),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Chip(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    label: Text(
                      _frequencyLabel(frequency),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        _section(
          'Calendrier',
          [
            _info(
              'Fréquence',
              'Tous les $interval ${_frequencyLabel(frequency).toLowerCase()}',
              icon: Icons.repeat,
            ),
            _info(
              'Date de début',
              _date(data['start_date']),
              icon: Icons.event_available_outlined,
            ),
            _info(
              'Date de fin',
              _date(data['end_date']),
              icon: Icons.event_busy_outlined,
            ),
            _info(
              'Prochaine échéance',
              _date(data['next_due_date']),
              icon: Icons.notifications_active_outlined,
            ),
            _info(
              'Dernière génération',
              _date(data['last_generated_at']),
              icon: Icons.history,
            ),
          ],
        ),

        _section(
          'Paramètres de génération',
          [
            _switchRow(
              'Génération automatique',
              data['auto_generate'] == true,
              Icons.auto_mode,
            ),
            _switchRow(
              'Approbation obligatoire',
              data['requires_approval'] != false,
              Icons.verified_user_outlined,
            ),
            _info(
              'Occurrences générées',
              '${data['generated_count'] ?? 0}',
              icon: Icons.format_list_numbered,
            ),
            _info(
              'Limite d’occurrences',
              data['occurrence_limit']?.toString() ?? 'Illimitée',
              icon: Icons.rule,
            ),
          ],
        ),

        _section(
          'Paiement et références',
          [
            _info(
              'Mode de paiement',
              (data['payment_method'] ?? 'Non défini').toString(),
              icon: Icons.account_balance_wallet_outlined,
            ),
            _info(
              'Référence',
              (data['reference'] ?? '').toString(),
              icon: Icons.tag,
            ),
            _info(
              'Description',
              (data['description'] ?? '').toString(),
              icon: Icons.description_outlined,
            ),
            _info(
              'Notes',
              (data['notes'] ?? '').toString(),
              icon: Icons.sticky_note_2_outlined,
            ),
          ],
        ),

        _section(
          'Historique technique',
          [
            _info(
              'Créée le',
              _date(data['created_at']),
              icon: Icons.add_circle_outline,
            ),
            _info(
              'Dernière modification',
              _date(data['updated_at']),
              icon: Icons.update,
            ),
          ],
        ),

        if (_working)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),

        OutlinedButton.icon(
          onPressed: _working ? null : _edit,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Modifier la récurrence'),
        ),
        const SizedBox(height: 10),

        if (canPause)
          OutlinedButton.icon(
            onPressed: _working ? null : () => _changeStatus('paused'),
            icon: const Icon(Icons.pause_circle_outline),
            label: const Text('Mettre en pause'),
          ),

        if (canActivate)
          FilledButton.tonalIcon(
            onPressed: _working ? null : () => _changeStatus('active'),
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Réactiver la récurrence'),
          ),

        if (canCancel) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _working ? null : _cancelRecurrence,
            icon: Icon(Icons.cancel_outlined, color: gtmCoral),
            label: Text(
              'Annuler définitivement la récurrence',
              style: TextStyle(color: gtmCoral),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Détail de la récurrence'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading || _working ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 42,
                          color: gtmCoral,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _loading = true;
                              _error = null;
                            });
                            _load();
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                )
              : _data == null
                  ? const Center(child: Text('Aucune donnée disponible.'))
                  : _buildContent(),
    );
  }
}
