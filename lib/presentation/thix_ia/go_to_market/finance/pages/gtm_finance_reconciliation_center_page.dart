
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_reconciliation_center_page.dart
// NYIKA IA — Go to Market · Financial Reconciliation & Anomaly Control Center
// Contrôle préliminaire des transactions et comptes.
// Aucune modification directe des soldes ou validation comptable n'est effectuée ici.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_account_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinanceReconciliationCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceReconciliationCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceReconciliationCenterPage> createState() =>
      _GtmFinanceReconciliationCenterPageState();
}

class _GtmFinanceReconciliationCenterPageState
    extends ConsumerState<GtmFinanceReconciliationCenterPage> {
  String _filter = 'all';

  static const _filters = <String, String>{
    'all': 'Tout',
    'pending': 'En attente',
    'duplicates': 'Doublons possibles',
    'accounts': 'Comptes',
  };

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);
    final transactionsAsync = ref.watch(gtmFinancialTransactionsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(context, 'Contrôle financier', 'Financial control',
              'Udhibiti wa fedha'),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: () {
              ref.invalidate(gtmFinancialAccountsProvider);
              ref.invalidate(gtmFinancialTransactionsProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: accountsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(
          gs(context, 'Impossible de charger les comptes.',
              'Unable to load accounts.', 'Imeshindikana kupakia akaunti.'),
          error,
        ),
        data: (accounts) => transactionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _errorState(
            gs(context, 'Impossible de charger les transactions.',
                'Unable to load transactions.',
                'Imeshindikana kupakia miamala.'),
            error,
          ),
          data: (transactions) => _buildContent(
            accounts: accounts,
            transactions: transactions,
          ),
        ),
      ),
    );
  }

  Widget _buildContent({
    required List<dynamic> accounts,
    required List<dynamic> transactions,
  }) {
    final pending = transactions.where((transaction) {
      return _value(transaction, 'status') == 'pending';
    }).toList();

    final duplicates = _findPossibleDuplicates(transactions);

    final negativeAccounts = accounts.where((account) {
      return _number(_value(account, 'currentBalance')) < 0;
    }).toList();

    final unreconciledAccounts = accounts.where((account) {
      final lastReconciled = _value(account, 'lastReconciledAt');
      return lastReconciled == null;
    }).toList();

    final visiblePending = _filter == 'all' || _filter == 'pending';
    final visibleDuplicates = _filter == 'all' || _filter == 'duplicates';
    final visibleAccounts = _filter == 'all' || _filter == 'accounts';

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(gtmFinancialAccountsProvider);
        ref.invalidate(gtmFinancialTransactionsProvider);
        await Future.wait([
          ref.read(gtmFinancialAccountsProvider.future),
          ref.read(gtmFinancialTransactionsProvider.future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _introCard(),
          const SizedBox(height: 16),
          _summaryGrid(
            pendingCount: pending.length,
            duplicateCount: duplicates.length,
            negativeCount: negativeAccounts.length,
            unreconciledCount: unreconciledAccounts.length,
          ),
          const SizedBox(height: 20),
          _filterBar(),
          const SizedBox(height: 16),
          if (visiblePending) ...[
            _sectionTitle(
              gs(context, 'Transactions en attente',
                  'Pending transactions', 'Miamala inayosubiri'),
              pending.length,
              Icons.hourglass_top_rounded,
            ),
            const SizedBox(height: 10),
            if (pending.isEmpty)
              _emptyCard(
                gs(context, 'Aucune transaction en attente.',
                    'No pending transactions.',
                    'Hakuna miamala inayosubiri.'),
              )
            else
              ...pending.map(_pendingTransactionCard),
            const SizedBox(height: 20),
          ],
          if (visibleDuplicates) ...[
            _sectionTitle(
              gs(context, 'Doublons potentiels',
                  'Potential duplicates', 'Miamala inayoweza kujirudia'),
              duplicates.length,
              Icons.copy_all_rounded,
            ),
            const SizedBox(height: 10),
            if (duplicates.isEmpty)
              _emptyCard(
                gs(context, 'Aucun doublon potentiel détecté.',
                    'No potential duplicates detected.',
                    'Hakuna miamala inayoweza kujirudia iliyogunduliwa.'),
              )
            else
              ...duplicates.map(_duplicateCard),
            const SizedBox(height: 20),
          ],
          if (visibleAccounts) ...[
            _sectionTitle(
              gs(context, 'Vérification des comptes',
                  'Account review', 'Ukaguzi wa akaunti'),
              accounts.length,
              Icons.account_balance_rounded,
            ),
            const SizedBox(height: 10),
            if (accounts.isEmpty)
              _emptyCard(
                gs(context, 'Aucun compte financier enregistré.',
                    'No financial accounts registered.',
                    'Hakuna akaunti za fedha zilizosajiliwa.'),
              )
            else
              ...accounts.map((account) {
                final isNegative =
                    _number(_value(account, 'currentBalance')) < 0;
                final lastReconciled =
                    _value(account, 'lastReconciledAt');

                return _accountCard(
                  account,
                  isNegative: isNegative,
                  lastReconciled: lastReconciled,
                );
              }),
            const SizedBox(height: 20),
          ],
          _limitationsCard(),
        ],
      ),
    );
  }

  Widget _introCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [gtmInk, Color(0xFF303B64)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.fact_check_rounded,
              color: Colors.white, size: 28),
          const SizedBox(height: 12),
          Text(
            gs(context, 'Surveillez la fiabilité financière',
                'Monitor financial integrity',
                'Fuatilia uaminifu wa fedha'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            gs(
              context,
              'Identifiez les opérations à vérifier avant de clôturer vos comptes.',
              'Identify operations that need review before closing your accounts.',
              'Tambua miamala inayohitaji ukaguzi kabla ya kufunga akaunti.',
            ),
            style: const TextStyle(
              color: Colors.white70,
              height: 1.45,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryGrid({
    required int pendingCount,
    required int duplicateCount,
    required int negativeCount,
    required int unreconciledCount,
  }) {
    final items = [
      _MetricData(
        gs(context, 'En attente', 'Pending', 'Inasubiri'),
        pendingCount,
        Icons.hourglass_empty_rounded,
        gtmAmber,
      ),
      _MetricData(
        gs(context, 'Doublons', 'Duplicates', 'Marudio'),
        duplicateCount,
        Icons.copy_rounded,
        gtmCoral,
      ),
      _MetricData(
        gs(context, 'Soldes négatifs', 'Negative balances',
            'Salio hasi'),
        negativeCount,
        Icons.trending_down_rounded,
        gtmCoral,
      ),
      _MetricData(
        gs(context, 'À rapprocher', 'To reconcile', 'Kukaguliwa'),
        unreconciledCount,
        Icons.account_balance_wallet_rounded,
        gtmIris,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.65,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: gtmLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(item.icon, color: item.color, size: 19),
                  const Spacer(),
                  Text(
                    '${item.value}',
                    style: const TextStyle(
                      color: gtmInk,
                      fontWeight: FontWeight.w900,
                      fontSize: 21,
                    ),
                  ),
                ],
              ),
              Text(
                item.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: gtmSoft,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.entries.map((entry) {
          final selected = _filter == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: selected,
              onSelected: (_) => setState(() => _filter = entry.key),
              selectedColor: gtmIris.withValues(alpha: .14),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmInk,
                fontWeight: FontWeight.w700,
              ),
              side: BorderSide(
                color: selected ? gtmIris : gtmLine,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _sectionTitle(String title, int count, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: gtmIris, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: gtmIris.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: gtmIris,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _pendingTransactionCard(dynamic transaction) {
    final amount = _number(_value(transaction, 'amount'));
    final currency = '${_value(transaction, 'currency') ?? ''}';
    final description =
        '${_value(transaction, 'description') ?? 'Transaction'}';
    final reference = _value(transaction, 'reference');
    final date = _value(transaction, 'transactionDate');

    return _baseCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBox(Icons.pending_actions_rounded, gtmAmber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_formatDate(date)}${reference == null ? '' : ' · $reference'}',
                  style: const TextStyle(color: gtmSoft, fontSize: 11),
                ),
                const SizedBox(height: 7),
                Text(
                  '${gtmMoney(amount, currency)} · ${_value(transaction, 'transactionType') ?? ''}',
                  style: const TextStyle(
                    color: gtmAmber,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.visibility_outlined, color: gtmSoft, size: 19),
        ],
      ),
    );
  }

  Widget _duplicateCard(_DuplicatePair pair) {
    final first = pair.first;
    final second = pair.second;
    final amount = _number(_value(first, 'amount'));
    final currency = '${_value(first, 'currency') ?? ''}';

    return _baseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconBox(Icons.copy_all_rounded, gtmCoral),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  gs(context, 'Deux opérations similaires',
                      'Two similar operations',
                      'Miamala miwili inayofanana'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(Icons.warning_amber_rounded, color: gtmCoral),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            gtmMoney(amount, currency),
            style: const TextStyle(
              color: gtmInk,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${_formatDate(_value(first, 'transactionDate'))} · ${_formatDate(_value(second, 'transactionDate'))}',
            style: const TextStyle(color: gtmSoft, fontSize: 12),
          ),
          const SizedBox(height: 7),
          Text(
            gs(
              context,
              'Même compte, montant et référence ou description proches. Vérification manuelle nécessaire.',
              'Same account, amount and similar reference or description. Manual review required.',
              'Akaunti na kiasi vinafanana. Ukaguzi wa mkono unahitajika.',
            ),
            style: const TextStyle(
              color: gtmSoft,
              height: 1.4,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountCard(
    dynamic account, {
    required bool isNegative,
    required dynamic lastReconciled,
  }) {
    final name = '${_value(account, 'name') ?? 'Account'}';
    final currency = '${_value(account, 'currency') ?? ''}';
    final balance = _number(_value(account, 'currentBalance'));
    final isActive = _value(account, 'isActive') != false;

    return _baseCard(
      child: Row(
        children: [
          _iconBox(
            _accountIcon(_value(account, 'accountType')),
            isNegative ? gtmCoral : gtmIris,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_value(account, 'accountType') ?? ''} · ${isActive ? 'Actif' : 'Inactif'}',
                  style: const TextStyle(color: gtmSoft, fontSize: 11),
                ),
                const SizedBox(height: 5),
                Text(
                  lastReconciled == null
                      ? gs(context, 'Aucune date de rapprochement',
                          'No reconciliation date',
                          'Hakuna tarehe ya ukaguzi')
                      : '${gs(context, 'Dernier contrôle', 'Last review', 'Ukaguzi wa mwisho')} : ${_formatDate(lastReconciled)}',
                  style: const TextStyle(color: gtmSoft, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                gtmMoney(balance, currency),
                style: TextStyle(
                  color: isNegative ? gtmCoral : gtmInk,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
              if (isNegative)
                const Text(
                  'Solde négatif',
                  style: TextStyle(
                    color: gtmCoral,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _limitationsCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: gtmAmber.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gtmAmber.withValues(alpha: .25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: gtmAmber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              gs(
                context,
                'Ces contrôles sont des alertes indicatives. Un doublon potentiel n’est pas une fraude confirmée. Le rapprochement bancaire officiel, son historique d’audit et la correction des soldes nécessitent une opération serveur sécurisée.',
                'These checks are indicative alerts. A potential duplicate is not confirmed fraud. Official bank reconciliation, its audit history and balance corrections require a secure server operation.',
                'Ukaguzi huu ni wa tahadhari. Muamala unaofanana si uthibitisho wa udanganyifu. Ulinganishaji rasmi na historia ya ukaguzi vinahitaji mfumo salama wa seva.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_DuplicatePair> _findPossibleDuplicates(List<dynamic> transactions) {
    final candidates = transactions.where((transaction) {
      final status = _value(transaction, 'status');
      return status == 'posted' || status == 'pending';
    }).toList();

    final result = <_DuplicatePair>[];

    for (var i = 0; i < candidates.length; i++) {
      final first = candidates[i];

      for (var j = i + 1; j < candidates.length; j++) {
        final second = candidates[j];

        if (_sameTransaction(first, second)) {
          result.add(_DuplicatePair(first, second));
          if (result.length >= 50) return result;
        }
      }
    }

    return result;
  }

  bool _sameTransaction(dynamic first, dynamic second) {
    final firstAccount = _value(first, 'accountId');
    final secondAccount = _value(second, 'accountId');

    if (firstAccount != secondAccount) return false;

    final firstAmount = _number(_value(first, 'amount'));
    final secondAmount = _number(_value(second, 'amount'));

    if (firstAmount != secondAmount) return false;

    final firstCurrency = _value(first, 'currency');
    final secondCurrency = _value(second, 'currency');

    if (firstCurrency != secondCurrency) return false;

    final firstType = _value(first, 'transactionType');
    final secondType = _value(second, 'transactionType');

    if (firstType != secondType) return false;

    final firstDate = _dateOnly(_value(first, 'transactionDate'));
    final secondDate = _dateOnly(_value(second, 'transactionDate'));

    if (firstDate == null || secondDate == null || firstDate != secondDate) {
      return false;
    }

    final firstReference =
        _normalize(_value(first, 'reference') ??
            _value(first, 'externalReference'));
    final secondReference =
        _normalize(_value(second, 'reference') ??
            _value(second, 'externalReference'));

    if (firstReference.isNotEmpty && secondReference.isNotEmpty) {
      return firstReference == secondReference;
    }

    final firstDescription =
        _normalize(_value(first, 'description'));
    final secondDescription =
        _normalize(_value(second, 'description'));

    return firstDescription.isNotEmpty &&
        firstDescription == secondDescription;
  }

  String _normalize(dynamic value) {
    return '${value ?? ''}'
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  String? _dateOnly(dynamic value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse('$value');
    if (parsed == null) return null;
    return '${parsed.year}-${parsed.month}-${parsed.day}';
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }

  dynamic _value(dynamic object, String key) {
    if (object is Map) return object[key];

    try {
      switch (key) {
        case 'status':
          return object.status;
        case 'amount':
          return object.amount;
        case 'currency':
          return object.currency;
        case 'transactionDate':
          return object.transactionDate;
        case 'description':
          return object.description;
        case 'reference':
          return object.reference;
        case 'externalReference':
          return object.externalReference;
        case 'accountId':
          return object.accountId;
        case 'transactionType':
          return object.transactionType;
        case 'currentBalance':
          return object.currentBalance;
        case 'lastReconciledAt':
          return object.lastReconciledAt;
        case 'name':
          return object.name;
        case 'accountType':
          return object.accountType;
        case 'isActive':
          return object.isActive;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  IconData _accountIcon(dynamic type) {
    switch ('$type') {
      case 'cash':
        return Icons.payments_outlined;
      case 'bank':
        return Icons.account_balance_outlined;
      case 'mobile_money':
        return Icons.phone_android_rounded;
      case 'card':
        return Icons.credit_card_rounded;
      default:
        return Icons.wallet_outlined;
    }
  }

  Widget _iconBox(IconData icon, Color color) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }

  Widget _baseCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: child,
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: gtmLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              color: gtmMint, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: gtmSoft, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState(String message, Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                color: gtmCoral, size: 36),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmSoft, fontSize: 11),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                ref.invalidate(gtmFinancialAccountsProvider);
                ref.invalidate(gtmFinancialTransactionsProvider);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricData {
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  const _MetricData(this.label, this.value, this.icon, this.color);
}

class _DuplicatePair {
  final dynamic first;
  final dynamic second;

  const _DuplicatePair(this.first, this.second);
}
