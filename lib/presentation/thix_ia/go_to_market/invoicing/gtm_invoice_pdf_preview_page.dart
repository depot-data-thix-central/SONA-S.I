// lib/presentation/thix_ia/go_to_market/gtm_invoice_pdf_preview_page.dart
// SONA S.I — Go to Market · Aperçu PDF (ultra complet)
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gtm_invoice_models.dart';
import 'gtm_invoice_pdf.dart';
import 'gtm_invoice_providers.dart';

class GtmInvoicePdfPreviewPage extends ConsumerStatefulWidget {
  const GtmInvoicePdfPreviewPage({
    super.key,
    required this.invoiceId,
    required this.shopId,
    required this.currency,
    this.business = const GtmInvoicePdfData(),
  });

  final String invoiceId;
  final String shopId;
  final String currency;
  final GtmInvoicePdfData business;

  @override
  ConsumerState<GtmInvoicePdfPreviewPage> createState() =>
      _GtmInvoicePdfPreviewPageState();
}

class _GtmInvoicePdfPreviewPageState
    extends ConsumerState<GtmInvoicePdfPreviewPage> {
  static const _primary = Color(0xFF4935A8);
  static const _ink = Color(0xFF221B35);
  static const _muted = Color(0xFF766F8A);
  static const _background = Color(0xFFF8F7FC);
  static const _line = Color(0xFFEAE7F1);
  static const _mint = Color(0xFF16865C);
  static const _amber = Color(0xFFCA8731);
  static const _coral = Color(0xFFB83A46);
  static const _blue = Color(0xFF4776B8);

  bool _busy = false;

  // ═════════════════════════════════════════════════════════════
  // HELPERS
  // ═════════════════════════════════════════════════════════════
  String _money(num v) {
    final n = v.toDouble();
    final parts = n.toStringAsFixed(2).split('.');
    final integer = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
    return '$integer,${parts[1]} ${widget.currency}';
  }

  String _date(DateTime? d) {
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _typeLabel(GtmDocumentType t) => switch (t) {
        GtmDocumentType.invoice => 'Facture',
        GtmDocumentType.quote => 'Devis',
        GtmDocumentType.receipt => 'Reçu',
      };

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? _coral : _primary,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  // ═════════════════════════════════════════════════════════════
  // SHARE / COPY
  // ═════════════════════════════════════════════════════════════
  String _shareText(GtmInvoice inv) {
    final b = StringBuffer();
    b.writeln('${_typeLabel(inv.type).toUpperCase()} ${inv.number}');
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

  Future<void> _copyText(GtmInvoice inv) async {
    await Clipboard.setData(ClipboardData(text: _shareText(inv)));
    _toast('Texte copié');
  }

  Future<void> _copyNumber(GtmInvoice inv) async {
    await Clipboard.setData(ClipboardData(text: inv.number));
    _toast('Numéro copié');
  }

  Future<void> _shareWhatsApp(GtmInvoice inv) async {
    if (inv.customerPhone.isEmpty) {
      _toast('Téléphone client manquant', error: true);
      return;
    }
    final phone = inv.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(_shareText(inv))}');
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
          '&body=${Uri.encodeComponent(_shareText(inv))}',
    );
    try {
      await launchUrl(uri);
    } catch (_) {
      _toast('Email indisponible', error: true);
    }
  }

  Future<void> _shareText(GtmInvoice inv) async {
    await Share.share(_shareText(inv),
        subject: '${_typeLabel(inv.type)} ${inv.number}');
  }

  Future<void> _sharePdf(GtmInvoice inv, List<GtmInvoicePayment> payments) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pdfData = _buildPdfData(payments);
      final bytes = await GtmInvoicePdf.buildBytes(
        invoice: inv,
        business: pdfData,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${inv.number}.pdf',
      );
    } catch (e) {
      _toast('Erreur PDF : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printPdf(GtmInvoice inv, List<GtmInvoicePayment> payments) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pdfData = _buildPdfData(payments);
      await Printing.layoutPdf(
        onLayout: (format) async => GtmInvoicePdf.buildBytes(
          invoice: inv,
          business: pdfData,
        ),
        name: '${inv.number}.pdf',
      );
    } catch (e) {
      _toast('Impression impossible : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  GtmInvoicePdfData _buildPdfData(List<GtmInvoicePayment> payments) {
    return GtmInvoicePdfData(
      businessName: widget.business.businessName,
      address: widget.business.address,
      phone: widget.business.phone,
      email: widget.business.email,
      taxNumber: widget.business.taxNumber,
      website: widget.business.website,
      footer: widget.business.footer,
      logoBytes: widget.business.logoBytes,
      payments: payments,
    );
  }

  // ═════════════════════════════════════════════════════════════
  // BOTTOM SHEET · PAIEMENTS
  // ═════════════════════════════════════════════════════════════
  void _showPayments(GtmInvoice inv, List<GtmInvoicePayment> payments) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        maxChildSize: 0.9,
        minChildSize: 0.35,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: _line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text('Paiements (${payments.length})',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _ink)),
            const SizedBox(height: 4),
            Text(
              'Total payé : ${_money(inv.amountPaid)} · Solde : ${_money(inv.balanceDue)}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 16),
            if (payments.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.payments_outlined,
                          size: 40, color: _muted.withValues(alpha: 0.5)),
                      const SizedBox(height: 10),
                      const Text('Aucun paiement enregistré.',
                          style: TextStyle(color: _muted)),
                    ],
                  ),
                ),
              )
            else
              for (final p in payments) _paymentTile(p),
          ],
        ),
      ),
    );
  }

  Widget _paymentTile(GtmInvoicePayment p) {
    final (icon, color) = _methodInfo(p.method);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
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
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _ink)),
                Text(_date(p.paidAt),
                    style: const TextStyle(fontSize: 11, color: _muted)),
                if ((p.reference ?? '').isNotEmpty)
                  Text('Réf. ${p.reference}',
                      style: const TextStyle(fontSize: 10.5, color: _muted)),
              ],
            ),
          ),
          Text(_money(p.amount),
              style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                  color: _mint)),
        ],
      ),
    );
  }

  (IconData, Color) _methodInfo(String m) => switch (m) {
        'cash' => (Icons.payments_outlined, _mint),
        'mobile_money' => (Icons.phone_android_rounded, _blue),
        'bank_transfer' => (Icons.account_balance_outlined, _primary),
        'card' => (Icons.credit_card_rounded, _amber),
        _ => (Icons.more_horiz_rounded, _muted),
      };

  String _methodLabel(String m) => switch (m) {
        'cash' => 'Espèces',
        'mobile_money' => 'Mobile Money',
        'bank_transfer' => 'Virement',
        'card' => 'Carte',
        _ => 'Autre',
      };

  // ═════════════════════════════════════════════════════════════
  // STATUS
  // ═════════════════════════════════════════════════════════════
  (String, Color) _status(GtmInvoice inv) {
    if (inv.isOverdue) return ('En retard', _coral);
    return switch (inv.status) {
      GtmInvoiceStatus.draft => ('Brouillon', _muted),
      GtmInvoiceStatus.sent => ('Envoyée', _blue),
      GtmInvoiceStatus.partial => ('Partielle', _amber),
      GtmInvoiceStatus.paid => ('Payée', _mint),
      GtmInvoiceStatus.overdue => ('En retard', _coral),
      GtmInvoiceStatus.cancelled => ('Annulée', _muted),
    };
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final invoiceAsync = ref.watch(gtmDocumentDetailProvider(widget.invoiceId));
    final paymentsAsync =
        ref.watch(gtmInvoicePaymentsProvider(widget.invoiceId));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        title: invoiceAsync.maybeWhen(
          data: (inv) => Text(
            inv == null
                ? 'Aperçu'
                : 'Aperçu ${_typeLabel(inv.type).toLowerCase()}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          orElse: () => const Text('Aperçu',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        actions: [
          if (invoiceAsync.valueOrNull != null)
            PopupMenuButton<String>(
              enabled: !_busy,
              icon: const Icon(Icons.more_vert_rounded),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              onSelected: (v) => _onMenu(
                  v, invoiceAsync.valueOrNull!,
                  paymentsAsync.valueOrNull ?? const []),
              itemBuilder: (_) {
                final inv = invoiceAsync.valueOrNull!;
                return [
                  _menuItem('copy_text', Icons.copy_all_rounded,
                      'Copier le texte', _blue),
                  _menuItem('copy_number', Icons.tag_rounded,
                      'Copier le numéro', _blue),
                  if (inv.customerPhone.isNotEmpty)
                    _menuItem('whatsapp', Icons.chat_outlined,
                        'Envoyer par WhatsApp', _mint),
                  if (inv.customerEmail.isNotEmpty)
                    _menuItem('email', Icons.mail_outline_rounded,
                        'Envoyer par email', _blue),
                  const PopupMenuDivider(),
                  _menuItem('print', Icons.print_outlined,
                      'Imprimer', _primary),
                  _menuItem('share_pdf', Icons.share_outlined,
                      'Partager le PDF', _primary),
                ];
              },
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: invoiceAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _primary),
        ),
        error: (e, _) => _ErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(
              gtmDocumentDetailProvider(widget.invoiceId)),
        ),
        data: (invoice) {
          if (invoice == null) {
            return const Center(child: Text('Document introuvable.'));
          }

          return paymentsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: _primary),
            ),
            error: (e, _) => _ErrorView(
              message: e.toString(),
              onRetry: () => ref.invalidate(
                  gtmInvoicePaymentsProvider(widget.invoiceId)),
            ),
            data: (payments) {
              final pdfData = _buildPdfData(payments);
              return Column(
                children: [
                  _header(invoice, payments),
                  if (_isBusinessMissing()) _businessMissingHint(),
                  Expanded(
                    child: PdfPreview(
                      build: (format) => GtmInvoicePdf.buildBytes(
                        invoice: invoice,
                        business: pdfData,
                      ),
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      canDebug: false,
                      allowPrinting: false,
                      allowSharing: false,
                      pdfFileName: '${invoice.number}.pdf',
                      loadingWidget: const Center(
                        child: CircularProgressIndicator(color: _primary),
                      ),
                      pdfPreviewPageDecoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x18000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: invoiceAsync.maybeWhen(
        data: (inv) {
          if (inv == null) return null;
          final payments = paymentsAsync.valueOrNull ?? const <GtmInvoicePayment>[];
          return FloatingActionButton.extended(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            onPressed: _busy ? null : () => _sharePdf(inv, payments),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.share_rounded, size: 20),
            label: const Text('Partager le PDF',
                style: TextStyle(fontWeight: FontWeight.w800)),
          );
        },
        orElse: () => null,
      ),
    );
  }

  bool _isBusinessMissing() {
    final b = widget.business;
    return b.businessName.trim().isEmpty &&
        b.phone.trim().isEmpty &&
        b.email.trim().isEmpty &&
        b.logoBytes == null;
  }

  Widget _businessMissingHint() => Container(
        margin: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: _amber.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _amber.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, size: 16, color: _amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Informations entreprise non configurées. Le PDF utilisera les valeurs par défaut.',
                style: TextStyle(
                    fontSize: 11.5,
                    color: _amber,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

  Widget _menuItem(String value, IconData icon, String label, Color color) =>
      PopupMenuItem<String>(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Text(label,
                style:
                    TextStyle(color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  void _onMenu(String action, GtmInvoice inv, List<GtmInvoicePayment> payments) {
    switch (action) {
      case 'copy_text':
        _copyText(inv);
        break;
      case 'copy_number':
        _copyNumber(inv);
        break;
      case 'whatsapp':
        _shareWhatsApp(inv);
        break;
      case 'email':
        _shareEmail(inv);
        break;
      case 'print':
        _printPdf(inv, payments);
        break;
      case 'share_pdf':
        _sharePdf(inv, payments);
        break;
    }
  }

  // ═════════════════════════════════════════════════════════════
  // HEADER ENRICHI
  // ═════════════════════════════════════════════════════════════
  Widget _header(GtmInvoice inv, List<GtmInvoicePayment> payments) {
    final status = _status(inv);
    final isQuote = inv.type == GtmDocumentType.quote;
    final isInvoice = inv.type == GtmDocumentType.invoice;
    final progress = inv.total > 0
        ? (inv.amountPaid / inv.total).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isQuote
                        ? Icons.request_quote_outlined
                        : (isInvoice
                            ? Icons.receipt_long_outlined
                            : Icons.receipt_rounded),
                    color: _primary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              inv.number,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: _ink,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: status.$2.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status.$1,
                              style: TextStyle(
                                color: status.$2,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        inv.customerName.isEmpty
                            ? 'Client non renseigné'
                            : inv.customerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'TOTAL',
                      style: TextStyle(
                        fontSize: 9,
                        color: _muted,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _money(inv.total),
                      style: const TextStyle(
                        color: _primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Dates + échéance
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                _metaChip(Icons.event_rounded, _date(inv.issueDate)),
                if (inv.dueDate != null) ...[
                  const SizedBox(width: 8),
                  _metaChip(
                    _dueIcon(inv),
                    _date(inv.dueDate),
                    color: _dueColor(inv),
                  ),
                ],
                const Spacer(),
                if (inv.dueDate != null &&
                    !inv.isFullyPaid &&
                    inv.status != GtmInvoiceStatus.cancelled)
                  _countdownChip(inv),
              ],
            ),
          ),

          // Barre de progression paiement (si facture avec paiements)
          if (isInvoice && inv.amountPaid > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: _line,
                      valueColor: AlwaysStoppedAnimation(
                        inv.isFullyPaid ? _mint : _primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        'Payé : ${_money(inv.amountPaid)}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: _mint,
                            fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Text(
                        'Solde : ${_money(inv.balanceDue)}',
                        style: TextStyle(
                            fontSize: 11,
                            color: inv.isFullyPaid ? _mint : _amber,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Bouton paiements (si au moins un paiement)
          if (payments.isNotEmpty)
            InkWell(
              onTap: () => _showPayments(inv, payments),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: _mint.withValues(alpha: 0.06),
                  border: const Border(top: BorderSide(color: _line)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.payments_outlined,
                        size: 15, color: _mint),
                    const SizedBox(width: 8),
                    Text(
                      '${payments.length} paiement${payments.length > 1 ? 's' : ''}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: _mint,
                          fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    const Text('Voir le détail',
                        style: TextStyle(
                            fontSize: 11,
                            color: _mint,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right_rounded,
                        size: 16, color: _mint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String label, {Color? color}) {
    final c = color ?? _muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: c),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 11.5, color: c, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _countdownChip(GtmInvoice inv) {
    final days = inv.dueDate!.difference(DateTime.now()).inDays;
    late Color color;
    late String text;

    if (days < 0) {
      color = _coral;
      text = 'En retard ${-days}j';
    } else if (days == 0) {
      color = _amber;
      text = "Aujourd'hui";
    } else if (days <= 7) {
      color = _amber;
      text = 'Dans ${days}j';
    } else {
      color = _muted;
      text = 'Dans ${days}j';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 10.5, color: color, fontWeight: FontWeight.w800),
      ),
    );
  }

  IconData _dueIcon(GtmInvoice inv) {
    final days = inv.dueDate!.difference(DateTime.now()).inDays;
    if (inv.isFullyPaid || inv.status == GtmInvoiceStatus.cancelled) {
      return Icons.event_available_rounded;
    }
    if (days < 0) return Icons.warning_amber_rounded;
    return Icons.schedule_rounded;
  }

  Color _dueColor(GtmInvoice inv) {
    if (inv.isFullyPaid || inv.status == GtmInvoiceStatus.cancelled) {
      return _muted;
    }
    final days = inv.dueDate!.difference(DateTime.now()).inDays;
    if (days < 0) return _coral;
    if (days <= 7) return _amber;
    return _muted;
  }
}

// ═══════════════════════════════════════════════════════════════
// ERROR VIEW
// ═══════════════════════════════════════════════════════════════
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Colors.redAccent, size: 42),
            const SizedBox(height: 12),
            const Text('Impossible de charger le document',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF766F8A), fontSize: 11)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}
