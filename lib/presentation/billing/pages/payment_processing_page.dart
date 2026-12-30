import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../billing_routes.dart';
import '../services/payment_service.dart';
import '../services/payment_verification_controller.dart';
import '../widgets/billing_theme.dart';

/// Polling backend uniquement. SUCCESS jamais avant confirmation serveur.
class PaymentProcessingPage extends ConsumerStatefulWidget {
  const PaymentProcessingPage({super.key, required this.paymentId, this.paymentUrl});
  final String paymentId;
  final String? paymentUrl;

  @override
  ConsumerState<PaymentProcessingPage> createState() => _PaymentProcessingPageState();
}

class _PaymentProcessingPageState extends ConsumerState<PaymentProcessingPage> {
  late final PaymentVerificationController _controller;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _controller = PaymentVerificationController(
      verify: () async {
        final r = await PaymentService().verifyPayment(paymentId: widget.paymentId);
        return r.status.name;
      },
    );
    _controller.phases.listen((p) {
      if (!mounted) return;
      switch (p) {
        case VerificationPhase.succeeded:
          context.go(BillingRoutes.resultPath('success', widget.paymentId));
        case VerificationPhase.failed:
          context.go(BillingRoutes.resultPath('failed', widget.paymentId));
        case VerificationPhase.cancelled:
          context.go(BillingRoutes.resultPath('cancelled', widget.paymentId));
        case VerificationPhase.expired:
          context.go(BillingRoutes.resultPath('expired', widget.paymentId));
        case VerificationPhase.pendingTimeout:
          context.go(BillingRoutes.resultPath('pending', widget.paymentId));
        case VerificationPhase.verifying:
          break;
      }
    });
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      await PaymentService().cancelPayment(paymentId: widget.paymentId);
      if (mounted) context.go(BillingRoutes.resultPath('cancelled', widget.paymentId));
    } catch (e) {
      if (mounted) {
        setState(() => _cancelling = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: BillingColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: const Text('Paiement en cours', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: BillingColors.deepBlue),
                const SizedBox(height: 22),
                const Text('Vérification du paiement auprès du serveur…',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('Référence : ${widget.paymentId}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: BillingColors.soft)),
                const SizedBox(height: 14),
                const Text(
                  'Le paiement n’est confirmé que par le serveur (CinetPay). '
                  'Ne fermez pas cette page pendant la vérification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: BillingColors.soft),
                ),
                const SizedBox(height: 24),
                if (widget.paymentUrl != null && widget.paymentUrl!.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(widget.paymentUrl!),
                        mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Rouvrir la page de paiement'),
                  ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _cancelling ? null : _cancel,
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(_cancelling ? 'Annulation…' : 'Annuler cette tentative'),
                  style: TextButton.styleFrom(foregroundColor: BillingColors.danger),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
