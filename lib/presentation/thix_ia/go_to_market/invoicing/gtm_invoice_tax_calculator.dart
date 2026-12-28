// lib/presentation/thix_ia/go_to_market/invoicing/gtm_invoice_tax_calculator.dart
// SONA S.I — Calculs fiscaux déterministes (HT/TTC, multi-taxes, arrondis).
// Ne dépend ni de Supabase ni de Riverpod — pure Dart.

// ═══════════════════════════════════════════════════════════════
// HELPERS · privés de niveau bibliothèque (accessibles sans
// qualification depuis GtmTaxComponent ET GtmInvoiceTaxCalculator)
// ═══════════════════════════════════════════════════════════════

/// Arrondi monétaire commercial (half-up) : 0.005 → 0.01.
double _round2(double v) {
  if (!v.isFinite) return 0;
  return (v * 100).roundToDouble() / 100;
}

double _round4(double v) {
  if (!v.isFinite) return 0;
  return (v * 10000).roundToDouble() / 10000;
}

double _nonNegative(double v) => (v.isFinite && v > 0) ? v : 0;

double _percentage(double v) => v.isFinite ? v.clamp(0, 100).toDouble() : 0;

double _toDouble(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? 0;
}

String _defaultTaxName() => 'Taxe';

// ═══════════════════════════════════════════════════════════════
// TAXE SECONDAIRE (multi-taxes par ligne)
// ═══════════════════════════════════════════════════════════════
class GtmTaxComponent {
  const GtmTaxComponent({required this.name, required this.rate});
  final String name;
  final double rate;

  Map<String, dynamic> toJson() => {'name': name, 'rate': rate};
  factory GtmTaxComponent.fromJson(Map<String, dynamic> j) => GtmTaxComponent(
        name: j['name']?.toString() ?? '',
        rate: _nonNegative(_toDouble(j['rate'])),
      );
}

// ═══════════════════════════════════════════════════════════════
// RÉSULTAT D'UNE LIGNE
// ═══════════════════════════════════════════════════════════════
class GtmTaxLineCalculation {
  const GtmTaxLineCalculation({
    required this.unitPrice,
    required this.quantity,
    required this.discountPercent,
    required this.grossAmount,
    required this.discountAmount,
    required this.taxableAmount,
    required this.taxAmount,
    required this.totalAmount,
    required this.effectiveTaxRate,
    required this.pricesIncludeTax,
    required this.components,
  });

  final double unitPrice;
  final double quantity;
  final double discountPercent;
  final bool pricesIncludeTax;

  final double grossAmount;
  final double discountAmount;
  final double taxableAmount;
  final double taxAmount;
  final double totalAmount;

  final double effectiveTaxRate;

  final List<({String name, double rate, double amount})> components;

  Map<String, dynamic> toJson() => {
        'unit_price': unitPrice,
        'quantity': quantity,
        'discount_percent': discountPercent,
        'prices_include_tax': pricesIncludeTax,
        'gross_amount': grossAmount,
        'discount_amount': discountAmount,
        'taxable_amount': taxableAmount,
        'tax_amount': taxAmount,
        'total_amount': totalAmount,
        'effective_tax_rate': effectiveTaxRate,
      };
}

// ═══════════════════════════════════════════════════════════════
// RÉSULTAT TOTAL
// ═══════════════════════════════════════════════════════════════
class GtmTaxCalculation {
  const GtmTaxCalculation({
    required this.subtotal,
    required this.discountTotal,
    required this.taxableTotal,
    required this.taxTotal,
    required this.grandTotal,
    required this.effectiveTaxRate,
    required this.componentsTotal,
    required this.lineCount,
  });

  final double subtotal;
  final double discountTotal;
  final double taxableTotal;
  final double taxTotal;
  final double grandTotal;
  final double effectiveTaxRate;
  final List<({String name, double rate, double amount})> componentsTotal;
  final int lineCount;

  Map<String, dynamic> toJson() => {
        'subtotal': subtotal,
        'discount_total': discountTotal,
        'taxable_total': taxableTotal,
        'tax_total': taxTotal,
        'grand_total': grandTotal,
        'effective_tax_rate': effectiveTaxRate,
        'line_count': lineCount,
      };
}

// ═══════════════════════════════════════════════════════════════
// CALCULATEUR
// ═══════════════════════════════════════════════════════════════
class GtmInvoiceTaxCalculator {
  const GtmInvoiceTaxCalculator._();

  /// ═══════════════════════════════════════════════════════════
  /// CALCUL D'UNE LIGNE
  /// ═══════════════════════════════════════════════════════════
  /// [unitPrice] : HT ou TTC selon [pricesIncludeTax].
  /// Ordre : brut → remise ligne → après remise → base taxable →
  /// ventilation des taxes → total. Chaque montant arrondi à 2 déc.
  static GtmTaxLineCalculation calculateLine({
    required double unitPrice,
    required double quantity,
    double discountPercent = 0,
    double taxRate = 0,
    List<GtmTaxComponent> extraTaxes = const [],
    bool pricesIncludeTax = false,
  }) {
    final price = _nonNegative(unitPrice);
    final qty = _nonNegative(quantity);
    final discount = _percentage(discountPercent);
    final mainRate = _percentage(taxRate);
    final extras = extraTaxes
        .where((e) => e.rate > 0 && e.name.trim().isNotEmpty)
        .toList();

    final totalRate = mainRate +
        extras.fold<double>(0, (s, e) => s + _percentage(e.rate));

    // 1 : montant brut
    final gross = price * qty;

    // 2 : remise ligne
    final discountAmount = _round2(gross * discount / 100);

    // 3 : après remise
    final afterDiscount =
        (gross - discountAmount).clamp(0, double.infinity).toDouble();

    // 4 : base taxable
    double taxable;
    double total;
    if (pricesIncludeTax && totalRate > 0) {
      taxable = afterDiscount / (1 + totalRate / 100);
      total = afterDiscount;
    } else {
      taxable = afterDiscount;
      total = afterDiscount;
    }

    // 5 : ventilation des taxes
    final components = <({String name, double rate, double amount})>[];
    double taxTotal = 0;

    if (mainRate > 0) {
      final amt = _round2(taxable * mainRate / 100);
      components.add((name: _defaultTaxName(), rate: mainRate, amount: amt));
      taxTotal += amt;
    }
    for (final e in extras) {
      final rate = _percentage(e.rate);
      final amt = _round2(taxable * rate / 100);
      components.add((name: e.name, rate: rate, amount: amt));
      taxTotal += amt;
    }

    // 6 : total
    final totalFinal = pricesIncludeTax
        ? _round2(total)
        : _round2(taxable + taxTotal);

    final effectiveRate =
        taxable > 0 ? _round4(taxTotal / taxable * 100) : 0.0;

    return GtmTaxLineCalculation(
      unitPrice: price,
      quantity: qty,
      discountPercent: discount,
      pricesIncludeTax: pricesIncludeTax,
      grossAmount: _round2(gross),
      discountAmount: discountAmount,
      taxableAmount: _round2(taxable),
      taxAmount: _round2(taxTotal),
      totalAmount: totalFinal,
      effectiveTaxRate: effectiveRate,
      components: components,
    );
  }

  /// ═══════════════════════════════════════════════════════════
  /// CALCUL TOTAL (agrégation de lignes + remise globale)
  /// ═══════════════════════════════════════════════════════════
  static GtmTaxCalculation calculateTotal(
    List<GtmTaxLineCalculation> lines, {
    double invoiceDiscount = 0,
  }) {
    final grossSum = lines.fold<double>(0, (s, l) => s + l.grossAmount);
    final lineDiscountSum =
        lines.fold<double>(0, (s, l) => s + l.discountAmount);
    final taxableSum = lines.fold<double>(0, (s, l) => s + l.taxableAmount);
    final taxSum = lines.fold<double>(0, (s, l) => s + l.taxAmount);
    final totalSum = lines.fold<double>(0, (s, l) => s + l.totalAmount);

    // Remise globale clampée au total TTC, répartie proportionnellement.
    final applied =
        _nonNegative(invoiceDiscount).clamp(0, totalSum).toDouble();
    final factor = totalSum > 0 ? (totalSum - applied) / totalSum : 0.0;

    final taxableTotal = _round2(taxableSum * factor);
    final taxTotal = _round2(taxSum * factor);
    final grandTotal = _round2(totalSum - applied);

    // Ventilation agrégée par nom de taxe (mise à l'échelle proportionnelle).
    final agg = <String, ({String name, double rate, double amount})>{};
    for (final l in lines) {
      for (final c in l.components) {
        final scaled = _round2(c.amount * factor);
        final prev = agg[c.name];
        agg[c.name] = (
          name: c.name,
          rate: c.rate,
          amount: _round2((prev?.amount ?? 0) + scaled),
        );
      }
    }

    final effective =
        taxableTotal > 0 ? _round4(taxTotal / taxableTotal * 100) : 0.0;

    return GtmTaxCalculation(
      subtotal: _round2(grossSum),
      discountTotal: _round2(lineDiscountSum + applied),
      taxableTotal: taxableTotal,
      taxTotal: taxTotal,
      grandTotal: grandTotal,
      effectiveTaxRate: effective,
      componentsTotal: agg.values.toList(),
      lineCount: lines.length,
    );
  }

  /// Remise globale exprimée en pourcentage du total TTC.
  static GtmTaxCalculation calculateTotalWithPercentDiscount(
    List<GtmTaxLineCalculation> lines, {
    double invoiceDiscountPercent = 0,
  }) {
    final totalSum = lines.fold<double>(0, (s, l) => s + l.totalAmount);
    final pct = _percentage(invoiceDiscountPercent);
    return calculateTotal(
      lines,
      invoiceDiscount: _round2(totalSum * pct / 100),
    );
  }
}
