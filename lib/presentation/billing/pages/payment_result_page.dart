import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_routes.dart';
import '../providers/billing_provider.dart';
import '../services/invoice_pdf_service.dart';
import '../widgets/billing_theme.dart';

enum PaymentResultKind { success, failed, pending, cancelled, expired }

abstract final class PaymentResultKindX {
  static PaymentResultKind fromString(String s) {
    switch (s) {
      case 'success':
        return PaymentResultKind.success;
      case 'failed':
        return PaymentResultKind.failed;
      case 'cancelled':
        return PaymentResultKind.cancelled;
      case 'expired':
        return PaymentResultKind.expired;
      default:
        return PaymentResultKind.pending;
    }
  }
}

class PaymentResultPage extends ConsumerStatefulWidget {
  const PaymentResultPage({super.key, required this.kind, required this.paymentId, this.invoiceId});
  final PaymentResultKind kind;
  final String paymentId;
  final String? invoiceId;

  @override
  ConsumerState<PaymentResultPage> createState() => _PaymentResultPageState();
}

class _PaymentResultPageState extends ConsumerState<PaymentResultPage> {
  bool _pdfBusy = false;
  String? _resolvedInvoiceId;

  @override
  void initState() {
    super.initState();
    _resolvedInvoiceId = widget.invoiceId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(billingNotifierProvider.notifier).refreshPayments();
        if (_resolvedInvoiceId == null && mounted) {
          final state = ref.read(billingProvider).valueOrNull;
          final tx = (state?.transactions ?? [])
              .where((t) => t['payment_attempt_id'] == widget.paymentId)
              .toList();
          if (tx.isNotEmpty && mounted) {
            setState(() => _resolvedInvoiceId = tx.first['invoice_id']?.toString());
          }
        }
      } catch (_) {}
    });
  }

  Future<void> _pdf({required bool receipt}) async {
    final id = _resolvedInvoiceId;
    if (id == null) return;
    setState(() => _pdfBusy = true);
    try {
      await InvoicePdfService().openPdf(
        invoiceId: id,
        filename: '${receipt ? 'RECU' : 'FACTURE'}-$id.pdf',
        receipt: receipt,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: BillingColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (color, bg, icon, title, msg) = switch (widget.kind) {
      PaymentResultKind.success => (
          BillingColors.success, BillingColors.successBg, Icons.check_circle_rounded,
          'Paiement confirmé',
          'Votre paiement a été vérifié et confirmé par le serveur. Votre abonnement est actif.'),
      PaymentResultKind.failed => (
          BillingColors.danger, BillingColors.dangerBg, Icons.cancel_rounded,
          'Paiement refusé',
          'Le paiement a échoué. Aucun montant n’a été validé. Vous pouvez réessayer.'),
      PaymentResultKind.pending => (
          BillingColors.pending, BillingColors.pendingBg, Icons.hourglass_top_rounded,
          'Paiement en attente',
          'La confirmation est en cours côté serveur. Le statut sera mis à jour automatiquement.'),
      PaymentResultKind.cancelled => (
          BillingColors.danger, BillingColors.dangerBg, Icons.block_rounded,
          'Paiement annulé',
          'La tentative de paiement a été annulée. Aucun débit n’a été confirmé.'),
      PaymentResultKind.expired => (
          BillingColors.danger, BillingColors.dangerBg, Icons.timer_off_rounded,
          'Paiement expiré',
          'Le délai de paiement est dépassé. Relancez une souscription si nécessaire.'),
    };

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: const Text('Résultat du paiement', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Column(
                  children: [
                    Icon(icon, size: 68, color: color),
                    const SizedBox(height: 14),
                    Text(title, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: color)),
                    const SizedBox(height: 10),
                    Text(msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5)),
                    const SizedBox(height: 6),
                    Text('Réf. ${widget.paymentId}',
                        style: const TextStyle(fontSize: 11, color: BillingColors.soft)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (widget.kind == PaymentResultKind.success) ...[
                BillingPrimaryButton(
                  label: 'Voir ma facture / mon reçu',
                  icon: Icons.receipt_long_outlined,
                  busy: _pdfBusy,
                  onPressed: _resolvedInvoiceId == null
                      ? () => context.go(BillingRoutes.invoices)
                      : () => context.go(BillingRoutes.invoiceDetailPath(_resolvedInvoiceId!)),
                ),
                const SizedBox(height: 8),
                if (_resolvedInvoiceId != null)
                  OutlinedButton.icon(
                    onPressed: _pdfBusy ? null : () => _pdf(receipt: true),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Télécharger le reçu'),
                  ),
              ],
              if (widget.kind == PaymentResultKind.failed || widget.kind == PaymentResultKind.expired)
                BillingPrimaryButton(
                  label: 'Réessayer',
                  icon: Icons.refresh_rounded,
                  onPressed: () => context.go(BillingRoutes.plans),
                ),
              if (widget.kind == PaymentResultKind.pending)
                BillingPrimaryButton(
                  gold: true,
                  label: 'Revérifier maintenant',
                  icon: Icons.sync_rounded,
                  onPressed: () => context.go(BillingRoutes.processingPath(widget.paymentId)),
                ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => context.go(BillingRoutes.home),
                child: const Text('Retour à la facturation'),
              ),
              TextButton(
                onPressed: () => context.go(BillingRoutes.history),
                child: const Text('Voir l’historique des transactions'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
