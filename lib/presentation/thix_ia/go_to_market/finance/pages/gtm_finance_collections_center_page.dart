
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_finance_collections_center_page.dart
// SONA S.I — Go to Market · Collections & Receivables Center
// Suivi des créances, des retards et des encaissements.
// Un encaissement est une collecte de revenu existant, pas un nouveau revenu.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_revenue_model.dart';
import '../providers/gtm_finance_providers.dart';

class GtmFinanceCollectionsCenterPage extends ConsumerStatefulWidget {
  const GtmFinanceCollectionsCenterPage({super.key});

  @override
  ConsumerState<GtmFinanceCollectionsCenterPage> createState() =>
      _GtmFinanceCollectionsCenterPageState();
}

class _GtmFinanceCollectionsCenterPageState
    extends ConsumerState<GtmFinanceCollectionsCenterPage> {
  String _filter = 'all';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final revenuesAsync = ref.watch(gtmRevenuesProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        elevation: 0,
        title: Text(
          gs(context, 'Créances & encaissements',
              'Receivables & collections', 'Madeni na makusanyo'),
          style: const TextStyle(
            color: gtmInk,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: gs(context, 'Actualiser', 'Refresh', 'Onyesha upya'),
            onPressed: () => ref.invalidate(gtmRevenuesProvider),
            icon: const Icon(Icons.refresh_rounded, color: gtmInk),
          ),
        ],
      ),
      body: revenuesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(error),
        data: (revenues) => _buildContent(revenues),
      ),
    );
  }

  Widget _buildContent(List<GtmRevenueModel> revenues) {
    final outstanding = revenues
        .where((revenue) => revenue.hasOutstandingBalance)
        .toList();

    final overdue = outstanding.where(_isOverdue).toList();

    final partiallyReceived = outstanding.where((revenue) {
      return revenue.receivedAmount > 0;
    }).toList();

    final received = revenues.where((revenue) {
      return !revenue.hasOutstandingBalance;
    }).toList();

    final totalRecognized = _sum(
      revenues.map((revenue) => revenue.effectiveTotal),
    );

    final totalReceived = _sum(
      revenues.map((revenue) => revenue.receivedAmount),
    );

    final totalOutstanding = _sum(
      outstanding.map((revenue) => revenue.outstandingAmount),
    );

    final visible = _filteredRevenues(revenues);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(gtmRevenuesProvider);
        await ref.read(gtmRevenuesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          _heroCard(
            totalOutstanding: totalOutstanding,
            overdueCount: overdue.length,
          ),
          const SizedBox(height: 16),
          _overviewCards(
            totalRecognized: totalRecognized,
            totalReceived: totalReceived,
            totalOutstanding: totalOutstanding,
            overdueCount: overdue.length,
          ),
          const SizedBox(height: 18),
          _collectionProgress(
            totalRecognized: totalRecognized,
            totalReceived: totalReceived,
          ),
          const SizedBox(height: 22),
          _sectionHeader(
            gs(context, 'Situation des encaissements',
                'Collection status', 'Hali ya makusanyo'),
          ),
          const SizedBox(height: 10),
          _statusOverview(
            outstanding: outstanding.length,
            overdue: overdue.length,
            partial: partiallyReceived.length,
            received: received.length,
          ),
          const SizedBox(height: 22),
          _sectionHeader(
            gs(context, 'Suivi des créances',
                'Receivables tracking', 'Ufuatiliaji wa madeni'),
          ),
          const SizedBox(height: 10),
          _searchField(),
          const SizedBox(height: 10),
          _filterBar(),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            _emptyState()
          else
            ...visible.map(_revenueCard),
          const SizedBox(height: 18),
          _accountingNote(),
        ],
      ),
    );
  }

  Widget _heroCard({
    required double totalOutstanding,
    required int overdueCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(19),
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
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
                size: 25,
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  gs(context, 'SUIVI FINANCIER',
                      'FINANCIAL TRACKING', 'UFUATILIAJI WA FEDHA'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            gs(context, 'Total restant à encaisser',
                'Total outstanding', 'Jumla inayosubiri kulipwa'),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            gtmMoney(totalOutstanding, ''),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFFFC46B), size: 17),
              const SizedBox(width: 7),
              Text(
                '$overdueCount ${gs(context, 'créance(s) en retard',
                    'overdue receivable(s)', 'deni zilizochelewa')}',
                style: const TextStyle(
                  color: Color(0xFFFFD89A),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _overviewCards({
    required double totalRecognized,
    required double totalReceived,
    required double totalOutstanding,
    required int overdueCount,
  }) {
    final items = [
      _OverviewItem(
        gs(context, 'Revenus reconnus', 'Recognized revenue',
            'Mapato yaliyotambuliwa'),
        totalRecognized,
        Icons.trending_up_rounded,
        gtmIris,
      ),
      _OverviewItem(
        gs(context, 'Déjà encaissé', 'Already collected',
            'Yaliyokusanywa'),
        totalReceived,
        Icons.check_circle_outline_rounded,
        gtmMint,
      ),
      _OverviewItem(
        gs(context, 'À recevoir', 'To collect', 'Ya kukusanywa'),
        totalOutstanding,
        Icons.pending_actions_rounded,
        gtmAmber,
      ),
      _OverviewItem(
        gs(context, 'En retard', 'Overdue', 'Yaliyozidi muda'),
        overdueCount.toDouble(),
        Icons.warning_amber_rounded,
        gtmCoral,
        isCount: true,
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
        childAspectRatio: 1.55,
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
              Icon(item.icon, color: item.color, size: 20),
              Text(
                item.isCount
                    ? item.value.toInt().toString()
                    : gtmMoney(item.value, ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                item.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: gtmSoft,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _collectionProgress({
    required double totalRecognized,
    required double totalReceived,
  }) {
    final ratio = totalRecognized <= 0
        ? 0.0
        : (totalReceived / totalRecognized).clamp(0.0, 1.0);

    final percentage = ratio * 100;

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
              Expanded(
                child: Text(
                  gs(context, 'Taux global de recouvrement',
                      'Overall collection rate',
                      'Kiwango cha jumla cha makusanyo'),
                  style: const TextStyle(
                    color: gtmInk,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '${percentage.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: gtmMint,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 9,
              backgroundColor: gtmLine,
              valueColor: const AlwaysStoppedAnimation<Color>(gtmMint),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${gtmMoney(totalReceived, '')} / ${gtmMoney(totalRecognized, '')}',
            style: const TextStyle(
              color: gtmSoft,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusOverview({
    required int outstanding,
    required int overdue,
    required int partial,
    required int received,
  }) {
    final items = [
      _StatusItem(
        gs(context, 'À encaisser', 'Outstanding', 'Inasubiri'),
        outstanding,
        gtmAmber,
      ),
      _StatusItem(
        gs(context, 'En retard', 'Overdue', 'Imechelewa'),
        overdue,
        gtmCoral,
      ),
      _StatusItem(
        gs(context, 'Partiel', 'Partial', 'Sehemu'),
        partial,
        gtmIris,
      ),
      _StatusItem(
        gs(context, 'Soldé', 'Settled', 'Imelipwa'),
        received,
        gtmMint,
      ),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) {
        return Container(
          width: (MediaQuery.sizeOf(context).width - 48) / 2,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gtmLine),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: item.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.label,
                  style: const TextStyle(
                    color: gtmSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${item.count}',
                style: const TextStyle(
                  color: gtmInk,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (value) => setState(() => _search = value.trim()),
      decoration: InputDecoration(
        hintText: gs(
          context,
          'Rechercher client, référence, facture...',
          'Search customer, reference, invoice...',
          'Tafuta mteja, kumbukumbu, ankara...',
        ),
        prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
          borderSide: const BorderSide(color: gtmIris, width: 1.4),
        ),
      ),
    );
  }

  Widget _filterBar() {
    const filters = <String, String>{
      'all': 'Toutes',
      'outstanding': 'À recevoir',
      'overdue': 'En retard',
      'partial': 'Partielles',
      'received': 'Soldées',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.entries.map((entry) {
          final selected = _filter == entry.key;

          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: ChoiceChip(
              label: Text(
                gs(context, entry.value, _englishFilter(entry.key),
                    _swahiliFilter(entry.key)),
              ),
              selected: selected,
              onSelected: (_) => setState(() => _filter = entry.key),
              selectedColor: gtmIris.withValues(alpha: .13),
              backgroundColor: Colors.white,
              side: BorderSide(
                color: selected ? gtmIris : gtmLine,
              ),
              labelStyle: TextStyle(
                color: selected ? gtmIris : gtmInk,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<GtmRevenueModel> _filteredRevenues(
    List<GtmRevenueModel> revenues,
  ) {
    var result = revenues.where((revenue) {
      switch (_filter) {
        case 'outstanding':
          return revenue.hasOutstandingBalance;
        case 'overdue':
          return revenue.hasOutstandingBalance && _isOverdue(revenue);
        case 'partial':
          return revenue.hasOutstandingBalance &&
              revenue.receivedAmount > 0;
        case 'received':
          return !revenue.hasOutstandingBalance;
        default:
          return true;
      }
    }).toList();

    if (_search.isNotEmpty) {
      final query = _search.toLowerCase();

      result = result.where((revenue) {
        return revenue.title.toLowerCase().contains(query) ||
            (revenue.customerName ?? '').toLowerCase().contains(query) ||
            (revenue.reference ?? '').toLowerCase().contains(query) ||
            (revenue.invoiceId ?? '').toLowerCase().contains(query);
      }).toList();
    }

    result.sort((a, b) {
      final aOutstanding = a.hasOutstandingBalance;
      final bOutstanding = b.hasOutstandingBalance;

      if (aOutstanding != bOutstanding) {
        return aOutstanding ? -1 : 1;
      }

      return _dateValue(a.dueDate).compareTo(_dateValue(b.dueDate));
    });

    return result;
  }

  Widget _revenueCard(GtmRevenueModel revenue) {
    final overdue = revenue.hasOutstandingBalance && _isOverdue(revenue);
    final partial =
        revenue.hasOutstandingBalance && revenue.receivedAmount > 0;

    final color = overdue
        ? gtmCoral
        : partial
            ? gtmIris
            : revenue.hasOutstandingBalance
                ? gtmAmber
                : gtmMint;

    final status = overdue
        ? gs(context, 'En retard', 'Overdue', 'Imechelewa')
        : partial
            ? gs(context, 'Paiement partiel',
                'Partially collected', 'Imelipwa sehemu')
            : revenue.hasOutstandingBalance
                ? gs(context, 'À encaisser', 'Outstanding', 'Inasubiri')
                : gs(context, 'Soldé', 'Settled', 'Imelipwa');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      revenue.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: gtmInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      revenue.customerName?.isNotEmpty == true
                          ? revenue.customerName!
                          : gs(context, 'Client non renseigné',
                              'Customer not specified',
                              'Mteja hajatajwa'),
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _statusBadge(status, color),
            ],
          ),
          const SizedBox(height: 14),
          _amountLine(
            gs(context, 'Montant reconnu', 'Recognized amount',
                'Kiasi kilichotambuliwa'),
            gtmMoney(revenue.effectiveTotal, revenue.currency),
          ),
          const SizedBox(height: 7),
          _amountLine(
            gs(context, 'Déjà encaissé', 'Collected', 'Kilichokusanywa'),
            gtmMoney(revenue.receivedAmount, revenue.currency),
            valueColor: gtmMint,
          ),
          const Divider(height: 18, color: gtmLine),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Reste à encaisser',
                          'Outstanding balance', 'Salio linalosubiri'),
                      style: const TextStyle(
                        color: gtmSoft,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      gtmMoney(
                        revenue.outstandingAmount,
                        revenue.currency,
                      ),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    gs(context, 'Échéance', 'Due date', 'Tarehe ya mwisho'),
                    style: const TextStyle(
                      color: gtmSoft,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatDate(revenue.dueDate),
                    style: TextStyle(
                      color: overdue ? gtmCoral : gtmInk,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (revenue.reference?.isNotEmpty == true ||
              revenue.invoiceId?.isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 5,
              children: [
                if (revenue.reference?.isNotEmpty == true)
                  _metadata(
                    Icons.tag_rounded,
                    revenue.reference!,
                  ),
                if (revenue.invoiceId?.isNotEmpty == true)
                  _metadata(
                    Icons.description_outlined,
                    'Invoice: ${revenue.invoiceId}',
                  ),
              ],
            ),
          ],
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: (revenue.collectionPercentage / 100)
                  .clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: gtmLine,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${revenue.collectionPercentage.toStringAsFixed(1)}% ${gs(context, 'encaissé', 'collected', 'imekusanywa')}',
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountLine(
    String label,
    String value, {
    Color valueColor = gtmInk,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: gtmSoft, fontSize: 11),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _metadata(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: gtmSoft),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(color: gtmSoft, fontSize: 10),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: gtmInk,
        fontWeight: FontWeight.w900,
        fontSize: 15,
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.inbox_outlined,
            color: gtmSoft,
            size: 35,
          ),
          const SizedBox(height: 10),
          Text(
            gs(context, 'Aucune créance trouvée',
                'No receivables found', 'Hakuna madeni yaliyopatikana'),
            style: const TextStyle(
              color: gtmInk,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            gs(
              context,
              'Essayez un autre filtre ou une autre recherche.',
              'Try another filter or search term.',
              'Jaribu kichujio au neno lingine la utafutaji.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: gtmSoft, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _accountingNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gtmAmber.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: gtmAmber.withValues(alpha: .25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              color: gtmAmber, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              gs(
                context,
                'Les montants encaissés proviennent des données financières enregistrées. Le paiement d’une facture existante doit être enregistré comme une collecte liée à cette facture, jamais comme un nouveau revenu. La validation et la mise à jour des soldes doivent être réalisées côté serveur.',
                'Collected amounts come from recorded financial data. Payment of an existing invoice must be recorded as a collection linked to that invoice, never as new revenue. Validation and balance updates must happen server-side.',
                'Kiasi kilichokusanywa kinatokana na taarifa za fedha zilizohifadhiwa. Malipo ya ankara iliyopo yanapaswa kurekodiwa kama ukusanyaji unaohusishwa na ankara hiyo, si mapato mapya.',
              ),
              style: const TextStyle(
                color: gtmInk,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isOverdue(GtmRevenueModel revenue) {
    if (revenue.dueDate == null || !revenue.hasOutstandingBalance) {
      return false;
    }

    final due = DateTime(
      revenue.dueDate!.year,
      revenue.dueDate!.month,
      revenue.dueDate!.day,
    );

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return due.isBefore(today);
  }

  double _sum(Iterable<num> values) {
    return values.fold<double>(
      0,
      (total, value) => total + value.toDouble(),
    );
  }

  int _dateValue(DateTime? date) {
    return date?.millisecondsSinceEpoch ?? 0;
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  String _englishFilter(String key) {
    switch (key) {
      case 'outstanding':
        return 'Outstanding';
      case 'overdue':
        return 'Overdue';
      case 'partial':
        return 'Partial';
      case 'received':
        return 'Settled';
      default:
        return 'All';
    }
  }

  String _swahiliFilter(String key) {
    switch (key) {
      case 'outstanding':
        return 'Inasubiri';
      case 'overdue':
        return 'Imechelewa';
      case 'partial':
        return 'Sehemu';
      case 'received':
        return 'Imelipwa';
      default:
        return 'Zote';
    }
  }

  Widget _errorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: gtmCoral,
              size: 38,
            ),
            const SizedBox(height: 12),
            Text(
              gs(context, 'Impossible de charger les créances.',
                  'Unable to load receivables.',
                  'Imeshindikana kupakia madeni.'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: gtmSoft,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => ref.invalidate(gtmRevenuesProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                gs(context, 'Réessayer', 'Retry', 'Jaribu tena'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewItem {
  final String label;
  final double value;
  final IconData icon;
  final Color color;
  final bool isCount;

  const _OverviewItem(
    this.label,
    this.value,
    this.icon,
    this.color, {
    this.isCount = false,
  });
}

class _StatusItem {
  final String label;
  final int count;
  final Color color;

  const _StatusItem(this.label, this.count, this.color);
}
