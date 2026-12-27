// lib/presentation/go_to_market/invoicing/gtm_invoice_tax_calculator.dart
// SONA S.I — Calculs fiscaux déterministes (HT/TTC, multi-taxes, arrondis)
// Ne dépend ni de Supabase ni de Riverpod — pure Dart.
import 'dart:math' as math;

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

  /// Inputs préservés → permet de reconstruire / ré-afficher
  final double unitPrice;
  final double quantity;
  final double discountPercent;
  final bool pricesIncludeTax;

  /// Montants arrondis à 2 décimales (montants monétaires)
  final double grossAmount;
  final double discountAmount;
  final double taxableAmount;
  final double taxAmount;
  final double totalAmount;

  /// Taux effectif (arrondi 4 décimales pour l'affichage)
  final double effectiveTaxRate;

  /// Ventilation par taxe (pour affichage détaillé)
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

  /// Somme brute (avant toute remise) — HT ou TTC selon mode de chaque ligne
  final double subtotal;

  /// Total des remises (lignes + remise globale)
  final double discountTotal;

  /// Base taxable totale (HT après remises)
  final double taxableTotal;

  /// Montant total des taxes
  final double taxTotal;

  /// Total TTC final
  final double grandTotal;

  /// Taux effectif global (taxTotal / taxableTotal * 100)
  final double effectiveTaxRate;

  /// Ventilation agrégée par nom de taxe
  final List<({String name, double rate, double amount})> componentsTotal;

  /// Nombre de lignes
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

  /// Arrondi monétaire standard (half-even ou half-up).
  ///
  /// On utilise half-up (commercial) : 0.005 → 0.01.
  /// C'est la convention la plus courante en facturation.
  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  /// ═══════════════════════════════════════════════════════════
  /// CALCUL D'UNE LIGNE
  /// ═══════════════════════════════════════════════════════════
  ///
  /// [unitPrice] : prix unitaire (HT ou TTC selon `pricesIncludeTax`)
  /// [quantity] : quantité (peut être 0 → ligne à 0)
  /// [discountPercent] : remise 0-100 appliquée avant taxe
  /// [taxRate] : taux principal 0-100 (ex : TVA 16%)
  /// [extraTaxes] : taxes secondaires (Contribution 2%, etc.)
  /// [pricesIncludeTax] : true = prix saisi TTC ; false = HT
  ///
  /// Ordre des opérations :
  /// 1. gross = unitPrice × quantity
  /// 2. discount = gross × discountPercent%
  /// 3. afterDiscount = gross − discount
  /// 4. Si TTC : taxable = afterDiscount / (1 + totalRate/100)
  ///    Sinon    : taxable = afterDiscount
  /// 5. tax = taxable × totalRate / 100 (ventilé par composant)
  /// 6. total = taxable + tax  (ou = afterDiscount si TTC)
  ///
  /// Arrondi : CHAQUE montant est arrondi à 2 décimales
  /// (conforme aux pratiques comptables).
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

    // Total taux
    final totalRate = mainRate +
        extras.fold<double>(0, (s, e) => s + _percentage(e.rate));

    // ── Étape 1 : montant brut
    final gross = price * qty;

    // ── Étape 2 : remise ligne
    final discountAmount = _round2(gross * discount / 100);

    // ── Étape 3 : montant après remise
    final afterDiscount =
        (gross - discountAmount).clamp(0, double.infinity).toDouble();

    // ── Étape 4 : base taxable
    double taxable;
    double total;

    if (pricesIncludeTax && totalRate > 0) {
      // Extraction HT depuis TTC
      taxable = afterDiscount / (1 + totalRate / 100);
      total = afterDiscount;
    } else {
      taxable = afterDiscount;
      total = afterDiscount; // sera complété par les taxes
    }

    // ── Étape 5 : ventilation des taxes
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

    // ── Étape 6 : total
    final totalFinal = pricesIncludeTax
        ? _round2(total)
        : _round2(taxable + taxTotal);

    // ── Taux effectif (pour vérif)
    final effectiveRate = taxable > 0
        ? _round4(taxTotal / taxable * 100)
        : 0.0;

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
  /// CALCUL TOTAL (agrégation de lignes)
  /// ═══════════════════════════════════════════════════════════
  ///
  /// [invoiceDiscount] : remise globale en MONTANT (pas en %)
  ///   Répartie proportionnellement sur la base taxable et la taxe.
  ///   Ne peut pas dépasser `grandTotal`.
  ///
  /// Retourne un `GtmTaxCalculation` avec :
  /// - `subtotal` : somme des gross
  /// - `discountTotal` : somme des remises lignes + remise globale
  /// - `taxableTotal` : base taxable totale (après toutes remises)
  /// - `taxTotal` : total des taxes (après remise globale)
  /// - `grandTotal` : total final TTC
  /// - `componentsTotal` : ventilation agrégée par nom de taxe
  static GtmTaxCalculation calculateTotal(
    List<GtmTaxLineCalculation> lines, {
    double invoiceDiscount = 0,
  }) {
    double subtotal = 0;
    double discountTotal = 0;
    double taxableTotal = 0;
    double taxTotal = 0;
    double grandTotal = 0;

    // Agrégation des composants par nom (pour ventilation globale)
    final componentMap = <String, ({double rate, double amount})>{};

    for (final line in lines) {
      subtotal += line.grossAmount;
      discountTotal += line.discountAmount;
      taxableTotal += line.taxableAmount;
      taxTotal += line.taxAmount;
      grandTotal += line.totalAmount;

      for (final c in line.components) {
        final prev = componentMap[c.name];
        componentMap[c.name] = (
          rate: c.rate,
          amount: (prev?.amount ?? 0) + c.amount,
        );
      }
    }

    // ── Remise globale (montant)
    final extraDiscount = _round2(
      _nonNegative(invoiceDiscount).clamp(0, grandTotal).toDouble(),
    );

    if (extraDiscount > 0 && grandTotal > 0) {
      final ratio = extraDiscount / grandTotal;

      // On réduit proportionnellement base taxable ET taxes
      final taxableReduction = taxableTotal * ratio;
      final taxReduction = taxTotal * ratio;

      // Arrondi sur les réductions (dernier ajustement)
      final newTaxable = _round2(taxableTotal - taxableReduction);
      final newTax = _round2(taxTotal - taxReduction);

      // Corriger l'écart d'arrondi sur les composants de taxe
      final delta = taxTotal - taxReduction - newTax;
      if (componentMap.isNotEmpty && delta.abs() > 0.0001) {
        // Applique le delta au premier composant
        final firstKey = componentMap.keys.first;
        final first = componentMap[firstKey]!;
        componentMap[firstKey] = (
          rate: first.rate,
          amount: _round2(first.amount * (1 - ratio) + delta),
        );
      }

      taxableTotal = newTaxable;
      taxTotal = newTax;
      discountTotal = _round2(discountTotal + extraDiscount);
      grandTotal = _round2(grandTotal - extraDiscount);
    }

    // ── Ventilation finale (arrondie)
    final componentsTotal = componentMap.entries
        .map((e) => (
              name: e.key,
              rate: e.value.rate,
              amount: _round2(e.value.amount),
            ))
        .toList();

    // ── Taux effectif global
    final effectiveRate = taxableTotal > 0
        ? _round4(taxTotal / taxableTotal * 100)
        : 0.0;

    return GtmTaxCalculation(
      subtotal: _round2(subtotal),
      discountTotal: _round2(discountTotal),
      taxableTotal: _round2(taxableTotal),
      taxTotal: _round2(taxTotal),
      grandTotal: _round2(grandTotal),
      effectiveTaxRate: effectiveRate,
      componentsTotal: componentsTotal,
      lineCount: lines.length,
    );
  }

  /// Variante avec remise globale en pourcentage
  static GtmTaxCalculation calculateTotalWithPercentDiscount(
    List<GtmTaxLineCalculation> lines, {
    double invoiceDiscountPercent = 0,
  }) {
    // Calcul du total pour connaître le grandTotal à réduire
    final base = calculateTotal(lines);
    final pct = _percentage(invoiceDiscountPercent);
    if (pct == 0 || base.grandTotal == 0) return base;

    final discountAmount = _round2(base.grandTotal * pct / 100);
    return calculateTotal(lines, invoiceDiscount: discountAmount);
  }

  /// ═══════════════════════════════════════════════════════════
  /// HELPERS
  /// ═══════════════════════════════════════════════════════════
  static double _nonNegative(double v) {
    if (!v.isFinite || v < 0) return 0;
    return v;
  }

  static double _percentage(double v) {
    if (!v.isFinite) return 0;
    return v.clamp(0, 100).toDouble();
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  static double _round4(double v) {
    if (!v.isFinite) return 0;
    return (v * 10000).roundToDouble() / 10000;
  }

  /// Nom par défaut quand on n'a pas de contexte de taxe
  static String _defaultTaxName() => 'Taxe';
}
