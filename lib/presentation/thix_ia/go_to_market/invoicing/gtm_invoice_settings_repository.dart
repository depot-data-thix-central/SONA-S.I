// lib/presentation/thix_ia/go_to_market/gtm_invoice_settings_repository.dart
// SONA S.I — Go to Market · Repository des paramètres documents
import 'package:supabase_flutter/supabase_flutter.dart';

import 'gtm_invoice_settings_provider.dart';

class GtmInvoiceSettingsRepository {
  GtmInvoiceSettingsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String table = 'gtm_document_settings';

  // ── LECTURE ───────────────────────────────────────────────────

  Future<GtmInvoiceSettings> getSettings(String shopId) async {
    final id = _safeId(shopId);

    try {
      final result = await _client
          .from(table)
          .select()
          .eq('shop_id', id)
          .maybeSingle();

      if (result == null) return GtmInvoiceSettings.empty(id);

      return GtmInvoiceSettings.fromJson(
        Map<String, dynamic>.from(result),
      );
    } on PostgrestException catch (e) {
      // Table manquante → fallback vide plutôt que crash
      if (e.code == '42P01') return GtmInvoiceSettings.empty(id);
      throw _asAppException(e);
    }
  }

  // ── ÉCRITURE ──────────────────────────────────────────────────

  Future<GtmInvoiceSettings> saveSettings(GtmInvoiceSettings settings) async {
    final id = _safeId(settings.shopId);

    // Validation du model (businessName, email, URL)
    final err = settings.validate();
    if (err != null) throw ArgumentError(err);

    final user = _client.auth.currentUser;
    if (user == null) throw StateError('Vous devez être connecté.');

    final payload = settings.toJson()
      ..['shop_id'] = id
      ..['owner_id'] = user.id
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();

    try {
      final row = await _client
          .from(table)
          .upsert(payload, onConflict: 'shop_id')
          .select()
          .single();

      return GtmInvoiceSettings.fromJson(
        Map<String, dynamic>.from(row),
      );
    } on PostgrestException catch (e) {
      throw _asAppException(e);
    }
  }

  Future<void> deleteSettings(String shopId) async {
    final id = _safeId(shopId);

    try {
      await _client.from(table).delete().eq('shop_id', id);
    } on PostgrestException catch (e) {
      throw _asAppException(e);
    }
  }

  // ── HELPERS ───────────────────────────────────────────────────

  /// Utile seulement si tu veux tester sans charger tout l'objet.
  /// Sinon `getSettings().isConfigured` suffit.
  Future<bool> exists(String shopId) async {
    final id = shopId.trim();
    if (id.isEmpty) return false;

    try {
      final result = await _client
          .from(table)
          .select('shop_id')
          .eq('shop_id', id)
          .limit(1)
          .maybeSingle();
      return result != null;
    } catch (_) {
      return false;
    }
  }

  String _safeId(String shopId) {
    final id = shopId.trim();
    if (id.isEmpty) throw ArgumentError('shopId ne peut pas être vide.');
    return id;
  }

  Exception _asAppException(PostgrestException e) {
    return switch (e.code) {
      '23505' => Exception('Paramètres déjà existants pour cette boutique.'),
      '23503' => Exception('Boutique introuvable.'),
      '42501' => Exception('Accès refusé. Vérifiez vos permissions.'),
      '42P01' => Exception('Table gtm_document_settings manquante.'),
      _ => Exception(e.message),
    };
  }
}
