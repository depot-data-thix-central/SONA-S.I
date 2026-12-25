// SONA S.I — Fiche projet (White Frosted Glass, responsive, i18n FR/EN).
// Toute la logique métier (analyses, mémoire, docs, exécution, BP) est préservée.
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/document_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/project_header.dart';
import '../widgets/fact_card.dart';
import '../widgets/analysis_progress_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/ai_command_bar.dart';
import '../widgets/phase_switcher.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'execution/execution_dashboard_final.dart';
import 'bp_document_editor_page.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

class _Sanitizer {
  static String text(String? i, {required int maxLength}) { if (i == null) return ''; final s = i.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim(); return s.length > maxLength ? '${s.substring(0, maxLength)}…' : s; }
  static String err(Object e) { final m = e.toString().replaceFirst('Exception: ', ''); return m.length > 120 ? '${m.substring(0, 120)}…' : m; }
  static bool exists(String m) { final l = m.toLowerCase(); return l.contains('existe déjà') || l.contains('already exists'); }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding, this.margin, this.tint, this.radius = SonaGlass.rMd});
  final Widget child; final EdgeInsetsGeometry? padding, margin; final Color? tint; final double radius;
  @override
  Widget build(BuildContext context) => Padding(padding: margin ?? EdgeInsets.zero, child: GlassCard(radius: radius, padding: padding ?? const EdgeInsets.all(14), tint: tint, child: child));
}

class ProjectDetailPage extends ConsumerStatefulWidget {
  const ProjectDetailPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends ConsumerState<ProjectDetailPage> with SingleTickerProviderStateMixin {
  late TabController _tab;
  bool _sending = false, _exec = false;
  DateTime? _lastTap;
  bool _throttle() { final n = DateTime.now(); if (_lastTap != null && n.difference(_lastTap!) < const Duration(milliseconds: 400)) return false; _lastTap = n; return true; }

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
    Future.microtask(() async {
      try {
        await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
        ref.invalidate(analysesProvider); ref.invalidate(projectMemoryProvider); ref.invalidate(documentsProvider);
        await Future.wait([ref.read(analysesProvider.notifier).refresh(), ref.read(projectMemoryProvider.notifier).refresh(), ref.read(documentsProvider.notifier).refresh()]);
      } catch (_) {}
    });
  }

  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  String _idea(ThixProject p) => [ _Sanitizer.text(p.name, maxLength: 200), if (p.summary != null && p.summary!.trim().isNotEmpty) _Sanitizer.text(p.summary!, maxLength: 2000) ].where((e) => e.trim().isNotEmpty).join('\n');
  void _started(String m) { if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating)); _tab.animateTo(1); }
  void _showError(Object e) { if (!mounted) return; final m = _Sanitizer.err(e); final ex = _Sanitizer.exists(m); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: ex ? SonaGlass.warn : SonaGlass.danger, behavior: SnackBarBehavior.floating)); if (ex) _tab.animateTo(1); }

  Future<void> _startMarket() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startMarketAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse de marché lancée', 'Market analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startLegal() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse juridique lancée', 'Legal analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startCompetitor() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse concurrence lancée', 'Competitor analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startFinance() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _idea(p)); _started(_s(context, 'Analyse financière lancée', 'Finance analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startBusinessPlan() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.mediumImpact(); final cfg = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode); if (cfg == null || !mounted) return; try { await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(ideaDescription: _idea(p)); _started(_s(context, 'Génération du business plan lancée', 'Business plan generation started')); } catch (e) { _showError(e); } }

  Future<void> _handleAiCommand(String text) async {
    final l = text.toLowerCase().trim(); if (l.isEmpty) return;
    if (l.contains('marché') || l.contains('market') || l.contains('étude') || l.contains('etude')) return _startMarket();
    if (l.contains('réglement') || l.contains('reglement') || l.contains('legal') || l.contains('loi') || l.contains('fiscal')) return _startLegal();
    if (l.contains('concurrent') || l.contains('competitor')) return _startCompetitor();
    if (l.contains('business plan') || l.contains('businessplan') || l.contains('dossier final')) return _startBusinessPlan();
    await _sendToChat(text);
  }

  Future<void> _sendToChat(String text) async {
    setState(() => _sending = true);
    try { await ref.read(chatProvider.notifier).sendMessage(text); if (mounted) context.push(ThixIARoutes.chatPath(widget.projectCode)); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Erreur chat : ${_Sanitizer.err(e)}', 'Chat error: ${_Sanitizer.err(e)}')), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating)); }
    finally { if (mounted) setState(() => _sending = false); }
  }

  Future<void> _confirmDelete() async {
    if (!_throttle()) return;
    final code = _Sanitizer.text(widget.projectCode, maxLength: 24);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rLg)),
      title: Text(_s(ctx, 'Supprimer le projet ?', 'Delete project?'), style: SonaGlass.display(size: 16)),
      content: Text(_s(ctx, 'Le projet $code et ses données seront supprimés.', 'Project $code and its data will be deleted.'), style: SonaGlass.body()),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_s(ctx, 'Annuler', 'Cancel'), style: SonaGlass.label(c: SonaGlass.soft))), TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_s(ctx, 'Supprimer', 'Delete'), style: SonaGlass.label(c: SonaGlass.danger)))],
    ));
    if (ok == true && mounted) {
      try { await ref.read(projectServiceProvider).deleteProject(widget.projectCode); if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Projet supprimé', 'Project deleted')), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating)); context.go(ThixIARoutes.projects); } }
      catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Suppression impossible : ${_Sanitizer.err(e)}', 'Could not delete: ${_Sanitizer.err(e)}')), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating)); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeProjectProvider);
    return active.when(
      loading: () => const Scaffold(backgroundColor: SonaGlass.bg, body: Center(child: CircularProgressIndicator(color: SonaGlass.deep))),
      error: (e, _) => Scaffold(backgroundColor: SonaGlass.bg, appBar: _bar(context), body: Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Impossible de charger le projet', 'Could not load project'), subtitle: _Sanitizer.err(e), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(activeProjectProvider.notifier).setActive(widget.projectCode)))),
      data: (p) => p == null
          ? Scaffold(backgroundColor: SonaGlass.bg, appBar: _bar(context), body: Center(child: EmptyGlass(icon: Icons.search_off_rounded, title: _s(context, 'Projet introuvable', 'Project not found'), actionLabel: _s(context, 'Mes projets', 'My projects'), onAction: () => context.go(ThixIARoutes.projects))))
          : _content(context, p),
    );
  }

  AppBar _bar(BuildContext context) => AppBar(backgroundColor: Colors.transparent, elevation: 0, leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep), onPressed: () => context.go(ThixIARoutes.projects)), title: Text(_Sanitizer.text(widget.projectCode, maxLength: 24), style: SonaGlass.display(size: 14)));

  Widget _content(BuildContext context, ThixProject p) {
    final w = MediaQuery.of(context).width;
    final maxW = w >= 1024 ? 1080.0 : (w >= 600 ? 820.0 : w);
    return Scaffold(
      backgroundColor: SonaGlass.bg,
      body: SonaScene(child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverAppBar(
            pinned: true, backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0, toolbarHeight: 52, titleSpacing: 0,
            flexibleSpace: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(color: Colors.white.withValues(alpha: 0.8)))),
            leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, size: 20, color: SonaGlass.deep), onPressed: () => context.go(ThixIARoutes.projects)),
            title: Row(children: [Container(width: 28, height: 28, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.folder_rounded, size: 16, color: SonaGlass.deep)), const SizedBox(width: 8), Flexible(child: Text(_Sanitizer.text(p.projectCode, maxLength: 24), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5)))]),
            actions: [
              IconButton(tooltip: _s(context, 'Documents', 'Documents'), onPressed: () => context.push(ThixIARoutes.documentsPath(widget.projectCode)), icon: const Icon(Icons.folder_open_rounded, size: 21, color: SonaGlass.soft)),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 21, color: SonaGlass.deep), color: Colors.white, surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: SonaGlass.line)),
                onSelected: (v) async { if (v == 'market') await _startMarket(); if (v == 'legal') await _startLegal(); if (v == 'competitor') await _startCompetitor(); if (v == 'finance') await _startFinance(); if (v == 'business_plan') await _startBusinessPlan(); if (v == 'delete') await _confirmDelete(); },
                itemBuilder: (_) => [
                  _item('market', Icons.query_stats_rounded, _s(context, 'Analyse de marché', 'Market analysis'), SonaGlass.blue),
                  _item('legal', Icons.gavel_rounded, _s(context, 'Analyse juridique', 'Legal analysis'), SonaGlass.gold),
                  _item('competitor', Icons.groups_rounded, _s(context, 'Concurrence', 'Competitors'), SonaGlass.blue),
                  _item('finance', Icons.payments_rounded, 'Finance', SonaGlass.success),
                  _item('business_plan', Icons.description_rounded, 'Business plan', SonaGlass.deep),
                  const PopupMenuDivider(),
                  _item('delete', Icons.delete_outline_rounded, _s(context, 'Supprimer', 'Delete'), SonaGlass.danger, destructive: true),
                ],
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(preferredSize: Size.fromHeight(_exec ? 64 : 112), child: Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), border: const Border(bottom: BorderSide(color: SonaGlass.line))), child: Column(mainAxisSize: MainAxisSize.min, children: [
              PhaseSwitcher(isExecutionMode: _exec, onModeChanged: (v) { HapticFeedback.lightImpact(); setState(() => _exec = v); }),
              if (!_exec) TabBar(controller: _tab, labelColor: SonaGlass.deep, unselectedLabelColor: SonaGlass.soft, indicatorColor: SonaGlass.deep, indicatorWeight: 3, dividerColor: Colors.transparent, labelStyle: SonaGlass.label(size: 12.5, w: FontWeight.w800, c: SonaGlass.deep), unselectedLabelStyle: SonaGlass.label(size: 12.5, c: SonaGlass.soft), isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: _s(context, 'Aperçu', 'Overview'), height: 38), Tab(text: _s(context, 'Analyses', 'Analyses'), height: 38), Tab(text: _s(context, 'Mémoire', 'Memory'), height: 38), Tab(text: _s(context, 'Documents', 'Docs'), height: 38)]),
            ]))),
          ),
          if (!_exec) SliverToBoxAdapter(child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: ProjectHeader(project: p, progress: p.progress)))),
        ],
        body: _exec
            ? ExecutionDashboardFinal(projectCode: widget.projectCode, projectName: _Sanitizer.text(p.name, maxLength: 60))
            : Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: TabBarView(controller: _tab, children: [
                _OverviewTab(project: p), _AnalysesTab(projectCode: widget.projectCode), _MemoryTab(projectCode: widget.projectCode), _DocsTab(projectCode: widget.projectCode),
              ]))),
      )),
      bottomNavigationBar: _exec ? null : Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), border: const Border(top: BorderSide(color: SonaGlass.line))), child: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: AiCommandBar(onSubmit: _handleAiCommand, hintText: _s(context, 'Demandez à Sona sur ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…', 'Ask Sona about ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…'), isLoading: _sending)))),
    );
  }

  PopupMenuItem<String> _item(String v, IconData i, String l, Color t, {bool destructive = false}) => PopupMenuItem<String>(value: v, height: 42, child: Row(children: [Container(width: 26, height: 26, decoration: BoxDecoration(color: t.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Icon(i, size: 15, color: t)), const SizedBox(width: 10), Text(l, style: SonaGlass.label(size: 12.5, c: destructive ? SonaGlass.danger : SonaGlass.ink))]));
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.project});
  final ThixProject project;
  Widget _chip(IconData i, String t, Color c) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 12, color: c), const SizedBox(width: 4), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 11, c: c)))]));
  Widget _stat(IconData i, Color c, String v, String l) => Expanded(child: _Card(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), child: Row(children: [Container(width: 30, height: 30, decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)), child: Icon(i, size: 16, color: c)), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: SonaGlass.display(size: 16)), Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 9.5))]))])));
  @override
  Widget build(BuildContext context) {
    final city = project.city != null && project.city!.trim().isNotEmpty ? _Sanitizer.text(project.city, maxLength: 30) : null;
    final pct = (project.progress.clamp(0.0, 1.0) * 100).round();
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), children: [
      Row(children: [_stat(Icons.insights_rounded, SonaGlass.deep, '${project.analysesCount}', _s(context, 'Analyses', 'Analyses')), const SizedBox(width: 8), _stat(Icons.description_rounded, SonaGlass.blue, '${project.documentsCount}', _s(context, 'Documents', 'Docs')), const SizedBox(width: 8), _stat(Icons.donut_large_rounded, SonaGlass.success, '$pct%', _s(context, 'Progression', 'Progress'))]),
      const SizedBox(height: 12),
      _Card(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_Sanitizer.text(project.name, maxLength: 60), style: SonaGlass.display(size: 17)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [_chip(Icons.category_rounded, _Sanitizer.text(project.sector, maxLength: 40), SonaGlass.deep), _chip(Icons.public_rounded, _Sanitizer.text(project.country, maxLength: 30), SonaGlass.blue), if (city != null) _chip(Icons.location_on_outlined, city, SonaGlass.soft)]),
        if (project.summary != null && project.summary!.isNotEmpty) ...[const SizedBox(height: 14), Text(_s(context, 'Résumé', 'Summary'), style: SonaGlass.display(size: 12.5)), const SizedBox(height: 5), Text(_Sanitizer.text(project.summary, maxLength: 2000), style: SonaGlass.body(size: 12.5, h: 1.45))],
        const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: SonaGlass.line, height: 1)),
        Text('${_s(context, 'Progression', 'Progress')} $pct%', style: SonaGlass.display(size: 12.5)),
        const SizedBox(height: 8),
        GlassProgress(value: project.progress),
      ])),
    ]);
  }
}

class _AnalysesTab extends ConsumerWidget {
  const _AnalysesTab({required this.projectCode});
  final String projectCode;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(analysesProvider).when(
        loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
        error: (e, _) => Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur analyses', 'Analyses error'), subtitle: _Sanitizer.err(e), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(analysesProvider.notifier).refresh())),
        data: (a) => a.isEmpty
            ? ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 100), children: [EmptyAnalyses(onStart: () => context.push(ThixIARoutes.analysisPath(projectCode)))])
            : ListView.builder(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), itemCount: a.length, itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(bottom: 10), child: AnalysisProgressWidget(analysis: a[i]))),
      );
}

class _MemoryTab extends ConsumerStatefulWidget {
  const _MemoryTab({required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<_MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends ConsumerState<_MemoryTab> {
  bool _gen = false;
  Future<void> _generate() async {
    final p = ref.read(activeProjectProvider).value; final mem = ref.read(projectMemoryProvider).value; final analyses = ref.read(analysesProvider).value ?? [];
    if (p == null || mem == null) return;
    if (analyses.where((a) => a.isCompleted).isEmpty && mem.facts.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Lancez d\'abord une analyse', 'Run an analysis first')), backgroundColor: SonaGlass.warn, behavior: SnackBarBehavior.floating)); return; }
    final cfg = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode); if (cfg == null || !mounted) return;
    setState(() => _gen = true);
    try { await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(ideaDescription: [p.name, p.summary ?? ''].join('\n')); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Génération du business plan lancée', 'Business plan generation started')), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating)); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Erreur : ${_Sanitizer.err(e)}', 'Error: ${_Sanitizer.err(e)}')), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating)); }
    finally { if (mounted) setState(() => _gen = false); }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectMemoryProvider);
    final completed = (ref.watch(analysesProvider).value ?? []).where((a) => a.isCompleted).length;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
      error: (e, _) => Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur mémoire', 'Memory error'), subtitle: _Sanitizer.err(e), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(projectMemoryProvider.notifier).refresh())),
      data: (mem) {
        final facts = mem?.facts ?? [];
        return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 120), children: [
          _Card(tint: SonaGlass.deep, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.auto_awesome_rounded, color: SonaGlass.deep, size: 20)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(context, 'Dossier final', 'Final dossier'), style: SonaGlass.display(size: 14.5)), Text('$completed ${_s(context, 'analyses', 'analyses')} • ${facts.length} ${_s(context, 'faits', 'facts')}', style: SonaGlass.body(size: 11.5))]))]),
            const SizedBox(height: 14),
            GlassButton(expanded: true, icon: Icons.rocket_launch_rounded, label: _gen ? _s(context, 'Génération…', 'Generating…') : _s(context, 'Générer le business plan', 'Generate business plan'), onTap: _gen ? null : _generate),
          ])),
          const SizedBox(height: 18),
          if (facts.isEmpty) const EmptyFacts() else ...[
            Text('${_s(context, 'Faits en mémoire', 'Facts in memory')} (${facts.length})', style: SonaGlass.display(size: 14)),
            const SizedBox(height: 10),
            ...facts.map((f) => Padding(padding: const EdgeInsets.only(bottom: 8), child: FactCard(fact: f))),
          ],
        ]);
      },
    );
  }
}

class _DocsTab extends ConsumerWidget {
  const _DocsTab({required this.projectCode});
  final String projectCode;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(documentsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
        error: (e, _) => Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur documents', 'Documents error'), subtitle: _Sanitizer.err(e), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(documentsProvider.notifier).refresh())),
        data: (docs) => ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), children: [
          GlassCard(radius: SonaGlass.rMd, onTap: () { HapticFeedback.selectionClick(); Navigator.of(context).push(MaterialPageRoute(builder: (_) => BpDocumentEditorPage(projectCode: projectCode))); }, child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.menu_book_rounded, color: SonaGlass.deep, size: 21)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(context, 'Document Business Plan', 'Business Plan document'), style: SonaGlass.display(size: 13.5)), Text(_s(context, 'Ouvrir et modifier', 'Open and edit'), style: SonaGlass.body(size: 11.5))])),
            const Icon(Icons.chevron_right_rounded, color: SonaGlass.deep, size: 22),
          ])),
          const SizedBox(height: 18),
          if (docs.isEmpty) EmptyGlass(icon: Icons.folder_open_rounded, title: _s(context, 'Aucun autre document', 'No other documents'))
          else ...List.generate(docs.length, (i) => _Card(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), child: Row(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.description_outlined, color: SonaGlass.soft, size: 18)), const SizedBox(width: 10), Text('${_s(context, 'Document', 'Document')} ${i + 1}', style: SonaGlass.display(size: 13))]))),
        ]),
      );
}
