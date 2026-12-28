// lib/presentation/thix_ia/go_to_market/invoicing/gtm_invoice_page.dart
// SONA S.I — Go to Market · Facturation (homepage connectée)
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gtm_invoice_models.dart';
import 'gtm_invoice_providers.dart';
import 'gtm_invoice_form_page.dart';
import 'gtm_invoice_detail_page.dart';
import 'gtm_invoice_settings_page.dart';
import 'gtm_invoice_tax_settings_page.dart';

class GtmInvoicePage extends ConsumerStatefulWidget {
  const GtmInvoicePage({
    super.key,
    required this.shopId,
    required this.currency,
  });

  final String shopId;
  final String currency;

  @override
  ConsumerState<GtmInvoicePage> createState() => _GtmInvoicePageState();
}

class _GtmInvoicePageState extends ConsumerState<GtmInvoicePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _searchController = TextEditingController();

  String _search = '';
  String _statusFilter = 'all';
  String _sortBy = 'recent';
  int _page = 1;
  static const _pageSize = 30;

  static const _primary = Color(0xFF5140A8);
  static const _ink = Color(0xFF251F35);
  static const _muted = Color(0xFF817B91);
  static const _background = Color(0xFFF8F7FC);
  static const _line = Color(0xFFEDEAF4);
  static const _mint = Color(0xFF16865C);
  static const _amber = Color(0xFFCA8731);
  static const _coral = Color(0xFFB83A46);
  static const _blue = Color(0xFF4776B8);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_statusFilter != 'all') setState(() => _statusFilter = 'all');
    setState(() => _page = 1);
  }

  void _refresh() {
    ref.invalidate(gtmDocumentsProvider(widget.shopId));
    ref.invalidate(gtmInvoicesProvider(widget.shopId));
    ref.invalidate(gtmQuotesProvider(widget.shopId));
    ref.invalidate(gtmReceiptsProvider(widget.shopId));
    ref.invalidate(gtmInvoiceStatsProvider(widget.shopId));
    ref.invalidate(gtmOverdueInvoicesProvider(widget.shopId));
  }

  GtmDocumentType get _activeType => switch (_tabs.index) {
        0 => GtmDocumentType.invoice,
        1 => GtmDocumentType.quote,
        _ => GtmDocumentType.receipt,
      };

  String get _activeTypeLabel => switch (_tabs.index) {
        0 => 'Nouvelle facture',
        1 => 'Nouveau devis',
        _ => 'Nouveau reçu',
      };

  Future<void> _create() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => GtmInvoiceFormPage(
          shopId: widget.shopId,
          currency: widget.currency,
          documentType: _activeType,
        ),
      ),
    );
    if (result == true && mounted) _refresh();
  }

  void _open(GtmInvoice invoice) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => GtmInvoiceDetailPage(
              invoiceId: invoice.id,
              shopId: widget.shopId,
              currency: widget.currency,
            ),
          ),
        )
        .then((_) {
      if (mounted) _refresh();
    });
  }

  // ═════════════════════════════════════════════════════════════
  // ✅ ACCÈS PARAMÈTRES DEPUIS LA HOMEPAGE
  // ═════════════════════════════════════════════════════════════
  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GtmInvoiceSettingsPage(shopId: widget.shopId),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openTaxSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GtmInvoiceTaxSettingsPage(shopId: widget.shopId),
      ),
    );
    if (mounted) _refresh();
  }

  // ═════════════════════════════════════════════════════════════
  // ✅ RELANCES CLIENTS
  // ═════════════════════════════════════════════════════════════
  String _relanceText(GtmInvoice inv) {
    final b = StringBuffer();
    b.writeln('Bonjour ${inv.customerName.isEmpty ? '' : inv.customerName},');
    b.writeln();
    b.writeln(
        'Sauf erreur de notre part, la facture ${inv.number} d\'un montant de ${inv.total.toStringAsFixed(2)} ${inv.currency} reste impayée à ce jour.');
    if (inv.dueDate != null) {
      b.writeln(
          'Échéance : ${inv.dueDate!.day.toString().padLeft(2, '0')}/${inv.dueDate!.month.toString().padLeft(2, '0')}/${inv.dueDate!.year}.');
    }
    b.writeln(
        'Solde restant : ${inv.balanceDue.toStringAsFixed(2)} ${inv.currency}.');
    b.writeln();
    b.writeln('Merci de régulariser la situation ou de nous contacter.');
    return b.toString();
  }

  Future<void> _relanceWhatsApp(GtmInvoice inv) async {
    if (inv.customerPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Téléphone client manquant'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final phone = inv.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(_relanceText(inv))}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _openRelances(List<GtmInvoice> overdue) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: _line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Text('Relances · ${overdue.length} facture${overdue.length > 1 ? 's' : ''} en retard',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: _ink)),
            const SizedBox(height: 4),
            Text(
              'Montant total à recouvrer : ${_money(overdue.fold<double>(0, (s, i) => s + i.balanceDue))}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _statusFilter = 'overdue';
                    _page = 1;
                  });
                },
                icon: const Icon(Icons.filter_alt_outlined, size: 16),
                label: const Text('Filtrer la liste sur « En retard »'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primary,
                  side: const BorderSide(color: _primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final inv in overdue)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _coral.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(inv.number,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: _ink,
                                  fontSize: 13.5)),
                        ),
                        Text(_money(inv.balanceDue),
                            style: const TextStyle(
                                color: _coral,
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      inv.customerName.isEmpty
                          ? 'Client non renseigné'
                          : inv.customerName,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _relanceWhatsApp(inv),
                            style: FilledButton.styleFrom(
                              backgroundColor: _mint,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(40),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.chat_outlined, size: 16),
                            label: const Text('Relancer',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _open(inv);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primary,
                              side: const BorderSide(color: _primary),
                              minimumSize: const Size.fromHeight(40),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                            label: const Text('Ouvrir',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _money(num value) {
    final n = value.toDouble();
    final parts = n.toStringAsFixed(2).split('.');
    final integer = parts[0];
    final decimal = parts[1];
    final withSep = integer.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
    return '$withSep,$decimal ${widget.currency}';
  }

  // ═════════════════════════════════════════════════════════════
  // QUICK ACTIONS
  // ═════════════════════════════════════════════════════════════
  Future<void> _markSent(GtmInvoice inv) async {
    try {
      await ref.read(gtmInvoiceActionsProvider.notifier).markSent(
            invoiceId: inv.id,
            shopId: widget.shopId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${inv.number} marquée envoyée'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: _mint,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur : $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: _coral,
          ),
        );
      }
    }
  }

  Future<void> _share(GtmInvoice inv) async {
    final text = _shareText(inv);
    await Share.share(text, subject: '${inv.number} — ${widget.currency}');
  }

  String _shareText(GtmInvoice inv) {
    final b = StringBuffer();
    b.writeln('${inv.number}');
    if (inv.customerName.isNotEmpty) b.writeln('Client : ${inv.customerName}');
    b.writeln('');
    for (final it in inv.items) {
      b.writeln(
          '• ${it.quantity.toStringAsFixed(0)} × ${it.description} = ${it.total.toStringAsFixed(2)} ${inv.currency}');
    }
    b.writeln('');
    b.writeln('TOTAL : ${inv.total.toStringAsFixed(2)} ${inv.currency}');
    if (inv.amountPaid > 0) {
      b.writeln('Payé : ${inv.amountPaid.toStringAsFixed(2)} ${inv.currency}');
      b.writeln('Solde : ${inv.balanceDue.toStringAsFixed(2)} ${inv.currency}');
    }
    return b.toString();
  }

  Future<void> _whatsApp(GtmInvoice inv) async {
    if (inv.customerPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Téléphone client manquant'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final phone = inv.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final msg = _shareText(inv);
    final uri =
        Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _exportCsv(List<GtmInvoice> list) async {
    if (list.isEmpty) return;
    final b = StringBuffer();
    // ✅ BOM UTF-8 : accents corrects dans Excel.
    b.write('\uFEFF');
    b.writeln('Numéro,Type,Statut,Client,Téléphone,Émission,Échéance,Devise,Sous-total,Remise,Taxes,Total,Payé,Solde');
    for (final i in list) {
      b.writeln([
        _csv(i.number),
        _csv(i.type.name),
        _csv(i.status.name),
        _csv(i.customerName),
        _csv(i.customerPhone),
        _csv(i.issueDate?.toIso8601String().substring(0, 10) ?? ''),
        _csv(i.dueDate?.toIso8601String().substring(0, 10) ?? ''),
        _csv(i.currency),
        i.subtotal.toStringAsFixed(2),
        i.discountAmount.toStringAsFixed(2),
        i.taxAmount.toStringAsFixed(2),
        i.total.toStringAsFixed(2),
        i.amountPaid.toStringAsFixed(2),
        i.balanceDue.toStringAsFixed(2),
      ].join(','));
    }

    final bytes = utf8.encode(b.toString());
    final name =
        'factures_${DateTime.now().millisecondsSinceEpoch}.csv';
    await Share.shareXFiles(
      [XFile.fromData(bytes, mimeType: 'text/csv', name: name)],
      subject: 'Export facturation',
    );
  }

  String _csv(String v) {
    final s = v.replaceAll('"', '""');
    return '"$s"';
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final documents = ref.watch(gtmDocumentsProvider(widget.shopId));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        title: const Text(
          'Facturation',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          // ✅ Paramètres accessibles directement depuis la facturation.
          PopupMenuButton<String>(
            tooltip: 'Paramètres de facturation',
            icon: const Icon(Icons.settings_outlined, size: 20),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            onSelected: (v) {
              if (v == 'documents') _openSettings();
              if (v == 'tax') _openTaxSettings();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'documents',
                child: Row(
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 18, color: _primary),
                    SizedBox(width: 8),
                    Text('Paramètres des documents'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'tax',
                child: Row(
                  children: [
                    Icon(Icons.account_balance_outlined, size: 18, color: _primary),
                    SizedBox(width: 8),
                    Text('Configuration fiscale'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: _primary,
          unselectedLabelColor: _muted,
          indicatorColor: _primary,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Factures'),
            Tab(text: 'Devis'),
            Tab(text: 'Reçus'),
          ],
        ),
      ),
      body: documents.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorView(error),
        data: (all) {
          final invoices =
              all.where((e) => e.type == GtmDocumentType.invoice).toList();
          final quotes =
              all.where((e) => e.type == GtmDocumentType.quote).toList();
          final receipts =
              all.where((e) => e.type == GtmDocumentType.receipt).toList();

          final currentList = switch (_tabs.index) {
            0 => invoices,
            1 => quotes,
            _ => receipts,
          };

          final paid = invoices.fold<double>(0, (s, i) => s + i.amountPaid);
          final outstanding =
              invoices.fold<double>(0, (s, i) => s + i.balanceDue);
          final overdueList = invoices.where((i) => i.isOverdue).toList();
          final overdueAmount =
              overdueList.fold<double>(0, (s, i) => s + i.balanceDue);

          return Column(
            children: [
              if (overdueList.isNotEmpty)
                _overdueBanner(overdueList, overdueAmount),

              _summary(paid, outstanding, overdueAmount, invoices.length,
                  invoices),

              _statusChips(currentList),

              _searchAndSort(currentList),

              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _list(invoices, 'Facture',
                        'Créez votre première facture.'),
                    _list(quotes, 'Devis',
                        'Créez votre premier devis pour un prospect.'),
                    _list(receipts, 'Reçu',
                        'Créez un reçu pour un paiement.'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(_activeTypeLabel),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // BANNIÈRE OVERDUE · cliquable → relances
  // ═════════════════════════════════════════════════════════════
  Widget _overdueBanner(List<GtmInvoice> overdue, double amount) {
    return InkWell(
      onTap: () => _openRelances(overdue),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: _coral.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _coral.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: _coral, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${overdue.length} facture${overdue.length > 1 ? 's' : ''} en retard',
                    style: const TextStyle(
                      color: _coral,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    '${_money(amount)} à recouvrer · toucher pour relancer',
                    style: TextStyle(
                      color: _coral.withValues(alpha: 0.85),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _coral, size: 20),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // RÉSUMÉ FINANCIER
  // ═════════════════════════════════════════════════════════════
  Widget _summary(
      double paid, double outstanding, double overdue, int count, List<GtmInvoice> invoices) {
    final avg = count > 0
        ? invoices.fold<double>(0, (s, i) => s + i.total) / count
        : 0.0;

    final now = DateTime.now();
    final series = List.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: 6 - i));
      final next = day.add(const Duration(days: 1));
      double total = 0;
      for (final inv in invoices) {
        final d = inv.issueDate;
        if (d != null && !d.isBefore(day) && d.isBefore(next)) {
          total += inv.total;
        }
      }
      return total;
    });
    final maxV = series.isEmpty ? 0.0 : series.reduce(math.max);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'SITUATION FINANCIÈRE',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              if (maxV > 0)
                SizedBox(
                  width: 80,
                  height: 26,
                  child: CustomPaint(
                    painter: _SparkPainter(series, _primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _metric(
                  'Encaissé',
                  _money(paid),
                  Icons.account_balance_wallet_outlined,
                  _mint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metric(
                  'À recevoir',
                  _money(outstanding),
                  Icons.pending_actions_rounded,
                  _amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _miniStat('Panier moyen', _money(avg), Icons.trending_up_rounded),
              ),
              Expanded(
                child: _miniStat(
                  'En retard',
                  _money(overdue),
                  Icons.schedule_rounded,
                  color: overdue > 0 ? _coral : _muted,
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(Icons.description_outlined, color: _muted, size: 17),
              const SizedBox(width: 8),
              Text(
                '$count facture${count > 1 ? 's' : ''}',
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value, IconData icon, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(color: _muted, fontSize: 11.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniStat(String label, String value, IconData icon, {Color? color}) {
    final c = color ?? _muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: c == _muted ? _ink : c,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // FILTRES STATUT
  // ═════════════════════════════════════════════════════════════
  Widget _statusChips(List<GtmInvoice> source) {
    final counts = <String, int>{
      'all': source.length,
      'draft': source.where((i) => i.status == GtmInvoiceStatus.draft).length,
      'sent': source.where((i) => i.status == GtmInvoiceStatus.sent && !i.isOverdue).length,
      'partial': source.where((i) => i.status == GtmInvoiceStatus.partial).length,
      'paid': source.where((i) => i.status == GtmInvoiceStatus.paid).length,
      'overdue': source.where((i) => i.isOverdue).length,
    };

    final chips = [
      ('all', 'Tous', counts['all']!),
      ('draft', 'Brouillon', counts['draft']!),
      ('sent', 'Envoyée', counts['sent']!),
      ('partial', 'Partielle', counts['partial']!),
      ('paid', 'Payée', counts['paid']!),
      ('overdue', 'En retard', counts['overdue']!),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          for (final c in chips)
            if (c.$3 > 0 || c.$1 == 'all')
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(c.$2, style: const TextStyle(fontSize: 11.5)),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: (_statusFilter == c.$1
                                  ? Colors.white
                                  : _muted.withValues(alpha: 0.15)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${c.$3}',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: _statusFilter == c.$1 ? _primary : _muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  selected: _statusFilter == c.$1,
                  onSelected: (_) => setState(() {
                    _statusFilter = c.$1;
                    _page = 1;
                  }),
                  backgroundColor: Colors.white,
                  selectedColor: _primary.withValues(alpha: 0.14),
                  side: BorderSide(
                      color: _statusFilter == c.$1 ? _primary : _line),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: _statusFilter == c.$1 ? _primary : _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // RECHERCHE + TRI
  // ═════════════════════════════════════════════════════════════
  Widget _searchAndSort(List<GtmInvoice> source) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _search = value.trim().toLowerCase();
                  _page = 1;
                });
              },
              decoration: InputDecoration(
                hintText: 'Rechercher (numéro, client, montant)...',
                hintStyle: const TextStyle(fontSize: 12.5),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _search = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'Trier',
            initialValue: _sortBy,
            onSelected: (v) => setState(() {
              _sortBy = v;
              _page = 1;
            }),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'recent', child: Text('Plus récent')),
              PopupMenuItem(value: 'old', child: Text('Plus ancien')),
              PopupMenuItem(value: 'amount_desc', child: Text('Montant ↓')),
              PopupMenuItem(value: 'amount_asc', child: Text('Montant ↑')),
              PopupMenuItem(value: 'due_asc', child: Text('Échéance proche')),
            ],
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _line),
              ),
              child: const Icon(Icons.sort_rounded, size: 20, color: _ink),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Exporter CSV',
            onPressed: () => _exportCsv(_filtered(source)),
            icon: const Icon(Icons.download_rounded, size: 20, color: _ink),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // FILTRAGE / TRI
  // ═════════════════════════════════════════════════════════════
  List<GtmInvoice> _filtered(List<GtmInvoice> source) {
    var list = source.where((inv) {
      if (_statusFilter == 'overdue') {
        if (!inv.isOverdue) return false;
      } else if (_statusFilter == 'sent') {
        if (inv.status != GtmInvoiceStatus.sent || inv.isOverdue) return false;
      } else if (_statusFilter != 'all') {
        if (inv.status.name != _statusFilter) return false;
      }

      if (_search.isEmpty) return true;
      final q = _search;
      if (inv.number.toLowerCase().contains(q)) return true;
      if (inv.customerName.toLowerCase().contains(q)) return true;
      if (inv.customerPhone.contains(q)) return true;
      if (inv.total.toStringAsFixed(2).contains(q)) return true;
      if (inv.total.toStringAsFixed(0).contains(q)) return true;
      return false;
    }).toList();

    switch (_sortBy) {
      case 'old':
        list.sort((a, b) =>
            (a.createdAt ?? DateTime(2000)).compareTo(b.createdAt ?? DateTime(2000)));
        break;
      case 'amount_desc':
        list.sort((a, b) => b.total.compareTo(a.total));
        break;
      case 'amount_asc':
        list.sort((a, b) => a.total.compareTo(b.total));
        break;
      case 'due_asc':
        list.sort((a, b) {
          final da = a.dueDate ?? DateTime(2100);
          final db = b.dueDate ?? DateTime(2100);
          return da.compareTo(db);
        });
        break;
      default:
        list.sort((a, b) =>
            (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    }

    return list;
  }

  // ═════════════════════════════════════════════════════════════
  // LISTE
  // ═════════════════════════════════════════════════════════════
  Widget _list(List<GtmInvoice> source, String singular, String emptyHint) {
    final filtered = _filtered(source);

    if (filtered.isEmpty) {
      return _emptyState(singular, emptyHint, source.isEmpty);
    }

    final total = filtered.length;
    final shown = filtered.take(_page * _pageSize).toList();
    final hasMore = shown.length < total;

    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: shown.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == shown.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _page++),
                  icon: const Icon(Icons.expand_more_rounded, size: 18),
                  label: Text('Charger plus (${total - shown.length})'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary),
                  ),
                ),
              ),
            );
          }
          return _documentCard(shown[index]);
        },
      ),
    );
  }

  Widget _emptyState(String singular, String hint, bool noData) {
    // ✅ Articles/espaces corrigés (« Aucune facture », « Créer un devis »…).
    final article = singular == 'Facture' ? 'Aucune' : 'Aucun';
    final createArticle = singular == 'Facture' ? 'une' : 'un';
    final lower = singular.toLowerCase();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(28),
      children: [
        const SizedBox(height: 60),
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: _primary,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          noData ? '$article $lower' : 'Aucun résultat',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          noData ? hint : 'Essayez de modifier les filtres.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
        if (noData) ...[
          const SizedBox(height: 22),
          Center(
            child: FilledButton.icon(
              onPressed: _create,
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 12),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Créer $createArticle $lower'),
            ),
          ),
        ],
      ],
    );
  }

  // ═════════════════════════════════════════════════════════════
  // CARD DOCUMENT
  // ═════════════════════════════════════════════════════════════
  Widget _documentCard(GtmInvoice inv) {
    final status = _status(inv);
    final initials = inv.customerName.isEmpty
        ? '?'
        : inv.customerName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e.isEmpty ? '' : e[0].toUpperCase())
            .join();

    final dueInfo = _dueInfo(inv);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () => _open(inv),
        onLongPress: () => _showQuickActions(inv),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: inv.isOverdue ? _coral.withValues(alpha: 0.35) : _line,
              width: inv.isOverdue ? 1.3 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: const TextStyle(
                        color: _primary,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          inv.number.isEmpty ? 'Sans numéro' : inv.number,
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          inv.customerName.isEmpty
                              ? 'Client non renseigné'
                              : inv.customerName,
                          style: const TextStyle(
                            color: _muted,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Actions',
                    icon: const Icon(Icons.more_vert_rounded,
                        size: 18, color: _muted),
                    onSelected: (v) => _onQuickAction(v, inv),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    itemBuilder: (_) => [
                      if (inv.status == GtmInvoiceStatus.draft)
                        PopupMenuItem(
                          value: 'sent',
                          child: Row(
                            children: const [
                              Icon(Icons.send_rounded,
                                  size: 16, color: _blue),
                              SizedBox(width: 8),
                              Text('Marquer envoyée'),
                            ],
                          ),
                        ),
                      if (!inv.isFullyPaid &&
                          inv.status != GtmInvoiceStatus.cancelled &&
                          inv.type == GtmDocumentType.invoice)
                        PopupMenuItem(
                          value: 'payment',
                          child: Row(
                            children: const [
                              Icon(Icons.payments_outlined,
                                  size: 16, color: _mint),
                              SizedBox(width: 8),
                              Text('Ajouter un paiement'),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'share',
                        child: Row(
                          children: const [
                            Icon(Icons.share_outlined,
                                size: 16, color: _ink),
                            SizedBox(width: 8),
                            Text('Partager'),
                          ],
                        ),
                      ),
                      if (inv.customerPhone.isNotEmpty)
                        PopupMenuItem(
                          value: 'whatsapp',
                          child: Row(
                            children: const [
                              Icon(Icons.chat_outlined,
                                  size: 16, color: _mint),
                              SizedBox(width: 8),
                              Text('Envoyer par WhatsApp'),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  if (inv.issueDate != null) ...[
                    const Icon(Icons.event_rounded,
                        size: 12, color: _muted),
                    const SizedBox(width: 4),
                    Text(
                      inv.issueDate!.toIso8601String().substring(0, 10),
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                  const Spacer(),
                  _statusBadge(status.$1, status.$2),
                ],
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total',
                            style:
                                TextStyle(fontSize: 10.5, color: _muted),
                          ),
                          Text(
                            _money(inv.total),
                            style: const TextStyle(
                              color: _primary,
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inv.amountPaid > 0) ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Payé',
                            style:
                                TextStyle(fontSize: 10.5, color: _muted),
                          ),
                          Text(
                            _money(inv.amountPaid),
                            style: const TextStyle(
                              color: _mint,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      if (inv.balanceDue > 0) ...[
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Reste',
                              style:
                                  TextStyle(fontSize: 10.5, color: _muted),
                            ),
                            Text(
                              _money(inv.balanceDue),
                              style: TextStyle(
                                color: inv.isOverdue ? _coral : _amber,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              if (dueInfo != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(dueInfo.$1, size: 14, color: dueInfo.$2),
                    const SizedBox(width: 5),
                    Text(
                      dueInfo.$3,
                      style: TextStyle(
                        color: dueInfo.$2,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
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

  (IconData, Color, String)? _dueInfo(GtmInvoice inv) {
    if (inv.dueDate == null) return null;
    if (inv.isFullyPaid || inv.status == GtmInvoiceStatus.cancelled) {
      return null;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(
        inv.dueDate!.year, inv.dueDate!.month, inv.dueDate!.day);
    final diff = due.difference(today).inDays;

    if (diff < 0) {
      final d = -diff;
      return (
        Icons.warning_amber_rounded,
        _coral,
        'En retard de $d jour${d > 1 ? 's' : ''}',
      );
    }
    if (diff == 0) {
      return (Icons.schedule_rounded, _amber, "Échéance aujourd'hui");
    }
    if (diff <= 7) {
      return (
        Icons.schedule_rounded,
        _amber,
        'Échéance dans $diff jour${diff > 1 ? 's' : ''}',
      );
    }
    return (
      Icons.event_available_rounded,
      _muted,
      'Échéance dans $diff jours',
    );
  }

  void _showQuickActions(GtmInvoice inv) {
    _open(inv);
  }

  Future<void> _onQuickAction(String action, GtmInvoice inv) async {
    switch (action) {
      case 'sent':
        await _markSent(inv);
        break;
      case 'payment':
        _open(inv);
        break;
      case 'share':
        await _share(inv);
        break;
      case 'whatsapp':
        await _whatsApp(inv);
        break;
    }
  }

  // ═════════════════════════════════════════════════════════════
  // STATUS / BADGES
  // ═════════════════════════════════════════════════════════════
  (String, Color) _status(GtmInvoice inv) {
    if (inv.isOverdue) return ('En retard', _coral);
    return switch (inv.status) {
      GtmInvoiceStatus.draft => ('Brouillon', _muted),
      GtmInvoiceStatus.sent => ('Envoyée', _blue),
      GtmInvoiceStatus.partial => ('Partielle', _amber),
      GtmInvoiceStatus.paid => ('Payée', _mint),
      GtmInvoiceStatus.overdue => ('En retard', _coral),
      GtmInvoiceStatus.cancelled => ('Annulée', _muted),
    };
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // ERREUR
  // ═════════════════════════════════════════════════════════════
  Widget _errorView(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded,
                size: 42, color: Colors.redAccent),
            const SizedBox(height: 12),
            const Text(
              'Impossible de charger les documents',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            FilledButton(
              onPressed: _refresh,
              style: FilledButton.styleFrom(backgroundColor: _primary),
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SPARKLINE PAINTER
// ═══════════════════════════════════════════════════════════════
class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final range = (maxV - minV).abs();
    final stepX =
        values.length > 1 ? size.width / (values.length - 1) : size.width;

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.25),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final fillPath = Path();

    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final y = range == 0
          ? size.height / 2
          : size.height - ((values[i] - minV) / range) * (size.height - 4) - 2;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo((values.length - 1) * stepX, size.height);
    fillPath.close();

    canvas.drawPath(fillPath, fill);
    canvas.drawPath(path, line);

    final lastX = (values.length - 1) * stepX;
    final lastY = range == 0
        ? size.height / 2
        : size.height -
            ((values.last - minV) / range) * (size.height - 4) -
            2;
    canvas.drawCircle(
      Offset(lastX, lastY),
      3,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
