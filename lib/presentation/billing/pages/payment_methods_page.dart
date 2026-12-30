import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../billing_core.dart';
import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

class PaymentMethodsPage extends ConsumerStatefulWidget {
  const PaymentMethodsPage({super.key});

  @override
  ConsumerState<PaymentMethodsPage> createState() => _PaymentMethodsPageState();
}

class _PaymentMethodsPageState extends ConsumerState<PaymentMethodsPage> {
  bool _busy = false;

  Future<void> _add() async {
    final phoneCtrl = TextEditingController();
    final labelCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajouter un numéro Mobile Money'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(labelText: 'Libellé (ex : Airtel personnel)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]'))],
              decoration: const InputDecoration(labelText: 'Numéro (+243…)', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BillingColors.deepBlue),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final phone = phoneCtrl.text.replaceAll(RegExp(r'[\s()-]'), '');
    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(phone)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Numéro invalide.'), backgroundColor: BillingColors.danger),
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(billingNotifierProvider.notifier).addPaymentMethod(
            type: BillingPaymentMethod.mobileMoney,
            displayName: labelCtrl.text.trim().isEmpty ? 'Mobile Money' : labelCtrl.text.trim(),
            phoneNumber: phone,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Moyen de paiement enregistré.')));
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
    final methods = state.paymentMethods;

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text('Moyens de paiement', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const BillingCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, color: BillingColors.gold),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Les données de carte ne transitent jamais par l’application : saisie sur la page '
                    'sécurisée CinetPay. Les numéros Mobile Money enregistrés servent de pré-remplissage.',
                    style: TextStyle(fontSize: 12.5, color: BillingColors.soft),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const BillingCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.phone_android, color: BillingColors.deepBlue),
              title: Text('Mobile Money', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Opérateur choisi sur la page CinetPay (Orange, Airtel, M-Pesa… selon pays).',
                  style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 8),
          const BillingCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.credit_card, color: BillingColors.deepBlue),
              title: Text('Carte bancaire', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Visa / Mastercard via la page sécurisée CinetPay.', style: TextStyle(fontSize: 12)),
            ),
          ),
          BillingSection(
            title: 'Mes numéros enregistrés',
            child: methods.isEmpty
                ? const BillingCard(child: BillingEmpty(label: 'Aucun numéro enregistré'))
                : Column(
                    children: [
                      for (final m in methods)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: BillingCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(m.isCard ? Icons.credit_card : Icons.phone_android,
                                    color: BillingColors.deepBlue),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.displayName ?? m.type,
                                          style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(m.maskedNumber ?? m.phoneNumber ?? '',
                                          style: const TextStyle(fontSize: 12, color: BillingColors.soft)),
                                    ],
                                  ),
                                ),
                                if (m.isDefault) const BillingStatusChip(status: 'active', compact: true),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
