
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'gtm_invoice_models.dart';

/// Informations commerciales affichées sur le document PDF.
class GtmInvoicePdfData {
  const GtmInvoicePdfData({
    this.businessName = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.taxNumber = '',
    this.website = '',
    this.footer = '',
    this.logoBytes,
    this.payments = const [],
  });

  final String businessName;
  final String address;
  final String phone;
  final String email;
  final String taxNumber;
  final String website;
  final String footer;
  final Uint8List? logoBytes;
  final List<GtmInvoicePayment> payments;
}

class GtmInvoicePdf {
  GtmInvoicePdf._();

  static String _money(double value, String currency) {
    return '${value.toStringAsFixed(2)} $currency';
  }

  static String _date(DateTime? date) {
    if (date == null) return '—';

    final d = date.toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');

    return '$day/$month/${d.year}';
  }

  static String _documentTitle(GtmDocumentType type) {
    switch (type) {
      case GtmDocumentType.quote:
        return 'DEVIS';
      case GtmDocumentType.receipt:
        return 'REÇU';
      case GtmDocumentType.invoice:
        return 'FACTURE';
    }
  }

  static pw.Widget _labelValue(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 100,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '—' : value,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _tableCell(
    String value, {
    bool header = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(
        horizontal: 6,
        vertical: 8,
      ),
      child: pw.Text(
        value,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: header ? 8 : 8.5,
          fontWeight:
              header ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: header ? PdfColors.white : PdfColors.grey900,
        ),
      ),
    );
  }

  static pw.Widget _itemsTable(GtmInvoice invoice) {
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(
          color: PdfColors.indigo900,
        ),
        children: [
          _tableCell('DESCRIPTION', header: true),
          _tableCell('QTÉ', header: true, align: pw.TextAlign.right),
          _tableCell('PRIX UNIT.', header: true, align: pw.TextAlign.right),
          _tableCell('REMISE', header: true, align: pw.TextAlign.right),
          _tableCell('TAXE', header: true, align: pw.TextAlign.right),
          _tableCell('TOTAL', header: true, align: pw.TextAlign.right),
        ],
      ),
    ];

    for (final item in invoice.items) {
      rows.add(
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(
                color: PdfColors.grey300,
                width: 0.5,
              ),
            ),
          ),
          children: [
            _tableCell(item.description),
            _tableCell(
              item.quantity.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _tableCell(
              _money(item.unitPrice, invoice.currency),
              align: pw.TextAlign.right,
            ),
            _tableCell(
              '${item.discountPercent.toStringAsFixed(1)}%',
              align: pw.TextAlign.right,
            ),
            _tableCell(
              '${item.taxPercent.toStringAsFixed(1)}%',
              align: pw.TextAlign.right,
            ),
            _tableCell(
              _money(item.total, invoice.currency),
              align: pw.TextAlign.right,
            ),
          ],
        ),
      );
    }

    return pw.Table(
      columnWidths: {
        0: const pw.FlexColumnWidth(3.2),
        1: const pw.FlexColumnWidth(0.8),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(0.9),
        4: const pw.FlexColumnWidth(0.8),
        5: const pw.FlexColumnWidth(1.5),
      },
      children: rows,
    );
  }

  static pw.Widget _totals(GtmInvoice invoice) {
    pw.Widget line(String label, double amount, {bool strong = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: strong ? 11 : 9,
                fontWeight:
                    strong ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              _money(amount, invoice.currency),
              style: pw.TextStyle(
                fontSize: strong ? 11 : 9,
                fontWeight:
                    strong ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );
    }

    return pw.Container(
      width: 230,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        children: [
          line('Sous-total', invoice.subtotal),
          line('Remise', invoice.discountAmount),
          line('Taxes', invoice.taxAmount),
          pw.Divider(color: PdfColors.grey400),
          line('TOTAL', invoice.total, strong: true),
          line('Déjà payé', invoice.amountPaid),
          pw.Divider(color: PdfColors.grey400),
          line('Solde restant', invoice.balanceDue, strong: true),
        ],
      ),
    );
  }

  static Future<Uint8List> buildBytes({
    required GtmInvoice invoice,
    GtmInvoicePdfData business = const GtmInvoicePdfData(),
  }) async {
    final document = pw.Document();

    pw.MemoryImage? logo;
    if (business.logoBytes != null && business.logoBytes!.isNotEmpty) {
      logo = pw.MemoryImage(business.logoBytes!);
    }

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(
                color: PdfColors.grey300,
                width: 0.5,
              ),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                business.footer.isEmpty
                    ? 'Document généré par GTM ULTRA'
                    : business.footer,
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey600,
                ),
              ),
              pw.Text(
                'Page ${context.pageNumber}/${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (logo != null)
                      pw.Container(
                        width: 65,
                        height: 55,
                        margin: const pw.EdgeInsets.only(bottom: 8),
                        child: pw.Image(logo, fit: pw.BoxFit.contain),
                      ),
                    pw.Text(
                      business.businessName.isEmpty
                          ? 'Entreprise'
                          : business.businessName,
                      style: pw.TextStyle(
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.indigo900,
                      ),
                    ),
                    if (business.address.isNotEmpty)
                      pw.Text(business.address,
                          style: const pw.TextStyle(fontSize: 9)),
                    if (business.phone.isNotEmpty)
                      pw.Text('Tél. : ${business.phone}',
                          style: const pw.TextStyle(fontSize: 9)),
                    if (business.email.isNotEmpty)
                      pw.Text('Email : ${business.email}',
                          style: const pw.TextStyle(fontSize: 9)),
                    if (business.taxNumber.isNotEmpty)
                      pw.Text('N° fiscal : ${business.taxNumber}',
                          style: const pw.TextStyle(fontSize: 9)),
                    if (business.website.isNotEmpty)
                      pw.Text(business.website,
                          style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ),
              pw.Container(
                width: 150,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.indigo900,
                  borderRadius: pw.BorderRadius.circular(7),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _documentTitle(invoice.type),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      invoice.number,
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Date : ${_date(invoice.issueDate)}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8,
                      ),
                    ),
                    if (invoice.dueDate != null)
                      pw.Text(
                        'Échéance : ${_date(invoice.dueDate)}',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 8,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 28),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'FACTURÉ À',
                  style: pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey600,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 7),
                pw.Text(
                  invoice.customerName.isEmpty
                      ? 'Client non renseigné'
                      : invoice.customerName,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (invoice.customerPhone.isNotEmpty)
                  pw.Text('Téléphone : ${invoice.customerPhone}',
                      style: const pw.TextStyle(fontSize: 9)),
                if (invoice.customerEmail.isNotEmpty)
                  pw.Text('Email : ${invoice.customerEmail}',
                      style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
          ),
          pw.SizedBox(height: 22),
          pw.Text(
            'DÉTAIL DES ARTICLES ET SERVICES',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo900,
            ),
          ),
          pw.SizedBox(height: 8),
          _itemsTable(invoice),
          pw.SizedBox(height: 18),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: _totals(invoice),
          ),
          if (business.payments.isNotEmpty) ...[
            pw.SizedBox(height: 22),
            pw.Text(
              'HISTORIQUE DES PAIEMENTS',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.indigo900,
              ),
            ),
            pw.SizedBox(height: 8),
            ...business.payments.map(
              (payment) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        '${_date(payment.createdAt)} • ${payment.method}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ),
                    pw.Text(
                      _money(payment.amount, invoice.currency),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (invoice.notes.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              'NOTES',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(invoice.notes,
                style: const pw.TextStyle(fontSize: 9)),
          ],
          if (invoice.terms.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text(
              'CONDITIONS',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(invoice.terms,
                style: const pw.TextStyle(fontSize: 9)),
          ],
          pw.SizedBox(height: 28),
          pw.Text(
            'Merci pour votre confiance.',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.indigo900,
            ),
          ),
        ],
      ),
    );

    return document.save();
  }

  static Future<void> printDocument({
    required GtmInvoice invoice,
    GtmInvoicePdfData business = const GtmInvoicePdfData(),
  }) async {
    final bytes = await buildBytes(
      invoice: invoice,
      business: business,
    );

    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: '${invoice.number}.pdf',
    );
  }

  static Future<void> shareDocument({
    required GtmInvoice invoice,
    GtmInvoicePdfData business = const GtmInvoicePdfData(),
  }) async {
    final bytes = await buildBytes(
      invoice: invoice,
      business: business,
    );

    await Printing.sharePdf(
      bytes: bytes,
      filename: '${invoice.number}.pdf',
    );
  }
}
