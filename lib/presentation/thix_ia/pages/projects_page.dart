// SONA S.I — Mes projets (White Frosted Glass unifié, remplace le design Sx).
// Logique préservée : projectsProvider, filteredProjectsProvider,
// projectSearchQueryProvider, loadMore() au scroll, setActive, création, refresh.
// Ajouts : recherche debouncée, filtre statut côté client (pas de setter serveur),
// cartes projet premium (progression, analyses, documents), états complets.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';

String _s(BuildContext c, String fr, String en) =>
    Localizations.localeOf(c).languageCode.toLowerCase() == 'fr' ? fr : en;

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});
  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  final _scroll = ScrollController();
  late final TextEditingController _search;
  bool _loadingMore = false;
  String _status = 'all';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(projectSearchQueryProvider));
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _onScroll() async {
    if (_loadingMore || _scroll.position.extentAfter > 300) return;
    _loadingMore = true;
    try {
      await ref.read(projectsProvider.notifier).loadMore();
    } catch (_) {} finally {
      _loadingMore = false;
    }
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) ref.read(projectSearchQueryProvider.notifier).state = v;
    });
  }

  Future<void> _setActive(String code) async {
    await ref.read(activeProjectProvider.notifier).setActive(code);
    if (!mounted) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_s(context, 'Projet activé', 'Project activated'), style: SonaGlass.body(size: 12.5, c: Colors.white)), backgroundColor: SonaGlass.deep, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)), margin: const EdgeInsets.all(16)));
  }

  void _create() => context.push(ThixIARoutes.createProject);
  Future<void> _refresh() => ref.read(projectsProvider.notifier).refresh();

  bool _matchStatus(ThixProject p) {
    switch (_status) {
      case 'active': return p.isActive;
      case 'draft': return p.status == 'draft';
      case 'archived': return p.isArchived;
      default: return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectsProvider);
    final items = ref.watch(filteredProjectsProvider).where(_matchStatus).toList();
    final activeCode = ref.watch(activeProjectProvider).value?.projectCode;

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        toolbarHeight: 60, foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), border: Border(bottom: BorderSide(color: SonaGlass.line)))),
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep), onPressed: () => context.go(ThixIARoutes.home)),
        title: Text(_s(context, 'Mes projets', 'My projects'), style: SonaGlass.display(size: 17)),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 12), child: GlassButton(label: _s(context, 'Nouveau', 'New'), icon: Icons.add_rounded, onTap: _create)),
        ],
      ),
      body: SonaScene(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: SonaGlass.maxW), child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Column(children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.line)),
            child: TextField(controller: _search, onChanged: _onSearch, style: SonaGlass.body(size: 13, c: SonaGlass.ink),
              decoration: InputDecoration(icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft), hintText: _s(context, 'Rechercher un projet…', 'Search a project…'), hintStyle: SonaGlass.body(size: 12.5), border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 12)))),
          const SizedBox(height: 10),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final (key, label) in [
              ('all', _s(context, 'Tous', 'All')),
              ('active', _s(context, 'Actifs', 'Active')),
              ('draft', _s(context, 'Brouillons', 'Drafts')),
              ('archived', _s(context, 'Archivés', 'Archived')),
            ])
              Padding(padding: const EdgeInsets.only(right: 6), child: _FilterChip(label: label, selected: _status == key, onTap: () => setState(() => _status = key))),
          ])),
        ])),
        const SizedBox(height: 8),
        Expanded(child: state.when(
          loading: () => const _LoadingList(),
          error: (e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: EmptyGlass(icon: Icons.cloud_off_rounded, title: _s(context, 'Chargement impossible', 'Could not load'), subtitle: _s(context, 'Vérifiez votre connexion puis réessayez.', 'Check your connection and retry.'), actionLabel: _s(context, 'Réessayer', 'Retry'), onAction: _refresh))),
          data: (_) => items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: EmptyGlass(icon: Icons.folder_off_outlined, title: _s(context, 'Aucun projet', 'No projects'), subtitle: _s(context, 'Créez votre premier projet pour démarrer.', 'Create your first project to begin.'), actionLabel: _s(context, 'Nouveau projet', 'New project'), onAction: _create)))
              : RefreshIndicator(color: SonaGlass.deep, backgroundColor: Colors.white, onRefresh: _refresh,
                  child: ListView.separated(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length, separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final p = items[i];
                      return _ProjectCard(project: p, isActive: p.projectCode == activeCode,
                        onOpen: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                        onSetActive: () => _setActive(p.projectCode));
                    })),
        )),
      ])))),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(11), onTap: onTap,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: selected ? SonaGlass.deep : Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(11), border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
          child: Text(label, style: SonaGlass.label(size: 11, c: selected ? Colors.white : SonaGlass.deep, w: FontWeight.w800)))));
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.isActive, required this.onOpen, required this.onSetActive});
  final ThixProject project;
  final bool isActive;
  final VoidCallback onOpen, onSetActive;
  @override
  Widget build(BuildContext context) {
    final p = project;
    final progress = p.progress.clamp(0.0, 1.0);
    final statusColor = p.isActive ? SonaGlass.success : (p.isArchived ? SonaGlass.soft : SonaGlass.warn);
    final statusLabel = p.isActive ? _s(context, 'Actif', 'Active') : (p.isArchived ? _s(context, 'Archivé', 'Archived') : _s(context, 'Brouillon', 'Draft'));
    return GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.all(14), onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.folder_rounded, color: SonaGlass.deep, size: 20)),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 14))),
              if (isActive) ...[const SizedBox(width: 6), const Icon(Icons.star_rounded, size: 16, color: SonaGlass.gold)],
            ]),
            const SizedBox(height: 2),
            Text('${p.projectCode} · ${p.sector} · ${p.country}', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
          ])),
          const SizedBox(width: 8),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Text(statusLabel, style: SonaGlass.label(size: 9.5, c: statusColor, w: FontWeight.w800))),
        ]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: GlassProgress(value: progress)), const SizedBox(width: 8), Text('${(progress * 100).round()}%', style: SonaGlass.label(size: 10.5, c: SonaGlass.ink))]),
        const SizedBox(height: 10),
        Row(children: [
          _meta(Icons.insights_rounded, '${p.analysesCount}', _s(context, 'analyses', 'analyses')),
          const SizedBox(width: 14),
          _meta(Icons.description_rounded, '${p.documentsCount}', _s(context, 'docs', 'docs')),
          const Spacer(),
          if (!isActive)
            GlassChip(icon: Icons.star_outline_rounded, label: _s(context, 'Activer', 'Activate'), onTap: onSetActive)
          else
            GlassChip(icon: Icons.open_in_new_rounded, label: _s(context, 'Ouvrir', 'Open'), onTap: onOpen),
        ]),
      ]));
  }
  Widget _meta(IconData i, String v, String l) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 13, color: SonaGlass.soft), const SizedBox(width: 4), Text('$v $l', style: SonaGlass.body(size: 10.5))]);
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: List.generate(4, (_) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 14, width: 180, decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(6))),
          const SizedBox(height: 10),
          Container(height: 10, width: 240, decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(6))),
          const SizedBox(height: 12),
          const GlassProgress(value: 0.3, height: 5),
        ])),
      )));
}
