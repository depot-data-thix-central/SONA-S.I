import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_core.dart';
import '../billing_routes.dart';
import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

class SubscriptionManagementPage extends ConsumerStatefulWidget {
  const SubscriptionManagementPage({super.key});

  @override
  ConsumerState<SubscriptionManagementPage> createState() => _SubscriptionManagementPageState();
}

class _SubscriptionManagementPageState extends ConsumerState<SubscriptionManagementPage> {
  bool _busy = false;

  Future<void> _renew() async {
    final sub = ref.read(billingSubscriptionProvider);
    if (sub == null) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(billingNotifierProvider.notifier).renewSubscription(sub.id);
      if (!mounted) return;
      final invoiceId = r['invoice_id']?.toString();
      if (invoiceId != null && invoiceId.isNotEmpty) {
        context.go('${BillingRoutes.checkout}?invoice_id=$invoiceId');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Renouvellement enregistré.')),
        );
      }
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

  Future<void> _cancel() async {
    final sub = ref.read(billingSubscriptionProvider);
    if (sub == null) return;
    final reasonCtrl = TextEditingController();
    bool immediate = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Annuler l’abonnement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Motif (obligatoire)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: immediate,
                onChanged: (v) => setDialog(() => immediate = v ?? false),
                title: const Text('Annulation immédiate', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Sinon : accès conservé jusqu’à la fin de la période payée.',
                    style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Retour')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: BillingColors.danger),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer l’annulation'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(billingNotifierProvider.notifier).cancelSubscription(
            subscriptionId: sub.id,
            reason: reasonCtrl.text.trim(),
            immediately: immediate,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Annulation enregistrée.')));
      }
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
    final state = ref.watch(billingProvider).valueOrNull ?? const BillingState();
    final sub = state.subscription;

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text('Gérer mon abonnement', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: sub == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BillingEmpty(label: 'Aucun abonnement actif'),
                      BillingPrimaryButton(
                        label: 'Choisir une offre',
                        onPressed: () => context.go(BillingRoutes.plans),
                      ),
                    ],
                  ),
                ),
              )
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
                                      child: Text(sub.planCode,
                                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                                    ),
                                    BillingStatusChip(status: sub.status),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _row('Formule', sub.billingInterval == 'yearly' ? 'Annuelle' : 'Mensuelle'),
                                _row('Montant', BillingFormat.money(sub.amountMinor, sub.currency)),
                                _row('Début', BillingFormat.date(sub.startedAt)),
                                _row('Fin de période', BillingFormat.date(sub.currentPeriodEnd)),
                                _row('Prochaine échéance', BillingFormat.date(sub.nextBillingDate)),
                                if (sub.gracePeriodEndsAt != null)
                                  _row('Fin de grâce', BillingFormat.date(sub.gracePeriodEndsAt)),
                                _row('Renouvellement', sub.manualRenewal ? 'Manuel' : 'Automatique'),
                                if (sub.cancelAtPeriodEnd) _row('Annulation', 'Programmée en fin de période'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (sub.status == SubscriptionStatus.gracePeriod)
                            BillingCard(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  const Icon(Icons.hourglass_bottom, color: BillingColors.pending),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Période de grâce : accès maintenu jusqu’au '
                                      '${BillingFormat.date(sub.gracePeriodEndsAt)}. Renouvelez pour éviter la suspension.',
                                      style: const TextStyle(fontSize: 12.5, color: BillingColors.pending),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          if (sub.canRenew)
                            BillingPrimaryButton(
                              label: 'Renouveler maintenant',
                              icon: Icons.autorenew_rounded,
                              busy: _busy,
                              onPressed: _renew,
                            ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => context.go(BillingRoutes.plans),
                            icon: const Icon(Icons.swap_vert_rounded),
                            label: const Text('Changer de formule (upgrade / downgrade)'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => context.go(BillingRoutes.methods),
                            icon: const Icon(Icons.credit_card_outlined),
                            label: const Text('Mes moyens de paiement'),
                          ),
                          const SizedBox(height: 8),
                          if (sub.canCancel)
                            TextButton.icon(
                              onPressed: _busy ? null : _cancel,
                              icon: const Icon(Icons.cancel_outlined, size: 18),
                              label: const Text('Annuler l’abonnement'),
                              style: TextButton.styleFrom(foregroundColor: BillingColors.danger),
                            ),
                          BillingSection(
                            title: 'Historique de l’abonnement',
                            child: BillingCard(
                              child: state.subscriptionHistory.isEmpty
                                  ? const BillingEmpty(label: 'Aucun historique')
                                  : Column(
                                      children: [
                                        for (final h in state.subscriptionHistory.take(10))
                                          Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 6),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text('${h.planCode} · ${h.billingInterval}',
                                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                                ),
                                                BillingStatusChip(status: h.status, compact: true),
                                                const SizedBox(width: 8),
                                                Text(BillingFormat.date(h.createdAt),
                                                    style: const TextStyle(fontSize: 11, color: BillingColors.soft)),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _row(String l, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l, style: const TextStyle(fontSize: 13, color: BillingColors.soft)),
          Flexible(
            child: Text(v, textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
