// SONA S.I — Accueil, thème « Iris » : équilibré, lisible, KPI colorés.
// Avatar top bar → ProfilePage (déconnexion, suppression, édition, langue).
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_guard.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/active_project_provider.dart';
import './test_lab/test_lab_home_page.dart';
import './profile_page.dart';

// ── Design tokens « Iris » ───────────────────────────────────────────────
abstract final class SonaDesign {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const mist = Color(0xFFF4F1FB);
  static const iris = Color(0xFF6C4CF1);
  static const orchid = Color(0xFFA45CF6);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);
  static const amber = Color(0xFFE8833A);
  static const maxW = 720.0;
  static const grad = LinearGradient(
    colors: [iris, orchid],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static TextStyle text(double size, {Color c = ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w, height: h, letterSpacing: ls);
}

abstract final class _C {
  static const bg = SonaDesign.bg;
  static const ink = SonaDesign.ink;
  static const soft = SonaDesign.soft;
  static const line = SonaDesign.line;
  static const mist = SonaDesign.mist;
  static const iris = SonaDesign.iris;
  static const orchid = SonaDesign.orchid;
  static const coral = SonaDesign.coral;
  static const mint = SonaDesign.mint;
  static const amber = SonaDesign.amber;
  static const maxW = SonaDesign.maxW;
  static const grad = SonaDesign.grad;
}

TextStyle _ts(double size, {Color c = _C.ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
    SonaDesign.text(size, c: c, w: w, h: h, ls: ls);

// ── Langue ───────────────────────────────────────────────────────────────
String? _selLang;

extension _L10n on BuildContext {
  String t(String fr, String en, [String? sw]) {
    final code = _selLang ?? Localizations.maybeLocaleOf(this)?.languageCode ?? 'fr';
    return switch (code) {
      'fr' => fr,
      'sw' => sw ?? en,
      _ => en,
    };
  }
}

String _clean(Object? v, [int max = 60]) {
  final s = (v?.toString() ?? '').replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
  return s.length > max ? s.substring(0, max) : s;
}

String _err(Object e) {
  final m = e.toString();
  return m.length > 120 ? '${m.substring(0, 120)}…' : m;
}

class _Mod {
  const _Mod(this.icon, this.title, this.sub, this.onTap, {this.color = _C.iris, this.soon = false});
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  final Color color;
  final bool soon;
}

// ── Providers ────────────────────────────────────────────────────────────
final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return const AsyncValue<List<ThixProject>>.data(<ThixProject>[]);
  return ref.watch(projectsProvider).when(
        loading: () => const AsyncValue.loading(),
        error: (e, s) => AsyncValue.error(e, s),
        data: (d) {
          if (uid == null || !d.any((p) => p.ownerId.isNotEmpty)) return AsyncValue.data(d);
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
        .eq('id', user.id)
        .maybeSingle();
    if (row != null) return row;
  } catch (_) {}
  return {
    'id': user.id,
    'display_name': _clean(user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Utilisateur'),
    'avatar_url': user.userMetadata?['avatar_url'],
  };
});

// ── Page ─────────────────────────────────────────────────────────────────
class ThixIaHomePage extends ConsumerStatefulWidget {
  const ThixIaHomePage({super.key});
  @override
  ConsumerState<ThixIaHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<ThixIaHomePage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (Supabase.instance.client.auth.currentSession != null) {
        ref.read(projectsProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String m, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(m, style: _ts(13, c: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ));
  }

  Future<T?> _sheet<T>(String title, List<Widget> Function(BuildContext) children) => showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(maxWidth: _C.maxW),
        builder: (ctx) => _Sheet(title: title, children: children(ctx)),
      );

  void _newProject() {
    HapticFeedback.mediumImpact();
    context.push(ThixIARoutes.createProject);
  }

  // ✅ Ouvre la page de profil (déconnexion, suppression, édition, langue)
  void _openProfile() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ProfilePage()),
    );
  }

  // ✅ NOUVEAU : Ouvre le portefeuille d'entreprises (thix_portfolio)
  void _openPortfolio() {
    HapticFeedback.selectionClick();
    _guard('/portfolio', () async {
      if (mounted) context.push('/portfolio');
    });
  }

  Future<ThixProject?> _pick(String title) async {
    final projects = ref.read(_myProjectsProvider).valueOrNull ?? <ThixProject>[];
    if (projects.isEmpty) {
      final go = await _sheet<bool>(context.t('Aucun projet', 'No project', 'Hakuna mradi'), (ctx) => [
            Text(context.t('Créez un projet avant de lancer une analyse.', 'Create a project before starting an analysis.', 'Unda mradi kabla ya kuanza uchambuzi.'),
                style: _ts(13, c: _C.soft)),
            const SizedBox(height: 16),
            _Btn(context.t('Créer un projet', 'Create a project', 'Unda mradi'), () => Navigator.pop(ctx, true)),
          ]);
      if (go == true && mounted) _newProject();
      return null;
    }
    final sel = await _sheet<ThixProject>(title, (ctx) => [
          for (final p in projects)
            _Row(
              icon: Icons.folder_outlined,
              title: _clean(p.name),
              sub: '${_clean(p.projectCode, 24)} · ${(p.progress * 100).round()}%',
              onTap: () => Navigator.pop(ctx, p),
            ),
          const SizedBox(height: 8),
          _Btn(context.t('Nouveau projet', 'New project', 'Mradi mpya'), () {
            Navigator.pop(ctx);
            _newProject();
          }, light: true),
        ]);
    if (sel == null || !mounted) return null;
    await ref.read(activeProjectProvider.notifier).setActive(sel.projectCode);
    return mounted ? sel : null;
  }

  Future<void> _with(void Function(ThixProject) then) async {
    final p = await _pick(context.t('Choisir un projet', 'Select a project', 'Chagua mradi'));
    if (p != null && mounted) then(p);
  }

  Future<void> _quick(ThixQuickAction action) async {
    final title = switch (action) {
      ThixQuickAction.idea => context.t('Diagnostic', 'Diagnosis', 'Uchunguzi'),
      ThixQuickAction.market => context.t('Analyse de marché', 'Market analysis', 'Uchambuzi wa soko'),
      ThixQuickAction.businessPlan => context.t('Analyse financière', 'Financial analysis', 'Uchambuzi wa fedha'),
      ThixQuickAction.legal => context.t('Analyse juridique', 'Legal analysis', 'Uchambuzi wa kisheria'),
    };
    final p = await _pick(title);
    if (p == null || !mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: _C.iris, strokeWidth: 3)),
    );
    try {
      final a = ref.read(analysesProvider.notifier);
      switch (action) {
        case ThixQuickAction.idea:
        case ThixQuickAction.market:
          await a.startMarketAnalysis(country: p.country, sector: p.sector);
        case ThixQuickAction.businessPlan:
          await a.startFinanceAnalysis(inputs: {'sector': p.sector, 'country': p.country});
        case ThixQuickAction.legal:
          await a.startLegalAnalysis(jurisdiction: p.country, sector: p.sector);
      }
      nav.pop();
      if (!mounted) return;
      _toast(context.t('Analyse démarrée', 'Analysis started', 'Uchambuzi umeanza'), _C.mint);
      context.push(ThixIARoutes.projectDetailPath(p.projectCode));
    } catch (e) {
      nav.pop();
      if (mounted) _toast('${context.t('Erreur', 'Error', 'Hitilafu')} : ${_err(e)}', _C.coral);
    }
  }

  void _info(String title, String phase, String desc, List<String> features) {
    _sheet<void>(title, (ctx) => [
          Text('${context.t('Bientôt', 'Soon', 'Hivi karibuni')} · $phase', style: _ts(12, c: _C.coral, w: FontWeight.w700)),
          const SizedBox(height: 10),
          Text(desc, style: _ts(13, h: 1.45)),
          const SizedBox(height: 14),
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.check_rounded, size: 16, color: _C.mint),
                const SizedBox(width: 9),
                Expanded(child: Text(f, style: _ts(12.5, h: 1.35))),
              ]),
            ),
          Text(context.t('Module en construction. Aucune action n’est simulée.', 'Module under construction. No action is simulated.'),
              style: _ts(11, c: _C.soft)),
          const SizedBox(height: 14),
          _Btn(context.t('Fermer', 'Close', 'Funga'), () => Navigator.pop(ctx), light: true),
        ]);
  }

  void _testLab() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TestLabHomePage()),
    );
  }

  Future<void> _guard(String fromRoute, Future<void> Function() action) async {
    if (Supabase.instance.client.auth.currentSession != null) {
      await action();
      return;
    }
    final ok = await AuthGuard.ensureSignedIn(
      context,
      message: 'Connectez-vous pour utiliser cette fonctionnalité.',
      openLogin: () async {
        if (!mounted) return;
        await context.push('/login?from=${Uri.encodeComponent(fromRoute)}');
      },
    );
    if (ok && mounted) {
      await action();
    }
  }

  List<(IconData, Color, String)> _alerts(List<ThixProject> projects) => [
        if (projects.isEmpty)
          (Icons.rocket_launch_outlined, _C.iris,
              context.t('Créez votre premier projet pour démarrer.', 'Create your first project to begin.', 'Unda mradi wako wa kwanza kuanza.')),
        for (final p in projects)
          if (!p.isActive)
            (Icons.edit_note_rounded, _C.amber,
                context.t('${p.name} est en brouillon : lancez une analyse.', '${p.name} is a draft: run an analysis.', '${p.name} ni rasimu: anzisha uchambuzi.'))
          else if (p.progress < 0.5)
            (Icons.trending_up_rounded, _C.coral,
                context.t('${p.name} : ${(p.progress * 100).round()} %, complétez le diagnostic.', '${p.name}: ${(p.progress * 100).round()}%, complete the diagnosis.', '${p.name}: ${(p.progress * 100).round()}%, kamilisha uchunguzi.')),
      ];

  void _openAlerts(List<(IconData, Color, String)> alerts) {
    _sheet<void>(context.t('Alertes', 'Alerts', 'Tahadhari'), (ctx) => [
          if (alerts.isEmpty) Text(context.t('Tout est à jour.', 'Everything is up to date.', 'Kila kitu ni sawa.'), style: _ts(13, c: _C.soft)),
          for (final a in alerts) _Row(icon: a.$1, color: a.$2, title: a.$3, lines: 3),
        ]);
  }

  // ── Modules ────────────────────────────────────────────────────────────
  List<_Mod> _modules() {
    void go(String Function(ThixProject) path) => _with((p) => context.push(path(p)));

    return switch (_tab) {
      0 => [
          _Mod(Icons.health_and_safety_outlined, context.t('Diagnostic', 'Diagnosis', 'Uchunguzi'),
              context.t('Maturité et forces', 'Maturity & strengths', 'Ukomavu'), () => _quick(ThixQuickAction.idea)),
          _Mod(Icons.query_stats_rounded, context.t('Marché', 'Market', 'Soko'), 'TAM·SAM·SOM',
              () => _quick(ThixQuickAction.market), color: _C.coral),
          _Mod(Icons.payments_outlined, 'Finance', context.t('Scénarios et seuil', 'Scenarios & break-even', 'Hali'),
              () => _quick(ThixQuickAction.businessPlan), color: _C.mint),
          _Mod(Icons.gavel_rounded, context.t('Réglementaire', 'Regulatory', 'Udhibiti'),
              context.t('Lois et licences', 'Laws & licenses', 'Sheria'), () => _quick(ThixQuickAction.legal), color: _C.amber),
          _Mod(Icons.flag_outlined, context.t('Stratégie', 'Strategy', 'Mkakati'), 'SWOT · Porter',
              () => go((p) => ThixIARoutes.withCode(ThixIARoutes.strategy, p.projectCode)), color: _C.orchid),
        ],
      1 => [
          _Mod(Icons.description_outlined, 'Business Plan', context.t('Dossier complet', 'Full dossier', 'Faili kamili'),
              () => go((p) => ThixIARoutes.businessPath(p.projectCode))),
          _Mod(Icons.folder_open_rounded, 'Documents', 'Studio & exports',
              () => go((p) => ThixIARoutes.documentsPath(p.projectCode)), color: _C.amber),
          _Mod(Icons.picture_as_pdf_outlined, context.t('Rapports', 'Reports', 'Ripoti'),
              context.t('PDF et partage', 'PDF & sharing', 'PDF'),
              () => go((p) => ThixIARoutes.reportsPath(p.projectCode)), color: _C.coral),
          _Mod(Icons.design_services_outlined, 'Design', 'UX/UI & prototype',
              () => go((p) => ThixIARoutes.withCode(ThixIARoutes.design, p.projectCode)), color: _C.mint),
          // ✅ NOUVEAU : Tuile Portefeuille d'entreprises
          _Mod(Icons.business_center_outlined, 'Portefeuille', context.t('Mes entreprises', 'My businesses', 'Biashara zangu'),
              _openPortfolio, color: _C.orchid),
        ],
      2 => [
          _Mod(Icons.rocket_launch_outlined, context.t('Exécution', 'Execution', 'Utekelezaji'),
              context.t('Tâches et KPI', 'Tasks & KPIs', 'Kazi & KPI'),
              () => go((p) => '${ThixIARoutes.projectDetailPath(p.projectCode)}/execution')),
          _Mod(Icons.forum_outlined, 'Copilot', context.t('Suivi permanent', 'Ongoing coaching', 'Ufuatiliaji'),
              () => go((p) => ThixIARoutes.chatPath(p.projectCode)), color: _C.coral),
          _Mod(Icons.travel_explore_rounded, context.t('Recherche', 'Research', 'Utafiti'),
              context.t('Sources et faits', 'Sources & facts', 'Vyanzo'),
              () => go((p) => ThixIARoutes.researchPath(p.projectCode)), color: _C.mint),
        ],
      _ => [
          _Mod(Icons.emoji_events_outlined, context.t('Opportunités', 'Opportunities', 'Fursa'),
              context.t('Subventions et concours', 'Grants & contests', 'Ruzuku'),
              () => _info(context.t('Opportunités', 'Opportunities', 'Fursa'), 'Phase 6',
                  context.t('Subventions, appels à projets, concours, incubateurs et financement, avec critères et dates vérifiés.', 'Grants, calls, contests, incubators and funding, with verified criteria and deadlines.'),
                  [context.t('Adéquation expliquée', 'Explained fit'), context.t('Checklist de candidature', 'Application checklist')]),
              color: _C.amber, soon: true),
          _Mod(Icons.handshake_outlined, 'Matching', context.t('Investisseurs et mentors', 'Investors & mentors', 'Wawekezaji'),
              () => _info('Business Matching', 'Phase 6',
                  context.t('Mentors, investisseurs, talents et partenaires, avec consentement et suivi.', 'Mentors, investors, talents and partners, with consent and tracking.'),
                  [context.t('Pertinence expliquée', 'Explained relevance'), context.t('Coordonnées protégées', 'Protected contacts')]),
              color: _C.coral, soon: true),
          _Mod(Icons.trending_up_rounded, 'Investor Readiness', context.t('Préparation à la levée', 'Funding readiness', 'Utayari'),
              () => _info('Investor Readiness', 'Phase 6',
                  context.t('Évaluez la préparation à l’investissement, sans garantie de financement.', 'Assess investment readiness, without any funding guarantee.'),
                  [context.t('Questions d’investisseurs simulées', 'Simulated investor questions'), context.t('Documents manquants', 'Missing documents')]),
              color: _C.mint, soon: true),
        ],
    };
  }

  // ── Top bar fixe ───────────────────────────────────────────────────────
  Widget _topBar(String name, String photo) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Material(
            color: Colors.white.withValues(alpha: 0.82),
            child: Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _C.line))),
              child: SafeArea(
                bottom: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _C.maxW),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('SONA S.I', style: _ts(10.5, c: _C.iris, w: FontWeight.w800, ls: 0.3)),
                            const SizedBox(height: 2),
                            Text(
                              '${context.t('Bonjour', 'Hello', 'Habari')}, $name',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _ts(17, w: FontWeight.w700, ls: -0.3),
                            ),
                          ]),
                        ),
                        _langSelector(),
                        const SizedBox(width: 8),
                        Semantics(
                          button: true,
                          label: context.t('Mon profil', 'My profile', 'Wasifu wangu'),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _guard('/thix-ia/profile', () async => _openProfile()),
                              child: CircleAvatar(
                                radius: 17,
                                backgroundColor: _C.line,
                                foregroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
                                child: Text(
                                  name.isEmpty ? 'S' : name.characters.first.toUpperCase(),
                                  style: _ts(13, c: _C.iris, w: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _langSelector() {
    final current = _selLang ?? Localizations.maybeLocaleOf(context)?.languageCode ?? 'fr';
    final label = switch (current) { 'fr' => 'FR', 'sw' => 'SW', _ => 'EN' };
    return PopupMenuButton<String>(
      tooltip: context.t('Langue', 'Language', 'Lugha'),
      initialValue: current,
      onSelected: (v) => setState(() => _selLang = v),
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (_) => [
        _langItem('fr', 'Français', '🇫🇷'),
        _langItem('en', 'English', '🇬🇧'),
        _langItem('sw', 'Kiswahili', '🇹🇿'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language_rounded, size: 15, color: _C.iris),
          const SizedBox(width: 5),
          Text(label, style: _ts(11, c: _C.iris, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _langItem(String code, String label, String flag) => PopupMenuItem<String>(
        value: code,
        height: 40,
        child: Row(children: [
          Text(flag, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 8),
          Text(label, style: _ts(13, w: FontWeight.w600)),
        ]),
      );

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(_myProjectsProvider);
    final profile = ref.watch(thixIaCurrentProfileProvider).valueOrNull;
    final active = ref.watch(activeProjectProvider).value;
    final actions = ref.watch(activeProjectNextActionsProvider);
    final analyses = ref.watch(lastAnalysesProvider);
    final projects = mine.valueOrNull ?? const <ThixProject>[];
    final alerts = _alerts(projects);
    final name = _clean(profile?['display_name'] ?? profile?['full_name'] ?? context.t('à vous', 'there', 'rafiki'));
    final photo = (profile?['avatar_url'] ?? profile?['photo_url'])?.toString() ?? '';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: _C.bg,
        extendBody: true,
        bottomNavigationBar: _NavBar(
          alertCount: alerts.length,
          onHome: () {
            if (_scroll.hasClients) {
              _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
            }
          },
          onProjects: () => _guard(ThixIARoutes.projects, () async { if (mounted) context.push(ThixIARoutes.projects); }),
          onCreate: _newProject,
          onLab: _testLab,
          onAlerts: () => _openAlerts(alerts),
        ),
        body: Stack(children: [
          const Positioned(top: -90, right: -70, child: _Halo(_C.orchid, 260)),
          const Positioned(top: 180, left: -100, child: _Halo(_C.coral, 220)),
          Column(children: [
            _topBar(name, photo),
            Expanded(
              child: Builder(builder: (inner) {
                final pad = MediaQuery.of(inner).padding;
                return RefreshIndicator(
                  color: _C.iris,
                  onRefresh: () async {
                    ref.invalidate(thixIaCurrentProfileProvider);
                    await ref.read(projectsProvider.notifier).refresh();
                  },
                  child: ListView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(14, 12, 14, pad.bottom + 18),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: _C.maxW),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            _hero(active, actions, projects.isNotEmpty),
                            const SizedBox(height: 10),
                            _kpis(projects),
                            const SizedBox(height: 16),
                            _tabs(),
                            const SizedBox(height: 12),
                            _grid(_modules()),
                            const SizedBox(height: 12),
                            // ✅ NOUVEAU : Accès direct au portefeuille d'entreprises
                            _Glass(
                              child: _Row(
                                icon: Icons.business_center_outlined,
                                color: _C.orchid,
                                title: 'SONA PORTFOLIO',
                                sub: context.t('Créez et gérez vos vitrines d\'entreprises', 'Create and manage your business pages', 'Unda na simamia biashara zako'),
                                onTap: _openPortfolio,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _Glass(
                              child: _Row(
                                icon: Icons.science_outlined,
                                color: _C.mint,
                                title: 'SONA TEST LAB',
                                sub: context.t('Testez vos produits avec de vrais testeurs', 'Test your products with real testers', 'Jaribu bidhaa zako'),
                                onTap: () => _guard('/thix-ia/test-lab', () async => _testLab()),
                              ),
                            ),
                            if (actions.isNotEmpty) ...[
                              _title(context.t('Prochaines actions', 'Next actions', 'Hatua zinazofuata')),
                              _Glass(
                                child: Column(children: [
                                  for (final a in actions.take(4))
                                    _Row(
                                      icon: Icons.arrow_forward_rounded,
                                      color: _C.soft,
                                      title: a,
                                      lines: 3,
                                      onTap: active == null ? null : () => context.push(ThixIARoutes.projectDetailPath(active.projectCode)),
                                    ),
                                ]),
                              ),
                            ],
                            if (analyses.isNotEmpty) ...[
                              _title(context.t('Analyses récentes', 'Recent analyses', 'Uchambuzi wa karibuni')),
                              _Glass(child: Column(children: [for (final a in analyses) _analysis(a)])),
                            ],
                            _title(context.t('Mes projets', 'My projects', 'Miradi yangu'),
                                onAll: () => _guard(ThixIARoutes.projects, () async { if (mounted) context.push(ThixIARoutes.projects); })),
                            _searchField(),
                            const SizedBox(height: 10),
                            _projects(mine),
                          ]),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ]),
        ]),
      ),
    );
  }

  // ── Sections ───────────────────────────────────────────────────────────
  Widget _grid(List<_Mod> mods) => LayoutBuilder(builder: (context, box) {
        const gap = 8.0;
        final int cols;
        if (box.maxWidth >= 600) {
          cols = mods.length;
        } else if (mods.length == 4) {
          cols = 2;
        } else {
          cols = 3;
        }
        final width = ((box.maxWidth - gap * (cols - 1)) / cols).floorToDouble();
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: gap,
          children: [for (final m in mods) SizedBox(width: width, child: _Tile(m))],
        );
      });

  Widget _title(String text, {VoidCallback? onAll}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: _ts(15, w: FontWeight.w700))),
          if (onAll != null)
            TextButton(
              onPressed: onAll,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(context.t('Tout voir', 'See all', 'Ona zote'), style: _ts(12, c: _C.iris, w: FontWeight.w700)),
            ),
        ]),
      );

  Widget _hero(ThixProject? p, List<String> actions, bool hasProjects) {
    final progress = (p?.progress ?? 0).clamp(0.0, 1.0).toDouble();
    final title = p != null
        ? _clean(p.name)
        : hasProjects
            ? context.t('Sélectionnez un projet', 'Select a project', 'Chagua mradi')
            : context.t('Lancez votre premier projet', 'Start your first project', 'Anzisha mradi wako wa kwanza');

    final sub = p != null
        ? (actions.isEmpty
            ? context.t('Lancez une analyse pour obtenir vos prochaines actions.', 'Run an analysis to get your next actions.', 'Anzisha uchambuzi kupata hatua zinazofuata.')
            : null)
        : context.t('SONA challenge vos hypothèses et construit votre plan d’action.', 'SONA challenges your assumptions and builds your action plan.', 'SONA inapinga dhana zako na kujenga mpango wako.');

    return _Glass(
      blur: true,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => _pick(context.t('Changer de projet', 'Switch project', 'Badilisha mradi')),
          borderRadius: BorderRadius.circular(8),
          child: Row(children: [
            Expanded(
              child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(16, w: FontWeight.w700, ls: -0.3)),
            ),
            const Icon(Icons.unfold_more_rounded, size: 20, color: _C.soft),
          ]),
        ),
        if (p != null)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('${p.sector} · ${p.country}', style: _ts(11.5, c: _C.soft)),
          ),
        if (sub != null) ...[
          const SizedBox(height: 8),
          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(12.5, c: _C.soft, h: 1.4)),
        ],
        if (p != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: progress, minHeight: 5, color: _C.iris, backgroundColor: _C.line),
              ),
            ),
            const SizedBox(width: 10),
            Text('${(progress * 100).round()} %', style: _ts(12, c: _C.iris, w: FontWeight.w800)),
          ]),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: p != null
                ? _Btn(context.t('Continuer', 'Continue', 'Endelea'), () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)))
                : _Btn(
                    hasProjects ? context.t('Choisir', 'Select', 'Chagua') : context.t('Créer un projet', 'Create project', 'Unda mradi'),
                    hasProjects ? () => _pick(context.t('Choisir un projet', 'Select a project', 'Chagua mradi')) : _newProject,
                  ),
          ),
          if (p != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: _Btn(
                context.t('Analyser', 'Analyze', 'Chambua'),
                () => context.push(ThixIARoutes.analysisPath(p.projectCode)),
                outline: true,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              tooltip: 'Copilot',
              icon: const Icon(Icons.forum_outlined, size: 20, color: _C.iris),
              onPressed: () => context.push(ThixIARoutes.chatPath(p.projectCode)),
            ),
          ],
        ]),
      ]),
    );
  }

  Widget _kpis(List<ThixProject> list) {
    final analyses = list.fold<int>(0, (s, p) => s + p.analysesCount);
    final avg = list.isEmpty ? 0 : (list.fold<double>(0, (s, p) => s + p.progress) / list.length * 100).round();
    Widget kpi(String value, String label, Color c) => Expanded(
          child: Column(children: [
            Text(value, style: _ts(18, c: c, w: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, c: _C.soft, w: FontWeight.w500)),
          ]),
        );
    return _Glass(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(children: [
        kpi('${list.length}', context.t('Projets', 'Projects', 'Miradi'), _C.iris),
        kpi('$analyses', 'Analyses', _C.coral),
        kpi('${list.where((p) => p.isActive).length}', context.t('Actifs', 'Active', 'Hai'), _C.mint),
        kpi('$avg %', context.t('Progression', 'Progress', 'Maendeleo'), _C.amber),
      ]),
    );
  }

  Widget _tabs() {
    final labels = [
      context.t('Analyser', 'Analyze', 'Chambua'),
      context.t('Construire', 'Build', 'Jenga'),
      context.t('Exécuter', 'Execute', 'Tekeleza'),
      context.t('Développer', 'Grow', 'Kuza'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: _C.mist, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: _tab == i,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _tab == i ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _tab == i
                        ? [BoxShadow(color: _C.iris.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 2))]
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(labels[i], style: _ts(12.5, c: _tab == i ? _C.iris : _C.soft, w: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _analysis(ProjectAnalysis a) {
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => (context.t('Terminé', 'Done', 'Imekamilika'), _C.mint),
      AnalysisStatus.running || AnalysisStatus.queued => (context.t('En cours', 'Running', 'Inaendelea'), _C.iris),
      AnalysisStatus.failed => (context.t('Échec', 'Failed', 'Imeshindwa'), _C.coral),
      AnalysisStatus.cancelled => (context.t('Annulée', 'Cancelled', 'Imeghairiwa'), _C.soft),
    };
    return _Row(icon: Icons.insights_rounded, color: color, title: '${a.title ?? a.type}', sub: label);
  }

  Widget _searchField() => _Glass(
        child: TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          style: _ts(13),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded, size: 19, color: _C.soft),
            prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 42),
            hintText: context.t('Rechercher un projet…', 'Search a project…', 'Tafuta mradi…'),
            hintStyle: _ts(12.5, c: _C.soft),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            isDense: true,
          ),
        ),
      );

  Widget _projects(AsyncValue<List<ThixProject>> mine) => mine.when(
        loading: () => const Center(
            child: Padding(padding: EdgeInsets.all(18), child: CircularProgressIndicator(color: _C.iris, strokeWidth: 2.5))),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(8),
          child: Text('${context.t('Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia')} : ${_err(e)}',
              style: _ts(12.5, c: _C.coral)),
        ),
        data: (list) {
          final q = _query.trim().toLowerCase();
          final found = list
              .where((p) => q.isEmpty || '${p.name} ${p.projectCode} ${p.sector}'.toLowerCase().contains(q))
              .take(6)
              .toList();
          if (found.isEmpty) {
            return _Glass(
              child: _Row(
                icon: Icons.folder_open_rounded,
                title: q.isEmpty ? context.t('Créer un projet', 'Create a project', 'Unda mradi') : context.t('Aucun résultat', 'No results', 'Hakuna matokeo'),
                onTap: q.isEmpty ? _newProject : null,
              ),
            );
          }
          return _Glass(
            child: Column(children: [
              for (final p in found)
                _Row(
                  icon: Icons.folder_outlined,
                  color: p.isActive ? _C.mint : (p.isArchived ? _C.soft : _C.amber),
                  title: _clean(p.name),
                  sub: '${_clean(p.projectCode, 24)} · ${p.sector} · ${(p.progress * 100).round()} %',
                  badge: p.isActive
                      ? context.t('Actif', 'Active', 'Hai')
                      : (p.isArchived ? context.t('Archivé', 'Archived', 'Imehifadhiwa') : context.t('Brouillon', 'Draft', 'Rasimu')),
                  onTap: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                ),
            ]),
          );
        },
      );
}

// ── Composants ───────────────────────────────────────────────────────────
class _Tile extends StatelessWidget {
  const _Tile(this.m);
  final _Mod m;

  @override
  Widget build(BuildContext context) => _Glass(
        child: InkWell(
          onTap: m.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 86),
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Badge(
                isLabelVisible: m.soon,
                backgroundColor: _C.mist,
                offset: const Offset(12, -5),
                label: Text('Bientôt', style: _ts(7.5, c: _C.soft, w: FontWeight.w800, ls: 0.2)),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: m.color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(m.icon, size: 17, color: m.color),
                ),
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(m.title, style: _ts(12, w: FontWeight.w700), maxLines: 1),
              ),
              const SizedBox(height: 2),
              Text(
                m.sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _ts(10, c: _C.soft, h: 1.2),
              ),
            ]),
          ),
        ),
      );
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = EdgeInsets.zero, this.blur = false});
  final Widget child;
  final EdgeInsets padding;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: blur ? 0.6 : 0.78),
        borderRadius: radius,
        border: Border.all(color: Colors.white, width: 1.1),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (blur) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: _C.iris.withValues(alpha: 0.07), blurRadius: 12, blurStyle: BlurStyle.outer)],
      ),
      child: ClipRRect(borderRadius: radius, child: body),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo(this.color, this.size);
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.12), color.withValues(alpha: 0)]),
            ),
          ),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.sub, this.badge, this.onTap, this.color = _C.iris, this.lines = 1});
  final IconData icon;
  final String title;
  final String? sub, badge;
  final VoidCallback? onTap;
  final Color color;
  final int lines;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: lines, overflow: TextOverflow.ellipsis, style: _ts(13.5, w: FontWeight.w600)),
                if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11.5, c: _C.soft, h: 1.3)),
              ]),
            ),
            if (badge != null) Text(badge!, style: _ts(10.5, c: color, w: FontWeight.w700)),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 18, color: _C.soft),
          ]),
        ),
      );
}

class _Btn extends StatelessWidget {
  const _Btn(this.label, this.onTap, {this.outline = false, this.light = false});
  final String label;
  final VoidCallback onTap;
  final bool outline;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final fg = outline ? _C.ink : (light ? _C.iris : Colors.white);
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 40,
        decoration: BoxDecoration(
          gradient: (!outline && !light) ? _C.grad : null,
          color: outline ? Colors.white : (light ? _C.iris.withValues(alpha: 0.09) : null),
          border: outline ? Border.all(color: _C.line, width: 1.1) : null,
          borderRadius: BorderRadius.circular(13),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Center(
            child: Text(label, maxLines: 1, style: _ts(13, c: fg, w: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Material(
            color: Colors.white.withValues(alpha: 0.92),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: _C.line, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(height: 14),
                  Text(title, style: _ts(16, w: FontWeight.w700)),
                  const SizedBox(height: 10),
                  ...children,
                ]),
              ),
            ),
          ),
        ),
      );
}

// ── Barre de navigation ──────────────────────────────────────────────────
class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.alertCount,
    required this.onHome,
    required this.onProjects,
    required this.onCreate,
    required this.onLab,
    required this.onAlerts,
  });
  final int alertCount;
  final VoidCallback onHome, onProjects, onCreate, onLab, onAlerts;

  Widget _item(String label, Widget icon, VoidCallback onTap, {bool selected = false}) => Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 52,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? _C.iris.withValues(alpha: 0.10) : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: icon,
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: _ts(11, c: selected ? _C.iris : _C.ink, w: selected ? FontWeight.w700 : FontWeight.w500)),
              ),
            ]),
          ),
        ),
      );

  Icon _icon(IconData i, [Color c = _C.ink]) => Icon(i, size: 21, color: c);

  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Material(
            color: Colors.white.withValues(alpha: 0.82),
            child: Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: _C.line))),
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _C.maxW),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                      child: Row(children: [
                        _item(context.t('Accueil', 'Home', 'Nyumbani'), _icon(Icons.home_outlined, _C.iris), onHome, selected: true),
                        _item(context.t('Projets', 'Projects', 'Miradi'), _icon(Icons.folder_outlined), onProjects),
                        _item(
                          context.t('Créer', 'Create', 'Unda'),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(gradient: _C.grad, shape: BoxShape.circle),
                            child: _icon(Icons.add_rounded, Colors.white),
                          ),
                          onCreate,
                        ),
                        _item('Test Lab', _icon(Icons.science_outlined), onLab),
                        _item(
                          context.t('Alertes', 'Alerts', 'Tahadhari'),
                          Badge(
                            isLabelVisible: alertCount > 0,
                            backgroundColor: _C.coral,
                            label: Text('$alertCount', style: _ts(10, c: Colors.white, w: FontWeight.w700)),
                            child: _icon(Icons.notifications_none_rounded),
                          ),
                          onAlerts,
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
