import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sona_ai/core/theme/sona_design.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';

String _s(BuildContext c, String fr, String en) =>
    Localizations.localeOf(c).languageCode == 'fr' ? fr : en;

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
    'display_name': user.userMetadata?['display_name'] ?? user.email?.split('@').first,
    'avatar_url': user.userMetadata?['avatar_url'],
  };
});

final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  return ref.watch(projectsProvider).whenData((d) {
    if (uid == null || !d.any((p) => p.ownerId.isNotEmpty)) return d; // RLS fait foi
    return d.where((p) => p.ownerId == uid).toList();
  });
});

class ThixIaHomePage extends ConsumerStatefulWidget {
  const ThixIaHomePage({super.key});
  @override
  ConsumerState<ThixIaHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<ThixIaHomePage> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(projectsProvider.notifier).refresh());
  }

  List<ThixProject> get _projects => ref.read(_myProjectsProvider).valueOrNull ?? const [];

  void _create() => context.push(ThixIARoutes.createProject);

  Future<T?> _sheet<T>(String title, List<Widget> Function(BuildContext) rows) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (c) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 32),
          children: [Text(title, style: SD.title(22)), const SizedBox(height: 8), ...rows(c)],
        ),
      );

  Future<void> _withProject(void Function(ThixProject) then) async {
    if (_projects.isEmpty) return _create();
    final p = await _sheet<ThixProject>(
      _s(context, 'Choisir un projet', 'Select a project'),
      (c) => [
        for (final p in _projects)
          SdRow(title: p.name, subtitle: p.projectCode, onTap: () => Navigator.pop(c, p)),
      ],
    );
    if (p == null || !mounted) return;
    await ref.read(activeProjectProvider.notifier).setActive(p.projectCode);
    if (mounted) then(p);
  }

  void _toast(String m, Color color) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: color, behavior: SnackBarBehavior.floating));

  void _run(ThixQuickAction action) => _withProject((p) async {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)),
        );
        final nav = Navigator.of(context, rootNavigator: true);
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
          _toast(_s(context, 'Analyse démarrée', 'Analysis started'), SD.green);
          context.push(ThixIARoutes.projectDetailPath(p.projectCode));
        } catch (e) {
          nav.pop();
          if (mounted) _toast(_s(context, 'L’analyse n’a pas démarré. Réessayez.', 'Analysis did not start. Retry.'), SD.red);
        }
      });

  void _analyse() => _sheet<void>(_s(context, 'Quelle analyse ?', 'Which analysis?'), (c) {
        Widget row(String t, ThixQuickAction a) => SdRow(title: t, onTap: () { Navigator.pop(c); _run(a); });
        return [
          row(_s(context, 'Diagnostic et marché', 'Diagnosis and market'), ThixQuickAction.market),
          row('Finances', ThixQuickAction.businessPlan),
          row(_s(context, 'Juridique et réglementaire', 'Legal and regulatory'), ThixQuickAction.legal),
        ];
      });

  void _testLab() => _sheet<void>('SONA Test Lab', (c) => [
        Text(_s(context,
            'En préparation. Vous pourrez y recruter des testeurs, collecter leurs avis et valider votre produit ou service.',
            'Coming soon. Recruit testers, collect feedback and validate your product or service.'), style: SD.text(14)),
      ]);

  void _alerts() => _sheet<void>(_s(context, 'Alertes', 'Alerts'), (c) {
        final list = _projects.where((p) => !p.isActive || p.progress < 0.5).toList();
        return [
          if (_projects.isEmpty) SdRow(title: _s(context, 'Créez votre premier projet', 'Create your first project'), onTap: () { Navigator.pop(c); _create(); })
          else if (list.isEmpty) Text(_s(context, 'Tout est à jour.', 'All clear.'), style: SD.text(14)),
          for (final p in list)
            SdRow(
              title: p.name,
              subtitle: p.isActive
                  ? _s(context, 'Diagnostic à compléter', 'Complete the diagnosis')
                  : _s(context, 'Brouillon : lancez une analyse', 'Draft: run an analysis'),
              onTap: () { Navigator.pop(c); context.push(ThixIARoutes.projectDetailPath(p.projectCode)); },
            ),
        ];
      });

  Widget _heading(String t) => Padding(padding: const EdgeInsets.only(top: 34, bottom: 4), child: Text(t, style: SD.title(20)));

  Widget _focus(List<ThixProject> list) {
    final p = list.isEmpty ? null : list.firstWhere((x) => x.progress < 1, orElse: () => list.first);
    return Container(
      padding: const EdgeInsets.only(left: 16),
      decoration: const BoxDecoration(border: Border(left: BorderSide(color: SD.gold, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p?.name ?? _s(context, 'Transformez votre idée en plan', 'Turn your idea into a plan'), style: SD.title(21)),
        const SizedBox(height: 6),
        Text(p == null
            ? _s(context, 'Décrivez-la, SONA vous aide à la mettre à l’épreuve.', 'Describe it and SONA helps you test it.')
            : _s(context, 'Avancement : ${(p.progress * 100).round()} %', 'Progress: ${(p.progress * 100).round()}%'), style: SD.text(14)),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: SD.ink, minimumSize: const Size(0, 48)),
          onPressed: p == null ? _create : () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
          child: Text(p == null ? _s(context, 'Créer un projet', 'Create a project') : _s(context, 'Continuer le projet', 'Continue project')),
        ),
      ]),
    );
  }

  Widget _stat(String v, String l) => Expanded(
        child: Column(children: [Text(v, style: SD.title(22)), Text(l, style: SD.text(11))]),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_myProjectsProvider);
    final list = async.valueOrNull ?? const <ThixProject>[];
    final analyses = ref.watch(lastAnalysesProvider);
    final profile = ref.watch(thixIaCurrentProfileProvider).valueOrNull;
    final name = (profile?['display_name'] ?? profile?['full_name'] ?? '').toString().trim();
    final photo = (profile?['avatar_url'] ?? profile?['photo_url'] ?? '').toString();
    final q = _query.trim().toLowerCase();
    final found = list
        .where((p) => '${p.name} ${p.projectCode} ${p.sector}'.toLowerCase().contains(q))
        .take(6);
    final avg = list.isEmpty ? 0 : (list.fold<double>(0, (s, p) => s + p.progress) / list.length * 100).round();

    final steps = <(String, String, VoidCallback)>[
      (_s(context, 'Comprendre', 'Think'), _s(context, 'Ouvrir la fiche du projet', 'Open the project'), () => _withProject((p) => context.push(ThixIARoutes.projectDetailPath(p.projectCode)))),
      (_s(context, 'Critiquer', 'Challenge'), _s(context, 'Soumettre vos hypothèses au Copilot', 'Submit assumptions to Copilot'), () => _withProject((p) => context.push(ThixIARoutes.chatPath(p.projectCode)))),
      (_s(context, 'Analyser', 'Analyze'), _s(context, 'Marché, finances, réglementation', 'Market, finance, regulation'), _analyse),
      (_s(context, 'Planifier', 'Plan'), _s(context, 'Préparer les finances du plan', 'Prepare plan finances'), () => _run(ThixQuickAction.businessPlan)),
      (_s(context, 'Exécuter', 'Execute'), _s(context, 'Tâches et indicateurs', 'Tasks and KPIs'), () => _withProject((p) => context.push('${ThixIARoutes.projectDetailPath(p.projectCode)}/execution'))),
      (_s(context, 'Améliorer', 'Improve'), 'SONA Test Lab', _testLab),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: RefreshIndicator(
        color: SD.ink,
        onRefresh: () async {
          ref.invalidate(thixIaCurrentProfileProvider);
          await ref.read(projectsProvider.notifier).refresh();
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              flexibleSpace: const Frost(child: SizedBox.expand()),
              title: Text('SONA S.I', style: SD.title(19)),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: CircleAvatar(
                    radius: 17,
                    backgroundColor: SD.mist,
                    foregroundImage: photo.startsWith('https://') ? NetworkImage(photo) : null,
                    child: const Icon(Icons.person_outline_rounded, color: SD.ink, size: 19),
                  ),
                ),
              ],
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 18, 22, 110 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('${_s(context, 'Bonjour', 'Hello')}${name.isEmpty ? '' : ', $name'}', style: SD.text(14)),
                      const SizedBox(height: 4),
                      Text(_s(context, 'Quelle décision prenez-vous aujourd’hui ?', 'What will you decide today?'), style: SD.title(32)),
                      const SizedBox(height: 28),
                      if (async.isLoading) const LinearProgressIndicator(color: SD.ink)
                      else if (async.hasError) SdRow(title: _s(context, 'Chargement impossible. Réessayer', 'Could not load. Retry'), onTap: () => ref.read(projectsProvider.notifier).refresh())
                      else _focus(list),
                      const SizedBox(height: 26),
                      Row(children: [
                        _stat('${list.fold<int>(0, (s, p) => s + p.analysesCount)}', _s(context, 'Analyses', 'Analyses')),
                        _stat('${list.where((p) => p.isActive).length}', _s(context, 'Actifs', 'Active')),
                        _stat('${list.map((p) => p.country.trim()).where((c) => c.isNotEmpty).toSet().length}', _s(context, 'Pays', 'Countries')),
                        _stat('$avg %', _s(context, 'Progression', 'Progress')),
                      ]),
                      _heading(_s(context, 'Votre parcours', 'Your journey')),
                      for (var i = 0; i < steps.length; i++)
                        SdRow(
                          leading: Text('${i + 1}', style: SD.title(22, c: SD.gold)),
                          title: steps[i].$1,
                          subtitle: steps[i].$2,
                          onTap: steps[i].$3,
                        ),
                      if (analyses.isNotEmpty) ...[
                        _heading(_s(context, 'Dernières analyses', 'Latest analyses')),
                        for (final a in analyses.take(3))
                          SdRow(
                            title: a.title ?? a.type,
                            subtitle: switch (a.status) {
                              AnalysisStatus.completed => _s(context, 'Terminée', 'Done'),
                              AnalysisStatus.running || AnalysisStatus.queued => _s(context, 'En cours', 'Running'),
                              AnalysisStatus.failed => _s(context, 'Échec', 'Failed'),
                              AnalysisStatus.cancelled => _s(context, 'Annulée', 'Cancelled'),
                            },
                            trailing: const SizedBox.shrink(),
                            onTap: () {},
                          ),
                      ],
                      _heading(_s(context, 'Vos projets', 'Your projects')),
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: _s(context, 'Rechercher', 'Search')),
                      ),
                      for (final p in found)
                        SdRow(
                          title: p.name,
                          subtitle: '${p.sector} · ${(p.progress * 100).round()} %',
                          onTap: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                        ),
                      if (found.isEmpty && !async.isLoading)
                        Padding(padding: const EdgeInsets.all(16), child: Text(_s(context, 'Aucun projet trouvé.', 'No project found.'), style: SD.text(14))),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Frost(
        child: NavigationBar(
          backgroundColor: Colors.transparent,
          indicatorColor: SD.mist,
          selectedIndex: 0,
          onDestinationSelected: (i) {
            if (i == 1) context.push(ThixIARoutes.projects);
            if (i == 2) _create();
            if (i == 3) _testLab();
            if (i == 4) _alerts();
          },
          destinations: [
            NavigationDestination(icon: const Icon(Icons.home_outlined), label: _s(context, 'Accueil', 'Home')),
            NavigationDestination(icon: const Icon(Icons.folder_outlined), label: _s(context, 'Projets', 'Projects')),
            NavigationDestination(icon: const Icon(Icons.add_circle, color: SD.ink, size: 32), label: _s(context, 'Créer', 'Create')),
            const NavigationDestination(icon: Icon(Icons.science_outlined), label: 'Test Lab'),
            NavigationDestination(icon: const Icon(Icons.notifications_none_rounded), label: _s(context, 'Alertes', 'Alerts')),
          ],
        ),
      ),
    );
  }
}
