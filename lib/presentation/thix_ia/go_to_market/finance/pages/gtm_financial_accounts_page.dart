// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_financial_accounts_page.dart
//
// SONA S.I — Go to Market · Finance
// Gestion des comptes financiers : caisse, banque, mobile money, cartes.
// Les soldes courants sont maintenus côté serveur via les transactions.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinancialAccountsPage extends ConsumerStatefulWidget {
  const GtmFinancialAccountsPage({
    super.key,
    this.onOpenTransactions,
  });

  /// Callback ouvert avec l'ID du compte pour afficher ses transactions.
  final void Function(String accountId)? onOpenTransactions;

  @override
  ConsumerState<GtmFinancialAccountsPage> createState() =>
      _GtmFinancialAccountsPageState();
}

class _GtmFinancialAccountsPageState
    extends ConsumerState<GtmFinancialAccountsPage> {
  final _searchController = TextEditingController();
  String _typeFilter = 'all';
  String _statusFilter = 'active';
  String _currencyFilter = 'all';
  bool _viewModeGrid = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(gtmFinancialAccountsProvider);
    ref.invalidate(gtmAllFinancialAccountsProvider);
    await ref.read(gtmAllFinancialAccountsProvider.future);
  }

  // ===========================================================================
  // OPEN FORM
  // ===========================================================================

  Future<void> _openAccountForm({GtmFinancialAccountModel? account}) async {
    final shop = await ref.read(gtmShopProvider.future);
    final shopId = shop?['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      _showError(gs(
        context,
        'Boutique introuvable.',
        'Shop not found.',
        'Duka halikupatikana.',
      ));
      return;
    }

    final result = await showModalBottomSheet<GtmFinancialAccountModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AccountFormSheet(
        shopId: shopId,
        shopCurrency: shop?['currency']?.toString() ?? 'USD',
        account: account,
      ),
    );

    if (result == null || !mounted) return;

    try {
      final actions = ref.read(gtmFinanceActionsProvider);

      if (account == null) {
        await actions.createAccount(result);
        _showSuccess(gs(
          context,
          'Compte créé avec succès.',
          'Account created successfully.',
          'Akaunti imeundwa kikamilifu.',
        ));
      } else {
        await actions.updateAccount(result);
        _showSuccess(gs(
          context,
          'Compte mis à jour.',
          'Account updated.',
          'Akaunti imesasishwa.',
        ));
      }
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
    }
  }

  // ===========================================================================
  // ACTIONS
  // ===========================================================================

  Future<void> _toggleActive(GtmFinancialAccountModel account) async {
    final willDeactivate = account.isActive;
    final confirmed = await _confirmDialog(
      title: willDeactivate
          ? gs(context, 'Désactiver ce compte ?', 'Deactivate this account?', 'Zima akaunti hii?')
          : gs(context, 'Réactiver ce compte ?', 'Reactivate this account?', 'Washa tena akaunti hii?'),
      content: willDeactivate
          ? gs(
              context,
              'Le compte ne sera plus proposé pour les nouvelles opérations. Son historique et son solde seront conservés.',
              'The account will no longer be available for new operations. Its history and balance will be preserved.',
              'Akaunti haitatumika tena kwa miamala mipya. Historia na salio lake litahifadhiwa.',
            )
          : gs(
              context,
              'Le compte redeviendra disponible pour enregistrer de nouvelles opérations.',
              'The account will become available again for new operations.',
              'Akaunti itapatikana tena kwa miamala mipya.',
            ),
      confirmLabel: willDeactivate
          ? gs(context, 'Désactiver', 'Deactivate', 'Zima')
          : gs(context, 'Réactiver', 'Reactivate', 'Washa tena'),
      confirmColor: willDeactivate ? gtmCoral : gtmMint,
    );

    if (confirmed != true || !mounted) return;

    try {
      final actions = ref.read(gtmFinanceActionsProvider);
      if (willDeactivate) {
        await actions.deactivateAccount(
          accountId: account.id!,
          shopId: account.shopId,
        );
        _showSuccess(gs(context, 'Compte désactivé.', 'Account deactivated.', 'Akaunti imezimwa.'));
      } else {
        await actions.reactivateAccount(
          accountId: account.id!,
          shopId: account.shopId,
        );
        _showSuccess(gs(context, 'Compte réactivé.', 'Account reactivated.', 'Akaunti imewashwa tena.'));
      }
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
    }
  }

  Future<void> _setDefault(GtmFinancialAccountModel account) async {
    if (!account.isActive || account.isDefault) return;

    try {
      await ref.read(gtmFinanceActionsProvider).setAsDefault(
            accountId: account.id!,
            shopId: account.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(
        context,
        '${account.name} défini comme compte par défaut.',
        '${account.name} set as default account.',
        '${account.name} imewekwa kama akaunti ya msingi.',
      ));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
    }
  }

  Future<void> _markReconciled(GtmFinancialAccountModel account) async {
    final confirmed = await _confirmDialog(
      title: gs(context, 'Marquer comme rapproché ?', 'Mark as reconciled?', 'Weka kama imelinganishwa?'),
      content: gs(
        context,
        'La date de rapprochement sera mise à jour à aujourd\'hui. Cette action confirme que le solde affiché correspond au solde réel.',
        'The reconciliation date will be set to today. This confirms the displayed balance matches the actual balance.',
        'Tarehe ya kulinganisha itawekwa leo. Hii inathibitisha salio linaloonyeshwa linafanana na salio halisi.',
      ),
      confirmLabel: gs(context, 'Rapprocher', 'Reconcile', 'Linganisha'),
      confirmColor: gtmIris,
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinanceActionsProvider).markReconciled(
            accountId: account.id!,
            shopId: account.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Compte rapproché.', 'Account reconciled.', 'Akaunti imelinganishwa.'));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      _showError(error.toString());
    }
  }

  // ===========================================================================
  // DIALOGS & FEEDBACK
  // ===========================================================================

  Future<bool?> _confirmDialog({
    required String title,
    required String content,
    required String confirmLabel,
    required Color confirmColor,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(content, style: const TextStyle(fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(gs(context, 'Annuler', 'Cancel', 'Ghairi')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: confirmColor),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmMint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: gtmCoral,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(gtmAllFinancialAccountsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: gtmInk,
        elevation: 0,
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              gs(context, 'Comptes financiers', 'Financial accounts', 'Akaunti za fedha'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Caisse, banque, mobile money et cartes',
                'Cash, bank, mobile money and cards',
                'Taslimu, benki, pesa za simu na kadi',
              ),
              style: const TextStyle(fontSize: 11, color: gtmSoft, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _viewModeGrid
                ? gs(context, 'Vue liste', 'List view', 'Muonekano orodha')
                : gs(context, 'Vue grille', 'Grid view', 'Muonekano gridi'),
            onPressed: () => setState(() => _viewModeGrid = !_viewModeGrid),
            icon: Icon(_viewModeGrid ? Icons.view_list_rounded : Icons.grid_view_rounded),
          ),
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        onPressed: () => _openAccountForm(),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          gs(context, 'Nouveau compte', 'New account', 'Akaunti mpya'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: accountsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
          error: (error, _) => _ErrorView(
            message: error.toString(),
            onRetry: _refresh,
          ),
          data: (accounts) {
            final filtered = _applyFilters(accounts);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _OverviewCard(accounts: accounts),
                const SizedBox(height: 18),
                _StatsByTypeRow(accounts: accounts),
                const SizedBox(height: 18),
                _SearchAndFilters(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  typeFilter: _typeFilter,
                  onTypeChanged: (v) => setState(() => _typeFilter = v),
                  statusFilter: _statusFilter,
                  onStatusChanged: (v) => setState(() => _statusFilter = v),
                  currencyFilter: _currencyFilter,
                  onCurrencyChanged: (v) => setState(() => _currencyFilter = v),
                  availableCurrencies: _extractCurrencies(accounts),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        gs(
                          context,
                          '${filtered.length} compte(s) affiché(s)',
                          '${filtered.length} account(s) shown',
                          'Akaunti ${filtered.length} zinaonyeshwa',
                        ),
                        style: const TextStyle(color: gtmSoft, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (filtered.isEmpty)
                  _EmptyState(
                    hasFilter: accounts.isNotEmpty,
                    onCreate: () => _openAccountForm(),
                    onClear: () => setState(() {
                      _searchController.clear();
                      _typeFilter = 'all';
                      _statusFilter = 'active';
                      _currencyFilter = 'all';
                    }),
                  )
                else if (_viewModeGrid)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final crossCount = constraints.maxWidth >= 700 ? 2 : 1;
                      return GridView.count(
                        crossAxisCount: crossCount,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.05,
                        children: [
                          for (final account in filtered)
                            _AccountCard(
                              account: account,
                              onEdit: () => _openAccountForm(account: account),
                              onToggleActive: () => _toggleActive(account),
                              onSetDefault: () => _setDefault(account),
                              onReconcile: () => _markReconciled(account),
                              onViewTransactions: widget.onOpenTransactions == null
                                  ? null
                                  : () => widget.onOpenTransactions!(account.id!),
                            ),
                        ],
                      );
                    },
                  )
                else
                  ...filtered.map(
                    (account) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _AccountCard(
                        account: account,
                        onEdit: () => _openAccountForm(account: account),
                        onToggleActive: () => _toggleActive(account),
                        onSetDefault: () => _setDefault(account),
                        onReconcile: () => _markReconciled(account),
                        onViewTransactions: widget.onOpenTransactions == null
                            ? null
                            : () => widget.onOpenTransactions!(account.id!),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                _SecurityNote(),
              ],
            );
          },
        ),
      ),
    );
  }

  List<GtmFinancialAccountModel> _applyFilters(List<GtmFinancialAccountModel> accounts) {
    final query = _searchController.text.trim().toLowerCase();
    return accounts.where((a) {
      if (_statusFilter == 'active' && !a.isActive) return false;
      if (_statusFilter == 'inactive' && a.isActive) return false;
      if (_typeFilter != 'all' && a.accountType != _typeFilter) return false;
      if (_currencyFilter != 'all' && a.currency != _currencyFilter) return false;
      if (query.isNotEmpty) {
        final haystack = [
          a.name,
          a.accountNumber ?? '',
          a.institutionName ?? '',
          a.providerName ?? '',
          a.holderName ?? '',
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  List<String> _extractCurrencies(List<GtmFinancialAccountModel> accounts) {
    return accounts.map((a) => a.currency).toSet().toList()..sort();
  }
}

// =============================================================================
// OVERVIEW CARD
// =============================================================================

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.accounts});
  final List<GtmFinancialAccountModel> accounts;

  @override
  Widget build(BuildContext context) {
    final active = accounts.where((a) => a.isActive).toList();
    final totalBalance = active.fold<double>(0, (s, a) => s + a.currentBalance);
    final negativeCount = active.where((a) => a.hasNegativeBalance).length;

    // Regrouper par devise
    final byCurrency = <String, double>{};
    for (final a in active) {
      byCurrency[a.currency] = (byCurrency[a.currency] ?? 0) + a.currentBalance;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5140A8), Color(0xFF7966D5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: gtmIris.withOpacity(0.20), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Solde global actif', 'Total active balance', 'Salio jumla linalotumika'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatTotal(byCurrency),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _OverviewMetric(
                label: gs(context, 'Actifs', 'Active', 'Zinazotumika'),
                value: '${active.length}',
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(width: 12),
              _OverviewMetric(
                label: gs(context, 'Total', 'Total', 'Jumla'),
                value: '${accounts.length}',
                icon: Icons.layers_outlined,
              ),
              const SizedBox(width: 12),
              _OverviewMetric(
                label: gs(context, 'Négatifs', 'Negative', 'Hasi'),
                value: '$negativeCount',
                icon: Icons.warning_amber_outlined,
                accent: negativeCount > 0,
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTotal(Map<String, double> byCurrency) {
    if (byCurrency.isEmpty) return '—';
    if (byCurrency.length == 1) {
      final entry = byCurrency.entries.first;
      return gtmMoney(entry.value, entry.key);
    }
    // Multi-devises : afficher la somme principale + note
    final main = byCurrency.entries.first;
    return '${gtmMoney(main.value, main.key)} (+${byCurrency.length - 1})';
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    this.accent = false,
  });
  final String label;
  final String value;
  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(accent ? 0.20 : 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: accent ? Colors.white : Colors.white70, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white70, fontSize: 9.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// STATS BY TYPE
// =============================================================================

class _StatsByTypeRow extends StatelessWidget {
  const _StatsByTypeRow({required this.accounts});
  final List<GtmFinancialAccountModel> accounts;

  @override
  Widget build(BuildContext context) {
    final active = accounts.where((a) => a.isActive).toList();
    final byType = <String, _TypeStat>{};

    for (final type in ['cash', 'bank', 'mobile_money', 'card', 'other']) {
      final items = active.where((a) => a.accountType == type).toList();
      final total = items.fold<double>(0, (s, a) => s + a.currentBalance);
      byType[type] = _TypeStat(count: items.length, total: total);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _TypeChip(
            icon: Icons.point_of_sale_outlined,
            label: gs(context, 'Caisse', 'Cash', 'Taslimu'),
            stat: byType['cash']!,
            color: gtmMint,
          ),
          const SizedBox(width: 8),
          _TypeChip(
            icon: Icons.account_balance_outlined,
            label: gs(context, 'Banque', 'Bank', 'Benki'),
            stat: byType['bank']!,
            color: gtmIris,
          ),
          const SizedBox(width: 8),
          _TypeChip(
            icon: Icons.phone_android_outlined,
            label: 'Mobile Money',
            stat: byType['mobile_money']!,
            color: gtmAmber,
          ),
          const SizedBox(width: 8),
          _TypeChip(
            icon: Icons.credit_card_outlined,
            label: gs(context, 'Carte', 'Card', 'Kadi'),
            stat: byType['card']!,
            color: const Color(0xFFE91E63),
          ),
        ],
      ),
    );
  }
}

class _TypeStat {
  final int count;
  final double total;
  const _TypeStat({required this.count, required this.total});
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.icon,
    required this.label,
    required this.stat,
    required this.color,
  });
  final IconData icon;
  final String label;
  final _TypeStat stat;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                '${stat.count} · ${stat.total.toStringAsFixed(0)}',
                style: const TextStyle(color: gtmInk, fontSize: 12, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SEARCH & FILTERS
// =============================================================================

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.controller,
    required this.onChanged,
    required this.typeFilter,
    required this.onTypeChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.currencyFilter,
    required this.onCurrencyChanged,
    required this.availableCurrencies,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String typeFilter;
  final ValueChanged<String> onTypeChanged;
  final String statusFilter;
  final ValueChanged<String> onStatusChanged;
  final String currencyFilter;
  final ValueChanged<String> onCurrencyChanged;
  final List<String> availableCurrencies;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: gs(
              context,
              'Rechercher un compte, une banque, un numéro...',
              'Search account, bank, number...',
              'Tafuta akaunti, benki, nambari...',
            ),
            hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: gtmLine),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: gtmLine),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterDropdown(
              value: statusFilter,
              onChanged: onStatusChanged,
              items: {
                'all': gs(context, 'Tous statuts', 'All statuses', 'Hali zote'),
                'active': gs(context, 'Actifs', 'Active', 'Zinazotumika'),
                'inactive': gs(context, 'Inactifs', 'Inactive', 'Zisizotumika'),
              },
              icon: Icons.toggle_on_outlined,
            ),
            _FilterDropdown(
              value: typeFilter,
              onChanged: onTypeChanged,
              items: {
                'all': gs(context, 'Tous types', 'All types', 'Aina zote'),
                'cash': gs(context, 'Caisse', 'Cash', 'Taslimu'),
                'bank': gs(context, 'Banque', 'Bank', 'Benki'),
                'mobile_money': 'Mobile Money',
                'card': gs(context, 'Carte', 'Card', 'Kadi'),
                'other': gs(context, 'Autre', 'Other', 'Nyingine'),
              },
              icon: Icons.category_outlined,
            ),
            if (availableCurrencies.length > 1)
              _FilterDropdown(
                value: currencyFilter,
                onChanged: onCurrencyChanged,
                items: {
                  'all': gs(context, 'Toutes devises', 'All currencies', 'Sarafu zote'),
                  for (final c in availableCurrencies) c: c,
                },
                icon: Icons.monetization_on_outlined,
              ),
          ],
        ),
      ],
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.onChanged,
    required this.items,
    required this.icon,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final Map<String, String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: gtmSoft),
          const SizedBox(width: 4),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: items.containsKey(value) ? value : items.keys.first,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: gtmSoft),
              style: const TextStyle(color: gtmInk, fontSize: 11.5, fontWeight: FontWeight.w700),
              items: items.entries
                  .map((e) => DropdownMenuItem<String>(
                        value: e.key,
                        child: Text(e.value),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// ACCOUNT CARD
// =============================================================================

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.onEdit,
    required this.onToggleActive,
    required this.onSetDefault,
    required this.onReconcile,
    this.onViewTransactions,
  });

  final GtmFinancialAccountModel account;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onSetDefault;
  final VoidCallback onReconcile;
  final VoidCallback? onViewTransactions;

  IconData get _icon {
    switch (account.accountType) {
      case 'cash':
        return Icons.point_of_sale_outlined;
      case 'bank':
        return Icons.account_balance_outlined;
      case 'mobile_money':
        return Icons.phone_android_outlined;
      case 'card':
        return Icons.credit_card_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  Color get _color {
    switch (account.accountType) {
      case 'cash':
        return gtmMint;
      case 'bank':
        return gtmIris;
      case 'mobile_money':
        return gtmAmber;
      case 'card':
        return const Color(0xFFE91E63);
      default:
        return gtmSoft;
    }
  }

  String _typeLabel(BuildContext context) {
    switch (account.accountType) {
      case 'cash':
        return gs(context, 'Caisse', 'Cash', 'Taslimu');
      case 'bank':
        return gs(context, 'Banque', 'Bank', 'Benki');
      case 'mobile_money':
        return 'Mobile Money';
      case 'card':
        return gs(context, 'Carte', 'Card', 'Kadi');
      default:
        return gs(context, 'Autre', 'Other', 'Nyingine');
    }
  }

  String _maskedNumber() {
    final n = account.accountNumber?.trim() ?? '';
    if (n.isEmpty) return '';
    if (n.length <= 4) return n;
    return '•••• ${n.substring(n.length - 4)}';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  double get _variation => account.currentBalance - account.openingBalance;

  @override
  Widget build(BuildContext context) {
    final color = _color;
    final masked = _maskedNumber();
    final variation = _variation;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: account.hasNegativeBalance ? gtmCoral.withOpacity(0.5) : gtmLine,
              width: account.hasNegativeBalance ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(_icon, color: color, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                account.name,
                                style: const TextStyle(
                                  color: gtmInk,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (account.isDefault) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: gtmAmber.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.star_rounded, color: gtmAmber, size: 12),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              _typeLabel(context),
                              style: const TextStyle(color: gtmSoft, fontSize: 11),
                            ),
                            const SizedBox(width: 6),
                            Text('·', style: TextStyle(color: gtmSoft.withOpacity(0.5), fontSize: 11)),
                            const SizedBox(width: 6),
                            Text(
                              account.currency,
                              style: const TextStyle(color: gtmSoft, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                            if (!account.isActive) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: gtmSoft.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  gs(context, 'Inactif', 'Inactive', 'Haifanyi kazi'),
                                  style: const TextStyle(color: gtmSoft, fontSize: 9, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          onEdit();
                          break;
                        case 'toggle':
                          onToggleActive();
                          break;
                        case 'default':
                          onSetDefault();
                          break;
                        case 'reconcile':
                          onReconcile();
                          break;
                        case 'transactions':
                          onViewTransactions?.call();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(Icons.edit_outlined, size: 16, color: gtmIris),
                            const SizedBox(width: 8),
                            Text(gs(context, 'Modifier', 'Edit', 'Hariri')),
                          ],
                        ),
                      ),
                      if (onViewTransactions != null)
                        PopupMenuItem(
                          value: 'transactions',
                          child: Row(
                            children: [
                              const Icon(Icons.receipt_long_outlined, size: 16, color: gtmIris),
                              const SizedBox(width: 8),
                              Text(gs(context, 'Voir transactions', 'View transactions', 'Angalia miamala')),
                            ],
                          ),
                        ),
                      if (account.isActive && !account.isDefault)
                        PopupMenuItem(
                          value: 'default',
                          child: Row(
                            children: [
                              const Icon(Icons.star_outline, size: 16, color: gtmAmber),
                              const SizedBox(width: 8),
                              Text(gs(context, 'Définir par défaut', 'Set as default', 'Weka kama msingi')),
                            ],
                          ),
                        ),
                      if (account.isActive)
                        PopupMenuItem(
                          value: 'reconcile',
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_outline, size: 16, color: gtmMint),
                              const SizedBox(width: 8),
                              Text(gs(context, 'Rapprocher', 'Reconcile', 'Linganisha')),
                            ],
                          ),
                        ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Row(
                          children: [
                            Icon(
                              account.isActive ? Icons.toggle_off_outlined : Icons.toggle_on_outlined,
                              size: 16,
                              color: account.isActive ? gtmCoral : gtmMint,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              account.isActive
                                  ? gs(context, 'Désactiver', 'Deactivate', 'Zima')
                                  : gs(context, 'Réactiver', 'Reactivate', 'Washa tena'),
                              style: TextStyle(
                                color: account.isActive ? gtmCoral : gtmMint,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Balance
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: gtmBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          gs(context, 'Solde actuel', 'Current balance', 'Salio la sasa'),
                          style: const TextStyle(color: gtmSoft, fontSize: 10.5),
                        ),
                        if (account.isReconciled)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_rounded, size: 12, color: gtmMint),
                              const SizedBox(width: 3),
                              Text(
                                _formatDate(account.lastReconciledAt),
                                style: const TextStyle(color: gtmMint, fontSize: 9.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      gtmMoney(account.currentBalance, account.currency),
                      style: TextStyle(
                        color: account.hasNegativeBalance ? gtmCoral : gtmInk,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                    if (variation != 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            variation > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                            size: 13,
                            color: variation > 0 ? gtmMint : gtmCoral,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${variation > 0 ? '+' : ''}${variation.toStringAsFixed(2)} ${account.currency}',
                            style: TextStyle(
                              color: variation > 0 ? gtmMint : gtmCoral,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            gs(context, 'vs ouverture', 'vs opening', 'dhidi ya mwanzo'),
                            style: const TextStyle(color: gtmSoft, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // Metadata
              if ((account.institutionName ?? '').isNotEmpty ||
                  (account.providerName ?? '').isNotEmpty ||
                  masked.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    if ((account.institutionName ?? '').isNotEmpty)
                      _Metadata(
                        icon: Icons.business_outlined,
                        text: account.institutionName!,
                      ),
                    if ((account.providerName ?? '').isNotEmpty)
                      _Metadata(
                        icon: Icons.phone_android_outlined,
                        text: account.providerName!,
                      ),
                    if (masked.isNotEmpty)
                      _Metadata(
                        icon: Icons.numbers_outlined,
                        text: masked,
                        mono: true,
                      ),
                    if ((account.holderName ?? '').isNotEmpty)
                      _Metadata(
                        icon: Icons.person_outline,
                        text: account.holderName!,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Metadata extends StatelessWidget {
  const _Metadata({required this.icon, required this.text, this.mono = false});
  final IconData icon;
  final String text;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: gtmSoft),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            color: gtmSoft,
            fontSize: 10.5,
            fontFamily: mono ? 'monospace' : null,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// EMPTY STATE & ERRORS
// =============================================================================

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasFilter,
    required this.onCreate,
    required this.onClear,
  });
  final bool hasFilter;
  final VoidCallback onCreate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 38),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              hasFilter ? Icons.search_off_rounded : Icons.account_balance_wallet_outlined,
              color: gtmSoft,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            hasFilter
                ? gs(context, 'Aucun résultat', 'No results', 'Hakuna matokeo')
                : gs(context, 'Aucun compte financier', 'No financial accounts', 'Hakuna akaunti za fedha'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilter
                ? gs(
                    context,
                    'Modifiez vos filtres ou créez un nouveau compte.',
                    'Change your filters or create a new account.',
                    'Badilisha vichujio au tengeneza akaunti mpya.',
                  )
                : gs(
                    context,
                    'Commencez par ajouter votre caisse, votre banque ou un compte Mobile Money.',
                    'Start by adding your cash, bank or Mobile Money account.',
                    'Anza kwa kuongeza taslimu, benki au akaunti ya pesa za simu.',
                  ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: gtmSoft, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (hasFilter)
                OutlinedButton(
                  onPressed: onClear,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: gtmSoft,
                    side: const BorderSide(color: gtmLine),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(gs(context, 'Effacer filtres', 'Clear filters', 'Futa vichujio')),
                ),
              if (hasFilter) const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(gs(context, 'Créer un compte', 'Create account', 'Tengeneza akaunti')),
                style: FilledButton.styleFrom(
                  backgroundColor: gtmIris,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: gtmCoral),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia'),
              style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmSoft, fontSize: 11),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecurityNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmAmber.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gtmAmber.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: gtmAmber, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Les soldes courants sont calculés automatiquement à partir des transactions validées. Ne modifiez jamais le solde manuellement — utilisez la fonction « Rapprocher » pour confirmer un solde réel.',
                'Current balances are computed automatically from posted transactions. Never edit a balance manually — use "Reconcile" to confirm an actual balance.',
                'Salio la sasa huhesabiwa kiotomatiki kutoka kwa miamala iliyothibitishwa. Usibadilishe salio mwenyewe — tumia "Linganisha" kuthibitisha salio halisi.',
              ),
              style: const TextStyle(color: gtmInk, fontSize: 10.5, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// ACCOUNT FORM SHEET
// =============================================================================

class _AccountFormSheet extends StatefulWidget {
  const _AccountFormSheet({
    required this.shopId,
    required this.shopCurrency,
    this.account,
  });

  final String shopId;
  final String shopCurrency;
  final GtmFinancialAccountModel? account;

  @override
  State<_AccountFormSheet> createState() => _AccountFormSheetState();
}

class _AccountFormSheetState extends State<_AccountFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _institutionController = TextEditingController();
  final _holderController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _openingBalanceController = TextEditingController();

  String _accountType = 'cash';
  String _currency = 'USD';
  String? _providerName;
  bool _isDefault = false;
  bool _isActive = true;
  bool _includeInCashflow = true;

  bool get _isEditing => widget.account != null;

  static const _currencies = ['USD', 'CDF', 'EUR', 'XOF', 'XAF', 'RWF', 'BIF', 'KES', 'TZS', 'UGX', 'ZMW', 'NGN', 'GHS'];
  static const _providers = ['mpesa', 'airtel_money', 'orange_money', 'mtn_momo', 'wave', 'tigo_pesa', 'halopesa', 'other'];

  @override
  void initState() {
    super.initState();
    _currency = widget.shopCurrency;
    final acc = widget.account;
    if (acc != null) {
      _nameController.text = acc.name;
      _accountNumberController.text = acc.accountNumber ?? '';
      _institutionController.text = acc.institutionName ?? '';
      _holderController.text = acc.holderName ?? '';
      _descriptionController.text = acc.description ?? '';
      _openingBalanceController.text = acc.openingBalance.toStringAsFixed(2);
      _accountType = acc.accountType;
      _currency = acc.currency;
      _providerName = acc.providerName;
      _isDefault = acc.isDefault;
      _isActive = acc.isActive;
      _includeInCashflow = acc.includeInCashflow;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _accountNumberController.dispose();
    _institutionController.dispose();
    _holderController.dispose();
    _descriptionController.dispose();
    _openingBalanceController.dispose();
    super.dispose();
  }

  String? _providerLabel(String provider) {
    switch (provider) {
      case 'mpesa':
        return 'M-Pesa';
      case 'airtel_money':
        return 'Airtel Money';
      case 'orange_money':
        return 'Orange Money';
      case 'mtn_momo':
        return 'MTN MoMo';
      case 'wave':
        return 'Wave';
      case 'tigo_pesa':
        return 'Tigo Pesa';
      case 'halopesa':
        return 'HaloPesa';
      case 'other':
        return gs(context, 'Autre', 'Other', 'Nyingine');
      default:
        return provider;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'cash':
        return gs(context, 'Caisse / Espèces', 'Cash', 'Taslimu');
      case 'bank':
        return gs(context, 'Compte bancaire', 'Bank account', 'Akaunti ya benki');
      case 'mobile_money':
        return 'Mobile Money';
      case 'card':
        return gs(context, 'Carte bancaire', 'Bank card', 'Kadi ya benki');
      default:
        return gs(context, 'Autre', 'Other', 'Nyingine');
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final opening = double.tryParse(_openingBalanceController.text.replaceAll(',', '.')) ?? 0;

    final result = GtmFinancialAccountModel(
      id: widget.account?.id,
      shopId: widget.shopId,
      ownerId: widget.account?.ownerId,
      name: _nameController.text.trim(),
      accountType: _accountType,
      currency: _currency,
      accountNumber: _accountNumberController.text.trim().isEmpty ? null : _accountNumberController.text.trim(),
      institutionName: _institutionController.text.trim().isEmpty ? null : _institutionController.text.trim(),
      providerName: _accountType == 'mobile_money' ? _providerName : null,
      holderName: _holderController.text.trim().isEmpty ? null : _holderController.text.trim(),
      openingBalance: _isEditing ? widget.account!.openingBalance : opening,
      currentBalance: widget.account?.currentBalance ?? opening,
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      isDefault: _isDefault,
      isActive: _isEditing ? widget.account!.isActive : _isActive,
      includeInCashflow: _includeInCashflow,
      lastReconciledAt: widget.account?.lastReconciledAt,
      createdAt: widget.account?.createdAt,
      updatedAt: widget.account?.updatedAt,
    );

    final error = result.validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: gtmCoral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 22),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(5)),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _isEditing
                    ? gs(context, 'Modifier le compte', 'Edit account', 'Hariri akaunti')
                    : gs(context, 'Créer un compte financier', 'Create financial account', 'Tengeneza akaunti ya fedha'),
                style: const TextStyle(color: gtmInk, fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 18),
              _InputField(
                controller: _nameController,
                label: gs(context, 'Nom du compte *', 'Account name *', 'Jina la akaunti *'),
                hint: gs(context, 'Ex. : Caisse principale', 'E.g. Main cash', 'Mfano: Taslimu kuu'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? gs(context, 'Nom obligatoire', 'Name required', 'Jina linahitajika')
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _accountType,
                decoration: InputDecoration(
                  labelText: gs(context, 'Type de compte *', 'Account type *', 'Aina ya akaunti *'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                ),
                items: const ['cash', 'bank', 'mobile_money', 'card', 'other']
                    .map((t) => DropdownMenuItem(value: t, child: Text(_typeLabel(t))))
                    .toList(),
                onChanged: _isEditing
                    ? null
                    : (v) {
                        if (v != null) setState(() => _accountType = v);
                      },
              ),
              if (_accountType == 'mobile_money') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _providerName,
                  decoration: InputDecoration(
                    labelText: gs(context, 'Opérateur Mobile Money *', 'Mobile Money provider *', 'Mtoa huduma wa Mobile Money *'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  items: _providers
                      .map((p) => DropdownMenuItem(value: p, child: Text(_providerLabel(p) ?? p)))
                      .toList(),
                  onChanged: (v) => setState(() => _providerName = v),
                  validator: (v) => _accountType == 'mobile_money' && (v == null || v.isEmpty)
                      ? gs(context, 'Opérateur requis', 'Provider required', 'Mtoa huduma anahitajika')
                      : null,
                ),
              ],
              if (_accountType == 'bank') ...[
                const SizedBox(height: 12),
                _InputField(
                  controller: _institutionController,
                  label: gs(context, 'Nom de la banque', 'Bank name', 'Jina la benki'),
                  hint: gs(context, 'Ex. : Rawbank, Equity BCDC...', 'E.g. Rawbank, Equity BCDC...', 'Mfano: Rawbank, Equity BCDC...'),
                ),
              ],
              const SizedBox(height: 12),
              _InputField(
                controller: _accountNumberController,
                label: gs(context, 'Numéro de compte / téléphone', 'Account / phone number', 'Nambari ya akaunti / simu'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s]'))],
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _holderController,
                label: gs(context, 'Titulaire du compte', 'Account holder', 'Mmiliki wa akaunti'),
              ),
              if (!_isEditing) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _InputField(
                        controller: _openingBalanceController,
                        label: gs(context, 'Solde initial', 'Opening balance', 'Salio la mwanzo'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        hint: '0.00',
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 120,
                      child: DropdownButtonFormField<String>(
                        value: _currency,
                        decoration: InputDecoration(
                          labelText: gs(context, 'Devise', 'Currency', 'Sarafu'),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        items: _currencies
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _currency = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _InputField(
                controller: _descriptionController,
                label: gs(context, 'Description', 'Description', 'Maelezo'),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: gtmIris,
                title: Text(
                  gs(context, 'Compte par défaut', 'Default account', 'Akaunti ya msingi'),
                  style: const TextStyle(fontSize: 13, color: gtmInk),
                ),
                subtitle: Text(
                  gs(
                    context,
                    'Utilisé par défaut lors de la création de dépenses ou paiements.',
                    'Used by default when creating expenses or payments.',
                    'Inatumika kwa chaguo-msingi unapotengeneza matumizi au malipo.',
                  ),
                  style: const TextStyle(fontSize: 10.5, color: gtmSoft),
                ),
                value: _isDefault,
                onChanged: (v) => setState(() => _isDefault = v),
              ),
              if (!_isEditing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: gtmIris,
                  title: Text(
                    gs(context, 'Inclure dans le cashflow', 'Include in cash flow', 'Jumuisha kwenye cash flow'),
                    style: const TextStyle(fontSize: 13, color: gtmInk),
                  ),
                  value: _includeInCashflow,
                  onChanged: (v) => setState(() => _includeInCashflow = v),
                ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    gs(
                      context,
                      _isEditing ? 'Mettre à jour' : 'Créer le compte',
                      _isEditing ? 'Update' : 'Create account',
                      _isEditing ? 'Sasisha' : 'Tengeneza akaunti',
                    ),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.label,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      inputFormatters: inputFormatters,
      style: const TextStyle(color: gtmInk, fontSize: 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 12),
        hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF5140A8), width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: gtmCoral),
        ),
      ),
    );
  }
}
