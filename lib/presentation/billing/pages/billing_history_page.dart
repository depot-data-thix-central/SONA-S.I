import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

class BillingHistoryPage extends ConsumerStatefulWidget {
  const BillingHistoryPage({super.key});

  @override
  ConsumerState<BillingHistoryPage> createState() => _BillingHistoryPageState();
}

class _BillingHistoryPageState extends ConsumerState<BillingHistoryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(billingNotifierProvider.notifier).refreshPayments();
    });
  }

  num _n(dynamic v) => v is num ? v : num.tryParse(v?.toString() ?? '') ?? 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingProvider).valueOrNull ?? const BillingState();
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: BillingColors.bg,
        appBar: AppBar(
          backgroundColor: BillingColors.deepBlue,
          foregroundColor: Colors.white,
          title: const Text('Historique', style: TextStyle(fontWeight: FontWeight.w700)),
          bottom: const TabBar(
            indicatorColor: BillingColors.gold,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Transactions'), Tab(text: 'Tentatives'), Tab(text: 'Événements')],
          ),
        ),
        body: TabBarView(
          children: [
            _list(state.transactions, empty: 'Aucune transaction', builder: _txTile),
            _list(state.paymentAttempts, empty: 'Aucune tentative de paiement', builder: _attemptTile),
            _list(
              state.events,
              empty: 'Aucun événement',
              builder: (e) => ListTile(
                dense: true,
                leading: const Icon(Icons.timeline_rounded, color: BillingColors.soft),
                title: Text(e['event_type']?.toString() ?? '',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text(e['reason']?.toString() ?? '', style: const TextStyle(fontSize: 11.5)),
                trailing: Text(
                  BillingFormat.date(DateTime.tryParse(e['created_at']?.toString() ?? '')),
                  style: const TextStyle(fontSize: 11, color: BillingColors.soft),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<Map<String, dynamic>> items,
      {required String empty, required Widget Function(Map<String, dynamic>) builder}) {
    return RefreshIndicator(
      color: BillingColors.deepBlue,
      onRefresh: () => ref.read(billingNotifierProvider.notifier).refreshPayments(),
      child: items.isEmpty
          ? ListView(children: [BillingEmpty(label: empty)])
          : ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => BillingCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: builder(items[i]),
              ),
            ),
    );
  }

  Widget _txTile(Map<String, dynamic> t) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        t['description']?.toString() ?? t['transaction_type']?.toString() ?? 'Transaction',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${t['merchant_transaction_id'] ?? t['reference'] ?? ''}\n'
        '${BillingFormat.dateTime(DateTime.tryParse(t['created_at']?.toString() ?? ''))}',
        style: const TextStyle(fontSize: 11, color: BillingColors.soft),
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(BillingFormat.money(_n(t['amount_minor']), t['currency']?.toString() ?? ''),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 4),
          BillingStatusChip(status: t['status']?.toString() ?? '', compact: true),
        ],
      ),
    );
  }

  Widget _attemptTile(Map<String, dynamic> a) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        '${a['method'] == 'card' ? 'Carte' : 'Mobile Money'} · ${a['purpose'] ?? ''}',
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${a['external_reference'] ?? a['id']}\n'
        '${BillingFormat.dateTime(DateTime.tryParse(a['created_at']?.toString() ?? ''))}',
        style: const TextStyle(fontSize: 11, color: BillingColors.soft),
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(BillingFormat.money(_n(a['amount_minor']), a['currency']?.toString() ?? ''),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          const SizedBox(height: 4),
          BillingStatusChip(status: a['status']?.toString() ?? '', compact: true),
        ],
      ),
    );
  }
}
