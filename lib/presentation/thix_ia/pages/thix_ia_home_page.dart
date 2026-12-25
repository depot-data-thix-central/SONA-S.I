// SONA S.I — Command Center (White Frosted Glass).
// Tableau de bord : accueil, KPI, prochaine décision, modules, projets récents.
//
// Logique métier préservée : actions rapides (marché/finance/juridique/idée),
// sélecteur de projet, alertes, KPI, carte décision, modules, dock, profil.
// Amélioration majeure : le filtre « mes projets » utilise désormais ThixProject.ownerId
// (champ réel du modèle) au lieu du brute-force 5 tables × 9 colonnes. Repli RLS
// conservé : si aucun ownerId n'est renseigné, le serveur (RLS) fait foi.
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;
bool _reduceMotion(BuildContext c) => MediaQuery.of(c).disableAnimations;

const int _kMaxName = 60, _kMaxRole = 40, _kMaxCode = 24, _kMaxSector = 40;

class _Sanitizer {
  static String text(String? i, {required int maxLength}) {
    if (i == null) return '';
    final s = i.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return s.length > maxLength ? s.substring(0, maxLength) : s;
  }
  static String err(Object e) { final m = e.toString(); return m.length > 120 ? '${m.substring(0, 120)}…' : m; }
}

/// Filtre « mes projets » propre : ownerId du modèle, repli RLS serveur.
final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final all = ref.watch(projectsProvider);
  final uid = Supabase.instance.client.auth.currentUser?.id;
  return all.when(
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
    data: (d) {
      if (uid == null) return AsyncValue.data(d);
      final hasOwnerInfo = d.any((p) => p.ownerId.isNotEmpty);
      if (!hasOwnerInfo) return AsyncValue.data(d); // RLS filtre côté serveur
      return AsyncValue.data(d.where((p) => p.ownerId == uid).toList());
    },
  );
});

enum ThixQuickAction { idea, market, businessPlan, legal }

final thixIaCurrentProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return null;
  try {
    final row = await Supabase.instance.client
        .from('profiles')
        .select('id, display_name, full_name, avatar_url, photo_url, occupation, profession, city, country, role_title')
        .eq('id', user.id).maybeSingle();
    if (row != null) return row;
  } catch (_) {}
  return {
    'id': user.id,
    'display_name': _Sanitizer.text(user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Utilisateur', maxLength: _kMaxName),
    'avatar_url': user.userMetadata?['avatar_url'],
  };
});

class ThixIaHomePage extends ConsumerStatefulWidget {
  const ThixIaHomePage({super.key});
  @override
  ConsumerState<ThixIaHomePage> createState() => _ThixIaHomePageState();
}

class _ThixIaHomePageState extends ConsumerState<ThixIaHomePage> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(projectsProvider.notifier).refresh());
  }

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  void _toast(String m, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)),
          backgroundColor: color ?? SonaGlass.deep, behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)), margin: const EdgeInsets.all(16)));
  }

  Future<void> _createDialog() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rLg)),
        title: Text(_s(context, 'Aucun projet actif', 'No active project'), style: SonaGlass.display(size: 16)),
        content: Text(_s(context, 'Créez un projet avant de lancer une analyse.', 'Create a project before starting an analysis.'), style: SonaGlass.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_s(context, 'Annuler', 'Cancel'), style: SonaGlass.label(c: SonaGlass.soft))),
          GlassButton(label: _s(context, 'Créer un projet', 'Create a project'), onTap: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (go == true && mounted) context.push(ThixIARoutes.createProject);
  }

  Future<ThixProject?> _pickProject(String title) async {
    final projects = ref.read(_myProjectsProvider).valueOrNull ?? <ThixProject>[];
    if (projects.isEmpty) { await _createDialog(); return null; }
    final sel = await showModalBottomSheet<ThixProject>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (_) => _ProjectPickerSheet(projects: projects, title: title),
    );
    if (sel == null || !mounted) return null;
    await ref.read(activeProjectProvider.notifier).setActive(sel.projectCode);
    return mounted ? sel : null;
  }

  Future<void> _withProject(void Function(ThixProject) then) async {
    final sel = await _pickProject(_s(context, 'Choisir un projet', 'Select a project'));
    if (sel != null) then(sel);
  }

  Future<void> _onQuickAction(ThixQuickAction action) async {
    final sel = await _pickProject(_actionTitle(action));
    if (sel == null || !mounted) return;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const _LoadingDialog());
    try {
      final a = ref.read(analysesProvider.notifier);
      switch (action) {
        case ThixQuickAction.idea:
        case ThixQuickAction.market:
          await a.startMarketAnalysis(country: sel.country, sector: sel.sector); break;
        case ThixQuickAction.businessPlan:
          await a.startFinanceAnalysis(inputs: {'sector': sel.sector, 'country': sel.country}); break;
        case ThixQuickAction.legal:
          await a.startLegalAnalysis(jurisdiction: sel.country, sector: sel.sector); break;
      }
      if (mounted) Navigator.of(context).pop();
      _toast(_s(context, 'Analyse démarrée', 'Analysis started'), color: SonaGlass.success);
      if (mounted) context.push(ThixIARoutes.projectDetailPath(sel.projectCode));
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      _toast(_s(context, 'Erreur : ${_Sanitizer.err(e)}', 'Error: ${_Sanitizer.err(e)}'), color: SonaGlass.danger);
    }
  }

  String _actionTitle(ThixQuickAction a) => switch (a) {
        ThixQuickAction.idea => _s(context, 'Idée de projet', 'Project idea'),
        ThixQuickAction.market => _s(context, 'Analyse de marché', 'Market analysis'),
        ThixQuickAction.businessPlan => 'Business Plan',
        ThixQuickAction.legal => _s(context, 'Analyse juridique', 'Legal analysis'),
      };

  void _newProject() { HapticFeedback.mediumImpact(); context.push(ThixIARoutes.createProject); }

  void _openAlerts(List<ThixProject> projects) {
    final alerts = <(IconData, Color, String)>[];
    if (projects.isEmpty) alerts.add((Icons.rocket_launch_rounded, SonaGlass.blue, _s(context, 'Créez votre premier projet pour démarrer.', 'Create your first project to begin.')));
    for (final p in projects) {
      if (!p.isActive) alerts.add((Icons.edit_note_rounded, SonaGlass.warn, _s(context, '${p.name} est en brouillon — lancez une analyse.', '${p.name} is a draft — run an analysis.')));
      else if (p.progress < 0.5) alerts.add((Icons.trending_up_rounded, SonaGlass.gold, _s(context, '${p.name} : progression ${(p.progress * 100).round()}% — complétez le diagnostic.', '${p.name}: ${(p.progress * 100).round()}% — complete the diagnosis.')));
    }
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
        builder: (_) => _AlertsSheet(alerts: alerts, onCreate: _newProject));
  }

  @override
  Widget build(BuildContext context) {
    final mineAsync = ref.watch(_myProjectsProvider);
    final profileAsync = ref.watch(thixIaCurrentProfileProvider);
    final recentAnalyses = ref.watch(lastAnalysesProvider);
    final bottom = MediaQuery.of(context).padding.bottom;
    final reduce = _reduceMotion(context);

    Widget gap(double h) => SliverToBoxAdapter(child: SizedBox(height: h));
    Widget box(Widget c) => SliverToBoxAdapter(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Padding(padding: const EdgeInsets.symmetric(horizontal: SonaGlass.pad), child: c))));

    final hero = _Hero(onStart: _newProject, onAction: _onQuickAction);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: SonaGlass.bg,
        body: SonaScene(
          child: RefreshIndicator(
            color: SonaGlass.deep, backgroundColor: Colors.white,
            onRefresh: () async {
              ref.invalidate(thixIaCurrentProfileProvider);
              await ref.read(projectsProvider.notifier).refresh();
            },
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                _TopBar(onBell: () => _openAlerts(mineAsync.valueOrNull ?? const [])),
                gap(6),
                box(_Welcome(profileAsync: profileAsync)),
                gap(14),
                box(reduce ? hero : hero.animate().fadeIn(duration: 400.ms).slideY(begin: 0.04, duration: 400.ms, curve: Curves.easeOutCubic)),
                gap(18),
                box(_Kpis(mineAsync: mineAsync)),
                gap(18),
                box(_DecisionCard(mineAsync: mineAsync, onCreate: _newProject, onAnalyse: () => _onQuickAction(ThixQuickAction.market))),
                gap(20),
                box(SectionTitle(icon: Icons.auto_awesome_rounded, title: _s(context, 'Modules intelligents', 'Intelligent modules'))),
                gap(10),
                box(_Modules(onAction: _onQuickAction,
                    onCopilot: () => _withProject((p) => context.push(ThixIARoutes.chatPath(p.projectCode))),
                    onExecution: () => _withProject((p) => context.push('${ThixIARoutes.projectDetailPath(p.projectCode)}/execution')))),
                if (recentAnalyses.isNotEmpty) ...[
                  gap(20),
                  box(SectionTitle(icon: Icons.bolt_rounded, title: _s(context, 'Dernières analyses', 'Latest analyses'))),
                  gap(10),
                  box(_RecentAnalyses(analyses: recentAnalyses)),
                ],
                gap(20),
                box(SectionTitle(icon: Icons.folder_rounded, title: _s(context, 'Projets récents', 'Recent projects'), actionLabel: _s(context, 'Tout voir', 'See all'), onAction: () => context.push(ThixIARoutes.projects))),
                gap(10),
                box(_SearchField(controller: _search, hint: _s(context, 'Rechercher un projet…', 'Search a project…'), onChanged: (v) => setState(() => _query = v))),
                gap(10),
                box(_RecentList(mineAsync: mineAsync, query: _query, onOpen: (c) => context.push(ThixIARoutes.projectDetailPath(c)), onCreate: _newProject)),
                gap(96 + bottom),
              ],
            ),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: _Dock(onNew: _newProject, onProjects: () => context.push(ThixIARoutes.projects)),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBell});
  final VoidCallback onBell;
  @override
  Widget build(BuildContext context) => SliverAppBar(
        pinned: true, elevation: 0, scrolledUnderElevation: 0, toolbarHeight: 58,
        automaticallyImplyLeading: false, backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent,
        flexibleSpace: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(color: Colors.white.withValues(alpha: 0.8)))),
        titleSpacing: 0,
        title: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: SonaGlass.pad),
          child: Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(11), boxShadow: SonaGlass.shadow(0.18)), child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18)),
            const SizedBox(width: 10),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [TextSpan(text: 'Sona', style: SonaGlass.display(size: 16)), TextSpan(text: ' S.I', style: SonaGlass.display(size: 16, c: SonaGlass.blue))])),
              Text('Business Intelligence Copilot', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10)),
            ])),
            GlassIconButton(icon: Icons.notifications_none_rounded, onTap: onBell, label: _s(context, 'Alertes', 'Alerts')),
          ]),
        ))),
      );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.profileAsync});
  final AsyncValue<Map<String, dynamic>?> profileAsync;
  String? _pick(Map<String, dynamic>? p, List<String> k) { if (p == null) return null; for (final x in k) { final v = (p[x] as String?)?.trim(); if (v != null && v.isNotEmpty) return v; } return null; }
  @override
  Widget build(BuildContext context) => profileAsync.when(
        loading: () => const SizedBox(height: 46, child: Align(alignment: Alignment.centerLeft, child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: SonaGlass.deep)))),
        error: (_, __) => _body(context, _s(context, 'Utilisateur', 'User'), null, null, ''),
        data: (p) {
          final city = (p?['city'] as String?)?.trim(); final country = (p?['country'] as String?)?.trim();
          final loc = [if (city != null && city.isNotEmpty) city, if (country != null && country.isNotEmpty) country].join(', ');
          return _body(context, _Sanitizer.text(_pick(p, ['display_name', 'full_name']) ?? _s(context, 'Utilisateur', 'User'), maxLength: _kMaxName), _pick(p, ['avatar_url', 'photo_url']), _Sanitizer.text(_pick(p, ['role_title', 'occupation', 'profession']), maxLength: _kMaxRole), _Sanitizer.text(loc, maxLength: 40));
        },
      );
  Widget _body(BuildContext c, String name, String? photo, String? role, String loc) {
    final h = DateTime.now().hour;
    final greet = h < 12 ? _s(c, 'Bonjour', 'Good morning') : h < 18 ? _s(c, 'Bon après-midi', 'Good afternoon') : _s(c, 'Bonsoir', 'Good evening');
    return Row(children: [
      Avatar(name: name, photo: photo),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$greet,', style: SonaGlass.body(size: 11.5, w: FontWeight.w600)),
        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 18)),
        if ((role != null && role.isNotEmpty) || loc.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 3, children: [
            if (role != null && role.isNotEmpty) _chip(Icons.work_outline_rounded, role, SonaGlass.deep),
            if (loc.isNotEmpty) _chip(Icons.location_on_outlined, loc, SonaGlass.soft),
          ]),
        ],
      ])),
    ]);
  }
  Widget _chip(IconData i, String t, Color col) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(color: col.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(7)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 11, color: col), const SizedBox(width: 4), Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10, c: col)))]),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onStart, required this.onAction});
  final VoidCallback onStart;
  final void Function(ThixQuickAction) onAction;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(SonaGlass.rXl),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(SonaGlass.rXl), boxShadow: SonaGlass.shadow(0.2)),
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white.withValues(alpha: 0.28))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.psychology_alt_rounded, size: 12, color: Colors.white), const SizedBox(width: 5), Text('THINK · CHALLENGE · EXECUTE', style: SonaGlass.label(size: 9, c: Colors.white, ls: 0.8))])),
              const SizedBox(height: 12),
              Text(_s(context, 'Votre prochaine décision, éclairée par l’IA', 'Your next decision, powered by AI'), style: SonaGlass.display(size: 20, c: Colors.white)),
              const SizedBox(height: 4),
              Text(_s(context, 'Analysez, critiquez, planifiez et exécutez.', 'Analyze, challenge, plan and execute.'), style: SonaGlass.body(size: 12, c: Colors.white.withValues(alpha: 0.9))),
              const SizedBox(height: 14),
              Semantics(button: true, label: _s(context, 'Créer un projet', 'Create a project'),
                child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onStart, child: Container(
                  height: 46, padding: const EdgeInsets.only(left: 14, right: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: SonaGlass.shadow(0.12)),
                  child: Row(children: [
                    const Icon(Icons.edit_note_rounded, color: SonaGlass.soft, size: 20), const SizedBox(width: 8),
                    Expanded(child: Text(_s(context, 'Décrivez votre projet…', 'Describe your project…'), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 13, w: FontWeight.w600))),
                    Container(width: 34, height: 34, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 18)),
                  ]),
                )))),
              const SizedBox(height: 12),
              Wrap(spacing: 7, runSpacing: 7, children: [
                GlassChip(icon: Icons.query_stats_rounded, label: _s(context, 'Marché', 'Market'), onDark: true, onTap: () => onAction(ThixQuickAction.market)),
                GlassChip(icon: Icons.payments_rounded, label: 'Finance', onDark: true, onTap: () => onAction(ThixQuickAction.businessPlan)),
                GlassChip(icon: Icons.gavel_rounded, label: _s(context, 'Juridique', 'Legal'), onDark: true, onTap: () => onAction(ThixQuickAction.legal)),
              ]),
            ]),
          ),
        ),
      );
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.mineAsync});
  final AsyncValue<List<ThixProject>> mineAsync;
  @override
  Widget build(BuildContext context) => mineAsync.when(
        loading: () => const SizedBox(height: 70, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: SonaGlass.deep)))),
        error: (_, __) => const SizedBox.shrink(),
        data: (list) {
          final active = list.where((p) => p.isActive).length;
          final analyses = list.fold<int>(0, (s, p) => s + p.analysesCount);
          final countries = list.map((p) => p.country.trim()).where((c) => c.isNotEmpty).toSet().length;
          final avg = list.isEmpty ? 0 : (list.fold<double>(0, (s, p) => s + p.progress) / list.length * 100).round();
          final items = [
            KpiTile(value: '$analyses', label: _s(context, 'Analyses', 'Analyses'), icon: Icons.insights_rounded, tint: SonaGlass.deep),
            KpiTile(value: '$active', label: _s(context, 'Projets actifs', 'Active'), icon: Icons.rocket_launch_rounded, tint: SonaGlass.blue),
            KpiTile(value: '$countries', label: _s(context, 'Pays', 'Countries'), icon: Icons.public_rounded, tint: SonaGlass.gold),
            KpiTile(value: '$avg%', label: _s(context, 'Progression', 'Progress'), icon: Icons.donut_large_rounded, tint: SonaGlass.success),
          ];
          return GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.5, children: items);
        },
      );
}

class _DecisionCard extends StatelessWidget {
  const _DecisionCard({required this.mineAsync, required this.onCreate, required this.onAnalyse});
  final AsyncValue<List<ThixProject>> mineAsync;
  final VoidCallback onCreate, onAnalyse;
  @override
  Widget build(BuildContext context) {
    final list = mineAsync.valueOrNull ?? const <ThixProject>[];
    final String title; final String sub; final IconData icon; final VoidCallback onTap; final String cta;
    if (list.isEmpty) {
      icon = Icons.rocket_launch_rounded; title = _s(context, 'Commencez votre premier projet', 'Start your first project');
      sub = _s(context, 'SONA analysera votre idée et proposera un plan.', 'SONA will analyze your idea and propose a plan.');
      cta = _s(context, 'Créer un projet', 'Create a project'); onTap = onCreate;
    } else {
      final target = list.firstWhere((p) => p.progress < 1, orElse: () => list.first);
      icon = Icons.flag_rounded; title = _s(context, 'Prochaine décision : ${target.name}', 'Next decision: ${target.name}');
      sub = _s(context, 'Progression ${(target.progress * 100).round()}%. Lancez une analyse pour avancer.', '${(target.progress * 100).round()}% complete. Run an analysis to move forward.');
      cta = _s(context, 'Lancer une analyse', 'Run an analysis'); onTap = onAnalyse;
    }
    return GlassCard(
      tint: SonaGlass.gold,
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: SonaGlass.gold, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 14)),
          const SizedBox(height: 2),
          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 11)),
        ])),
        const SizedBox(width: 8),
        GlassButton(label: cta, onTap: onTap),
      ]),
    );
  }
}

class _Modules extends StatelessWidget {
  const _Modules({required this.onAction, required this.onCopilot, required this.onExecution});
  final void Function(ThixQuickAction) onAction;
  final VoidCallback onCopilot, onExecution;
  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      ModuleTile(icon: Icons.health_and_safety_rounded, title: _s(context, 'Diagnostic', 'Diagnosis'), subtitle: _s(context, 'Maturité & forces', 'Maturity & strengths'), tint: SonaGlass.deep, onTap: () => onAction(ThixQuickAction.idea)),
      ModuleTile(icon: Icons.query_stats_rounded, title: _s(context, 'Marché', 'Market'), subtitle: 'TAM · SAM · SOM', tint: SonaGlass.blue, onTap: () => onAction(ThixQuickAction.market)),
      ModuleTile(icon: Icons.payments_rounded, title: 'Finance', subtitle: _s(context, 'Scénarios & seuil', 'Scenarios & break-even'), tint: SonaGlass.success, onTap: () => onAction(ThixQuickAction.businessPlan)),
      ModuleTile(icon: Icons.gavel_rounded, title: _s(context, 'Réglementaire', 'Regulatory'), subtitle: _s(context, 'Lois & licences', 'Laws & licenses'), tint: SonaGlass.gold, onTap: () => onAction(ThixQuickAction.legal)),
      ModuleTile(icon: Icons.forum_rounded, title: 'Copilot', subtitle: _s(context, 'Suivi permanent', 'Ongoing coaching'), tint: SonaGlass.blue, onTap: onCopilot),
      ModuleTile(icon: Icons.rocket_launch_rounded, title: _s(context, 'Exécution', 'Execution'), subtitle: _s(context, 'Tâches & KPI', 'Tasks & KPIs'), tint: SonaGlass.deep, onTap: onExecution),
    ];
    return GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.5, children: tiles);
  }
}

class _RecentAnalyses extends StatelessWidget {
  const _RecentAnalyses({required this.analyses});
  final List<ProjectAnalysis> analyses;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 78,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: analyses.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final a = analyses[i];
            final (label, color) = switch (a.status) {
              AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success),
              AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running'), SonaGlass.blue),
              AnalysisStatus.failed => (_s(context, 'Échec', 'Failed'), SonaGlass.danger),
              AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled'), SonaGlass.soft),
            };
            return Container(
              width: 190, padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(a.title ?? a.type, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
                const SizedBox(height: 5),
                Row(children: [
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(label, style: SonaGlass.body(size: 10.5, c: color)),
                ]),
              ]),
            );
          },
        ),
      );
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.line)),
        child: TextField(
          controller: controller, onChanged: onChanged,
          style: SonaGlass.body(size: 13, c: SonaGlass.ink),
          decoration: InputDecoration(icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft), hintText: hint, hintStyle: SonaGlass.body(size: 12.5), border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 12)),
        ),
      );
}

class _RecentList extends StatelessWidget {
  const _RecentList({required this.mineAsync, required this.query, required this.onOpen, required this.onCreate});
  final AsyncValue<List<ThixProject>> mineAsync;
  final String query;
  final void Function(String) onOpen;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => mineAsync.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: SonaGlass.deep)))),
        error: (e, _) => EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur de chargement', 'Loading error'), subtitle: _Sanitizer.err(e)),
        data: (list) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty ? list : list.where((p) => p.name.toLowerCase().contains(q) || p.projectCode.toLowerCase().contains(q) || p.sector.toLowerCase().contains(q)).toList();
          if (filtered.isEmpty) return EmptyGlass(icon: Icons.folder_open_rounded, title: q.isEmpty ? _s(context, 'Aucun projet', 'No projects') : _s(context, 'Aucun résultat', 'No results'), subtitle: _s(context, 'Créez un projet pour démarrer.', 'Create a project to begin.'), actionLabel: q.isEmpty ? _s(context, 'Créer un projet', 'Create a project') : null, onAction: q.isEmpty ? onCreate : null);
          return Column(children: filtered.take(6).map((p) {
            final progress = p.progress.clamp(0.0, 1.0);
            final name = _Sanitizer.text(p.name, maxLength: _kMaxName);
            final code = _Sanitizer.text(p.projectCode, maxLength: _kMaxCode);
            final sector = _Sanitizer.text(p.sector, maxLength: _kMaxSector);
            return Padding(padding: const EdgeInsets.only(bottom: 8), child: GlassCard(
              radius: SonaGlass.rMd, padding: const EdgeInsets.all(12), onTap: () => onOpen(p.projectCode),
              child: Row(children: [
                Container(width: 38, height: 38, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.folder_rounded, color: SonaGlass.deep, size: 19)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5))),
                    const SizedBox(width: 6),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: (p.isActive ? SonaGlass.success : SonaGlass.warn).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                      child: Text(p.isActive ? _s(context, 'Actif', 'Active') : _s(context, 'Brouillon', 'Draft'), style: SonaGlass.label(size: 9, c: p.isActive ? SonaGlass.success : SonaGlass.warn))),
                  ]),
                  Text('$code • $sector', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
                  const SizedBox(height: 6),
                  Row(children: [Expanded(child: GlassProgress(value: progress)), const SizedBox(width: 7), Text('${(progress * 100).round()}%', style: SonaGlass.label(size: 10, c: SonaGlass.ink))]),
                ])),
                const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 19),
              ]),
            ));
          }).toList());
        },
      );
}

class _Dock extends StatelessWidget {
  const _Dock({required this.onNew, required this.onProjects});
  final VoidCallback onNew, onProjects;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(SonaGlass.rLg),
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(SonaGlass.rLg), border: Border.all(color: Colors.white.withValues(alpha: 0.7)), boxShadow: SonaGlass.shadow(0.12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            GlassButton(label: _s(context, 'Nouveau projet', 'New project'), icon: Icons.add_rounded, onTap: onNew),
            const SizedBox(width: 6),
            GlassButton(label: _s(context, 'Mes projets', 'My projects'), icon: Icons.folder_rounded, primary: false, onTap: onProjects),
          ]),
        )),
      );
}

class _LoadingDialog extends StatelessWidget {
  const _LoadingDialog();
  @override
  Widget build(BuildContext context) => Center(child: GlassCard(radius: SonaGlass.rLg, padding: const EdgeInsets.all(22), child: const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: SonaGlass.deep))));
}

class _AlertsSheet extends StatelessWidget {
  const _AlertsSheet({required this.alerts, required this.onCreate});
  final List<(IconData, Color, String)> alerts;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        initialChildSize: 0.5, minChildSize: 0.3, maxChildSize: 0.85, expand: false,
        builder: (_, ctrl) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(
            color: Colors.white.withValues(alpha: 0.95),
            child: Column(children: [
              const SizedBox(height: 8),
              Container(width: 38, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(3))),
              Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 8), child: Row(children: [
                Expanded(child: Text(_s(context, 'Alertes & actions', 'Alerts & actions'), style: SonaGlass.display(size: 16))),
                GlassIconButton(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
              ])),
              const Divider(height: 1, color: SonaGlass.line),
              Expanded(child: alerts.isEmpty
                  ? Center(child: Text(_s(context, 'Rien à signaler. Tout est à jour.', 'All clear. Everything is up to date.'), style: SonaGlass.body()))
                  : ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
                      for (final a in alerts) Padding(padding: const EdgeInsets.only(bottom: 8), child: GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.all(12), child: Row(children: [
                        Container(width: 34, height: 34, decoration: BoxDecoration(color: a.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Icon(a.$1, size: 17, color: a.$2)),
                        const SizedBox(width: 10), Expanded(child: Text(a.$3, style: SonaGlass.body(size: 12, c: SonaGlass.ink))),
                      ]))),
                      const SizedBox(height: 6),
                      GlassButton(label: _s(context, 'Nouveau projet', 'New project'), icon: Icons.add_rounded, expanded: true, onTap: () { Navigator.pop(context); onCreate(); }),
                    ])),
            ]),
          )),
        ),
      );
}

class _ProjectPickerSheet extends StatelessWidget {
  const _ProjectPickerSheet({required this.projects, required this.title});
  final List<ThixProject> projects;
  final String title;
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        initialChildSize: 0.5, minChildSize: 0.35, maxChildSize: 0.85, expand: false,
        builder: (_, ctrl) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(
            color: Colors.white.withValues(alpha: 0.95),
            child: Column(children: [
              const SizedBox(height: 8),
              Container(width: 38, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(3))),
              Padding(padding: const EdgeInsets.fromLTRB(18, 12, 10, 8), child: Row(children: [
                Expanded(child: Text(title, style: SonaGlass.display(size: 16))),
                TextButton.icon(onPressed: () { Navigator.pop(context); context.push(ThixIARoutes.createProject); }, icon: const Icon(Icons.add_rounded, size: 16), label: Text(_s(context, 'Nouveau', 'New'), style: SonaGlass.label(c: SonaGlass.blue, w: FontWeight.w800))),
              ])),
              const Divider(height: 1, color: SonaGlass.line),
              Expanded(child: ListView.builder(controller: ctrl, padding: const EdgeInsets.symmetric(vertical: 6), itemCount: projects.length, itemBuilder: (_, i) {
                final p = projects[i];
                return ListTile(
                  dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                  leading: Container(width: 38, height: 38, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.folder_rounded, color: SonaGlass.deep, size: 19)),
                  title: Text(_Sanitizer.text(p.name, maxLength: _kMaxName), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5)),
                  subtitle: Text('${_Sanitizer.text(p.projectCode, maxLength: _kMaxCode)} • ${(p.progress * 100).round()}%', style: SonaGlass.body(size: 11.5)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 20),
                  onTap: () => Navigator.pop(context, p),
                );
              })),
            ]),
          )),
        ),
      );
}
