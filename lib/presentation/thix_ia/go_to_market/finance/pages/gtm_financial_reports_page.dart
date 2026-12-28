// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_financial_reports_page.dart
//
// SONA S.I — Go to Market · Finance / Reports
// Centre de rapports financiers : génération, consultation, téléchargement, archivage.
// Les calculs sont produits côté serveur ; cette page orchestre l'affichage et le workflow.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../gtm_core.dart';
import '../models/gtm_financial_report_model.dart';
import '../providers/gtm_financial_report_providers.dart';

class GtmFinancialReportsPage extends ConsumerStatefulWidget {
  const GtmFinancialReportsPage({super.key});

  @override
  ConsumerState<GtmFinancialReportsPage> createState() =>
      _GtmFinancialReportsPageState();
}

class _GtmFinancialReportsPageState extends ConsumerState<GtmFinancialReportsPage>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  late final TabController _tabController;

  String _statusFilter = 'all';
  DateTime? _startDate;
  DateTime? _endDate;
  bool _viewModeGrid = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        _onTabChanged(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    final type = switch (index) {
      0 => 'all',
      1 => 'income_statement',
      2 => 'cashflow',
      3 => 'budget_vs_actual',
      4 => 'expense_summary',
      _ => 'all',
    };
    setState(() => _typeFilter = type);
  }

  String _typeFilter = 'all';

  Future<void> _refresh() async {
    ref.invalidate(gtmFinancialReportsProvider);
    ref.invalidate(gtmFinancialReportCountsProvider);
    ref.invalidate(gtmGeneratedFinancialReportsProvider);
    await Future.delayed(const Duration(milliseconds: 200));
  }

  // ===========================================================================
  // WORKFLOW ACTIONS
  // ===========================================================================

  Future<void> _generateReport(GtmFinancialReportModel report) async {
    if (!report.canGenerate) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Générer ce rapport ?', 'Generate this report?', 'Tengeneza ripoti hii?'),
      content: gs(
        context,
        'Le rapport sera calculé à partir des données actuelles et marqué comme généré.',
        'The report will be computed from current data and marked as generated.',
        'Ripoti itakokotolewa kutoka kwa data ya sasa na kuwekwa kama imetengenezwa.',
      ),
      confirmLabel: gs(context, 'Générer', 'Generate', 'Tengeneza'),
      confirmColor: gtmIris,
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinancialReportActionsProvider).generate(
            reportId: report.id!,
            shopId: report.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Rapport généré', 'Report generated', 'Ripoti imetengenezwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _archiveReport(GtmFinancialReportModel report) async {
    if (!report.canArchive) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Archiver ce rapport ?', 'Archive this report?', 'Hifadhi ripoti hii?'),
      content: gs(
        context,
        'Le rapport sera archivé et masqué des listes actives. Il pourra être restauré.',
        'The report will be archived and hidden from active lists. It can be restored.',
        'Ripoti itahifadhiwa na kufichwa kwenye orodha zinazotumika. Inaweza kurejeshwa.',
      ),
      confirmLabel: gs(context, 'Archiver', 'Archive', 'Hifadhi'),
      confirmColor: gtmSoft,
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinancialReportActionsProvider).archive(
            reportId: report.id!,
            shopId: report.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Rapport archivé', 'Report archived', 'Ripoti imehifadhiwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _restoreReport(GtmFinancialReportModel report) async {
    if (!report.canRestore) return;

    try {
      await ref.read(gtmFinancialReportActionsProvider).restore(
            reportId: report.id!,
            shopId: report.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Rapport restauré', 'Report restored', 'Ripoti imerejeshwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _deleteDraft(GtmFinancialReportModel report) async {
    if (!report.canDelete) return;

    final confirmed = await _confirmAction(
      title: gs(context, 'Supprimer ce brouillon ?', 'Delete this draft?', 'Futa rasimu hii?'),
      content: gs(
        context,
        'Cette opération est définitive.',
        'This operation is permanent.',
        'Operesheni hii ni ya kudumu.',
      ),
      confirmLabel: gs(context, 'Supprimer', 'Delete', 'Futa'),
      confirmColor: gtmCoral,
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(gtmFinancialReportActionsProvider).deleteDraft(
            reportId: report.id!,
            shopId: report.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Brouillon supprimé', 'Draft deleted', 'Rasimu imefutwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _downloadReport(GtmFinancialReportModel report) async {
    if (!report.canDownload || report.fileUrl == null) return;

    try {
      final uri = Uri.parse(report.fileUrl!);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showError(gs(
          context,
          'Impossible d\'ouvrir le fichier',
          'Cannot open file',
          'Haiwezi kufungua faili',
        ));
      }
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  Future<void> _shareReport(GtmFinancialReportModel report) async {
    if (report.fileUrl == null) return;

    final text = '${report.title}\n${report.periodLabel}\n${report.fileUrl}';
    await Share.share(
      text,
      subject: report.title,
    );
  }

  Future<void> _duplicateReport(GtmFinancialReportModel report) async {
    try {
      await ref.read(gtmFinancialReportActionsProvider).duplicate(
            reportId: report.id!,
            shopId: report.shopId,
          );
      if (!mounted) return;
      _showSuccess(gs(context, 'Rapport dupliqué', 'Report duplicated', 'Ripoti imeigwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  // ===========================================================================
  // DIALOGS
  // ===========================================================================

  Future<bool?> _confirmAction({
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

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF5140A8)),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  void _clearDateRange() {
    setState(() {
      _startDate = null;
      _endDate = null;
    });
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
    final reportsAsync = ref.watch(gtmFinancialReportsProvider);
    final countsAsync = ref.watch(gtmFinancialReportCountsProvider);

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
              gs(context, 'Rapports financiers', 'Financial reports', 'Ripoti za fedha'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: gtmInk),
            ),
            Text(
              gs(
                context,
                'Centre de rapports et analyses',
                'Reports and analysis centre',
                'Kituo cha ripoti na uchambuzi',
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
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: gtmIris,
          unselectedLabelColor: gtmSoft,
          indicatorColor: gtmIris,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          tabs: [
            Tab(text: gs(context, 'Tous', 'All', 'Zote')),
            Tab(text: gs(context, 'Résultats', 'P&L', 'Faida')),
            Tab(text: gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko')),
            Tab(text: gs(context, 'Budgets', 'Budgets', 'Bajeti')),
            Tab(text: gs(context, 'Dépenses', 'Expenses', 'Matumizi')),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateForm(),
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          gs(context, 'Nouveau rapport', 'New report', 'Ripoti mpya'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        color: gtmIris,
        onRefresh: _refresh,
        child: reportsAsync.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 180),
              Center(child: CircularProgressIndicator(color: gtmIris)),
            ],
          ),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 100),
              _ErrorView(message: error.toString(), onRetry: _refresh),
            ],
          ),
          data: (reports) {
            return countsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const SizedBox.shrink(),
              data: (counts) {
                final filtered = _applyFilters(reports);

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _OverviewCard(counts: counts ?? {}),
                    const SizedBox(height: 16),
                    _SearchAndFilters(
                      searchController: _searchController,
                      onSearchChanged: (_) => setState(() {}),
                      statusFilter: _statusFilter,
                      onStatusChanged: (v) => setState(() => _statusFilter = v),
                      startDate: _startDate,
                      endDate: _endDate,
                      onPickDate: _pickDateRange,
                      onClearDate: _clearDateRange,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            gs(
                              context,
                              '${filtered.length} rapport(s)',
                              '${filtered.length} report(s)',
                              'Ripoti ${filtered.length}',
                            ),
                            style: const TextStyle(
                              color: gtmSoft,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      _EmptyState(
                        hasFilter: reports.isNotEmpty,
                        onCreate: _openCreateForm,
                        onClear: () {
                          _searchController.clear();
                          setState(() {
                            _statusFilter = 'all';
                            _typeFilter = 'all';
                            _startDate = null;
                            _endDate = null;
                          });
                        },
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
                            childAspectRatio: 1.1,
                            children: [
                              for (final report in filtered)
                                _ReportCard(
                                  report: report,
                                  onTap: () => _showReportDetails(report),
                                  onLongPress: () => _showActionsSheet(report),
                                ),
                            ],
                          );
                        },
                      )
                    else
                      ...filtered.map(
                        (report) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _ReportCard(
                            report: report,
                            onTap: () => _showReportDetails(report),
                            onLongPress: () => _showActionsSheet(report),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<GtmFinancialReportModel> _applyFilters(List<GtmFinancialReportModel> reports) {
    final query = _searchController.text.trim().toLowerCase();
    return reports.where((r) {
      if (_statusFilter != 'all' && r.status != _statusFilter) return false;
      if (_typeFilter != 'all' && r.reportType != _typeFilter) return false;
      if (_startDate != null && r.periodStart.isBefore(_startDate!)) return false;
      if (_endDate != null && r.periodEnd.isAfter(_endDate!.add(const Duration(days: 1)))) return false;
      if (query.isNotEmpty) {
        final haystack = [
          r.title,
          r.description ?? '',
          r.reportType,
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt?.compareTo(a.createdAt ?? DateTime(2000)) ?? 0);
  }

  Future<void> _openCreateForm() async {
    final shop = await ref.read(gtmShopProvider.future);
    if (shop == null) {
      _showError(gs(context, 'Boutique introuvable', 'Shop not found', 'Duka halikupatikana'));
      return;
    }

    if (!mounted) return;
    final result = await showModalBottomSheet<GtmFinancialReportModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReportFormSheet(
        shopId: shop['id'] as String,
        shopCurrency: shop['currency']?.toString() ?? 'USD',
      ),
    );

    if (result == null || !mounted) return;

    try {
      await ref.read(gtmFinancialReportActionsProvider).create(result);
      if (!mounted) return;
      _showSuccess(gs(context, 'Rapport créé', 'Report created', 'Ripoti imetengenezwa'));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    }
  }

  void _showReportDetails(GtmFinancialReportModel report) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ReportDetailsSheet(report: report),
    );
  }

  void _showActionsSheet(GtmFinancialReportModel report) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: gtmLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: gtmInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.typeLabel(context),
                    style: const TextStyle(
                      fontSize: 12,
                      color: gtmSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (report.canGenerate)
              _ActionTile(
                icon: Icons.play_circle_outline,
                label: gs(context, 'Générer', 'Generate', 'Tengeneza'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  _generateReport(report);
                },
              ),
            if (report.canDownload && report.fileUrl != null)
              _ActionTile(
                icon: Icons.download_outlined,
                label: gs(context, 'Télécharger', 'Download', 'Pakua'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _downloadReport(report);
                },
              ),
            if (report.fileUrl != null)
              _ActionTile(
                icon: Icons.share_outlined,
                label: gs(context, 'Partager', 'Share', 'Shiriki'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  _shareReport(report);
                },
              ),
            if (report.canDuplicate)
              _ActionTile(
                icon: Icons.copy_outlined,
                label: gs(context, 'Dupliquer', 'Duplicate', 'Iga'),
                color: gtmIris,
                onTap: () {
                  Navigator.pop(ctx);
                  _duplicateReport(report);
                },
              ),
            if (report.canArchive)
              _ActionTile(
                icon: Icons.archive_outlined,
                label: gs(context, 'Archiver', 'Archive', 'Hifadhi'),
                color: gtmSoft,
                onTap: () {
                  Navigator.pop(ctx);
                  _archiveReport(report);
                },
              ),
            if (report.canRestore)
              _ActionTile(
                icon: Icons.unarchive_outlined,
                label: gs(context, 'Restaurer', 'Restore', 'Rejesha'),
                color: gtmMint,
                onTap: () {
                  Navigator.pop(ctx);
                  _restoreReport(report);
                },
              ),
            if (report.canDelete)
              _ActionTile(
                icon: Icons.delete_outline_rounded,
                label: gs(context, 'Supprimer', 'Delete', 'Futa'),
                color: gtmCoral,
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteDraft(report);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// OVERVIEW CARD
// =============================================================================

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.counts});
  final Map<String, dynamic> counts;

  @override
  Widget build(BuildContext context) {
    final total = (counts['total'] as num?)?.toInt() ?? 0;
    final generated = (counts['generated'] as num?)?.toInt() ?? 0;
    final drafts = (counts['draft'] as num?)?.toInt() ?? 0;
    final archived = (counts['archived'] as num?)?.toInt() ?? 0;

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
          BoxShadow(
            color: gtmIris.withOpacity(0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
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
                child: const Icon(Icons.description_outlined, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'Total des rapports', 'Total reports', 'Jumla ya ripoti'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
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
                label: gs(context, 'Générés', 'Generated', 'Zimetengenezwa'),
                value: '$generated',
                icon: Icons.check_circle_outline,
                color: gtmMint,
              ),
              const SizedBox(width: 10),
              _OverviewMetric(
                label: gs(context, 'Brouillons', 'Drafts', 'Rasimu'),
                value: '$drafts',
                icon: Icons.edit_outlined,
                color: gtmAmber,
              ),
              const SizedBox(width: 10),
              _OverviewMetric(
                label: gs(context, 'Archivés', 'Archived', 'Zimehifadhiwa'),
                value: '$archived',
                icon: Icons.archive_outlined,
                color: Colors.white70,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SEARCH & FILTERS
// =============================================================================

class _SearchAndFilters extends StatelessWidget {
  const _SearchAndFilters({
    required this.searchController,
    required this.onSearchChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.startDate,
    required this.endDate,
    required this.onPickDate,
    required this.onClearDate,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final String statusFilter;
  final ValueChanged<String> onStatusChanged;
  final DateTime? startDate;
  final DateTime? endDate;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: gs(
              context,
              'Rechercher un rapport...',
              'Search report...',
              'Tafuta ripoti...',
            ),
            hintStyle: const TextStyle(color: gtmSoft, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: gtmSoft),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      searchController.clear();
                      onSearchChanged('');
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
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: gtmLine),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: statusFilter,
                    isExpanded: true,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: gtmSoft),
                    style: const TextStyle(color: gtmInk, fontSize: 11.5, fontWeight: FontWeight.w700),
                    items: [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text(gs(context, 'Tous statuts', 'All statuses', 'Hali zote')),
                      ),
                      DropdownMenuItem(
                        value: 'draft',
                        child: Text(gs(context, 'Brouillons', 'Drafts', 'Rasimu')),
                      ),
                      DropdownMenuItem(
                        value: 'generated',
                        child: Text(gs(context, 'Générés', 'Generated', 'Zimetengenezwa')),
                      ),
                      DropdownMenuItem(
                        value: 'archived',
                        child: Text(gs(context, 'Archivés', 'Archived', 'Zimehifadhiwa')),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) onStatusChanged(v);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onPickDate,
                icon: const Icon(Icons.date_range_rounded, size: 16),
                label: Text(
                  startDate != null && endDate != null
                      ? '${_formatDate(startDate!)} - ${_formatDate(endDate!)}'
                      : gs(context, 'Période', 'Period', 'Kipindi'),
                  style: const TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: startDate != null ? gtmIris : gtmSoft,
                  side: BorderSide(
                    color: startDate != null ? gtmIris : gtmLine,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            if (startDate != null) ...[
              const SizedBox(width: 4),
              IconButton(
                onPressed: onClearDate,
                icon: const Icon(Icons.close_rounded, size: 18, color: gtmCoral),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
      ],
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }
}

// =============================================================================
// REPORT CARD
// =============================================================================

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.report,
    this.onTap,
    this.onLongPress,
  });

  final GtmFinancialReportModel report;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final typeColor = report.typeColor;
    final statusColor = report.statusColor;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: report.isOverdue ? gtmCoral.withOpacity(0.4) : gtmLine,
              width: report.isOverdue ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(report.typeIcon, color: typeColor, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.title,
                          style: const TextStyle(
                            color: gtmInk,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          report.typeLabel(context),
                          style: const TextStyle(
                            color: gtmSoft,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(status: report.status),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: gtmBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 13, color: gtmSoft),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            report.periodLabel,
                            style: const TextStyle(
                              color: gtmInk,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (report.generatedAt != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.check_circle_outline, size: 13, color: gtmMint),
                          const SizedBox(width: 6),
                          Text(
                            '${gs(context, 'Généré le', 'Generated on', 'Imetengenezwa')} ${_formatDate(report.generatedAt!)}',
                            style: const TextStyle(color: gtmSoft, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (report.fileUrl != null && report.isGenerated) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: Text(
                          gs(context, 'Voir', 'View', 'Angalia'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: gtmIris,
                          side: BorderSide(color: gtmIris.withOpacity(0.4)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          if (report.fileUrl != null) {
                            launchUrl(Uri.parse(report.fileUrl!), mode: LaunchMode.externalApplication);
                          }
                        },
                        icon: const Icon(Icons.download_outlined, size: 15),
                        label: Text(
                          gs(context, 'Télécharger', 'Download', 'Pakua'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: gtmMint,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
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

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'generated' => gtmMint,
      'draft' => gtmAmber,
      'archived' => gtmSoft,
      _ => gtmSoft,
    };

    final label = switch (status) {
      'generated' => gs(context, 'Généré', 'Generated', 'Imetengenezwa'),
      'draft' => gs(context, 'Brouillon', 'Draft', 'Rasimu'),
      'archived' => gs(context, 'Archivé', 'Archived', 'Imehifadhiwa'),
      _ => status,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

// =============================================================================
// EMPTY & ERROR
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
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: gtmBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              hasFilter ? Icons.search_off_rounded : Icons.description_outlined,
              size: 34,
              color: gtmSoft,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasFilter
                ? gs(context, 'Aucun résultat', 'No results', 'Hakuna matokeo')
                : gs(context, 'Aucun rapport', 'No reports', 'Hakuna ripoti'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilter
                ? gs(context, 'Modifiez vos filtres ou créez un nouveau rapport.', 'Change filters or create a new report.', 'Badilisha vichujio au tengeneza ripoti mpya.')
                : gs(context, 'Créez votre premier rapport pour analyser vos finances.', 'Create your first report to analyze your finances.', 'Tengeneza ripoti yako ya kwanza kuchambua fedha zako.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: gtmSoft, height: 1.4),
          ),
          const SizedBox(height: 20),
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
                icon: const Icon(Icons.add_rounded),
                label: Text(gs(context, 'Créer un rapport', 'Create report', 'Tengeneza ripoti')),
                style: FilledButton.styleFrom(
                  backgroundColor: gtmIris,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: gtmCoral),
          const SizedBox(height: 12),
          Text(
            gs(context, 'Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia'),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: gtmInk),
          ),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: gtmSoft)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// ACTION TILE
// =============================================================================

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
      onTap: onTap,
    );
  }
}

// =============================================================================
// DETAILS SHEET
// =============================================================================

class _ReportDetailsSheet extends StatelessWidget {
  const _ReportDetailsSheet({required this.report});
  final GtmFinancialReportModel report;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(5)),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: report.typeColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(report.typeIcon, color: report.typeColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: gtmInk),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        report.typeLabel(context),
                        style: const TextStyle(fontSize: 12, color: gtmSoft),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(status: report.status),
              ],
            ),
            const SizedBox(height: 20),
            _DetailRow(
              label: gs(context, 'Période', 'Period', 'Kipindi'),
              value: report.periodLabel,
            ),
            _DetailRow(
              label: gs(context, 'Devise', 'Currency', 'Sarafu'),
              value: report.currency,
            ),
            if (report.generatedAt != null)
              _DetailRow(
                label: gs(context, 'Généré le', 'Generated on', 'Imetengenezwa'),
                value: _formatDate(report.generatedAt!),
              ),
            _DetailRow(
              label: gs(context, 'Créé le', 'Created on', 'Imeundwa'),
              value: report.createdAt != null ? _formatDate(report.createdAt!) : '—',
            ),
            if ((report.description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                gs(context, 'Description', 'Description', 'Maelezo'),
                style: const TextStyle(
                  color: gtmInk,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                report.description!,
                style: const TextStyle(color: gtmSoft, fontSize: 12, height: 1.5),
              ),
            ],
            if (report.fileUrl != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    launchUrl(Uri.parse(report.fileUrl!), mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(gs(context, 'Télécharger le rapport', 'Download report', 'Pakua ripoti')),
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmMint,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: gtmSoft, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FORM SHEET
// =============================================================================

class _ReportFormSheet extends StatefulWidget {
  const _ReportFormSheet({
    required this.shopId,
    required this.shopCurrency,
  });

  final String shopId;
  final String shopCurrency;

  @override
  State<_ReportFormSheet> createState() => _ReportFormSheetState();
}

class _ReportFormSheetState extends State<_ReportFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _reportType = 'income_statement';
  String _periodType = 'monthly';
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate.isBefore(_startDate)) {
            _endDate = _startDate.add(const Duration(days: 30));
          }
        } else {
          _endDate = picked;
        }
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final report = GtmFinancialReportModel(
      shopId: widget.shopId,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      reportType: _reportType,
      periodType: _periodType,
      periodStart: _startDate,
      periodEnd: _endDate,
      currency: widget.shopCurrency,
      status: 'draft',
      createdBy: gtmDb.auth.currentUser?.id,
    );

    Navigator.pop(context, report);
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
                gs(context, 'Nouveau rapport', 'New report', 'Ripoti mpya'),
                style: const TextStyle(color: gtmInk, fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 18),
              _InputField(
                controller: _titleController,
                label: gs(context, 'Titre du rapport *', 'Report title *', 'Kichwa cha ripoti *'),
                hint: gs(context, 'Ex. : Rapport mensuel janvier', 'E.g. January monthly report', 'Mfano: Ripoti ya mwezi Januari'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? gs(context, 'Titre requis', 'Title required', 'Kichwa kinahitajika')
                    : null,
              ),
              const SizedBox(height: 12),
              _InputField(
                controller: _descriptionController,
                label: gs(context, 'Description', 'Description', 'Maelezo'),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _reportType,
                decoration: InputDecoration(
                  labelText: gs(context, 'Type de rapport *', 'Report type *', 'Aina ya ripoti *'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                ),
                items: [
                  DropdownMenuItem(value: 'income_statement', child: Text(gs(context, 'Compte de résultat', 'Income statement', 'Taarifa ya mapato'))),
                  DropdownMenuItem(value: 'cashflow', child: Text(gs(context, 'Trésorerie', 'Cash flow', 'Mtiririko wa fedha'))),
                  DropdownMenuItem(value: 'budget_vs_actual', child: Text(gs(context, 'Budget vs Réel', 'Budget vs Actual', 'Bajeti dhidi ya Halisi'))),
                  DropdownMenuItem(value: 'expense_summary', child: Text(gs(context, 'Synthèse dépenses', 'Expense summary', 'Muhtasari wa matumizi'))),
                  DropdownMenuItem(value: 'revenue_summary', child: Text(gs(context, 'Synthèse revenus', 'Revenue summary', 'Muhtasari wa mapato'))),
                  DropdownMenuItem(value: 'tax_report', child: Text(gs(context, 'Rapport fiscal', 'Tax report', 'Ripoti ya kodi'))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _reportType = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _periodType,
                decoration: InputDecoration(
                  labelText: gs(context, 'Type de période', 'Period type', 'Aina ya kipindi'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                ),
                items: [
                  DropdownMenuItem(value: 'daily', child: Text(gs(context, 'Journalier', 'Daily', 'Kila siku'))),
                  DropdownMenuItem(value: 'weekly', child: Text(gs(context, 'Hebdomadaire', 'Weekly', 'Kila wiki'))),
                  DropdownMenuItem(value: 'monthly', child: Text(gs(context, 'Mensuel', 'Monthly', 'Kila mwezi'))),
                  DropdownMenuItem(value: 'quarterly', child: Text(gs(context, 'Trimestriel', 'Quarterly', 'Kila robo'))),
                  DropdownMenuItem(value: 'yearly', child: Text(gs(context, 'Annuel', 'Yearly', 'Kila mwaka'))),
                  DropdownMenuItem(value: 'custom', child: Text(gs(context, 'Personnalisé', 'Custom', 'Maalum'))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _periodType = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateField(
                      label: gs(context, 'Date début', 'Start date', 'Tarehe kuanza'),
                      date: _startDate,
                      onTap: () => _pickDate(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateField(
                      label: gs(context, 'Date fin', 'End date', 'Tarehe mwisho'),
                      date: _endDate,
                      onTap: () => _pickDate(isStart: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 51,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: Text(
                    gs(context, 'Créer le rapport', 'Create report', 'Tengeneza ripoti'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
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
    this.maxLines = 1,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(color: gtmInk, fontSize: 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: gtmSoft, fontSize: 12),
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
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 19, color: gtmSoft),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: gtmLine),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        child: Text(
          _formatDate(date),
          style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ),
    );
  }

  static String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}
