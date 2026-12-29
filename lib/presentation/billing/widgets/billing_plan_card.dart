
 // lib/presentation/billing/widgets/billing_plan_card.dart

import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// SONA S.I — BILLING PLAN CARD
///
/// Composant réutilisable pour présenter un plan d'abonnement.
///
/// Le composant ne réalise aucune opération financière.
/// Il reçoit les données provenant du backend et transmet les actions
/// à la page qui le contient.
///
/// Compatible avec les plans :
/// FREE / STARTER / PRO / ENTERPRISE.
/// ---------------------------------------------------------------------------

enum BillingPlanPeriod {
  monthly,
  yearly,
}

enum BillingPlanBadge {
  none,
  recommended,
  popular,
  current,
  enterprise,
}

class BillingPlanFeature {
  const BillingPlanFeature({
    required this.name,
    this.description,
    this.included = true,
    this.value,
    this.icon,
    this.highlight = false,
  });

  final String name;
  final String? description;
  final bool included;
  final String? value;
  final IconData? icon;
  final bool highlight;
}

class BillingPlanCard extends StatelessWidget {
  const BillingPlanCard({
    super.key,
    required this.planCode,
    required this.planName,
    this.description,
    this.price,
    this.currency = 'USD',
    this.period = BillingPlanPeriod.monthly,
    this.originalPrice,
    this.annualDiscountPercent,
    this.features = const [],
    this.limits = const {},
    this.badge = BillingPlanBadge.none,
    this.isCurrentPlan = false,
    this.isRecommended = false,
    this.isPopular = false,
    this.isSelected = false,
    this.isAvailable = true,
    this.isLoading = false,
    this.isEnterprise = false,
    this.buttonLabel,
    this.onSelect,
    this.onDetails,
    this.maxVisibleFeatures = 6,
    this.showAllFeatures = false,
    this.showLimits = true,
    this.showPeriodSelectorLabel = true,
    this.compact = false,
  });

  // -------------------------------------------------------------------------
  // PLAN
  // -------------------------------------------------------------------------

  final String planCode;
  final String planName;
  final String? description;

  // -------------------------------------------------------------------------
  // PRICING
  // -------------------------------------------------------------------------

  final num? price;
  final String currency;
  final BillingPlanPeriod period;
  final num? originalPrice;
  final num? annualDiscountPercent;

  // -------------------------------------------------------------------------
  // FEATURES
  // -------------------------------------------------------------------------

  final List<BillingPlanFeature> features;
  final Map<String, dynamic> limits;

  // -------------------------------------------------------------------------
  // PRESENTATION
  // -------------------------------------------------------------------------

  final BillingPlanBadge badge;

  final bool isCurrentPlan;
  final bool isRecommended;
  final bool isPopular;
  final bool isSelected;
  final bool isAvailable;
  final bool isLoading;
  final bool isEnterprise;

  final String? buttonLabel;

  final int maxVisibleFeatures;
  final bool showAllFeatures;
  final bool showLimits;
  final bool showPeriodSelectorLabel;
  final bool compact;

  // -------------------------------------------------------------------------
  // CALLBACKS
  // -------------------------------------------------------------------------

  final VoidCallback? onSelect;
  final VoidCallback? onDetails;

  // -------------------------------------------------------------------------
  // COMPUTED
  // -------------------------------------------------------------------------

  bool get _enterprise {
    return isEnterprise ||
        planCode.toUpperCase() == 'ENTERPRISE';
  }

  bool get _free {
    return planCode.toUpperCase() == 'FREE' ||
        (price != null && price == 0);
  }

  bool get _highlighted {
    return isRecommended || isPopular || badge != BillingPlanBadge.none;
  }

  bool get _canSelect {
    return isAvailable &&
        !isLoading &&
        !isCurrentPlan &&
        onSelect != null;
  }

  String get _periodLabel {
    return period == BillingPlanPeriod.monthly
        ? '/ mois'
        : '/ an';
  }

  String get _formattedPrice {
    if (_enterprise) return 'Sur devis';

    if (price == null) return 'Tarif indisponible';

    if (_free || price == 0) return 'Gratuit';

    return '${price!.toStringAsFixed(2)} $currency';
  }

  String? get _formattedOriginalPrice {
    if (originalPrice == null || price == null) return null;

    if (originalPrice! <= price!) return null;

    return '${originalPrice!.toStringAsFixed(2)} $currency';
  }

  String? get _badgeLabel {
    if (isCurrentPlan || badge == BillingPlanBadge.current) {
      return 'PLAN ACTUEL';
    }

    if (_enterprise || badge == BillingPlanBadge.enterprise) {
      return 'ENTREPRISE';
    }

    if (isRecommended || badge == BillingPlanBadge.recommended) {
      return 'RECOMMANDÉ';
    }

    if (isPopular || badge == BillingPlanBadge.popular) {
      return 'POPULAIRE';
    }

    return null;
  }

  String get _actionLabel {
    if (buttonLabel != null && buttonLabel!.trim().isNotEmpty) {
      return buttonLabel!;
    }

    if (isLoading) return 'Chargement...';

    if (isCurrentPlan) return 'Plan actuel';

    if (!isAvailable) return 'Indisponible';

    if (_enterprise) return 'Contacter l’équipe';

    if (_free) return 'Choisir gratuitement';

    return 'Choisir ce plan';
  }

  // -------------------------------------------------------------------------
  // BUILD
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final borderColor = isCurrentPlan
        ? colors.tertiary
        : _highlighted
            ? colors.primary
            : colors.outlineVariant;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor,
          width: isCurrentPlan || _highlighted ? 2 : 1,
        ),
        boxShadow: _highlighted
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_badgeLabel != null) _buildBadge(context),
          Padding(
            padding: EdgeInsets.all(compact ? 15 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPlanIdentity(context),
                SizedBox(height: compact ? 16 : 22),
                _buildPricing(context),
                SizedBox(height: compact ? 16 : 22),
                _buildDivider(context),
                SizedBox(height: compact ? 14 : 18),
                _buildFeaturesTitle(context),
                const SizedBox(height: 12),
                _buildFeatures(context),
                if (showLimits && limits.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _buildLimits(context),
                ],
                const SizedBox(height: 22),
                _buildActionButton(context),
                if (onDetails != null) ...[
                  const SizedBox(height: 8),
                  _buildDetailsButton(context),
                ],
                if (!isAvailable) ...[
                  const SizedBox(height: 10),
                  _buildUnavailableNotice(context),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // BADGE
  // -------------------------------------------------------------------------

  Widget _buildBadge(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final isCurrent = isCurrentPlan ||
        badge == BillingPlanBadge.current;

    final background = isCurrent
        ? colors.tertiary
        : colors.primary;

    final label = _badgeLabel!;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(18),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isCurrent) ...[
            const Icon(
              Icons.check_circle_outline,
              color: Colors.white,
              size: 15,
            ),
            const SizedBox(width: 7),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PLAN IDENTITY
  // -------------------------------------------------------------------------

  Widget _buildPlanIdentity(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                planName,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: colors.primary,
                size: 23,
              ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          description?.trim().isNotEmpty == true
              ? description!
              : _defaultDescription,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  String get _defaultDescription {
    switch (planCode.toUpperCase()) {
      case 'FREE':
        return 'Les fonctionnalités essentielles pour démarrer.';
      case 'STARTER':
        return 'Les outils essentiels pour développer votre activité.';
      case 'PRO':
        return 'Des fonctionnalités avancées pour accélérer votre croissance.';
      case 'ENTERPRISE':
        return 'Une solution adaptée aux besoins de votre organisation.';
      default:
        return 'Une formule SONA S.I adaptée à votre activité.';
    }
  }

  // -------------------------------------------------------------------------
  // PRICING
  // -------------------------------------------------------------------------

  Widget _buildPricing(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (_enterprise) {
      return _buildEnterprisePrice(context);
    }

    if (price == null) {
      return _buildUnavailablePrice(context);
    }

    if (_free || price == 0) {
      return _buildFreePrice(context);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 5,
          children: [
            Text(
              _formattedPrice,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: colors.primary,
              ),
            ),
            if (_formattedOriginalPrice != null)
              Text(
                _formattedOriginalPrice!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
          ],
        ),
        if (showPeriodSelectorLabel)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              _periodLabel,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        if (period == BillingPlanPeriod.yearly &&
            annualDiscountPercent != null &&
            annualDiscountPercent! > 0)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: _discountLabel(context),
          ),
      ],
    );
  }

  Widget _buildFreePrice(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gratuit',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Sans frais d’abonnement',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildEnterprisePrice(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sur devis',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Tarification personnalisée selon vos besoins.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildUnavailablePrice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(
          Icons.info_outline,
          color: colors.onSurfaceVariant,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Le tarif n’est pas encore disponible pour cette devise.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _discountLabel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${annualDiscountPercent!.toStringAsFixed(0)} % de réduction annuelle',
        style: TextStyle(
          color: colors.onSecondaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DIVIDER
  // -------------------------------------------------------------------------

  Widget _buildDivider(BuildContext context) {
    return Divider(
      height: 1,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }

  // -------------------------------------------------------------------------
  // FEATURES
  // -------------------------------------------------------------------------

  Widget _buildFeaturesTitle(BuildContext context) {
    return Text(
      'Fonctionnalités incluses',
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  Widget _buildFeatures(BuildContext context) {
    if (features.isEmpty) {
      return Text(
        'Les fonctionnalités seront communiquées '
        'par le système de facturation.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
    }

    final visible = showAllFeatures
        ? features
        : features.take(maxVisibleFeatures).toList();

    return Column(
      children: [
        ...visible.map(
          (feature) => _featureItem(context, feature),
        ),
        if (!showAllFeatures && features.length > maxVisibleFeatures)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '+ ${features.length - maxVisibleFeatures} autres fonctionnalités',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _featureItem(
    BuildContext context,
    BillingPlanFeature feature,
  ) {
    final colors = Theme.of(context).colorScheme;

    final iconColor = feature.included
        ? colors.primary
        : colors.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            feature.included
                ? Icons.check_circle_outline
                : Icons.remove_circle_outline,
            color: iconColor,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: feature.highlight
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: feature.included
                        ? colors.onSurface
                        : colors.onSurfaceVariant,
                    decoration: feature.included
                        ? null
                        : TextDecoration.lineThrough,
                  ),
                ),
                if (feature.description != null &&
                    feature.description!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      feature.description!,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (feature.value != null &&
                    feature.value!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      feature.value!,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // LIMITS
  // -------------------------------------------------------------------------

  Widget _buildLimits(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Limites du plan',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        ...limits.entries.map((entry) {
          return _limitItem(
            context,
            entry.key,
            entry.value,
          );
        }),
      ],
    );
  }

  Widget _limitItem(
    BuildContext context,
    String name,
    dynamic value,
  ) {
    final colors = Theme.of(context).colorScheme;

    final label = name
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');

    final formattedValue = value == null
        ? 'Non défini'
        : value.toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            Icons.tune,
            size: 16,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Text(
            formattedValue,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // ACTION
  // -------------------------------------------------------------------------

  Widget _buildActionButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final buttonColor = isCurrentPlan
        ? colors.surfaceContainerHighest
        : colors.primary;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: _canSelect ? onSelect : null,
        style: FilledButton.styleFrom(
          backgroundColor: buttonColor,
          disabledBackgroundColor: colors.surfaceContainerHighest,
          foregroundColor: isCurrentPlan
              ? colors.onSurface
              : colors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 19,
                width: 19,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                _actionLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _buildDetailsButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: onDetails,
        child: const Text('Voir les détails'),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // UNAVAILABLE
  // -------------------------------------------------------------------------

  Widget _buildUnavailableNotice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: 16,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            'Ce plan n’est actuellement pas disponible.',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}
