// test/presentation/go_to_market/invoicing/gtm_invoice_tax_calculator_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:sona_ai/presentation/go_to_market/invoicing/gtm_invoice_tax_calculator.dart';

void main() {
  group('GtmInvoiceTaxCalculator.calculateLine', () {
    test('HT simple : 100 × 2 × 16% = 232 TTC', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100,
        quantity: 2,
        taxRate: 16,
      );
      expect(l.grossAmount, 200);
      expect(l.taxableAmount, 200);
      expect(l.taxAmount, 32);
      expect(l.totalAmount, 232);
    });

    test('HT avec remise 10% : 100 × 1 × -10% × 16%', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100,
        quantity: 1,
        discountPercent: 10,
        taxRate: 16,
      );
      expect(l.discountAmount, 10);
      expect(l.taxableAmount, 90);
      expect(l.taxAmount, 14.4);
      expect(l.totalAmount, 104.4);
    });

    test('TTC simple : 116 saisi TTC × 16% → HT 100', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 116,
        quantity: 1,
        taxRate: 16,
        pricesIncludeTax: true,
      );
      expect(l.taxableAmount, 100);
      expect(l.taxAmount, 16);
      expect(l.totalAmount, 116);
    });

    test('TTC avec remise 10% : 116 TTC → 104.40 TTC → HT 90', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 116,
        quantity: 1,
        discountPercent: 10,
        taxRate: 16,
        pricesIncludeTax: true,
      );
      expect(l.taxableAmount, 90);
      expect(l.taxAmount, 14.4);
      expect(l.totalAmount, 104.4);
    });

    test('Multi-taxes : TVA 16% + Contribution 2%', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 1000,
        quantity: 1,
        taxRate: 16,
        extraTaxes: const [GtmTaxComponent(name: 'Contribution', rate: 2)],
      );
      expect(l.taxableAmount, 1000);
      expect(l.taxAmount, 180);
      expect(l.totalAmount, 1180);
      expect(l.components.length, 2);
      expect(l.components[0].amount, 160);
      expect(l.components[1].amount, 20);
    });

    test('Arrondi : 33.33 × 3 × 16%', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 33.33,
        quantity: 3,
        taxRate: 16,
      );
      expect(l.grossAmount, 99.99);
      expect(l.taxableAmount, 99.99);
      expect(l.taxAmount, 16);       // 15.9984 → 16.00
      expect(l.totalAmount, 115.99); // 99.99 + 16.00
    });

    test('Quantité 0 → tout à 0', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100,
        quantity: 0,
        taxRate: 16,
      );
      expect(l.grossAmount, 0);
      expect(l.taxAmount, 0);
      expect(l.totalAmount, 0);
    });
  });

  group('GtmInvoiceTaxCalculator.calculateTotal', () {
    test('Somme de 2 lignes HT', () {
      final l1 = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100, quantity: 1, taxRate: 16,
      );
      final l2 = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 50, quantity: 2, taxRate: 16,
      );
      final t = GtmInvoiceTaxCalculator.calculateTotal([l1, l2]);
      expect(t.subtotal, 200);
      expect(t.taxableTotal, 200);
      expect(t.taxTotal, 32);
      expect(t.grandTotal, 232);
    });

    test('Remise globale 10 sur 116 → HT proportionnel', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100, quantity: 1, taxRate: 16,
      );
      final t = GtmInvoiceTaxCalculator.calculateTotal([l], invoiceDiscount: 10);
      expect(t.grandTotal, 106);
      expect(t.taxableTotal, closeTo(91.38, 0.01));
      expect(t.taxTotal, closeTo(14.62, 0.01));
      expect(t.effectiveTaxRate, closeTo(16, 0.1));
    });

    test('Remise globale > total → clampée', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100, quantity: 1, taxRate: 16,
      );
      final t = GtmInvoiceTaxCalculator.calculateTotal([l], invoiceDiscount: 999);
      expect(t.grandTotal, 0);
      expect(t.taxTotal, 0);
    });

    test('Remise en pourcentage', () {
      final l = GtmInvoiceTaxCalculator.calculateLine(
        unitPrice: 100, quantity: 1, taxRate: 16,
      );
      final t = GtmInvoiceTaxCalculator.calculateTotalWithPercentDiscount(
        [l], invoiceDiscountPercent: 10,
      );
      expect(t.grandTotal, closeTo(104.4, 0.01));
      expect(t.taxableTotal, closeTo(90, 0.01));
      expect(t.taxTotal, closeTo(14.4, 0.01));
    });
  });
}
