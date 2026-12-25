// SONA S.I — Strategic Planner (White Frosted Glass).
// Correctif majeur : lance une analyse 'strategy' réellement typée via thix_ai
// (AiService.call), persistée par analysisRepository. L'ancien code créait une
// analyse 'finance' invisible dans le filtre 'strategy', et affichait des cartes
// opportunités/risques STATIQUES (textes l10n codés en dur) → supprimées (AC-13).
// Logique préservée : throttle 400ms, framework SWOT + Porter + Lean Canvas.
// Refonte 100 % : suppression de la palette monochrome sombre _IaPalette.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/ai_service.dart';
import 'analysis_report_page.dart';

String _s(BuildContext c, String fr, String en) =>
    Localizations.localeOf(c).languageCode.toLowerCase() == 'fr' ? fr : en;

class StrategyPage extends ConsumerStatefulWidget {
  const StrategyPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<StrategyPage> createState() => _StrategyPageState();
}

class _StrategyPageState extends ConsumerState<StrategyPage> {
  DateTime? _lastTap;
  bool _generating = false;
  Timer? _poll;
  List<ProjectAnalysis> _last = const [];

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
    final running = list.any((a) => a.isRunning);
    if (running && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.read(analysesProvider.notifier).refresh();
      });
    } else if (!running && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  void _toast(String m, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16),
      ));
  }

  String _context() {
    final p = ref.read(activeProjectProvider).value;
    final facts = ref.read(projectFactsProvider).take(10);
    final b = StringBuffer();
    if (p != null) {
      b.writeln('Projet : ${p.name} · Secteur : ${p.sector} · Pays : ${p.country}');
      if (p.summary != null && p.summary!.isNotEmpty) b.writeln('Idée : ${p.summary}');
    }
    if (facts.isNotEmpty) {
      b.writeln('Faits connus :');
      for (final f in facts) {
        b.writeln('- ${f.content}');
      }
    }
    return b.toString();
  }

  /// Lance une analyse 'strategy' via thix_ai (même Edge Function que les autres modules).
  Future<void> _startStrategy() async {
    if (!_throttle() || _generating) return;
    setState(() => _generating = true);
    HapticFeedback.mediumImpact();
    final repo = ref.read(analysisRepositoryProvider);
    final ai = ref.read(aiServiceProvider);
    ProjectAnalysis? row;
    try {
      row = await repo.startAnalysis(
        projectCode: widget.projectCode,
        type: 'strategy',
        title: _s(context, 'Stratégie — SWOT · Porter · Lean Canvas', 'Strategy — SWOT · Porter · Lean Canvas'),
        payload: {'engine': 'thix_ai', 'framework': 'SWOT + Porter + Lean Canvas'},
      );
      await ref.read(analysesProvider.notifier).refresh();

      final res = await ai.call(
        action: ThixAiAction.businessPlan,
        projectCode: widget.projectCode,
        provider: ThixAiProvider.auto,
        temperature: 0.4,
        maxTokens: 4096,
        systemPrompt:
            'Tu es un stratège d\'entreprise senior pour l\'Afrique de l\'Est et centrale. '
            'Produis une analyse stratégique structurée : (1) SWOT (forces/faiblesses/opportunités/menaces), '
            '(2) 5 forces de Porter, (3) Lean Canvas synthétique, (4) objectifs SMART et plan '
            '30/90/180/365 jours avec priorités. Distingue clairement faits, hypothèses et données '
            'manquantes. N\'invente ni chiffres ni traction. Réponds en markdown structuré, en français.',
        message: 'Contexte du projet :\n${_context()}\n\n'
            'Génère l\'analyse stratégique complète (SWOT, Porter, Lean Canvas, objectifs SMART, plan 30/90/180/365 j).',
      );

      if (res.success && (res.content?.trim().isNotEmpty ?? false)) {
        await repo.completeAnalysis(analysisId: row.id, result: {
          'content': res.content,
          'provider': res.provider,
          'model': res.model,
          'engine': 'thix_ai',
        });
        _toast(_s(context, 'Stratégie générée', 'Strategy generated'));
      } else {
        await repo.failAnalysis(analysisId: row.id, error: res.error ?? 'Réponse IA vide');
        _toast(_s(context, 'Échec : ${res.error ?? "réponse vide"}', 'Failed: ${res.error ?? "empty response"}'), error: true);
      }
      await ref.read(analysesProvider.notifier).refresh();
    } catch (e) {
      if (row != null) {
        try { await repo.failAnalysis(analysisId: row.id, error: '$e'); } catch (_) {}
      }
      _toast(_s(context, 'Erreur : $e', 'Error: $e'), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _delete(ProjectAnalysis a) async {
    try {
      await ref.read(analysesProvider.notifier).deleteAnalysis(a.id);
      _toast(_s(context, 'Analyse supprimée', 'Analysis deleted'));
    } catch (e) {
      _toast('$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final live = async.value;
    if (live != null) _last = live;
    final strategy = (live ?? _last).where((a) => a.type == 'strategy').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    ref.listen(analysesProvider, (_, n) => _syncPolling(n.value ?? const []));

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        toolbarHeight: 64, foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), border: Border(bottom: BorderSide(color: SonaGlass.line)))),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(_s(context, 'Planification stratégique', 'Strategic planning'), style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 12), child: GlassIconButton(icon: Icons.refresh_rounded, label: 'Refresh', onTap: () => ref.read(analysesProvider.notifier).refresh())),
        ],
      ),
      body: SonaScene(child: RefreshIndicator(
        color: SonaGlass.deep,
        onRefresh: () => ref.read(analysesProvider.notifier).refresh(),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 36), children: [
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 34, height: 34, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.flag_rounded, size: 18, color: SonaGlass.deep)),
                const SizedBox(width: 10),
                Expanded(child: Text(_s(context, 'Stratégie complète', 'Complete strategy'), style: SonaGlass.display(size: 15.5))),
              ]),
              const SizedBox(height: 6),
              Text(_s(context, 'SWOT, 5 forces de Porter, Lean Canvas, objectifs SMART et plan 30/90/180/365 jours — générés par l\'IA, faits et hypothèses distingués.', 'SWOT, Porter\'s 5 forces, Lean Canvas, SMART goals and 30/90/180/365-day plan — AI-generated, facts and assumptions distinguished.'), style: SonaGlass.body(size: 11.5)),
              const SizedBox(height: 12),
              Opacity(opacity: _generating ? 0.6 : 1, child: IgnorePointer(ignoring: _generating, child: GlassButton(label: _generating ? _s(context, 'Génération…', 'Generating…') : _s(context, 'Générer la stratégie', 'Generate strategy'), icon: Icons.rocket_launch_rounded, onTap: _startStrategy, expanded: true))),
            ])),
            const SizedBox(height: 18),
            if (strategy.isEmpty && !_generating)
              EmptyGlass(icon: Icons.lightbulb_outline_rounded, title: _s(context, 'Aucune stratégie', 'No strategy'), subtitle: _s(context, 'Générez une analyse stratégique complète à partir du contexte projet.', 'Generate a complete strategic analysis from project context.'), actionLabel: _s(context, 'Générer', 'Generate'), onAction: _startStrategy)
            else ...[
              SectionTitle(icon: Icons.insights_rounded, title: _s(context, 'Analyses stratégiques', 'Strategic analyses')),
              const SizedBox(height: 10),
              for (final a in strategy) ...[
                _StrategyCard(analysis: a, onRetry: _startStrategy, onDelete: () => _delete(a), onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnalysisReportPage(analysis: a)))),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.info_outline_rounded, size: 15, color: SonaGlass.blue),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_s(context, 'Les opportunités et risques sont issus de l\'analyse IA ci-dessus (section SWOT). Aucune donnée statique n\'est présentée comme réelle.', 'Opportunities and risks come from the AI analysis above (SWOT section). No static data is presented as real.'), style: SonaGlass.body(size: 10.5, c: SonaGlass.ink))),
                ]),
              ),
            ],
          ]))),
        ]),
      )),
    );
  }
}

class _StrategyCard extends StatefulWidget {
  const _StrategyCard({required this.analysis, required this.onRetry, required this.onDelete, required this.onOpen});
  final ProjectAnalysis analysis;
  final VoidCallback onRetry, onDelete, onOpen;
  @override
  State<_StrategyCard> createState() => _StrategyCardState();
}

class _StrategyCardState extends State<_StrategyCard> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final content = a.resultJson?['content']?.toString() ?? a.summary ?? '';
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success),
      AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running'), SonaGlass.blue),
      AnalysisStatus.failed => (_s(context, 'Échec', 'Failed'), SonaGlass.danger),
      AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled'), SonaGlass.soft),
    };
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!);
    return GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 30, height: 30, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.flag_rounded, size: 16, color: SonaGlass.deep)),
        const SizedBox(width: 9),
        Expanded(child: Text(a.title ?? _s(context, 'Stratégie', 'Strategy'), style: SonaGlass.display(size: 14), maxLines: 2, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)), child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800))),
      ]),
      if (date != null) ...[const SizedBox(height: 4), Text(date, style: SonaGlass.body(size: 10))],
      const SizedBox(height: 10),
      if (a.isRunning)
        Row(children: [const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue)), const SizedBox(width: 8), Expanded(child: Text(_s(context, 'Génération IA en cours…', 'AI generating…'), style: SonaGlass.body(size: 12)))])
      else if (a.isFailed) ...[
        Text(content.isEmpty ? _s(context, 'La génération a échoué.', 'Generation failed.') : content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        const SizedBox(height: 10),
        GlassButton(label: _s(context, 'Réessayer', 'Retry'), icon: Icons.refresh_rounded, onTap: widget.onRetry),
      ] else ...[
        if (content.isNotEmpty)
          _open
              ? MarkdownBody(data: content, selectable: true, shrinkWrap: true, styleSheet: MarkdownStyleSheet(p: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5), a: SonaGlass.body(size: 13, c: SonaGlass.blue, w: FontWeight.w700), listBullet: SonaGlass.body(size: 13, c: SonaGlass.deep), h2: SonaGlass.display(size: 15), h3: SonaGlass.display(size: 14), strong: SonaGlass.body(size: 13, c: SonaGlass.ink, w: FontWeight.w800)))
              : Text(content, maxLines: 5, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45))
        else
          Text(_s(context, 'Résultat vide.', 'Empty result.'), style: SonaGlass.body(size: 12.5)),
        if (content.length > 240)
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _open = !_open), child: Text(_open ? _s(context, 'Réduire', 'Collapse') : _s(context, 'Lire la stratégie complète', 'Read full strategy'), style: SonaGlass.label(size: 11.5, c: SonaGlass.blue)))),
        const SizedBox(height: 10),
        Row(children: [
          GlassChip(icon: Icons.open_in_new_rounded, label: _s(context, 'Rapport', 'Report'), onTap: widget.onOpen),
          const SizedBox(width: 8),
          GlassChip(icon: Icons.copy_rounded, label: _s(context, 'Copier', 'Copy'), onTap: () { Clipboard.setData(ClipboardData(text: content)); HapticFeedback.selectionClick(); }),
          const SizedBox(width: 8),
          GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: widget.onDelete),
        ]),
      ],
    ]));
  }
}
