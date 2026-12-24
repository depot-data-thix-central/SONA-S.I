// lib/presentation/thix_ia/pages/thix_ia_home_page.dart
//
// Sona S.I — Command Center v5.1 (compact)
//
// • Tailles réduites (icônes, titres, tuiles, dock)
// • Statistiques / analyses / sélecteur : UNIQUEMENT les projets de l'utilisateur
//   (filtre côté base, repli sur le champ propriétaire du modèle)
// • Mise en page centrée (max 640), grilles à hauteur fixe
// • i18n FR/EN inline

import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:thix_id/core/theme/thix_design_policy.dart';

import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';

// ─── i18n minimaliste FR/EN ─────────────────────────────────────────────────
String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

// ============================================================================
// ROUTES BUSINESS
// ============================================================================

const String _kRouteBusinessCreate = '/business/create';
const String _kRouteBusinessMine = '/business/mine';

// ============================================================================
// PALETTE
// ============================================================================

class _K {
  _K._();

  static const Color bg = Color(0xFFF5F6FB);
  static const Color surface = Colors.white;
  static const Color line = Color(0xFFE4E7F1);

  static const Color ink = Color(0xFF0E1530);
  static const Color inkSoft = Color(0xFF4B5576);
  static const Color muted = Color(0xFF8A93B2);

  static const Color violet = Color(0xFF8B5CF6);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color amber = Color(0xFFF59E0B);
  static const Color green = Color(0xFF10B981);
  static const Color pink = Color(0xFFEC4899);

  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ThixPolicy.primary, Color(0xFF4F46E5), violet],
  );

  static const LinearGradient site = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
  );

  static List<BoxShadow> soft([double a = 0.05, double b = 14, double y = 5]) =>
      [BoxShadow(color: Colors.black.withValues(alpha: a), blurRadius: b, offset: Offset(0, y))];

  static List<BoxShadow> glow(Color c, [double a = 0.26]) =>
      [BoxShadow(color: c.withValues(alpha: a), blurRadius: 20, offset: const Offset(0, 8))];
}

const double _kMaxW = 640;
const double _kPad = 16;

// ============================================================================
// CONSTANTS / LOGGING / SANITIZER
// ============================================================================

const int _kMaxNameLength = 60;
const int _kMaxRoleLength = 40;
const int _kMaxCodeLength = 24;
const int _kMaxSectorLength = 40;

class _IaHomeLogger {
  static const _tag = 'SonaHome';
  static void info(String m, [Map<String, dynamic>? d]) => _log('INFO', m, d);
  static void warn(String m, [Map<String, dynamic>? d]) => _log('WARN', m, d);
  static void _log(String l, String m, Map<String, dynamic>? d) {
    if (!kDebugMode && l == 'INFO') return;
    final data = d != null ? ' ${d.entries.map((e) => '${e.key}=${e.value}').join(', ')}' : '';
    debugPrint('[$_tag] [$l] $m$data');
  }
}

class _Sanitizer {
  _Sanitizer._();
  static String text(String? input, {required int maxLength}) {
    if (input == null) return '';
    final s = input.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return s.length > maxLength ? s.substring(0, maxLength) : s;
  }

  static String errorMessage(Object error) {
    final msg = error.toString();
    return msg.length > 120 ? '${msg.substring(0, 120)}…' : msg;
  }
}

// ============================================================================
// ✅ MES PROJETS — résolution robuste (base → modèle → provider scopé)
// ============================================================================

const _kOwnerTables = <String>[
  'thix_projects', 'thix_ia_projects', 'projects', 'thix_project', 'user_projects',
];
const _kOwnerCols = <String>[
  'user_id', 'owner_id', 'created_by', 'owner_uid', 'profile_id',
  'author_id', 'uid', 'user_uuid', 'owner',
];
const _kCodeCols = <String>['project_code', 'code', 'project_id', 'id'];

/// Codes des projets de l'utilisateur. `null` = indéterminé (→ repli).
/// Un résultat VIDE n'est plus considéré comme autoritaire.
final _myProjectCodesProvider = FutureProvider<Set<String>?>((ref) async {
  final client = Supabase.instance.client;
  final uid = client.auth.currentUser?.id;
  if (uid == null) return <String>{};

  var schemaFound = false;
  for (final t in _kOwnerTables) {
    for (final c in _kOwnerCols) {
      try {
        final rows = await client.from(t).select().eq(c, uid);
        schemaFound = true;
        final codes = <String>{};
        for (final r in (rows as List)) {
          final m = r as Map;
          for (final k in _kCodeCols) {
            final v = m[k]?.toString() ?? '';
            if (v.isNotEmpty) {
              codes.add(v);
              break;
            }
          }
        }
        if (codes.isNotEmpty) {
          _IaHomeLogger.info('Owner filter OK',
              {'table': t, 'column': c, 'count': codes.length});
          return codes;
        }
      } catch (_) {
        // table ou colonne absente → on essaie la suivante
      }
    }
  }
  _IaHomeLogger.warn('Owner filter: aucun code exploitable',
      {'schemaFound': schemaFound});
  return null;
});

/// Propriétaire via le modèle (getters camelCase, snake_case ou toJson).
String? _ownerOf(ThixProject p) {
  final d = p as dynamic;
  final getters = <dynamic Function()>[
    () => d.userId, () => d.ownerId, () => d.createdBy, () => d.ownerUid,
    () => d.profileId, () => d.authorId, () => d.uid, () => d.owner,
    () => d.user_id, () => d.owner_id, () => d.created_by,
  ];
  for (final g in getters) {
    try {
      final v = g();
      if (v is String && v.isNotEmpty) return v;
    } catch (_) {}
  }
  try {
    final json = (d.toJson() as Map).cast<String, dynamic>();
    for (final k in const [
      'user_id', 'owner_id', 'created_by', 'owner_uid',
      'profile_id', 'author_id', 'uid', 'owner',
    ]) {
      final v = json[k];
      if (v is String && v.isNotEmpty) return v;
    }
  } catch (_) {}
  return null;
}

/// Repli intelligent :
/// • si le modèle expose un propriétaire → filtre strict ;
/// • sinon (aucun champ propriétaire) → la liste du provider fait foi
///   (elle est déjà scopée côté base / RLS) au lieu d'afficher du vide.
List<ThixProject> _fallbackMine(List<ThixProject> all) {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return const [];
  final hasOwnerInfo = all.any((p) => _ownerOf(p) != null);
  if (hasOwnerInfo) return all.where((p) => _ownerOf(p) == uid).toList();
  _IaHomeLogger.warn('Modèle sans champ propriétaire → liste provider (RLS)',
      {'count': all.length});
  return all;
}

final _myProjectsProvider = Provider<AsyncValue<List<ThixProject>>>((ref) {
  final all = ref.watch(projectsProvider);
  final codes = ref.watch(_myProjectCodesProvider);
  final uid = Supabase.instance.client.auth.currentUser?.id;

  return all.when(
    loading: () => const AsyncValue<List<ThixProject>>.loading(),
    error: (e, s) => AsyncValue<List<ThixProject>>.error(e, s),
    data: (d) {
      final list =
          d is List ? d.whereType<ThixProject>().toList() : <ThixProject>[];
      return codes.when(
        loading: () => const AsyncValue<List<ThixProject>>.loading(),
        error: (_, __) => AsyncValue.data(_fallbackMine(list)),
        data: (set) {
          if (set == null || set.isEmpty) {
            return AsyncValue.data(_fallbackMine(list));
          }
          // Union : codes trouvés en base OU propriétaire confirmé par le modèle.
          final filtered = list
              .where((p) =>
                  set.contains(p.projectCode) ||
                  (uid != null && _ownerOf(p) == uid))
              .toList();
          return AsyncValue.data(
              filtered.isNotEmpty ? filtered : _fallbackMine(list));
        },
      );
    },
  );
});

// ============================================================================
// ENUM / PROVIDER PROFIL
// ============================================================================

enum ThixQuickAction { idea, market, businessPlan, legal }

final thixIaCurrentProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return null;
  try {
    final row = await Supabase.instance.client
        .from('profiles')
        .select('id, thix_id, display_name, full_name, avatar_url, photo_url, '
            'occupation, profession, city, country, role_title')
        .eq('id', user.id)
        .maybeSingle();
    if (row != null) return row;
  } catch (e) {
    _IaHomeLogger.warn('Profile fetch failed', {'error': '$e'});
  }
  return {
    'id': user.id,
    'display_name': _Sanitizer.text(
        user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Utilisateur',
        maxLength: _kMaxNameLength),
    'avatar_url': user.userMetadata?['avatar_url'],
  };
});

// ============================================================================
// PAGE PRINCIPALE
// ============================================================================

class ThixIaHomePage extends ConsumerStatefulWidget {
  const ThixIaHomePage({super.key});
  @override
  ConsumerState<ThixIaHomePage> createState() => _ThixIaHomePageState();
}

class _ThixIaHomePageState extends ConsumerState<ThixIaHomePage> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(projectsProvider.notifier).refresh());
    _IaHomeLogger.info('Home initialized (Sona S.I v5.1)');
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _onQuickAction(ThixQuickAction action) async {
    final projects = ref.read(_myProjectsProvider).valueOrNull ?? <ThixProject>[];

    if (projects.isEmpty) {
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _K.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(_s(context, 'Aucun projet actif', 'No active project'),
              style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 16)),
          content: Text(
              _s(context, 'Vous devez créer un projet avant de lancer une analyse.',
                  'You need to create a project before starting an analysis.'),
              style: const TextStyle(color: _K.inkSoft, fontSize: 13)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_s(context, 'Annuler', 'Cancel'), style: const TextStyle(color: _K.inkSoft)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: ThixPolicy.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(_s(context, 'Créer un projet', 'Create a project')),
            ),
          ],
        ),
      );
      if (go == true && mounted) {
        HapticFeedback.mediumImpact();
        context.push(ThixIARoutes.createProject);
      }
      return;
    }

    if (!mounted) return;
    final selected = await showModalBottomSheet<ThixProject>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProjectPickerSheet(projects: projects, title: _actionTitle(action, context)),
    );
    if (selected == null || !mounted) return;

    await ref.read(activeProjectProvider.notifier).setActive(selected.projectCode);

    if (!mounted) return;
    showDialog(context: context, barrierDismissible: false, builder: (_) => const _LoadingDialog());

    try {
      final analyses = ref.read(analysesProvider.notifier);
      switch (action) {
        case ThixQuickAction.idea:
        case ThixQuickAction.market:
          await analyses.startMarketAnalysis(country: selected.country, sector: selected.sector);
          break;
        case ThixQuickAction.businessPlan:
          await analyses.startFinanceAnalysis(inputs: {'sector': selected.sector, 'country': selected.country});
          break;
        case ThixQuickAction.legal:
          await analyses.startLegalAnalysis(jurisdiction: selected.country, sector: selected.sector);
          break;
      }

      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        final code = _Sanitizer.text(selected.projectCode, maxLength: _kMaxCodeLength);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Analyse démarrée pour $code', 'Analysis started for $code')),
          backgroundColor: ThixPolicy.success,
          behavior: SnackBarBehavior.floating,
        ));
        context.push(ThixIARoutes.projectDetailPath(selected.projectCode));
      }
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        final m = _Sanitizer.errorMessage(e);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Erreur : $m', 'Error: $m')),
          backgroundColor: ThixPolicy.danger,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  String _actionTitle(ThixQuickAction a, BuildContext ctx) {
    switch (a) {
      case ThixQuickAction.idea:
        return _s(ctx, 'Idée de projet', 'Project idea');
      case ThixQuickAction.market:
        return _s(ctx, 'Analyse de marché', 'Market analysis');
      case ThixQuickAction.businessPlan:
        return _s(ctx, 'Business Plan', 'Business Plan');
      case ThixQuickAction.legal:
        return _s(ctx, 'Analyse juridique', 'Legal analysis');
    }
  }

  void _newProject() {
    HapticFeedback.mediumImpact();
    context.push(ThixIARoutes.createProject);
  }

  void _createSite() {
    HapticFeedback.mediumImpact();
    context.push(_kRouteBusinessCreate);
  }

  void _mySites() {
    HapticFeedback.selectionClick();
    context.push(_kRouteBusinessMine);
  }

  @override
  Widget build(BuildContext context) {
    final mineAsync = ref.watch(_myProjectsProvider);
    final profileAsync = ref.watch(thixIaCurrentProfileProvider);
    final bottom = MediaQuery.of(context).padding.bottom;

    Widget gap(double h) => SliverToBoxAdapter(child: SizedBox(height: h));
    Widget box(Widget child) => SliverToBoxAdapter(
          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _kMaxW), child: child)),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: _K.bg,
        body: Stack(
          children: [
            const Positioned.fill(child: _SoftBackdrop()),
            RefreshIndicator(
              color: ThixPolicy.primary,
              backgroundColor: _K.surface,
              onRefresh: () async {
                HapticFeedback.mediumImpact();
                ref.invalidate(thixIaCurrentProfileProvider);
                ref.invalidate(_myProjectCodesProvider);
                await ref.read(projectsProvider.notifier).refresh();
              },
              child: CustomScrollView(
                controller: _scroll,
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  const _TopBar(),
                  gap(8),
                  box(_Welcome(profileAsync: profileAsync)),
                  gap(12),
                  box(_CopilotHero(onStart: _newProject, onAction: _onQuickAction)
                      .animate()
                      .fadeIn(duration: 400.ms)
                      .slideY(begin: 0.04, duration: 400.ms, curve: Curves.easeOutCubic)),
                  gap(20),
                  box(_SectionHeader(icon: Icons.bolt_rounded, title: _s(context, 'Lancer une analyse', 'Start an analysis'))),
                  gap(10),
                  box(_ActionGrid(onAction: _onQuickAction)),
                  gap(20),
                  box(_PortfolioCard(onCreate: _createSite, onMine: _mySites).animate(delay: 60.ms).fadeIn(duration: 400.ms)),
                  gap(20),
                  box(_SectionHeader(icon: Icons.hub_rounded, title: _s(context, 'Moteurs spécialisés', 'Specialized engines'))),
                  gap(10),
                  box(_EnginesGrid(onAction: _onQuickAction, onDesign: _newProject)),
                  gap(20),
                  box(_SectionHeader(
                    icon: Icons.history_rounded,
                    title: _s(context, 'Mes analyses récentes', 'My recent analyses'),
                    actionLabel: _s(context, 'Tout voir', 'See all'),
                    onAction: () {
                      HapticFeedback.selectionClick();
                      context.push(ThixIARoutes.projects);
                    },
                  )),
                  gap(10),
                  box(_RecentList(
                    mineAsync: mineAsync,
                    onOpen: (c) => context.push(ThixIARoutes.projectDetailPath(c)),
                    onCreate: _newProject,
                  )),
                  gap(20),
                  box(_SectionHeader(
                    icon: Icons.insights_rounded,
                    title: _s(context, 'Mes statistiques', 'My statistics'),
                    badge: _s(context, 'Personnel', 'Personal'),
                  )),
                  gap(10),
                  box(_MyStats(mineAsync: mineAsync)),
                  gap(96 + bottom),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 12 + bottom,
              child: Center(child: _Dock(onNew: _newProject, onSite: _createSite)),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// FOND DOUX
// ============================================================================

class _SoftBackdrop extends StatelessWidget {
  const _SoftBackdrop();
  @override
  Widget build(BuildContext context) =>
      const IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _BackdropPainter())));
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _K.bg);
    final top = Rect.fromLTWH(0, 0, size.width, size.height * 0.34);
    canvas.drawRect(
      top,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ThixPolicy.primary.withValues(alpha: 0.06), Colors.transparent],
        ).createShader(top),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// BARRE SUPÉRIEURE — SONA S.I
// ============================================================================

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 54,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            decoration: BoxDecoration(
              color: _K.surface.withValues(alpha: 0.86),
              border: const Border(bottom: BorderSide(color: _K.line)),
            ),
          ),
        ),
      ),
      titleSpacing: 0,
      title: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kMaxW),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _kPad),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(gradient: _K.brand, borderRadius: BorderRadius.circular(10), boxShadow: _K.glow(ThixPolicy.primary, 0.22)),
                  child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'Sona', style: TextStyle(color: _K.ink)),
                          TextSpan(text: ' S.I', style: TextStyle(color: ThixPolicy.primary)),
                        ]),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: -0.3, height: 1.1),
                      ),
                      Text(
                        _s(context, 'Votre copilote business', 'Your business copilot'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _K.muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(color: _K.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: _K.line)),
                  child: Text(_lang(context) == 'fr' ? 'FR' : 'EN', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: _K.ink)),
                ),
                const SizedBox(width: 7),
                Semantics(
                  button: true,
                  label: 'Notifications',
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: _K.line)),
                    child: const Icon(Icons.notifications_none_rounded, size: 18, color: _K.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ACCUEIL UTILISATEUR
// ============================================================================

class _Welcome extends StatelessWidget {
  const _Welcome({required this.profileAsync});
  final AsyncValue<Map<String, dynamic>?> profileAsync;

  String? _pick(Map<String, dynamic>? p, List<String> keys) {
    if (p == null) return null;
    for (final k in keys) {
      final v = (p[k] as String?)?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: profileAsync.when(
        loading: () => const SizedBox(height: 46, child: Align(alignment: Alignment.centerLeft, child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2)))),
        error: (_, __) => _body(context, _s(context, 'Utilisateur', 'User'), null, null, ''),
        data: (p) {
          final city = (p?['city'] as String?)?.trim();
          final country = (p?['country'] as String?)?.trim();
          final loc = [if (city != null && city.isNotEmpty) city, if (country != null && country.isNotEmpty) country].join(', ');
          return _body(
            context,
            _Sanitizer.text(_pick(p, ['display_name', 'full_name']) ?? _s(context, 'Utilisateur', 'User'), maxLength: _kMaxNameLength),
            _pick(p, ['avatar_url', 'photo_url']),
            _Sanitizer.text(_pick(p, ['role_title', 'occupation', 'profession']), maxLength: _kMaxRoleLength),
            _Sanitizer.text(loc, maxLength: 40),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, String name, String? photo, String? role, String loc) {
    final h = DateTime.now().hour;
    final greet = h < 12
        ? _s(context, 'Bonjour', 'Good morning')
        : h < 18
            ? _s(context, 'Bon après-midi', 'Good afternoon')
            : _s(context, 'Bonsoir', 'Good evening');
    final hasPhoto = photo != null && photo.isNotEmpty;

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(gradient: _K.brand, borderRadius: BorderRadius.circular(15)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Container(
              color: _K.surface,
              child: hasPhoto
                  ? CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover, errorWidget: (_, __, ___) => _initial(name))
                  : _initial(name),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$greet,', style: const TextStyle(fontSize: 11.5, color: _K.inkSoft, fontWeight: FontWeight.w600, height: 1.1)),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _K.ink, letterSpacing: -0.3, height: 1.2)),
              if ((role != null && role.isNotEmpty) || loc.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(spacing: 5, runSpacing: 3, children: [
                  if (role != null && role.isNotEmpty) _chip(Icons.work_outline_rounded, role, ThixPolicy.primary),
                  if (loc.isNotEmpty) _chip(Icons.location_on_outlined, loc, _K.inkSoft),
                ]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _initial(String name) => Center(
        child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: const TextStyle(color: ThixPolicy.primary, fontWeight: FontWeight.w900, fontSize: 19)),
      );

  Widget _chip(IconData i, String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 10.5, color: c),
          const SizedBox(width: 3),
          Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c))),
        ]),
      );
}

// ============================================================================
// EN-TÊTES DE SECTION
// ============================================================================

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title, this.actionLabel, this.onAction, this.badge});
  final IconData icon;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 15, color: ThixPolicy.primary),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: _K.ink, letterSpacing: -0.2))),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(color: _K.green.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(7)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.person_rounded, size: 11, color: _K.green),
                const SizedBox(width: 3),
                Text(badge!, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _K.green)),
              ]),
            ),
          if (actionLabel != null && onAction != null)
            Semantics(
              button: true,
              label: actionLabel,
              child: GestureDetector(
                onTap: onAction,
                child: Row(children: [
                  Text(actionLabel!, style: const TextStyle(color: ThixPolicy.primary, fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(width: 3),
                  const Icon(Icons.arrow_forward_rounded, size: 13, color: ThixPolicy.primary),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// HERO COPILOTE
// ============================================================================

class _CopilotHero extends StatefulWidget {
  const _CopilotHero({required this.onStart, required this.onAction});
  final VoidCallback onStart;
  final void Function(ThixQuickAction) onAction;

  @override
  State<_CopilotHero> createState() => _CopilotHeroState();
}

class _CopilotHeroState extends State<_CopilotHero> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _shortcut(IconData icon, String label, ThixQuickAction a) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onAction(a);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 13, color: Colors.white),
              const SizedBox(width: 5),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.lerp(Alignment.topLeft, Alignment.bottomLeft, t)!,
                end: Alignment.lerp(Alignment.bottomRight, Alignment.topRight, t)!,
                colors: const [ThixPolicy.primary, Color(0xFF4F46E5), _K.violet],
              ),
              boxShadow: _K.glow(ThixPolicy.primary, 0.22),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned(right: -30 + t * 10, top: -34, child: _blob(110, 0.10)),
                  Positioned(left: -26, bottom: -40 + t * 8, child: _blob(90, 0.07)),
                  for (var i = 0; i < 3; i++)
                    Positioned(
                      right: 22 + i * 26.0,
                      top: 16 + math.sin((t + i * 0.33) * math.pi * 2) * 7,
                      child: Icon(Icons.star_rounded, size: 12 - i * 2.0, color: Colors.white.withValues(alpha: 0.42 - i * 0.1)),
                    ),
                  child!,
                ],
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.psychology_alt_rounded, size: 12, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(_s(context, 'COPILOTE IA', 'AI COPILOT'), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.9)),
                ]),
              ),
              const SizedBox(height: 10),
              Text(_s(context, 'Analysez votre idée en un instant', 'Analyze your idea instantly'),
                  style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.15, fontWeight: FontWeight.w900, letterSpacing: -0.4)),
              const SizedBox(height: 4),
              Text(_s(context, 'Des analyses rapides, précises et actionnables.', 'Fast, accurate and actionable insights.'),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 12),
              Semantics(
                button: true,
                label: _s(context, 'Décrire mon projet', 'Describe my project'),
                child: GestureDetector(
                  onTap: widget.onStart,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.only(left: 12, right: 5),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), boxShadow: _K.soft(0.10, 10, 4)),
                    child: Row(children: [
                      const Icon(Icons.edit_note_rounded, color: _K.muted, size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_s(context, 'Décrivez votre projet…', 'Describe your project…'),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _K.muted, fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(gradient: _K.brand, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 18),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 7, runSpacing: 7, children: [
                _shortcut(Icons.query_stats_rounded, _s(context, 'Marché', 'Market'), ThixQuickAction.market),
                _shortcut(Icons.payments_rounded, 'Finance', ThixQuickAction.businessPlan),
                _shortcut(Icons.gavel_rounded, _s(context, 'Juridique', 'Legal'), ThixQuickAction.legal),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _blob(double s, double a) => Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: a)));
}

// ============================================================================
// GRILLE D'ACTIONS 2×2 (tuiles horizontales compactes)
// ============================================================================

class _ActionGrid extends StatelessWidget {
  const _ActionGrid({required this.onAction});
  final void Function(ThixQuickAction) onAction;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, Color, String, String, ThixQuickAction)>[
      (Icons.tips_and_updates_rounded, ThixPolicy.primary, _s(context, 'Idée', 'Idea'), _s(context, 'Brainstorming', 'Brainstorming'), ThixQuickAction.idea),
      (Icons.query_stats_rounded, _K.violet, _s(context, 'Marché', 'Market'), _s(context, 'Tendances & data', 'Trends & data'), ThixQuickAction.market),
      (Icons.request_quote_rounded, _K.cyan, 'Business plan', _s(context, 'Plan financier', 'Financial plan'), ThixQuickAction.businessPlan),
      (Icons.gavel_rounded, _K.amber, _s(context, 'Juridique', 'Legal'), _s(context, 'Lois & normes', 'Laws & norms'), ThixQuickAction.legal),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.45,
        children: [
          for (final it in items)
            _ActionTile(
              icon: it.$1,
              tint: it.$2,
              title: it.$3,
              tag: it.$4,
              onTap: () {
                HapticFeedback.selectionClick();
                onAction(it.$5);
              },
            ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.tint, required this.title, required this.tag, required this.onTap});
  final IconData icon;
  final Color tint;
  final String title, tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: _K.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _K.line)),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: tint, size: 18),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: _K.ink, height: 1.15)),
                    Text(tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: _K.inkSoft, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 16, color: _K.muted),
            ]),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PORTFOLIO BUSINESS
// ============================================================================

class _PortfolioCard extends StatelessWidget {
  const _PortfolioCard({required this.onCreate, required this.onMine});
  final VoidCallback onCreate, onMine;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: _K.line), boxShadow: _K.soft(0.04, 14, 6)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(gradient: _K.site, borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.web_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: const [
                        Icon(Icons.verified_rounded, size: 11, color: Color(0xFF2563EB)),
                        SizedBox(width: 4),
                        Text('THIX PORTFOLIO', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF2563EB), letterSpacing: 0.8)),
                      ]),
                      const SizedBox(height: 3),
                      Text(_s(context, 'Votre entreprise mérite un site pro', 'Your business deserves a pro website'),
                          style: const TextStyle(fontSize: 14, height: 1.2, fontWeight: FontWeight.w900, color: _K.ink, letterSpacing: -0.2)),
                      const SizedBox(height: 2),
                      Text(_s(context, 'Portfolio animé, partagez votre THIX ID.', 'Animated portfolio, share your THIX ID.'),
                          style: const TextStyle(fontSize: 11, color: _K.inkSoft, fontWeight: FontWeight.w500, height: 1.3)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add_business_rounded, size: 16),
                  label: Text(_s(context, 'Créer mon site', 'Create my site'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThixPolicy.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onMine,
                  icon: const Icon(Icons.folder_special_rounded, size: 16),
                  label: Text(_s(context, 'Mes sites', 'My sites'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ThixPolicy.primary,
                    side: BorderSide(color: ThixPolicy.primary.withValues(alpha: 0.4), width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MOTEURS SPÉCIALISÉS — GRILLE 3 COLONNES COMPACTE
// ============================================================================

class _EnginesGrid extends StatelessWidget {
  const _EnginesGrid({required this.onAction, required this.onDesign});
  final void Function(ThixQuickAction) onAction;
  final VoidCallback onDesign;

  @override
  Widget build(BuildContext context) {
    final engines = <(IconData, Color, String, VoidCallback)>[
      (Icons.travel_explore_rounded, ThixPolicy.primary, _s(context, 'Recherche', 'Research'), () => onAction(ThixQuickAction.idea)),
      (Icons.trending_up_rounded, _K.violet, _s(context, 'Marché', 'Market'), () => onAction(ThixQuickAction.market)),
      (Icons.business_center_rounded, _K.cyan, 'Business', () => onAction(ThixQuickAction.businessPlan)),
      (Icons.payments_rounded, _K.green, 'Finance', () => onAction(ThixQuickAction.businessPlan)),
      (Icons.gavel_rounded, _K.amber, _s(context, 'Juridique', 'Legal'), () => onAction(ThixQuickAction.legal)),
      (Icons.palette_rounded, _K.pink, 'Design', onDesign),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.35,
        children: [
          for (final e in engines)
            Semantics(
              button: true,
              label: e.$3,
              child: Material(
                color: _K.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: _K.line)),
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    e.$4();
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: e.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: Icon(e.$1, color: e.$2, size: 17),
                      ),
                      const SizedBox(height: 6),
                      Text(e.$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _K.ink)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// MES ANALYSES RÉCENTES (projets de l'utilisateur uniquement)
// ============================================================================

class _RecentList extends StatelessWidget {
  const _RecentList({required this.mineAsync, required this.onOpen, required this.onCreate});
  final AsyncValue<List<ThixProject>> mineAsync;
  final void Function(String) onOpen;
  final VoidCallback onCreate;

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _K.line), boxShadow: _K.soft(0.03, 10, 4)),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad),
      child: mineAsync.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: ThixPolicy.primary)))),
        error: (e, _) => _card(Row(children: [
          const Icon(Icons.error_outline_rounded, color: ThixPolicy.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(_s(context, 'Erreur : ${_Sanitizer.errorMessage(e)}', 'Error: ${_Sanitizer.errorMessage(e)}'), style: const TextStyle(color: _K.inkSoft, fontSize: 12))),
        ])),
        data: (list) {
          if (list.isEmpty) {
            return _card(Column(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: _K.bg, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.folder_open_rounded, size: 21, color: _K.muted),
              ),
              const SizedBox(height: 8),
              Text(_s(context, 'Aucune analyse pour le moment', 'No analyses yet'), style: const TextStyle(color: _K.inkSoft, fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(_s(context, 'Créer un projet', 'Create a project'), style: const TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _K.ink,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ]));
          }

          return Column(
            children: list.take(3).map((p) {
              final progress = p.progress.clamp(0.0, 1.0).toDouble();
              final pct = (progress * 100).round();
              final name = _Sanitizer.text(p.name, maxLength: _kMaxNameLength);
              final code = _Sanitizer.text(p.projectCode, maxLength: _kMaxCodeLength);
              final sector = _Sanitizer.text(p.sector, maxLength: _kMaxSectorLength);
              final active = p.isActive;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  button: true,
                  label: name,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onOpen(p.projectCode);
                    },
                    child: _card(Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
                        child: const Icon(Icons.folder_rounded, color: ThixPolicy.primary, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _K.ink))),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: (active ? _K.green : _K.amber).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                              child: Text(active ? _s(context, 'Actif', 'Active') : _s(context, 'Brouillon', 'Draft'),
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: active ? _K.green : _K.amber)),
                            ),
                          ]),
                          Text('$code • $sector', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: _K.inkSoft, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 6),
                          Row(children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(value: progress, minHeight: 5, backgroundColor: _K.line, valueColor: const AlwaysStoppedAnimation(ThixPolicy.primary)),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text('$pct%', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _K.ink)),
                          ]),
                        ]),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: _K.muted, size: 19),
                    ])),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

// ============================================================================
// MES STATISTIQUES (personnelles)
// ============================================================================

class _MyStats extends StatelessWidget {
  const _MyStats({required this.mineAsync});
  final AsyncValue<List<ThixProject>> mineAsync;

  @override
  Widget build(BuildContext context) {
    return mineAsync.when(
      loading: () => const SizedBox(height: 90),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        final active = list.where((p) => p.isActive).length;
        final analyses = list.fold<int>(0, (s, p) => s + p.analysesCount);
        final countries = list.map((p) => p.country.trim()).where((c) => c.isNotEmpty).toSet();
        final avg = list.isEmpty ? 0 : (list.fold<double>(0, (s, p) => s + p.progress) / list.length * 100).round();

        final stats = <(String, String, IconData, Color)>[
          ('$analyses', _s(context, 'Analyses réalisées', 'Analyses done'), Icons.insights_rounded, ThixPolicy.primary),
          ('$active', _s(context, 'Projets actifs', 'Active projects'), Icons.rocket_launch_rounded, _K.violet),
          ('${countries.length}', _s(context, 'Pays ciblés', 'Target countries'), Icons.public_rounded, _K.cyan),
          ('$avg%', _s(context, 'Progression moy.', 'Avg. progress'), Icons.donut_large_rounded, _K.amber),
        ];

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: _kPad),
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.45,
            children: [
              for (final s in stats)
                Semantics(
                  label: '${s.$1} ${s.$2}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _K.line)),
                    child: Row(children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: s.$4.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: Icon(s.$3, size: 17, color: s.$4),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.$1, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _K.ink, letterSpacing: -0.4, height: 1.05)),
                            Text(s.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: _K.inkSoft, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================================
// DOCK FLOTTANT (compact)
// ============================================================================

class _Dock extends StatelessWidget {
  const _Dock({required this.onNew, required this.onSite});
  final VoidCallback onNew, onSite;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: _K.surface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _K.line),
            boxShadow: _K.soft(0.10, 20, 8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                label: _s(context, 'Nouveau projet', 'New project'),
                child: GestureDetector(
                  onTap: onNew,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(gradient: _K.brand, borderRadius: BorderRadius.circular(13)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.add_rounded, color: Colors.white, size: 17),
                      const SizedBox(width: 5),
                      Text(_s(context, 'Nouveau projet', 'New project'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Semantics(
                button: true,
                label: _s(context, 'Mon site', 'My site'),
                child: GestureDetector(
                  onTap: onSite,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(color: _K.bg, borderRadius: BorderRadius.circular(13), border: Border.all(color: _K.line)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.web_rounded, color: ThixPolicy.primary, size: 16),
                      const SizedBox(width: 5),
                      Text(_s(context, 'Mon site', 'My site'), style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// DIALOGUE DE CHARGEMENT & SÉLECTEUR DE PROJET
// ============================================================================

class _LoadingDialog extends StatelessWidget {
  const _LoadingDialog();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(20), boxShadow: _K.soft(0.15, 36, 16)),
        child: const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: ThixPolicy.primary)),
      ),
    );
  }
}

class _ProjectPickerSheet extends StatelessWidget {
  const _ProjectPickerSheet({required this.projects, required this.title});
  final List<ThixProject> projects;
  final String title;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.35,
      maxChildSize: 0.85,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(color: _K.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(width: 38, height: 4, decoration: BoxDecoration(color: _K.line, borderRadius: BorderRadius.circular(3))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
              child: Row(children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: _K.ink))),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    context.push(ThixIARoutes.createProject);
                  },
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(_s(context, 'Nouveau', 'New'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                  style: TextButton.styleFrom(foregroundColor: ThixPolicy.primary),
                ),
              ]),
            ),
            const Divider(height: 1, color: _K.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_s(context, 'Sélectionnez un de vos projets', 'Select one of your projects'),
                    style: const TextStyle(color: _K.inkSoft, fontWeight: FontWeight.w600, fontSize: 12)),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: controller,
                itemCount: projects.length,
                itemBuilder: (_, i) {
                  final p = projects[i];
                  final pct = (p.progress * 100).round();
                  final name = _Sanitizer.text(p.name, maxLength: _kMaxNameLength);
                  final code = _Sanitizer.text(p.projectCode, maxLength: _kMaxCodeLength);
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
                      child: const Icon(Icons.folder_rounded, color: ThixPolicy.primary, size: 19),
                    ),
                    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _K.ink)),
                    subtitle: Text('$code • $pct%', style: const TextStyle(fontSize: 11.5, color: _K.inkSoft, fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: _K.muted, size: 20),
                    onTap: () => Navigator.pop(context, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
