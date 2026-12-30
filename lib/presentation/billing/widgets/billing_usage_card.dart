
// lib/presentation/billing/widgets/billing_usage_card.dart

import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// NYIKA IA — BILLING USAGE CARD
///
/// Affiche la consommation des ressources d'un compte entreprise.
///
/// Les valeurs doivent provenir du backend.
/// Ce widget ne calcule pas les droits d'accès et ne bloque aucune opération.
/// Le contrôle réel des quotas doit être effectué côté serveur.
/// ---------------------------------------------------------------------------

enum BillingUsageStatus {
  normal,
  warning,
  critical,
  exceeded,
  unlimited,
}

class BillingUsageItem {
  const BillingUsageItem({
    required this.code,
    required this.name,
    required this.used,
    this.limit,
    this.unit,
    this.description,
    this.icon,
    this.warningThreshold = 0.80,
    this.criticalThreshold = 0.95,
    this.color,
    this.isUnlimited = false,
  });

  final String code;
  final String name;
  final num used;
  final num? limit;
  final String? unit;
  final String? description;
  final IconData? icon;
  final double warningThreshold;
  final double criticalThreshold;
  final Color? color;
  final bool isUnlimited;

  double get ratio {
    if (isUnlimited || limit == null || limit! <= 0) {
      return 0;
    }

    return (used / limit!).clamp(0.0, 1.0).toDouble();
  }

  double get rawRatio {
    if (isUnlimited || limit == null || limit! <= 0) {
      return 0;
    }

    return used / limit!;
  }

  BillingUsageStatus get status {
    if (isUnlimited || limit == null) {
      return BillingUsageStatus.unlimited;
    }

    if (limit! <= 0 || used >= limit!) {
      return BillingUsageStatus.exceeded;
    }

    if (ratio >= criticalThreshold) {
      return BillingUsageStatus.critical;
    }

    if (ratio >= warningThreshold) {
      return BillingUsageStatus.warning;
    }

    return BillingUsageStatus.normal;
  }

  num get remaining {
    if (isUnlimited || limit == null) return 0;

    final result = limit! - used;
    return result < 0 ? 0 : result;
  }
}

class BillingUsageCard extends StatelessWidget {
  const BillingUsageCard({
    super.key,
    required this.item,
    this.onTap,
    this.onUpgrade,
    this.compact = false,
    this.showDescription = true,
    this.showRemaining = true,
    this.showPercentage = true,
    this.showUpgradeAction = false,
    this.showStatus = true,
  });

  final BillingUsageItem item;
  final VoidCallback? onTap;
  final VoidCallback? onUpgrade;

  final bool compact;
  final bool showDescription;
  final bool showRemaining;
  final bool showPercentage;
  final bool showUpgradeAction;
  final bool showStatus;

  // -------------------------------------------------------------------------
  // FORMATTING
  // -------------------------------------------------------------------------

  String _formatNumber(num value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(2);
  }

  String get _usageLabel {
    if (item.isUnlimited || item.limit == null) {
      return '${_formatNumber(item.used)} ${item.unit ?? ''}'.trim();
    }

    return '${_formatNumber(item.used)} / '
        '${_formatNumber(item.limit!)} ${item.unit ?? ''}'.trim();
  }

  String get _remainingLabel {
    if (item.isUnlimited || item.limit == null) {
      return 'Utilisation sans limite configurée';
    }

    if (item.remaining == 0) {
      return 'Limite atteinte';
    }

    return '${_formatNumber(item.remaining)} '
        '${item.unit ?? ''} restant'.trim();
  }

  String get _percentageLabel {
    if (item.isUnlimited || item.limit == null) {
      return 'Illimité';
    }

    return '${(item.rawRatio * 100).round()} %';
  }

  String get _statusLabel {
    switch (item.status) {
      case BillingUsageStatus.normal:
        return 'Normal';
      case BillingUsageStatus.warning:
        return 'Attention';
      case BillingUsageStatus.critical:
        return 'Presque atteint';
      case BillingUsageStatus.exceeded:
        return 'Limite atteinte';
      case BillingUsageStatus.unlimited:
        return 'Illimité';
    }
  }

  // -------------------------------------------------------------------------
  // COLORS
  // -------------------------------------------------------------------------

  Color _statusColor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    switch (item.status) {
      case BillingUsageStatus.normal:
        return item.color ?? colors.primary;
      case BillingUsageStatus.warning:
        return Colors.orange.shade700;
      case BillingUsageStatus.critical:
        return Colors.deepOrange;
      case BillingUsageStatus.exceeded:
        return colors.error;
      case BillingUsageStatus.unlimited:
        return colors.tertiary;
    }
  }

  // -------------------------------------------------------------------------
  // BUILD
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = _statusColor(context);

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(compact ? 13 : 17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: colors.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, statusColor),
              SizedBox(height: compact ? 12 : 17),
              _buildUsageValue(context),
              const SizedBox(height: 10),
              _buildProgressBar(context, statusColor),
              if (showRemaining) ...[
                const SizedBox(height: 9),
                _buildRemaining(context, statusColor),
              ],
              if (showDescription &&
                  item.description != null &&
                  item.description!.isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(
                  item.description!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              if (showUpgradeAction &&
                  item.status != BillingUsageStatus.normal &&
                  item.status != BillingUsageStatus.unlimited &&
                  onUpgrade != null) ...[
                const SizedBox(height: 12),
                _buildUpgradeAction(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // HEADER
  // -------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    Color statusColor,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      children: [
        Container(
          width: compact ? 35 : 42,
          height: compact ? 35 : 42,
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            item.icon ?? Icons.data_usage,
            color: statusColor,
            size: compact ? 19 : 22,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (showStatus)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    _statusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (showPercentage)
          Text(
            _percentageLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              color: statusColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        if (onTap != null) ...[
          const SizedBox(width: 5),
          Icon(
            Icons.chevron_right,
            color: colors.onSurfaceVariant,
            size: 20,
          ),
        ],
      ],
    );
  }

  // -------------------------------------------------------------------------
  // USAGE VALUE
  // -------------------------------------------------------------------------

  Widget _buildUsageValue(BuildContext context) {
    return Text(
      _usageLabel,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  // -------------------------------------------------------------------------
  // PROGRESS
  // -------------------------------------------------------------------------

  Widget _buildProgressBar(
    BuildContext context,
    Color statusColor,
  ) {
    final colors = Theme.of(context).colorScheme;

    if (item.isUnlimited || item.limit == null) {
      return Container(
        height: 7,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: LinearProgressIndicator(
        value: item.ratio,
        minHeight: 7,
        backgroundColor: colors.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // REMAINING
  // -------------------------------------------------------------------------

  Widget _buildRemaining(
    BuildContext context,
    Color statusColor,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(
          item.status == BillingUsageStatus.exceeded
              ? Icons.warning_amber_rounded
              : Icons.info_outline,
          size: 15,
          color: statusColor,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _remainingLabel,
            style: TextStyle(
              fontSize: 11,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // UPGRADE
  // -------------------------------------------------------------------------

  Widget _buildUpgradeAction(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onUpgrade,
        icon: const Icon(
          Icons.trending_up,
          size: 17,
        ),
        label: const Text('Découvrir les autres plans'),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// BILLING USAGE SUMMARY
///
/// Présente plusieurs ressources sous forme de grille responsive.
/// ---------------------------------------------------------------------------

class BillingUsageSummary extends StatelessWidget {
  const BillingUsageSummary({
    super.key,
    required this.items,
    this.title = 'Utilisation de votre abonnement',
    this.subtitle,
    this.onUpgrade,
    this.crossAxisCount = 2,
    this.compact = true,
    this.showUpgradeActions = false,
  });

  final List<BillingUsageItem> items;
  final String title;
  final String? subtitle;
  final VoidCallback? onUpgrade;
  final int crossAxisCount;
  final bool compact;
  final bool showUpgradeActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (items.isEmpty) {
      return _buildEmptyState(context);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 500
                ? 1
                : crossAxisCount.clamp(1, 4);

            final spacing = 12.0;
            final width = (constraints.maxWidth -
                    (spacing * (columns - 1))) /
                columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: items.map((item) {
                return SizedBox(
                  width: width,
                  child: BillingUsageCard(
                    item: item,
                    compact: compact,
                    showUpgradeAction: showUpgradeActions,
                    onUpgrade: onUpgrade,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.analytics_outlined,
            size: 36,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          const Text(
            'Aucune donnée de consommation disponible.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
