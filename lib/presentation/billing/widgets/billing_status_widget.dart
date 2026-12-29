
 // lib/presentation/billing/widgets/billing_status_widget.dart

import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// SONA S.I — BILLING STATUS WIDGET
///
/// Composant de présentation du statut d'un abonnement.
///
/// Les statuts et dates doivent être fournis par le backend.
/// Ce widget ne décide jamais si un utilisateur a réellement accès
/// à une fonctionnalité payante.
///
/// Le contrôle des accès, de la période de grâce et des paiements
/// reste exclusivement sous la responsabilité du backend.
/// ---------------------------------------------------------------------------

enum BillingSubscriptionStatus {
  free,
  trialing,
  active,
  pending,
  pastDue,
  suspended,
  cancelled,
  expired,
  incomplete,
  unknown,
}

enum BillingStatusAppearance {
  compact,
  detailed,
  banner,
}

class BillingStatusWidget extends StatelessWidget {
  const BillingStatusWidget({
    super.key,
    required this.status,
    this.planName,
    this.subscriptionId,
    this.startedAt,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.nextBillingDate,
    this.trialEndsAt,
    this.gracePeriodEndsAt,
    this.cancelledAt,
    this.expiredAt,
    this.daysRemaining,
    this.isManualRenewal = true,
    this.isRenewalRequired = false,
    this.hasPendingPayment = false,
    this.isInGracePeriod = false,
    this.autoRenew = false,
    this.message,
    this.currency,
    this.amount,
    this.appearance = BillingStatusAppearance.detailed,
    this.showDates = true,
    this.showActions = true,
    this.showPlanName = true,
    this.showStatusIcon = true,
    this.onRenew,
    this.onPay,
    this.onManage,
    this.onViewHistory,
  });

  // -------------------------------------------------------------------------
  // SUBSCRIPTION DATA
  // -------------------------------------------------------------------------

  final BillingSubscriptionStatus status;
  final String? planName;
  final String? subscriptionId;

  final DateTime? startedAt;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? nextBillingDate;
  final DateTime? trialEndsAt;
  final DateTime? gracePeriodEndsAt;
  final DateTime? cancelledAt;
  final DateTime? expiredAt;

  final int? daysRemaining;

  // -------------------------------------------------------------------------
  // BILLING CONFIGURATION
  // -------------------------------------------------------------------------

  final bool isManualRenewal;
  final bool isRenewalRequired;
  final bool hasPendingPayment;
  final bool isInGracePeriod;
  final bool autoRenew;

  final String? currency;
  final num? amount;
  final String? message;

  // -------------------------------------------------------------------------
  // PRESENTATION
  // -------------------------------------------------------------------------

  final BillingStatusAppearance appearance;
  final bool showDates;
  final bool showActions;
  final bool showPlanName;
  final bool showStatusIcon;

  // -------------------------------------------------------------------------
  // CALLBACKS
  // -------------------------------------------------------------------------

  final VoidCallback? onRenew;
  final VoidCallback? onPay;
  final VoidCallback? onManage;
  final VoidCallback? onViewHistory;

  // -------------------------------------------------------------------------
  // STATUS COMPUTED
  // -------------------------------------------------------------------------

  bool get _isProblem {
    return status == BillingSubscriptionStatus.pastDue ||
        status == BillingSubscriptionStatus.suspended ||
        status == BillingSubscriptionStatus.expired ||
        status == BillingSubscriptionStatus.incomplete;
  }

  bool get _requiresPayment {
    return isRenewalRequired ||
        hasPendingPayment ||
        status == BillingSubscriptionStatus.pastDue ||
        status == BillingSubscriptionStatus.pending ||
        status == BillingSubscriptionStatus.incomplete;
  }

  bool get _isActive {
    return status == BillingSubscriptionStatus.active ||
        status == BillingSubscriptionStatus.trialing ||
        status == BillingSubscriptionStatus.free;
  }

  // -------------------------------------------------------------------------
  // STATUS LABEL
  // -------------------------------------------------------------------------

  String get _statusLabel {
    switch (status) {
      case BillingSubscriptionStatus.free:
        return 'GRATUIT';
      case BillingSubscriptionStatus.trialing:
        return 'PÉRIODE D’ESSAI';
      case BillingSubscriptionStatus.active:
        return 'ACTIF';
      case BillingSubscriptionStatus.pending:
        return 'EN ATTENTE';
      case BillingSubscriptionStatus.pastDue:
        return 'PAIEMENT EN RETARD';
      case BillingSubscriptionStatus.suspended:
        return 'SUSPENDU';
      case BillingSubscriptionStatus.cancelled:
        return 'ANNULÉ';
      case BillingSubscriptionStatus.expired:
        return 'EXPIRÉ';
      case BillingSubscriptionStatus.incomplete:
        return 'INCOMPLET';
      case BillingSubscriptionStatus.unknown:
        return 'STATUT INCONNU';
    }
  }

  String get _statusDescription {
    if (message != null && message!.trim().isNotEmpty) {
      return message!;
    }

    switch (status) {
      case BillingSubscriptionStatus.free:
        return 'Vous utilisez le plan gratuit de SONA S.I.';
      case BillingSubscriptionStatus.trialing:
        return 'Votre période d’essai est actuellement active.';
      case BillingSubscriptionStatus.active:
        return 'Votre abonnement est actif.';
      case BillingSubscriptionStatus.pending:
        return 'Votre paiement ou votre activation est en attente.';
      case BillingSubscriptionStatus.pastDue:
        return 'Un renouvellement ou un paiement est nécessaire.';
      case BillingSubscriptionStatus.suspended:
        return 'Votre abonnement est actuellement suspendu.';
      case BillingSubscriptionStatus.cancelled:
        return 'Votre abonnement a été annulé.';
      case BillingSubscriptionStatus.expired:
        return 'La période de votre abonnement est terminée.';
      case BillingSubscriptionStatus.incomplete:
        return 'Votre abonnement nécessite une action supplémentaire.';
      case BillingSubscriptionStatus.unknown:
        return 'Le statut de votre abonnement est indisponible.';
    }
  }

  // -------------------------------------------------------------------------
  // DATE HELPERS
  // -------------------------------------------------------------------------

  String _formatDate(DateTime? date) {
    if (date == null) return 'Non renseignée';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();

    return '$day/$month/$year';
  }

  String _formatAmount() {
    if (amount == null) return 'Non renseigné';

    return '${amount!.toStringAsFixed(2)} ${currency ?? 'USD'}';
  }

  // -------------------------------------------------------------------------
  // COLORS
  // -------------------------------------------------------------------------

  Color _statusColor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    switch (status) {
      case BillingSubscriptionStatus.free:
        return colors.secondary;
      case BillingSubscriptionStatus.trialing:
        return colors.tertiary;
      case BillingSubscriptionStatus.active:
        return Colors.green.shade700;
      case BillingSubscriptionStatus.pending:
        return Colors.orange.shade700;
      case BillingSubscriptionStatus.pastDue:
        return Colors.deepOrange;
      case BillingSubscriptionStatus.suspended:
        return colors.error;
      case BillingSubscriptionStatus.cancelled:
        return colors.onSurfaceVariant;
      case BillingSubscriptionStatus.expired:
        return colors.error;
      case BillingSubscriptionStatus.incomplete:
        return Colors.orange.shade800;
      case BillingSubscriptionStatus.unknown:
        return colors.onSurfaceVariant;
    }
  }

  IconData get _statusIcon {
    switch (status) {
      case BillingSubscriptionStatus.free:
        return Icons.card_giftcard_outlined;
      case BillingSubscriptionStatus.trialing:
        return Icons.hourglass_top_rounded;
      case BillingSubscriptionStatus.active:
        return Icons.check_circle_outline;
      case BillingSubscriptionStatus.pending:
        return Icons.pending_outlined;
      case BillingSubscriptionStatus.pastDue:
        return Icons.warning_amber_rounded;
      case BillingSubscriptionStatus.suspended:
        return Icons.pause_circle_outline;
      case BillingSubscriptionStatus.cancelled:
        return Icons.cancel_outlined;
      case BillingSubscriptionStatus.expired:
        return Icons.event_busy_outlined;
      case BillingSubscriptionStatus.incomplete:
        return Icons.error_outline;
      case BillingSubscriptionStatus.unknown:
        return Icons.help_outline;
    }
  }

  // -------------------------------------------------------------------------
  // BUILD
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    switch (appearance) {
      case BillingStatusAppearance.compact:
        return _buildCompact(context);
      case BillingStatusAppearance.detailed:
        return _buildDetailed(context);
      case BillingStatusAppearance.banner:
        return _buildBanner(context);
    }
  }

  // -------------------------------------------------------------------------
  // COMPACT
  // -------------------------------------------------------------------------

  Widget _buildCompact(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = _statusColor(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          if (showStatusIcon) ...[
            Icon(
              _statusIcon,
              size: 19,
              color: color,
            ),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusLabel,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.4,
                  ),
                ),
                if (showPlanName && planName != null)
                  Text(
                    planName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (daysRemaining != null)
            Text(
              '$daysRemaining j',
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DETAILED
  // -------------------------------------------------------------------------

  Widget _buildDetailed(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = _statusColor(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _isProblem
              ? color.withValues(alpha: 0.55)
              : colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context, color),
          const SizedBox(height: 15),
          Text(
            _statusDescription,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          if (showDates) ...[
            const SizedBox(height: 17),
            Divider(color: colors.outlineVariant),
            const SizedBox(height: 12),
            _buildDates(context),
          ],
          if (isInGracePeriod || gracePeriodEndsAt != null)
            _buildGraceNotice(context),
          if (isManualRenewal && _isActive)
            _buildManualRenewalNotice(context),
          if (hasPendingPayment)
            _buildPendingPaymentNotice(context),
          if (showActions) ...[
            const SizedBox(height: 17),
            _buildActions(context),
          ],
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // HEADER
  // -------------------------------------------------------------------------

  Widget _buildHeader(
    BuildContext context,
    Color color,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            _statusIcon,
            color: color,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'État de l’abonnement',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _statusLabel,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (showPlanName && planName != null)
                Text(
                  planName!,
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        if (daysRemaining != null)
          _buildDaysRemaining(context),
      ],
    );
  }

  Widget _buildDaysRemaining(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$daysRemaining jours',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DATES
  // -------------------------------------------------------------------------

  Widget _buildDates(BuildContext context) {
    final rows = <_BillingDateRow>[
      if (startedAt != null)
        _BillingDateRow(
          label: 'Date de début',
          value: _formatDate(startedAt),
          icon: Icons.play_circle_outline,
        ),
      if (currentPeriodStart != null)
        _BillingDateRow(
          label: 'Début de période',
          value: _formatDate(currentPeriodStart),
          icon: Icons.calendar_today_outlined,
        ),
      if (currentPeriodEnd != null)
        _BillingDateRow(
          label: 'Fin de période',
          value: _formatDate(currentPeriodEnd),
          icon: Icons.event_outlined,
        ),
      if (nextBillingDate != null)
        _BillingDateRow(
          label: 'Prochaine échéance',
          value: _formatDate(nextBillingDate),
          icon: Icons.payment_outlined,
        ),
      if (trialEndsAt != null)
        _BillingDateRow(
          label: 'Fin de l’essai',
          value: _formatDate(trialEndsAt),
          icon: Icons.hourglass_bottom,
        ),
      if (cancelledAt != null)
        _BillingDateRow(
          label: 'Date d’annulation',
          value: _formatDate(cancelledAt),
          icon: Icons.event_busy_outlined,
        ),
      if (expiredAt != null)
        _BillingDateRow(
          label: 'Date d’expiration',
          value: _formatDate(expiredAt),
          icon: Icons.history,
        ),
    ];

    if (rows.isEmpty) {
      return Text(
        'Les dates de facturation ne sont pas encore disponibles.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(
                row.icon,
                size: 17,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  row.label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                row.value,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // -------------------------------------------------------------------------
  // GRACE PERIOD
  // -------------------------------------------------------------------------

  Widget _buildGraceNotice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.access_time,
            color: Colors.orange,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Période de grâce',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.deepOrange,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gracePeriodEndsAt != null
                      ? 'Période de grâce jusqu’au '
                          '${_formatDate(gracePeriodEndsAt)}.'
                      : 'Une période de grâce est signalée '
                          'par le système de facturation.',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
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
  // MANUAL RENEWAL
  // -------------------------------------------------------------------------

  Widget _buildManualRenewalNotice(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.touch_app_outlined,
            color: colors.primary,
            size: 19,
          ),
          const SizedBox(width: 9),
          const Expanded(
            child: Text(
              'Renouvellement manuel : vous devrez confirmer '
              'le paiement pour renouveler votre abonnement. '
              'Aucun prélèvement automatique ne sera effectué.',
              style: TextStyle(fontSize: 11, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // PENDING PAYMENT
  // -------------------------------------------------------------------------

  Widget _buildPendingPaymentNotice(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.pending_actions,
            color: Colors.orange,
            size: 19,
          ),
          const SizedBox(width: 9),
          const Expanded(
            child: Text(
              'Une opération de paiement nécessite une vérification.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // ACTIONS
  // -------------------------------------------------------------------------

  Widget _buildActions(BuildContext context) {
    final actions = <Widget>[];

    if (_requiresPayment && onPay != null) {
      actions.add(
        Expanded(
          child: FilledButton.icon(
            onPressed: onPay,
            icon: const Icon(Icons.payment_outlined, size: 18),
            label: const Text('Payer'),
          ),
        ),
      );
    } else if (onRenew != null &&
        (isRenewalRequired ||
            status == BillingSubscriptionStatus.active ||
            status == BillingSubscriptionStatus.expired)) {
      actions.add(
        Expanded(
          child: FilledButton.icon(
            onPressed: onRenew,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Renouveler'),
          ),
        ),
      );
    }

    if (onManage != null) {
      if (actions.isNotEmpty) {
        actions.add(const SizedBox(width: 9));
      }

      actions.add(
        Expanded(
          child: OutlinedButton(
            onPressed: onManage,
            child: const Text('Gérer'),
          ),
        ),
      );
    }

    if (actions.isNotEmpty) {
      return Row(children: actions);
    }

    if (onViewHistory != null) {
      return SizedBox(
        width: double.infinity,
        child: TextButton.icon(
          onPressed: onViewHistory,
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Voir l’historique'),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // -------------------------------------------------------------------------
  // BANNER
  // -------------------------------------------------------------------------

  Widget _buildBanner(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = _statusColor(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _statusIcon,
            color: color,
            size: 23,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusLabel,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _statusDescription,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_requiresPayment && onPay != null)
            TextButton(
              onPressed: onPay,
              child: const Text('Payer'),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PRIVATE DATE ROW
// ---------------------------------------------------------------------------

class _BillingDateRow {
  const _BillingDateRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}
