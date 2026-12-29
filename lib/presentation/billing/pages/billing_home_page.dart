
 // lib/presentation/billing/pages/billing_home_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/billing_provider.dart';
import '../billing_routes.dart';

/// =============================================================
/// SONA S.I — SUBSCRIPTION & BILLING DASHBOARD
///
/// Tableau de bord central de gestion des abonnements SaaS.
///
/// Fonctionnalités :
/// - Vue générale de facturation
/// - Abonnement actuel
/// - Échéances et renouvellement manuel
/// - Factures et transactions
/// - Utilisation et quotas
/// - Crédits
/// - Notifications
/// - Accès aux plans
/// - Permissions
///
/// Aucun paiement simulé.
/// Les paiements réels seront exécutés par le backend.
/// =============================================================

class BillingHomePage extends ConsumerStatefulWidget {
  const BillingHomePage({super.key});

  @override
  ConsumerState<BillingHomePage> createState() =>
      _BillingHomePageState();
}

class _BillingHomePageState
    extends ConsumerState<BillingHomePage> {
  bool _initialLoading = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadBilling();
    });
  }

  Future<void> _loadBilling() async {
    if (_initialLoading) return;

    _initialLoading = true;

    try {
      await ref
          .read(billingNotifierProvider.notifier)
          .loadBilling();
    } catch (_) {
      // L'état d'erreur est géré par le provider.
    } finally {
      _initialLoading = false;
    }
  }

  Future<void> _refresh() async {
    await ref
        .read(billingNotifierProvider.notifier)
        .loadBilling();
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(billingNotifierProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: const Text(
          'Facturation',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _FullErrorView(
          message: error.toString(),
          onRetry: _refresh,
        ),
        data: (billing) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _buildHeader(context),
                const SizedBox(height: 20),

                _buildSubscriptionSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildOverviewSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildRenewalSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildUsageSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildCreditsSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildInvoicesSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildTransactionsSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildNotificationsSection(
                  context,
                  billing,
                ),

                const SizedBox(height: 22),

                _buildManagementSection(context),

                if (billing.errorMessage != null) ...[
                  const SizedBox(height: 20),
                  _InlineErrorCard(
                    message: billing.errorMessage.toString(),
                  ),
                ],

                const SizedBox(height: 24),

                Center(
                  child: Text(
                    'SONA S.I • Subscription & Billing',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ===========================================================
  // HEADER
  // ===========================================================

  Widget _buildHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            colors.primary.withValues(alpha: 0.72),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.verified_user_outlined,
                color: Colors.white,
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Espace de facturation',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Gérez vos abonnements, vos paiements et '
            'les ressources de votre entreprise.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.security_rounded,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 7),
              Text(
                'Gestion sécurisée de la facturation',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================
  // SUBSCRIPTION
  // ===========================================================

  Widget _buildSubscriptionSection(
    BuildContext context,
    dynamic billing,
  ) {
    final subscription = billing.subscription;
    final hasSubscription = subscription != null;

    final planName = _value(
      subscription,
      'plan_name',
      fallback: _value(
        subscription,
        'plan_code',
        fallback: 'FREE',
      ),
    );

    final status = _value(
      subscription,
      'status',
      fallback: 'free',
    );

    final period = _value(
      subscription,
      'billing_period',
      fallback: '',
    );

    final endDate = _dateValue(
      subscription,
      'current_period_end',
    );

    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Mon abonnement',
          subtitle: 'Votre offre actuelle',
          icon: Icons.workspace_premium_rounded,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: colors.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      planName.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _StatusChip(status: status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                hasSubscription
                    ? 'Abonnement de votre entreprise'
                    : 'Vous utilisez actuellement le plan gratuit.',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              if (period.isNotEmpty || endDate != null) ...[
                const SizedBox(height: 17),
                const Divider(),
                const SizedBox(height: 10),
                if (period.isNotEmpty)
                  _InfoLine(
                    label: 'Périodicité',
                    value: _periodLabel(period),
                  ),
                if (endDate != null)
                  _InfoLine(
                    label: 'Fin de période',
                    value: _formatDate(endDate),
                  ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      BillingRoutes.plans,
                    );
                  },
                  icon: const Icon(
                    Icons.compare_arrows_rounded,
                  ),
                  label: const Text('Découvrir les offres'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================
  // OVERVIEW
  // ===========================================================

  Widget _buildOverviewSection(
    BuildContext context,
    dynamic billing,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Vue d’ensemble',
          subtitle: 'Activité de votre facturation',
          icon: Icons.dashboard_rounded,
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            _MetricCard(
              icon: Icons.receipt_long_rounded,
              title: 'Factures',
              value: '${billing.invoices.length}',
            ),
            _MetricCard(
              icon: Icons.payments_rounded,
              title: 'Transactions',
              value: '${billing.transactions.length}',
            ),
            _MetricCard(
              icon: Icons.pending_actions_rounded,
              title: 'Paiements en attente',
              value: '${billing.pendingPaymentsCount}',
            ),
            _MetricCard(
              icon: Icons.notifications_active_rounded,
              title: 'Notifications non lues',
              value: '${billing.unreadNotificationsCount}',
            ),
          ],
        ),
      ],
    );
  }

  // ===========================================================
  // RENEWAL
  // ===========================================================

  Widget _buildRenewalSection(
    BuildContext context,
    dynamic billing,
  ) {
    final subscription = billing.subscription;

    if (subscription == null) {
      return const SizedBox.shrink();
    }

    final status = _value(
      subscription,
      'status',
      fallback: '',
    ).toLowerCase();

    final endDate = _dateValue(
      subscription,
      'current_period_end',
    );

    final cancelAtPeriodEnd =
        _boolValue(subscription, 'cancel_at_period_end');

    final inGracePeriod = status == 'past_due';

    if (endDate == null &&
        !inGracePeriod &&
        !cancelAtPeriodEnd) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;

    final warning = inGracePeriod || cancelAtPeriodEnd;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: warning
            ? colors.errorContainer.withValues(alpha: 0.5)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: warning
              ? colors.error.withValues(alpha: 0.3)
              : colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                warning
                    ? Icons.warning_amber_rounded
                    : Icons.event_available_rounded,
                color: warning
                    ? colors.error
                    : colors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  inGracePeriod
                      ? 'Paiement à régulariser'
                      : cancelAtPeriodEnd
                          ? 'Fin d’abonnement programmée'
                          : 'Échéance de facturation',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (endDate != null) ...[
            const SizedBox(height: 12),
            Text(
              'Date : ${_formatDate(endDate)}',
              style: const TextStyle(fontSize: 13),
            ),
          ],
          if (inGracePeriod) ...[
            const SizedBox(height: 9),
            const Text(
              'Votre abonnement nécessite une régularisation. '
              'Vérifiez votre facture et effectuez le paiement '
              'depuis le parcours sécurisé.',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
          ],
          if (cancelAtPeriodEnd) ...[
            const SizedBox(height: 9),
            const Text(
              'Votre abonnement est programmé pour prendre fin '
              'à la fin de la période en cours.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================
  // USAGE & ENTITLEMENTS
  // ===========================================================

  Widget _buildUsageSection(
    BuildContext context,
    dynamic billing,
  ) {
    final periods = billing.usagePeriods as List;

    final entitlements = billing.entitlements as List;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Utilisation & quotas',
          subtitle: 'Suivi de vos ressources',
          icon: Icons.data_usage_rounded,
          trailing: TextButton(
            onPressed: () {
              _showDataList(
                context,
                title: 'Droits et fonctionnalités',
                items: entitlements,
                emptyMessage: 'Aucun droit disponible.',
              );
            },
            child: const Text('Détails'),
          ),
        ),
        const SizedBox(height: 12),
        if (periods.isEmpty)
          const _EmptyCard(
            icon: Icons.insights_rounded,
            message: 'Aucune donnée d’utilisation disponible.',
          )
        else
          ...periods.take(5).map((item) {
            final name = _value(
              item,
              'feature_name',
              fallback: _value(
                item,
                'feature_code',
                fallback: _value(
                  item,
                  'metric_code',
                  fallback: 'Ressource',
                ),
              ),
            );

            final used = _numberValue(
              item,
              'used',
              fallback: _numberValue(
                item,
                'usage',
              ),
            );

            final limit = _numberValue(
              item,
              'limit',
              fallback: _numberValue(
                item,
                'quota',
              ),
            );

            final unlimited =
                limit <= 0 ||
                _boolValue(item, 'is_unlimited');

            final progress = unlimited
                ? 0.0
                : (used / limit).clamp(0.0, 1.0);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerLow,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        unlimited
                            ? 'Selon usage'
                            : '${_formatNumber(used)} / '
                                '${_formatNumber(limit)}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: unlimited ? null : progress,
                      minHeight: 7,
                    ),
                  ),
                  if (!unlimited) ...[
                    const SizedBox(height: 7),
                    Text(
                      '${(progress * 100).round()} % utilisé',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall,
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  // ===========================================================
  // CREDITS
  // ===========================================================

  Widget _buildCreditsSection(
    BuildContext context,
    dynamic billing,
  ) {
    final credits = billing.credits as List;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Crédits de facturation',
          subtitle: 'Avoirs et crédits disponibles',
          icon: Icons.account_balance_rounded,
        ),
        const SizedBox(height: 12),
        if (credits.isEmpty)
          const _EmptyCard(
            icon: Icons.wallet_outlined,
            message: 'Aucun crédit disponible.',
          )
        else
          ...credits.take(3).map((credit) {
            final amount = _numberValue(
              credit,
              'remaining_amount',
              fallback: _numberValue(
                credit,
                'amount',
              ),
            );

            final currency = _value(
              credit,
              'currency',
              fallback: '',
            );

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.savings_outlined),
                ),
                title: Text(
                  '${_formatNumber(amount)} $currency',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  _value(
                    credit,
                    'description',
                    fallback: 'Crédit de facturation',
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  // ===========================================================
  // INVOICES
  // ===========================================================

  Widget _buildInvoicesSection(
    BuildContext context,
    dynamic billing,
  ) {
    final invoices = billing.invoices as List;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Factures',
          subtitle: 'Vos documents de facturation',
          icon: Icons.receipt_long_rounded,
          trailing: TextButton(
            onPressed: () {
              Navigator.pushNamed(
                context,
                BillingRoutes.history,
              );
            },
            child: const Text('Tout voir'),
          ),
        ),
        const SizedBox(height: 12),
        if (invoices.isEmpty)
          const _EmptyCard(
            icon: Icons.receipt_outlined,
            message: 'Aucune facture disponible.',
          )
        else
          ...invoices.take(3).map((invoice) {
            final number = _value(
              invoice,
              'invoice_number',
              fallback: _value(
                invoice,
                'id',
                fallback: 'Facture',
              ),
            );

            final status = _value(
              invoice,
              'status',
              fallback: 'unknown',
            );

            final amount = _numberValue(
              invoice,
              'total_amount',
              fallback: _numberValue(
                invoice,
                'amount',
              ),
            );

            final currency = _value(
              invoice,
              'currency',
              fallback: '',
            );

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.description_outlined),
                ),
                title: Text(
                  number,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${_formatNumber(amount)} $currency',
                ),
                trailing: _StatusChip(status: status),
              ),
            );
          }),
      ],
    );
  }

  // ===========================================================
  // TRANSACTIONS
  // ===========================================================

  Widget _buildTransactionsSection(
    BuildContext context,
    dynamic billing,
  ) {
    final transactions = billing.transactions as List;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Transactions récentes',
          subtitle: 'Suivi de vos opérations',
          icon: Icons.swap_horiz_rounded,
          trailing: TextButton(
            onPressed: () {
              Navigator.pushNamed(
                context,
                BillingRoutes.history,
              );
            },
            child: const Text('Historique'),
          ),
        ),
        const SizedBox(height: 12),
        if (transactions.isEmpty)
          const _EmptyCard(
            icon: Icons.payments_outlined,
            message: 'Aucune transaction disponible.',
          )
        else
          ...transactions.take(4).map((transaction) {
            final reference = _value(
              transaction,
              'transaction_reference',
              fallback: _value(
                transaction,
                'reference',
                fallback: 'Transaction',
              ),
            );

            final status = _value(
              transaction,
              'status',
              fallback: 'unknown',
            );

            final amount = _numberValue(
              transaction,
              'amount',
            );

            final currency = _value(
              transaction,
              'currency',
              fallback: '',
            );

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.payment_rounded),
                ),
                title: Text(
                  reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${_formatNumber(amount)} $currency',
                ),
                trailing: _StatusChip(status: status),
              ),
            );
          }),
      ],
    );
  }

  // ===========================================================
  // NOTIFICATIONS
  // ===========================================================

  Widget _buildNotificationsSection(
    BuildContext context,
    dynamic billing,
  ) {
    final notifications = billing.notifications as List;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Notifications',
          subtitle: 'Informations importantes',
          icon: Icons.notifications_active_rounded,
          trailing: TextButton(
            onPressed: () {
              _showDataList(
                context,
                title: 'Notifications de facturation',
                items: notifications,
                emptyMessage: 'Aucune notification.',
              );
            },
            child: const Text('Tout voir'),
          ),
        ),
        const SizedBox(height: 12),
        if (notifications.isEmpty)
          const _EmptyCard(
            icon: Icons.notifications_none_rounded,
            message: 'Vous êtes à jour.',
          )
        else
          ...notifications.take(3).map((notification) {
            final isRead =
                _boolValue(notification, 'is_read');

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: Icon(
                  isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                ),
                title: Text(
                  _value(
                    notification,
                    'title',
                    fallback: 'Notification',
                  ),
                ),
                subtitle: Text(
                  _value(
                    notification,
                    'message',
                    fallback: '',
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: isRead
                    ? const Icon(Icons.check_circle_outline)
                    : null,
                onTap: () async {
                  final id = _value(
                    notification,
                    'id',
                    fallback: '',
                  );

                  if (id.isEmpty || isRead) return;

                  try {
                    await ref
                        .read(billingNotifierProvider.notifier)
                        .markNotificationAsRead(id);

                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Notification marquée comme lue.'),
                      ),
                    );
                  } catch (e) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.toString()),
                      ),
                    );
                  }
                },
              ),
            );
          }),
      ],
    );
  }

  // ===========================================================
  // MANAGEMENT
  // ===========================================================

  Widget _buildManagementSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Gestion',
          subtitle: 'Paramètres et informations',
          icon: Icons.settings_rounded,
        ),
        const SizedBox(height: 12),
        _ManagementTile(
          icon: Icons.workspace_premium_outlined,
          title: 'Plans et abonnements',
          subtitle: 'Comparer les offres et les tarifs',
          onTap: () {
            Navigator.pushNamed(
              context,
              BillingRoutes.plans,
            );
          },
        ),
        _ManagementTile(
          icon: Icons.receipt_long_outlined,
          title: 'Historique complet',
          subtitle: 'Consulter les opérations et les factures',
          onTap: () {
            Navigator.pushNamed(
              context,
              BillingRoutes.history,
            );
          },
        ),
        _ManagementTile(
          icon: Icons.support_agent_outlined,
          title: 'Assistance facturation',
          subtitle: 'Contacter le support en cas de problème',
          onTap: () {
            _showSupportDialog(context);
          },
        ),
      ],
    );
  }

  // ===========================================================
  // SUPPORT
  // ===========================================================

  void _showSupportDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Assistance facturation'),
          content: const Text(
            'Si vous rencontrez un problème avec un paiement, '
            'une facture ou votre abonnement, contactez '
            'le support SONA S.I.',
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
  // GENERIC DATA LIST
  // ===========================================================

  void _showDataList(
    BuildContext context, {
    required String title,
    required List items,
    required String emptyMessage,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    title,
                    style: Theme.of(sheetContext)
                        .textTheme
                        .titleLarge,
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(child: Text(emptyMessage))
                      : ListView.builder(
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];

                            return ListTile(
                              title: Text(
                                _value(
                                  item,
                                  'title',
                                  fallback: _value(
                                    item,
                                    'name',
                                    fallback: _value(
                                      item,
                                      'feature_code',
                                      fallback: 'Élément',
                                    ),
                                  ),
                                ),
                              ),
                              subtitle: Text(
                                _value(
                                  item,
                                  'message',
                                  fallback: _value(
                                    item,
                                    'description',
                                    fallback: '',
                                  ),
                                ),
                              ),
                              trailing: item is Map &&
                                      item['status'] != null
                                  ? _StatusChip(
                                      status: item['status'].toString(),
                                    )
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// =============================================================
// SECTION HEADER
// =============================================================

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 22,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

// =============================================================
// METRIC CARD
// =============================================================

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _MetricCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: colors.primary,
            size: 22,
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// =============================================================
// STATUS CHIP
// =============================================================

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();

    Color color;

    switch (normalized) {
      case 'active':
      case 'succeeded':
      case 'success':
      case 'paid':
      case 'completed':
        color = Colors.green;
        break;

      case 'pending':
      case 'processing':
      case 'past_due':
      case 'draft':
        color = Colors.orange;
        break;

      case 'failed':
      case 'cancelled':
      case 'canceled':
      case 'suspended':
      case 'expired':
      case 'void':
        color = Theme.of(context).colorScheme.error;
        break;

      default:
        color = Theme.of(context).colorScheme.secondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        _statusLabel(normalized),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 9,
        ),
      ),
    );
  }

  String _statusLabel(String value) {
    switch (value) {
      case 'active':
        return 'ACTIF';
      case 'succeeded':
      case 'success':
      case 'paid':
        return 'PAYÉ';
      case 'pending':
        return 'EN ATTENTE';
      case 'processing':
        return 'EN COURS';
      case 'past_due':
        return 'À RÉGULARISER';
      case 'failed':
        return 'ÉCHOUÉ';
      case 'cancelled':
      case 'canceled':
        return 'ANNULÉ';
      case 'suspended':
        return 'SUSPENDU';
      case 'expired':
        return 'EXPIRÉ';
      case 'draft':
        return 'BROUILLON';
      default:
        return value.toUpperCase();
    }
  }
}

// =============================================================
// MANAGEMENT TILE
// =============================================================

class _ManagementTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        leading: Icon(icon),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

// =============================================================
// EMPTY STATE
// =============================================================

class _EmptyCard extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyCard({
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 30,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// ERROR
// =============================================================

class _InlineErrorCard extends StatelessWidget {
  final String message;

  const _InlineErrorCard({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: colors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.onErrorContainer,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FullErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _FullErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
            ),
            const SizedBox(height: 15),
            const Text(
              'Impossible de charger la facturation',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================
// INFO LINE
// =============================================================

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  const _InfoLine({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// DATA HELPERS
// =============================================================

String _value(
  dynamic object,
  String key, {
  String fallback = '',
}) {
  if (object is Map && object[key] != null) {
    return object[key].toString();
  }

  return fallback;
}

double _numberValue(
  dynamic object,
  String key, {
  double fallback = 0,
}) {
  if (object is! Map || object[key] == null) {
    return fallback;
  }

  final value = object[key];

  if (value is num) return value.toDouble();

  return double.tryParse(value.toString()) ?? fallback;
}

bool _boolValue(dynamic object, String key) {
  if (object is! Map) return false;

  final value = object[key];

  return value == true ||
      value == 1 ||
      value?.toString().toLowerCase() == 'true';
}

DateTime? _dateValue(
  dynamic object,
  String key,
) {
  final value = _value(object, key);

  if (value.isEmpty) return null;

  return DateTime.tryParse(value);
}

String _formatDate(DateTime date) {
  final local = date.toLocal();

  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');

  return '$day/$month/${local.year}';
}

String _formatNumber(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  }

  return value.toStringAsFixed(2);
}

String _periodLabel(String period) {
  switch (period.toLowerCase()) {
    case 'monthly':
      return 'Mensuelle';
    case 'yearly':
      return 'Annuelle';
    default:
      return period;
  }
}
