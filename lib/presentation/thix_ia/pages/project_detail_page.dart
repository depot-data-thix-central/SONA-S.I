// SONA S.I — Fiche projet (White Frosted Glass, responsive, i18n FR/EN).
// Toute la logique métier (analyses, mémoire, docs, exécution, BP) est préservée.
// Les 6 widgets cassés (project_header, fact_card, analysis_progress_widget,
// empty_state_widget, ai_command_bar, phase_switcher) sont remplacés par des
// composants inline premium → fichier autonome.
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../models/project_memory.dart';
import '../models/document.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/document_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'execution/execution_dashboard_final.dart';
import 'bp_document_editor_page.dart';
import 'documents_page.dart';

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

  String _idea(ThixProject p) => [_Sanitizer.text(p.name, maxLength: 200), if (p.summary != null && p.summary!.trim().isNotEmpty) _Sanitizer.text(p.summary!, maxLength: 2000)].where((e) => e.trim().isNotEmpty).join('\n');
  void _started(String m) { if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating)); _tab.animateTo(1); }
  void _showError(Object e) { if (!mounted) return; final m = _Sanitizer.err(e); final ex = _Sanitizer.exists(m); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: ex ? SonaGlass.warn : SonaGlass.danger, behavior: SnackBarBehavior.floating)); if (ex) _tab.animateTo(1); }

  Future<void> _startMarket() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startMarketAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse de marché lancée', 'Market analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startLegal() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse juridique lancée', 'Legal analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startCompetitor() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p)); _started(_s(context, 'Analyse concurrence lancée', 'Competitor analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startFinance() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.selectionClick(); try { await ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _idea(p)); _started(_s(context, 'Analyse financière lancée', 'Finance analysis started')); } catch (e) { _showError(e); } }
  Future<void> _startBusinessPlan() async { if (!_throttle()) return; final p = ref.read(activeProjectProvider).value; if (p == null) return; HapticFeedback.mediumImpact(); final cfg = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode); if (cfg == null || !mounted) return; try { await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(ideaDescription: _idea(p)); _started(_s(context, 'Génération du business plan lancée', 'Business plan generation started')); } catch (e) { _showError(e); } }

  Future<void> _retry(ProjectAnalysis a) async {
    switch (a.type) {
      case 'market': return _startMarket();
      case 'legal': return _startLegal();
      case 'competitor': return _startCompetitor();
      case 'finance': return _startFinance();
      case 'business_plan': return _startBusinessPlan();
      default: return _startMarket();
    }
  }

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
    final w = MediaQuery.sizeOf(context).width;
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
              _PhaseSwitcher(isExecutionMode: _exec, onModeChanged: (v) { HapticFeedback.lightImpact(); setState(() => _exec = v); }),
              if (!_exec) TabBar(controller: _tab, labelColor: SonaGlass.deep, unselectedLabelColor: SonaGlass.soft, indicatorColor: SonaGlass.deep, indicatorWeight: 3, dividerColor: Colors.transparent, labelStyle: SonaGlass.label(size: 12.5, w: FontWeight.w800, c: SonaGlass.deep), unselectedLabelStyle: SonaGlass.label(size: 12.5, c: SonaGlass.soft), isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: _s(context, 'Aperçu', 'Overview'), height: 38), Tab(text: _s(context, 'Analyses', 'Analyses'), height: 38), Tab(text: _s(context, 'Mémoire', 'Memory'), height: 38), Tab(text: _s(context, 'Documents', 'Docs'), height: 38)]),
            ]))),
          ),
          if (!_exec) SliverToBoxAdapter(child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: _ProjectHeader(project: p)))),
        ],
        body: _exec
            ? ExecutionDashboardFinal(projectCode: widget.projectCode, projectName: _Sanitizer.text(p.name, maxLength: 60))
            : Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: TabBarView(controller: _tab, children: [
                _OverviewTab(project: p),
                _AnalysesTab(projectCode: widget.projectCode, onRetry: _retry),
                _MemoryTab(projectCode: widget.projectCode),
                _DocsTab(projectCode: widget.projectCode),
              ]))),
      )),
      bottomNavigationBar: _exec ? null : Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), border: const Border(top: BorderSide(color: SonaGlass.line))), child: SafeArea(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: _AiCommandBar(onSubmit: _handleAiCommand, hintText: _s(context, 'Demandez à Sona sur ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…', 'Ask Sona about ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…'), isLoading: _sending)))),
    );
  }

  PopupMenuItem<String> _item(String v, IconData i, String l, Color t, {bool destructive = false}) => PopupMenuItem<String>(value: v, height: 42, child: Row(children: [Container(width: 26, height: 26, decoration: BoxDecoration(color: t.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Icon(i, size: 15, color: t)), const SizedBox(width: 10), Text(l, style: SonaGlass.label(size: 12.5, c: destructive ? SonaGlass.danger : SonaGlass.ink))]));
}

// ── Widgets inline (remplacent les 6 widgets cassés) ──────────────────────

class _PhaseSwitcher extends StatelessWidget {
  const _PhaseSwitcher({required this.isExecutionMode, required this.onModeChanged});
  final bool isExecutionMode;
  final ValueChanged<bool> onModeChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            _seg(context, Icons.insights_rounded, _s(context, 'Analyser', 'Analyze'), !isExecutionMode, () => onModeChanged(false)),
            _seg(context, Icons.rocket_launch_rounded, _s(context, 'Exécuter', 'Execute'), isExecutionMode, () => onModeChanged(true)),
          ]),
        ),
      );
  Widget _seg(BuildContext c, IconData i, String l, bool sel, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: sel ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(10), boxShadow: sel ? SonaGlass.shadow(0.06) : null),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(i, size: 15, color: sel ? SonaGlass.deep : SonaGlass.soft), const SizedBox(width: 6), Text(l, style: SonaGlass.label(size: 12, c: sel ? SonaGlass.deep : SonaGlass.soft, w: FontWeight.w800))]),
          ),
        ),
      );
}

class _ProjectHeader extends StatelessWidget {
  const _ProjectHeader({required this.project});
  final ThixProject project;
  @override
  Widget build(BuildContext context) {
    final p = project;
    final pct = (p.progress.clamp(0.0, 1.0) * 100).round();
    final statusColor = p.isActive ? SonaGlass.success : (p.isArchived ? SonaGlass.soft : SonaGlass.warn);
    final statusLabel = p.isActive ? _s(context, 'Actif', 'Active') : (p.isArchived ? _s(context, 'Archivé', 'Archived') : _s(context, 'Brouillon', 'Draft'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: _Card(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.folder_rounded, color: Colors.white, size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_Sanitizer.text(p.name, maxLength: 60), maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 17)),
            const SizedBox(height: 3),
            Text(_Sanitizer.text(p.projectCode, maxLength: 24), style: SonaGlass.body(size: 11)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Text(statusLabel, style: SonaGlass.label(size: 10, c: statusColor, w: FontWeight.w800))),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _chip(Icons.category_rounded, _Sanitizer.text(p.sector, maxLength: 40), SonaGlass.deep),
          _chip(Icons.public_rounded, _Sanitizer.text(p.country, maxLength: 30), SonaGlass.blue),
          if (p.city != null && p.city!.trim().isNotEmpty) _chip(Icons.location_on_outlined, _Sanitizer.text(p.city, maxLength: 30), SonaGlass.soft),
        ]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: GlassProgress(value: p.progress)), const SizedBox(width: 8), Text('$pct%', style: SonaGlass.label(size: 11, c: SonaGlass.ink))]),
      ])),
    );
  }
  Widget _chip(IconData i, String t, Color c) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 12, color: c), const SizedBox(width: 4), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 11, c: c)))]));
}

class _AiCommandBar extends StatefulWidget {
  const _AiCommandBar({required this.onSubmit, required this.hintText, required this.isLoading});
  final ValueChanged<String> onSubmit;
  final String hintText;
  final bool isLoading;
  @override
  State<_AiCommandBar> createState() => _AiCommandBarState();
}

class _AiCommandBarState extends State<_AiCommandBar> {
  final _c = TextEditingController();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  void _send() { final t = _c.text.trim(); if (t.isEmpty || widget.isLoading) return; _c.clear(); widget.onSubmit(t); }
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(22), border: Border.all(color: SonaGlass.line)),
          child: TextField(controller: _c, minLines: 1, maxLines: 4, textInputAction: TextInputAction.send, onSubmitted: (_) => _send(),
            style: SonaGlass.body(size: 13.5, c: SonaGlass.ink),
            decoration: InputDecoration(hintText: widget.hintText, hintStyle: SonaGlass.body(size: 12.5), border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 11))),
        )),
        const SizedBox(width: 8),
        Semantics(button: true, label: _s(context, 'Envoyer', 'Send'),
          child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(22), onTap: widget.isLoading ? null : _send,
            child: Container(width: 44, height: 44, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), shape: BoxShape.circle, boxShadow: SonaGlass.shadow(0.14)),
              child: widget.isLoading ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20))))),
      ]);
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact});
  final ProjectFact fact;
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (fact.type) {
      'fact' => (_s(context, 'Fait', 'Fact'), SonaGlass.success),
      'estimation' => (_s(context, 'Estimation', 'Estimation'), SonaGlass.warn),
      'hypothesis' => (_s(context, 'Hypothèse', 'Hypothesis'), SonaGlass.blue),
      _ => (_s(context, 'Note', 'Note'), SonaGlass.soft),
    };
    final src = fact.sourceUrl ?? fact.sourceName;
    return _Card(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)), child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800))),
        const Spacer(),
        Text('${(fact.confidence * 100).round()} %', style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
      ]),
      const SizedBox(height: 8),
      Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45)),
      if (src != null && src.isNotEmpty) ...[
        const SizedBox(height: 8),
        InkWell(onTap: () async { final u = Uri.tryParse(src); if (u != null && (u.scheme == 'https' || u.scheme == 'http')) { try { await launchUrl(u, mode: LaunchMode.externalApplication); } catch (_) {} } },
          child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue), const SizedBox(width: 5), Flexible(child: Text(fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10.5, c: SonaGlass.blue)))])),
      ],
    ]));
  }
}

// ── Onglets ───────────────────────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.project});
  final ThixProject project;
  Widget _stat(IconData i, Color c, String v, String l) => Expanded(child: _Card(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), child: Row(children: [Container(width: 30, height: 30, decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)), child: Icon(i, size: 16, color: c)), const SizedBox(width: 8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: SonaGlass.display(size: 16)), Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 9.5))]))])));
  @override
  Widget build(BuildContext context) {
    final p = project;
    final pct = (p.progress.clamp(0.0, 1.0) * 100).round();
    final code = p.projectCode;
    final modules = <(IconData, String, String, Color)>[
      (Icons.query_stats_rounded, _s(context, 'Marché', 'Market'), ThixIARoutes.marketPath(code), SonaGlass.blue),
      (Icons.payments_rounded, 'Finance', ThixIARoutes.financePath(code), SonaGlass.success),
      (Icons.gavel_rounded, _s(context, 'Juridique', 'Legal'), ThixIARoutes.legalPath(code), SonaGlass.gold),
      (Icons.description_rounded, 'Business', ThixIARoutes.businessPath(code), SonaGlass.deep),
      (Icons.travel_explore_rounded, _s(context, 'Recherche', 'Research'), ThixIARoutes.researchPath(code), SonaGlass.blue),
      (Icons.forum_rounded, 'Copilot', ThixIARoutes.chatPath(code), SonaGlass.deep),
      (Icons.folder_open_rounded, _s(context, 'Documents', 'Docs'), ThixIARoutes.documentsPath(code), SonaGlass.soft),
      (Icons.picture_as_pdf_rounded, _s(context, 'Rapports', 'Reports'), ThixIARoutes.reportsPath(code), SonaGlass.danger),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), children: [
      Row(children: [_stat(Icons.insights_rounded, SonaGlass.deep, '${p.analysesCount}', _s(context, 'Analyses', 'Analyses')), const SizedBox(width: 8), _stat(Icons.description_rounded, SonaGlass.blue, '${p.documentsCount}', _s(context, 'Documents', 'Docs')), const SizedBox(width: 8), _stat(Icons.donut_large_rounded, SonaGlass.success, '$pct%', _s(context, 'Progression', 'Progress'))]),
      const SizedBox(height: 12),
      _Card(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_Sanitizer.text(p.name, maxLength: 60), style: SonaGlass.display(size: 17)),
        if (p.summary != null && p.summary!.isNotEmpty) ...[const SizedBox(height: 10), Text(_s(context, 'Résumé', 'Summary'), style: SonaGlass.display(size: 12.5)), const SizedBox(height: 5), Text(_Sanitizer.text(p.summary, maxLength: 2000), style: SonaGlass.body(size: 12.5, h: 1.45))],
        if (p.tags.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 6, runSpacing: 6, children: [for (final t in p.tags.take(8)) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(8)), child: Text('#${_Sanitizer.text(t, maxLength: 24)}', style: SonaGlass.label(size: 10, c: SonaGlass.deep)))])],
        const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: SonaGlass.line, height: 1)),
        Text('${_s(context, 'Progression', 'Progress')} $pct%', style: SonaGlass.display(size: 12.5)),
        const SizedBox(height: 8),
        GlassProgress(value: p.progress),
        const SizedBox(height: 8),
        Text('${_s(context, 'Créé le', 'Created')} ${DateFormat('dd/MM/yyyy').format(p.createdAt)} · ${_s(context, 'mis à jour', 'updated')} ${DateFormat('dd/MM/yyyy').format(p.updatedAt)}', style: SonaGlass.body(size: 10.5)),
      ])),
      const SizedBox(height: 16),
      Text(_s(context, 'Accès aux modules', 'Module access'), style: SonaGlass.display(size: 14)),
      const SizedBox(height: 10),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.6, children: [
        for (final (icon, label, route, color) in modules)
          GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), onTap: () { HapticFeedback.selectionClick(); context.push(route); },
            child: Row(children: [Container(width: 30, height: 30, decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 16, color: color)), const SizedBox(width: 9), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 12, c: SonaGlass.ink))), const Icon(Icons.chevron_right_rounded, size: 17, color: SonaGlass.soft)])),
      ]),
    ]);
  }
}

class _AnalysesTab extends ConsumerWidget {
  const _AnalysesTab({required this.projectCode, required this.onRetry});
  final String projectCode;
  final Future<void> Function(ProjectAnalysis) onRetry;
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(analysesProvider).when(
        loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
        error: (e, _) => Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur analyses', 'Analyses error'), subtitle: _Sanitizer.err(e), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: () => ref.read(analysesProvider.notifier).refresh())),
        data: (a) => a.isEmpty
            ? ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 100), children: [EmptyGlass(icon: Icons.insights_rounded, title: _s(context, 'Aucune analyse', 'No analyses'), subtitle: _s(context, 'Lancez une analyse pour démarrer.', 'Run an analysis to begin.'), actionLabel: _s(context, 'Lancer', 'Start'), onAction: () => context.push(ThixIARoutes.analysisPath(projectCode)))])
            : ListView.builder(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), itemCount: a.length, itemBuilder: (_, i) {
                final x = a[i];
                return Padding(padding: const EdgeInsets.only(bottom: 10), child: _AnalysisTile(
                  analysis: x,
                  onRetry: () => onRetry(x),
                  onCancel: () async { try { await ref.read(analysesProvider.notifier).cancelAnalysis(x.id); } catch (_) {} },
                  onDelete: () async { try { await ref.read(analysesProvider.notifier).deleteAnalysis(x.id); } catch (_) {} },
                ));
              }),
      );
}

class _AnalysisTile extends StatefulWidget {
  const _AnalysisTile({required this.analysis, required this.onRetry, required this.onCancel, required this.onDelete});
  final ProjectAnalysis analysis;
  final VoidCallback onRetry, onCancel, onDelete;
  @override
  State<_AnalysisTile> createState() => _AnalysisTileState();
}

class _AnalysisTileState extends State<_AnalysisTile> {
  bool _open = false;
  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;
  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success),
      AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running'), SonaGlass.blue),
      AnalysisStatus.failed => (_s(context, 'Échec', 'Failed'), SonaGlass.danger),
      AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled'), SonaGlass.soft),
    };
    final content = a.resultJson?['content']?.toString() ?? a.summary ?? '';
    final conf = _norm(a.confidence);
    return _Card(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(a.title ?? a.type, maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 14))),
        const SizedBox(width: 8),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)), child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800))),
      ]),
      if (a.createdAt != null) ...[const SizedBox(height: 4), Text(DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!), style: SonaGlass.body(size: 10))],
      const SizedBox(height: 10),
      if (a.isRunning) ...[
        GlassProgress(value: a.progress <= 0 ? 0.04 : _norm(a.progress)),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: Text(_s(context, 'Génération en cours…', 'Generating…'), style: SonaGlass.body(size: 12))), TextButton(onPressed: widget.onCancel, child: Text(_s(context, 'Annuler', 'Cancel'), style: SonaGlass.label(size: 11.5, c: SonaGlass.danger)))]),
      ] else if (a.isFailed || a.status == AnalysisStatus.cancelled) ...[
        Text(content.isEmpty ? _s(context, 'Aucun résultat. Réessayez.', 'No result. Retry.') : content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        const SizedBox(height: 10),
        GlassButton(label: _s(context, 'Réessayer', 'Retry'), icon: Icons.replay_rounded, onTap: widget.onRetry),
      ] else ...[
        if (content.isNotEmpty)
          _open
              ? MarkdownBody(data: content, selectable: true, shrinkWrap: true, styleSheet: MarkdownStyleSheet(p: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5), a: SonaGlass.body(size: 13, c: SonaGlass.blue, w: FontWeight.w700), listBullet: SonaGlass.body(size: 13, c: SonaGlass.deep)))
              : Text(content, maxLines: 3, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45))
        else
          Text(_s(context, 'Résultat vide.', 'Empty result.'), style: SonaGlass.body(size: 12.5)),
        if (content.length > 160)
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _open = !_open), child: Text(_open ? _s(context, 'Réduire', 'Collapse') : _s(context, 'Lire plus', 'Read more'), style: SonaGlass.label(size: 11.5, c: SonaGlass.blue)))),
        const SizedBox(height: 8),
        Row(children: [Expanded(child: GlassProgress(value: conf, height: 5)), const SizedBox(width: 10), Text('${_s(context, 'Confiance', 'Confidence')} ${(conf * 100).round()} %', style: SonaGlass.label(size: 9.5, c: SonaGlass.soft))]),
        const SizedBox(height: 10),
        Row(children: [
          GlassChip(icon: Icons.copy_rounded, label: _s(context, 'Copier', 'Copy'), onTap: () { Clipboard.setData(ClipboardData(text: content)); HapticFeedback.selectionClick(); }),
          const SizedBox(width: 8),
          GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: widget.onDelete),
        ]),
      ],
    ]));
  }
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
        final questions = mem?.openQuestions ?? [];
        return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 120), children: [
          _Card(tint: SonaGlass.deep, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Container(width: 38, height: 38, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.auto_awesome_rounded, color: SonaGlass.deep, size: 20)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(context, 'Dossier final', 'Final dossier'), style: SonaGlass.display(size: 14.5)), Text('$completed ${_s(context, 'analyses', 'analyses')} • ${facts.length} ${_s(context, 'faits', 'facts')}', style: SonaGlass.body(size: 11.5))]))]),
            const SizedBox(height: 14),
            GlassButton(expanded: true, icon: Icons.rocket_launch_rounded, label: _gen ? _s(context, 'Génération…', 'Generating…') : _s(context, 'Générer le business plan', 'Generate business plan'), onTap: _gen ? null : _generate),
          ])),
          const SizedBox(height: 18),
          if (facts.isEmpty)
            EmptyGlass(icon: Icons.psychology_outlined, title: _s(context, 'Aucun fait en mémoire', 'No facts in memory'), subtitle: _s(context, 'Les analyses alimentent la mémoire projet.', 'Analyses feed the project memory.'))
          else ...[
            Text('${_s(context, 'Faits en mémoire', 'Facts in memory')} (${facts.length})', style: SonaGlass.display(size: 14)),
            const SizedBox(height: 10),
            ...facts.map((f) => Padding(padding: const EdgeInsets.only(bottom: 8), child: _FactTile(fact: f))),
          ],
          if (questions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(_s(context, 'Questions ouvertes', 'Open questions'), style: SonaGlass.display(size: 14)),
            const SizedBox(height: 10),
            _Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final q in questions.take(6)) Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.help_outline_rounded, size: 15, color: SonaGlass.blue), const SizedBox(width: 6), Expanded(child: Text(q, style: SonaGlass.body(size: 12, c: SonaGlass.ink)))]))])),
          ],
        ]);
      },
    );
  }
}

class _DocsTab extends ConsumerWidget {
  const _DocsTab({required this.projectCode});
  final String projectCode;
  Future<void> _open(BuildContext context, WidgetRef ref, ProjectDocument d) async {
    try {
      final url = await ref.read(supabaseClientProvider).storage.from('thix-documents').createSignedUrl(d.filePath, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Ouverture impossible : ${_Sanitizer.err(e)}', 'Could not open: ${_Sanitizer.err(e)}')), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating));
    }
  }
  String _size(int b) => b >= 1024 * 1024 ? '${(b / 1048576).toStringAsFixed(1)} Mo' : '${(b / 1024).toStringAsFixed(1)} Ko';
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
          const SizedBox(height: 12),
          GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), onTap: () { HapticFeedback.selectionClick(); Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentsPage(projectCode: projectCode))); }, child: Row(children: [
            const Icon(Icons.folder_open_rounded, size: 19, color: SonaGlass.blue),
            const SizedBox(width: 10),
            Expanded(child: Text(_s(context, 'Ouvrir le studio documents', 'Open document studio'), style: SonaGlass.label(size: 12.5, c: SonaGlass.deep))),
            const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 19),
          ])),
          const SizedBox(height: 18),
          if (docs.isEmpty)
            EmptyGlass(icon: Icons.folder_open_rounded, title: _s(context, 'Aucun autre document', 'No other documents'))
          else ...[
            Text('${_s(context, 'Documents', 'Documents')} (${docs.length})', style: SonaGlass.display(size: 14)),
            const SizedBox(height: 10),
            ...docs.map((d) => _Card(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), child: Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(10)), child: Icon(d.isPdf ? Icons.picture_as_pdf_rounded : Icons.description_outlined, color: SonaGlass.soft, size: 18)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_Sanitizer.text(d.fileName, maxLength: 50), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 12.5)),
                Text('${_size(d.fileSize)} · ${d.status.name}', style: SonaGlass.body(size: 10)),
              ])),
              GlassIconButton(icon: Icons.open_in_new_rounded, label: _s(context, 'Ouvrir', 'Open'), onTap: () => _open(context, ref, d)),
            ]))),
          ],
        ]),
      );
}
