// lib/presentation/billing/pages/billing_home_page.dart
// SONA S.I — Facturation. Les montants, droits et statuts viennent du backend :
// cette page n'active jamais un abonnement et ne valide jamais un paiement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_routes.dart';
import '../providers/billing_provider.dart';

const _bg = Color(0xFFFBFAFF);
const _ink = Color(0xFF221B35);
const _soft = Color(0xFF766F8A);
const _line = Color(0xFFEDEAF6);
const _iris = Color(0xFF6C4CF1);
const _mint = Color(0xFF0FAF8F);
const _amber = Color(0xFFE8833A);
const _coral = Color(0xFFFF6B6B);

const _plans = [
  ('free', 'FREE', '1 projet au total'),
  ('business', 'BUSINESS', '2 projets par mois'),
  ('pro', 'PRO', '1 projet par semaine'),
  ('enterprise', 'ENTERPRISE', '5 projets par semaine'),
];

TextStyle _ts(double size, {Color c = _ink, FontWeight w = FontWeight.w400}) =>
    TextStyle(fontSize: size, color: c, fontWeight: w);

Map<String, dynamic> _map(dynamic v) {
  if (v == null) return const {};
  if (v is Map) return Map<String, dynamic>.from(v);
  try {
    return Map<String, dynamic>.from(v.toJson() as Map);
  } catch (_) {
    return const {};
  }
}

String _str(Map<String, dynamic> m, String key, [String fallback = '—']) {
  final s = (m[key] ?? '').toString().trim();
  return s.isEmpty ? fallback : s;
}

num? _num(Map<String, dynamic> m, String key) {
  final v = m[key];
  return v is num ? v : num.tryParse('$v');
}

String _money(num? amount, String currency) =>
    amount == null ? '—' : '${amount.toStringAsFixed(2)} $currency';

String _date(dynamic v) {
  final d = v is DateTime ? v : DateTime.tryParse('$v');
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/'
      '${l.month.toString().padLeft(2, '0')}/${l.year}';
}

(String, Color) _status(String s) => switch (s.toLowerCase()) {
      'active' => ('Actif', _mint),
      'trialing' => ('Essai', _amber),
      'past_due' => ('En retard', _amber),
      'pending' => ('En attente', _amber),
      'processing' => ('En traitement', _amber),
      'paid' || 'success' || 'succeeded' || 'completed' => ('Payé', _mint),
      'failed' => ('Échec', _coral),
      'unpaid' => ('Non payé', _coral),
      'expired' => ('Expiré', _coral),
      'suspended' => ('Suspendu', _coral),
      'cancelled' || 'canceled' => ('Annulé', _coral),
      'inactive' => ('Inactif', _soft),
      _ => (s, _soft),
    };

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
      await ref.read(billingNotifierProvider.notifier).loadBilling();
    } catch (e) {
      debugPrint('billing: $e');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  // ── Feuilles ──────────────────────────────────────────────

  void _sheet(String title, List<Widget> Function(BuildContext) children) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 720),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(title, style: _ts(15, w: FontWeight.w800)),
            const SizedBox(height: 8),
            ...children(ctx),
          ],
        ),
      ),
    );
  }

  void _openPlans(String current) => _sheet('Nos offres', (ctx) => [
        for (final p in _plans)
          _row(
            Icons.workspace_premium_outlined,
            p.$2,
            p.$3,
            p.$1 == current
                ? _chip('Actuelle', _mint)
                : p.$1 == 'free'
                    ? null
                    : FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _iris,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.push(BillingRoutes.plans);
                        },
                        child: Text('Choisir', style: _ts(11.5, c: Colors.white)),
                      ),
          ),
      ]);

  List<Widget> _transactions(BillingState s, {int? limit}) {
    if (s.transactions.isEmpty) return [_empty('Aucun paiement')];
    final list = s.transactions.map(_map);
    return [
      for (final t in limit == null ? list : list.take(limit))
        _row(
          Icons.payments_outlined,
          _str(t, 'reference', _str(t, 'id', 'Transaction')),
          '${_date(t['created_at'])} · ${_status(_str(t, 'status', 'inactive')).$1}',
          Text(_money(_num(t, 'amount'), _str(t, 'currency', 'USD')),
              style: _ts(12, w: FontWeight.w800)),
        ),
    ];
  }

  List<Widget> _invoices(BillingState s, {int? limit}) {
    if (s.invoices.isEmpty) return [_empty('Aucune facture')];
    final list = s.invoices.map(_map);
    return [
      for (final i in limit == null ? list : list.take(limit))
        _row(
          Icons.description_outlined,
          _str(i, 'invoice_number', _str(i, 'id', 'Facture')),
          _status(_str(i, 'status', 'inactive')).$1,
          Text(_money(_num(i, 'total_amount'), _str(i, 'currency', 'USD')),
              style: _ts(12, w: FontWeight.w800)),
        ),
    ];
  }

  // ── Page ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final billing = ref.watch(billingNotifierProvider);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _ink,
        toolbarHeight: 54,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SONA S.I', style: _ts(9.5, c: _iris, w: FontWeight.w800)),
            Text('Facturation', style: _ts(14, w: FontWeight.w700)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refreshing ? null : _load,
            icon: _refreshing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _iris),
                  )
                : const Icon(Icons.refresh_rounded, size: 20, color: _iris),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: billing.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: _iris)),
        error: (e, _) => Center(
          child: TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Chargement impossible. Réessayer'),
          ),
        ),
        data: _content,
      ),
    );
  }

  Widget _content(BillingState state) {
    final sub = _map(state.subscription);
    final account = _map(state.billingAccount);
    final dash = _map(state.dashboard);

    final code = _str(sub, 'plan_code', 'free').toLowerCase();
    final planName = _str(sub, 'plan_name', code.toUpperCase());
    final status = _status(_str(sub, 'status', 'inactive'));
    final currency = _str(sub, 'currency', 'USD');
    final amount = _num(sub, 'amount');
    final end = sub['current_period_end'] ?? sub['next_billing_date'];
    final dashCurrency = _str(dash, 'currency', currency);
    final usage = state.entitlements.map(_map).take(6).toList();

    return RefreshIndicator(
      color: _iris,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.errorMessage != null) ...[
                    Text(state.errorMessage!, style: _ts(12, c: _coral)),
                    const SizedBox(height: 8),
                  ],
                  _card(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(planName,
                                  style: _ts(18, w: FontWeight.w800)),
                            ),
                            _chip(status.$1, status.$2),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          code == 'free'
                              ? 'Offre gratuite'
                              : '${_money(amount, currency)} · échéance ${_date(end)}',
                          style: _ts(12, c: _soft),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: _iris),
                          onPressed: () => _openPlans(code),
                          child: Text(code == 'free'
                              ? 'Choisir un plan'
                              : 'Changer de plan'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _card(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        _kpi(_money(_num(dash, 'total_paid'), dashCurrency),
                            'Payé'),
                        _kpi(
                            _money(_num(dash, 'outstanding_amount'),
                                dashCurrency),
                            'À régler'),
                        _kpi(
                            _money(_num(dash, 'available_credits'),
                                dashCurrency),
                            'Crédits'),
                        _kpi('${state.invoices.length}', 'Factures'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _card(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        _round(Icons.workspace_premium_outlined, 'Offres',
                            () => _openPlans(code)),
                        _round(
                            Icons.receipt_long_outlined,
                            'Factures',
                            () => _sheet(
                                'Mes factures', (_) => _invoices(state))),
                        _round(
                            Icons.history_rounded,
                            'Historique',
                            () => _sheet('Historique des paiements',
                                (_) => _transactions(state))),
                        _round(
                            Icons.account_balance_wallet_outlined,
                            'Crédits',
                            () => _sheet('Mes crédits', (_) => [
                                  _row(
                                    Icons.account_balance_wallet_outlined,
                                    'Solde disponible',
                                    null,
                                    Text(
                                        _money(_num(dash, 'available_credits'),
                                            dashCurrency),
                                        style: _ts(13, w: FontWeight.w800)),
                                  ),
                                ])),
                      ],
                    ),
                  ),
                  _title('Consommation'),
                  _card(
                    child: Column(
                      children: [
                        if (usage.isEmpty) _empty('Aucun quota à afficher'),
                        for (final u in usage) _usage(u),
                      ],
                    ),
                  ),
                  _title('Paiements récents'),
                  _card(
                      child:
                          Column(children: _transactions(state, limit: 3))),
                  _title('Factures récentes'),
                  _card(child: Column(children: _invoices(state, limit: 3))),
                  _title('Compte de facturation'),
                  _card(
                    child: Column(
                      children: [
                        _row(Icons.business_outlined, 'Entreprise',
                            _str(account, 'company_name', _str(account, 'name')), null),
                        _row(Icons.email_outlined, 'E-mail',
                            _str(account, 'billing_email', _str(account, 'email')), null),
                        _row(Icons.public_rounded, 'Pays',
                            _str(account, 'country_code'), null),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Petits éléments ───────────────────────────────────────

  Widget _card({required Widget child, EdgeInsets padding = EdgeInsets.zero}) =>
      Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _line),
        ),
        child: Padding(padding: padding, child: child),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
        child: Text(text, style: _ts(14, w: FontWeight.w700)),
      );

  Widget _row(IconData icon, String title, String? sub, Widget? trailing) =>
      ListTile(
        dense: true,
        leading: Icon(icon, size: 19, color: _iris),
        title: Text(title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _ts(13, w: FontWeight.w600)),
        subtitle: sub == null ? null : Text(sub, style: _ts(11, c: _soft)),
        trailing: trailing,
      );

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.all(14),
        child: Text(text,
            textAlign: TextAlign.center, style: _ts(12, c: _soft)),
      );

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: _ts(10, c: color, w: FontWeight.w800)),
      );

  Widget _kpi(String value, String label) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value,
                    style: _ts(15, c: _iris, w: FontWeight.w800)),
              ),
              Text(label, style: _ts(11, c: _soft)),
            ],
          ),
        ),
      );

  Widget _round(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: InkResponse(
          radius: 36,
          onTap: onTap,
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _iris.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(color: _iris.withValues(alpha: 0.18)),
                ),
                child: Icon(icon, size: 19, color: _iris),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: _ts(11, w: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );

  Widget _usage(Map<String, dynamic> u) {
    final used = _num(u, 'used') ?? 0;
    final limit = _num(u, 'limit');
    final bounded = limit != null && limit > 0;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_str(u, 'feature_name', _str(u, 'feature_code')),
                    style: _ts(12.5, w: FontWeight.w600)),
              ),
              Text(bounded ? '$used / $limit' : '$used',
                  style: _ts(11, c: _soft)),
            ],
          ),
          if (bounded) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (used / limit).clamp(0.0, 1.0).toDouble(),
              minHeight: 5,
              color: _iris,
              backgroundColor: _line,
              borderRadius: BorderRadius.circular(8),
            ),
          ],
        ],
      ),
    );
  }
}
