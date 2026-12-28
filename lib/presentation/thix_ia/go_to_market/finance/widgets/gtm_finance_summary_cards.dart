// lib/presentation/thix_ia/go_to_market/finance/widgets/gtm_finance_widgets.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_expense_providers.dart';

// ============================================================================
// FINANCE SUMMARY CARD
// ============================================================================

class GtmFinanceSummaryCard extends StatelessWidget {
  const GtmFinanceSummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.trend,
    this.trendIsPositive,
    this.onTap,
    this.loading = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final String? trend;
  final bool? trendIsPositive;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: gtmLine),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(.025),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 39,
                      height: 39,
                      decoration: BoxDecoration(
                        color: color.withOpacity(.11),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const Spacer(),
                    if (trend != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: (trendIsPositive == true
                                  ? gtmMint
                                  : gtmCoral)
                              .withOpacity(.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          trend!,
                          style: TextStyle(
                            color: trendIsPositive == true
                                ? gtmMint
                                : gtmCoral,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 17),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF788196),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 7),
                if (loading)
                  const SizedBox(
                    height: 25,
                    width: 90,
                    child: LinearProgressIndicator(minHeight: 3),
                  )
                else
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.5,
                    ),
                  ),
                if (subtitle != null) ...[
                  const SizedBox(height: 7),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// FINANCE SUMMARY GRID
// ============================================================================

class GtmFinanceSummaryCards extends StatelessWidget {
  const GtmFinanceSummaryCards({
    super.key,
    required this.currency,
    this.revenue = 0,
    this.expenses = 0,
    this.profit = 0,
    this.cashBalance = 0,
    this.budgetRemaining = 0,
    this.loading = false,
    this.onRevenueTap,
    this.onExpensesTap,
    this.onProfitTap,
    this.onCashTap,
    this.onBudgetTap,
  });

  final String currency;
  final double revenue;
  final double expenses;
  final double profit;
  final double cashBalance;
  final double budgetRemaining;
  final bool loading;

  final VoidCallback? onRevenueTap;
  final VoidCallback? onExpensesTap;
  final VoidCallback? onProfitTap;
  final VoidCallback? onCashTap;
  final VoidCallback? onBudgetTap;

  String _money(double amount) {
    return gtmMoney(amount, currency);
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      GtmFinanceSummaryCard(
        title: 'Revenus',
        value: _money(revenue),
        icon: Icons.trending_up_rounded,
        color: gtmMint,
        subtitle: 'Revenus enregistrés',
        onTap: onRevenueTap,
        loading: loading,
      ),
      GtmFinanceSummaryCard(
        title: 'Dépenses',
        value: _money(expenses),
        icon: Icons.trending_down_rounded,
        color: gtmCoral,
        subtitle: 'Dépenses comptabilisées',
        onTap: onExpensesTap,
        loading: loading,
      ),
      GtmFinanceSummaryCard(
        title: 'Résultat estimé',
        value: _money(profit),
        icon: Icons.account_balance_wallet_rounded,
        color: profit >= 0 ? gtmMint : gtmCoral,
        subtitle: profit >= 0
            ? 'Résultat positif'
            : 'Résultat négatif',
        onTap: onProfitTap,
        loading: loading,
      ),
      GtmFinanceSummaryCard(
        title: 'Trésorerie',
        value: _money(cashBalance),
        icon: Icons.account_balance_rounded,
        color: gtmIris,
        subtitle: 'Solde des comptes inclus',
        onTap: onCashTap,
        loading: loading,
      ),
      GtmFinanceSummaryCard(
        title: 'Budget disponible',
        value: _money(budgetRemaining),
        icon: Icons.pie_chart_outline_rounded,
        color: gtmAmber,
        subtitle: 'Montant restant à engager',
        onTap: onBudgetTap,
        loading: loading,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 560
                ? 2
                : 1;

        final spacing = 12.0;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: itemWidth,
              child: item,
            );
          }).toList(),
        );
      },
    );
  }
}

// ============================================================================
// COMPACT FINANCE METRIC
// ============================================================================

class GtmFinanceCompactMetric extends StatelessWidget {
  const GtmFinanceCompactMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.description,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF788196),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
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
}

// ============================================================================
// EXPENSE STATUS BADGE
// ============================================================================

class GtmExpenseStatusBadge extends StatelessWidget {
  const GtmExpenseStatusBadge({
    super.key,
    required this.status,
  });

  final String status;

  Color get _color {
    switch (status) {
      case 'draft':
        return gtmSoft;
      case 'pending':
        return gtmAmber;
      case 'approved':
        return gtmMint;
      case 'rejected':
        return gtmCoral;
      case 'paid':
        return gtmIris;
      case 'partially_paid':
        return gtmAmber;
      case 'overdue':
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  String get _label {
    switch (status) {
      case 'draft':
        return 'Brouillon';
      case 'pending':
        return 'En attente';
      case 'approved':
        return 'Approuvée';
      case 'rejected':
        return 'Rejetée';
      case 'paid':
        return 'Payée';
      case 'partially_paid':
        return 'Partiellement payée';
      case 'overdue':
        return 'En retard';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: _color.withOpacity(.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _label,
        style: TextStyle(
          color: _color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ============================================================================
// EXPENSE CARD
// ============================================================================

class GtmExpenseCard extends StatelessWidget {
  const GtmExpenseCard({
    super.key,
    required this.expense,
    this.onTap,
  });

  final GtmExpenseModel expense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gtmLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      expense.title,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GtmExpenseStatusBadge(status: expense.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                expense.description ?? '',
                style: const TextStyle(
                  color: Color(0xFF788196),
                  fontSize: 12,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: Color(0xFF929BAD),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    gtmFormatDate(expense.expenseDate),
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    gtmMoney(expense.amount, expense.currency),
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              if (expense.categoryName != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.category_rounded,
                      size: 14,
                      color: Color(0xFF929BAD),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        expense.categoryName!,
                        style: const TextStyle(
                          color: Color(0xFF929BAD),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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

// ============================================================================
// EXPENSE LIST
// ============================================================================

class GtmExpenseList extends ConsumerWidget {
  const GtmExpenseList({
    super.key,
    this.onExpenseTap,
    this.emptyMessage = 'Aucune dépense trouvée',
  });

  final void Function(GtmExpenseModel)? onExpenseTap;
  final String emptyMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(gtmExpensesProvider);

    return expensesAsync.when(
      data: (expenses) {
        if (expenses.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 64,
                    color: gtmSoft.withOpacity(.3),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    emptyMessage,
                    style: const TextStyle(
                      color: Color(0xFF788196),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: expenses.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            return GtmExpenseCard(
              expense: expenses[index],
              onTap: onExpenseTap != null
                  ? () => onExpenseTap!(expenses[index])
                  : null,
            );
          },
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: gtmCoral,
              ),
              const SizedBox(height: 16),
              Text(
                'Erreur de chargement',
                style: const TextStyle(
                  color: Color(0xFF172033),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                style: const TextStyle(
                  color: Color(0xFF788196),
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// FINANCIAL ACCOUNT CARD
// ============================================================================

class GtmFinancialAccountCard extends StatelessWidget {
  const GtmFinancialAccountCard({
    super.key,
    required this.account,
    this.onTap,
  });

  final GtmFinancialAccountModel account;
  final VoidCallback? onTap;

  IconData get _accountIcon {
    switch (account.accountType) {
      case 'cash':
        return Icons.money_rounded;
      case 'bank':
        return Icons.account_balance_rounded;
      case 'mobile_money':
        return Icons.phone_android_rounded;
      case 'card':
        return Icons.credit_card_rounded;
      default:
        return Icons.account_balance_wallet_rounded;
    }
  }

  Color get _accountColor {
    switch (account.accountType) {
      case 'cash':
        return gtmMint;
      case 'bank':
        return gtmIris;
      case 'mobile_money':
        return gtmAmber;
      case 'card':
        return gtmCoral;
      default:
        return gtmSoft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _accountColor;
    
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_accountIcon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      account.currency,
                      style: const TextStyle(
                        color: Color(0xFF788196),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    gtmMoney(account.currentBalance, account.currency),
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (account.openingBalance != account.currentBalance) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Ouverture: ${gtmMoney(account.openingBalance, account.currency)}',
                      style: const TextStyle(
                        color: Color(0xFF929BAD),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// REVENUE CARD
// ============================================================================

class GtmRevenueCard extends StatelessWidget {
  const GtmRevenueCard({
    super.key,
    required this.revenue,
    this.onTap,
  });

  final GtmRevenueModel revenue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gtmLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      revenue.title,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: gtmMint.withOpacity(.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Revenu',
                      style: TextStyle(
                        color: gtmMint,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                revenue.description ?? '',
                style: const TextStyle(
                  color: Color(0xFF788196),
                  fontSize: 12,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: Color(0xFF929BAD),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    gtmFormatDate(revenue.revenueDate),
                    style: const TextStyle(
                      color: Color(0xFF929BAD),
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    gtmMoney(revenue.amount, revenue.currency),
                    style: const TextStyle(
                      color: gtmMint,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// FINANCE STATS CARD
// ============================================================================

class GtmFinanceStatsCard extends ConsumerWidget {
  const GtmFinanceStatsCard({
    super.key,
    required this.currency,
  });

  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(gtmExpenseStatsProvider);

    return statsAsync.when(
      data: (stats) {
        if (stats == null) {
          return const SizedBox.shrink();
        }

        final totalExpenses = (stats['total_amount'] as num?)?.toDouble() ?? 0;
        final paidAmount = (stats['paid_amount'] as num?)?.toDouble() ?? 0;
        final pendingAmount = (stats['pending_amount'] as num?)?.toDouble() ?? 0;
        const totalRevenues = 0.0; // TODO: intégrer les revenus
        final profit = totalRevenues - totalExpenses;

        return GtmFinanceSummaryCards(
          currency: currency,
          revenue: totalRevenues,
          expenses: totalExpenses,
          profit: profit,
          cashBalance: paidAmount,
          budgetRemaining: pendingAmount,
        );
      },
      loading: () => const GtmFinanceSummaryCards(
        currency: currency,
        loading: true,
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

// ============================================================================
// EXPORT
// ============================================================================

export 'gtm_finance_summary_cards.dart' show GtmFinanceSummaryCard, GtmFinanceSummaryCards, GtmFinanceCompactMetric;
