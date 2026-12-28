// lib/presentation/thix_ia/go_to_market/invoicing/gtm_invoice_detail_page.dart
// SONA S.I — Go to Market · Détail document (devis cycle de vie + reçus liés)
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gtm_core.dart';
import 'gtm_invoice_form_page.dart';
import 'gtm_invoice_models.dart';
import 'gtm_invoice_pdf.dart';
import 'gtm_invoice_pdf_preview_page.dart';
import 'gtm_invoice_providers.dart';

class GtmInvoiceDetailPage extends ConsumerStatefulWidget {
  const GtmInvoiceDetailPage({
    super.key,
    required this.invoiceId,
    required this.shopId,
    required this.currency,
  });

  final String invoiceId;
  final String shopId;
  final String currency;

  @override
  ConsumerState<GtmInvoiceDetailPage> createState() =>
      _GtmInvoiceDetailPageState();
}

class _GtmInvoiceDetailPageState
    extends ConsumerState<GtmInvoiceDetailPage> {
  static const _primary = Color(0xFF5140A8);
  static const _ink = Color(0xFF251F35);
  static const _muted = Color(0xFF817B91);
  static const _background = Color(0xFFF8F7FC);
  static const _line = Color(0xFFEDEAF4);
  static const _mint = Color(0xFF16865C);
  static const _amber = Color(0xFFCA8731);
  static const _coral = Color(0xFFB83A46);
  static const _blue = Color(0xFF4776B8);

  bool _busy = false;

  // ═════════════════════════════════════════════════════════════
  // HELPERS
  // ═════════════════════════════════════════════════════════════
  String _money(num value) {
    final n = value.toDouble();
    final parts = n.toStringAsFixed(2).split('.');
    final integer = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
    return '$integer,${parts[1]} ${widget.currency}';
  }

  String _date(DateTime? d) {
    if (d == null) return 'Non définie';
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _dateLong(DateTime? d) {
    if (d == null) return '—';
    const months = [
      'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
      'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _typeLabel(GtmDocumentType t) => switch (t) {
        GtmDocumentType.invoice => 'FACTURE',
        GtmDocumentType.quote => 'DEVIS',
        GtmDocumentType.receipt => 'REÇU',
      };

  String _typeFriendly(GtmDocumentType t) => switch (t) {
        GtmDocumentType.invoice => 'Facture',
        GtmDocumentType.quote => 'Devis',
        GtmDocumentType.receipt => 'Reçu',
      };

  bool _isLate(GtmInvoice inv) {
    if (inv.type != GtmDocumentType.invoice) return false;
    if (inv.dueDate == null ||
        inv.isFullyPaid ||
        inv.status == GtmInvoiceStatus.cancelled) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due =
        DateTime(inv.dueDate!.year, inv.dueDate!.month, inv.dueDate!.day);
    return due.isBefore(today);
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? _coral : _primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  void _refresh() {
    ref.invalidate(gtmDocumentDetailProvider(widget.invoiceId));
    ref.invalidate(gtmInvoicePaymentsProvider(widget.invoiceId));
    ref.invalidate(gtmDocumentsProvider(widget.shopId));
    ref.invalidate(gtmInvoicesProvider(widget.shopId));
    ref.invalidate(gtmQuotesProvider(widget.shopId));
    ref.invalidate(gtmReceiptsProvider(widget.shopId));
    ref.invalidate(gtmInvoiceStatsProvider(widget.shopId));
    ref.invalidate(gtmOverdueInvoicesProvider(widget.shopId));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _refresh();
    } catch (e) {
      _toast('Erreur : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ═════════════════════════════════════════════════════════════
  // ACTIONS
  // ═════════════════════════════════════════════════════════════
  Future<void> _markSent(GtmInvoice inv) => _run(() async {
        await gtmDb
            .from('gtm_invoices')
            .update({'status': GtmInvoiceStatus.sent.name})
            .eq('id', inv.id);
        _toast('${_typeFriendly(inv.type)} marqué${inv.type == GtmDocumentType.quote ? '' : 'e'} envoyé${inv.type == GtmDocumentType.quote ? '' : 'e'}');
      });

  Future<void> _cancel(GtmInvoice inv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Annuler ${inv.number} ?'),
        content: const Text(
            'Le document sera marqué comme annulé. Il ne pourra plus être payé.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Retour'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Annuler',
                style: TextStyle(color: _coral, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      await gtmDb
          .from('gtm_invoices')
          .update({'status': GtmInvoiceStatus.cancelled.name})
          .eq('id', inv.id);
      _toast('Document annulé');
    });
  }

  Future<void> _edit(GtmInvoice inv) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => GtmInvoiceFormPage(
          shopId: widget.shopId,
          currency: inv.currency,
          documentType: inv.type,
          existing: inv,
        ),
      ),
    );
    if (ok == true && mounted) _refresh();
  }

  Future<void> _duplicate(GtmInvoice inv) async {
    final repo = ref.read(gtmInvoiceRepositoryProvider);
    final number = await repo.nextNumber(widget.shopId, inv.type);
    final copy = GtmInvoice(
      id: '',
      shopId: inv.shopId,
      number: number,
      type: inv.type,
      status: GtmInvoiceStatus.draft,
      items: inv.items,
      currency: inv.currency,
      customerId: inv.customerId,
      customerName: inv.customerName,
      customerPhone: inv.customerPhone,
      customerEmail: inv.customerEmail,
      issueDate: DateTime.now(),
      dueDate: inv.dueDate == null
          ? null
          : DateTime.now().add(inv.dueDate!.difference(inv.issueDate ??
              DateTime.now())),
      notes: inv.notes,
      terms: inv.terms,
      discountAmount: inv.discountAmount,
      taxAmount: inv.taxAmount,
      subtotal: inv.subtotal,
      total: inv.total,
      amountPaid: 0,
      createdAt: DateTime.now(),
    );

    await _run(() async {
      final created = await repo.createDocument(copy);
      if (mounted) {
        _toast('Dupliqué → ${created.number}');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => GtmInvoiceDetailPage(
              invoiceId: created.id,
              shopId: widget.shopId,
              currency: inv.currency,
            ),
          ),
        );
      }
    });
  }

  // ═════════════════════════════════════════════════════════════
  // ✅ DEVIS : ACCEPTER / REFUSER / CONVERTIR
  // ═════════════════════════════════════════════════════════════
  Future<void> _acceptQuote(GtmInvoice quote) => _run(() async {
        final repo = ref.read(gtmInvoiceRepositoryProvider);
        await repo.setQuoteOutcome(
          quoteId: quote.id,
          shopId: widget.shopId,
          outcome: 'accepted',
        );
        _toast('Devis accepté');
      });

  Future<void> _refuseQuote(GtmInvoice quote) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Refuser ${quote.number} ?'),
        content: const Text(
            'Le devis sera clôturé (refusé). Il ne pourra plus être converti.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Retour'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Refuser',
                style: TextStyle(color: _coral, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      final repo = ref.read(gtmInvoiceRepositoryProvider);
      await repo.setQuoteOutcome(
        quoteId: quote.id,
        shopId: widget.shopId,
        outcome: 'refused',
      );
      _toast('Devis refusé');
    });
  }

  Future<void> _convertToInvoice(GtmInvoice quote) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Convertir en facture ?'),
        content: const Text(
            'Une facture brouillon sera créée à partir de ce devis (montants, client, lignes conservés). Le devis sera marqué « converti » et lié à la facture.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Convertir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      final repo = ref.read(gtmInvoiceRepositoryProvider);
      final created = await repo.convertQuote(quote.id);
      if (mounted) {
        _toast('Converti → ${created.number}');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => GtmInvoiceDetailPage(
              invoiceId: created.id,
              shopId: widget.shopId,
              currency: quote.currency,
            ),
          ),
        );
      }
    });
  }

  // ═════════════════════════════════════════════════════════════
  // ✅ REÇU DEPUIS UN PAIEMENT + NAVIGATION LIENS
  // ═════════════════════════════════════════════════════════════
  Future<void> _createReceipt(GtmInvoicePayment p) => _run(() async {
        final repo = ref.read(gtmInvoiceRepositoryProvider);
        final receipt = await repo.createReceiptForPayment(p.id);
        if (!mounted) return;
        _toast('Reçu ${receipt.number} généré');
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => GtmInvoiceDetailPage(
              invoiceId: receipt.id,
              shopId: widget.shopId,
              currency: receipt.currency,
            ),
          ),
        );
      });

  void _openLinked(String documentId, String currency) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GtmInvoiceDetailPage(
          invoiceId: documentId,
          shopId: widget.shopId,
          currency: currency,
        ),
      ),
    );
  }

  Future<void> _deleteDraft(GtmInvoice inv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Supprimer le brouillon ?'),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      final repo = ref.read(gtmInvoiceRepositoryProvider);
      await repo.deleteDraft(invoiceId: inv.id, shopId: widget.shopId);
      if (mounted) {
        Navigator.of(context).pop();
        _toast('Brouillon supprimé');
      }
    });
  }

  // ═════════════════════════════════════════════════════════════
  // SHARE
  // ═════════════════════════════════════════════════════════════
  String _buildShareText(GtmInvoice inv) {
    final b = StringBuffer();
    b.writeln('${_typeLabel(inv.type)} ${inv.number}');
    b.writeln('━━━━━━━━━━━━━━━━━━━━━━');
    if (inv.customerName.isNotEmpty) b.writeln('Client : ${inv.customerName}');
    if (inv.customerPhone.isNotEmpty) b.writeln('Tél : ${inv.customerPhone}');
    if (inv.issueDate != null) b.writeln('Date : ${_date(inv.issueDate)}');
    if (inv.dueDate != null) b.writeln('Échéance : ${_date(inv.dueDate)}');
    b.writeln();
    for (final it in inv.items) {
      b.writeln('• ${it.description}');
      b.writeln(
          '  ${it.quantity.toStringAsFixed(0)} × ${it.unitPrice.toStringAsFixed(2)} = ${it.total.toStringAsFixed(2)} ${inv.currency}');
    }
    b.writeln();
    b.writeln('Sous-total : ${inv.subtotal.toStringAsFixed(2)} ${inv.currency}');
    if (inv.discountAmount > 0) {
      b.writeln('Remise : -${inv.discountAmount.toStringAsFixed(2)} ${inv.currency}');
    }
    if (inv.taxAmount > 0) {
      b.writeln('Taxes : ${inv.taxAmount.toStringAsFixed(2)} ${inv.currency}');
    }
    b.writeln('TOTAL : ${inv.total.toStringAsFixed(2)} ${inv.currency}');
    if (inv.amountPaid > 0) {
      b.writeln('Payé : ${inv.amountPaid.toStringAsFixed(2)} ${inv.currency}');
      b.writeln('Solde : ${inv.balanceDue.toStringAsFixed(2)} ${inv.currency}');
    }
    if ((inv.notes ?? '').isNotEmpty) {
      b.writeln();
      b.writeln(inv.notes!);
    }
    return b.toString();
  }

  Future<void> _shareText(GtmInvoice inv) async {
    await Share.share(_buildShareText(inv),
        subject: '${_typeLabel(inv.type)} ${inv.number}');
  }

  Future<void> _copyText(GtmInvoice inv) async {
    await Clipboard.setData(ClipboardData(text: _buildShareText(inv)));
    _toast('Texte copié');
  }

  Future<void> _shareWhatsApp(GtmInvoice inv) async {
    if (inv.customerPhone.isEmpty) {
      _toast('Téléphone client manquant', error: true);
      return;
    }
    final phone = inv.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(_buildShareText(inv))}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _toast('WhatsApp indisponible', error: true);
    }
  }

  Future<void> _shareEmail(GtmInvoice inv) async {
    if (inv.customerEmail.isEmpty) {
      _toast('Email client manquant', error: true);
      return;
    }
    final uri = Uri(
      scheme: 'mailto',
      path: inv.customerEmail,
      query: 'subject=${Uri.encodeComponent('${_typeLabel(inv.type)} ${inv.number}')}'
          '&body=${Uri.encodeComponent(_buildShareText(inv))}',
    );
    try {
      await launchUrl(uri);
    } catch (_) {
      _toast('Email indisponible', error: true);
    }
  }

  Future<void> _callCustomer(GtmInvoice inv) async {
    if (inv.customerPhone.isEmpty) return;
    final phone = inv.customerPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    try {
      await launchUrl(Uri.parse('tel:$phone'));
    } catch (_) {}
  }

  // ═════════════════════════════════════════════════════════════
  // PDF PRO
  // ═════════════════════════════════════════════════════════════
  Future<GtmInvoicePdfData> _pdfBusiness(GtmInvoice inv) async {
    final params = (shopId: widget.shopId, invoiceId: inv.id);
    ref.invalidate(gtmInvoicePdfDataProvider(params));
    final business = await ref.read(gtmInvoicePdfDataProvider(params).future);
    if (business.businessName.trim().isEmpty) {
      _toast(
        'Infos entreprise non configurées (Paramètres des documents). PDF avec valeurs par défaut.',
        error: true,
      );
    }
    return business;
  }

  Future<void> _exportPdf(GtmInvoice inv) async {
    await _run(() async {
      final business = await _pdfBusiness(inv);
      await GtmInvoicePdf.shareDocument(invoice: inv, business: business);
    });
  }

  Future<void> _printPdf(GtmInvoice inv) async {
    await _run(() async {
      final business = await _pdfBusiness(inv);
      await GtmInvoicePdf.printDocument(invoice: inv, business: business);
    });
  }

  Future<void> _openPreview(GtmInvoice inv) async {
    try {
      final business = await _pdfBusiness(inv);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => GtmInvoicePdfPreviewPage(
            invoiceId: inv.id,
            shopId: widget.shopId,
            currency: inv.currency,
            business: business,
          ),
        ),
      );
      if (mounted) _refresh();
    } catch (e) {
      _toast('Erreur : $e', error: true);
    }
  }

  // ═════════════════════════════════════════════════════════════
  // PAYMENT DIALOG
  // ═════════════════════════════════════════════════════════════
  Future<void> _recordPayment(GtmInvoice inv) async {
    final amountCtrl = TextEditingController(
        text: inv.balanceDue.toStringAsFixed(2));
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String method = 'cash';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: _line,
                        borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Enregistrer un paiement',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
                const SizedBox(height: 4),
                Text('Solde restant : ${_money(inv.balanceDue)}',
                    style: const TextStyle(fontSize: 12.5, color: _muted)),
                const SizedBox(height: 18),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _primary),
                  decoration: InputDecoration(
                    labelText: 'Montant (${inv.currency})',
                    labelStyle: const TextStyle(color: _muted),
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final pct in [25, 50, 75, 100])
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                              right: pct == 100 ? 0 : 6),
                          child: InkWell(
                            onTap: () {
                              final v =
                                  inv.balanceDue * pct / 100;
                              amountCtrl.text = v.toStringAsFixed(2);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 8),
                              decoration: BoxDecoration(
                                color: _primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color:
                                        _primary.withValues(alpha: 0.20)),
                              ),
                              alignment: Alignment.center,
                              child: Text('$pct%',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: _primary,
                                      fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Mode de paiement',
                    style: TextStyle(
                        fontSize: 12,
                        color: _muted,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _methodChip('cash', 'Espèces', Icons.payments_outlined,
                        method, (v) => setModal(() => method = v)),
                    _methodChip('mobile_money', 'Mobile Money',
                        Icons.phone_android_rounded, method,
                        (v) => setModal(() => method = v)),
                    _methodChip('bank_transfer', 'Virement',
                        Icons.account_balance_outlined, method,
                        (v) => setModal(() => method = v)),
                    _methodChip('card', 'Carte',
                        Icons.credit_card_rounded, method,
                        (v) => setModal(() => method = v)),
                    _methodChip('other', 'Autre',
                        Icons.more_horiz_rounded, method,
                        (v) => setModal(() => method = v)),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Référence (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('Annuler'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Enregistrer',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      amountCtrl.dispose();
      refCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    final amount = double.tryParse(
        amountCtrl.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0 || amount > inv.balanceDue) {
      _toast('Montant invalide', error: true);
      amountCtrl.dispose();
      refCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    final reference = refCtrl.text.trim();
    final notes = notesCtrl.text.trim();
    amountCtrl.dispose();
    refCtrl.dispose();
    notesCtrl.dispose();

    await _run(() async {
      final repo = ref.read(gtmInvoiceRepositoryProvider);
      await repo.addPayment(
        invoiceId: inv.id,
        amount: amount,
        currency: inv.currency,
        method: method,
        reference: reference.isEmpty ? null : reference,
        notes: notes.isEmpty ? null : notes,
      );
      _toast('Paiement enregistré');
    });
  }

  Widget _methodChip(String value, String label, IconData icon,
      String current, ValueChanged<String> onTap) {
    final selected = current == value;
    return InkWell(
      onTap: () => onTap(value),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? _primary.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? _primary : _line,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14, color: selected ? _primary : _muted),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: selected ? _primary : _ink,
                    fontWeight:
                        selected ? FontWeight.w800 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final document = ref.watch(gtmDocumentDetailProvider(widget.invoiceId));
    final paymentsAsync =
        ref.watch(gtmInvoicePaymentsProvider(widget.invoiceId));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        title: document.maybeWhen(
          data: (inv) => Text(
            inv == null ? 'Document' : _typeFriendly(inv.type),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          orElse: () => const Text('Détail',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        actions: [
          if (document.valueOrNull != null)
            PopupMenuButton<String>(
              enabled: !_busy,
              icon: const Icon(Icons.more_vert_rounded),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              onSelected: (v) => _onMenu(v, document.valueOrNull!),
              itemBuilder: (_) {
                final inv = document.valueOrNull!;
                final canEdit = inv.status == GtmInvoiceStatus.draft ||
                    inv.status == GtmInvoiceStatus.sent;
                final canCancel = inv.status == GtmInvoiceStatus.draft ||
                    inv.status == GtmInvoiceStatus.sent;
                final canDelete = inv.status == GtmInvoiceStatus.draft;
                final isQuote = inv.type == GtmDocumentType.quote;
                final quoteOpen = isQuote &&
                    inv.status != GtmInvoiceStatus.cancelled &&
                    inv.quoteOutcome != 'converted' &&
                    inv.quoteOutcome != 'refused';

                return [
                  if (canEdit)
                    _menuItem('edit', Icons.edit_outlined,
                        'Modifier', _primary),
                  _menuItem('duplicate', Icons.copy_rounded,
                      'Dupliquer', _primary),
                  if (quoteOpen && inv.quoteOutcome != 'accepted')
                    _menuItem('accept', Icons.thumb_up_alt_outlined,
                        'Marquer accepté', _mint),
                  if (quoteOpen)
                    _menuItem('refuse', Icons.thumb_down_alt_outlined,
                        'Marquer refusé', _coral),
                  if (quoteOpen)
                    _menuItem('convert', Icons.swap_horiz_rounded,
                        'Convertir en facture', _mint),
                  const PopupMenuDivider(),
                  _menuItem('copy', Icons.copy_all_rounded,
                      'Copier le texte', _blue),
                  _menuItem('share', Icons.share_outlined,
                      'Partager', _blue),
                  if (inv.customerPhone.isNotEmpty)
                    _menuItem('whatsapp', Icons.chat_outlined,
                        'WhatsApp', _mint),
                  if (inv.customerEmail.isNotEmpty)
                    _menuItem('email', Icons.mail_outline_rounded,
                        'Email', _blue),
                  _menuItem('preview', Icons.visibility_outlined,
                      'Aperçu PDF', _primary),
                  _menuItem('pdf', Icons.picture_as_pdf_outlined,
                      'Exporter PDF', _coral),
                  _menuItem('print', Icons.print_outlined,
                      'Imprimer', _primary),
                  if (canCancel) ...[
                    const PopupMenuDivider(),
                    _menuItem('cancel', Icons.block_rounded,
                        'Annuler', _coral),
                  ],
                  if (canDelete)
                    _menuItem('delete', Icons.delete_outline_rounded,
                        'Supprimer', _coral),
                ];
              },
            ),
          IconButton(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: document.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _errorView(e),
        data: (inv) {
          if (inv == null) {
            return const Center(child: Text('Document introuvable.'));
          }

          final payments = paymentsAsync.valueOrNull ?? const <GtmInvoicePayment>[];

          return RefreshIndicator(
            color: _primary,
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
              children: [
                if (_isLate(inv)) _overdueBanner(inv),
                _header(inv),
                const SizedBox(height: 14),
                _financialSummary(inv),
                if (inv.customerPhone.isNotEmpty || inv.customerEmail.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _contactBar(inv),
                ],
                const SizedBox(height: 18),
                _section('Client'),
                _card(child: _customerInfo(inv)),
                const SizedBox(height: 18),
                _section('Articles et services (${inv.items.length})'),
                _card(child: _itemsBlock(inv)),
                const SizedBox(height: 18),
                _section('Dates'),
                _card(child: _datesBlock(inv)),
                if ((inv.notes ?? '').isNotEmpty || (inv.terms ?? '').isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _section('Notes et conditions'),
                  _card(child: _notesBlock(inv)),
                ],
                if (inv.type == GtmDocumentType.invoice && payments.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _section('Paiements (${payments.length})'),
                  _card(child: _paymentsBlock(inv, payments)),
                ],
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: document.maybeWhen(
        data: (inv) => inv == null ? null : _bottomBar(inv),
        orElse: () => null,
      ),
    );
  }

  PopupMenuEntry<String> _menuItem(
          String value, IconData icon, String label, Color color) =>
      PopupMenuItem<String>(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  void _onMenu(String action, GtmInvoice inv) {
    switch (action) {
      case 'edit':
        _edit(inv);
        break;
      case 'duplicate':
        _duplicate(inv);
        break;
      case 'accept':
        _acceptQuote(inv);
        break;
      case 'refuse':
        _refuseQuote(inv);
        break;
      case 'convert':
        _convertToInvoice(inv);
        break;
      case 'copy':
        _copyText(inv);
        break;
      case 'share':
        _shareText(inv);
        break;
      case 'whatsapp':
        _shareWhatsApp(inv);
        break;
      case 'email':
        _shareEmail(inv);
        break;
      case 'preview':
        _openPreview(inv);
        break;
      case 'pdf':
        _exportPdf(inv);
        break;
      case 'print':
        _printPdf(inv);
        break;
      case 'cancel':
        _cancel(inv);
        break;
      case 'delete':
        _deleteDraft(inv);
        break;
    }
  }

  // ═════════════════════════════════════════════════════════════
  // WIDGETS
  // ═════════════════════════════════════════════════════════════
  Widget _overdueBanner(GtmInvoice inv) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _coral.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _coral.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: _coral, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'En retard de ${_dueDays(inv)} jour${_dueDays(inv) > 1 ? 's' : ''}',
                    style: const TextStyle(
                        color: _coral,
                        fontWeight: FontWeight.w800,
                        fontSize: 13),
                  ),
                  Text(
                    '${_money(inv.balanceDue)} à recouvrer',
                    style: TextStyle(
                        color: _coral.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  int _dueDays(GtmInvoice inv) {
    if (inv.dueDate == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due =
        DateTime(inv.dueDate!.year, inv.dueDate!.month, inv.dueDate!.day);
    return today.difference(due).inDays;
  }

  Widget _header(GtmInvoice inv) {
    final status = _status(inv);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(_typeIcon(inv.type), color: _primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_typeLabel(inv.type),
                        style: const TextStyle(
                            color: _muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2)),
                    const SizedBox(height: 4),
                    Text(inv.number,
                        style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 17)),
                  ],
                ),
              ),
              _badge(status.$1, status.$2),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            inv.customerName.isEmpty
                ? 'Client non renseigné'
                : inv.customerName,
            style: const TextStyle(
                color: _ink, fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text('Créé le ${_date(inv.createdAt)}',
              style: const TextStyle(color: _muted, fontSize: 12)),
          if (inv.dueDate != null && !inv.isFullyPaid && inv.status != GtmInvoiceStatus.cancelled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _dueChip(inv),
            ),
          // ✅ Décision devis + liens de documents.
          if (inv.quoteOutcome != null ||
              inv.convertedFromId != null ||
              inv.linkedInvoiceId != null ||
              inv.linkedPaymentId != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (inv.quoteOutcome != null)
                  _badge(_outcomeLabel(inv.quoteOutcome!), _outcomeColor(inv.quoteOutcome!)),
                if (inv.convertedFromId != null)
                  _linkChip(Icons.request_quote_outlined, 'Devis source',
                      () => _openLinked(inv.convertedFromId!, inv.currency)),
                if (inv.linkedInvoiceId != null)
                  _linkChip(Icons.receipt_long_outlined, 'Facture liée',
                      () => _openLinked(inv.linkedInvoiceId!, inv.currency)),
                if (inv.linkedPaymentId != null)
                  _linkChip(Icons.payments_outlined, 'Paiement lié', null),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _outcomeLabel(String o) => switch (o) {
        'accepted' => 'Accepté',
        'refused' => 'Refusé',
        'converted' => 'Converti',
        _ => o,
      };

  Color _outcomeColor(String o) => switch (o) {
        'accepted' => _mint,
        'refused' => _coral,
        'converted' => _blue,
        _ => _muted,
      };

  Widget _linkChip(IconData icon, String label, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: _primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: _primary),
            const SizedBox(width: 5),
            Text(label,
                style: const TextStyle(
                    color: _primary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800)),
            if (onTap != null) ...[
              const SizedBox(width: 3),
              const Icon(Icons.open_in_new_rounded, size: 11, color: _primary),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dueChip(GtmInvoice inv) {
    final days = inv.dueDate!.difference(DateTime.now()).inDays;
    late Color color;
    late IconData icon;
    late String text;

    if (_isLate(inv)) {
      final d = _dueDays(inv);
      color = _coral;
      icon = Icons.warning_amber_rounded;
      text = 'En retard de $d jour${d > 1 ? 's' : ''}';
    } else if (days == 0) {
      color = _amber;
      icon = Icons.schedule_rounded;
      text = "Échéance aujourd'hui";
    } else if (days <= 7) {
      color = _amber;
      icon = Icons.schedule_rounded;
      text = 'Échéance dans $days jour${days > 1 ? 's' : ''}';
    } else {
      color = _muted;
      icon = Icons.event_available_rounded;
      text = 'Échéance dans $days jours';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _financialSummary(GtmInvoice inv) {
    final isQuote = inv.type == GtmDocumentType.quote;
    final progress =
        inv.total > 0 ? (inv.amountPaid / inv.total).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isQuote ? 'MONTANT DU DEVIS' : 'MONTANT DE LA FACTURE',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            _money(inv.total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (!isQuote) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${(progress * 100).round()}% payé',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _whiteMetric('Déjà payé', _money(inv.amountPaid)),
                ),
                Expanded(
                  child: _whiteMetric('Solde restant',
                      _money(inv.balanceDue)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _whiteMetric(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14)),
        ],
      );

  Widget _contactBar(GtmInvoice inv) => Row(
        children: [
          if (inv.customerPhone.isNotEmpty) ...[
            Expanded(
              child: _contactBtn(
                Icons.chat_outlined,
                'WhatsApp',
                _mint,
                () => _shareWhatsApp(inv),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _contactBtn(
                Icons.phone_outlined,
                'Appeler',
                _blue,
                () => _callCustomer(inv),
              ),
            ),
          ],
          if (inv.customerEmail.isNotEmpty) ...[
            if (inv.customerPhone.isNotEmpty) const SizedBox(width: 8),
            Expanded(
              child: _contactBtn(
                Icons.mail_outline_rounded,
                'Email',
                _amber,
                () => _shareEmail(inv),
              ),
            ),
          ],
        ],
      );

  Widget _contactBtn(
          IconData icon, String label, Color color, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      );

  Widget _customerInfo(GtmInvoice inv) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('Nom',
              inv.customerName.isEmpty ? 'Non renseigné' : inv.customerName),
          _infoRow(
              'Téléphone',
              inv.customerPhone.isEmpty
                  ? 'Non renseigné'
                  : inv.customerPhone),
          _infoRow('Email',
              inv.customerEmail.isEmpty ? 'Non renseigné' : inv.customerEmail),
        ],
      );

  Widget _itemsBlock(GtmInvoice inv) => Column(
        children: [
          for (int i = 0; i < inv.items.length; i++) ...[
            _item(inv.items[i]),
            if (i != inv.items.length - 1) const Divider(height: 20),
          ],
          const Divider(height: 25),
          _amountRow('Sous-total', _money(inv.subtotal)),
          if (inv.discountAmount > 0)
            _amountRow('Remises', '- ${_money(inv.discountAmount)}'),
          if (inv.taxAmount > 0)
            _amountRow('Taxes', _money(inv.taxAmount)),
          const Divider(height: 20),
          _amountRow('TOTAL', _money(inv.total), bold: true),
        ],
      );

  Widget _item(GtmInvoiceItem item) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.description,
              style: const TextStyle(
                  color: _ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('${item.quantity.toStringAsFixed(0)} × ${_money(item.unitPrice)}',
              style: const TextStyle(color: _muted, fontSize: 12)),
          if (item.discountPercent > 0 || item.taxPercent > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${item.discountPercent > 0 ? 'Remise : ${item.discountPercent}%' : ''}'
              '${item.discountPercent > 0 && item.taxPercent > 0 ? ' · ' : ''}'
              '${item.taxPercent > 0 ? 'Taxe : ${item.taxPercent}%' : ''}',
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerRight,
            child: Text(_money(item.total),
                style: const TextStyle(
                    color: _ink, fontWeight: FontWeight.w800)),
          ),
        ],
      );

  Widget _datesBlock(GtmInvoice inv) => Column(
        children: [
          _infoRow('Date du document', _dateLong(inv.issueDate)),
          _infoRow('Échéance', _dateLong(inv.dueDate)),
          _infoRow('Création', _dateLong(inv.createdAt)),
        ],
      );

  Widget _notesBlock(GtmInvoice inv) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((inv.notes ?? '').trim().isNotEmpty) ...[
            const Text('Notes',
                style: TextStyle(
                    color: _muted, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(inv.notes!),
          ],
          if ((inv.terms ?? '').trim().isNotEmpty) ...[
            if ((inv.notes ?? '').isNotEmpty) const SizedBox(height: 15),
            const Text('Conditions',
                style: TextStyle(
                    color: _muted, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(inv.terms!),
          ],
        ],
      );

  Widget _paymentsBlock(GtmInvoice inv, List<GtmInvoicePayment> payments) =>
      Column(
        children: [
          for (int i = 0; i < payments.length; i++) ...[
            _paymentRow(payments[i]),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _createReceipt(payments[i]),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primary,
                  side: BorderSide(color: _primary.withValues(alpha: 0.5)),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.receipt_rounded, size: 15),
                label: const Text('Générer le reçu',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
            if (i != payments.length - 1) const Divider(height: 20),
          ],
        ],
      );

  Widget _paymentRow(GtmInvoicePayment p) {
    final (icon, color) = _methodInfo(p.method);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_methodLabel(p.method),
                  style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5)),
              Text(_dateLong(p.paidAt),
                  style: const TextStyle(color: _muted, fontSize: 11)),
              if ((p.reference ?? '').isNotEmpty)
                Text('Réf. ${p.reference}',
                    style: const TextStyle(color: _muted, fontSize: 10.5)),
            ],
          ),
        ),
        Text(_money(p.amount),
            style: const TextStyle(
                color: _mint, fontWeight: FontWeight.w900, fontSize: 13)),
      ],
    );
  }

  (IconData, Color) _methodInfo(String method) => switch (method) {
        'cash' => (Icons.payments_outlined, _mint),
        'mobile_money' => (Icons.phone_android_rounded, _blue),
        'bank' || 'bank_transfer' => (Icons.account_balance_outlined, _primary),
        'card' => (Icons.credit_card_rounded, _amber),
        _ => (Icons.more_horiz_rounded, _muted),
      };

  String _methodLabel(String m) => switch (m) {
        'cash' => 'Espèces',
        'mobile_money' => 'Mobile Money',
        'bank' || 'bank_transfer' => 'Virement',
        'card' => 'Carte',
        _ => 'Autre',
      };

  Widget _bottomBar(GtmInvoice inv) {
    final isDraft = inv.status == GtmInvoiceStatus.draft;
    final isCancelled = inv.status == GtmInvoiceStatus.cancelled;
    final isPaid = inv.status == GtmInvoiceStatus.paid;
    final hasBalance = inv.balanceDue > 0;
    final isInvoice = inv.type == GtmDocumentType.invoice;

    if (isCancelled) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.all(14),
          color: Colors.white,
          child: Row(
            children: [
              const Icon(Icons.block_rounded, size: 18, color: _muted),
              const SizedBox(width: 8),
              Text('Document annulé',
                  style: TextStyle(
                      color: _muted, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
    }

    if (isDraft) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.all(14),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _edit(inv),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Modifier',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _markSent(inv),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Envoyer',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (isInvoice && hasBalance) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.all(14),
          color: Colors.white,
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: _busy ? null : () => _recordPayment(inv),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_card_rounded, size: 18),
              label: const Text('Enregistrer un paiement',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      );
    }

    if (isPaid || (isInvoice && !hasBalance)) {
      return SafeArea(
        child: Container(
          padding: const EdgeInsets.all(14),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _openPreview(inv),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _coral,
                    side: const BorderSide(color: _coral),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('PDF',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _shareText(inv),
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Partager',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // ✅ Libellé adapté au type (devis / reçu).
    final shareLabel = inv.type == GtmDocumentType.receipt
        ? 'Partager le reçu'
        : 'Partager le devis';
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(14),
        color: Colors.white,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _shareText(inv),
            style: FilledButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.share_outlined, size: 18),
            label: Text(shareLabel,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }

  IconData _typeIcon(GtmDocumentType t) => switch (t) {
        GtmDocumentType.invoice => Icons.receipt_long_outlined,
        GtmDocumentType.quote => Icons.request_quote_outlined,
        GtmDocumentType.receipt => Icons.receipt_rounded,
      };

  (String, Color) _status(GtmInvoice inv) {
    if (_isLate(inv)) return ('En retard', _coral);
    return switch (inv.status) {
      GtmInvoiceStatus.draft => ('Brouillon', _muted),
      GtmInvoiceStatus.sent => ('Envoyée', _blue),
      GtmInvoiceStatus.partial => ('Partielle', _amber),
      GtmInvoiceStatus.paid => ('Payée', _mint),
      GtmInvoiceStatus.overdue => ('En retard', _coral),
      GtmInvoiceStatus.cancelled => ('Annulée', _muted),
    };
  }

  Widget _badge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w800)),
      );

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t,
            style: const TextStyle(
                color: _ink, fontSize: 15, fontWeight: FontWeight.w900)),
      );

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: _line),
        ),
        child: child,
      );

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(color: _muted, fontSize: 12)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: _ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

  Widget _amountRow(String label, String value, {bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      color: bold ? _ink : _muted,
                      fontWeight:
                          bold ? FontWeight.w900 : FontWeight.w500)),
            ),
            Text(value,
                style: TextStyle(
                    color: bold ? _primary : _ink,
                    fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                    fontSize: bold ? 17 : 13)),
          ],
        ),
      );

  Widget _errorView(Object error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  color: _coral, size: 40),
              const SizedBox(height: 12),
              const Text('Impossible de charger ce document.',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _refresh,
                style: FilledButton.styleFrom(backgroundColor: _primary),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
}
