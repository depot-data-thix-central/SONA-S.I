// lib/presentation/thix_ia/pages/reports_page.dart
//
// SONA S.I — Rapports (Lot 4 refonte White Frosted Glass).
// Cahier des charges : §4.10 / §14 (rapports, versioning), §1.3 / AC-13
// (pas d'action non connectée), §8 (design).
//
// Logique métier préservée : reportServiceProvider + reportsProvider définis
// ici, génération business_plan / market_study / fullDossier via ReportService.
// Pas de suppression (delete() no-op) ni getDownloadUrl (renvoie '').
// Ouverture corrigée : filePath est un path storage → URL signée.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/report.dart';
import '../providers/thix_ia_provider.dart';
import '../services/report_service.dart';

// ── Providers conservés à l'identique (définis dans ce fichier d'origine) ──
final reportServiceProvider = Provider<ReportService>(
    (ref) => ReportService(ref.watch(thixRemoteDatasourceProvider)));

final reportsProvider = FutureProvider.family<List<Report>, String>((ref, code) async {
  return ref.watch(reportServiceProvider).getReports(code);
});

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  bool _generating = false;
  String _filter = 'all';

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: SonaGlass.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16),
      ));
  }

  Future<void> _generate(String type) async {
    if (_generating) return;
    setState(() => _generating = true);
    try {
      final service = ref.read(reportServiceProvider);
      if (type == 'business_plan') await service.generateBusinessPlan(widget.projectCode);
      if (type == 'market_study') await service.generateMarketStudy(widget.projectCode);
      if (type == 'fullDossier') await service.generateFullDossier(widget.projectCode);
      ref.invalidate(reportsProvider(widget.projectCode));
      _toast('Rapport $type généré.');
    } catch (e) {
      _toast('Erreur : $e', error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _open(Report r) async {
    final path = r.filePath;
    if (path == null || path.isEmpty) {
      _toast('Fichier pas encore généré — patientez puis actualisez.', error: true);
      return;
    }
    try {
      if (path.startsWith('http')) {
        await launchUrl(Uri.parse(path), mode: LaunchMode.externalApplication);
        return;
      }
      final client = ref.read(supabaseClientProvider);
      final url = await client.storage.from('thix-documents').createSignedUrl(path, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _toast('Ouverture impossible : $e', error: true);
    }
  }

  bool _matchFilter(Report r) {
    switch (_filter) {
      case 'business_plan': return r.type == ReportType.businessPlan;
      case 'market_study': return r.type == ReportType.marketStudy;
      case 'full_dossier': return r.type == ReportType.fullDossier;
      default: return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportsAsync = ref.watch(reportsProvider(widget.projectCode));
    final project = ref.watch(activeProjectProvider).value;

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        toolbarHeight: 64, foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          border: Border(bottom: BorderSide(color: SonaGlass.line)))),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Rapports', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser',
              onTap: () => ref.invalidate(reportsProvider(widget.projectCode))),
          const SizedBox(width: 12),
        ],
      ),
      body: SonaScene(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                child: GlassCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Générer un rapport', style: SonaGlass.display(size: 14.5)),
                    const SizedBox(height: 4),
                    Text('Réutilise les données validées du projet. Les champs manquants restent des placeholders.',
                        style: SonaGlass.body(size: 11.5)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _GenBtn(icon: Icons.description_rounded, label: 'Business Plan',
                          onTap: _generating ? null : () => _generate('business_plan'))),
                      const SizedBox(width: 8),
                      Expanded(child: _GenBtn(icon: Icons.analytics_rounded, label: 'Étude Marché',
                          onTap: _generating ? null : () => _generate('market_study'))),
                      const SizedBox(width: 8),
                      Expanded(child: _GenBtn(icon: Icons.folder_special_rounded, label: 'Dossier Complet',
                          onTap: _generating ? null : () => _generate('fullDossier'))),
                    ]),
                    if (_generating) ...[
                      const SizedBox(height: 12),
                      const GlassProgress(value: 0.15, height: 4),
                    ],
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: reportsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
              error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24),
                  child: EmptyGlass(icon: Icons.wifi_off_rounded, title: 'Chargement impossible',
                      subtitle: 'Vérifiez votre connexion puis réessayez.',
                      actionLabel: 'Réessayer',
                      onAction: () => ref.invalidate(reportsProvider(widget.projectCode))))),
              data: (reports) {
                final filtered = reports.where(_matchFilter).toList();
                final generated = reports.where((r) => r.filePath != null && r.filePath!.isNotEmpty).length;
                return Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                        child: Row(children: [
                          _StatPill(label: '${reports.length} rapports', icon: Icons.folder_rounded),
                          const SizedBox(width: 8),
                          _StatPill(label: '$generated générés', icon: Icons.check_circle_rounded, color: SonaGlass.success),
                          const Spacer(),
                          for (final (key, label) in const [
                            ('all', 'Tous'), ('business_plan', 'BP'),
                            ('market_study', 'Marché'), ('full_dossier', 'Dossier'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: _FilterChip(label: label, selected: _filter == key,
                                  onTap: () => setState(() => _filter = key)),
                            ),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(child: Padding(padding: const EdgeInsets.all(24),
                            child: EmptyGlass(
                              icon: Icons.picture_as_pdf_outlined,
                              title: reports.isEmpty ? 'Aucun rapport' : 'Aucun résultat',
                              subtitle: reports.isEmpty
                                  ? 'Générez votre business plan, étude de marché ou dossier complet.'
                                  : 'Aucun rapport ne correspond à ce filtre.',
                              actionLabel: reports.isEmpty ? 'Générer Business Plan' : null,
                              onAction: reports.isEmpty ? () => _generate('business_plan') : null,
                            )))
                        : RefreshIndicator(
                            color: SonaGlass.deep,
                            onRefresh: () async => ref.invalidate(reportsProvider(widget.projectCode)),
                            child: ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ReportCard(report: filtered[i], onOpen: () => _open(filtered[i])),
                              ),
                            ),
                          ),
                  ),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// ============================================================================
/// WIDGETS PRIVÉS
/// ============================================================================

class _GenBtn extends StatelessWidget {
  const _GenBtn({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(SonaGlass.rMd),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              decoration: BoxDecoration(
                color: SonaGlass.deep.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(SonaGlass.rMd),
                border: Border.all(color: SonaGlass.deep.withValues(alpha: 0.18))),
              child: Column(children: [
                Icon(icon, size: 20, color: SonaGlass.deep),
                const SizedBox(height: 5),
                Text(label, textAlign: TextAlign.center,
                    style: SonaGlass.label(size: 10.5, c: SonaGlass.deep, w: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.icon, this.color = SonaGlass.deep});
  final String label;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(label, style: SonaGlass.label(size: 10.5, c: color, w: FontWeight.w800)),
        ]),
      );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? SonaGlass.deep : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
            child: Text(label, style: SonaGlass.label(size: 10.5,
                c: selected ? Colors.white : SonaGlass.deep, w: FontWeight.w800)),
          ),
        ),
      );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onOpen});
  final Report report;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final ready = r.filePath != null && r.filePath!.isNotEmpty;
    final date = r.createdAt == null ? null : DateFormat('dd/MM/yyyy').format(r.createdAt!);
    final conf = (r.confidence <= 1 ? r.confidence : r.confidence / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 42, height: 42,
            decoration: BoxDecoration(color: SonaGlass.danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.picture_as_pdf_rounded, size: 21, color: SonaGlass.danger)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaGlass.label(size: 12.5, c: SonaGlass.ink)),
            const SizedBox(height: 3),
            Text('${r.type.label} · v${r.version} · ${r.fileType.toUpperCase()}${date != null ? ' · $date' : ''}',
                style: SonaGlass.body(size: 10.5)),
          ])),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (ready ? SonaGlass.success : SonaGlass.blue).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8)),
            child: Text(ready ? 'Prêt' : 'En génération',
                style: SonaGlass.label(size: 9.5, c: ready ? SonaGlass.success : SonaGlass.blue, w: FontWeight.w800)),
          ),
        ]),
        if (r.summary != null && r.summary!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(r.summary!, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
        ],
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: GlassProgress(value: conf, height: 5)),
          const SizedBox(width: 10),
          Text('Confiance ${(conf * 100).round()} % (indicatif)',
              style: SonaGlass.label(size: 9.5, c: SonaGlass.soft)),
          const SizedBox(width: 10),
          GlassChip(icon: Icons.download_rounded, label: 'Ouvrir', onTap: onOpen),
        ]),
      ]),
    );
  }
}
