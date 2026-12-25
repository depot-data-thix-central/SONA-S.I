// SONA S.I — Analyses (White Frosted Glass, responsive, i18n FR/EN).
// Logique préservée : setActive+refresh, throttle 400ms, 4 lancements
// (marché/juridique/finance/concurrence), navigation vers AnalysisReportPage.
// Correctifs : .size.width, import dart:ui (ImageFilter), suppression des
// dépendances aux widgets cassés (progression + empty state inline).
// Ajouts : polling anti-flicker, annulation/reprise/suppression, copie, états.
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/project_analysis.dart';
import '../models/thix_project.dart';
import '../providers/analysis_provider.dart';
import '../providers/thix_ia_provider.dart';
import 'analysis_report_page.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  DateTime? _lastTap;
  Timer? _poll;
  List<ProjectAnalysis> _lastAnalyses = const [];

  bool _throttle() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) < const Duration(milliseconds: 400)) return false;
    _lastTap = now;
    return true;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      await ref.read(analysesProvider.notifier).refresh();
      if (mounted) _syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _syncPolling(List<ProjectAnalysis> list) {
    final anyRunning = list.any((a) => a.isRunning);
    if (anyRunning && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.read(analysesProvider.notifier).refresh();
      });
    } else if (!anyRunning && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  ThixProject? get _p => ref.read(activeProjectProvider).value;
  String get _country => _p?.country ?? 'RDC';
  String get _sector => _p?.sector ?? 'Général';
  String get _idea => [_p?.name ?? '', _p?.summary ?? ''].where((e) => e.trim().isNotEmpty).join('\n');

  void _ok(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating));
  }

  void _err(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Erreur : $e', 'Error: $e'), style: SonaGlass.body(size: 12.5, c: Colors.white)), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating));
  }

  Future<void> _run(Future<void> Function() fn, String okMsg) async {
    if (!_throttle()) return;
    HapticFeedback.selectionClick();
    try { await fn(); _ok(okMsg); } catch (e) { _err(e); }
  }

  Future<void> _retry(ProjectAnalysis a) async {
    final n = ref.read(analysesProvider.notifier);
    switch (a.type) {
      case 'legal': return _run(() => n.startLegalAnalysis(jurisdiction: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse juridique relancée', 'Legal analysis restarted'));
      case 'finance': return _run(() => n.startFinanceAnalysis(ideaDescription: _idea), _s(context, 'Analyse financière relancée', 'Finance analysis restarted'));
      case 'competitor': return _run(() => n.startCompetitorAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse concurrence relancée', 'Competitor analysis restarted'));
      default: return _run(() => n.startMarketAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse de marché relancée', 'Market analysis restarted'));
    }
  }

  Future<void> _confirmDelete(ProjectAnalysis a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rLg)),
        title: Text(_s(context, 'Supprimer cette analyse ?', 'Delete this analysis?'), style: SonaGlass.display(size: 16)),
        content: Text(_s(context, 'Le résultat sera retiré du projet. Action irréversible.', 'The result will be removed from the project. Irreversible.'), style: SonaGlass.body(size: 13, c: SonaGlass.ink)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_s(context, 'Annuler', 'Cancel'), style: SonaGlass.label(c: SonaGlass.soft))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_s(context, 'Supprimer', 'Delete'), style: SonaGlass.label(c: SonaGlass.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try { await ref.read(analysesProvider.notifier).deleteAnalysis(a.id); _ok(_s(context, 'Analyse supprimée', 'Analysis deleted')); } catch (e) { _err(e); }
  }

  void _openReport(ProjectAnalysis a) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnalysisReportPage(analysis: a)));
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 900 ? 4 : 2;
    final maxW = w >= 1024 ? 1080.0 : (w >= 600 ? 760.0 : w);
    final async = ref.watch(analysesProvider);

    final live = async.value;
    if (live != null) _lastAnalyses = live;
    final analyses = live ?? _lastAnalyses;

    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        flexibleSpace: _frost(),
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep), onPressed: () => context.pop()),
        title: Text(_s(context, 'Analyses', 'Analyses'), style: SonaGlass.display(size: 17)),
        actions: [
          IconButton(tooltip: _s(context, 'Actualiser', 'Refresh'), onPressed: () => ref.read(analysesProvider.notifier).refresh(), icon: const Icon(Icons.refresh_rounded, color: SonaGlass.deep)),
        ],
      ),
      body: SonaScene(child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: GlassCard(
          radius: SonaGlass.rLg, padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle(icon: Icons.bolt_rounded, title: _s(context, 'Lancer une analyse', 'Start an analysis')),
            const SizedBox(height: 6),
            Text(_s(context, 'Les résultats distinguent faits, hypothèses et données manquantes.', 'Results distinguish facts, assumptions and missing data.'), style: SonaGlass.body(size: 11.5)),
            const SizedBox(height: 14),
            GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.4, children: [
              _ActionBtn(icon: Icons.trending_up_rounded, label: _s(context, 'Marché', 'Market'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startMarketAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse de marché lancée', 'Market analysis started'))),
              _ActionBtn(icon: Icons.gavel_rounded, label: _s(context, 'Juridique', 'Legal'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse juridique lancée', 'Legal analysis started'))),
              _ActionBtn(icon: Icons.calculate_rounded, label: 'Finance', onTap: () => _run(() => ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _idea), _s(context, 'Analyse financière lancée', 'Finance analysis started'))),
              _ActionBtn(icon: Icons.people_rounded, label: _s(context, 'Concurrence', 'Competitors'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse concurrence lancée', 'Competitor analysis started'))),
            ]),
          ]),
        )),
        Expanded(child: async.isLoading && analyses.isEmpty
            ? const Center(child: CircularProgressIndicator(color: SonaGlass.deep))
            : async.hasError && analyses.isEmpty
                ? Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur de chargement', 'Loading error'), subtitle: _s(context, 'Vérifiez votre connexion puis réessayez.', 'Check your connection and retry.'), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(analysesProvider.notifier).refresh()))
                : analyses.isEmpty
                    ? Center(child: EmptyGlass(icon: Icons.insights_rounded, title: _s(context, 'Aucune analyse', 'No analyses'), subtitle: _s(context, 'Lancez une analyse pour démarrer.', 'Run an analysis to begin.'), actionLabel: _s(context, 'Analyse de marché', 'Market analysis'), onAction: () => _run(() => ref.read(analysesProvider.notifier).startMarketAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse lancée', 'Analysis started'))))
                    : RefreshIndicator(
                        color: SonaGlass.deep, backgroundColor: Colors.white,
                        onRefresh: () => ref.read(analysesProvider.notifier).refresh(),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          itemCount: analyses.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            final a = analyses[i];
                            return _AnalysisCard(
                              analysis: a,
                              onOpen: () => _openReport(a),
                              onRetry: () => _retry(a),
                              onDelete: () => _confirmDelete(a),
                              onCancel: () async { try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); } catch (e) { _err(e); } },
                              onCopy: () {
                                final content = a.resultJson?['content']?.toString() ?? a.summary ?? '';
                                Clipboard.setData(ClipboardData(text: content));
                                HapticFeedback.selectionClick();
                                _ok(_s(context, 'Copié', 'Copied'));
                              },
                            );
                          },
                        ),
                      )),
      ])))),
    );
  }

  Widget _frost() => ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(color: Colors.white.withValues(alpha: 0.8))));
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({required this.icon, required this.label, required this.onTap});
  final IconData icon; final String label; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 12), onTap: onTap,
        child: Row(children: [Icon(icon, size: 18, color: SonaGlass.deep), const SizedBox(width: 10), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 12.5)))]));
}

/// Carte d'analyse autonome (remplace analysis_progress_widget cassé).
class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.analysis, required this.onOpen, required this.onRetry, required this.onDelete, required this.onCancel, required this.onCopy});
  final ProjectAnalysis analysis;
  final VoidCallback onOpen, onRetry, onDelete, onCopy;
  final Future<void> Function() onCancel;

  (IconData, Color, String) _meta(BuildContext c) => switch (analysis.type) {
        'market' => (Icons.query_stats_rounded, SonaGlass.blue, _s(c, 'Marché', 'Market')),
        'legal' => (Icons.gavel_rounded, SonaGlass.gold, _s(c, 'Juridique', 'Legal')),
        'finance' => (Icons.calculate_rounded, SonaGlass.success, 'Finance'),
        'competitor' => (Icons.groups_rounded, SonaGlass.blue, _s(c, 'Concurrence', 'Competitors')),
        'business_plan' => (Icons.description_rounded, SonaGlass.deep, 'Business Plan'),
        'idea' => (Icons.lightbulb_rounded, SonaGlass.gold, _s(c, 'Idée', 'Idea')),
        'strategy' => (Icons.flag_rounded, SonaGlass.deep, _s(c, 'Stratégie', 'Strategy')),
        _ => (Icons.insights_rounded, SonaGlass.deep, analysis.type),
      };

  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final (icon, color, label) = _meta(context);
    final (statusLabel, statusColor) = switch (a.status) {
      AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success),
      AnalysisStatus.running => (_s(context, 'En cours', 'Running'), SonaGlass.blue),
      AnalysisStatus.queued => (_s(context, 'En file', 'Queued'), SonaGlass.soft),
      AnalysisStatus.failed => (_s(context, 'Échoué', 'Failed'), SonaGlass.danger),
      AnalysisStatus.cancelled => (_s(context, 'Annulé', 'Cancelled'), SonaGlass.soft),
    };
    final progress = a.progress.clamp(0, 100);
    final conf = _norm(a.confidence);
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!);
    final preview = a.resultJson?['content']?.toString() ?? a.summary ?? '';

    return GlassCard(
      radius: SonaGlass.rLg,
      padding: const EdgeInsets.all(16),
      onTap: a.isCompleted ? onOpen : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(SonaGlass.rMd)), child: Icon(icon, color: color, size: 21)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: SonaGlass.display(size: 14)),
            const SizedBox(height: 2),
            Text(a.title ?? label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 11)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)), child: Text(statusLabel, style: SonaGlass.label(size: 9.5, c: statusColor, w: FontWeight.w800))),
          if (a.isCompleted) ...[const SizedBox(width: 4), const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 20)],
        ]),
        if (date != null) ...[const SizedBox(height: 6), Text(date, style: SonaGlass.body(size: 10))],
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('$progress%', style: SonaGlass.display(size: 15, c: color)),
          if (conf > 0) Text('${_s(context, 'Confiance', 'Confidence')} ${(conf * 100).round()}%', style: SonaGlass.body(size: 10.5)),
        ]),
        const SizedBox(height: 8),
        GlassProgress(value: a.isCompleted ? 1.0 : (progress <= 0 ? 0.03 : progress / 100.0)),
        const SizedBox(height: 12),
        _Steps(progress: progress, status: a.status),
        if (a.isRunning || a.status == AnalysisStatus.queued) ...[
          const SizedBox(height: 12),
          Row(children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue)),
            const SizedBox(width: 8),
            Expanded(child: Text(_statusText(context, progress), style: SonaGlass.body(size: 11))),
            TextButton(onPressed: () => onCancel(), child: Text(_s(context, 'Annuler', 'Cancel'), style: SonaGlass.label(size: 11.5, c: SonaGlass.danger))),
          ]),
        ],
        if (a.isFailed || a.status == AnalysisStatus.cancelled) ...[
          const SizedBox(height: 12),
          if (preview.isNotEmpty) Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 12, c: SonaGlass.ink)),
          const SizedBox(height: 10),
          Row(children: [
            GlassButton(label: _s(context, 'Relancer', 'Retry'), icon: Icons.refresh_rounded, onTap: onRetry),
            const SizedBox(width: 8),
            GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: onDelete),
          ]),
        ],
        if (a.isCompleted) ...[
          if (preview.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(preview, maxLines: 3, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: SonaGlass.success.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(SonaGlass.rMd)),
              child: Center(child: Text(_s(context, 'Voir le rapport détaillé', 'View detailed report'), style: SonaGlass.label(size: 11.5, c: SonaGlass.success, w: FontWeight.w800))),
            )),
            const SizedBox(width: 8),
            GlassIconButton(icon: Icons.copy_rounded, label: _s(context, 'Copier', 'Copy'), onTap: onCopy),
            const SizedBox(width: 6),
            GlassIconButton(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: onDelete),
          ]),
        ],
      ]),
    );
  }

  String _statusText(BuildContext c, int p) {
    if (p < 20) return _s(c, 'Initialisation des moteurs IA…', 'Initializing AI engines…');
    if (p < 50) return _s(c, 'Collecte des sources officielles…', 'Collecting official sources…');
    if (p < 80) return _s(c, 'Analyse et vérification des faits…', 'Analyzing and verifying facts…');
    if (p < 100) return _s(c, 'Génération du rapport…', 'Generating report…');
    return _s(c, 'Finalisation…', 'Finalizing…');
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.progress, required this.status});
  final int progress;
  final AnalysisStatus status;
  @override
  Widget build(BuildContext context) {
    final steps = [_s(context, 'Collecte', 'Collect'), _s(context, 'Vérif.', 'Verify'), _s(context, 'Analyse', 'Analyze'), _s(context, 'Rapport', 'Report')];
    const thresholds = [25, 50, 75, 100];
    return Row(children: List.generate(steps.length, (i) {
      final done = progress >= thresholds[i] || status == AnalysisStatus.completed;
      final current = !done && progress >= (i > 0 ? thresholds[i - 1] : 0) && (status == AnalysisStatus.running || status == AnalysisStatus.queued);
      final color = done ? SonaGlass.success : current ? SonaGlass.blue : SonaGlass.soft;
      return Expanded(child: Row(children: [
        Container(width: 18, height: 18, decoration: BoxDecoration(color: done ? SonaGlass.success : (current ? SonaGlass.blue.withValues(alpha: 0.15) : SonaGlass.mist), shape: BoxShape.circle, border: Border.all(color: done ? SonaGlass.success : current ? SonaGlass.blue : SonaGlass.line)),
          child: done ? const Icon(Icons.check_rounded, size: 11, color: Colors.white) : current ? const Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 1.6, color: SonaGlass.blue)) : null),
        const SizedBox(width: 5),
        Expanded(child: Text(steps[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 9, c: color, w: done ? FontWeight.w800 : FontWeight.w600))),
      ]));
    }));
  }
}
