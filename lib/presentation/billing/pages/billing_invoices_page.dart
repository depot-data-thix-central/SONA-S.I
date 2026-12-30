import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../billing_core.dart';
import '../billing_routes.dart';
import '../providers/billing_provider.dart';
import '../widgets/billing_theme.dart';

class BillingInvoicesPage extends ConsumerStatefulWidget {
  const BillingInvoicesPage({super.key});

  @override
  ConsumerState<BillingInvoicesPage> createState() => _BillingInvoicesPageState();
}

class _BillingInvoicesPageState extends ConsumerState<BillingInvoicesPage> {
  String _filter = 'all';

  num _n(dynamic v) => v is num ? v : num.tryParse(v?.toString() ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(billingNotifierProvider.notifier).refreshPayments();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(billingProvider).valueOrNull ?? const BillingState();
    final invoices = state.invoices.where((i) {
      final s = i['status']?.toString() ?? '';
      switch (_filter) {
        case 'paid':
          return s == 'paid';
        case 'due':
          return BillingInvoiceStatus.getIsPayable(s);
        case 'void':
          return s == 'voided' || s == 'cancelled';
        default:
          return true;
      }
    }).toList();

    return Scaffold(
      backgroundColor: BillingColors.bg,
      appBar: AppBar(
        backgroundColor: BillingColors.deepBlue,
        foregroundColor: Colors.white,
        title: const Text('Mes factures', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Wrap(
              spacing: 8,
              children: [
                _chip('all', 'Toutes'),
                _chip('due', 'À régler'),
                _chip('paid', 'Payées'),
                _chip('void', 'Annulées'),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: BillingColors.deepBlue,
              onRefresh: () => ref.read(billingNotifierProvider.notifier).refreshPayments(),
              child: invoices.isEmpty
                  ? ListView(children: const [BillingEmpty(label: 'Aucune facture')])
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: invoices.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final inv = invoices[i];
                        return BillingCard(
                          onTap: () => context.go(BillingRoutes.invoiceDetailPath(inv['id'].toString())),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                inv['status'] == 'paid'
                                    ? Icons.receipt_long_rounded
                                    : Icons.request_quote_outlined,
                                color: inv['status'] == 'paid'
                                    ? BillingColors.success
                                    : BillingColors.pending,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(inv['invoice_number']?.toString() ?? '',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Émise ${BillingFormat.date(DateTime.tryParse(inv['issued_at']?.toString() ?? ''))} · '
                                      'Échéance ${BillingFormat.date(DateTime.tryParse(inv['due_at']?.toString() ?? ''))}',
                                      style: const TextStyle(fontSize: 11.5, color: BillingColors.soft),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    BillingFormat.money(_n(inv['total_amount_minor']), inv['currency']?.toString() ?? ''),
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  BillingStatusChip(status: inv['status']?.toString() ?? '', compact: true),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String value, String label) {
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: BillingColors.deepBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : BillingColors.text,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
