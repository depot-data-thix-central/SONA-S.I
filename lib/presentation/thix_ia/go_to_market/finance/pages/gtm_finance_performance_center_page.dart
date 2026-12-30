
 // lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_performance_center_page.dart
// NYIKA IA — Go to Market · Finance Performance Center
// Dashboard global en lecture seule : dépenses, revenus, trésorerie et budgets.
// Les montants sont toujours agrégés séparément par devise.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';

import '../models/gtm_expense_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_budget_model.dart';

import '../providers/gtm_expense_providers.dart';
import '../providers/gtm_finance_providers.dart';
import '../providers/gtm_budget_providers.dart';

class GtmFinancePerformanceCenterPage extends ConsumerWidget {
  const GtmFinancePerformanceCenterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(gtmExpensesProvider);
    final revenuesAsync = ref.watch(gtmRevenuesProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);
    final budgetsAsync = ref.watch(gtmBudgetsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: const Text(
          'Performance financière',
          style: TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () {
              ref.invalidate(gtmExpensesProvider);
              ref.invalidate(gtmRevenuesProvider);
              ref.invalidate(gtmFinancialAccountsProvider);
              ref.invalidate(gtmBudgetsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(gtmExpensesProvider);
          ref.invalidate(gtmRevenuesProvider);
          ref.invalidate(gtmFinancialAccountsProvider);
          ref.invalidate(gtmBudgetsProvider);

          await Future.wait([
            ref.read(gtmExpensesProvider.future),
            ref.read(gtmRevenuesProvider.future),
            ref.read(gtmFinancialAccountsProvider.future),
            ref.read(gtmBudgetsProvider.future),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _intro(),
            const SizedBox(height: 18),

            _sectionTitle(
              'Vue financière globale',
              'Indicateurs issus des données enregistrées',
            ),
            const SizedBox(height: 12),

            _revenueSection(revenuesAsync),
            const SizedBox(height: 12),

            _expenseSection(expensesAsync),
            const SizedBox(height: 12),

            _accountSection(accountsAsync),
            const SizedBox(height: 12),

            _budgetSection(budgetsAsync),
            const SizedBox(height: 20),

            _sectionTitle(
              'Lecture de gestion',
              'Comprendre les indicateurs sans les confondre',
            ),
            const SizedBox(height: 12),
            _managementNotes(),
          ],
        ),
      ),
    );
  }

  Widget _intro() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [gtmInk, Color(0xFF273B65)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.insights_rounded,
            color: Color(0xFFFFD88A),
            size: 30,
          ),
          SizedBox(height: 12),
          Text(
            'Pilotez votre activité avec une vision financière unifiée.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              height: 1.3,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Suivez les revenus, les dépenses, les disponibilités et '
            'les allocations budgétaires de votre entreprise.',
            style: TextStyle(
              color: Color(0xFFDCE4F2),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: gtmInk,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(
            color: gtmSoft,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _revenueSection(
    AsyncValue<List<GtmRevenueModel>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => _loadingCard('Revenus'),
      error: (error, _) => _errorCard('Revenus', error),
      data: (revenues) {
        final totals = <String, double>{};
        final received = <String, double>{};
        final outstanding = <String, double>{};

        for (final revenue in revenues) {
          final currency = _currency(revenue.currency);
          final total = _number(revenue.effectiveTotal);
          final collected = _number(revenue.receivedAmount);

          totals[currency] = (totals[currency] ?? 0) + total;
          received[currency] = (received[currency] ?? 0) + collected;
          outstanding[currency] =
              (outstanding[currency] ?? 0) +
              (total - collected).clamp(0, double.infinity);
        }

        return _dataCard(
          icon: Icons.trending_up_rounded,
          title: 'Revenus',
          color: gtmMint,
          count: '${revenues.length} enregistrement(s)',
          children: [
            _currencyLines('Revenus comptabilisés', totals),
            _currencyLines('Montants encaissés', received),
            _currencyLines('Montants restant à encaisser', outstanding),
          ],
          footer:
              'Les encaissements représentent les paiements reçus. '
              'Ils ne sont pas ajoutés une seconde fois aux revenus.',
        );
      },
    );
  }

  Widget _expenseSection(
    AsyncValue<List<GtmExpenseModel>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => _loadingCard('Dépenses'),
      error: (error, _) => _errorCard('Dépenses', error),
      data: (expenses) {
        final approved = <String, double>{};
        final paid = <String, double>{};
        final pending = <String, double>{};
        final rejectedCount = expenses
            .where((e) => e.approvalStatus == 'rejected')
            .length;

        for (final expense in expenses) {
          final currency = _currency(expense.currency);
          final amount = _number(expense.effectiveTotal);

          if (expense.approvalStatus == 'approved') {
            approved[currency] = (approved[currency] ?? 0) + amount;

            if (expense.paymentStatus == 'paid') {
              paid[currency] = (paid[currency] ?? 0) + amount;
            } else {
              pending[currency] = (pending[currency] ?? 0) + amount;
            }
          }
        }

        final awaitingApproval = expenses
            .where((e) => e.approvalStatus == 'pending')
            .length;

        return _dataCard(
          icon: Icons.receipt_long_rounded,
          title: 'Dépenses',
          color: gtmCoral,
          count: '${expenses.length} enregistrement(s)',
          children: [
            _currencyLines('Dépenses approuvées', approved),
            _currencyLines('Dépenses payées', paid),
            _currencyLines('Dépenses approuvées non payées', pending),
            _simpleMetric(
              'En attente d’approbation',
              '$awaitingApproval',
            ),
            _simpleMetric('Rejetées', '$rejectedCount'),
          ],
          footer:
              'Les dépenses approuvées et leurs paiements sont présentés '
              'séparément. Les paiements ne sont pas ajoutés une seconde '
              'fois aux dépenses.',
        );
      },
    );
  }

  Widget _accountSection(
    AsyncValue<List<GtmFinancialAccountModel>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => _loadingCard('Trésorerie'),
      error: (error, _) => _errorCard('Trésorerie', error),
      data: (accounts) {
        final balances = <String, double>{};

        for (final account in accounts) {
          if (!account.isActive) continue;

          final currency = _currency(account.currency);
          balances[currency] =
              (balances[currency] ?? 0) +
              _number(account.currentBalance);
        }

        return _dataCard(
          icon: Icons.account_balance_wallet_rounded,
          title: 'Trésorerie et comptes',
          color: gtmIris,
          count: '${accounts.length} compte(s) chargé(s)',
          children: [
            _currencyLines('Soldes actuels', balances),
          ],
          footer:
              'Les soldes sont des disponibilités financières, pas '
              'un bénéfice. Les transferts internes ne constituent '
              'ni un revenu ni une dépense.',
        );
      },
    );
  }

  Widget _budgetSection(
    AsyncValue<List<GtmBudgetModel>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => _loadingCard('Budgets'),
      error: (error, _) => _errorCard('Budgets', error),
      data: (budgets) {
        final allocated = <String, double>{};
        final spent = <String, double>{};
        final committed = <String, double>{};
        var overBudget = 0;
        var nearLimit = 0;

        for (final budget in budgets) {
          if (budget.status != 'active') continue;

          final currency = _currency(budget.currency);

          allocated[currency] =
              (allocated[currency] ?? 0) +
              _number(budget.budgetAmount);

          spent[currency] =
              (spent[currency] ?? 0) +
              _number(budget.spentAmount);

          committed[currency] =
              (committed[currency] ?? 0) +
              _number(budget.committedAmount);

          if (budget.isOverBudget) overBudget++;
          if (budget.isNearLimit) nearLimit++;
        }

        return _dataCard(
          icon: Icons.account_balance_rounded,
          title: 'Budgets actifs',
          color: gtmAmber,
          count: '${budgets.length} budget(s) chargé(s)',
          children: [
            _currencyLines('Montants alloués', allocated),
            _currencyLines('Montants dépensés', spent),
            _currencyLines('Montants engagés', committed),
            _simpleMetric('Budgets dépassés', '$overBudget'),
            _simpleMetric('Budgets proches de la limite', '$nearLimit'),
          ],
          footer:
              'Les montants engagés et dépensés sont des indicateurs '
              'budgétaires. Le budget restant ne représente pas le '
              'solde bancaire.',
        );
      },
    );
  }

  Widget _managementNotes() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: const Column(
        children: [
          _NoteRow(
            icon: Icons.account_balance_wallet_outlined,
            title: 'Trésorerie',
            description:
                'Argent actuellement disponible sur les comptes actifs.',
          ),
          Divider(height: 22),
          _NoteRow(
            icon: Icons.trending_up_rounded,
            title: 'Revenus',
            description:
                'Valeur des revenus enregistrés, distincte des '
                'encaissements réellement reçus.',
          ),
          Divider(height: 22),
          _NoteRow(
            icon: Icons.receipt_long_outlined,
            title: 'Dépenses',
            description:
                'Charges approuvées, avec distinction entre montants '
                'payés et montants restant à payer.',
          ),
          Divider(height: 22),
          _NoteRow(
            icon: Icons.pie_chart_outline_rounded,
            title: 'Budgets',
            description:
                'Allocation prévisionnelle et consommation budgétaire, '
                'distinctes des soldes de trésorerie.',
          ),
        ],
      ),
    );
  }

  Widget _dataCard({
    required IconData icon,
    required String title,
    required Color color,
    required String count,
    required List<Widget> children,
    required String footer,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: gtmInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      count,
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              footer,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _currencyLines(
    String label,
    Map<String, double> values,
  ) {
    if (values.isEmpty) {
      return _simpleMetric(label, '—');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          ...values.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      style: const TextStyle(
                        color: gtmInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    gtmMoney(entry.value, entry.key),
                    style: const TextStyle(
                      color: gtmInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _simpleMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadingCard(String title) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(
            'Chargement : $title...',
            style: const TextStyle(color: gtmSoft),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(String title, Object error) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: gtmCoral,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title indisponible',
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  error.toString(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: gtmSoft,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _currency(String? value) {
    final currency = value?.trim();
    if (currency == null || currency.isEmpty) return 'N/A';
    return currency.toUpperCase();
  }

  static double _number(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: gtmIris, size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: const TextStyle(
                  color: gtmSoft,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
