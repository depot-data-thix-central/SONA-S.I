// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings.dart
// NYIKA IA — Go to Market · Paramètres documents (models + provider)
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../gtm_core.dart';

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

  // ── Getters utiles ────────────────────────────────────────────
  bool get isConfigured =>
      businessName.trim().isNotEmpty &&
      (phone.trim().isNotEmpty || email.trim().isNotEmpty);

  bool get hasLogo => (logoUrl ?? '').trim().isNotEmpty;

  // ── Factory ───────────────────────────────────────────────────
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
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'shop_id': shopId,
      'business_name': businessName.trim(),
      'address': address.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'tax_number': taxNumber.trim(),
      'website': website.trim(),
      'footer': footer.trim(),
      'logo_url': (logoUrl ?? '').trim(),
    };
  }

  // ── copyWith avec sentinel (permet d'effacer logoUrl) ────────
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
      logoUrl: identical(logoUrl, _sentinel)
          ? this.logoUrl
          : _strOrNull(logoUrl),
    );
  }

  // ── Validation ────────────────────────────────────────────────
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
    return null;
  }
}

// ── Helpers ─────────────────────────────────────────────────────
String? _strOrNull(dynamic v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

// ── Provider ────────────────────────────────────────────────────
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

      return GtmInvoiceSettings.fromJson(
        Map<String, dynamic>.from(result),
      );
    } catch (_) {
      // Table manquante / erreur réseau → formulaire vide propre
      return GtmInvoiceSettings.empty(shopId);
    }
  }

  /// ✅ N'entre PAS en AsyncLoading → le formulaire ne clignote pas
  /// ✅ Retourne le row serveur (updated_at, created_at préservés)
  /// ✅ En cas d'erreur, le state précédent est conservé
  Future<GtmInvoiceSettings> save(GtmInvoiceSettings settings) async {
    if (_saving) {
      throw StateError('Un enregistrement est déjà en cours.');
    }

    final err = settings.validate();
    if (err != null) throw ArgumentError(err);

    final user = gtmDb.auth.currentUser;
    if (user == null) {
      throw StateError('Vous devez être connecté.');
    }

    _saving = true;

    try {
      final payload = settings.toJson()
        ..['shop_id'] = arg // force le shopId du provider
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
}
