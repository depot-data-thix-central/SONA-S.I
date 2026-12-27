// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings.dart
// SONA S.I — Go to Market · Paramètres documents (models + provider)
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gtm_core.dart';
import 'gtm_invoice_models.dart';

// ═══════════════════════════════════════════════════════════════
// CONSTANTS
// ═══════════════════════════════════════════════════════════════
const kDefaultInvoicePrefix = 'FAC';
const kDefaultQuotePrefix = 'DEV';
const kDefaultReceiptPrefix = 'REC';
const kDefaultBrandColor = '#4935A8';
const kDefaultDueDays = 15;
const kDefaultTaxPercent = 0.0;

// ═══════════════════════════════════════════════════════════════
// MODEL
// ═══════════════════════════════════════════════════════════════
class GtmInvoiceSettings {
  const GtmInvoiceSettings({
    required this.shopId,
    this.businessName = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.taxNumber = '',
    this.website = '',
    this.footer = '',
    this.logoUrl,
    this.signatureUrl,
    this.brandColor = kDefaultBrandColor,
    this.defaultTaxPercent = kDefaultTaxPercent,
    this.defaultDueDays = kDefaultDueDays,
    this.defaultTerms = '',
    this.defaultNotes = '',
    this.invoicePrefix = kDefaultInvoicePrefix,
    this.quotePrefix = kDefaultQuotePrefix,
    this.receiptPrefix = kDefaultReceiptPrefix,
    this.createdAt,
    this.updatedAt,
  });

  final String shopId;
  final String businessName;
  final String address;
  final String phone;
  final String email;
  final String taxNumber;
  final String website;
  final String footer;
  final String? logoUrl;
  final String? signatureUrl;
  final String brandColor;
  final double defaultTaxPercent;
  final int defaultDueDays;
  final String defaultTerms;
  final String defaultNotes;
  final String invoicePrefix;
  final String quotePrefix;
  final String receiptPrefix;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Prêt pour générer un PDF
  bool get isConfigured =>
      businessName.trim().isNotEmpty &&
      (phone.trim().isNotEmpty || email.trim().isNotEmpty);

  bool get hasLogo => (logoUrl ?? '').trim().isNotEmpty;
  bool get hasSignature => (signatureUrl ?? '').trim().isNotEmpty;
  bool get hasDefaults =>
      defaultTaxPercent > 0 ||
      defaultDueDays != kDefaultDueDays ||
      defaultTerms.trim().isNotEmpty;

  /// Préfixe de numérotation selon le type de document
  String prefixFor(GtmDocumentType type) => switch (type) {
        GtmDocumentType.invoice => invoicePrefix,
        GtmDocumentType.quote => quotePrefix,
        GtmDocumentType.receipt => receiptPrefix,
      };

  /// Document vide (nouvelle boutique sans config sauvegardée)
  factory GtmInvoiceSettings.empty(String shopId) =>
      GtmInvoiceSettings(shopId: shopId);

  factory GtmInvoiceSettings.fromJson(Map<String, dynamic> json) {
    return GtmInvoiceSettings(
      shopId: json['shop_id']?.toString() ?? '',
      businessName: json['business_name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      taxNumber: json['tax_number']?.toString() ?? '',
      website: json['website']?.toString() ?? '',
      footer: json['footer']?.toString() ?? '',
      logoUrl: _strOrNull(json['logo_url']),
      signatureUrl: _strOrNull(json['signature_url']),
      brandColor: _safeHex(json['brand_color']),
      defaultTaxPercent: _n(json['default_tax_percent']),
      defaultDueDays: _i(json['default_due_days'], kDefaultDueDays),
      defaultTerms: json['default_terms']?.toString() ?? '',
      defaultNotes: json['default_notes']?.toString() ?? '',
      invoicePrefix: _prefix(json['invoice_prefix'], kDefaultInvoicePrefix),
      quotePrefix: _prefix(json['quote_prefix'], kDefaultQuotePrefix),
      receiptPrefix: _prefix(json['receipt_prefix'], kDefaultReceiptPrefix),
      createdAt: _d(json['created_at']),
      updatedAt: _d(json['updated_at']),
    );
  }

  /// Payload pour upsert (sans `id`, `owner_id`, `updated_at` — gérés côté serveur)
  Map<String, dynamic> toJson() => {
        'shop_id': shopId,
        'business_name': businessName.trim(),
        'address': address.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'tax_number': taxNumber.trim(),
        'website': website.trim(),
        'footer': footer.trim(),
        'logo_url': (logoUrl ?? '').trim(),
        'signature_url': (signatureUrl ?? '').trim(),
        'brand_color': brandColor,
        'default_tax_percent': defaultTaxPercent,
        'default_due_days': defaultDueDays,
        'default_terms': defaultTerms.trim(),
        'default_notes': defaultNotes.trim(),
        'invoice_prefix': invoicePrefix,
        'quote_prefix': quotePrefix,
        'receipt_prefix': receiptPrefix,
      };

  static const Object _sentinel = Object();

  GtmInvoiceSettings copyWith({
    String? businessName,
    String? address,
    String? phone,
    String? email,
    String? taxNumber,
    String? website,
    String? footer,
    Object? logoUrl = _sentinel,
    Object? signatureUrl = _sentinel,
    String? brandColor,
    double? defaultTaxPercent,
    int? defaultDueDays,
    String? defaultTerms,
    String? defaultNotes,
    String? invoicePrefix,
    String? quotePrefix,
    String? receiptPrefix,
  }) {
    return GtmInvoiceSettings(
      shopId: shopId,
      businessName: businessName ?? this.businessName,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      taxNumber: taxNumber ?? this.taxNumber,
      website: website ?? this.website,
      footer: footer ?? this.footer,
      // Pattern sentinel : permet copyWith(logoUrl: null) pour effacer
      logoUrl: identical(logoUrl, _sentinel)
          ? this.logoUrl
          : _strOrNull(logoUrl),
      signatureUrl: identical(signatureUrl, _sentinel)
          ? this.signatureUrl
          : _strOrNull(signatureUrl),
      brandColor: brandColor ?? this.brandColor,
      defaultTaxPercent: defaultTaxPercent ?? this.defaultTaxPercent,
      defaultDueDays: defaultDueDays ?? this.defaultDueDays,
      defaultTerms: defaultTerms ?? this.defaultTerms,
      defaultNotes: defaultNotes ?? this.defaultNotes,
      invoicePrefix: invoicePrefix ?? this.invoicePrefix,
      quotePrefix: quotePrefix ?? this.quotePrefix,
      receiptPrefix: receiptPrefix ?? this.receiptPrefix,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// Vrai si le contenu diffère (pour dirty tracking dans le formulaire)
  bool hasSameContent(GtmInvoiceSettings other) {
    final a = toJson();
    final b = other.toJson();
    if (a.keys.length != b.keys.length) return false;
    for (final k in a.keys) {
      if ('${a[k]}' != '${b[k]}') return false;
    }
    return true;
  }

  /// Validation des champs (retourne message d'erreur ou null)
  String? validate() {
    if (businessName.trim().isEmpty) {
      return 'Le nom de l\'entreprise est obligatoire.';
    }
    if (email.trim().isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      return 'Adresse email invalide.';
    }
    if (website.trim().isNotEmpty &&
        !RegExp(r'^https?://').hasMatch(website.trim())) {
      return 'Le site web doit commencer par http:// ou https://.';
    }
    if (defaultTaxPercent < 0 || defaultTaxPercent > 100) {
      return 'Taxe par défaut : 0 à 100 %.';
    }
    if (defaultDueDays < 0 || defaultDueDays > 365) {
      return 'Délai de paiement : 0 à 365 jours.';
    }
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(brandColor)) {
      return 'Couleur de marque invalide (format #RRGGBB).';
    }
    for (final p in [invoicePrefix, quotePrefix, receiptPrefix]) {
      if (p.isEmpty) return 'Préfixe de numérotation obligatoire.';
      if (p.length > 6) return 'Préfixe : 6 caractères maximum.';
      if (!RegExp(r'^[A-Z0-9]+$').hasMatch(p)) {
        return 'Préfixe : majuscules et chiffres uniquement.';
      }
    }
    return null;
  }
}

// ═══════════════════════════════════════════════════════════════
// HELPERS
// ═══════════════════════════════════════════════════════════════
double _n(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v, [int fb = 0]) => v is int ? v : int.tryParse('$v') ?? fb;
DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse('$v');

String? _strOrNull(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

String _prefix(dynamic v, String fallback) {
  final s = (v ?? '').toString().trim().toUpperCase();
  if (s.isEmpty || s.length > 6) return fallback;
  if (!RegExp(r'^[A-Z0-9]+$').hasMatch(s)) return fallback;
  return s;
}

String _safeHex(dynamic v) {
  final s = (v ?? '').toString().trim();
  if (RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(s)) return s.toUpperCase();
  return kDefaultBrandColor;
}

// ═══════════════════════════════════════════════════════════════
// PROVIDER
// ═══════════════════════════════════════════════════════════════
final gtmInvoiceSettingsProvider =
    AsyncNotifierProviderFamily<GtmInvoiceSettingsController,
        GtmInvoiceSettings, String>(
  GtmInvoiceSettingsController.new,
);

class GtmInvoiceSettingsController
    extends FamilyAsyncNotifier<GtmInvoiceSettings, String> {
  bool _saving = false;
  bool get isSaving => _saving;

  @override
  Future<GtmInvoiceSettings> build(String shopId) async {
    try {
      final result = await gtmDb
          .from('gtm_document_settings')
          .select()
          .eq('shop_id', shopId)
          .maybeSingle();

      if (result == null) {
        return GtmInvoiceSettings.empty(shopId);
      }

      return GtmInvoiceSettings.fromJson(Map<String, dynamic>.from(result));
    } catch (_) {
      // Table manquante ou erreur réseau → fallback propre (formulaire vide)
      return GtmInvoiceSettings.empty(shopId);
    }
  }

  /// Enregistre les paramètres et retourne le row serveur.
  ///
  /// ✅ N'entre PAS en AsyncLoading → le formulaire reste affiché pendant le save.
  /// ✅ Retourne la réponse serveur (avec `updated_at`).
  /// ✅ En cas d'erreur, laisse le `state` précédent intact.
  Future<GtmInvoiceSettings> save(GtmInvoiceSettings settings) async {
    if (_saving) {
      throw StateError('Un enregistrement est déjà en cours.');
    }

    // Force le shopId du provider (évite les incohérences)
    final safe = settings.shopId == arg
        ? settings
        : settings.copyWithShopId(arg);

    // Validation
    final err = safe.validate();
    if (err != null) throw ArgumentError(err);

    final user = gtmDb.auth.currentUser;
    if (user == null) {
      throw StateError('Vous devez être connecté.');
    }

    _saving = true;

    try {
      final payload = safe.toJson()
        ..['owner_id'] = user.id
        ..['updated_at'] = DateTime.now().toUtc().toIso8601String();

      final row = await gtmDb
          .from('gtm_document_settings')
          .upsert(payload, onConflict: 'shop_id')
          .select()
          .single();

      final updated = GtmInvoiceSettings.fromJson(
        Map<String, dynamic>.from(row),
      );

      state = AsyncData(updated);
      return updated;
    } finally {
      _saving = false;
    }
  }

  Future<void> reload() async {
    ref.invalidateSelf();
    await future;
  }

  void setError(Object error, StackTrace stack) {
    state = AsyncError(error, stack);
  }
}

// ═══════════════════════════════════════════════════════════════
// EXTENSION : shopId override dans copyWith
// ═══════════════════════════════════════════════════════════════
extension _SettingsShopOverride on GtmInvoiceSettings {
  GtmInvoiceSettings copyWithShopId(String shopId) => GtmInvoiceSettings(
        shopId: shopId,
        businessName: businessName,
        address: address,
        phone: phone,
        email: email,
        taxNumber: taxNumber,
        website: website,
        footer: footer,
        logoUrl: logoUrl,
        signatureUrl: signatureUrl,
        brandColor: brandColor,
        defaultTaxPercent: defaultTaxPercent,
        defaultDueDays: defaultDueDays,
        defaultTerms: defaultTerms,
        defaultNotes: defaultNotes,
        invoicePrefix: invoicePrefix,
        quotePrefix: quotePrefix,
        receiptPrefix: receiptPrefix,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}
