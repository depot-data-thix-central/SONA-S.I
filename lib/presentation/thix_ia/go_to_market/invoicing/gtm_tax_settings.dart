class GtmExtraTax {
  final String name;
  final double rate;
  const GtmExtraTax({required this.name, required this.rate});
}

class GtmTaxPreset {
  final String code;
  final String label;
  final String defaultTaxName;
  final double defaultRate;
  final String taxNumberHint;
  const GtmTaxPreset({
    required this.code,
    required this.label,
    required this.defaultTaxName,
    required this.defaultRate,
    required this.taxNumberHint,
  });
}

const List<GtmTaxPreset> kGtmTaxPresets = [
  GtmTaxPreset(
    code: 'CD',
    label: 'RDC (TVA)',
    defaultTaxName: 'TVA',
    defaultRate: 16.0,
    taxNumberHint: 'NIF / Id. Nat.',
  ),
  GtmTaxPreset(
    code: 'TZ',
    label: 'Tanzanie (VAT)',
    defaultTaxName: 'VAT',
    defaultRate: 18.0,
    taxNumberHint: 'TIN',
  ),
  GtmTaxPreset(
    code: 'FR',
    label: 'France (TVA)',
    defaultTaxName: 'TVA',
    defaultRate: 20.0,
    taxNumberHint: 'SIRET / TVA',
  ),
  GtmTaxPreset(
    code: 'NONE',
    label: 'Exonéré / Autre',
    defaultTaxName: 'Taxe',
    defaultRate: 0.0,
    taxNumberHint: 'Réf. fiscale',
  ),
];

GtmTaxPreset gtmTaxPresetFor(String? code) {
  final normalized = (code ?? '').toUpperCase();
  return kGtmTaxPresets.firstWhere(
    (p) => p.code == normalized,
    orElse: () => kGtmTaxPresets.last,
  );
}

class GtmTaxLineDetail {
  final String label;
  final double rate;
  final double amount;
  const GtmTaxLineDetail({
    required this.label,
    required this.rate,
    required this.amount,
  });
}

class GtmTaxSettings {
  final String shopId;
  final String countryCode;
  final String taxName;
  final double defaultRate;
  final String taxNumber;
  final bool taxIncluded;
  final List<GtmExtraTax> extras;

  const GtmTaxSettings({
    required this.shopId,
    this.countryCode = 'CD',
    this.taxName = 'TVA',
    this.defaultRate = 16.0,
    this.taxNumber = '',
    this.taxIncluded = false,
    this.extras = const [],
  });

  bool get pricesIncludeTax => taxIncluded;

  (double, double, double) computeBreakdown(double amount) {
    final totalRate = (defaultRate +
            extras.fold<double>(0, (sum, e) => sum + e.rate)) /
        100.0;
    if (taxIncluded) {
      final ht = totalRate > 0 ? amount / (1.0 + totalRate) : amount;
      final tax = amount - ht;
      return (ht, tax, amount);
    }
    final ht = amount;
    final tax = ht * totalRate;
    return (ht, tax, ht + tax);
  }

  List<GtmTaxLineDetail> computeDetailedTaxes(double amount) {
    final details = <GtmTaxLineDetail>[
      GtmTaxLineDetail(
        label: taxName,
        rate: defaultRate,
        amount: amount * (defaultRate / 100.0),
      ),
    ];
    for (final e in extras) {
      details.add(GtmTaxLineDetail(
        label: e.name,
        rate: e.rate,
        amount: amount * (e.rate / 100.0),
      ));
    }
    return details;
  }

  GtmTaxSettings copyWith({
    String? countryCode,
    String? taxName,
    double? defaultRate,
    String? taxNumber,
    bool? taxIncluded,
    List<GtmExtraTax>? extras,
  }) =>
      GtmTaxSettings(
        shopId: shopId,
        countryCode: countryCode ?? this.countryCode,
        taxName: taxName ?? this.taxName,
        defaultRate: defaultRate ?? this.defaultRate,
        taxNumber: taxNumber ?? this.taxNumber,
        taxIncluded: taxIncluded ?? this.taxIncluded,
        extras: extras ?? this.extras,
      );
}
