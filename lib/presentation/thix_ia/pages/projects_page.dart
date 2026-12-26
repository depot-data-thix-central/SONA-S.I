// lib/presentation/thix_ia/pages/projects_page.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/thix_ia_routes.dart';
import '../design/sona_tokens.dart';
import '../models/thix_project.dart';
import '../providers/projects_provider.dart';
import '../widgets/glass_card.dart';
import '../widgets/empty_state_widget.dart';

/// Page de liste des projets avec recherche, filtres et pagination.
/// Design system : Iris (violet/orange/vert).
/// Cahier des charges : §8.2 (Dashboard), AC-01 (créer/retrouver projet).
class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _searchQuery = '';
  String _statusFilter = 'all'; // all, active, draft, archived

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Charger les projets au démarrage
    Future.microtask(() {
      ref.read(projectsProvider.notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      ref.read(projectsProvider.notifier).loadMore();
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _searchQuery = query;
      });
    });
  }

  List<ThixProject> _filterProjects(List<ThixProject> projects) {
    var filtered = projects;

    // Filtre par statut
    if (_statusFilter != 'all') {
      filtered = filtered.where((p) {
        if (_statusFilter == 'active') return p.isActive;
        if (_statusFilter == 'draft') return p.status == 'draft';
        if (_statusFilter == 'archived') return p.status == 'archived';
        return true;
      }).toList();
    }

    // Filtre par recherche
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((p) {
        return p.name.toLowerCase().contains(query) ||
            p.projectCode.toLowerCase().contains(query) ||
            p.sector.toLowerCase().contains(query) ||
            p.country.toLowerCase().contains(query);
      }).toList();
    }

    return filtered;
  }

  Map<String, int> _countByStatus(List<ThixProject> projects) {
    return {
      'all': projects.length,
      'active': projects.where((p) => p.isActive).length,
      'draft': projects.where((p) => p.status == 'draft').length,
      'archived': projects.where((p) => p.status == 'archived').length,
    };
  }

  @override
  Widget build(BuildContext context) {
    final projectsAsync = ref.watch(projectsProvider);
    final counts = _countByStatus(projectsAsync.valueOrNull ?? []);

    return Scaffold(
      backgroundColor: SonaDesign.bg,
      appBar: AppBar(
        backgroundColor: SonaDesign.ink,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Mes projets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push(ThixIARoutes.createProject),
            tooltip: 'Nouveau projet',
          ),
        ],
      ),
      body: Column(
        children: [
          // Barre de recherche
          Container(
            color: SonaDesign.ink,
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Rechercher un projet...',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
                prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70),
                filled: true,
                fillColor: SonaDesign.soft.withOpacity(0.15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Filtres par statut
          Container(
            color: SonaDesign.ink,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Tous (${counts['all']})',
                  selected: _statusFilter == 'all',
                  onTap: () => setState(() => _statusFilter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Actifs (${counts['active']})',
                  selected: _statusFilter == 'active',
                  onTap: () => setState(() => _statusFilter = 'active'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Brouillons (${counts['draft']})',
                  selected: _statusFilter == 'draft',
                  onTap: () => setState(() => _statusFilter = 'draft'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Archivés (${counts['archived']})',
                  selected: _statusFilter == 'archived',
                  onTap: () => setState(() => _statusFilter = 'archived'),
                ),
              ],
            ),
          ),

          // Liste des projets
          Expanded(
            child: projectsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: EmptyStateWidget(
                  icon: Icons.error_outline_rounded,
                  title: 'Erreur de chargement',
                  message: 'Impossible de charger les projets.\n${error.toString()}',
                  actionLabel: 'Réessayer',
                  onAction: () => ref.read(projectsProvider.notifier).loadMore(),
                ),
              ),
              data: (projects) {
                final filtered = _filterProjects(projects);

                if (filtered.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.folder_open_rounded,
                    title: _searchQuery.isNotEmpty || _statusFilter != 'all'
                        ? 'Aucun résultat'
                        : 'Aucun projet',
                    message: _searchQuery.isNotEmpty || _statusFilter != 'all'
                        ? 'Essayez d\'autres filtres ou termes de recherche.'
                        : 'Créez votre premier projet pour commencer.',
                    actionLabel: _searchQuery.isNotEmpty || _statusFilter != 'all'
                        ? null
                        : 'Créer un projet',
                    onAction: _searchQuery.isNotEmpty || _statusFilter != 'all'
                        ? null
                        : () => context.push(ThixIARoutes.createProject),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(projectsProvider.notifier).refresh();
                  },
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length + (projectsAsync.isLoading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == filtered.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      final project = filtered[index];
                      return _ProjectCard(
                        project: project,
                        onTap: () => context.push(
                          ThixIARoutes.projectDetailPath(project.projectCode),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? SonaDesign.iris : Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? SonaDesign.iris : Colors.white24,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final ThixProject project;
  final VoidCallback onTap;

  const _ProjectCard({
    required this.project,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = project.isActive
        ? SonaDesign.mint
        : project.status == 'draft'
            ? SonaDesign.amber
            : SonaDesign.soft;

    final statusLabel = project.isActive
        ? 'Actif'
        : project.status == 'draft'
            ? 'Brouillon'
            : 'Archivé';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: 16,
        onTap: onTap,
        child: Row(
          children: [
            // Icône du projet
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: SonaDesign.iris.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.folder_rounded,
                color: SonaDesign.iris,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),

            // Informations du projet
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: SonaDesign.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${project.sector} • ${project.country}',
                    style: TextStyle(
                      fontSize: 13,
                      color: SonaDesign.soft,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      // Badge de statut
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Code du projet
                      Text(
                        project.projectCode,
                        style: TextStyle(
                          fontSize: 11,
                          color: SonaDesign.soft.withOpacity(0.7),
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Flèche
            Icon(
              Icons.chevron_right_rounded,
              color: SonaDesign.soft.withOpacity(0.5),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}
