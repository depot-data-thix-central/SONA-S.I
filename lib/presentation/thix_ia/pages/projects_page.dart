// SONA S.I — Mes projets (thème « Iris » équilibré, cohérent avec l'accueil et le chat).
// Logique préservée : projectsProvider, filteredProjectsProvider,
// projectSearchQueryProvider, loadMore() au scroll, setActive, création, refresh.
import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';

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
  static const rSm = 10.0;
  static const rMd = 16.0;
  static const rLg = 24.0;
  static const maxW = 720.0;
  static const grad = LinearGradient(
    colors: [iris, orchid],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static TextStyle text(double s, {Color c = ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
      TextStyle(fontSize: s, color: c, fontWeight: w, height: h, letterSpacing: ls);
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
  static const rSm = SonaDesign.rSm;
  static const rMd = SonaDesign.rMd;
  static const rLg = SonaDesign.rLg;
  static const maxW = SonaDesign.maxW;
  static const grad = SonaDesign.grad;
}

TextStyle _ts(double s, {Color c = _C.ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
    SonaDesign.text(s, c: c, w: w, h: h, ls: ls);

List<BoxShadow> _shadow([double s = 0.08]) => [
      BoxShadow(color: _C.iris.withValues(alpha: s), blurRadius: 12, blurStyle: BlurStyle.outer),
    ];

// ── Langue ───────────────────────────────────────────────────────────────
String? _selLang;
String _langCode(BuildContext c) =>
    _selLang ?? Localizations.maybeLocaleOf(c)?.languageCode ?? 'fr';
String _s(BuildContext c, String fr, String en, [String? sw]) =>
    switch (_langCode(c)) { 'fr' => fr, 'sw' => sw ?? en, _ => en };

// ── Composants Iris locaux ───────────────────────────────────────────────
class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = EdgeInsets.zero, this.radius = _C.rMd, this.blur = false});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: blur ? 0.6 : 0.78),
        borderRadius: r,
        border: Border.all(color: Colors.white, width: 1.1),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (blur) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: _shadow()),
      child: ClipRRect(borderRadius: r, child: body),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value, this.height = 5});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: height,
          color: _C.iris,
          backgroundColor: _C.line,
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.icon, this.onTap, this.color});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? _C.iris;
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(_C.rSm),
        border: Border.all(color: c.withValues(alpha: 0.20)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: c),
          const SizedBox(width: 5),
        ],
        Text(label, style: _ts(11, c: c, w: FontWeight.w700)),
      ]),
    );
    return onTap != null
        ? Material(
            color: Colors.transparent,
            child: InkWell(borderRadius: BorderRadius.circular(_C.rSm), onTap: onTap, child: child),
          )
        : child;
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(_C.rSm),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? _C.iris.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(_C.rSm),
                border: Border.all(
                  color: selected ? _C.iris.withValues(alpha: 0.25) : _C.line,
                  width: 1.0,
                ),
              ),
              child: Text(
                label,
                style: _ts(11.5, c: selected ? _C.iris : _C.soft, w: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, this.icon, this.onTap});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          height: 34,
          decoration: BoxDecoration(gradient: _C.grad, borderRadius: BorderRadius.circular(_C.rSm)),
          child: InkWell(
            borderRadius: BorderRadius.circular(_C.rSm),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                Text(label, style: _ts(12, c: Colors.white, w: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, this.subtitle, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _C.iris.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, size: 28, color: _C.iris),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: _ts(14, w: FontWeight.w700)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, textAlign: TextAlign.center, style: _ts(12, c: _C.soft, h: 1.4)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: Ink(
                height: 40,
                decoration: BoxDecoration(gradient: _C.grad, borderRadius: BorderRadius.circular(13)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(13),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Center(
                      child: Text(actionLabel!, style: _ts(13, c: Colors.white, w: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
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
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)]),
            ),
          ),
        ),
      );
}

class _Scene extends StatelessWidget {
  const _Scene({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(children: [
        const Positioned(top: -80, right: -60, child: _Halo(_C.orchid, 200)),
        const Positioned(top: 150, left: -90, child: _Halo(_C.coral, 180)),
        child,
      ]);
}

// ── Page ─────────────────────────────────────────────────────────────────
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
    } catch (_) {
    } finally {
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
      ..showSnackBar(SnackBar(
        content: Text(_s(context, 'Projet activé', 'Project activated', 'Mradi umewashwa'),
            style: _ts(13, c: Colors.white)),
        backgroundColor: _C.mint,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rMd)),
        margin: const EdgeInsets.all(16),
      ));
  }

  void _create() => context.push(ThixIARoutes.createProject);
  Future<void> _refresh() => ref.read(projectsProvider.notifier).refresh();

  bool _matchStatus(ThixProject p) {
    switch (_status) {
      case 'active':
        return p.isActive;
      case 'draft':
        return p.status == 'draft';
      case 'archived':
        return p.isArchived;
      default:
        return true;
    }
  }

  Widget _langSelector() {
    final current = _langCode(context);
    final label = switch (current) { 'fr' => 'FR', 'sw' => 'SW', _ => 'EN' };
    return PopupMenuButton<String>(
      tooltip: _s(context, 'Langue', 'Language', 'Lugha'),
      initialValue: current,
      onSelected: (v) => setState(() => _selLang = v),
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (_) => [
        _langItem('fr', 'Français', '🇫🇷'),
        _langItem('en', 'English', '🇬🇧'),
        _langItem('sw', 'Kiswahili', '🇹🇿'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language_rounded, size: 13, color: _C.iris),
          const SizedBox(width: 4),
          Text(label, style: _ts(9.5, c: _C.iris, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _langItem(String code, String label, String flag) => PopupMenuItem<String>(
        value: code,
        height: 36,
        child: Row(children: [
          Text(flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(label, style: _ts(12, w: FontWeight.w600)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(projectsProvider);
    final items = ref.watch(filteredProjectsProvider).where(_matchStatus).toList();
    final activeCode = ref.watch(activeProjectProvider).value?.projectCode;

    return Scaffold(
      backgroundColor: _C.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 60,
        foregroundColor: _C.ink,
        // ✅ Top bar frosted (blur 22 + bordure line), identique à l'accueil et au chat
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.82),
                border: const Border(bottom: BorderSide(color: _C.line)),
              ),
            ),
          ),
        ),
        leading: Semantics(
          button: true,
          label: _s(context, 'Retour', 'Back', 'Nyuma'),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 20, color: _C.iris),
            onPressed: () => context.go(ThixIARoutes.home),
          ),
        ),
        title: Text(_s(context, 'Mes projets', 'My projects', 'Miradi yangu'),
            style: _ts(16, w: FontWeight.w700, ls: -0.2)),
        actions: [
          _langSelector(),
          const SizedBox(width: 8),
          _Btn(
            label: _s(context, 'Nouveau', 'New', 'Mpya'),
            icon: Icons.add_rounded,
            onTap: _create,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _Scene(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _C.maxW),
            child: Column(children: [
              // ── Barre de recherche + filtres ────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(children: [
                  _Glass(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearch,
                      style: _ts(13, c: _C.ink),
                      decoration: InputDecoration(
                        icon: const Icon(Icons.search_rounded, size: 18, color: _C.soft),
                        hintText: _s(context, 'Rechercher un projet…', 'Search a project…', 'Tafuta mradi…'),
                        hintStyle: _ts(12.5, c: _C.soft),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final (key, label) in [
                        ('all', _s(context, 'Tous', 'All', 'Zote')),
                        ('active', _s(context, 'Actifs', 'Active', 'Hai')),
                        ('draft', _s(context, 'Brouillons', 'Drafts', 'Rasimu')),
                        ('archived', _s(context, 'Archivés', 'Archived', 'Zilizohifadhiwa')),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _FilterChip(
                            label: label,
                            selected: _status == key,
                            onTap: () => setState(() => _status = key),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              // ── Liste ─────────────────────────────────────────────
              Expanded(
                child: state.when(
                  loading: () => const _LoadingList(),
                  error: (e, _) => Center(
                    child: _Empty(
                      icon: Icons.cloud_off_rounded,
                      title: _s(context, 'Chargement impossible', 'Could not load', 'Imeshindwa kupakia'),
                      subtitle: _s(context, 'Vérifiez votre connexion puis réessayez.',
                          'Check your connection and retry.', 'Angalia mtandao kisha ujaribu tena.'),
                      actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
                      onAction: _refresh,
                    ),
                  ),
                  data: (_) => items.isEmpty
                      ? Center(
                          child: _Empty(
                            icon: Icons.folder_off_outlined,
                            title: _s(context, 'Aucun projet', 'No projects', 'Hakuna miradi'),
                            subtitle: _s(context, 'Créez votre premier projet pour démarrer.',
                                'Create your first project to begin.', 'Unda mradi wako wa kwanza kuanza.'),
                            actionLabel: _s(context, 'Nouveau projet', 'New project', 'Mradi mpya'),
                            onAction: _create,
                          ),
                        )
                      : RefreshIndicator(
                          color: _C.iris,
                          backgroundColor: Colors.white,
                          onRefresh: _refresh,
                          child: ListView.separated(
                            controller: _scroll,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final p = items[i];
                              return RepaintBoundary(
                                child: _ProjectCard(
                                  project: p,
                                  isActive: p.projectCode == activeCode,
                                  onOpen: () => context.push(ThixIARoutes.projectDetailPath(p.projectCode)),
                                  onSetActive: () => _setActive(p.projectCode),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Carte projet ─────────────────────────────────────────────────────────
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.isActive,
    required this.onOpen,
    required this.onSetActive,
  });
  final ThixProject project;
  final bool isActive;
  final VoidCallback onOpen, onSetActive;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final progress = p.progress.clamp(0.0, 1.0);
    final statusColor = p.isActive ? _C.mint : (p.isArchived ? _C.soft : _C.amber);
    final statusLabel = p.isActive
        ? _s(context, 'Actif', 'Active', 'Hai')
        : (p.isArchived
            ? _s(context, 'Archivé', 'Archived', 'Imehifadhiwa')
            : _s(context, 'Brouillon', 'Draft', 'Rasimu'));

    return _Glass(
      padding: const EdgeInsets.all(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(_C.rMd),
        onTap: onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // ✅ Icône monochrome iris (cohérence palette)
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _C.iris.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.folder_rounded, color: _C.iris, size: 20),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(p.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: _ts(14, w: FontWeight.w700, ls: -0.1)),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 6),
                    // ✅ Étoile en iris (palette unifiée) — sinon amber si tu préfères "favori"
                    const Icon(Icons.star_rounded, size: 16, color: _C.iris),
                  ],
                ]),
                const SizedBox(height: 2),
                Text('${p.projectCode} · ${p.sector} · ${p.country}',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: _ts(10.5, c: _C.soft)),
              ]),
            ),
            const SizedBox(width: 8),
            // ✅ Micro-signal statut (12 % alpha)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(statusLabel, style: _ts(9.5, c: statusColor, w: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _Progress(value: progress)),
            const SizedBox(width: 8),
            Text('${(progress * 100).round()}%', style: _ts(10.5, c: _C.iris, w: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _meta(Icons.insights_rounded, '${p.analysesCount}', _s(context, 'analyses', 'analyses', 'uchambuzi')),
            const SizedBox(width: 14),
            _meta(Icons.description_rounded, '${p.documentsCount}', _s(context, 'docs', 'docs', 'nyaraka')),
            const Spacer(),
            if (!isActive)
              _Chip(
                icon: Icons.star_outline_rounded,
                label: _s(context, 'Activer', 'Activate', 'Washa'),
                onTap: onSetActive,
              )
            else
              _Chip(
                icon: Icons.open_in_new_rounded,
                label: _s(context, 'Ouvrir', 'Open', 'Fungua'),
                onTap: onOpen,
                color: _C.mint,
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _meta(IconData i, String v, String l) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 13, color: _C.soft),
        const SizedBox(width: 4),
        Text('$v $l', style: _ts(10.5, c: _C.soft, w: FontWeight.w500)),
      ]);
}

// ── Skeleton de chargement ───────────────────────────────────────────────
class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: List.generate(
          4,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Glass(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  height: 14,
                  width: 180,
                  decoration: BoxDecoration(color: _C.mist, borderRadius: BorderRadius.circular(6)),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 10,
                  width: 240,
                  decoration: BoxDecoration(color: _C.mist, borderRadius: BorderRadius.circular(6)),
                ),
                const SizedBox(height: 12),
                const _Progress(value: 0.3, height: 5),
              ]),
            ),
          ),
        ),
      );
}
