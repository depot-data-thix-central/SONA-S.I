
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_forecast_center_page.dart
// NYIKA IA — Go to Market · Finance Forecast Center
// Prévisions de trésorerie, analyse des flux et alertes financières.
// Réutilise les transactions et comptes financiers existants.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinanceForecastCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceForecastCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceForecastCenterPage> createState() =>
      _GtmFinanceForecastCenterPageState();
}

class _GtmFinanceForecastCenterPageState
    extends ConsumerState<GtmFinanceForecastCenterPage> {
  int _forecastDays = 30;
  int _historyDays = 30;

  String _selectedView = 'forecast';

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  DateTime? _date(dynamic value) {
    if (value is DateTime) return value;
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  String _money(double amount, String currency) {
    return gtmMoney(amount, currency);
  }

  String _dateLabel(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  DateTime _day(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  List<dynamic> _postedTransactions(List<dynamic> transactions) {
    return transactions.where((transaction) {
      return transaction.status == 'posted';
    }).toList();
  }

  double _inflow(dynamic transaction) {
    final flow = transaction.flow?.toString();
    if (flow == 'inflow' || transaction.transactionType == 'income') {
      return _number(transaction.amount);
    }
    return 0;
  }

  double _outflow(dynamic transaction) {
    final flow = transaction.flow?.toString();
    if (flow == 'outflow' || transaction.transactionType == 'expense') {
      return _number(transaction.amount);
    }
    return 0;
  }

  String _currency(List<dynamic> transactions) {
    for (final transaction in transactions) {
      final value = transaction.currency?.toString();
      if (value != null && value.isNotEmpty) return value;
    }
    return 'USD';
  }

  List<dynamic> _historyTransactions(
    List<dynamic> transactions,
  ) {
    final start = _day(
      DateTime.now().subtract(Duration(days: _historyDays)),
    );

    return _postedTransactions(transactions).where((transaction) {
      final date = _date(transaction.transactionDate);
      return date != null && !_day(date).isBefore(start);
    }).toList();
  }

  double _sumInflow(List<dynamic> transactions) {
    return transactions.fold<double>(
      0,
      (sum, transaction) => sum + _inflow(transaction),
    );
  }

  double _sumOutflow(List<dynamic> transactions) {
    return transactions.fold<double>(
      0,
      (sum, transaction) => sum + _outflow(transaction),
    );
  }

  double _net(List<dynamic> transactions) {
    return _sumInflow(transactions) - _sumOutflow(transactions);
  }

  double _dailyAverage(List<dynamic> transactions, bool inflow) {
    if (transactions.isEmpty) return 0;

    final values = transactions.map((transaction) {
      return inflow
          ? _inflow(transaction)
          : _outflow(transaction);
    });

    final total = values.fold<double>(0, (a, b) => a + b);
    return total / _historyDays;
  }

  double _currentBalance(List<dynamic> accounts) {
    return accounts.fold<double>(
      0,
      (sum, account) {
        if (account.isActive == false) return sum;
        return sum + _number(account.currentBalance);
      },
    );
  }

  List<Map<String, dynamic>> _buildForecast({
    required double currentBalance,
    required double averageInflow,
    required double averageOutflow,
    required int days,
  }) {
    final result = <Map<String, dynamic>>[];
    final today = _day(DateTime.now());

    for (int i = 0; i <= days; i++) {
      final date = today.add(Duration(days: i));
      final projectedInflow = averageInflow * i;
      final projectedOutflow = averageOutflow * i;

      result.add({
        'date': date,
        'balance': currentBalance +
            projectedInflow -
            projectedOutflow,
        'inflow': projectedInflow,
        'outflow': projectedOutflow,
      });
    }

    return result;
  }

  double _minimumBalance(List<Map<String, dynamic>> forecast) {
    if (forecast.isEmpty) return 0;

    return forecast.fold<double>(
      double.infinity,
      (minimum, item) {
        final balance = _number(item['balance']);
        return balance < minimum ? balance : minimum;
      },
    );
  }

  DateTime? _firstNegativeDate(
    List<Map<String, dynamic>> forecast,
  ) {
    for (final item in forecast) {
      if (_number(item['balance']) < 0) {
        return item['date'] as DateTime;
      }
    }
    return null;
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gtmLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 12),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Theme.of(context).hintColor,
                  fontSize: 9,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _periodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Horizon de prévision',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 8,
          children: [
            _choice(7, '7 jours'),
            _choice(30, '30 jours'),
            _choice(60, '60 jours'),
            _choice(90, '90 jours'),
          ],
        ),
      ],
    );
  }

  Widget _choice(int days, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _forecastDays == days,
      onSelected: (_) => setState(() => _forecastDays = days),
    );
  }

  Widget _historySelector() {
    return Wrap(
      spacing: 8,
      children: [
        _historyChoice(7, '7 jours'),
        _historyChoice(30, '30 jours'),
        _historyChoice(60, '60 jours'),
        _historyChoice(90, '90 jours'),
      ],
    );
  }

  Widget _historyChoice(int days, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _historyDays == days,
      onSelected: (_) => setState(() => _historyDays = days),
    );
  }

  Widget _viewSelector() {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(
          value: 'forecast',
          label: Text('Prévisions'),
          icon: Icon(Icons.trending_up),
        ),
        ButtonSegment(
          value: 'history',
          label: Text('Historique'),
          icon: Icon(Icons.history),
        ),
      ],
      selected: {_selectedView},
      onSelectionChanged: (values) {
        setState(() => _selectedView = values.first);
      },
    );
  }

  Widget _balanceHero({
    required double balance,
    required double projected,
    required String currency,
  }) {
    final positive = projected >= 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [gtmInk, gtmIris],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Solde disponible actuel',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 7),
          Text(
            _money(balance, currency),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 18),
          const Divider(color: Colors.white24),
          const SizedBox(height: 12),
          const Text(
            'Solde estimé à la fin de la période',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Text(
            _money(projected, currency),
            style: TextStyle(
              color: positive ? Colors.white : Colors.orange.shade200,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Projection indicative basée sur les flux historiques.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: .75),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  Widget _forecastTimeline({
    required List<Map<String, dynamic>> forecast,
    required String currency,
  }) {
    if (forecast.isEmpty) {
      return _empty(
        'Prévisions indisponibles',
        'Aucune donnée suffisante pour construire une projection.',
      );
    }

    final indices = <int>{0};

    for (int i = 1; i < forecast.length; i++) {
      if (i % 7 == 0 || i == forecast.length - 1) {
        indices.add(i);
      }
    }

    final items = indices.toList()..sort();

    return Column(
      children: items.map((index) {
        final item = forecast[index];
        final date = item['date'] as DateTime;
        final balance = _number(item['balance']);
        final isNegative = balance < 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isNegative ? gtmCoral : gtmMint,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  _dateLabel(date),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              Text(
                _money(balance, currency),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: isNegative ? gtmCoral : null,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _historyList(
    List<dynamic> transactions,
    String currency,
  ) {
    final sorted = [...transactions];

    sorted.sort((a, b) {
      final da = _date(a.transactionDate) ?? DateTime(2000);
      final db = _date(b.transactionDate) ?? DateTime(2000);
      return db.compareTo(da);
    });

    if (sorted.isEmpty) {
      return _empty(
        'Aucun mouvement comptabilisé',
        'Les transactions validées apparaîtront ici.',
      );
    }

    return Column(
      children: sorted.take(100).map((transaction) {
        final inflow = _inflow(transaction);
        final outflow = _outflow(transaction);
        final income = inflow > 0;
        final amount = income ? inflow : outflow;
        final date = _date(transaction.transactionDate);
        final description =
            transaction.description?.toString() ?? 'Mouvement financier';

        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: (income ? gtmMint : gtmCoral)
                    .withValues(alpha: .12),
                child: Icon(
                  income ? Icons.south_west : Icons.north_east,
                  color: income ? gtmMint : gtmCoral,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date == null ? 'Date inconnue' : _dateLabel(date),
                      style: TextStyle(
                        color: Theme.of(context).hintColor,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${income ? '+' : '-'}${_money(amount, currency)}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: income ? gtmMint : gtmCoral,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _alerts({
    required double currentBalance,
    required double projectedBalance,
    required double dailyInflow,
    required double dailyOutflow,
    required DateTime? negativeDate,
    required String currency,
  }) {
    final alerts = <(String, String, Color, IconData)>[];

    if (currentBalance < 0) {
      alerts.add((
        'Solde négatif',
        'Le solde cumulé des comptes actifs est négatif.',
        gtmCoral,
        Icons.warning_amber,
      ));
    }

    if (negativeDate != null) {
      alerts.add((
        'Risque de trésorerie',
        'La projection indique un solde négatif autour du ${_dateLabel(negativeDate)}.',
        gtmCoral,
        Icons.trending_down,
      ));
    }

    if (dailyOutflow > dailyInflow && dailyOutflow > 0) {
      alerts.add((
        'Sorties supérieures aux entrées',
        'Les sorties quotidiennes moyennes dépassent les entrées.',
        gtmAmber,
        Icons.compare_arrows,
      ));
    }

    if (projectedBalance < currentBalance) {
      alerts.add((
        'Trésorerie en diminution',
        'Le solde projeté est inférieur au solde actuel.',
        gtmAmber,
        Icons.trending_down,
      ));
    }

    if (alerts.isEmpty) {
      alerts.add((
        'Situation stable',
        'Aucun risque évident détecté avec les données disponibles.',
        gtmMint,
        Icons.check_circle_outline,
      ));
    }

    return Column(
      children: alerts.map((alert) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: alert.$3.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: alert.$3.withValues(alpha: .2),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(alert.$4, color: alert.$3),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.$1,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      alert.$2,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _empty(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 25),
      child: Center(
        child: Column(
          children: [
            const Icon(
              Icons.insights_outlined,
              color: Colors.grey,
              size: 40,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).hintColor,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent({
    required List<dynamic> transactions,
    required List<dynamic> accounts,
  }) {
    final posted = _postedTransactions(transactions);
    final history = _historyTransactions(posted);
    final currency = _currency(posted);

    final currentBalance = _currentBalance(accounts);
    final inflow = _sumInflow(history);
    final outflow = _sumOutflow(history);
    final net = inflow - outflow;

    final averageInflow = _dailyAverage(history, true);
    final averageOutflow = _dailyAverage(history, false);

    final forecast = _buildForecast(
      currentBalance: currentBalance,
      averageInflow: averageInflow,
      averageOutflow: averageOutflow,
      days: _forecastDays,
    );

    final projectedBalance = forecast.isEmpty
        ? currentBalance
        : _number(forecast.last['balance']);

    final minimumBalance = _minimumBalance(forecast);
    final negativeDate = _firstNegativeDate(forecast);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(gtmFinancialTransactionsProvider);
        ref.invalidate(gtmFinancialAccountsProvider);
        await Future.wait([
          ref.read(gtmFinancialTransactionsProvider.future),
          ref.read(gtmFinancialAccountsProvider.future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _balanceHero(
            balance: currentBalance,
            projected: projectedBalance,
            currency: currency,
          ),
          const SizedBox(height: 20),
          _sectionTitle('Indicateurs financiers'),
          Row(
            children: [
              _metric(
                title: 'Entrées historiques',
                value: _money(inflow, currency),
                icon: Icons.south_west,
                color: gtmMint,
              ),
              const SizedBox(width: 10),
              _metric(
                title: 'Sorties historiques',
                value: _money(outflow, currency),
                icon: Icons.north_east,
                color: gtmCoral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(
                title: 'Flux net historique',
                value: _money(net, currency),
                icon: Icons.account_balance_wallet_outlined,
                color: net >= 0 ? gtmMint : gtmCoral,
              ),
              const SizedBox(width: 10),
              _metric(
                title: 'Solde minimum projeté',
                value: _money(minimumBalance, currency),
                icon: Icons.low_priority,
                color: minimumBalance >= 0 ? gtmMint : gtmCoral,
              ),
            ],
          ),
          const SizedBox(height: 22),
          _sectionTitle(
            'Prévisions',
            subtitle: 'Projection fondée sur les flux comptabilisés.',
          ),
          _periodSelector(),
          const SizedBox(height: 15),
          _forecastTimeline(
            forecast: forecast,
            currency: currency,
          ),
          const SizedBox(height: 22),
          _sectionTitle(
            'Alertes financières',
            subtitle: 'Indicateurs calculés à partir des données disponibles.',
          ),
          _alerts(
            currentBalance: currentBalance,
            projectedBalance: projectedBalance,
            dailyInflow: averageInflow,
            dailyOutflow: averageOutflow,
            negativeDate: negativeDate,
            currency: currency,
          ),
          const SizedBox(height: 22),
          _sectionTitle('Historique des flux'),
          _historySelector(),
          const SizedBox(height: 12),
          _viewSelector(),
          const SizedBox(height: 14),
          if (_selectedView == 'history')
            _historyList(history, currency)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Entrée moyenne par jour : ${_money(averageInflow, currency)}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 7),
                Text(
                  'Sortie moyenne par jour : ${_money(averageOutflow, currency)}',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 7),
                Text(
                  'Période historique analysée : $_historyDays jours',
                  style: TextStyle(
                    color: Theme.of(context).hintColor,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: gtmAmber.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Important : les prévisions sont des estimations statistiques '
              'basées sur les mouvements comptabilisés. Elles ne remplacent '
              'pas les échéanciers des factures, les dépenses récurrentes, '
              'les créances clients ou les engagements fournisseurs. '
              'Les transferts internes ne sont pas comptés comme des entrées '
              'ou des sorties.',
              style: TextStyle(fontSize: 11, height: 1.5),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync =
        ref.watch(gtmFinancialTransactionsProvider);
    final accountsAsync = ref.watch(gtmFinancialAccountsProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        title: const Text(
          'Prévisions financières',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(gtmFinancialTransactionsProvider);
              ref.invalidate(gtmFinancialAccountsProvider);
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: transactionsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 40),
                const SizedBox(height: 12),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(gtmFinancialTransactionsProvider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (transactions) {
          return accountsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (error, stack) => Center(
              child: Text(error.toString()),
            ),
            data: (accounts) => _buildContent(
              transactions: transactions,
              accounts: accounts,
            ),
          );
        },
      ),
    );
  }
}
