
 // lib/presentation/billing/pages/subscription_plans_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/billing_provider.dart';
import '../billing_core.dart';
import '../billing_routes.dart';

/// =============================================================
/// SONA S.I — SUBSCRIPTION PLANS
///
/// Catalogue complet des offres SaaS.
/// Plans : FREE / STARTER / PRO / ENTERPRISE.
/// Tarification : mensuelle et annuelle.
/// Prix chargés depuis le repository.
/// Aucun prix commercial n'est inventé ici.
/// =============================================================

enum PlanBillingPeriod {
  monthly,
  yearly,
}

class SubscriptionPlansPage extends ConsumerStatefulWidget {
  const SubscriptionPlansPage({super.key});

  @override
  ConsumerState<SubscriptionPlansPage> createState() =>
      _SubscriptionPlansPageState();
}

class _SubscriptionPlansPageState
    extends ConsumerState<SubscriptionPlansPage> {
  PlanBillingPeriod _period = PlanBillingPeriod.monthly;
  String _currency = 'USD';
  bool _showComparison = false;
  bool _loading = false;

  static const List<String> _currencies = [
    'USD',
    'CDF',
    'TZS',
    'KES',
    'RWF',
    'UGX',
    'XOF',
    'XAF',
    'EUR',
  ];

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadPlans();
    });
  }

  Future<void> _loadPlans() async {
    if (_loading) return;

    _loading = true;

    try {
      await ref
          .read(billingNotifierProvider.notifier)
          .loadPlans();

      if (!mounted) return;

      final plans = ref.read(billingNotifierProvider).value?.plans ?? [];

      for (final plan in plans) {
        final id = _string(plan, 'id');

        if (id.isNotEmpty) {
          await ref
              .read(billingNotifierProvider.notifier)
              .loadPlanPrices(id);
        }
      }
    } catch (_) {
      // Les erreurs sont affichées à partir du provider.
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(billingNotifierProvider);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Plans & abonnements',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser les plans',
            onPressed: _loadPlans,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _ErrorState(
          message: error.toString(),
          onRetry: _loadPlans,
        ),
        data: (billing) {
          final plans = billing.plans;

          return RefreshIndicator(
            onRefresh: _loadPlans,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _buildIntro(context),
                const SizedBox(height: 22),

                _buildPeriodSelector(context),
                const SizedBox(height: 16),

                _buildCurrencySelector(context),
                const SizedBox(height: 22),

                _buildCurrentPlan(context, billing.subscription),
                const SizedBox(height: 22),

                const _SectionTitle(
                  title: 'Choisissez votre offre',
                  subtitle:
                      'Des outils adaptés à chaque étape de votre entreprise.',
                ),
                const SizedBox(height: 14),

                if (plans.isEmpty)
                  const _EmptyState(
                    message:
                        'Aucun plan disponible pour le moment. '
                        'Vérifiez la configuration de facturation.',
                  )
                else
                  ...plans.map((plan) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _buildPlanCard(
                        context,
                        plan,
                        billing,
                      ),
                    );
                  }),

                const SizedBox(height: 12),

                _buildComparisonToggle(context),

                if (_showComparison) ...[
                  const SizedBox(height: 14),
                  _buildComparisonTable(context, plans),
                ],

                const SizedBox(height: 22),

                _buildBillingInformation(context),

                const SizedBox(height: 22),

                _buildPaymentInformation(context),

                const SizedBox(height: 20),

                if (billing.errorMessage != null)
                  _ErrorBanner(
                    message: billing.errorMessage.toString(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ===========================================================
  // INTRODUCTION
  // ===========================================================

  Widget _buildIntro(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            size: 34,
            color: colors.primary,
          ),
          const SizedBox(height: 15),
          const Text(
            'Développez votre entreprise avec SONA S.I',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            'Accédez à un environnement professionnel '
            'pour gérer vos projets, vos clients, vos finances '
            'et votre croissance.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // BILLING PERIOD
  // ===========================================================

  Widget _buildPeriodSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
          title: 'Périodicité',
          subtitle: 'Choisissez votre fréquence de facturation.',
        ),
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
          onSelectionChanged: (selection) {
            setState(() {
              _period = selection.first;
            });
          },
        ),
      ],
    );
  }

  // ===========================================================
  // CURRENCY
  // ===========================================================

  Widget _buildCurrencySelector(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: _SectionTitle(
            title: 'Devise',
            subtitle: 'Sélectionnez une devise disponible.',
          ),
        ),
        DropdownButton<String>(
          value: _currency,
          items: _currencies.map((currency) {
            return DropdownMenuItem(
              value: currency,
              child: Text(currency),
            );
          }).toList(),
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              _currency = value;
            });
          },
        ),
      ],
    );
  }

  // ===========================================================
  // CURRENT SUBSCRIPTION
  // ===========================================================

  Widget _buildCurrentPlan(
    BuildContext context,
    dynamic subscription,
  ) {
    if (subscription == null) {
      return const SizedBox.shrink();
    }

    final plan = _string(
      subscription,
      'plan_name',
      fallback: _string(
        subscription,
        'plan_code',
        fallback: 'FREE',
      ),
    );

    final status = _string(
      subscription,
      'status',
      fallback: 'unknown',
    );

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .primaryContainer
            .withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Votre abonnement actuel',
                  style: TextStyle(fontSize: 11),
                ),
                Text(
                  plan.toUpperCase(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          _StatusLabel(status: status),
        ],
      ),
    );
  }

  // ===========================================================
  // PLAN CARD
  // ===========================================================

  Widget _buildPlanCard(
    BuildContext context,
    Map<String, dynamic> plan,
    dynamic billing,
  ) {
    final code = _string(
      plan,
      'code',
      fallback: _string(plan, 'slug'),
    ).toUpperCase();

    final id = _string(plan, 'id');

    final name = _string(
      plan,
      'name',
      fallback: code,
    );

    final description = _string(
      plan,
      'description',
      fallback: 'Offre professionnelle SONA S.I.',
    );

    final isPopular = code == 'PRO';

    final currentCode = _string(
      billing.subscription,
      'plan_code',
    ).toUpperCase();

    final currentPlan = currentCode == code;

    final prices = _pricesForPlan(
      billing,
      id,
    );

    final price = _findPrice(prices);

    final priceAvailable = price != null;

    final amount = price == null
        ? 0.0
        : _planPriceAmount(price);

    final formattedAmount = price == null
        ? code == 'FREE'
            ? '0'
            : 'Tarif indisponible'
        : _formatPrice(
            amount,
            decimalDigits: BillingCurrency.decimalDigits(_currency),
          );

    final limits = billing.planLimits[id];

    final features = billing.planFeatures;

    final colors = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isPopular
              ? colors.primary
              : colors.outlineVariant,
          width: isPopular ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isPopular)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
              ),
              child: const Text(
                'OFFRE RECOMMANDÉE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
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
                        name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (currentPlan)
                      const _StatusLabel(status: 'active'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        formattedAmount,
                        style: TextStyle(
                          fontSize: priceAvailable || code == 'FREE'
                              ? 31
                              : 17,
                          fontWeight: FontWeight.w900,
                          color: colors.primary,
                        ),
                      ),
                    ),
                    if (priceAvailable && code != 'FREE') ...[
                      const SizedBox(width: 7),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '$_currency / ${_period == PlanBillingPeriod.monthly ? 'mois' : 'an'}',
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                if (_period == PlanBillingPeriod.yearly &&
                    price != null &&
                    _number(
                          price,
                          'annual_discount_percent',
                        ) > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Réduction annuelle : '
                    '${_number(price, 'annual_discount_percent')} %',
                    style: const TextStyle(
                      color: Colors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],

                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),

                const Text(
                  'Fonctionnalités incluses',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),

                ..._buildFeatureItems(
                  features,
                  limits,
                  code,
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: currentPlan
                        ? null
                        : priceAvailable || code == 'FREE'
                            ? () => _selectPlan(
                                  context,
                                  plan,
                                  price,
                                )
                            : null,
                    child: Text(
                      currentPlan
                          ? 'Plan actuel'
                          : code == 'ENTERPRISE'
                              ? 'Contacter l’équipe commerciale'
                              : 'Choisir cette offre',
                    ),
                  ),
                ),

                if (!priceAvailable &&
                    code != 'FREE' &&
                    code != 'ENTERPRISE') ...[
                  const SizedBox(height: 7),
                  Text(
                    'Tarif non disponible pour $_currency '
                    'et cette périodicité.',
                    style: TextStyle(
                      color: colors.error,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // FEATURES
  // ===========================================================

  List<Widget> _buildFeatureItems(
    dynamic features,
    dynamic limits,
    String planCode,
  ) {
    final List<Widget> result = [];

    if (features is Map) {
      for (final entry in features.entries.take(8)) {
        final feature = entry.value;

        final name = feature is Map
            ? _string(
                feature,
                'name',
                fallback: _string(
                  feature,
                  'feature_code',
                  fallback: entry.key.toString(),
                ),
              )
            : entry.key.toString();

        result.add(
          _FeatureLine(
            title: name,
            included: true,
          ),
        );
      }
    }

    if (limits is List) {
      for (final limit in limits.take(5)) {
        result.add(
          _FeatureLine(
            title: _string(
              limit,
              'feature_name',
              fallback: _string(
                limit,
                'feature_code',
                fallback: 'Ressource',
              ),
            ),
            detail: _string(
              limit,
              'limit_value',
              fallback: '',
            ),
            included: true,
          ),
        );
      }
    }

    if (result.isEmpty) {
      result.add(
        const _FeatureLine(
          title: 'Fonctionnalités configurées dans le plan',
          included: true,
        ),
      );
    }

    return result;
  }

  // ===========================================================
  // PLAN SELECTION
  // ===========================================================

  Future<void> _selectPlan(
    BuildContext context,
    Map<String, dynamic> plan,
    Map<String, dynamic>? price,
  ) async {
    final code = _string(plan, 'code').toUpperCase();

    if (code == 'ENTERPRISE') {
      _showEnterpriseDialog(context);
      return;
    }

    final planId = _string(plan, 'id');

    if (planId.isEmpty) return;

    final subscription = ref
        .read(billingNotifierProvider)
        .value
        ?.subscription;

    final subscriptionId = _string(
      subscription,
      'id',
    );

    if (subscriptionId.isNotEmpty) {
      if (price == null || _string(price, 'id').isEmpty) {
        _showMessage(
          context,
          'Aucun tarif actif disponible pour cette devise et cette périodicité.',
        );
        return;
      }

      await _previewChange(
        context,
        subscriptionId,
        planId,
        price,
      );
      return;
    }

    if (!context.mounted) return;

    Navigator.pushNamed(
      context,
      BillingRoutes.checkout,
      arguments: {
        'plan_id': planId,
        'plan_code': code,
        'currency': _currency,
        'billing_period': _period.name,
        'price': price,
      },
    );
  }

  // ===========================================================
  // PLAN CHANGE PREVIEW
  // ===========================================================

  Future<void> _previewChange(
    BuildContext context,
    String subscriptionId,
    String newPlanId,
    Map<String, dynamic> selectedPrice,
  ) async {
    final newPriceId = _string(selectedPrice, 'id');

    if (newPriceId.isEmpty) {
      _showMessage(
        context,
        'Identifiant du tarif indisponible. Réessayez après actualisation.',
      );
      return;
    }

    try {
      final preview = await ref
          .read(billingNotifierProvider.notifier)
          .previewPlanChange(
            subscriptionId: subscriptionId,
            newPlanId: newPlanId,
            newPriceId: newPriceId,
          );

      if (!context.mounted) return;

      if (preview is! Map) {
        _showMessage(
          context,
          'Aucun aperçu de changement disponible.',
        );
        return;
      }

      _showPlanChangeDialog(
        context,
        Map<String, dynamic>.from(preview),
      );
    } catch (e) {
      if (!context.mounted) return;

      _showMessage(context, e.toString());
    }
  }

  void _showPlanChangeDialog(
    BuildContext context,
    Map<String, dynamic> preview,
  ) {
    final colors = Theme.of(context).colorScheme;

    final amount = _number(preview, 'amount_due');
    final credit = _number(preview, 'credit_amount');
    final currency = _string(
      preview,
      'currency',
      fallback: _currency,
    );

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Changement de plan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Voici l’aperçu calculé par le système de facturation.',
              ),
              const SizedBox(height: 16),
              _PreviewLine(
                label: 'Montant à payer',
                value: '${_formatPrice(
                  amount,
                  decimalDigits: BillingCurrency.decimalDigits(currency),
                )} $currency',
              ),
              _PreviewLine(
                label: 'Crédit disponible',
                value: '${_formatPrice(
                  credit,
                  decimalDigits: BillingCurrency.decimalDigits(currency),
                )} $currency',
              ),
              const SizedBox(height: 12),
              Text(
                'Le changement sera immédiat après validation '
                'et confirmation du paiement lorsque nécessaire.',
                style: TextStyle(
                  fontSize: 12,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);

                _showMessage(
                  context,
                  'Le changement sera poursuivi depuis '
                  'le parcours de souscription.',
                );
              },
              child: const Text('Continuer'),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================
  // COMPARISON
  // ===========================================================

  Widget _buildComparisonToggle(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        setState(() {
          _showComparison = !_showComparison;
        });
      },
      icon: Icon(
        _showComparison
            ? Icons.expand_less
            : Icons.compare_arrows_rounded,
      ),
      label: Text(
        _showComparison
            ? 'Masquer la comparaison'
            : 'Comparer les offres',
      ),
    );
  }

  Widget _buildComparisonTable(
    BuildContext context,
    List<Map<String, dynamic>> plans,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(
            colors.surfaceContainerHigh,
          ),
          columns: [
            const DataColumn(label: Text('Fonctionnalités')),
            ...plans.map(
              (plan) => DataColumn(
                label: Text(
                  _string(
                    plan,
                    'code',
                    fallback: _string(plan, 'name'),
                  ).toUpperCase(),
                ),
              ),
            ),
          ],
          rows: const [
            DataRow(
              cells: [
                DataCell(Text('Projets')),
                DataCell(Text('Configuré')),
                DataCell(Text('Configuré')),
                DataCell(Text('Configuré')),
                DataCell(Text('Sur devis')),
              ],
            ),
            DataRow(
              cells: [
                DataCell(Text('CRM')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Sur devis')),
              ],
            ),
            DataRow(
              cells: [
                DataCell(Text('Finance')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Sur devis')),
              ],
            ),
            DataRow(
              cells: [
                DataCell(Text('Intelligence artificielle')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Selon plan')),
                DataCell(Text('Sur devis')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================
  // BILLING INFORMATION
  // ===========================================================

  Widget _buildBillingInformation(BuildContext context) {
    return const _InformationCard(
      icon: Icons.event_repeat_rounded,
      title: 'Renouvellement manuel',
      description:
          'Les renouvellements sont effectués manuellement. '
          'Vous gardez le contrôle de chaque paiement. '
          'Aucun prélèvement automatique ne sera déclenché.',
    );
  }

  Widget _buildPaymentInformation(BuildContext context) {
    return const _InformationCard(
      icon: Icons.security_rounded,
      title: 'Paiements sécurisés',
      description:
          'Les transactions seront traitées via le backend '
          'sécurisé SONA S.I et l’intégration CinetPay. '
          'Les clés secrètes ne sont jamais stockées dans Flutter.',
    );
  }

  // ===========================================================
  // ENTERPRISE
  // ===========================================================

  void _showEnterpriseDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('SONA S.I ENTERPRISE'),
          content: const Text(
            'L’offre Enterprise est configurée sur devis. '
            'Elle permet une tarification adaptée aux besoins '
            'de votre organisation.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================
  // HELPERS
  // ===========================================================

  List<Map<String, dynamic>> _pricesForPlan(
    dynamic billing,
    String planId,
  ) {
    final prices = billing.planPrices;

    if (prices is Map) {
      final result = prices[planId];

      if (result is List) {
        return result
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }

    if (prices is List) {
      return prices
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where(
            (price) =>
                _string(price, 'plan_id') == planId,
          )
          .toList();
    }

    return [];
  }

  Map<String, dynamic>? _findPrice(
    List<Map<String, dynamic>> prices,
  ) {
    for (final price in prices) {
      final currency = _string(
        price,
        'currency',
      ).toUpperCase();

      final active = price['is_active'] != false;

      final interval = _string(
        price,
        'interval',
        fallback: _string(
          price,
          'billing_period',
          fallback: _string(price, 'period'),
        ),
      );

      if (interval == _period.name &&
          currency == _currency &&
          active) {
        return price;
      }
    }

    return null;
  }

  double _planPriceAmount(Map<String, dynamic> price) {
    // Compatibilité avec un ancien champ amount déjà exprimé
    // en unité majeure.
    if (price['amount_minor'] == null) {
      return _number(price, 'amount');
    }

    final currency = _string(
      price,
      'currency',
      fallback: _currency,
    ).toUpperCase();

    final digits = BillingCurrency.decimalDigits(currency);

    if (digits < 0) {
      throw FormatException(
        'Nombre de décimales inconnu pour la devise $currency.',
      );
    }

    final minor = _number(price, 'amount_minor');
    var factor = 1;

    for (var i = 0; i < digits; i++) {
      factor *= 10;
    }

    return minor / factor;
  }

  String _formatPrice(
    double amount, {
    int decimalDigits = 2,
  }) {
    if (decimalDigits < 0) {
      return amount.toString();
    }

    return amount.toStringAsFixed(decimalDigits);
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

// =============================================================
// FEATURE LINE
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
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            included ? Icons.check_circle_rounded : Icons.cancel,
            size: 17,
            color: included ? Colors.green : colors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          if (detail.isNotEmpty)
            Text(
              detail,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================
// SECTION TITLE
// =============================================================

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

// =============================================================
// STATUS
// =============================================================

class _StatusLabel extends StatelessWidget {
  final String status;

  const _StatusLabel({
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final active = status.toLowerCase() == 'active';

    final color = active
        ? Colors.green
        : Theme.of(context).colorScheme.secondary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

// =============================================================
// INFORMATION CARD
// =============================================================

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
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: colors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: colors.onSurfaceVariant,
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

// =============================================================
// PREVIEW LINE
// =============================================================

class _PreviewLine extends StatelessWidget {
  final String label;
  final String value;

  const _PreviewLine({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// EMPTY STATE
// =============================================================

class _EmptyState extends StatelessWidget {
  final String message;

  const _EmptyState({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 35),
      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// =============================================================
// ERROR
// =============================================================

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 45),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message),
    );
  }
}

// =============================================================
// DATA HELPERS
// =============================================================

String _string(
  dynamic object,
  String key, {
  String fallback = '',
}) {
  if (object is Map && object[key] != null) {
    return object[key].toString();
  }

  return fallback;
}

double _number(
  dynamic object,
  String key,
) {
  if (object is! Map || object[key] == null) {
    return 0;
  }

  final value = object[key];

  if (value is num) return value.toDouble();

  return double.tryParse(value.toString()) ?? 0;
}
