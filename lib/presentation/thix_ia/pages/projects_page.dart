import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/thix_ia_routes.dart';
import '../design/sona_i18n.dart';
import '../design/sona_shell.dart';
import '../design/sona_states.dart';
import '../design/sona_surfaces.dart';
import '../design/sona_tokens.dart';
import '../providers/thix_ia_provider.dart';
import '../widgets/sona_project_row.dart';

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  final _scroll = ScrollController();
  late final TextEditingController _search;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(projectSearchQueryProvider));
    _scroll.addListener(_onScroll);
  }

  Future<void> _onScroll() async {
    if (_loadingMore || _scroll.position.extentAfter > 300) return;
    _loadingMore = true;
    try {
      await ref.read(projectsProvider.notifier).loadMore();
    } catch (e) {
      debugPrint('loadMore: $e');
    } finally {
      _loadingMore = false;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _setActive(String code) async {
    await ref.read(activeProjectProvider.notifier).setActive(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(Sl.activated.of(context))));
  }

  void _create() => context.push(ThixIARoutes.createProject);

  Future<void> _refresh() => ref.read(projectsProvider.notifier).refresh();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectsProvider);
    final items = ref.watch(filteredProjectsProvider);

    return SxShell(
      tab: SxTab.projects,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sx.contentMax),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Sx.s4, Sx.s5, Sx.s4, Sx.s3),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Sx.s3,
                  runSpacing: Sx.s3,
                  children: [
                    Text(Sl.projects.of(context), style: Sx.title),
                    SxButton(label: Sl.newProject.of(context), icon: Icons.add_rounded, onPressed: _create),
                  ],
                ),
                const SizedBox(height: Sx.s4),
                SxSearchField(
                  controller: _search,
                  hint: Sl.search.of(context),
                  onChanged: (v) => ref.read(projectSearchQueryProvider.notifier).state = v,
                ),
              ]),
            ),
            Expanded(
              child: state.when(
                loading: () => const SxSkeleton(),
                error: (e, _) => SxMessage(
                  icon: Icons.cloud_off_rounded,
                  title: Sl.errorTitle.of(context),
                  text: Sl.errorText.of(context),
                  actionLabel: Sl.retry.of(context),
                  onAction: _refresh,
                ),
                data: (_) => items.isEmpty
                    ? SxMessage(
                        icon: Icons.folder_off_outlined,
                        title: Sl.emptyTitle.of(context),
                        text: Sl.emptyText.of(context),
                        actionLabel: Sl.newProject.of(context),
                        onAction: _create,
                      )
                    : RefreshIndicator(
                        color: Sx.blue,
                        onRefresh: _refresh,
                        child: ListView.separated(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1, indent: 72, color: Sx.line),
                          itemBuilder: (_, i) {
                            final p = items[i];
                            return SxProjectRow(
                              key: ValueKey(p.projectCode),
                              project: p,
                              onOpen: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                              onSetActive: () => _setActive(p.projectCode),
                            );
                          },
                        ),
                      ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
