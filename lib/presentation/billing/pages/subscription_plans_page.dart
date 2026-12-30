// lib/presentation/billing/pages/subscription_plans_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_core.dart';
import '../billing_routes.dart';
import '../models/billing_models.dart';
import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

/// =============================================================
/// NYIKA IA — SUBSCRIPTION PLANS (v2, contrat backend réel)
///
/// - Plans / prix / limites : chargés via refreshAll() (serveur).
/// - Devise : verrouillée sur le compte marchand (jamais choisie
///   librement côté client).
/// - FREE : RPC create_subscription.
/// - Upgrade : aperçu prorata serveur -> changePlan -> checkout
///   du solde si dû. Downgrade : effectif en fin de période.
/// - ENTERPRISE : contact commercial.
/// - Aucun prix inventé, aucun paiement confirmé côté client.
/// =============================================================

enum PlanBillingPeriod { monthly, yearly }

class SubscriptionPlansPage extends ConsumerStatefulWidget {
  const SubscriptionPlansPage({super.key});

  @override
  ConsumerState<SubscriptionPlansPage> createState() =>
      _SubscriptionPlansPageState();
}

class _SubscriptionPlansPageState
    extends ConsumerState<SubscriptionPlansPage> {
  PlanBillingPeriod _period = PlanBillingPeriod.monthly;
  bool _showComparison = false;
  bool _busy = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      await ref.read(billingNotifierProvider.notifier).refreshAll();
    } catch (_) {
      // L'erreur est exposée via state.errorMessage.
    } finally {
      _loading = false;
    }
  }

  // ===========================================================
  // BUILD
  // ===========================================================

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(billingNotifierProvider);

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text(
          'Plans & abonnements',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser les plans',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: BillingColors.deepBlue),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline,
                    size: 44, color: BillingColors.danger),
                const SizedBox(height: 12),
                Text('$error', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: BillingColors.deepBlue),
                  onPressed: _load,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (state) => AbsorbPointer(
          absorbing: _busy,
          child: RefreshIndicator(
            color: BillingColors.deepBlue,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.errorMessage != null)
                          BillingErrorBanner(
                            message: state.errorMessage!,
                            onRetry: _load,
                          ),

                        _buildIntro(),
                        const SizedBox(height: 18),

                        _buildPeriodSelector(),
                        const SizedBox(height: 14),

                        _buildCurrencyNotice(state),
                        const SizedBox(height: 14),

                        _buildCurrentPlan(state),

                        BillingSection(
                          title: 'Choisissez votre offre',
                          child: state.plans.isEmpty
                              ? const BillingCard(
                                  child: BillingEmpty(
                                    label:
                                        'Aucun plan disponible pour le moment. '
                                        'Vérifiez la configuration de facturation.',
                                    icon: Icons.inventory_2_outlined,
                                  ),
                                )
                              : Column(
                                  children: [
                                    for (final plan in state.plans) ...[
                                      _buildPlanCard(state, plan),
                                      const SizedBox(height: 14),
                                    ],
                                  ],
                                ),
                        ),

                        _buildComparisonToggle(),
                        if (_showComparison) ...[
                          const SizedBox(height: 12),
                          _buildComparisonTable(state),
                        ],

                        const SizedBox(height: 18),
                        _buildBillingInformation(),
                        const SizedBox(height: 10),
                        _buildPaymentInformation(),

                        if (_busy) ...[
                          const SizedBox(height: 16),
                          const Center(
                            child: CircularProgressIndicator(
                                color: BillingColors.deepBlue),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================
  // INTRO
  // ===========================================================

  Widget _buildIntro() {
    return const BillingCard(
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.workspace_premium_rounded,
              size: 32, color: BillingColors.deepBlue),
          SizedBox(height: 12),
          Text(
            'Développez votre entreprise avec NYIKA IA',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w800, height: 1.25),
          ),
          SizedBox(height: 8),
          Text(
            'Accédez à un environnement professionnel pour gérer vos projets, '
            'vos clients, vos finances et votre croissance.',
            style: TextStyle(
                color: BillingColors.soft, fontSize: 13, height: 1.6),
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // PÉRIODICITÉ
  // ===========================================================

  Widget _buildPeriodSelector() {
    return BillingCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Périodicité',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          const Text('Choisissez votre fréquence de facturation.',
              style: TextStyle(fontSize: 12, color: BillingColors.soft)),
          const SizedBox(height: 12),
          SegmentedButton<PlanBillingPeriod>(
            segments: const [
              ButtonSegment(
                value: PlanBillingPeriod.monthly,
                label: Text('Mensuel'),
                icon: Icon(Icons.calendar_month_rounded),
              ),
              ButtonSegment(
                value: PlanBillingPeriod.yearly,
                label: Text('Annuel'),
                icon: Icon(Icons.event_repeat_rounded),
              ),
            ],
            selected: {_period},
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // DEVISE (verrouillée serveur — pas de sélecteur libre)
  // ===========================================================

  Widget _buildCurrencyNotice(BillingState state) {
    return BillingCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const Icon(Icons.currency_exchange_rounded,
              color: BillingColors.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Devise de facturation : ${state.currency}. '
              'Elle est fixée par votre compte marchand ; les prix affichés '
              'proviennent du serveur et font foi.',
              style: const TextStyle(fontSize: 12, color: BillingColors.soft),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // ABONNEMENT ACTUEL
  // ===========================================================

  Widget _buildCurrentPlan(BillingState state) {
    final sub = state.subscription;
    if (sub == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: BillingCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: BillingColors.deepBlue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Votre abonnement actuel',
                      style:
                          TextStyle(fontSize: 11, color: BillingColors.soft)),
                  Text(
                    sub.planCode,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  Text(
                    'Échéance : ${BillingFormat.date(sub.currentPeriodEnd)}',
                    style: const TextStyle(
                        fontSize: 11.5, color: BillingColors.soft),
                  ),
                ],
              ),
            ),
            BillingStatusChip(status: sub.status),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Gérer mon abonnement',
              onPressed: () => context.go(BillingRoutes.management),
              icon: const Icon(Icons.settings_outlined,
                  color: BillingColors.deepBlue),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================
  // CARTE PLAN
  // ===========================================================

  Widget _buildPlanCard(BillingState state, SubscriptionPlanModel plan) {
    final sub = state.subscription;
    final isCurrent = sub?.planCode == plan.code;
    final isEnterprise = plan.isEnterprise;
    final isFree = plan.isFree;
    final price = state.priceFor(plan.id, _period.name);
    final limits = state.limitsFor(plan.id);

    final String priceLabel;
    if (isEnterprise) {
      priceLabel = 'Sur contrat';
    } else if (isFree) {
      priceLabel = '0 ${state.currency}';
    } else if (price == null) {
      priceLabel = 'Tarif ${state.currency} à configurer';
    } else {
      priceLabel = BillingFormat.money(price.amountMinor, price.currency);
    }

    final buttonLabel = isCurrent
        ? 'Plan actuel'
        : isEnterprise
            ? 'Contacter l’équipe commerciale'
            : isFree
                ? 'Passer à FREE'
                : sub == null ||
                        sub.isFreePlan ||
                        sub.isCancelled ||
                        sub.isSuspended ||
                        SubscriptionStatus.isTerminal(sub.status)
                    ? 'Choisir cette offre'
                    : BillingPlan.isHigherPlan(sub.planCode, plan.code)
                        ? 'Upgrader'
                        : 'Downgrader';

    final buttonEnabled = !isCurrent &&
        (isEnterprise || isFree || price != null) &&
        !_busy;

    return Container(
      decoration: BoxDecoration(
        color: BillingColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: plan.isFeatured
              ? BillingColors.deepBlue
              : BillingColors.line,
          width: plan.isFeatured ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plan.isFeatured)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                color: BillingColors.deepBlue,
                borderRadius: BorderRadius.vertical(top: Radius.circular(17)),
              ),
              child: const Text(
                'OFFRE RECOMMANDÉE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: BillingColors.gold,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        plan.name.toUpperCase(),
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (isCurrent)
                      const BillingStatusChip(status: 'active', compact: true),
                  ],
                ),
                if ((plan.subtitle ?? plan.description ?? '').isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    plan.subtitle ?? plan.description ?? '',
                    style: const TextStyle(
                        color: BillingColors.soft, fontSize: 12, height: 1.5),
                  ),
                ],
                const SizedBox(height: 16),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        priceLabel,
                        style: TextStyle(
                          fontSize: price != null || isFree || isEnterprise
                              ? 28
                              : 15,
                          fontWeight: FontWeight.w900,
                          color: BillingColors.deepBlue,
                        ),
                      ),
                    ),
                    if (price != null && !isFree) ...[
                      const SizedBox(width: 7),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '/ ${_period == PlanBillingPeriod.monthly ? 'mois' : 'an'}',
                          style: const TextStyle(
                              color: BillingColors.soft, fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),

                if (_period == PlanBillingPeriod.yearly &&
                    price != null &&
                    price.annualDiscountPercent > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Réduction annuelle : '
                    '${price.annualDiscountPercent.toStringAsFixed(0)} %',
                    style: const TextStyle(
                      color: BillingColors.success,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                const Divider(color: BillingColors.line),
                const SizedBox(height: 10),
                const Text('Fonctionnalités incluses',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 10),

                ..._buildFeatureItems(state, plan, limits),

                const SizedBox(height: 18),
                BillingPrimaryButton(
                  gold: plan.isFeatured && !isCurrent,
                  label: buttonLabel,
                  onPressed: buttonEnabled ? () => _choose(state, plan) : null,
                ),

                if (price == null && !isFree && !isEnterprise) ...[
                  const SizedBox(height: 7),
                  Text(
                    'Tarif non disponible pour ${state.currency} '
                    'et cette périodicité. Contactez le support.',
                    style: const TextStyle(
                        color: BillingColors.danger, fontSize: 10.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildFeatureItems(
    BillingState state,
    SubscriptionPlanModel plan,
    List<PlanFeatureLimitModel> limits,
  ) {
    final widgets = <Widget>[];

    for (final limit in limits.take(8)) {
      final label = state.featureLabels[limit.featureKey] ?? limit.featureKey;
      final String detail;
      if (!limit.isEnabled) {
        detail = 'Non inclus';
      } else if (limit.isUnlimited) {
        detail = 'Illimité';
      } else if (limit.limitValue != null) {
        detail = '${limit.limitValue}${limit.unit != null ? ' ${limit.unit}' : ''}';
      } else {
        detail = '—';
      }
      widgets.add(_FeatureLine(
        title: label,
        detail: detail,
        included: limit.isEnabled,
      ));
    }

    if (widgets.isEmpty) {
      for (final key in plan.featureKeys.take(8)) {
        widgets.add(_FeatureLine(
          title: state.featureLabels[key] ?? key,
          included: true,
        ));
      }
    }

    if (widgets.isEmpty) {
      widgets.add(const _FeatureLine(
        title: 'Fonctionnalités configurées dans le plan',
        included: true,
      ));
    }

    return widgets;
  }

  // ===========================================================
  // SÉLECTION D'UN PLAN
  // ===========================================================

  Future<void> _choose(BillingState state, SubscriptionPlanModel plan) async {
    final notifier = ref.read(billingNotifierProvider.notifier);
    final sub = state.subscription;

    // ---- ENTERPRISE : contact commercial ----
    if (plan.isEnterprise) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('NYIKA IA ENTERPRISE'),
          content: const Text(
            'L’offre Enterprise est établie sur contrat : volumes, SLA, '
            'facturation personnalisée. Contactez l’équipe commerciale '
            'SONATHIX GROUP pour une proposition adaptée à votre organisation.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
      return;
    }

    // ---- FREE : activation serveur (RPC) ----
    if (plan.isFree) {
      if (sub?.planCode == BillingPlan.free) return;
      if (sub != null && !sub.isFreePlan) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Passer à l’offre FREE'),
            content: const Text(
              'Votre abonnement payant actuel sera remplacé immédiatement '
              'par l’offre gratuite. Les quotas payants seront désactivés. '
              'Cette action ne donne lieu à aucun remboursement automatique.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: BillingColors.danger),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmer'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      setState(() => _busy = true);
      try {
        await notifier.subscribeFree();
        if (!mounted) return;
        _showMessage('Offre FREE activée.');
        context.go(BillingRoutes.home);
      } catch (e) {
        _showError(e);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    // ---- Plans payants : tarif serveur obligatoire ----
    final price = state.priceFor(plan.id, _period.name);
    if (price == null) {
      _showMessage(
        'Aucun tarif actif ${state.currency} pour cette périodicité. '
        'Contactez le support.',
      );
      return;
    }

    final needsNewCheckout = sub == null ||
        sub.isFreePlan ||
        sub.isCancelled ||
        sub.isSuspended ||
        SubscriptionStatus.isTerminal(sub.status);

    if (needsNewCheckout) {
      context.go(
        '${BillingRoutes.checkout}'
        '?plan_id=${plan.id}&price_id=${price.id}&period=${_period.name}',
      );
      return;
    }

    await _previewAndChange(state, sub!.id, plan, price);
  }

  // ===========================================================
  // CHANGEMENT DE PLAN (aperçu serveur -> confirmation -> RPC)
  // ===========================================================

  Future<void> _previewAndChange(
    BillingState state,
    String subscriptionId,
    SubscriptionPlanModel plan,
    PlanPriceModel price,
  ) async {
    final notifier = ref.read(billingNotifierProvider.notifier);
    setState(() => _busy = true);
    try {
      final preview = await notifier.previewPlanChange(
        subscriptionId: subscriptionId,
        newPlanId: plan.id,
        newPriceId: price.id,
      );
      if (!mounted) return;

      final currency = preview['currency']?.toString() ?? state.currency;
      final changeType = preview['change_type']?.toString() ?? 'same_level';
      final isDowngrade = changeType == 'downgrade';
      final due = (preview['amount_due_minor'] as num?)?.toInt() ?? 0;
      final creditBal =
          (preview['credit_balance_minor'] as num?)?.toInt() ?? 0;
      final unused = (preview['unused_credit_minor'] as num?)?.toInt() ?? 0;
      final newCost = (preview['new_plan_cost_minor'] as num?)?.toInt() ?? 0;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isDowngrade
              ? 'Downgrade vers ${plan.code}'
              : 'Upgrade vers ${plan.code}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isDowngrade
                    ? 'Le changement prendra effet à la fin de la période '
                        'en cours. Aucun débit immédiat.'
                    : 'Changement immédiat avec prorata calculé par le serveur.',
                style: const TextStyle(fontSize: 13),
              ),
              if (!isDowngrade) ...[
                const SizedBox(height: 14),
                _PreviewLine(
                  label: 'Crédit temps restant',
                  value: BillingFormat.money(unused, currency),
                ),
                _PreviewLine(
                  label: 'Coût prorata nouveau plan',
                  value: BillingFormat.money(newCost, currency),
                ),
                _PreviewLine(
                  label: 'À payer maintenant',
                  value: BillingFormat.money(due, currency),
                  bold: true,
                ),
                if (creditBal > 0)
                  _PreviewLine(
                    label: 'Crédit reporté',
                    value: BillingFormat.money(creditBal, currency),
                  ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Le paiement n’est confirmé qu’après vérification serveur '
                'de la transaction CinetPay.',
                style: TextStyle(fontSize: 11.5, color: BillingColors.soft),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: BillingColors.deepBlue),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      final result = await notifier.changePlan(
        subscriptionId: subscriptionId,
        newPlanId: plan.id,
        newPriceId: price.id,
      );
      if (!mounted) return;

      final invoiceId = result['invoice_id']?.toString();
      final amountDue = (result['amount_due_minor'] as num?)?.toInt() ?? 0;

      if (invoiceId != null && invoiceId.isNotEmpty && amountDue > 0) {
        context.go('${BillingRoutes.checkout}?invoice_id=$invoiceId');
      } else {
        _showMessage(result['effective'] == 'at_period_end'
            ? 'Changement programmé à la fin de la période.'
            : 'Formule mise à jour.');
        context.go(BillingRoutes.home);
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ===========================================================
  // COMPARAISON (données réelles, plus de tableau codé en dur)
  // ===========================================================

  Widget _buildComparisonToggle() {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: BillingColors.deepBlue,
        side: const BorderSide(color: BillingColors.line),
        minimumSize: const Size.fromHeight(46),
      ),
      onPressed: () => setState(() => _showComparison = !_showComparison),
      icon: Icon(
        _showComparison ? Icons.expand_less : Icons.compare_arrows_rounded,
      ),
      label: Text(
        _showComparison ? 'Masquer la comparaison' : 'Comparer les offres',
      ),
    );
  }

  Widget _buildComparisonTable(BillingState state) {
    if (state.plans.isEmpty) {
      return const BillingCard(
        child: BillingEmpty(label: 'Comparaison indisponible'),
      );
    }

    // Union ordonnée des feature keys de tous les plans.
    final keys = <String>[];
    for (final plan in state.plans) {
      for (final limit in state.limitsFor(plan.id)) {
        if (!keys.contains(limit.featureKey)) keys.add(limit.featureKey);
      }
    }
    if (keys.isEmpty) {
      return const BillingCard(
        child: BillingEmpty(
          label: 'Aucune limite configurée pour comparer les offres.',
        ),
      );
    }

    String cell(SubscriptionPlanModel plan, String key) {
      if (plan.isEnterprise) return 'Sur devis';
      PlanFeatureLimitModel? limit;
      for (final l in state.limitsFor(plan.id)) {
        if (l.featureKey == key) {
          limit = l;
          break;
        }
      }
      if (limit == null || !limit.isEnabled) return '—';
      if (limit.isUnlimited) return 'Illimité';
      if (limit.limitValue == null) return '—';
      return '${limit.limitValue}${limit.unit != null ? ' ${limit.unit}' : ''}';
    }

    return BillingCard(
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: const WidgetStatePropertyAll(BillingColors.bg),
          columnSpacing: 18,
          columns: [
            const DataColumn(
              label: Text('Fonctionnalité',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            for (final plan in state.plans)
              DataColumn(
                label: Text(plan.code,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
          ],
          rows: [
            for (final key in keys.take(10))
              DataRow(
                cells: [
                  DataCell(Text(
                    state.featureLabels[key] ?? key,
                    style: const TextStyle(fontSize: 12),
                  )),
                  for (final plan in state.plans)
                    DataCell(Text(
                      cell(plan, key),
                      style: const TextStyle(fontSize: 12),
                    )),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // ===========================================================
  // INFORMATIONS
  // ===========================================================

  Widget _buildBillingInformation() {
    return const _InformationCard(
      icon: Icons.event_repeat_rounded,
      title: 'Renouvellement manuel',
      description:
          'Les renouvellements sont effectués manuellement. Vous gardez le '
          'contrôle de chaque paiement. Aucun prélèvement automatique ne '
          'sera déclenché. Période de grâce : 7 jours après l’échéance.',
    );
  }

  Widget _buildPaymentInformation() {
    return const _InformationCard(
      icon: Icons.security_rounded,
      title: 'Paiements sécurisés',
      description:
          'Les transactions sont traitées via le backend sécurisé NYIKA IA '
          'et l’intégration CinetPay. Le montant final est recalculé par le '
          'serveur ; les clés secrètes ne sont jamais stockées dans Flutter.',
    );
  }

  // ===========================================================
  // MESSAGES
  // ===========================================================

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        backgroundColor: BillingColors.danger,
      ),
    );
  }
}

// =============================================================
// WIDGETS LOCAUX
// =============================================================

class _FeatureLine extends StatelessWidget {
  final String title;
  final String detail;
  final bool included;

  const _FeatureLine({
    required this.title,
    this.detail = '',
    required this.included,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            included ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 17,
            color: included ? BillingColors.success : BillingColors.soft,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 12.5)),
          ),
          if (detail.isNotEmpty)
            Text(
              detail,
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

class _InformationCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _InformationCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return BillingCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: BillingColors.gold, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: BillingColors.soft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _PreviewLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13)),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              fontSize: bold ? 14.5 : 13,
            ),
          ),
        ],
      ),
    );
  }
}
