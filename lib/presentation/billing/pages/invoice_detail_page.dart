import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_core.dart';
import '../billing_routes.dart';
import '../providers/billing_provider.dart';
import '../services/invoice_pdf_service.dart';
import '../widgets/billing_theme.dart';

class InvoiceDetailPage extends ConsumerStatefulWidget {
  const InvoiceDetailPage({super.key, required this.invoiceId});
  final String invoiceId;

  @override
  ConsumerState<InvoiceDetailPage> createState() => _InvoiceDetailPageState();
}

class _InvoiceDetailPageState extends ConsumerState<InvoiceDetailPage> {
  Map<String, dynamic>? _inv;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  num _n(dynamic v) => v is num ? v : num.tryParse(v?.toString() ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final inv = await ref.read(billingNotifierProvider.notifier).loadInvoice(widget.invoiceId);
      if (mounted) setState(() => _inv = inv);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pdf({required bool receipt}) async {
    setState(() => _busy = true);
    try {
      await InvoicePdfService().openPdf(
        invoiceId: widget.invoiceId,
        filename: '${receipt ? 'RECU' : 'FACTURE'}-${_inv?['invoice_number'] ?? widget.invoiceId}.pdf',
        receipt: receipt,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: BillingColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = _inv;
    final currency = inv?['currency']?.toString() ?? '';
    final status = inv?['status']?.toString() ?? '';
    final total = _n(inv?['total_amount_minor']);
    final paid = _n(inv?['paid_amount_minor']);
    final remaining = (total - paid).clamp(0, total);
    final payable = BillingInvoiceStatus.getIsPayable(status) && remaining > 0;

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: Text(inv?['invoice_number']?.toString() ?? 'Facture',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (inv != null)
            IconButton(
              tooltip: 'PDF',
              onPressed: _busy ? null : () => _pdf(receipt: false),
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: BillingColors.deepBlue))
          : _error != null
              ? Center(child: BillingErrorBanner(message: _error!, onRetry: _load))
              : inv == null
                  ? const Center(child: BillingEmpty(label: 'Facture introuvable'))
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 720),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                BillingCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(inv['description']?.toString() ?? 'Facture',
                                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                          ),
                                          BillingStatusChip(status: status),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      _row('Émise le', BillingFormat.date(DateTime.tryParse(inv['issued_at']?.toString() ?? ''))),
                                      _row('Échéance', BillingFormat.date(DateTime.tryParse(inv['due_at']?.toString() ?? ''))),
                                      if (inv['paid_at'] != null)
                                        _row('Payée le', BillingFormat.date(DateTime.tryParse(inv['paid_at'].toString()))),
                                      _row('Devise', currency),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                BillingCard(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Détail', style: TextStyle(fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 8),
                                      for (final l in (inv['lines'] as List? ?? []))
                                        _line((l as Map)['description']?.toString() ?? '',
                                            _n(l['amount_minor']), currency, qty: _n(l['quantity'])),
                                      for (final d in (inv['discounts'] as List? ?? []))
                                        _line('− ${(d as Map)['label'] ?? 'Remise'}',
                                            _n(d['amount_minor']), currency, negative: true),
                                      for (final t in (inv['taxes'] as List? ?? []))
                                        _line('${(t as Map)['label'] ?? 'Taxe'} (${t['rate_percent'] ?? 0}%)',
                                            _n(t['amount_minor']), currency),
                                      const Divider(height: 22),
                                      _row('Sous-total', BillingFormat.money(_n(inv['subtotal_minor']), currency)),
                                      _row('Remises', BillingFormat.money(_n(inv['discount_amount_minor']), currency)),
                                      _row('Taxes', BillingFormat.money(_n(inv['tax_amount_minor']), currency)),
                                      _row('TOTAL', BillingFormat.money(total, currency), bold: true),
                                      _row('Payé', BillingFormat.money(paid, currency)),
                                      _row('Reste à payer', BillingFormat.money(remaining, currency), bold: true),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (payable)
                                  BillingPrimaryButton(
                                    label: 'Payer ${BillingFormat.money(remaining, currency)}',
                                    icon: Icons.lock_outline,
                                    onPressed: () => context.go('${BillingRoutes.checkout}?invoice_id=${widget.invoiceId}'),
                                  ),
                                if (status == 'paid')
                                  BillingPrimaryButton(
                                    gold: true,
                                    label: 'Télécharger le reçu',
                                    icon: Icons.verified_outlined,
                                    busy: _busy,
                                    onPressed: () => _pdf(receipt: true),
                                  ),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _busy ? null : () => _pdf(receipt: false),
                                  icon: const Icon(Icons.download_outlined),
                                  label: const Text('Télécharger la facture (PDF)'),
                                ),
                                const SizedBox(height: 18),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }

  Widget _row(String l, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l, style: const TextStyle(fontSize: 13, color: BillingColors.soft)),
          Text(v, style: TextStyle(fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _line(String label, num amount, String currency, {num qty = 1, bool negative = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(qty > 1 ? '$label × $qty' : label, style: const TextStyle(fontSize: 13))),
          Text(
            '${negative ? '− ' : ''}${BillingFormat.money(amount, currency)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: negative ? BillingColors.success : BillingColors.text,
            ),
          ),
        ],
      ),
    );
  }
} 
