import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'gtm_tax_settings.dart';

class GtmTaxSettingsNotifier extends AutoDisposeFamilyAsyncNotifier<GtmTaxSettings, String> {
  @override
  Future<GtmTaxSettings> build(String arg) async => GtmTaxSettings(shopId: arg);

  Future<void> save(GtmTaxSettings settings) async {
    state = AsyncData(settings);
  }
}

final gtmTaxSettingsProvider = AsyncNotifierProvider.autoDispose
    .family<GtmTaxSettingsNotifier, GtmTaxSettings, String>(
  GtmTaxSettingsNotifier.new,
);
