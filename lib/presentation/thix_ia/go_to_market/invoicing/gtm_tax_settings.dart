class GtmExtraTax {
  final String name;
  final double rate;
  const GtmExtraTax({required this.name, required this.rate});
}

class GtmTaxPreset {
  final String code;
  final String label;
  final double defaultRate;
  final String taxNumberHint;
  const GtmTaxPreset({
    required this.code,
    required this.label,
    required this.defaultRate,
    required this.taxNumberHint,
  });
}

const List<GtmTaxPreset> kGtmTaxPresets = [
  GtmTaxPreset(code: 'CD', label: 'RDC (TVA)', defaultRate: 16.0, taxNumberHint: 'NIF / Id. Nat.'),
  GtmTaxPreset(code: 'TZ', label: 'Tanzanie (VAT)', defaultRate: 18.0, taxNumberHint: 'TIN'),
  GtmTaxPreset(code: 'FR', label: 'France (TVA)', defaultRate: 20.0, taxNumberHint: 'SIRET / TVA'),
  GtmTaxPreset(code: 'NONE', label: 'Exonéré / Autre', defaultRate: 0.0, taxNumberHint: 'Réf. fiscale'),
];

GtmTaxPreset gtmTaxPresetFor(String? code) {
  final normalized = (code ?? '').toUpperCase();
  return kGtmTaxPresets.firstWhere(
    (p) => p.code == normalized,
    orElse: () => kGtmTaxPresets.last,
  );
}

class GtmTaxSettings {
  final String shopId;
  final String countryCode;
  final double defaultRate;
  final String taxNumber;
  final bool taxIncluded;
  final List<GtmExtraTax> extras;

  const GtmTaxSettings({
    required this.shopId,
    this.countryCode = 'CD',
    this.defaultRate = 16.0,
    this.taxNumber = '',
    this.taxIncluded = false,
    this.extras = const [],
  });

  GtmTaxSettings copyWith({
    String? countryCode,
    double? defaultRate,
    String? taxNumber,
    bool? taxIncluded,
    List<GtmExtraTax>? extras,
  }) =>
      GtmTaxSettings(
        shopId: shopId,
        countryCode: countryCode ?? this.countryCode,
        defaultRate: defaultRate ?? this.defaultRate,
        taxNumber: taxNumber ?? this.taxNumber,
        taxIncluded: taxIncluded ?? this.taxIncluded,
        extras: extras ?? this.extras,
      );
}
