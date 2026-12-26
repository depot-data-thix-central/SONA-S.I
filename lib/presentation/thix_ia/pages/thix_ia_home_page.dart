// SONA S.I — Accueil / Dashboard. Refonte 100 % White Frosted Glass (cahier §8).
// Blanc dominant, bleu profond structurant, or discret. Glass sur surfaces clés.
// Logique métier préservée : providers, actions rapides, picker, alertes, quota.
// Nouveaux espaces (§8.2/§3.1) : KPI, prochaines actions, catalogue groupé par
// objectif, spotlight TEST LAB. Modules non connectés = « Bientôt » + fiche (AC-13).
import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/active_project_provider.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

const int _kMaxName = 60, _kMaxRole = 40, _kMaxCode = 24, _kMaxSector = 40;

class _Sanitizer {
  static String text(String? i, {required int maxLength}) {
    if (i == null) return '';
    final s = i.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return s.length > maxLength ? s.substring(0, maxLength) : s;
  }
  static String err(Object e) { final m = e.toString(); return m.length > 120 ? '${m.substring(0, 120)}…' : m; }
}

/// Filtre « mes projets » : ownerId du modèle, repli RLS serveur.
final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final all = ref.watch(projectsProvider);
  final uid = Supabase.instance.client.auth.currentUser?.id;
  return all.when(
    loading: () => const AsyncValue.loading(),
    error: (e, s) => AsyncValue.error(e, s),
    data: (d) {
      if (uid == null) return AsyncValue.data(d);
      final hasOwnerInfo = d.any((p) => p.ownerId.isNotEmpty);
      if (!hasOwnerInfo) return AsyncValue.data(d);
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

  void _openModuleInfo(String title, String phase, String desc, List<String> features) {
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
        builder: (_) => _ModuleInfoSheet(title: title, phase: phase, desc: desc, features: features));
  }

  void _openTestLab() => _openModuleInfo(
        'SONA TEST LAB', 'Phase 4',
        _s(context,
            'Validez vos produits auprès de vrais testeurs et consommateurs : aliments, boissons, mode, beauté, technologie, agriculture, numérique et services.',
            'Validate your products with real testers and consumers: food, beverages, fashion, beauty, tech, agriculture, digital and services.'),
        [
          _s(context, 'Campagnes : à distance, en personne, échantillon, dégustation, pilote B2B', 'Campaigns: remote, in-person, sample, tasting, B2B pilot'),
          _s(context, 'Profils testeurs, matching transparent et consentements', 'Tester profiles, transparent matching and consents'),
          _s(context, 'Questionnaires structurés et collecte de feedback', 'Structured questionnaires and feedback collection'),
          _s(context, 'AI Test Analyzer : thèmes, limites d\'échantillon, recommandations', 'AI Test Analyzer: themes, sample limits, recommendations'),
          _s(context, 'Sécurité alimentaire : ingrédients, allergènes, protocole', 'Food safety: ingredients, allergens, protocol'),
        ],
      );

  List<(IconData, Color, String)> _alerts(List<ThixProject> projects) {
    final alerts = <(IconData, Color, String)>[];
    if (projects.isEmpty) alerts.add((Icons.rocket_launch_rounded, SonaGlass.blue, _s(context, 'Créez votre premier projet pour démarrer.', 'Create your first project to begin.')));
    for (final p in projects) {
      if (!p.isActive) alerts.add((Icons.edit_note_rounded, SonaGlass.warn, _s(context, '${p.name} est en brouillon — lancez une analyse.', '${p.name} is a draft — run an analysis.')));
      else if (p.progress < 0.5) alerts.add((Icons.trending_up_rounded, SonaGlass.gold, _s(context, '${p.name} : progression ${(p.progress * 100).round()}% — complétez le diagnostic.', '${p.name}: ${(p.progress * 100).round()}% — complete the diagnosis.')));
    }
    return alerts;
  }

  void _openAlerts(List<ThixProject> projects) {
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, isScrollControlled: true,
        builder: (_) => _AlertsSheet(alerts: _alerts(projects), onCreate: _newProject));
  }

  @override
  Widget build(BuildContext context) {
    final mineAsync = ref.watch(_myProjectsProvider);
    final profileAsync = ref.watch(thixIaCurrentProfileProvider);
    final activeProject = ref.watch(activeProjectProvider).value;
    final nextActions = ref.watch(activeProjectNextActionsProvider);
    final recentAnalyses = ref.watch(lastAnalysesProvider);
    final projects = mineAsync.valueOrNull ?? const <ThixProject>[];
    final alertCount = _alerts(projects).length;
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget gap(double h) => SliverToBoxAdapter(child: SizedBox(height: h));
    Widget box(Widget c) => SliverToBoxAdapter(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: c))));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: SonaGlass.bg,
        body: RefreshIndicator(
          color: SonaGlass.deep, backgroundColor: Colors.white,
          onRefresh: () async {
            ref.invalidate(thixIaCurrentProfileProvider);
            await ref.read(projectsProvider.notifier).refresh();
          },
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              _HomeHeader(profileAsync: profileAsync, alertCount: alertCount, onBell: () => _openAlerts(projects)),
              gap(4),
              box(_Greeting(profileAsync: profileAsync, active: activeProject, onSwitch: () => _pickProject(_s(context, 'Changer de projet', 'Switch project')))),
              gap(16),
              box(_FocusPanel(
                project: activeProject, nextActions: nextActions, hasProjects: projects.isNotEmpty,
                onOpen: () => context.push(ThixIARoutes.projectDetailPath(activeProject!.projectCode)),
                onAnalyse: () => context.push(ThixIARoutes.analysisPath(activeProject!.projectCode)),
                onCreate: _newProject, onSelect: () => _pickProject(_s(context, 'Choisir un projet', 'Select a project')),
              )),
              gap(16),
              box(_KpiStrip(projects: projects)),
              gap(20),
              box(_QuickActions(onNew: _newProject, onAnalyse: () => _onQuickAction(ThixQuickAction.market), onCopilot: () => _withProject((p) => context.push(ThixIARoutes.chatPath(p.projectCode))))),
              gap(24),
              box(_GroupLabel(text: _s(context, 'Analyser', 'Analyze'))),
              gap(10),
              _ModuleRow(cards: [
                _ModuleCard(icon: Icons.health_and_safety_rounded, title: _s(context, 'Diagnostic', 'Diagnosis'), sub: _s(context, 'Maturité & forces', 'Maturity & strengths'), onTap: () => _onQuickAction(ThixQuickAction.idea)),
                _ModuleCard(icon: Icons.query_stats_rounded, title: _s(context, 'Marché', 'Market'), sub: 'TAM · SAM · SOM', onTap: () => _onQuickAction(ThixQuickAction.market)),
                _ModuleCard(icon: Icons.payments_rounded, title: 'Finance', sub: _s(context, 'Scénarios & seuil', 'Scenarios & break-even'), onTap: () => _onQuickAction(ThixQuickAction.businessPlan)),
                _ModuleCard(icon: Icons.gavel_rounded, title: _s(context, 'Réglementaire', 'Regulatory'), sub: _s(context, 'Lois & licences', 'Laws & licenses'), onTap: () => _onQuickAction(ThixQuickAction.legal)),
                _ModuleCard(icon: Icons.flag_rounded, title: _s(context, 'Stratégie', 'Strategy'), sub: 'SWOT · Porter', onTap: () => _withProject((p) => context.push(ThixIARoutes.withCode(ThixIARoutes.strategy, p.projectCode)))),
              ]),
              gap(20),
              box(_GroupLabel(text: _s(context, 'Construire', 'Build'))),
              gap(10),
              _ModuleRow(cards: [
                _ModuleCard(icon: Icons.description_rounded, title: 'Business Plan', sub: _s(context, 'Dossier complet', 'Full dossier'), onTap: () => _withProject((p) => context.push(ThixIARoutes.businessPath(p.projectCode)))),
                _ModuleCard(icon: Icons.folder_open_rounded, title: 'Documents', sub: _s(context, 'Studio & exports', 'Studio & exports'), onTap: () => _withProject((p) => context.push(ThixIARoutes.documentsPath(p.projectCode)))),
                _ModuleCard(icon: Icons.picture_as_pdf_rounded, title: _s(context, 'Rapports', 'Reports'), sub: _s(context, 'PDF & partage', 'PDF & share'), onTap: () => _withProject((p) => context.push(ThixIARoutes.reportsPath(p.projectCode)))),
                _ModuleCard(icon: Icons.design_services_rounded, title: 'Design', sub: _s(context, 'UX/UI & prototype', 'UX/UI & prototype'), onTap: () => _withProject((p) => context.push(ThixIARoutes.withCode(ThixIARoutes.design, p.projectCode)))),
              ]),
              gap(20),
              box(_GroupLabel(text: _s(context, 'Exécuter', 'Execute'))),
              gap(10),
              _ModuleRow(cards: [
                _ModuleCard(icon: Icons.rocket_launch_rounded, title: _s(context, 'Exécution', 'Execution'), sub: _s(context, 'Tâches & KPI', 'Tasks & KPIs'), onTap: () => _withProject((p) => context.push('${ThixIARoutes.projectDetailPath(p.projectCode)}/execution'))),
                _ModuleCard(icon: Icons.forum_rounded, title: 'Copilot', sub: _s(context, 'Suivi permanent', 'Ongoing coaching'), onTap: () => _withProject((p) => context.push(ThixIARoutes.chatPath(p.projectCode)))),
                _ModuleCard(icon: Icons.travel_explore_rounded, title: _s(context, 'Recherche', 'Research'), sub: _s(context, 'Sources & faits', 'Sources & facts'), onTap: () => _withProject((p) => context.push(ThixIARoutes.researchPath(p.projectCode)))),
              ]),
              gap(24),
              box(_TestLabSpotlight(onDiscover: _openTestLab)),
              gap(20),
              box(_GroupLabel(text: _s(context, 'Développer', 'Grow'))),
              gap(10),
              _ModuleRow(cards: [
                _ModuleCard(icon: Icons.emoji_events_rounded, title: _s(context, 'Opportunités', 'Opportunities'), sub: _s(context, 'Subventions & concours', 'Grants & contests'), soon: true, onTap: () => _openModuleInfo(_s(context, 'Opportunités', 'Opportunities'), 'Phase 6', _s(context, 'Subventions, appels à projets, concours, incubateurs et financement, avec critères et dates limites vérifiés.', 'Grants, calls, contests, incubators and funding, with verified criteria and deadlines.'), [_s(context, 'Adéquation projet expliquée', 'Explained project fit'), _s(context, 'Checklist de candidature', 'Application checklist')])),
                _ModuleCard(icon: Icons.handshake_rounded, title: 'Matching', sub: _s(context, 'Investisseurs & mentors', 'Investors & mentors'), soon: true, onTap: () => _openModuleInfo('Business Matching', 'Phase 6', _s(context, 'Mentors, investisseurs, talents et partenaires pertinents, avec consentement et suivi.', 'Relevant mentors, investors, talents and partners, with consent and tracking.'), [_s(context, 'Pertinence expliquée', 'Explained relevance'), _s(context, 'Coordonnées protégées', 'Protected contacts')])),
                _ModuleCard(icon: Icons.trending_up_rounded, title: 'Investor Readiness', sub: _s(context, 'Préparation levée', 'Funding readiness'), soon: true, onTap: () => _openModuleInfo('Investor Readiness', 'Phase 6', _s(context, 'Évaluez la préparation à l\'investissement et la cohérence du dossier, sans garantie de financement.', 'Assess investment readiness and dossier consistency, without funding guarantee.'), [_s(context, 'Questions d\'investisseurs simulées', 'Simulated investor questions'), _s(context, 'Documents manquants', 'Missing documents')])),
              ]),
              if (nextActions.isNotEmpty) ...[
                gap(24),
                box(_GroupLabel(text: _s(context, 'Prochaines actions', 'Next actions'))),
                gap(10),
                box(_NextActions(actions: nextActions, onOpen: activeProject == null ? null : () => context.push(ThixIARoutes.projectDetailPath(activeProject.projectCode)))),
              ],
              if (recentAnalyses.isNotEmpty) ...[
                gap(24),
                box(_GroupLabel(text: _s(context, 'Analyses récentes', 'Recent analyses'))),
                gap(10),
                _AnalysesStrip(analyses: recentAnalyses),
              ],
              gap(24),
              box(Row(children: [
                Expanded(child: _GroupLabel(text: _s(context, 'Mes projets', 'My projects'))),
                TextButton(onPressed: () => context.push(ThixIARoutes.projects), child: Text(_s(context, 'Tout voir', 'See all'), style: SonaGlass.label(size: 12, c: SonaGlass.blue, w: FontWeight.w800))),
              ])),
              gap(10),
              box(_SearchField(controller: _search, hint: _s(context, 'Rechercher un projet…', 'Search a project…'), onChanged: (v) => setState(() => _query = v))),
              gap(12),
              box(_RecentProjects(mineAsync: mineAsync, query: _query, onOpen: (c) => context.push(ThixIARoutes.projectDetailPath(c)), onCreate: _newProject)),
              gap(28 + bottom),
            ],
          ),
        ),
        bottomNavigationBar: _BottomBar(onProjects: () => context.push(ThixIARoutes.projects), onNew: _newProject, onCopilot: () => _withProject((p) => context.push(ThixIARoutes.chatPath(p.projectCode)))),
      ),
    );
  }
}

// ── Header ───────────────────────────────────────────────────────────────
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.profileAsync, required this.alertCount, required this.onBell});
  final AsyncValue<Map<String, dynamic>?> profileAsync;
  final int alertCount;
  final VoidCallback onBell;
  @override
  Widget build(BuildContext context) {
    final p = profileAsync.valueOrNull;
    final name = _Sanitizer.text((p?['display_name'] ?? p?['full_name'] ?? 'S') as String?, maxLength: _kMaxName);
    final photo = (p?['avatar_url'] ?? p?['photo_url']) as String?;
    return SliverAppBar(
      pinned: true, elevation: 0, scrolledUnderElevation: 0, toolbarHeight: 62, automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent,
      flexibleSpace: ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: Container(color: Colors.white.withValues(alpha: 0.85)))),
      titleSpacing: 0,
      title: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: 'SONA', style: SonaGlass.display(size: 19, w: FontWeight.w900, ls: -0.5)),
            TextSpan(text: ' S.I', style: SonaGlass.display(size: 19, w: FontWeight.w900, c: SonaGlass.gold, ls: -0.5)),
          ])),
          const Spacer(),
          Stack(clipBehavior: Clip.none, children: [
            GlassIconButton(icon: Icons.notifications_none_rounded, onTap: onBell, label: _s(context, 'Alertes', 'Alerts')),
            if (alertCount > 0) Positioned(right: 2, top: 2, child: Container(padding: const EdgeInsets.all(4), decoration: const BoxDecoration(color: SonaGlass.gold, shape: BoxShape.circle), child: Text('$alertCount', style: SonaGlass.label(size: 8, c: Colors.white, w: FontWeight.w900)))),
          ]),
          const SizedBox(width: 10),
          Avatar(name: name, photo: photo, size: 38),
        ]),
      ))),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.profileAsync, required this.active, required this.onSwitch});
  final AsyncValue<Map<String, dynamic>?> profileAsync;
  final ThixProject? active;
  final VoidCallback onSwitch;
  String _date() {
    final now = DateTime.now();
    const days = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
    const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
    return '${days[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
  }
  @override
  Widget build(BuildContext context) {
    final p = profileAsync.valueOrNull;
    final name = _Sanitizer.text((p?['display_name'] ?? p?['full_name'] ?? _s(context, 'à vous', 'there')) as String?, maxLength: _kMaxName);
    final h = DateTime.now().hour;
    final greet = h < 12 ? _s(context, 'Bonjour', 'Good morning') : h < 18 ? _s(context, 'Bon après-midi', 'Good afternoon') : _s(context, 'Bonsoir', 'Good evening');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_date(), style: SonaGlass.label(size: 11, c: SonaGlass.soft, ls: 0.3)),
      const SizedBox(height: 4),
      Text('$greet, $name', style: SonaGlass.display(size: 24, w: FontWeight.w900, ls: -0.6)),
      const SizedBox(height: 10),
      InkWell(onTap: onSwitch, borderRadius: BorderRadius.circular(11), child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: SonaGlass.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.folder_rounded, size: 15, color: SonaGlass.deep),
          const SizedBox(width: 7),
          Flexible(child: Text(active == null ? _s(context, 'Aucun projet actif — choisir', 'No active project — select') : _Sanitizer.text(active!.name, maxLength: _kMaxName), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 12, c: SonaGlass.ink))),
          const SizedBox(width: 6),
          const Icon(Icons.unfold_more_rounded, size: 15, color: SonaGlass.soft),
        ]),
      )),
    ]);
  }
}

// ── Focus panel (blanc, anneau de progression) ───────────────────────────
class _FocusPanel extends StatelessWidget {
  const _FocusPanel({required this.project, required this.nextActions, required this.hasProjects, required this.onOpen, required this.onAnalyse, required this.onCreate, required this.onSelect});
  final ThixProject? project;
  final List<String> nextActions;
  final bool hasProjects;
  final VoidCallback onOpen, onAnalyse, onCreate, onSelect;
  @override
  Widget build(BuildContext context) {
    if (project == null) {
      return GlassCard(radius: SonaGlass.rXl, padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 46, height: 46, decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.auto_awesome_rounded, color: SonaGlass.gold, size: 24)),
        const SizedBox(height: 14),
        Text(hasProjects ? _s(context, 'Sélectionnez un projet', 'Select a project') : _s(context, 'Lancez votre premier projet', 'Start your first project'), style: SonaGlass.display(size: 19)),
        const SizedBox(height: 6),
        Text(_s(context, 'SONA analyse votre idée, challenge vos hypothèses et construit votre plan d\'action.', 'SONA analyzes your idea, challenges your assumptions and builds your action plan.'), style: SonaGlass.body(size: 13, h: 1.5)),
        const SizedBox(height: 16),
        GlassButton(label: hasProjects ? _s(context, 'Choisir un projet', 'Select a project') : _s(context, 'Créer un projet', 'Create a project'), icon: hasProjects ? Icons.folder_open_rounded : Icons.add_rounded, expanded: true, onTap: hasProjects ? onSelect : onCreate),
      ]));
    }
    final p = project!;
    final progress = p.progress.clamp(0.0, 1.0);
    final action = nextActions.isNotEmpty ? nextActions.first : _s(context, 'Lancez une analyse pour obtenir vos prochaines actions.', 'Run an analysis to get your next actions.');
    return GlassCard(radius: SonaGlass.rXl, padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        SizedBox(width: 72, height: 72, child: CustomPaint(painter: _RingPainter(progress), child: Center(child: Text('${(progress * 100).round()}%', style: SonaGlass.display(size: 17, w: FontWeight.w900))))),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_s(context, 'Projet actif', 'Active project'), style: SonaGlass.label(size: 10, c: SonaGlass.gold, ls: 0.5)),
          const SizedBox(height: 3),
          Text(_Sanitizer.text(p.name, maxLength: _kMaxName), maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 17)),
          const SizedBox(height: 3),
          Text('${p.sector} · ${p.country}', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 11.5)),
        ])),
      ]),
      const SizedBox(height: 16),
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(SonaGlass.rMd)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.flag_rounded, size: 16, color: SonaGlass.deep),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_s(context, 'Prochaine action', 'Next action'), style: SonaGlass.label(size: 10, c: SonaGlass.deep)),
            const SizedBox(height: 3),
            Text(action, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.4)),
          ])),
        ])),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: GlassButton(label: _s(context, 'Continuer', 'Continue'), icon: Icons.arrow_forward_rounded, onTap: onOpen)),
        const SizedBox(width: 10),
        Expanded(child: GlassButton(label: _s(context, 'Analyser', 'Analyze'), icon: Icons.insights_rounded, primary: false, onTap: onAnalyse)),
      ]),
    ]));
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);
  final double value;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 5;
    final track = Paint()..color = SonaGlass.line..style = PaintingStyle.stroke..strokeWidth = 7;
    canvas.drawCircle(center, radius, track);
    final arc = Paint()..color = SonaGlass.deep..style = PaintingStyle.stroke..strokeWidth = 7..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, 2 * math.pi * value, false, arc);
  }
  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

// ── KPI strip ────────────────────────────────────────────────────────────
class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.projects});
  final List<ThixProject> projects;
  @override
  Widget build(BuildContext context) {
    final analyses = projects.fold<int>(0, (s, p) => s + p.analysesCount);
    final active = projects.where((p) => p.isActive).length;
    final avg = projects.isEmpty ? 0 : (projects.fold<double>(0, (s, p) => s + p.progress) / projects.length * 100).round();
    final items = [
      ('${projects.length}', _s(context, 'Projets', 'Projects')),
      ('$analyses', _s(context, 'Analyses', 'Analyses')),
      ('$active', _s(context, 'Actifs', 'Active')),
      ('$avg%', _s(context, 'Progression', 'Progress')),
    ];
    return Row(children: [
      for (var i = 0; i < items.length; i++) ...[
        Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
          child: Column(children: [Text(items[i].$1, style: SonaGlass.display(size: 19, w: FontWeight.w900)), const SizedBox(height: 2), Text(items[i].$2, style: SonaGlass.body(size: 10))]))),
        if (i < items.length - 1) const SizedBox(width: 8),
      ],
    ]);
  }
}

// ── Quick actions ────────────────────────────────────────────────────────
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onNew, required this.onAnalyse, required this.onCopilot});
  final VoidCallback onNew, onAnalyse, onCopilot;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        GlassButton(label: _s(context, 'Nouveau projet', 'New project'), icon: Icons.add_rounded, onTap: onNew),
        const SizedBox(width: 8),
        GlassButton(label: _s(context, 'Analyser', 'Analyze'), icon: Icons.insights_rounded, primary: false, onTap: onAnalyse),
        const SizedBox(width: 8),
        GlassButton(label: 'Copilot', icon: Icons.forum_rounded, primary: false, onTap: onCopilot),
      ]));
}

// ── Group label + module rows ────────────────────────────────────────────
class _GroupLabel extends StatelessWidget {
  const _GroupLabel({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 3, height: 16, decoration: BoxDecoration(color: SonaGlass.gold, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 9),
        Text(text.toUpperCase(), style: SonaGlass.label(size: 12, c: SonaGlass.deep, w: FontWeight.w900, ls: 1.0)),
      ]);
}

class _ModuleRow extends StatelessWidget {
  const _ModuleRow({required this.cards});
  final List<Widget> cards;
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: SizedBox(height: 116, child: ListView.separated(
        scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: cards.length, separatorBuilder: (_, __) => const SizedBox(width: 10), itemBuilder: (_, i) => cards[i])));
}

class _ModuleCard extends StatelessWidget {
  const _ModuleCard({required this.icon, required this.title, required this.sub, required this.onTap, this.soon = false});
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  final bool soon;
  @override
  Widget build(BuildContext context) => SizedBox(width: 150, child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(SonaGlass.rMd), onTap: onTap,
        child: Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 18, color: SonaGlass.deep)),
              const Spacer(),
              if (soon) Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)), child: Text(_s(context, 'Bientôt', 'Soon'), style: SonaGlass.label(size: 8, c: SonaGlass.gold, w: FontWeight.w900))),
            ]),
            const Spacer(),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
          ])))));
}

// ── TEST LAB spotlight ───────────────────────────────────────────────────
class _TestLabSpotlight extends StatelessWidget {
  const _TestLabSpotlight({required this.onDiscover});
  final VoidCallback onDiscover;
  @override
  Widget build(BuildContext context) => GlassCard(radius: SonaGlass.rXl, padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.science_rounded, color: Colors.white, size: 24)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text('SONA TEST LAB', style: SonaGlass.display(size: 16, w: FontWeight.w900))),
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3), decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(7)), child: Text(_s(context, 'Bientôt · Phase 4', 'Soon · Phase 4'), style: SonaGlass.label(size: 8.5, c: SonaGlass.gold, w: FontWeight.w900))),
            ]),
            const SizedBox(height: 2),
            Text(_s(context, 'Le laboratoire de validation produit', 'The product validation lab'), style: SonaGlass.body(size: 11.5)),
          ])),
        ]),
        const SizedBox(height: 14),
        Text(_s(context, 'Testez aliments, boissons, mode, beauté, tech, agriculture, numérique et services auprès de vrais testeurs. Recrutez, collectez des retours structurés et obtenez un rapport d\'analyse IA.', 'Test food, beverages, fashion, beauty, tech, agriculture, digital and services with real testers. Recruit, collect structured feedback and get an AI analysis report.'), style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.5)),
        const SizedBox(height: 14),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in [_s(context, 'Alimentation', 'Food'), _s(context, 'Boissons', 'Beverages'), _s(context, 'Mode', 'Fashion'), _s(context, 'Beauté', 'Beauty'), 'Tech', _s(context, 'Numérique', 'Digital')])
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(8)), child: Text(t, style: SonaGlass.label(size: 10, c: SonaGlass.deep))),
        ]),
        const SizedBox(height: 16),
        GlassButton(label: _s(context, 'Découvrir le concept', 'Discover the concept'), icon: Icons.arrow_forward_rounded, expanded: true, onTap: onDiscover),
      ]));
}

// ── Next actions ─────────────────────────────────────────────────────────
class _NextActions extends StatelessWidget {
  const _NextActions({required this.actions, required this.onOpen});
  final List<String> actions;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final a in actions.take(4)) Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 20, height: 20, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.check_rounded, size: 13, color: SonaGlass.deep)),
            const SizedBox(width: 9),
            Expanded(child: Text(a, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.4))),
          ])),
          if (onOpen != null) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: onOpen, child: Text(_s(context, 'Voir le projet', 'View project'), style: SonaGlass.label(size: 11.5, c: SonaGlass.blue)))),
        ]));
}

// ── Analyses strip ───────────────────────────────────────────────────────
class _AnalysesStrip extends StatelessWidget {
  const _AnalysesStrip({required this.analyses});
  final List<ProjectAnalysis> analyses;
  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(child: SizedBox(height: 84, child: ListView.separated(
        scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: analyses.length, separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final a = analyses[i];
          final (label, color) = switch (a.status) {
            AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success),
            AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running'), SonaGlass.blue),
            AnalysisStatus.failed => (_s(context, 'Échec', 'Failed'), SonaGlass.danger),
            AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled'), SonaGlass.soft),
          };
          return Container(width: 190, padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(a.title ?? a.type, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 12.5, c: SonaGlass.ink)),
              const SizedBox(height: 6),
              Row(children: [Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 6), Text(label, style: SonaGlass.body(size: 11, c: color))]),
            ]));
        })));
}

// ── Search + recent projects ─────────────────────────────────────────────
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.line)),
        child: TextField(controller: controller, onChanged: onChanged, style: SonaGlass.body(size: 13, c: SonaGlass.ink),
          decoration: InputDecoration(icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft), hintText: hint, hintStyle: SonaGlass.body(size: 12.5), border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 12))));
}

class _RecentProjects extends StatelessWidget {
  const _RecentProjects({required this.mineAsync, required this.query, required this.onOpen, required this.onCreate});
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
          return Column(children: [for (final p in filtered.take(6)) Padding(padding: const EdgeInsets.only(bottom: 10), child: _ProjectCard(project: p, onTap: () => onOpen(p.projectCode)))]);
        },
      );
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});
  final ThixProject project;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = project;
    final progress = p.progress.clamp(0.0, 1.0);
    final statusColor = p.isActive ? SonaGlass.success : (p.isArchived ? SonaGlass.soft : SonaGlass.warn);
    final statusLabel = p.isActive ? _s(context, 'Actif', 'Active') : (p.isArchived ? _s(context, 'Archivé', 'Archived') : _s(context, 'Brouillon', 'Draft'));
    return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(SonaGlass.rMd), onTap: onTap,
      child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
        child: Row(children: [
          SizedBox(width: 46, height: 46, child: CustomPaint(painter: _RingPainter(progress), child: Center(child: Text('${(progress * 100).round()}', style: SonaGlass.label(size: 11, c: SonaGlass.ink, w: FontWeight.w900))))),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_Sanitizer.text(p.name, maxLength: _kMaxName), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 14)),
            const SizedBox(height: 3),
            Text('${_Sanitizer.text(p.projectCode, maxLength: _kMaxCode)} · ${p.sector}', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
            const SizedBox(height: 6),
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)), child: Text(statusLabel, style: SonaGlass.label(size: 9, c: statusColor, w: FontWeight.w800))),
              const SizedBox(width: 8),
              const Icon(Icons.insights_rounded, size: 12, color: SonaGlass.soft),
              const SizedBox(width: 3),
              Text('${p.analysesCount}', style: SonaGlass.body(size: 10)),
            ]),
          ])),
          const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 20),
        ]))));
  }
}

// ── Bottom bar (neuf, remplace le dock flottant) ─────────────────────────
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.onProjects, required this.onNew, required this.onCopilot});
  final VoidCallback onProjects, onNew, onCopilot;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), border: Border(top: BorderSide(color: SonaGlass.line)), boxShadow: SonaGlass.shadow(0.06)),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _BarItem(icon: Icons.folder_rounded, label: _s(context, 'Projets', 'Projects'), onTap: onProjects),
            Semantics(button: true, label: _s(context, 'Nouveau projet', 'New project'), child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onNew,
              child: Container(width: 56, height: 56, decoration: BoxDecoration(gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]), borderRadius: BorderRadius.circular(18), boxShadow: SonaGlass.shadow(0.2)), child: const Icon(Icons.add_rounded, color: Colors.white, size: 28))))),
            _BarItem(icon: Icons.forum_rounded, label: 'Copilot', onTap: onCopilot),
          ]))),
      );
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 22, color: SonaGlass.deep), const SizedBox(height: 3), Text(label, style: SonaGlass.label(size: 10, c: SonaGlass.soft))])));
}

// ── Sheets ───────────────────────────────────────────────────────────────
class _LoadingDialog extends StatelessWidget {
  const _LoadingDialog();
  @override
  Widget build(BuildContext context) => Center(child: GlassCard(radius: SonaGlass.rLg, padding: const EdgeInsets.all(22), child: const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: SonaGlass.deep))));
}

class _ModuleInfoSheet extends StatelessWidget {
  const _ModuleInfoSheet({required this.title, required this.phase, required this.desc, required this.features});
  final String title, phase, desc;
  final List<String> features;
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(initialChildSize: 0.55, minChildSize: 0.35, maxChildSize: 0.9, expand: false,
        builder: (_, ctrl) => ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(color: Colors.white.withValues(alpha: 0.97),
            child: ListView(controller: ctrl, padding: const EdgeInsets.fromLTRB(22, 12, 22, 24), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Text(title, style: SonaGlass.display(size: 19))),
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)), child: Text('${_s(context, 'Bientôt', 'Soon')} · $phase', style: SonaGlass.label(size: 10, c: SonaGlass.gold, w: FontWeight.w900))),
              ]),
              const SizedBox(height: 12),
              Text(desc, style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.55)),
              const SizedBox(height: 16),
              for (final f in features) Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.check_circle_rounded, size: 16, color: SonaGlass.deep),
                const SizedBox(width: 9),
                Expanded(child: Text(f, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.4))),
              ])),
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(SonaGlass.rSm)),
                child: Row(children: [const Icon(Icons.info_outline_rounded, size: 15, color: SonaGlass.blue), const SizedBox(width: 8), Expanded(child: Text(_s(context, 'Module en cours de construction. Aucune action n\'est simulée.', 'Module under construction. No action is simulated.'), style: SonaGlass.body(size: 11, c: SonaGlass.ink)))])),
              const SizedBox(height: 16),
              GlassButton(label: _s(context, 'Fermer', 'Close'), primary: false, expanded: true, onTap: () => Navigator.pop(context)),
            ])))));
}

class _AlertsSheet extends StatelessWidget {
  const _AlertsSheet({required this.alerts, required this.onCreate});
  final List<(IconData, Color, String)> alerts;
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(initialChildSize: 0.5, minChildSize: 0.3, maxChildSize: 0.85, expand: false,
        builder: (_, ctrl) => ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(color: Colors.white.withValues(alpha: 0.97),
            child: Column(children: [
              const SizedBox(height: 8),
              Container(width: 38, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(3))),
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 12, 8), child: Row(children: [
                Expanded(child: Text(_s(context, 'Alertes & actions', 'Alerts & actions'), style: SonaGlass.display(size: 16))),
                GlassIconButton(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
              ])),
              const Divider(height: 1, color: SonaGlass.line),
              Expanded(child: alerts.isEmpty
                  ? Center(child: Text(_s(context, 'Rien à signaler. Tout est à jour.', 'All clear. Everything is up to date.'), style: SonaGlass.body()))
                  : ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
                      for (final a in alerts) Padding(padding: const EdgeInsets.only(bottom: 8), child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)), child: Row(children: [
                        Container(width: 34, height: 34, decoration: BoxDecoration(color: a.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Icon(a.$1, size: 17, color: a.$2)),
                        const SizedBox(width: 10), Expanded(child: Text(a.$3, style: SonaGlass.body(size: 12, c: SonaGlass.ink))),
                      ]))),
                      const SizedBox(height: 6),
                      GlassButton(label: _s(context, 'Nouveau projet', 'New project'), icon: Icons.add_rounded, expanded: true, onTap: () { Navigator.pop(context); onCreate(); }),
                    ])),
            ])))));
}

class _ProjectPickerSheet extends StatelessWidget {
  const _ProjectPickerSheet({required this.projects, required this.title});
  final List<ThixProject> projects;
  final String title;
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(initialChildSize: 0.5, minChildSize: 0.35, maxChildSize: 0.85, expand: false,
        builder: (_, ctrl) => ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
          child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Container(color: Colors.white.withValues(alpha: 0.97),
            child: Column(children: [
              const SizedBox(height: 8),
              Container(width: 38, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(3))),
              Padding(padding: const EdgeInsets.fromLTRB(20, 12, 10, 8), child: Row(children: [
                Expanded(child: Text(title, style: SonaGlass.display(size: 16))),
                TextButton.icon(onPressed: () { Navigator.pop(context); context.push(ThixIARoutes.createProject); }, icon: const Icon(Icons.add_rounded, size: 16), label: Text(_s(context, 'Nouveau', 'New'), style: SonaGlass.label(c: SonaGlass.blue, w: FontWeight.w800))),
              ])),
              const Divider(height: 1, color: SonaGlass.line),
              Expanded(child: ListView.builder(controller: ctrl, padding: const EdgeInsets.symmetric(vertical: 6), itemCount: projects.length, itemBuilder: (_, i) {
                final p = projects[i];
                return ListTile(dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                  leading: Container(width: 38, height: 38, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.folder_rounded, color: SonaGlass.deep, size: 19)),
                  title: Text(_Sanitizer.text(p.name, maxLength: _kMaxName), maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13.5)),
                  subtitle: Text('${_Sanitizer.text(p.projectCode, maxLength: _kMaxCode)} · ${(p.progress * 100).round()}%', style: SonaGlass.body(size: 11.5)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: SonaGlass.soft, size: 20),
                  onTap: () => Navigator.pop(context, p));
              })),
            ])))));
}
