import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_core.dart';
import '../billing_routes.dart';
import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

/// Billing Dashboard — 100% backend-driven.
class BillingHomePage extends ConsumerStatefulWidget {
  const BillingHomePage({super.key, this.companyId});

  final String? companyId;

  @override
  ConsumerState<BillingHomePage> createState() => _BillingHomePageState();
}

class _BillingHomePageState extends ConsumerState<BillingHomePage> {
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await ref.read(billingNotifierProvider.notifier).refreshAll();
    } catch (_) {
      // erreur affichée via state.errorMessage
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(billingNotifierProvider);
    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text('Facturation', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refreshing ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: BillingColors.deepBlue)),
        error: (e, _) => Center(
          child: TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Chargement impossible. Réessayer'),
          ),
        ),
        data: (state) => _content(state),
      ),
    );
  }

  Widget _content(BillingState state) {
    final sub = state.subscription;
    final dash = state.dashboard;
    final currency = state.currency;
    final planCode = sub?.planCode ?? BillingPlan.free;
    final status = sub?.status ?? 'inactive';

    return RefreshIndicator(
      color: BillingColors.deepBlue,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.errorMessage != null)
                    BillingErrorBanner(message: state.errorMessage!, onRetry: _load),

                  // ---- Plan actuel ----
                  BillingCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: BillingColors.deepBlue.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.workspace_premium_outlined,
                                  color: BillingColors.deepBlue),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Plan actuel',
                                      style: TextStyle(
                                          fontSize: 12, color: BillingColors.soft)),
                                  Text(planCode,
                                      style: const TextStyle(
                                          fontSize: 19, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                            BillingStatusChip(status: status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          planCode == BillingPlan.free
                              ? 'Offre gratuite — passez à une offre payante pour débloquer plus de quotas.'
                              : '${BillingFormat.money(sub?.amountMinor ?? 0, sub?.currency ?? currency)} / ${sub?.billingInterval == 'yearly' ? 'an' : 'mois'} · échéance ${BillingFormat.date(sub?.currentPeriodEnd)}',
                          style: const TextStyle(fontSize: 13, color: BillingColors.soft),
                        ),
                        if (sub != null &&
                            SubscriptionStatus.requiresAttention(sub.status)) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: BillingColors.pendingBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Action requise : votre abonnement nécessite un renouvellement ou une régularisation.',
                              style: TextStyle(fontSize: 12, color: BillingColors.pending),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: BillingPrimaryButton(
                                label: planCode == BillingPlan.free
                                    ? 'Choisir un plan'
                                    : 'Changer de plan',
                                icon: Icons.upgrade_rounded,
                                onPressed: () => context.go(BillingRoutes.plans),
                              ),
                            ),
                            if (sub != null && planCode != BillingPlan.free) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(52),
                                    foregroundColor: BillingColors.deepBlue,
                                    side: const BorderSide(color: BillingColors.line),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14)),
                                  ),
                                  onPressed: () => context.go(BillingRoutes.management),
                                  child: const Text('Gérer',
                                      style: TextStyle(fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  // ---- KPIs ----
                  const SizedBox(height: 10),
                  BillingCard(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    child: Row(
                      children: [
                        _kpi(BillingFormat.money(_num(dash['total_paid']), currency), 'Payé'),
                        _kpi(BillingFormat.money(_num(dash['outstanding_amount']), currency), 'À régler'),
                        _kpi(BillingFormat.money(_num(dash['available_credits']), currency), 'Crédits'),
                        _kpi('${state.invoices.length}', 'Factures'),
                      ],
                    ),
                  ),

                  // ---- Raccourcis ----
                  const SizedBox(height: 10),
                  BillingCard(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _shortcut(Icons.receipt_long_outlined, 'Factures',
                            () => context.go(BillingRoutes.invoices)),
                        _shortcut(Icons.history_rounded, 'Historique',
                            () => context.go(BillingRoutes.history)),
                        _shortcut(Icons.credit_card_outlined, 'Moyens',
                            () => context.go(BillingRoutes.methods)),
                        _shortcut(Icons.manage_accounts_outlined, 'Abonnement',
                            () => context.go(BillingRoutes.management)),
                      ],
                    ),
                  ),

                  // ---- Consommation ----
                  BillingSection(
                    title: 'Consommation',
                    child: BillingCard(
                      child: state.usage.isEmpty
                          ? const BillingEmpty(label: 'Aucun quota à afficher')
                          : Column(
                              children: [
                                for (final u in state.usage.take(6)) _usageRow(u),
                              ],
                            ),
                    ),
                  ),

                  // ---- Paiements récents ----
                  BillingSection(
                    title: 'Paiements récents',
                    action: TextButton(
                      onPressed: () => context.go(BillingRoutes.history),
                      child: const Text('Tout voir'),
                    ),
                    child: BillingCard(
                      child: state.transactions.isEmpty
                          ? const BillingEmpty(label: 'Aucune transaction')
                          : Column(
                              children: [
                                for (final t in state.transactions.take(3))
                                  _txRow(t, currency),
                              ],
                            ),
                    ),
                  ),

                  // ---- Factures récentes ----
                  BillingSection(
                    title: 'Factures récentes',
                    action: TextButton(
                      onPressed: () => context.go(BillingRoutes.invoices),
                      child: const Text('Tout voir'),
                    ),
                    child: BillingCard(
                      child: state.invoices.isEmpty
                          ? const BillingEmpty(label: 'Aucune facture')
                          : Column(
                              children: [
                                for (final i in state.invoices.take(3))
                                  _invoiceRow(i),
                              ],
                            ),
                    ),
                  ),

                  // ---- Événements ----
                  if (state.events.isNotEmpty)
                    BillingSection(
                      title: 'Historique des événements',
                      child: BillingCard(
                        child: Column(
                          children: [
                            for (final e in state.events.take(5))
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    const Icon(Icons.timeline_rounded,
                                        size: 16, color: BillingColors.soft),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        e['event_type']?.toString() ?? '',
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    Text(
                                      BillingFormat.date(
                                          DateTime.tryParse(e['created_at']?.toString() ?? '')),
                                      style: const TextStyle(
                                          fontSize: 11.5, color: BillingColors.soft),
                                    ),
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
    );
  }

  num _num(dynamic v) {
    if (v is num) return v;
    return num.tryParse(v?.toString() ?? '') ?? 0;
  }

  Widget _kpi(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontSize: 11.5, color: BillingColors.soft)),
        ],
      ),
    );
  }

  Widget _shortcut(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          children: [
            Icon(icon, color: BillingColors.deepBlue, size: 24),
            const SizedBox(height: 5),
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _usageRow(Map<String, dynamic> u) {
    final used = _num(u['used_quantity']);
    final limit = u['limit_quantity'] == null ? null : _num(u['limit_quantity']);
    final pct = limit == null || limit == 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(u['feature_key']?.toString() ?? '',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Text(
                limit == null ? '$used · illimité' : '$used / $limit',
                style: const TextStyle(fontSize: 12, color: BillingColors.soft),
              ),
            ],
          ),
          if (limit != null) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 5,
                backgroundColor: BillingColors.line,
                color: pct >= 1 ? BillingColors.danger : BillingColors.gold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _txRow(Map<String, dynamic> t, String fallbackCurrency) {
    final status = t['status']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t['description']?.toString() ?? t['transaction_type']?.toString() ?? 'Transaction',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  BillingFormat.dateTime(DateTime.tryParse(t['created_at']?.toString() ?? '')),
                  style: const TextStyle(fontSize: 11.5, color: BillingColors.soft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            BillingFormat.money(_num(t['amount_minor']), t['currency']?.toString() ?? fallbackCurrency),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(width: 8),
          BillingStatusChip(status: status, compact: true),
        ],
      ),
    );
  }

  Widget _invoiceRow(Map<String, dynamic> i) {
    return InkWell(
      onTap: () => context.go(BillingRoutes.invoiceDetailPath(i['id'].toString())),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(i['invoice_number']?.toString() ?? '',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            Text(
              BillingFormat.money(_num(i['total_amount_minor']), i['currency']?.toString() ?? ''),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            BillingStatusChip(status: i['status']?.toString() ?? '', compact: true),
          ],
        ),
      ),
    );
  }
}
