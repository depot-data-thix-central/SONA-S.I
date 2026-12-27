// SONA S.I — Accueil : un seul panneau d'icônes rondes, traduction FR / EN / SW.
import 'dart:async';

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
  static const grad = LinearGradient(colors: [iris, orchid], begin: Alignment.topLeft, end: Alignment.bottomRight);

  static TextStyle text(double size, {Color c = ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
      TextStyle(fontSize: size, color: c, fontWeight: w, height: h, letterSpacing: ls);
}

TextStyle _ts(double size, {Color c = SonaDesign.ink, FontWeight w = FontWeight.w400, double? h}) =>
    SonaDesign.text(size, c: c, w: w, h: h);

String? _selLang;

extension _L10n on BuildContext {
  String get lang => _selLang ?? Localizations.maybeLocaleOf(this)?.languageCode ?? 'fr';

  /// Les trois langues sont obligatoires : aucune traduction ne peut manquer.
  String t(String fr, String en, String sw) => switch (lang) { 'fr' => fr, 'sw' => sw, _ => en };
}

String _clean(Object? v, [int max = 60]) {
  final s = (v?.toString() ?? '').replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
  return s.length > max ? s.substring(0, max) : s;
}

typedef _Tool = (IconData icon, String label, VoidCallback onTap, bool soon);

final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return const AsyncValue<List<ThixProject>>.data(<ThixProject>[]);
  return ref.watch(projectsProvider).when(
        loading: () => const AsyncValue.loading(),
        error: (e, s) => AsyncValue.error(e, s),
        data: (d) => AsyncValue.data(d.any((p) => p.ownerId.isNotEmpty) ? d.where((p) => p.ownerId == uid).toList() : d),
      );
});

enum ThixQuickAction { idea, market, businessPlan, legal }

final thixIaCurrentProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return null;
  try {
    final row = await Supabase.instance.client
        .from('profiles')
        .select('id, display_name, full_name, avatar_url, photo_url')
        .eq('id', user.id)
        .maybeSingle();
    if (row != null) return row;
  } catch (_) {}
  return {
    'id': user.id,
    'display_name': _clean(user.userMetadata?['display_name'] ?? user.email?.split('@').first),
    'avatar_url': user.userMetadata?['avatar_url'],
  };
});

class ThixIaHomePage extends ConsumerStatefulWidget {
  const ThixIaHomePage({super.key});
  @override
  ConsumerState<ThixIaHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<ThixIaHomePage> {
  final _scroll = ScrollController();
  String _query = '';
  bool _all = false;

  bool get _hasSession => Supabase.instance.client.auth.currentSession != null;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted && _hasSession) ref.read(projectsProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // ── Actions ────────────────────────────────────────────────────────────
  Future<bool> _signedIn() async {
    if (_hasSession) return true;
    final ok = await AuthGuard.ensureSignedIn(
      context,
      message: context.t('Connectez-vous pour utiliser cette fonctionnalité.', 'Sign in to use this feature.', 'Ingia ili utumie huduma hii.'),
      openLogin: () async {
        if (mounted) await context.push('/login?from=${Uri.encodeComponent('/thix-ia')}');
      },
    );
    return ok && mounted;
  }

  Future<void> _guard(FutureOr<void> Function() action) async {
    if (await _signedIn()) await action();
  }

  void _push(String route) => _guard(() {
        context.push(route);
      });

  void _newProject() {
    HapticFeedback.mediumImpact();
    _push(ThixIARoutes.createProject);
  }

  Future<T?> _sheet<T>(String title, List<Widget> Function(BuildContext) children) => showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        constraints: const BoxConstraints(maxWidth: SonaDesign.maxW),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: _ts(16, w: FontWeight.w700)),
              const SizedBox(height: 12),
              ...children(ctx),
            ]),
          ),
        ),
      );

  Future<ThixProject?> _pick() async {
    if (!await _signedIn() || !mounted) return null;
    final projects = ref.read(_myProjectsProvider).valueOrNull ?? <ThixProject>[];
    if (projects.isEmpty) {
      _newProject();
      return null;
    }
    final sel = await _sheet<ThixProject>(context.t('Choisir un projet', 'Select a project', 'Chagua mradi'), (ctx) => [
          for (final p in projects)
            _Line(Icons.folder_outlined, _clean(p.name), '${(p.progress * 100).round()} %', () => Navigator.pop(ctx, p)),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _newProject();
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(context.t('Nouveau projet', 'New project', 'Mradi mpya')),
          ),
        ]);
    if (sel == null || !mounted) return null;
    await ref.read(activeProjectProvider.notifier).setActive(sel.projectCode);
    return mounted ? sel : null;
  }

  Future<void> _with(String Function(ThixProject) route) async {
    final p = await _pick();
    if (p != null && mounted) context.push(route(p));
  }

  Future<void> _quick(ThixQuickAction action) async {
    final p = await _pick();
    if (p == null || !mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final started = context.t('Analyse démarrée', 'Analysis started', 'Uchambuzi umeanza');
    final failed = context.t('L’analyse a échoué. Réessayez.', 'The analysis failed. Try again.', 'Uchambuzi umeshindwa. Jaribu tena.');
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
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
      messenger.showSnackBar(SnackBar(content: Text(started)));
      if (mounted) context.push(ThixIARoutes.projectDetailPath(p.projectCode));
    } catch (_) {
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  void _soon(String title, String desc, List<String> items) => _sheet<void>(title, (ctx) => [
        Text(context.t('Bientôt disponible', 'Coming soon', 'Inakuja hivi karibuni'), style: _ts(12, c: SonaDesign.iris, w: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(desc, style: _ts(13, h: 1.45)),
        const SizedBox(height: 10),
        for (final i in items)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('•  $i', style: _ts(13))),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          style: FilledButton.styleFrom(backgroundColor: SonaDesign.iris),
          child: Text(context.t('Fermer', 'Close', 'Funga')),
        ),
      ]);

  void _goToMarket() => _soon(
        'Go to Market',
        context.t('Lancez et vendez depuis un seul espace.', 'Launch and sell from one place.', 'Zindua na uuze mahali pamoja.'),
        [
          context.t('Contenus pour les réseaux sociaux', 'Social media content', 'Maudhui ya mitandao ya kijamii'),
          context.t('Commandes', 'Orders', 'Maagizo'),
          context.t('Clients', 'Customers', 'Wateja'),
        ],
      );

  void _testLab() => _guard(() {
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TestLabHomePage()));
      });

  List<String> _alerts(List<ThixProject> projects) => [
        if (projects.isEmpty) context.t('Créez votre premier projet.', 'Create your first project.', 'Unda mradi wako wa kwanza.'),
        for (final p in projects)
          if (!p.isActive)
            context.t('${p.name} : brouillon, lancez une analyse.', '${p.name}: draft, run an analysis.', '${p.name}: rasimu, anzisha uchambuzi.')
          else if (p.progress < 0.5)
            context.t('${p.name} : complétez le diagnostic.', '${p.name}: complete the diagnosis.', '${p.name}: kamilisha uchunguzi.'),
      ];

  void _openAlerts(List<String> alerts) => _sheet<void>(context.t('Alertes', 'Alerts', 'Tahadhari'), (_) => [
        if (alerts.isEmpty) Text(context.t('Tout est à jour.', 'Everything is up to date.', 'Kila kitu ni sawa.'), style: _ts(13)),
        for (final a in alerts) _Line(Icons.notifications_none_rounded, a, null, null),
      ]);

  // ── Outils ─────────────────────────────────────────────────────────────
  List<_Tool> _tools() => [
        (Icons.campaign_outlined, 'Go to Market', _goToMarket, true),
        (Icons.business_center_outlined, 'Portfolio', () => _push('/portfolio'), false),
        (Icons.science_outlined, 'Test Lab', _testLab, false),
        (Icons.health_and_safety_outlined, context.t('Diagnostic', 'Diagnosis', 'Uchunguzi'), () => _quick(ThixQuickAction.idea), false),
        (Icons.query_stats_rounded, context.t('Marché', 'Market', 'Soko'), () => _quick(ThixQuickAction.market), false),
        (Icons.payments_outlined, context.t('Finance', 'Finance', 'Fedha'), () => _quick(ThixQuickAction.businessPlan), false),
        (Icons.description_outlined, context.t('Business plan', 'Business plan', 'Mpango'), () => _with((p) => ThixIARoutes.businessPath(p.projectCode)), false),
        (Icons.rocket_launch_outlined, context.t('Exécution', 'Execution', 'Utekelezaji'), () => _with((p) => '${ThixIARoutes.projectDetailPath(p.projectCode)}/execution'), false),
        (Icons.gavel_rounded, context.t('Juridique', 'Legal', 'Sheria'), () => _quick(ThixQuickAction.legal), false),
        (Icons.flag_outlined, context.t('Stratégie', 'Strategy', 'Mkakati'), () => _with((p) => ThixIARoutes.withCode(ThixIARoutes.strategy, p.projectCode)), false),
        (Icons.folder_open_rounded, context.t('Documents', 'Documents', 'Nyaraka'), () => _with((p) => ThixIARoutes.documentsPath(p.projectCode)), false),
        (Icons.picture_as_pdf_outlined, context.t('Rapports', 'Reports', 'Ripoti'), () => _with((p) => ThixIARoutes.reportsPath(p.projectCode)), false),
        (Icons.design_services_outlined, context.t('Design', 'Design', 'Ubunifu'), () => _with((p) => ThixIARoutes.withCode(ThixIARoutes.design, p.projectCode)), false),
        (Icons.forum_outlined, context.t('Copilote', 'Copilot', 'Msaidizi'), () => _with((p) => ThixIARoutes.chatPath(p.projectCode)), false),
        (Icons.travel_explore_rounded, context.t('Recherche', 'Research', 'Utafiti'), () => _with((p) => ThixIARoutes.researchPath(p.projectCode)), false),
        (
          Icons.emoji_events_outlined,
          context.t('Opportunités', 'Opportunities', 'Fursa'),
          () => _soon(context.t('Opportunités', 'Opportunities', 'Fursa'), context.t('Financements vérifiés.', 'Verified funding.', 'Ufadhili uliothibitishwa.'), [context.t('Subventions et concours', 'Grants and contests', 'Ruzuku na mashindano')]),
          true,
        ),
        (
          Icons.handshake_outlined,
          context.t('Partenaires', 'Matching', 'Washirika'),
          () => _soon(context.t('Partenaires', 'Matching', 'Washirika'), context.t('Trouvez les bons contacts.', 'Find the right contacts.', 'Pata watu sahihi.'), [context.t('Mentors et investisseurs', 'Mentors and investors', 'Washauri na wawekezaji')]),
          true,
        ),
        (
          Icons.trending_up_rounded,
          context.t('Investisseurs', 'Investors', 'Wawekezaji'),
          () => _soon(context.t('Investisseurs', 'Investors', 'Wawekezaji'), context.t('Préparez votre levée de fonds.', 'Prepare your fundraising.', 'Jiandae kutafuta mtaji.'), [context.t('Documents manquants', 'Missing documents', 'Nyaraka zinazokosekana')]),
          true,
        ),
      ];

  Widget _round(IconData icon, String label, VoidCallback onTap, bool soon, double width) => SizedBox(
        width: width,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: InkResponse(
            radius: 36,
            onTap: onTap,
            child: Column(children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: SonaDesign.iris.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                    border: Border.all(color: SonaDesign.iris.withValues(alpha: 0.18)),
                  ),
                  child: Icon(icon, size: 19, color: SonaDesign.iris),
                ),
                if (soon)
                  Positioned(
                    top: -5,
                    left: 30,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: SonaDesign.soft, borderRadius: BorderRadius.circular(8)),
                      child: Text(context.t('Bientôt', 'Soon', 'Karibu'), softWrap: false, style: _ts(7.5, c: Colors.white, w: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),
              FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: _ts(11, w: FontWeight.w600))),
            ]),
          ),
        ),
      );

  Widget _hub() {
    final tools = _tools();
    final shown = _all ? tools : tools.take(8).toList();
    return _Card(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: LayoutBuilder(builder: (_, box) {
        final width = (box.maxWidth / (box.maxWidth >= 600 ? 6 : 3)).floorToDouble();
        return Wrap(alignment: WrapAlignment.center, runSpacing: 14, children: [
          for (final t in shown) _round(t.$1, t.$2, t.$3, t.$4, width),
          _round(
            _all ? Icons.expand_less_rounded : Icons.more_horiz_rounded,
            _all ? context.t('Réduire', 'Less', 'Punguza') : context.t('Plus', 'More', 'Zaidi'),
            () => setState(() => _all = !_all),
            false,
            width,
          ),
        ]);
      }),
    );
  }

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
    final found = projects.where((p) => '${p.name} ${p.projectCode} ${p.sector}'.toLowerCase().contains(_query)).take(6).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: SonaDesign.bg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          toolbarHeight: 54,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SONA S.I', style: _ts(9.5, c: SonaDesign.iris, w: FontWeight.w800)),
            Text('${context.t('Bonjour', 'Hello', 'Habari')}, $name', overflow: TextOverflow.ellipsis, style: _ts(13.5, w: FontWeight.w600)),
          ]),
          actions: [
            PopupMenuButton<String>(
              tooltip: context.t('Langue', 'Language', 'Lugha'),
              icon: const Icon(Icons.language_rounded, size: 19, color: SonaDesign.iris),
              initialValue: context.lang,
              onSelected: (v) => setState(() => _selLang = v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'fr', child: Text('Français')),
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'sw', child: Text('Kiswahili')),
              ],
            ),
            IconButton(
              tooltip: context.t('Mon profil', 'My profile', 'Wasifu wangu'),
              onPressed: () => _guard(() {
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
              }),
              icon: CircleAvatar(
                radius: 14,
                backgroundColor: SonaDesign.line,
                foregroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
                child: Text(name.isEmpty ? 'S' : name.characters.first.toUpperCase(), style: _ts(11, c: SonaDesign.iris, w: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
        bottomNavigationBar: _NavBar(
          alertCount: alerts.length,
          onHome: () {
            if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
          },
          onProjects: () => _push(ThixIARoutes.projects),
          onCreate: _newProject,
          onLab: _testLab,
          onAlerts: () => _openAlerts(alerts),
        ),
        body: RefreshIndicator(
          color: SonaDesign.iris,
          onRefresh: () async {
            ref.invalidate(thixIaCurrentProfileProvider);
            if (_hasSession) await ref.read(projectsProvider.notifier).refresh();
          },
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: SonaDesign.maxW),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _hero(active, projects.isNotEmpty),
                    const SizedBox(height: 10),
                    _kpis(projects),
                    const SizedBox(height: 10),
                    _hub(),
                    if (actions.isNotEmpty) ...[
                      _title(context.t('Prochaines actions', 'Next actions', 'Hatua zinazofuata')),
                      _Card(
                        child: Column(children: [
                          for (final a in actions.take(4))
                            _Line(Icons.arrow_forward_rounded, a, null, active == null ? null : () => _push(ThixIARoutes.projectDetailPath(active.projectCode))),
                        ]),
                      ),
                    ],
                    if (analyses.isNotEmpty) ...[
                      _title(context.t('Analyses récentes', 'Recent analyses', 'Uchambuzi wa karibuni')),
                      _Card(child: Column(children: [for (final a in analyses) _Line(Icons.insights_rounded, a.title ?? '${a.type}', _status(a.status), null)])),
                    ],
                    _title(context.t('Mes projets', 'My projects', 'Miradi yangu')),
                    TextField(
                      onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        hintText: context.t('Rechercher un projet…', 'Search a project…', 'Tafuta mradi…'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (mine.isLoading)
                      const Center(child: CircularProgressIndicator(color: SonaDesign.iris))
                    else if (mine.hasError)
                      Text(context.t('Erreur de chargement', 'Loading error', 'Hitilafu ya kupakia'), style: _ts(13, c: SonaDesign.coral))
                    else
                      _Card(
                        child: Column(children: [
                          if (found.isEmpty) _Line(Icons.add_rounded, context.t('Créer un projet', 'Create a project', 'Unda mradi'), null, _newProject),
                          for (final p in found)
                            _Line(Icons.folder_outlined, _clean(p.name), '${(p.progress * 100).round()} %', () => _push(ThixIARoutes.projectDetailPath(p.projectCode))),
                        ]),
                      ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _status(AnalysisStatus s) => switch (s) {
        AnalysisStatus.completed => context.t('Terminé', 'Done', 'Imekamilika'),
        AnalysisStatus.running || AnalysisStatus.queued => context.t('En cours', 'Running', 'Inaendelea'),
        AnalysisStatus.failed => context.t('Échec', 'Failed', 'Imeshindwa'),
        AnalysisStatus.cancelled => context.t('Annulée', 'Cancelled', 'Imeghairiwa'),
      };

  Widget _title(String text) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 0, 8), child: Text(text, style: _ts(15, w: FontWeight.w700)));

  Widget _hero(ThixProject? p, bool hasProjects) {
    final title = p != null
        ? _clean(p.name)
        : hasProjects
            ? context.t('Sélectionnez un projet', 'Select a project', 'Chagua mradi')
            : context.t('Lancez votre premier projet', 'Start your first project', 'Anzisha mradi wako wa kwanza');
    return _Card(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => _pick(),
          child: Row(children: [
            Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(16, w: FontWeight.w700))),
            const Icon(Icons.unfold_more_rounded, size: 20, color: SonaDesign.soft),
          ]),
        ),
        if (p != null) ...[
          Text('${p.sector} · ${p.country}', style: _ts(11.5, c: SonaDesign.soft)),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: p.progress.clamp(0.0, 1.0).toDouble(), minHeight: 5, color: SonaDesign.iris, backgroundColor: SonaDesign.line),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: p != null ? () => _push(ThixIARoutes.projectDetailPath(p.projectCode)) : (hasProjects ? () => _pick() : _newProject),
          style: FilledButton.styleFrom(backgroundColor: SonaDesign.iris),
          child: Text(p != null
              ? context.t('Continuer', 'Continue', 'Endelea')
              : (hasProjects ? context.t('Choisir', 'Select', 'Chagua') : context.t('Créer un projet', 'Create a project', 'Unda mradi'))),
        ),
      ]),
    );
  }

  Widget _kpis(List<ThixProject> list) {
    final analyses = list.fold<int>(0, (s, p) => s + p.analysesCount);
    final avg = list.isEmpty ? 0 : (list.fold<double>(0, (s, p) => s + p.progress) / list.length * 100).round();
    Widget kpi(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: _ts(18, c: SonaDesign.iris, w: FontWeight.w800)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: _ts(11, c: SonaDesign.soft))),
          ]),
        );
    return _Card(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        kpi('${list.length}', context.t('Projets', 'Projects', 'Miradi')),
        kpi('$analyses', context.t('Analyses', 'Analyses', 'Chambuzi')),
        kpi('${list.where((p) => p.isActive).length}', context.t('Actifs', 'Active', 'Hai')),
        kpi('$avg %', context.t('Progression', 'Progress', 'Maendeleo')),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: SonaDesign.line)),
        child: Padding(padding: padding, child: child),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.title, this.trailing, this.onTap);
  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        leading: Icon(icon, size: 19, color: SonaDesign.iris),
        title: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: _ts(13, w: FontWeight.w600)),
        trailing: trailing == null ? null : Text(trailing!, style: _ts(11, c: SonaDesign.soft)),
        onTap: onTap,
      );
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.alertCount, required this.onHome, required this.onProjects, required this.onCreate, required this.onLab, required this.onAlerts});
  final int alertCount;
  final VoidCallback onHome, onProjects, onCreate, onLab, onAlerts;

  Widget _item(String label, Widget icon, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 32, child: Center(child: icon)),
            const SizedBox(height: 3),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: _ts(11, w: FontWeight.w500))),
          ]),
        ),
      );

  Icon _icon(IconData i, [Color c = SonaDesign.ink]) => Icon(i, size: 21, color: c);

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Row(children: [
              _item(context.t('Accueil', 'Home', 'Nyumbani'), _icon(Icons.home_outlined, SonaDesign.iris), onHome),
              _item(context.t('Projets', 'Projects', 'Miradi'), _icon(Icons.folder_outlined), onProjects),
              _item(context.t('Créer', 'Create', 'Unda'), const CircleAvatar(radius: 16, backgroundColor: SonaDesign.iris, child: Icon(Icons.add_rounded, size: 20, color: Colors.white)), onCreate),
              _item('Test Lab', _icon(Icons.science_outlined), onLab),
              _item(context.t('Alertes', 'Alerts', 'Tahadhari'), Badge(isLabelVisible: alertCount > 0, label: Text('$alertCount'), child: _icon(Icons.notifications_none_rounded)), onAlerts),
            ]),
          ),
        ),
      );
}
