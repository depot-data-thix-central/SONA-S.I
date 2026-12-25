// SONA S.I — Design & Prototype (White Frosted Glass).
// Correctif majeur : lance une analyse de type 'design' réellement typée via
// la Edge Function thix_ai (AiService.call), persistée par analysisRepository.
// L'ancien code créait une analyse 'finance' qui n'apparaissait jamais dans le
// filtre 'design'. Logique préservée : deliverables wireframes/user_flow/ui,
// section fichiers design importés. Refonte 100 % White Frosted Glass.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/project_analysis.dart';
import '../models/thix_project.dart';
import '../providers/analysis_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/ai_service.dart';
import 'analysis_report_page.dart';

String _s(BuildContext c, String fr, String en) =>
    Localizations.localeOf(c).languageCode.toLowerCase() == 'fr' ? fr : en;

class DesignPage extends ConsumerStatefulWidget {
  const DesignPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<DesignPage> createState() => _DesignPageState();
}

class _DesignPageState extends ConsumerState<DesignPage> {
  bool _generating = false;
  Timer? _poll;
  List<ProjectAnalysis> _last = const [];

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
    final facts = ref.read(projectFactsProvider).take(8);
    final b = StringBuffer();
    if (p != null) {
      b.writeln('Projet : ${p.name}');
      b.writeln('Secteur : ${p.sector} · Pays : ${p.country}${p.city != null ? ' · Ville : ${p.city}' : ''}');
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

  /// Lance une analyse 'design' via thix_ai (même Edge Function que les autres modules).
  Future<void> _startDesign() async {
    if (_generating) return;
    setState(() => _generating = true);
    HapticFeedback.mediumImpact();
    final repo = ref.read(analysisRepositoryProvider);
    final ai = ref.read(aiServiceProvider);
    ProjectAnalysis? row;
    try {
      row = await repo.startAnalysis(
        projectCode: widget.projectCode,
        type: 'design',
        title: _s(context, 'Design UX/UI & prototype', 'UX/UI design & prototype'),
        payload: {
          'engine': 'thix_ai',
          'deliverables': ['wireframes', 'user_flow', 'ui_guidelines'],
        },
      );
      await ref.read(analysesProvider.notifier).refresh();

      final res = await ai.call(
        action: ThixAiAction.businessPlan,
        projectCode: widget.projectCode,
        provider: ThixAiProvider.auto,
        temperature: 0.4,
        maxTokens: 4096,
        systemPrompt:
            'Tu es un designer produit senior. Produis un design system et un prototype '
            'textuel pour une app mobile White Frosted Glass (fond #F8FAFC, blanc #FFFFFF, '
            'bleu profond #153B65, accent #477DAF, or discret #C6A66B, texte #263445). '
            'Livre : (1) wireframes textuels des écrans clés, (2) user flows, '
            '(3) UI kit (composants, états loading/empty/error), (4) règles d\'accessibilité '
            '(contraste 4.5:1, tailles tactiles). Appuie-toi UNIQUEMENT sur le contexte fourni ; '
            'n\'invente pas de données marché. Réponds en markdown structuré, en français.',
        message: 'Contexte du projet :\n${_context()}\n\n'
            'Génère le design system, les wireframes, les user flows et les recommandations UI/UX.',
      );

      if (res.success && (res.content?.trim().isNotEmpty ?? false)) {
        await repo.completeAnalysis(analysisId: row.id, result: {
          'content': res.content,
          'provider': res.provider,
          'model': res.model,
          'engine': 'thix_ai',
        });
        _toast(_s(context, 'Design UX/UI généré', 'UX/UI design generated'));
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

  Future<void> _openDoc(String path) async {
    try {
      final url = await ref.read(supabaseClientProvider).storage.from('thix-documents').createSignedUrl(path, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _toast('$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final docs = ref.watch(documentsProvider).value ?? [];
    final designDocs = docs.where((d) =>
        d.fileType.contains('image') ||
        d.fileName.toLowerCase().contains('figma') ||
        d.fileName.toLowerCase().contains('design')).toList();

    final live = async.value;
    if (live != null) _last = live;
    final designs = (live ?? _last).where((a) => a.type == 'design').toList()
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
          Text(_s(context, 'Design & Prototype', 'Design & Prototype'), style: SonaGlass.display(size: 16.5)),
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
                Container(width: 34, height: 34, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.design_services_rounded, size: 18, color: SonaGlass.deep)),
                const SizedBox(width: 10),
                Expanded(child: Text(_s(context, 'Design system & prototype', 'Design system & prototype'), style: SonaGlass.display(size: 15.5))),
              ]),
              const SizedBox(height: 6),
              Text(_s(context, 'Wireframes, user flows, UI kit White Frosted Glass et règles d\'accessibilité, générés par l\'IA à partir du contexte projet.', 'Wireframes, user flows, White Frosted Glass UI kit and accessibility rules, AI-generated from project context.'), style: SonaGlass.body(size: 11.5)),
              const SizedBox(height: 12),
              Opacity(opacity: _generating ? 0.6 : 1, child: IgnorePointer(ignoring: _generating, child: GlassButton(label: _generating ? _s(context, 'Génération…', 'Generating…') : _s(context, 'Générer le design system', 'Generate design system'), icon: Icons.auto_awesome_rounded, onTap: _startDesign, expanded: true))),
            ])),
            const SizedBox(height: 18),
            if (designs.isEmpty && !_generating)
              EmptyGlass(icon: Icons.design_services_outlined, title: _s(context, 'Aucun design', 'No design'), subtitle: _s(context, 'Générez wireframes, user flows et recommandations UI/UX.', 'Generate wireframes, user flows and UI/UX recommendations.'), actionLabel: _s(context, 'Générer', 'Generate'), onAction: _startDesign)
            else ...[
              SectionTitle(icon: Icons.dashboard_customize_rounded, title: _s(context, 'Analyses design', 'Design analyses')),
              const SizedBox(height: 10),
              for (final a in designs) ...[
                _ResultCard(analysis: a, onRetry: _startDesign, onDelete: () => _delete(a), onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnalysisReportPage(analysis: a)))),
                const SizedBox(height: 12),
              ],
            ],
            if (designDocs.isNotEmpty) ...[
              const SizedBox(height: 18),
              SectionTitle(icon: Icons.image_rounded, title: _s(context, 'Fichiers design importés', 'Imported design files')),
              const SizedBox(height: 10),
              for (final d in designDocs)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
                  child: Row(children: [
                    const Icon(Icons.image_rounded, size: 19, color: SonaGlass.deep),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
                      Text('${d.status.name} · ${d.chunksCount} chunks', style: SonaGlass.body(size: 10)),
                    ])),
                    GlassIconButton(icon: Icons.open_in_new_rounded, label: 'Open', onTap: () => _openDoc(d.filePath)),
                  ]),
                ),
            ],
          ]))),
        ]),
      )),
    );
  }
}

class _ResultCard extends StatefulWidget {
  const _ResultCard({required this.analysis, required this.onRetry, required this.onDelete, required this.onOpen});
  final ProjectAnalysis analysis;
  final VoidCallback onRetry, onDelete, onOpen;
  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard> {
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
        Expanded(child: Text(a.title ?? 'Design', style: SonaGlass.display(size: 14), maxLines: 2, overflow: TextOverflow.ellipsis)),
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
              ? MarkdownBody(data: content, selectable: true, shrinkWrap: true, styleSheet: MarkdownStyleSheet(p: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5), a: SonaGlass.body(size: 13, c: SonaGlass.blue, w: FontWeight.w700), listBullet: SonaGlass.body(size: 13, c: SonaGlass.deep), h2: SonaGlass.display(size: 15), h3: SonaGlass.display(size: 14)))
              : Text(content, maxLines: 4, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45))
        else
          Text(_s(context, 'Résultat vide.', 'Empty result.'), style: SonaGlass.body(size: 12.5)),
        if (content.length > 200)
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _open = !_open), child: Text(_open ? _s(context, 'Réduire', 'Collapse') : _s(context, 'Lire plus', 'Read more'), style: SonaGlass.label(size: 11.5, c: SonaGlass.blue)))),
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
