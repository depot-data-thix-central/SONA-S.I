
 // lib/presentation/billing/pages/billing_home_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../billing_routes.dart';
import '../providers/billing_provider.dart';

/// SONA S.I — BILLING HOME
///
/// Tableau de bord central de facturation.
///
/// Modules :
/// - Résumé de l'abonnement.
/// - Statut de facturation.
/// - Informations du compte.
/// - Utilisation des ressources.
/// - Historique des paiements.
/// - Factures.
/// - Crédits.
/// - Renouvellement manuel.
/// - Gestion des abonnements.
///
/// IMPORTANT :
/// Les montants, droits, statuts et échéances doivent être confirmés
/// par le backend. L'interface ne doit jamais activer un abonnement
/// ou valider un paiement elle-même.

class BillingHomePage extends ConsumerStatefulWidget {
  const BillingHomePage({
    super.key,
    this.companyId,
  });

  final String? companyId;

  @override
  ConsumerState<BillingHomePage> createState() => _BillingHomePageState();
}

class _BillingHomePageState extends ConsumerState<BillingHomePage> {
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadDashboard();
    });
  }

  // -------------------------------------------------------------------------
  // DATA
  // -------------------------------------------------------------------------

  Future<void> _loadDashboard() async {
    if (_isRefreshing) return;

    setState(() {
      _isRefreshing = true;
    });

    try {
      await ref
          .read(billingNotifierProvider.notifier)
          .loadBilling();
    } catch (_) {
      // L'état d'erreur est géré par le provider.
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  // -------------------------------------------------------------------------
  // NAVIGATION
  // -------------------------------------------------------------------------

  void _navigate(String route) {
    Navigator.of(context).pushNamed(route);
  }

  void _openPlans() {
    _navigate(BillingRoutes.plans);
  }

  void _openHistory() {
    _navigate(BillingRoutes.history);
  }

  void _openInvoices() {
    _navigate(BillingRoutes.history);
  }

  void _openCheckout() {
    _openPlans();
  }

  // -------------------------------------------------------------------------
  // HELPERS
  // -------------------------------------------------------------------------

  String _readString(
    Map<String, dynamic>? data,
    String key, {
    String fallback = '—',
  }) {
    final value = data?[key];

    if (value == null) return fallback;

    final text = value.toString().trim();

    return text.isEmpty ? fallback : text;
  }

  num? _readNumber(
    Map<String, dynamic>? data,
    String key,
  ) {
    final value = data?[key];

    if (value is num) return value;

    if (value is String) {
      return num.tryParse(value);
    }

    return null;
  }

  String _formatMoney(
    num? amount,
    String? currency,
  ) {
    if (amount == null) return 'Non disponible';

    final code = currency?.isNotEmpty == true ? currency! : 'USD';

    return '${amount.toStringAsFixed(2)} $code';
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Non définie';

    DateTime? date;

    if (value is DateTime) {
      date = value;
    } else if (value is String) {
      date = DateTime.tryParse(value);
    }

    if (date == null) return 'Non définie';

    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();

    return '$day/$month/$year';
  }

  Color _statusColor(
    BuildContext context,
    String status,
  ) {
    final colors = Theme.of(context).colorScheme;

    switch (status.toLowerCase()) {
      case 'active':
      case 'paid':
      case 'success':
      case 'succeeded':
      case 'completed':
        return Colors.green;

      case 'past_due':
      case 'pending':
      case 'processing':
      case 'trialing':
        return Colors.orange;

      case 'suspended':
      case 'cancelled':
      case 'canceled':
      case 'failed':
      case 'expired':
      case 'unpaid':
        return colors.error;

      default:
        return colors.onSurfaceVariant;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return 'Actif';
      case 'trialing':
        return 'Période de grâce';
      case 'past_due':
        return 'Paiement en retard';
      case 'suspended':
        return 'Suspendu';
      case 'cancelled':
      case 'canceled':
        return 'Annulé';
      case 'expired':
        return 'Expiré';
      case 'pending':
        return 'En attente';
      case 'processing':
        return 'En traitement';
      case 'paid':
      case 'success':
      case 'succeeded':
      case 'completed':
        return 'Payé';
      case 'failed':
        return 'Échec';
      case 'unpaid':
        return 'Non payé';
      default:
        return status.isEmpty ? 'Inconnu' : status;
    }
  }

  // -------------------------------------------------------------------------
  // BUILD
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final billingAsync = ref.watch(billingNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Facturation'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _isRefreshing ? null : _loadDashboard,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: billingAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => _buildFatalError(
          error.toString(),
        ),
        data: (state) => _buildDashboard(context, state),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // DASHBOARD
  // -------------------------------------------------------------------------

  Widget _buildDashboard(
    BuildContext context,
    BillingState state,
  ) {
    final colors = Theme.of(context).colorScheme;

    final subscription = state.subscription;
    final account = state.billingAccount;
    final dashboard = state.dashboard;

    final subscriptionMap = _asMap(subscription);
    final accountMap = _asMap(account);
    final dashboardMap = _asMap(dashboard);

    final planName = _readString(
      subscriptionMap,
      'plan_name',
      fallback: _readString(
        subscriptionMap,
        'plan_code',
        fallback: 'FREE',
      ),
    );

    final status = _readString(
      subscriptionMap,
      'status',
      fallback: 'inactive',
    );

    final currency = _readString(
      subscriptionMap,
      'currency',
      fallback: 'USD',
    );

    final amount = _readNumber(
      subscriptionMap,
      'amount',
    );

    final periodEnd = subscriptionMap?['current_period_end'] ??
        subscriptionMap?['next_billing_date'];

    final isActive = status.toLowerCase() == 'active' ||
        status.toLowerCase() == 'trialing' ||
        status.toLowerCase() == 'past_due';

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          _buildWelcomeSection(context),
          const SizedBox(height: 22),

          if (state.errorMessage != null)
            _buildInlineError(state.errorMessage!),

          _buildSubscriptionCard(
            context,
            planName: planName,
            status: status,
            amount: amount,
            currency: currency,
            periodEnd: periodEnd,
            isActive: isActive,
          ),

          const SizedBox(height: 18),

          _buildQuickActions(context),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Vue financière',
            subtitle: 'Situation générale de votre facturation.',
          ),

          const SizedBox(height: 14),

          _buildFinancialOverview(
            context,
            dashboardMap,
            currency,
          ),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Votre consommation',
            subtitle: 'Suivi des ressources utilisées.',
          ),

          const SizedBox(height: 14),

          _buildUsageOverview(context, state),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Paiements récents',
            actionLabel: 'Tout voir',
            onAction: _openHistory,
          ),

          const SizedBox(height: 12),

          _buildRecentPayments(context, state),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Factures',
            actionLabel: 'Historique',
            onAction: _openInvoices,
          ),

          const SizedBox(height: 12),

          _buildRecentInvoices(context, state),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Compte de facturation',
          ),

          const SizedBox(height: 12),

          _buildBillingAccountCard(
            context,
            accountMap,
          ),

          const SizedBox(height: 26),

          _buildSectionTitle(
            context,
            'Gestion',
            subtitle: 'Accédez aux fonctionnalités de facturation.',
          ),

          const SizedBox(height: 12),

          _buildManagementGrid(context),

          const SizedBox(height: 24),

          _buildFooter(context, colors),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // OBJECT CONVERSION
  // -------------------------------------------------------------------------

  Map<String, dynamic>? _asMap(dynamic value) {
    if (value == null) return null;

    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    try {
      return Map<String, dynamic>.from(
        value.toJson() as Map,
      );
    } catch (_) {
      return null;
    }
  }

  // -------------------------------------------------------------------------
  // WELCOME
  // -------------------------------------------------------------------------

  Widget _buildWelcomeSection(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Centre de facturation',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Gérez vos abonnements, paiements et ressources '
          'depuis un seul espace.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // SUBSCRIPTION CARD
  // -------------------------------------------------------------------------

  Widget _buildSubscriptionCard(
    BuildContext context, {
    required String planName,
    required String status,
    required num? amount,
    required String currency,
    required dynamic periodEnd,
    required bool isActive,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = _statusColor(context, status);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            colors.primary.withValues(alpha: 0.82),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.workspace_premium,
                color: Colors.white,
                size: 26,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Abonnement actuel',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(status),
                  style: TextStyle(
                    color: statusColor.computeLuminance() > 0.5
                        ? Colors.white
                        : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            planName,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            amount == null
                ? 'Tarif non disponible'
                : _formatMoney(amount, currency),
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Montant indicatif du plan',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 20),
          Divider(
            color: Colors.white.withValues(alpha: 0.25),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.event_outlined,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Prochaine échéance : ${_formatDate(periodEnd)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _openPlans,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white70),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              child: Text(
                isActive
                    ? 'Gérer mon abonnement'
                    : 'Choisir un abonnement',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // QUICK ACTIONS
  // -------------------------------------------------------------------------

  Widget _buildQuickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _quickAction(
            context,
            icon: Icons.add_card,
            label: 'Changer de plan',
            onTap: _openPlans,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickAction(
            context,
            icon: Icons.receipt_long,
            label: 'Mes factures',
            onTap: _openInvoices,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickAction(
            context,
            icon: Icons.history,
            label: 'Historique',
            onTap: _openHistory,
          ),
        ),
      ],
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 15,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          children: [
            Icon(icon, color: colors.primary, size: 23),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // FINANCIAL OVERVIEW
  // -------------------------------------------------------------------------

  Widget _buildFinancialOverview(
    BuildContext context,
    Map<String, dynamic>? dashboard,
    String fallbackCurrency,
  ) {
    final currency = _readString(
      dashboard,
      'currency',
      fallback: fallbackCurrency,
    );

    final paid = _readNumber(dashboard, 'total_paid');
    final outstanding = _readNumber(dashboard, 'outstanding_amount');
    final credits = _readNumber(dashboard, 'available_credits');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _metricCard(
                context,
                icon: Icons.payments_outlined,
                title: 'Total payé',
                value: _formatMoney(paid, currency),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _metricCard(
                context,
                icon: Icons.pending_actions,
                title: 'À régler',
                value: _formatMoney(outstanding, currency),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                context,
                icon: Icons.account_balance_wallet_outlined,
                title: 'Crédits',
                value: _formatMoney(credits, currency),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _metricCard(
                context,
                icon: Icons.receipt_long_outlined,
                title: 'Factures',
                value: dashboard == null
                    ? 'Non disponible'
                    : '${_readNumber(dashboard, 'invoice_count') ?? 0}',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 22),
          const SizedBox(height: 12),
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // USAGE
  // -------------------------------------------------------------------------

  Widget _buildUsageOverview(
    BuildContext context,
    BillingState state,
  ) {
    if (state.entitlements.isEmpty && state.usagePeriods.isEmpty) {
      return _emptyCard(
        context,
        icon: Icons.analytics_outlined,
        title: 'Données de consommation indisponibles',
        subtitle: 'Les quotas seront affichés lorsque le backend '
            'aura fourni les droits et les périodes d’utilisation.',
      );
    }

    final entitlements = state.entitlements;

    if (entitlements.isEmpty) {
      return _emptyCard(
        context,
        icon: Icons.hourglass_empty,
        title: 'Droits non chargés',
        subtitle: 'Aucun quota exploitable n’a encore été retourné.',
      );
    }

    return Column(
      children: entitlements.take(6).map((item) {
        final data = _asMap(item);

        final name = _readString(
          data,
          'feature_name',
          fallback: _readString(
            data,
            'feature_code',
            fallback: 'Ressource',
          ),
        );

        final used = _readNumber(data, 'used') ?? 0;
        final limit = _readNumber(data, 'limit');

        return _usageItem(
          context,
          name: name,
          used: used,
          limit: limit,
        );
      }).toList(),
    );
  }

  Widget _usageItem(
    BuildContext context, {
    required String name,
    required num used,
    required num? limit,
  }) {
    final theme = Theme.of(context);

    final progress = limit == null || limit <= 0
        ? 0.0
        : (used / limit).clamp(0.0, 1.0).toDouble();

    final limitText = limit == null || limit <= 0
        ? 'Limite non définie'
        : '${used.toStringAsFixed(0)} / ${limit.toStringAsFixed(0)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
        ),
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
                limitText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: limit == null || limit <= 0 ? null : progress,
              minHeight: 7,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // RECENT PAYMENTS
  // -------------------------------------------------------------------------

  Widget _buildRecentPayments(
    BuildContext context,
    BillingState state,
  ) {
    if (state.transactions.isEmpty) {
      return _emptyCard(
        context,
        icon: Icons.payments_outlined,
        title: 'Aucun paiement disponible',
        subtitle: 'Vos transactions confirmées et en attente '
            'apparaîtront ici.',
      );
    }

    return Column(
      children: state.transactions.take(5).map((transaction) {
        final data = _asMap(transaction);

        final reference = _readString(
          data,
          'reference',
          fallback: _readString(data, 'id', fallback: 'Transaction'),
        );

        final status = _readString(data, 'status', fallback: 'unknown');

        final amount = _readNumber(data, 'amount');

        final currency = _readString(
          data,
          'currency',
          fallback: 'USD',
        );

        final date = data?['created_at'];

        return _transactionTile(
          context,
          reference: reference,
          status: status,
          amount: amount,
          currency: currency,
          date: date,
        );
      }).toList(),
    );
  }

  Widget _transactionTile(
    BuildContext context, {
    required String reference,
    required String status,
    required num? amount,
    required String currency,
    required dynamic date,
  }) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = _statusColor(context, status);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.receipt_long_outlined,
              color: colors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _formatDate(date),
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _statusLabel(status),
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatMoney(amount, currency),
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // INVOICES
  // -------------------------------------------------------------------------

  Widget _buildRecentInvoices(
    BuildContext context,
    BillingState state,
  ) {
    if (state.invoices.isEmpty) {
      return _emptyCard(
        context,
        icon: Icons.description_outlined,
        title: 'Aucune facture disponible',
        subtitle: 'Vos factures seront affichées ici '
            'après leur émission par le système.',
      );
    }

    return Column(
      children: state.invoices.take(4).map((invoice) {
        final data = _asMap(invoice);

        final number = _readString(
          data,
          'invoice_number',
          fallback: _readString(data, 'id', fallback: 'Facture'),
        );

        final status = _readString(
          data,
          'status',
          fallback: 'unknown',
        );

        final amount = _readNumber(data, 'total_amount');

        final currency = _readString(
          data,
          'currency',
          fallback: 'USD',
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      number,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _statusLabel(status),
                      style: TextStyle(
                        color: _statusColor(context, status),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatMoney(amount, currency),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // -------------------------------------------------------------------------
  // BILLING ACCOUNT
  // -------------------------------------------------------------------------

  Widget _buildBillingAccountCard(
    BuildContext context,
    Map<String, dynamic>? account,
  ) {
    final name = _readString(
      account,
      'company_name',
      fallback: _readString(
        account,
        'name',
        fallback: 'Compte de facturation',
      ),
    );

    final email = _readString(
      account,
      'billing_email',
      fallback: _readString(account, 'email'),
    );

    final country = _readString(
      account,
      'country_code',
      fallback: '—',
    );

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          _accountRow(
            context,
            Icons.business_outlined,
            'Entreprise',
            name,
          ),
          const Divider(height: 22),
          _accountRow(
            context,
            Icons.email_outlined,
            'E-mail de facturation',
            email,
          ),
          const Divider(height: 22),
          _accountRow(
            context,
            Icons.public,
            'Pays',
            country,
          ),
        ],
      ),
    );
  }

  Widget _accountRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(icon, color: colors.primary, size: 21),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // MANAGEMENT GRID
  // -------------------------------------------------------------------------

  Widget _buildManagementGrid(BuildContext context) {
    final items = [
      _ManagementItem(
        icon: Icons.workspace_premium_outlined,
        title: 'Abonnements',
        subtitle: 'Plans et tarifs',
        route: BillingRoutes.plans,
      ),
      _ManagementItem(
        icon: Icons.receipt_long_outlined,
        title: 'Factures',
        subtitle: 'Documents de facturation',
        route: BillingRoutes.history,
      ),
      _ManagementItem(
        icon: Icons.history,
        title: 'Transactions',
        subtitle: 'Historique des paiements',
        route: BillingRoutes.history,
      ),
      _ManagementItem(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Crédits',
        subtitle: 'Solde et mouvements',
        route: BillingRoutes.history,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.65,
      ),
      itemBuilder: (context, index) {
        final item = items[index];

        return InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => _navigate(item.route),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              color: Theme.of(context).colorScheme.surfaceContainerLow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  item.icon,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 9),
                Text(
                  item.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // EMPTY STATE
  // -------------------------------------------------------------------------

  Widget _emptyCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.outlineVariant),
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
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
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

  // -------------------------------------------------------------------------
  // TITLES
  // -------------------------------------------------------------------------

  Widget _buildSectionTitle(
    BuildContext context,
    String title, {
    String? subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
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
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // ERROR
  // -------------------------------------------------------------------------

  Widget _buildInlineError(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_outlined,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFatalError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Impossible de charger la facturation',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _loadDashboard,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // FOOTER
  // -------------------------------------------------------------------------

  Widget _buildFooter(
    BuildContext context,
    ColorScheme colors,
  ) {
    return Column(
      children: [
        Icon(
          Icons.shield_outlined,
          color: colors.onSurfaceVariant,
        ),
        const SizedBox(height: 8),
        Text(
          'SONA S.I Billing · Gestion sécurisée des abonnements',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// MANAGEMENT ITEM
// ---------------------------------------------------------------------------

class _ManagementItem {
  const _ManagementItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
}
