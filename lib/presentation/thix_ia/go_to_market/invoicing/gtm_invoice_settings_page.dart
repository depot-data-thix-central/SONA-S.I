// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings_page.dart
// SONA S.I — Go to Market · Paramètres documents (ultra complet)
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../gtm_core.dart';

// ═══════════════════════════════════════════════════════════════
// MODEL
// ═══════════════════════════════════════════════════════════════
class GtmDocumentSettings {
  const GtmDocumentSettings({
    this.shopId = '',
    this.businessName = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.taxNumber = '',
    this.website = '',
    this.footer = '',
    this.logoUrl = '',
    this.signatureUrl = '',
    this.brandColor = '#4935A8',
    this.defaultTaxPercent = 0,
    this.defaultDueDays = 15,
    this.defaultTerms = '',
    this.defaultNotes = '',
    this.invoicePrefix = 'FAC',
    this.quotePrefix = 'DEV',
    this.receiptPrefix = 'REC',
  });

  final String shopId;
  final String businessName;
  final String address;
  final String phone;
  final String email;
  final String taxNumber;
  final String website;
  final String footer;
  final String logoUrl;
  final String signatureUrl;
  final String brandColor;
  final double defaultTaxPercent;
  final int defaultDueDays;
  final String defaultTerms;
  final String defaultNotes;
  final String invoicePrefix;
  final String quotePrefix;
  final String receiptPrefix;

  factory GtmDocumentSettings.fromJson(Map<String, dynamic> j) =>
      GtmDocumentSettings(
        shopId: j['shop_id']?.toString() ?? '',
        businessName: j['business_name']?.toString() ?? '',
        address: j['address']?.toString() ?? '',
        phone: j['phone']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        taxNumber: j['tax_number']?.toString() ?? '',
        website: j['website']?.toString() ?? '',
        footer: j['footer']?.toString() ?? '',
        logoUrl: j['logo_url']?.toString() ?? '',
        signatureUrl: j['signature_url']?.toString() ?? '',
        brandColor: j['brand_color']?.toString() ?? '#4935A8',
        defaultTaxPercent: _n(j['default_tax_percent']),
        defaultDueDays: _i(j['default_due_days'], 15),
        defaultTerms: j['default_terms']?.toString() ?? '',
        defaultNotes: j['default_notes']?.toString() ?? '',
        invoicePrefix: j['invoice_prefix']?.toString() ?? 'FAC',
        quotePrefix: j['quote_prefix']?.toString() ?? 'DEV',
        receiptPrefix: j['receipt_prefix']?.toString() ?? 'REC',
      );
}

double _n(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v, [int fb = 0]) => v is int ? v : int.tryParse('$v') ?? fb;

Color _colorFromHex(String hex, Color fallback) {
  final h = hex.replaceAll('#', '');
  if (h.length == 6) {
    final v = int.tryParse('FF$h', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

// ═══════════════════════════════════════════════════════════════
// PROVIDER
// ═══════════════════════════════════════════════════════════════
final gtmDocumentSettingsProvider =
    FutureProvider.autoDispose.family<GtmDocumentSettings?, String>(
  (ref, shopId) async {
    final row = await gtmDb
        .from('gtm_document_settings')
        .select()
        .eq('shop_id', shopId)
        .maybeSingle();
    if (row == null) return null;
    return GtmDocumentSettings.fromJson(Map<String, dynamic>.from(row));
  },
);

// ═══════════════════════════════════════════════════════════════
// PAGE
// ═══════════════════════════════════════════════════════════════
class GtmInvoiceSettingsPage extends ConsumerStatefulWidget {
  const GtmInvoiceSettingsPage({super.key, required this.shopId});
  final String shopId;

  @override
  ConsumerState<GtmInvoiceSettingsPage> createState() =>
      _GtmInvoiceSettingsPageState();
}

class _GtmInvoiceSettingsPageState
    extends ConsumerState<GtmInvoiceSettingsPage> {
  static const _primary = Color(0xFF4935A8);
  static const _ink = Color(0xFF221B35);
  static const _muted = Color(0xFF766F8A);
  static const _background = Color(0xFFF8F7FC);
  static const _line = Color(0xFFE8E5EF);
  static const _mint = Color(0xFF16865C);
  static const _coral = Color(0xFFB83A46);
  static const _amber = Color(0xFFCA8731);

  final _formKey = GlobalKey<FormState>();
  final _businessName = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _taxNumber = TextEditingController();
  final _website = TextEditingController();
  final _footer = TextEditingController();
  final _defaultTerms = TextEditingController();
  final _defaultNotes = TextEditingController();
  final _invoicePrefix = TextEditingController(text: 'FAC');
  final _quotePrefix = TextEditingController(text: 'DEV');
  final _receiptPrefix = TextEditingController(text: 'REC');
  final _defaultTax = TextEditingController(text: '0');
  final _defaultDueDays = TextEditingController(text: '15');
  final _brandColorCtrl = TextEditingController(text: '#4935A8');

  String _logoUrl = '';
  String _signatureUrl = '';
  String _brandColor = '#4935A8';

  bool _loading = true;
  bool _saving = false;
  bool _uploadingLogo = false;
  bool _uploadingSignature = false;
  String? _error;

  String _initialSnapshot = '';

  static const _brandPresets = [
    '#4935A8',
    '#221B35',
    '#16865C',
    '#CA8731',
    '#B83A46',
    '#4776B8',
    '#0FAF8F',
    '#8B5CF6',
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _businessName.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
    _taxNumber.dispose();
    _website.dispose();
    _footer.dispose();
    _defaultTerms.dispose();
    _defaultNotes.dispose();
    _invoicePrefix.dispose();
    _quotePrefix.dispose();
    _receiptPrefix.dispose();
    _defaultTax.dispose();
    _defaultDueDays.dispose();
    _brandColorCtrl.dispose();
    super.dispose();
  }

  String get _snapshot => [
        _businessName.text,
        _address.text,
        _phone.text,
        _email.text,
        _taxNumber.text,
        _website.text,
        _footer.text,
        _defaultTerms.text,
        _defaultNotes.text,
        _invoicePrefix.text,
        _quotePrefix.text,
        _receiptPrefix.text,
        _defaultTax.text,
        _defaultDueDays.text,
        _logoUrl,
        _signatureUrl,
        _brandColor,
      ].join('|');

  bool get _dirty => _initialSnapshot.isNotEmpty && _snapshot != _initialSnapshot;

  Future<void> _loadSettings() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await gtmDb
          .from('gtm_document_settings')
          .select()
          .eq('shop_id', widget.shopId)
          .maybeSingle();

      if (result != null) {
        final s = GtmDocumentSettings.fromJson(Map<String, dynamic>.from(result));
        _businessName.text = s.businessName;
        _address.text = s.address;
        _phone.text = s.phone;
        _email.text = s.email;
        _taxNumber.text = s.taxNumber;
        _website.text = s.website;
        _footer.text = s.footer;
        _defaultTerms.text = s.defaultTerms;
        _defaultNotes.text = s.defaultNotes;
        _invoicePrefix.text = s.invoicePrefix;
        _quotePrefix.text = s.quotePrefix;
        _receiptPrefix.text = s.receiptPrefix;
        _defaultTax.text = s.defaultTaxPercent.toString();
        _defaultDueDays.text = s.defaultDueDays.toString();
        _logoUrl = s.logoUrl;
        _signatureUrl = s.signatureUrl;
        _brandColor = s.brandColor;
        _brandColorCtrl.text = s.brandColor;
      }
      _initialSnapshot = _snapshot;
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final user = gtmDb.auth.currentUser;
      if (user == null) throw Exception('Vous devez être connecté.');

      final payload = {
        'shop_id': widget.shopId,
        'owner_id': user.id,
        'business_name': _businessName.text.trim(),
        'address': _address.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'tax_number': _taxNumber.text.trim(),
        'website': _website.text.trim(),
        'footer': _footer.text.trim(),
        'logo_url': _logoUrl.trim(),
        'signature_url': _signatureUrl.trim(),
        'brand_color': _brandColor,
        'default_tax_percent': double.tryParse(_defaultTax.text.trim()) ?? 0,
        'default_due_days': int.tryParse(_defaultDueDays.text.trim()) ?? 15,
        'default_terms': _defaultTerms.text.trim(),
        'default_notes': _defaultNotes.text.trim(),
        'invoice_prefix': _invoicePrefix.text.trim().toUpperCase(),
        'quote_prefix': _quotePrefix.text.trim().toUpperCase(),
        'receipt_prefix': _receiptPrefix.text.trim().toUpperCase(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      await gtmDb
          .from('gtm_document_settings')
          .upsert(payload, onConflict: 'shop_id');

      _initialSnapshot = _snapshot;
      ref.invalidate(gtmDocumentSettingsProvider(widget.shopId));

      if (!mounted) return;
      _toast('Paramètres enregistrés', success: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
      _toast('Erreur : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg, {bool error = false, bool success = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? _coral : (success ? _mint : _primary),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  Future<void> _uploadImage({required bool logo}) async {
    if (logo ? _uploadingLogo : _uploadingSignature) return;

    setState(() {
      if (logo) {
        _uploadingLogo = true;
      } else {
        _uploadingSignature = true;
      }
    });

    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: logo ? 800 : 1200,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final ext = file.name.split('.').last.toLowerCase();
      final folder = logo ? 'logos' : 'signatures';
      final path =
          '$folder/${widget.shopId}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await gtmDb.storage.from('gtm-media').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: 'image/$ext',
              upsert: true,
            ),
          );

      final url = gtmDb.storage.from('gtm-media').getPublicUrl(path);

      setState(() {
        if (logo) {
          _logoUrl = url;
        } else {
          _signatureUrl = url;
        }
      });

      _toast(logo ? 'Logo mis à jour' : 'Signature mise à jour', success: true);
    } catch (e) {
      _toast('Erreur upload : $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          if (logo) {
            _uploadingLogo = false;
          } else {
            _uploadingSignature = false;
          }
        });
      }
    }
  }

  Future<void> _quickFillFromShop() async {
    try {
      final shop = await gtmDb
          .from('gtm_shops')
          .select('name, slug, whatsapp')
          .eq('id', widget.shopId)
          .maybeSingle();
      if (shop == null) {
        _toast('Boutique introuvable', error: true);
        return;
      }

      setState(() {
        if (_businessName.text.trim().isEmpty) {
          _businessName.text = shop['name']?.toString() ?? '';
        }
        if (_phone.text.trim().isEmpty) {
          _phone.text = shop['whatsapp']?.toString() ?? '';
        }
        if (_website.text.trim().isEmpty) {
          final slug = shop['slug']?.toString() ?? '';
          if (slug.isNotEmpty) {
            _website.text = '$gtmShopBase$slug';
          }
        }
      });

      _toast('Champs remplis depuis la boutique');
    } catch (e) {
      _toast('Erreur : $e', error: true);
    }
  }

  Future<void> _resetDefaults() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Réinitialiser ?'),
        content: const Text(
          'Tous les champs seront vidés ou remis aux valeurs par défaut. Le formulaire ne sera pas enregistré automatiquement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _businessName.clear();
      _address.clear();
      _phone.clear();
      _email.clear();
      _taxNumber.clear();
      _website.clear();
      _footer.clear();
      _defaultTerms.clear();
      _defaultNotes.clear();
      _invoicePrefix.text = 'FAC';
      _quotePrefix.text = 'DEV';
      _receiptPrefix.text = 'REC';
      _defaultTax.text = '0';
      _defaultDueDays.text = '15';
      _logoUrl = '';
      _signatureUrl = '';
      _brandColor = '#4935A8';
      _brandColorCtrl.text = '#4935A8';
    });
  }

  Future<bool> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Abandonner ?'),
        content: const Text('Des modifications n\'ont pas été enregistrées.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer l\'édition'),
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

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          elevation: 0,
          title: const Text(
            'Paramètres des documents',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            if (_dirty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _coral.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: _coral,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Non enregistré',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _coral,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            IconButton(
              tooltip: 'Réinitialiser',
              onPressed: _loading || _saving ? null : _resetDefaults,
              icon: const Icon(Icons.restart_alt_rounded, size: 22),
            ),
            IconButton(
              tooltip: 'Enregistrer',
              onPressed:
                  _loading || _saving || !_dirty ? null : _saveSettings,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primary,
                      ),
                    )
                  : const Icon(Icons.save_outlined, size: 22),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : RefreshIndicator(
                color: _primary,
                onRefresh: _loadSettings,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                    children: [
                      _introCard(),

                      const SizedBox(height: 20),
                      _sectionTitle(
                          Icons.business_outlined, 'Identité commerciale'),
                      const SizedBox(height: 10),
                      _card(
                        child: Column(
                          children: [
                            _logoPicker(),
                            const SizedBox(height: 14),
                            _field(
                              controller: _businessName,
                              label: 'Nom de l\'entreprise',
                              hint: 'Ex. : Mon entreprise SARL',
                              icon: Icons.store_outlined,
                              required: true,
                            ),
                            _field(
                              controller: _taxNumber,
                              label: 'Numéro fiscal',
                              hint: 'NIF, TIN, RCCM ou autre',
                              icon: Icons.badge_outlined,
                            ),
                            _field(
                              controller: _website,
                              label: 'Site web',
                              hint: 'https://www.entreprise.com',
                              icon: Icons.language_outlined,
                              keyboardType: TextInputType.url,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      _sectionTitle(
                          Icons.contact_mail_outlined, 'Coordonnées'),
                      const SizedBox(height: 10),
                      _card(
                        child: Column(
                          children: [
                            _field(
                              controller: _address,
                              label: 'Adresse',
                              hint: 'Adresse complète',
                              icon: Icons.location_on_outlined,
                              maxLines: 2,
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: _field(
                                    controller: _phone,
                                    label: 'Téléphone',
                                    hint: '+243...',
                                    icon: Icons.phone_outlined,
                                    keyboardType: TextInputType.phone,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _field(
                                    controller: _email,
                                    label: 'Email',
                                    hint: 'contact@...',
                                    icon: Icons.email_outlined,
                                    keyboardType: TextInputType.emailAddress,
                                    validator: (v) {
                                      final s = v?.trim() ?? '';
                                      if (s.isNotEmpty &&
                                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                              .hasMatch(s)) {
                                        return 'Email invalide';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      _sectionTitle(
                          Icons.palette_outlined, 'Apparence des PDF'),
                      const SizedBox(height: 10),
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Couleur de marque',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: _ink)),
                            const SizedBox(height: 3),
                            const Text(
                                'Utilisée pour les titres et accents des PDF',
                                style: TextStyle(
                                    fontSize: 11, color: _muted)),
                            const SizedBox(height: 12),
                            _colorPicker(),
                            const SizedBox(height: 14),
                            _livePreview(),
                            const SizedBox(height: 14),
                            _field(
                              controller: _footer,
                              label: 'Pied de page',
                              hint: 'Merci pour votre confiance.',
                              icon: Icons.notes_outlined,
                              maxLines: 2,
                            ),
                            _signaturePicker(),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      _sectionTitle(
                          Icons.tag_rounded, 'Numérotation des documents'),
                      const SizedBox(height: 10),
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Préfixes devant le numéro (ex : FAC-2601-0001)',
                              style: TextStyle(fontSize: 11.5, color: _muted),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _field(
                                    controller: _invoicePrefix,
                                    label: 'Facture',
                                    hint: 'FAC',
                                    icon: Icons.receipt_long_outlined,
                                    maxLength: 6,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _field(
                                    controller: _quotePrefix,
                                    label: 'Devis',
                                    hint: 'DEV',
                                    icon: Icons.request_quote_outlined,
                                    maxLength: 6,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _field(
                                    controller: _receiptPrefix,
                                    label: 'Reçu',
                                    hint: 'REC',
                                    icon: Icons.receipt_rounded,
                                    maxLength: 6,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),
                      _sectionTitle(
                          Icons.tune_rounded, 'Paramètres par défaut'),
                      const SizedBox(height: 10),
                      _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Appliqués automatiquement aux nouveaux documents',
                              style: TextStyle(fontSize: 11.5, color: _muted),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _field(
                                    controller: _defaultTax,
                                    label: 'Taxe par défaut (%)',
                                    hint: '0',
                                    icon: Icons.percent_rounded,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    validator: (v) {
                                      final s = (v ?? '').trim();
                                      if (s.isEmpty) return null;
                                      final n = double.tryParse(s);
                                      if (n == null || n < 0 || n > 100) {
                                        return '0 à 100';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _field(
                                    controller: _defaultDueDays,
                                    label: 'Délai paiement (j)',
                                    hint: '15',
                                    icon: Icons.timer_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: (v) {
                                      final s = (v ?? '').trim();
                                      if (s.isEmpty) return null;
                                      final n = int.tryParse(s);
                                      if (n == null || n < 0 || n > 365) {
                                        return '0 à 365';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            _field(
                              controller: _defaultTerms,
                              label: 'Conditions de paiement par défaut',
                              hint: 'Paiement à 30 jours, 50% à la commande...',
                              icon: Icons.gavel_outlined,
                              maxLines: 2,
                            ),
                            _field(
                              controller: _defaultNotes,
                              label: 'Notes par défaut',
                              hint: 'Merci pour votre confiance.',
                              icon: Icons.sticky_note_2_outlined,
                              maxLines: 2,
                            ),
                          ],
                        ),
                      ),

                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _coral.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: _coral.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded,
                                  size: 18, color: _coral),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_error!,
                                    style: const TextStyle(
                                        fontSize: 12, color: _coral)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),
                      _quickFillButton(),

                      const SizedBox(height: 20),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          onPressed:
                              _saving || !_dirty ? null : _saveSettings,
                          style: FilledButton.styleFrom(
                            backgroundColor: _primary,
                            disabledBackgroundColor:
                                _primary.withValues(alpha: 0.35),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15)),
                          ),
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Icon(_dirty
                                  ? Icons.save_outlined
                                  : Icons.check_rounded),
                          label: Text(
                            _saving
                                ? 'Enregistrement...'
                                : (_dirty
                                    ? 'Enregistrer les paramètres'
                                    : 'Aucune modification'),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // ── Composants ────────────────────────────────────────────────

  Widget _introCard() => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF4935A8), Color(0xFF7160C8)],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(13),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.receipt_long_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Votre identité sur vos documents',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Ces informations apparaîtront sur vos factures, devis et reçus PDF.',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _sectionTitle(IconData icon, String title) => Row(
        children: [
          Icon(icon, color: _primary, size: 18),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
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

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool required = false,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    TextCapitalization? textCapitalization,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLength,
        keyboardType: keyboardType,
        textCapitalization:
            textCapitalization ?? TextCapitalization.sentences,
        validator: validator ??
            (required
                ? (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Obligatoire';
                    }
                    return null;
                  }
                : null),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          prefixIcon: Icon(icon, size: 18),
          filled: true,
          fillColor: _background,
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
        ),
      ),
    );
  }

  Widget _logoPicker() {
    return Row(
      children: [
        InkWell(
          onTap: _uploadingLogo ? null : () => _uploadImage(logo: true),
          borderRadius: BorderRadius.circular(40),
          child: Stack(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: _background,
                  shape: BoxShape.circle,
                  border: Border.all(color: _line, width: 1.5),
                  image: _logoUrl.isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(_logoUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _logoUrl.isEmpty
                    ? (_uploadingLogo
                        ? const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _primary),
                            ),
                          )
                        : const Icon(Icons.add_photo_alternate_outlined,
                            size: 28, color: _muted))
                    : null,
              ),
              if (_logoUrl.isNotEmpty)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_outlined,
                        size: 12, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Logo de l\'entreprise',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: _ink)),
              const SizedBox(height: 3),
              Text(
                _logoUrl.isEmpty
                    ? 'PNG ou JPG · affiché en haut des PDF'
                    : 'Touchez pour remplacer',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              if (_logoUrl.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: _uploadingLogo
                            ? null
                            : () => _uploadImage(logo: true),
                        style: TextButton.styleFrom(
                          foregroundColor: _primary,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 14),
                        label: const Text('Remplacer',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                      TextButton.icon(
                        onPressed: _uploadingLogo
                            ? null
                            : () => setState(() => _logoUrl = ''),
                        style: TextButton.styleFrom(
                          foregroundColor: _coral,
                          padding:
                              const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 14),
                        label: const Text('Supprimer',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _signaturePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Signature (optionnel)',
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 3),
        const Text('Apposée en bas des documents',
            style: TextStyle(fontSize: 11, color: _muted)),
        const SizedBox(height: 10),
        if (_signatureUrl.isNotEmpty)
          Container(
            height: 90,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _line),
              image: DecorationImage(
                image: NetworkImage(_signatureUrl),
                fit: BoxFit.contain,
              ),
            ),
          ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _uploadingSignature
                  ? null
                  : () => _uploadImage(logo: false),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              icon: _uploadingSignature
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: _primary),
                    )
                  : const Icon(Icons.edit_outlined, size: 16),
              label: Text(
                _signatureUrl.isEmpty ? 'Ajouter' : 'Remplacer',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            if (_signatureUrl.isNotEmpty) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: _uploadingSignature
                    ? null
                    : () => setState(() => _signatureUrl = ''),
                style: TextButton.styleFrom(
                  foregroundColor: _coral,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Retirer',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _colorPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final hex in _brandPresets)
              InkWell(
                onTap: () => setState(() {
                  _brandColor = hex;
                  _brandColorCtrl.text = hex;
                }),
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _colorFromHex(hex, _primary),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _brandColor == hex ? _ink : Colors.transparent,
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _colorFromHex(hex, _primary)
                            .withValues(alpha: 0.30),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: _brandColor == hex
                      ? const Icon(Icons.check_rounded,
                          size: 20, color: Colors.white)
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _colorFromHex(_brandColor, _primary),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _line),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _brandColorCtrl,
                style: const TextStyle(
                    fontSize: 12.5, fontFamily: 'monospace'),
                decoration: InputDecoration(
                  labelText: 'Code hexadécimal',
                  labelStyle:
                      const TextStyle(fontSize: 12, color: _muted),
                  filled: true,
                  fillColor: _background,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _primary),
                  ),
                ),
                onChanged: (v) {
                  final s = v.trim().toUpperCase();
                  if (RegExp(r'^#[0-9A-F]{6}$').hasMatch(s)) {
                    setState(() => _brandColor = s);
                  }
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _livePreview() {
    final color = _colorFromHex(_brandColor, _primary);
    final name = _businessName.text.trim().isEmpty
        ? 'Votre entreprise'
        : _businessName.text.trim();
    final prefix = _invoicePrefix.text.trim().isEmpty
        ? 'FAC'
        : _invoicePrefix.text.trim().toUpperCase();
    final number = '$prefix-XXXX-0001';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('APERÇU',
              style: TextStyle(
                  fontSize: 9,
                  color: _muted,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1)),
          const SizedBox(height: 8),
          Row(
            children: [
              if (_logoUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    _logoUrl,
                    width: 32,
                    height: 32,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 32,
                      height: 32,
                      color: _line,
                      child: Icon(Icons.business, size: 16, color: color),
                    ),
                  ),
                )
              else
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.business_rounded,
                      size: 16, color: color),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: _ink),
                    overflow: TextOverflow.ellipsis),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(number,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 10)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickFillButton() => InkWell(
        onTap: _quickFillFromShop,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _primary.withValues(alpha: 0.20)),
          ),
          child: Row(
            children: [
              const Icon(Icons.bolt_rounded, color: _primary, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Remplissage rapide',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: _ink)),
                    SizedBox(height: 2),
                    Text(
                      'Préremplir avec les infos de la boutique (nom, WhatsApp, URL)',
                      style: TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _primary),
            ],
          ),
        ),
      );
}
