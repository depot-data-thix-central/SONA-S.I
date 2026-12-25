// SONA S.I — Liste des projets (White Frosted Glass, responsive, i18n FR/EN).
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        ref.read(projectsProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).width;
    final cols = w >= 1024 ? 3 : (w >= 600 ? 2 : 1);
    final maxW = w >= 1024 ? 1080.0 : (w >= 600 ? 760.0 : w);
    final filtered = ref.watch(filteredProjectsProvider);
    final async = ref.watch(projectsProvider);

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep),
          onPressed: () => context.pop(),
        ),
        title: Text(_s(context, 'Mes projets', 'My projects'), style: SonaGlass.display(size: 17)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, color: SonaGlass.deep),
            onPressed: () => context.push(ThixIARoutes.createProject),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: GlassCard(
              radius: SonaGlass.rMd,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: TextField(
                controller: _search,
                onChanged: (v) => ref.read(projectSearchQueryProvider.notifier).state = v,
                style: SonaGlass.body(size: 13.5, c: SonaGlass.ink),
                decoration: InputDecoration(
                  icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft),
                  hintText: _s(context, 'Rechercher un projet…', 'Search a project…'),
                  hintStyle: SonaGlass.body(size: 13),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: SonaScene(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
          error: (e, _) => Center(
            child: EmptyGlass(
              icon: Icons.error_outline_rounded,
              title: _s(context, 'Erreur de chargement', 'Loading error'),
              subtitle: '$e',
            ),
          ),
          data: (_) {
            if (filtered.isEmpty) {
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: EmptyGlass(
                      icon: Icons.search_off_rounded,
                      title: _s(context, 'Aucun projet trouvé', 'No project found'),
                      subtitle: _s(context,
                          'Essayez un autre terme ou créez un projet.',
                          'Try another term or create a project.'),
                      actionLabel: _s(context, 'Créer un projet', 'Create a project'),
                      onAction: () => context.push(ThixIARoutes.createProject),
                    ),
                  ),
                ),
              );
            }

            return RefreshIndicator(
              color: SonaGlass.deep,
              backgroundColor: Colors.white,
              onRefresh: () => ref.read(projectsProvider.notifier).refresh(),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: GridView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: cols == 1 ? 2.6 : 1.9,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final p = filtered[i];
                      return _ProjectGlassCard(
                        project: p,
                        onTap: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                        onLongPress: () async {
                          await ref.read(activeProjectProvider.notifier).setActive(p.projectCode);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_s(context,
                                  '${p.projectCode} défini comme actif',
                                  '${p.projectCode} set as active')),
                              backgroundColor: SonaGlass.success,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(ThixIARoutes.createProject),
        backgroundColor: SonaGlass.deep,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(_s(context, 'Nouveau', 'New'),
            style: SonaGlass.label(size: 12.5, c: Colors.white, w: FontWeight.w800)),
      ),
    );
  }
}

class _ProjectGlassCard extends StatelessWidget {
  const _ProjectGlassCard({
    required this.project,
    required this.onTap,
    required this.onLongPress,
  });

  final ThixProject project;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = project.progress.clamp(0.0, 1.0);
    final statusColor = project.isActive ? SonaGlass.success : SonaGlass.warn;

    return GestureDetector(
      onLongPress: onLongPress,
      child: GlassCard(
        radius: SonaGlass.rMd,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: SonaGlass.deep.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.folder_rounded, color: SonaGlass.deep, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SonaGlass.display(size: 14),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    project.isActive
                        ? _s(context, 'Actif', 'Active')
                        : _s(context, 'Brouillon', 'Draft'),
                    style: SonaGlass.label(size: 9, c: statusColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${project.projectCode} • ${project.sector} • ${project.country}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 11),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(child: GlassProgress(value: p)),
                const SizedBox(width: 8),
                Text('${(p * 100).round()}%', style: SonaGlass.label(size: 10, c: SonaGlass.ink)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
