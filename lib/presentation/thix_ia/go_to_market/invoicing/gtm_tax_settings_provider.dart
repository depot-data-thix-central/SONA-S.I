//lib/presentation/thix_ia/go_to_market/invoicing/gtm_tax_settings_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'gtm_tax_settings.dart';

class GtmTaxSettingsNotifier
    extends AutoDisposeFamilyAsyncNotifier<GtmTaxSettings, String> {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Future<GtmTaxSettings> build(String arg) async {
    try {
      final row = await _db
          .from('gtm_tax_settings')
          .select()
          .eq('shop_id', arg)
          .maybeSingle();
      if (row == null) return _unconfigured(arg);
      return _fromJson(Map<String, dynamic>.from(row), arg);
    } on PostgrestException catch (e) {
      if (e.code == '42P01') return _unconfigured(arg);
      rethrow;
    }
  }

  /// ✅ Aucune configuration enregistrée : taxes OFF, preset RDC prêt à activer.
  GtmTaxSettings _unconfigured(String shopId) => GtmTaxSettings(
        shopId: shopId,
        enabled: false,
        countryCode: 'CD',
        taxName: 'TVA',
        taxRate: 16,
      );

  Future<void> save(GtmTaxSettings settings) async {
    final payload = _toJson(settings);
    final row = await _db
        .from('gtm_tax_settings')
        .upsert(payload, onConflict: 'shop_id')
        .select()
        .single();
    state = AsyncData(_fromJson(Map<String, dynamic>.from(row), settings.shopId));
  }

  GtmTaxSettings _fromJson(Map<String, dynamic> j, String shopId) {
    final extrasRaw = j['extra_taxes'];
    final extras = <GtmExtraTax>[];
    if (extrasRaw is List) {
      for (final e in extrasRaw) {
        if (e is Map) {
          extras.add(GtmExtraTax(
            name: e['name']?.toString() ?? '',
            rate: (e['rate'] as num?)?.toDouble() ?? 0,
          ));
        }
      }
    }
    return GtmTaxSettings(
      shopId: shopId,
      enabled: j['enabled'] == true,
      countryCode: j['country_code']?.toString() ?? 'CD',
      taxName: j['tax_name']?.toString() ?? 'TVA',
      taxRate: (j['tax_rate'] as num?)?.toDouble() ?? 16,
      taxNumber: j['tax_number']?.toString() ?? '',
      pricesIncludeTax: j['prices_include_tax'] == true,
      exemptionReason: j['exemption_reason']?.toString() ?? '',
      extraTaxes: extras,
    );
  }

  Map<String, dynamic> _toJson(GtmTaxSettings s) => {
        'shop_id': s.shopId,
        'enabled': s.enabled,
        'country_code': s.countryCode,
        'tax_name': s.taxName,
        'tax_rate': s.taxRate,
        'tax_number': s.taxNumber,
        'prices_include_tax': s.pricesIncludeTax,
        'exemption_reason': s.exemptionReason,
        'extra_taxes': [
          for (final e in s.extraTaxes) {'name': e.name, 'rate': e.rate}
        ],
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

final gtmTaxSettingsProvider = AsyncNotifierProvider.autoDispose
    .family<GtmTaxSettingsNotifier, GtmTaxSettings, String>(
  GtmTaxSettingsNotifier.new,
);
