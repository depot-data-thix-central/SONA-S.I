// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings_form.dart
// SONA S.I — Go to Market · Formulaire paramètres documents (complet)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../gtm_core.dart';
import 'gtm_invoice_settings.dart';
import 'gtm_invoice_settings_provider.dart';

class GtmInvoiceSettingsForm extends ConsumerStatefulWidget {
  const GtmInvoiceSettingsForm({
    super.key,
    required this.shopId,
    this.onSaved,
  });

  final String shopId;
  final VoidCallback? onSaved;

  @override
  ConsumerState<GtmInvoiceSettingsForm> createState() =>
      _GtmInvoiceSettingsFormState();
}

class _GtmInvoiceSettingsFormState
    extends ConsumerState<GtmInvoiceSettingsForm> {
  final _formKey = GlobalKey<FormState>();

  // ── Controllers — identité
  final _name = TextEditingController();
  final _taxNumber = TextEditingController();
  final _website = TextEditingController();

  // ── Coordonnées
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  // ── Personnalisation
  final _footer = TextEditingController();
  final _defaultTerms = TextEditingController();
  final _defaultNotes = TextEditingController();

  // ── Préfixes de numérotation
  final _invoicePrefix = TextEditingController(text: kDefaultInvoicePrefix);
  final _quotePrefix = TextEditingController(text: kDefaultQuotePrefix);
  final _receiptPrefix = TextEditingController(text: kDefaultReceiptPrefix);

  // ── Valeurs par défaut
  final _defaultTax = TextEditingController(text: '0');
  final _defaultDueDays = TextEditingController(text: '15');

  // ── Brand
  final _brandColorCtrl = TextEditingController(text: kDefaultBrandColor);

  // ── État
  String? _logoUrl;
  String? _signatureUrl;
  String _brandColor = kDefaultBrandColor;

  bool _initialized = false;
  bool _saving = false;
  bool _uploadingLogo = false;
  bool _uploadingSignature = false;
  bool _dirty = false;

  static const _primary = Color(0xFF4935A8);
  static const _ink = Color(0xFF221B35);
  static const _muted = Color(0xFF766F8A);
  static const _line = Color(0xFFE8E5EF);
  static const _coral = Color(0xFFB83A46);
  static const _mint = Color(0xFF21865A);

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
  void dispose() {
    _name.dispose();
    _taxNumber.dispose();
    _website.dispose();
    _address.dispose();
    _phone.dispose();
    _email.dispose();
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

  void _fill(GtmInvoiceSettings settings) {
    if (_initialized) return;

    _name.text = settings.businessName;
    _address.text = settings.address;
    _phone.text = settings.phone;
    _email.text = settings.email;
    _taxNumber.text = settings.taxNumber;
    _website.text = settings.website;
    _footer.text = settings.footer;
    _defaultTerms.text = settings.defaultTerms;
    _defaultNotes.text = settings.defaultNotes;
    _invoicePrefix.text = settings.invoicePrefix;
    _quotePrefix.text = settings.quotePrefix;
    _receiptPrefix.text = settings.receiptPrefix;
    _defaultTax.text = settings.defaultTaxPercent.toString();
    _defaultDueDays.text = settings.defaultDueDays.toString();

    _logoUrl = settings.logoUrl;
    _signatureUrl = settings.signatureUrl;
    _brandColor = settings.brandColor;
    _brandColorCtrl.text = settings.brandColor;

    _initialized = true;
    _dirty = false;
  }

  void _onChanged() {
    if (!_dirty) setState(() => _dirty = true);
  }

  // ═══════════════════════════════════════════════════════════════
  // SAVE
  // ═══════════════════════════════════════════════════════════════
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _dirty = false;
    });

    try {
      final settings = GtmInvoiceSettings(
        shopId: widget.shopId,
        businessName: _name.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        taxNumber: _taxNumber.text.trim(),
        website: _website.text.trim(),
        footer: _footer.text.trim(),
        logoUrl: _logoUrl,
        signatureUrl: _signatureUrl,
        brandColor: _brandColor,
        defaultTaxPercent: double.tryParse(_defaultTax.text.trim()) ?? 0,
        defaultDueDays: int.tryParse(_defaultDueDays.text.trim()) ?? 15,
        defaultTerms: _defaultTerms.text.trim(),
        defaultNotes: _defaultNotes.text.trim(),
        invoicePrefix: _invoicePrefix.text.trim().toUpperCase(),
        quotePrefix: _quotePrefix.text.trim().toUpperCase(),
        receiptPrefix: _receiptPrefix.text.trim().toUpperCase(),
      );

      await ref
          .read(gtmInvoiceSettingsProvider(widget.shopId).notifier)
          .save(settings);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paramètres enregistrés.'),
          backgroundColor: _mint,
          behavior: SnackBarBehavior.floating,
        ),
      );

      widget.onSaved?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _dirty = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur : $e'),
          backgroundColor: _coral,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // UPLOAD IMAGE
  // ═══════════════════════════════════════════════════════════════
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

      if (!mounted) return;
      setState(() {
        if (logo) {
          _logoUrl = url;
        } else {
          _signatureUrl = url;
        }
        _dirty = true;
      });

      _toast(logo ? 'Logo mis à jour' : 'Signature mise à jour',
          success: true);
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

  // ═══════════════════════════════════════════════════════════════
  // QUICK FILL depuis gtm_shops
  // ═══════════════════════════════════════════════════════════════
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
        if (_name.text.trim().isEmpty) {
          _name.text = shop['name']?.toString() ?? '';
        }
        if (_phone.text.trim().isEmpty) {
          _phone.text = shop['whatsapp']?.toString() ?? '';
        }
        if (_website.text.trim().isEmpty) {
          final slug = shop['slug']?.toString() ?? '';
          if (slug.isNotEmpty) _website.text = '$gtmShopBase$slug';
        }
        _dirty = true;
      });

      _toast('Champs préremplis depuis la boutique');
    } catch (e) {
      _toast('Erreur : $e', error: true);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // RESET
  // ═══════════════════════════════════════════════════════════════
  Future<void> _resetDefaults() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Réinitialiser ?'),
        content: const Text(
            'Les champs seront vidés ou remis aux valeurs par défaut.'),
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
      _name.clear();
      _address.clear();
      _phone.clear();
      _email.clear();
      _taxNumber.clear();
      _website.clear();
      _footer.clear();
      _defaultTerms.clear();
      _defaultNotes.clear();
      _invoicePrefix.text = kDefaultInvoicePrefix;
      _quotePrefix.text = kDefaultQuotePrefix;
      _receiptPrefix.text = kDefaultReceiptPrefix;
      _defaultTax.text = '0';
      _defaultDueDays.text = '15';
      _logoUrl = null;
      _signatureUrl = null;
      _brandColor = kDefaultBrandColor;
      _brandColorCtrl.text = kDefaultBrandColor;
      _dirty = true;
    });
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

  // ═══════════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(gtmInvoiceSettingsProvider(widget.shopId));

    return settingsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(color: _primary),
        ),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 36),
              const SizedBox(height: 10),
              const Text('Impossible de charger les paramètres.'),
              const SizedBox(height: 6),
              Text(error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: _muted)),
              TextButton(
                onPressed: () =>
                    ref.invalidate(gtmInvoiceSettingsProvider(widget.shopId)),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
      data: (settings) {
        _fill(settings);

        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Intro
              _introCard(),

              // ── Identité
              _section('Identité commerciale', Icons.business_outlined),
              _card(
                child: Column(
                  children: [
                    _logoPicker(),
                    const SizedBox(height: 14),
                    _field(
                      _name,
                      'Nom de l\'entreprise',
                      Icons.store_outlined,
                      required: true,
                    ),
                    _field(
                      _taxNumber,
                      'Numéro fiscal',
                      Icons.badge_outlined,
                      hint: 'NIF, TIN, RCCM…',
                    ),
                    _field(
                      _website,
                      'Site web',
                      Icons.language_outlined,
                      keyboardType: TextInputType.url,
                      hint: 'https://…',
                    ),
                  ],
                ),
              ),

              // ── Coordonnées
              _section('Coordonnées', Icons.contact_mail_outlined),
              _card(
                child: Column(
                  children: [
                    _field(
                      _address,
                      'Adresse',
                      Icons.location_on_outlined,
                      maxLines: 2,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _field(
                            _phone,
                            'Téléphone',
                            Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(
                            _email,
                            'Email',
                            Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              final email = value?.trim() ?? '';
                              if (email.isNotEmpty &&
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(email)) {
                                return 'Email invalide.';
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

              // ── Apparence PDF
              _section('Apparence des PDF', Icons.palette_outlined),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _colorLabel(),
                    const SizedBox(height: 12),
                    _colorPicker(),
                    const SizedBox(height: 14),
                    _livePreview(),
                    const SizedBox(height: 14),
                    _field(
                      _footer,
                      'Pied de page',
                      Icons.notes_outlined,
                      maxLines: 2,
                      hint: 'Merci pour votre confiance.',
                    ),
                    _signaturePicker(),
                  ],
                ),
              ),

              // ── Numérotation
              _section('Numérotation des documents', Icons.tag_rounded),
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
                            _invoicePrefix,
                            'Facture',
                            Icons.receipt_long_outlined,
                            maxLength: 6,
                            textCapitalization:
                                TextCapitalization.characters,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _field(
                            _quotePrefix,
                            'Devis',
                            Icons.request_quote_outlined,
                            maxLength: 6,
                            textCapitalization:
                                TextCapitalization.characters,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _field(
                            _receiptPrefix,
                            'Reçu',
                            Icons.receipt_rounded,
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

              // ── Valeurs par défaut
              _section('Valeurs par défaut', Icons.tune_rounded),
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Appliquées automatiquement aux nouveaux documents',
                      style: TextStyle(fontSize: 11.5, color: _muted),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _field(
                            _defaultTax,
                            'Taxe par défaut (%)',
                            Icons.percent_rounded,
                            keyboardType: const TextInputType.numberWithOptions(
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
                            _defaultDueDays,
                            'Délai paiement (j)',
                            Icons.timer_outlined,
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
                    _field(
                      _defaultTerms,
                      'Conditions de paiement par défaut',
                      Icons.gavel_outlined,
                      maxLines: 2,
                      hint: 'Paiement à 30 jours…',
                    ),
                    _field(
                      _defaultNotes,
                      'Notes par défaut',
                      Icons.sticky_note_2_outlined,
                      maxLines: 2,
                      hint: 'Merci pour votre confiance.',
                    ),
                  ],
                ),
              ),

              // ── Quick fill
              _quickFillButton(),

              const SizedBox(height: 18),

              // ── Actions
              Row(
                children: [
                  if (_dirty)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving || _uploadingLogo || _uploadingSignature
                            ? null
                            : _resetDefaults,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _coral,
                          side: BorderSide(color: _coral.withValues(alpha: 0.5)),
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.restart_alt_rounded, size: 18),
                        label: const Text('Réinitialiser',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  if (_dirty) const SizedBox(width: 10),
                  Expanded(
                    flex: _dirty ? 2 : 1,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _saving ||
                                _uploadingLogo ||
                                _uploadingSignature
                            ? null
                            : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          _saving ? 'Enregistrement…' : 'Enregistrer',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // WIDGETS
  // ═══════════════════════════════════════════════════════════════

  Widget _introCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF4935A8), Color(0xFF7160C8)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.receipt_long_outlined,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Votre identité sur vos documents',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5)),
                  SizedBox(height: 4),
                  Text(
                    'Ces informations apparaîtront sur vos factures, devis et reçus PDF.',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _section(String title, IconData icon) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 0, 10),
        child: Row(
          children: [
            Icon(icon, color: _primary, size: 18),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    color: _ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3)),
          ],
        ),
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

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool required = false,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    TextCapitalization? textCapitalization,
    String? hint,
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
        onChanged: (_) => _onChanged(),
        validator: validator ??
            (required
                ? (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Ce champ est obligatoire.';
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
        ),
      ),
    );
  }

  // ── Logo
  Widget _logoPicker() {
    return Row(
      children: [
        InkWell(
          onTap: _uploadingLogo ? null : () => _uploadImage(logo: true),
          borderRadius: BorderRadius.circular(40),
          child: Stack(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F7FC),
                  shape: BoxShape.circle,
                  border: Border.all(color: _line, width: 1.5),
                  image: (_logoUrl ?? '').isNotEmpty
                      ? DecorationImage(
                          image: NetworkImage(_logoUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: (_logoUrl ?? '').isEmpty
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
                            size: 26, color: _muted))
                    : null,
              ),
              if ((_logoUrl ?? '').isNotEmpty)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: _primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_outlined,
                        size: 11, color: Colors.white),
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
                      fontSize: 13,
                      color: _ink)),
              const SizedBox(height: 3),
              Text(
                (_logoUrl ?? '').isEmpty
                    ? 'PNG ou JPG · affiché en haut des PDF'
                    : 'Touchez pour remplacer',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              if ((_logoUrl ?? '').isNotEmpty)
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
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 26),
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
                            : () => setState(() {
                                  _logoUrl = null;
                                  _dirty = true;
                                }),
                        style: TextButton.styleFrom(
                          foregroundColor: _coral,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 26),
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

  // ── Signature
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
        if ((_signatureUrl ?? '').isNotEmpty)
          Container(
            height: 90,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F7FC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _line),
              image: DecorationImage(
                image: NetworkImage(_signatureUrl!),
                fit: BoxFit.contain,
              ),
            ),
          ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed:
                  _uploadingSignature ? null : () => _uploadImage(logo: false),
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
                (_signatureUrl ?? '').isEmpty ? 'Ajouter' : 'Remplacer',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            if ((_signatureUrl ?? '').isNotEmpty) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: _uploadingSignature
                    ? null
                    : () => setState(() {
                          _signatureUrl = null;
                          _dirty = true;
                        }),
                style: TextButton.styleFrom(
                  foregroundColor: _coral,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Retirer',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  // ── Color
  Widget _colorLabel() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Couleur de marque',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _ink)),
          const SizedBox(height: 3),
          const Text('Utilisée pour les titres et accents des PDF',
              style: TextStyle(fontSize: 11, color: _muted)),
        ],
      );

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
                onTap: () {
                  setState(() {
                    _brandColor = hex;
                    _brandColorCtrl.text = hex;
                    _dirty = true;
                  });
                },
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  width: 42,
                  height: 42,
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
                          size: 18, color: Colors.white)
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
                  fillColor: const Color(0xFFF8F7FC),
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
                    setState(() {
                      _brandColor = s;
                      _dirty = true;
                    });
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
    final name = _name.text.trim().isEmpty
        ? 'Votre entreprise'
        : _name.text.trim();
    final prefix = _invoicePrefix.text.trim().isEmpty
        ? kDefaultInvoicePrefix
        : _invoicePrefix.text.trim().toUpperCase();
    final number = '$prefix-XXXX-0001';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F7FC),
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
              if ((_logoUrl ?? '').isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    _logoUrl!,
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
                  child:
                      Icon(Icons.business_rounded, size: 16, color: color),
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
          margin: const EdgeInsets.only(top: 14),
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
                      'Préremplir avec les infos de la boutique',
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

  Color _colorFromHex(String hex, Color fallback) {
    final h = hex.replaceAll('#', '');
    if (h.length == 6) {
      final v = int.tryParse('FF$h', radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }
}
