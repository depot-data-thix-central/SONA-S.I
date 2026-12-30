// lib/presentation/thix_ia/go_to_market/gtm_invoice_tax_settings_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'gtm_tax_settings.dart';
import 'gtm_tax_settings_provider.dart';

class GtmInvoiceTaxSettingsPage extends ConsumerStatefulWidget {
  const GtmInvoiceTaxSettingsPage({super.key, required this.shopId});
  final String shopId;

  @override
  ConsumerState<GtmInvoiceTaxSettingsPage> createState() =>
      _GtmInvoiceTaxSettingsPageState();
}

class _GtmInvoiceTaxSettingsPageState
    extends ConsumerState<GtmInvoiceTaxSettingsPage> {
  static const _primary = Color(0xFF4935A8);
  static const _ink = Color(0xFF221B35);
  static const _muted = Color(0xFF766F8A);
  static const _line = Color(0xFFE8E5EF);
  static const _coral = Color(0xFFB83A46);
  static const _mint = Color(0xFF21865A);
  static const _amber = Color(0xFFCA8731);

  final _formKey = GlobalKey<FormState>();
  final _taxName = TextEditingController();
  final _taxNumber = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _exemption = TextEditingController();
  final _previewAmount = TextEditingController(text: '1000');

  String _country = 'CD';
  bool _enabled = false;
  bool _pricesIncludeTax = false;
  bool _initialized = false;
  bool _dirty = false;
  bool _saving = false;
  List<GtmExtraTax> _extras = [];

  @override
  void dispose() {
    _taxName.dispose();
    _taxNumber.dispose();
    _rate.dispose();
    _exemption.dispose();
    _previewAmount.dispose();
    super.dispose();
  }

  void _fill(GtmTaxSettings s) {
    if (_initialized) return;
    _country = s.countryCode;
    _enabled = s.enabled;
    _pricesIncludeTax = s.pricesIncludeTax;
    _taxName.text = s.taxName;
    _rate.text = s.taxRate.toString();
    _taxNumber.text = s.taxNumber;
    _exemption.text = s.exemptionReason;
    _extras = List.of(s.extraTaxes);
    _initialized = true;
    _dirty = false;
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
    else setState(() {});
  }

  GtmTaxSettings _buildCurrent() => GtmTaxSettings(
        shopId: widget.shopId,
        countryCode: _country,
        enabled: _enabled,
        taxName: _taxName.text.trim(),
        taxRate: double.tryParse(_rate.text.replaceAll(',', '.')) ?? 0,
        taxNumber: _taxNumber.text.trim(),
        pricesIncludeTax: _pricesIncludeTax,
        extraTaxes: _extras,
        exemptionReason: _exemption.text.trim(),
      );

  void _onCountryChanged(String code) {
    final preset = gtmTaxPresetFor(code);
    setState(() {
      _country = code;
      // Auto-fill si les champs n'ont pas été modifiés manuellement
      if (!_dirty) {
        _taxName.text = preset.defaultTaxName;
        _rate.text = preset.defaultRate.toString();
      }
      _dirty = true;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(gtmTaxSettingsProvider(widget.shopId).notifier)
          .save(_buildCurrent());
      if (!mounted) return;
      setState(() => _dirty = false);
      _toast('Configuration fiscale enregistrée.', success: true);
    } catch (e) {
      _toast('Erreur : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addExtra() async {
    final v = await showDialog<GtmExtraTax>(
      context: context,
      builder: (ctx) => _AddExtraDialog(),
    );
    if (v == null) return;
    setState(() {
      _extras = [..._extras, v];
      _dirty = true;
    });
  }

  void _removeExtra(int i) {
    setState(() {
      _extras = [..._extras]..removeAt(i);
      _dirty = true;
    });
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Abandonner ?'),
        content: const Text('Les modifications non enregistrées seront perdues.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Abandonner',
                style: TextStyle(color: _coral, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _toast(String msg, {bool success = false, bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? _coral : (success ? _mint : _primary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(gtmTaxSettingsProvider(widget.shopId));

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F7FC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          elevation: 0,
          title: const Text('Configuration fiscale',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (_dirty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _coral.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 6, color: _coral),
                        SizedBox(width: 6),
                        Text('Non enregistré',
                            style: TextStyle(
                                fontSize: 10.5,
                                color: _coral,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
              ),
            IconButton(
              onPressed: _saving || !_dirty ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _primary))
                  : const Icon(Icons.save_outlined),
              tooltip: 'Enregistrer',
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: async.when(
          loading: () =>
              const Center(child: CircularProgressIndicator(color: _primary)),
          error: (e, _) => Center(child: Text('Erreur : $e')),
          data: (settings) {
            _fill(settings);
            return Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                children: [
                  _infoCard(),
                  const SizedBox(height: 20),
                  _section('Pays et juridiction'),
                  const SizedBox(height: 10),
                  _card(
                    child: DropdownButtonFormField<String>(
                      value: _country,
                      isExpanded: true,
                      decoration: _decoration(
                          'Pays de l\'entreprise', Icons.public_outlined),
                      items: kGtmTaxPresets
                          .map((p) => DropdownMenuItem(
                                value: p.code,
                                child: Text(p.label,
                                    overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _onCountryChanged(v);
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  _section('Paramètres de taxation'),
                  const SizedBox(height: 10),
                  _card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Activer les taxes',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Appliquer une taxe aux lignes des nouveaux documents.',
                              style: TextStyle(fontSize: 11)),
                          activeThumbColor: _primary,
                          value: _enabled,
                          onChanged: (v) {
                            setState(() {
                              _enabled = v;
                              _dirty = true;
                            });
                          },
                        ),
                        if (_enabled) ...[
                          const Divider(height: 22),
                          TextFormField(
                            controller: _taxName,
                            decoration: _decoration(
                                'Nom de la taxe', Icons.label_outline),
                            onChanged: (_) => _markDirty(),
                            validator: (v) {
                              if (_enabled && (v == null || v.trim().isEmpty)) {
                                return 'Indiquez le nom de la taxe.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _rate,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*([.,]\d{0,4})?$')),
                            ],
                            decoration: _decoration(
                                'Taux (%)', Icons.percent_outlined),
                            onChanged: (_) => _markDirty(),
                            validator: (v) {
                              if (!_enabled) return null;
                              final r = double.tryParse(
                                  (v ?? '').replaceAll(',', '.'));
                              if (r == null || r < 0 || r > 100) {
                                return 'Saisissez un taux entre 0 et 100.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _taxNumber,
                            decoration: _decoration(
                                'Identifiant fiscal (${gtmTaxPresetFor(_country).taxNumberHint})',
                                Icons.badge_outlined),
                            onChanged: (_) => _markDirty(),
                            validator: (v) {
                              if (_enabled && (v == null || v.trim().isEmpty)) {
                                return 'L\'identifiant fiscal est requis.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Prix incluant déjà la taxe',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: const Text(
                                'Les montants saisis sont considérés TTC.',
                                style: TextStyle(fontSize: 11)),
                            activeThumbColor: _primary,
                            value: _pricesIncludeTax,
                            onChanged: (v) {
                              setState(() {
                                _pricesIncludeTax = v;
                                _dirty = true;
                              });
                            },
                          ),

                          // ── Exonération si taux = 0
                          if ((double.tryParse(_rate.text
                                      .replaceAll(',', '.')) ??
                                  0) ==
                              0) ...[
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _exemption,
                              maxLines: 2,
                              decoration: _decoration(
                                  'Motif d\'exonération',
                                  Icons.info_outline),
                              onChanged: (_) => _markDirty(),
                              validator: (v) {
                                if (_enabled &&
                                    _rate.text.trim() == '0' &&
                                    (v == null || v.trim().isEmpty)) {
                                  return 'Expliquez pourquoi la taxe est exonérée.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),

                  // ── Taxes secondaires
                  if (_enabled) ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Taxes secondaires',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: _ink)),
                        ),
                        TextButton.icon(
                          onPressed: _addExtra,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Ajouter'),
                          style: TextButton.styleFrom(
                              foregroundColor: _primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_extras.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _line),
                        ),
                        child: const Text(
                            'Aucune taxe secondaire. Utilisez « Ajouter » pour une contribution locale, un prélèvement, etc.',
                            style: TextStyle(fontSize: 11.5, color: _muted)),
                      )
                    else
                      for (int i = 0; i < _extras.length; i++)
                        _extraTile(i),

                    // ── Aperçu
                    const SizedBox(height: 22),
                    _section('Aperçu du calcul'),
                    const SizedBox(height: 10),
                    _previewCard(),
                  ],

                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5DF),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF956400)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cette configuration est fournie par votre entreprise. Vérifiez les règles fiscales applicables dans votre pays avant de facturer. NYIKA IA ne détermine pas automatiquement vos obligations fiscales.',
                            style: TextStyle(
                                color: Color(0xFF76551B), fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _saving || !_dirty ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: _primary,
                        disabledBackgroundColor: _primary.withValues(alpha: 0.35),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _saving
                            ? 'Enregistrement…'
                            : (_dirty
                                ? 'Enregistrer'
                                : 'Aucune modification'),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ── WIDGETS ────────────────────────────────────────────────

  Widget _infoCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF4935A8), Color(0xFF7160C8)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.account_balance_outlined, color: Colors.white, size: 30),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fiscalité de votre entreprise',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text(
                    'Configurez vos taxes selon votre juridiction et votre activité.',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _section(String t) => Text(
        t,
        style: const TextStyle(
            color: _ink, fontWeight: FontWeight.w800, fontSize: 14),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line),
        ),
        child: child,
      );

  Widget _extraTile(int i) {
    final e = _extras[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          const Icon(Icons.receipt_long_outlined, size: 18, color: _primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                Text('${e.rate.toStringAsFixed(2)} %',
                    style: const TextStyle(fontSize: 11, color: _muted)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded,
                size: 18, color: _coral),
            onPressed: () => _removeExtra(i),
          ),
        ],
      ),
    );
  }

  Widget _previewCard() {
    final settings = _buildCurrent();
    final amount = double.tryParse(
            _previewAmount.text.replaceAll(',', '.')) ??
        0;
    final (ht, tax, ttc) = settings.computeBreakdown(amount);
    final details = settings.computeDetailedTaxes(amount);

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Montant à tester',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: _muted)),
          const SizedBox(height: 8),
          TextFormField(
            controller: _previewAmount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _decoration('Montant', Icons.calculate_outlined),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          _previewRow('Montant HT', ht, bold: false),
          for (final d in details)
            _previewRow('${d.name} (${d.rate.toStringAsFixed(2)} %)', d.amount,
                color: _amber),
          const Divider(height: 22),
          _previewRow(
            settings.pricesIncludeTax ? 'Total TTC (saisi)' : 'Total TTC',
            ttc,
            bold: true,
            color: _primary,
          ),
          if (settings.pricesIncludeTax) ...[
            const SizedBox(height: 4),
            const Text(
              'Le montant saisi inclut déjà la taxe.',
              style: TextStyle(fontSize: 10.5, color: _muted, fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewRow(String label, double value,
      {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: bold ? 13 : 12,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                    color: bold ? _ink : _muted)),
          ),
          Text(value.toStringAsFixed(2),
              style: TextStyle(
                  fontSize: bold ? 14 : 12.5,
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                  color: color ?? _ink)),
        ],
      ),
    );
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
        filled: true,
        fillColor: const Color(0xFFF8F7FC),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      );
}

// ═══════════════════════════════════════════════════════════════
// ADD EXTRA DIALOG
// ═══════════════════════════════════════════════════════════════
class _AddExtraDialog extends StatefulWidget {
  @override
  State<_AddExtraDialog> createState() => _AddExtraDialogState();
}

class _AddExtraDialogState extends State<_AddExtraDialog> {
  static const Color _primary = Color(0xFF4338CA);
  static const Color _coral = Color(0xFFEF4444);
  final _name = TextEditingController();
  final _rate = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final rate =
        double.tryParse(_rate.text.replaceAll(',', '.')) ?? 0;
    if (name.isEmpty) {
      setState(() => _error = 'Nom requis');
      return;
    }
    if (rate < 0 || rate > 100) {
      setState(() => _error = 'Taux 0-100');
      return;
    }
    Navigator.pop(context, GtmExtraTax(name: name, rate: rate));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Ajouter une taxe secondaire',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nom (ex : Contribution)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rate,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Taux (%)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: _coral, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: _primary),
          child: const Text('Ajouter'),
        ),
      ],
    );
  }
}
