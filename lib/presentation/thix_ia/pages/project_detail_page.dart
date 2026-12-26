// SONA S.I — Fiche projet (thème « Iris » : verre dépoli, dégradé iris/orchidée).
// Design aligné sur l'accueil (sona_home). Logique métier intégralement préservée.
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../models/project_analysis.dart';
import '../models/project_memory.dart';
import '../models/document.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/document_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'execution/execution_dashboard_final.dart';
import 'bp_document_editor_page.dart';
import 'documents_page.dart';

// ── Design tokens « Iris » (partagés avec l'accueil) ─────────────────────
/// 👉 Pour réutilisation globale : déplacer dans `lib/core/theme/sona_iris.dart`.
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
  static const rMd = 18.0;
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

TextStyle _ts(double s, {Color c = SonaDesign.ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
    SonaDesign.text(s, c: c, w: w, h: h, ls: ls);

List<BoxShadow> _shadow([double strength = 0.08]) => [
      BoxShadow(
        color: SonaDesign.iris.withValues(alpha: strength),
        blurRadius: 14,
        blurStyle: BlurStyle.outer,
      ),
    ];

// ── Langue (partagée entre pages si branchée sur un provider) ────────────
final _langNotifier = ValueNotifier<String?>(null);

String _langCode(BuildContext c) =>
    _langNotifier.value ?? Localizations.maybeLocaleOf(c)?.languageCode ?? 'fr';

String _s(BuildContext c, String fr, String en, [String? sw]) =>
    switch (_langCode(c)) { 'fr' => fr, 'sw' => sw ?? en, _ => en };

// ── Formatters (cachés, pas d'allocation par build) ──────────────────────
final _dateFmt = DateFormat('dd/MM/yyyy');
final _dateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');

class _Sanitizer {
  static String text(String? i, {required int maxLength}) {
    if (i == null) return '';
    final s = i.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return s.length > maxLength ? '${s.substring(0, maxLength)}…' : s;
  }
  static String err(Object e) {
    final m = e.toString().replaceFirst('Exception: ', '');
    return m.length > 120 ? '${m.substring(0, 120)}…' : m;
  }
  static bool exists(String m) {
    final l = m.toLowerCase();
    return l.contains('existe déjà') || l.contains('already exists');
  }
}

// ── Composants Iris locaux ───────────────────────────────────────────────
class _Glass extends StatelessWidget {
  const _Glass({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.radius = SonaDesign.rMd,
    this.tint,
    this.onTap,
    this.blur = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? tint;
  final VoidCallback? onTap;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final deco = BoxDecoration(
      gradient: tint != null
          ? LinearGradient(
              colors: [tint!.withValues(alpha: 0.12), tint!.withValues(alpha: 0.04)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : null,
      color: tint == null ? Colors.white.withValues(alpha: blur ? 0.6 : 0.76) : null,
      borderRadius: r,
      border: Border.all(
        color: tint != null ? tint!.withValues(alpha: 0.28) : Colors.white,
        width: 1.2,
      ),
    );
    Widget body = Container(
      decoration: deco,
      child: Material(
        color: Colors.transparent,
        child: onTap != null
            ? InkWell(borderRadius: r, onTap: onTap, child: Padding(padding: padding, child: child))
            : Padding(padding: padding, child: child),
      ),
    );
    if (blur) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: body);
    final box = DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: _shadow()),
      child: ClipRRect(borderRadius: r, child: body),
    );
    return margin != null ? Padding(padding: margin!, child: box) : box;
  }
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, this.icon, this.onTap, this.light = false, this.expanded = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool light;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final fg = light ? SonaDesign.iris : Colors.white;
    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _ts(13, c: fg, w: FontWeight.w700),
          ),
        ),
      ],
    );
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: light ? null : SonaDesign.grad,
          color: light ? SonaDesign.iris.withValues(alpha: 0.09) : null,
          borderRadius: BorderRadius.circular(13),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: content,
          ),
        ),
      ),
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
          color: SonaDesign.iris,
          backgroundColor: SonaDesign.line,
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
    final c = color ?? SonaDesign.iris;
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: c),
          const SizedBox(width: 5),
        ],
        Text(label, style: _ts(11, c: c, w: FontWeight.w600)),
      ]),
    );
    return onTap != null
        ? InkWell(borderRadius: BorderRadius.circular(10), onTap: onTap, child: child)
        : child;
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, this.onTap, this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Tooltip(
            message: tooltip ?? '',
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: color ?? SonaDesign.iris),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: SonaDesign.iris.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icon, size: 28, color: SonaDesign.iris),
            ),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: _ts(14, w: FontWeight.w700)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!, textAlign: TextAlign.center, style: _ts(12, c: SonaDesign.soft, h: 1.4)),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              _Btn(label: actionLabel!, onTap: onAction),
            ],
          ],
        ),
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
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0)]),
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
        const Positioned(top: -90, right: -70, child: _Halo(SonaDesign.orchid, 280)),
        const Positioned(top: 180, left: -110, child: _Halo(SonaDesign.coral, 240)),
        const Positioned(bottom: 60, right: -90, child: _Halo(SonaDesign.mint, 250)),
        child,
      ]);
}

/// Préserve l'état d'un onglet lors des changements d'onglet (perf+UX).
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

// ── Page ─────────────────────────────────────────────────────────────────
class ProjectDetailPage extends ConsumerStatefulWidget {
  const ProjectDetailPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends ConsumerState<ProjectDetailPage> with SingleTickerProviderStateMixin {
  late TabController _tab;
  bool _sending = false, _exec = false;
  DateTime? _lastTap;

  bool _throttle() {
    final n = DateTime.now();
    if (_lastTap != null && n.difference(_lastTap!) < const Duration(milliseconds: 400)) return false;
    _lastTap = n;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
    Future.microtask(() async {
      try {
        await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
        ref.invalidate(analysesProvider);
        ref.invalidate(projectMemoryProvider);
        ref.invalidate(documentsProvider);
        await Future.wait([
          ref.read(analysesProvider.notifier).refresh(),
          ref.read(projectMemoryProvider.notifier).refresh(),
          ref.read(documentsProvider.notifier).refresh(),
        ]);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  String _idea(ThixProject p) => [
        _Sanitizer.text(p.name, maxLength: 200),
        if (p.summary != null && p.summary!.trim().isNotEmpty) _Sanitizer.text(p.summary!, maxLength: 2000),
      ].where((e) => e.trim().isNotEmpty).join('\n');

  void _started(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m, style: _ts(13, c: Colors.white)),
      backgroundColor: SonaDesign.mint,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
    _tab.animateTo(1);
  }

  void _showError(Object e) {
    if (!mounted) return;
    final m = _Sanitizer.err(e);
    final ex = _Sanitizer.exists(m);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m, style: _ts(13, c: Colors.white)),
      backgroundColor: ex ? SonaDesign.amber : SonaDesign.coral,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
    if (ex) _tab.animateTo(1);
  }

  Future<void> _startMarket() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.selectionClick();
    try {
      await ref.read(analysesProvider.notifier).startMarketAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p));
      _started(_s(context, 'Analyse de marché lancée', 'Market analysis started', 'Uchambuzi wa soko umeanza'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _startLegal() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.selectionClick();
    try {
      await ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: p.country, sector: p.sector, ideaDescription: _idea(p));
      _started(_s(context, 'Analyse juridique lancée', 'Legal analysis started', 'Uchambuzi wa kisheria umeanza'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _startCompetitor() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.selectionClick();
    try {
      await ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: p.country, sector: p.sector, ideaDescription: _idea(p));
      _started(_s(context, 'Analyse concurrence lancée', 'Competitor analysis started', 'Uchambuzi wa washindani umeanza'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _startFinance() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.selectionClick();
    try {
      await ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _idea(p));
      _started(_s(context, 'Analyse financière lancée', 'Finance analysis started', 'Uchambuzi wa fedha umeanza'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _startBusinessPlan() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.mediumImpact();
    final cfg = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode);
    if (cfg == null || !mounted) return;
    try {
      await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(ideaDescription: _idea(p));
      _started(_s(context, 'Génération du business plan lancée', 'Business plan generation started', 'Uundaji wa mpango wa biashara umeanza'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _retry(ProjectAnalysis a) async {
    switch (a.type) {
      case 'market':
        return _startMarket();
      case 'legal':
        return _startLegal();
      case 'competitor':
        return _startCompetitor();
      case 'finance':
        return _startFinance();
      case 'business_plan':
        return _startBusinessPlan();
      default:
        return _startMarket();
    }
  }

  Future<void> _handleAiCommand(String text) async {
    final l = text.toLowerCase().trim();
    if (l.isEmpty) return;
    if (l.contains('marché') || l.contains('market') || l.contains('étude') || l.contains('etude') || l.contains('soko')) {
      return _startMarket();
    }
    if (l.contains('réglement') || l.contains('reglement') || l.contains('legal') || l.contains('loi') || l.contains('fiscal') || l.contains('kisheria')) {
      return _startLegal();
    }
    if (l.contains('concurrent') || l.contains('competitor') || l.contains('mshindani')) {
      return _startCompetitor();
    }
    if (l.contains('business plan') || l.contains('businessplan') || l.contains('dossier final')) {
      return _startBusinessPlan();
    }
    await _sendToChat(text);
  }

  Future<void> _sendToChat(String text) async {
    setState(() => _sending = true);
    try {
      await ref.read(chatProvider.notifier).sendMessage(text);
      if (mounted) context.push(ThixIARoutes.chatPath(widget.projectCode));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Erreur chat : ${_Sanitizer.err(e)}', 'Chat error: ${_Sanitizer.err(e)}', 'Hitilafu ya gumzo: ${_Sanitizer.err(e)}'), style: _ts(13, c: Colors.white)),
          backgroundColor: SonaDesign.coral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmDelete() async {
    if (!_throttle()) return;
    final code = _Sanitizer.text(widget.projectCode, maxLength: 24);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaDesign.rLg)),
        title: Text(_s(ctx, 'Supprimer le projet ?', 'Delete project?', 'Futa mradi?'), style: _ts(16, w: FontWeight.w700)),
        content: Text(
          _s(ctx, 'Le projet $code et ses données seront supprimés.', 'Project $code and its data will be deleted.', 'Mradi $code na data yake vitafutwa.'),
          style: _ts(13, c: SonaDesign.soft, h: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_s(ctx, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(13, c: SonaDesign.soft, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_s(ctx, 'Supprimer', 'Delete', 'Futa'), style: _ts(13, c: SonaDesign.coral, w: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await ref.read(projectServiceProvider).deleteProject(widget.projectCode);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_s(context, 'Projet supprimé', 'Project deleted', 'Mradi umefutwa'), style: _ts(13, c: Colors.white)),
            backgroundColor: SonaDesign.mint,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ));
          context.go(ThixIARoutes.projects);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
              _s(context, 'Suppression impossible : ${_Sanitizer.err(e)}', 'Could not delete: ${_Sanitizer.err(e)}', 'Imeshindwa kufuta: ${_Sanitizer.err(e)}'),
              style: _ts(13, c: Colors.white),
            ),
            backgroundColor: SonaDesign.coral,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ));
        }
      }
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeProjectProvider);
    return active.when(
      loading: () => const Scaffold(
        backgroundColor: SonaDesign.bg,
        body: Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: SonaDesign.bg,
        appBar: _bar(context),
        body: Center(
          child: _Empty(
            icon: Icons.error_outline_rounded,
            title: _s(context, 'Impossible de charger le projet', 'Could not load project', 'Imeshindwa kupakia mradi'),
            subtitle: _Sanitizer.err(e),
            actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
            onAction: () => ref.read(activeProjectProvider.notifier).setActive(widget.projectCode),
          ),
        ),
      ),
      data: (p) => p == null
          ? Scaffold(
              backgroundColor: SonaDesign.bg,
              appBar: _bar(context),
              body: Center(
                child: _Empty(
                  icon: Icons.search_off_rounded,
                  title: _s(context, 'Projet introuvable', 'Project not found', 'Mradi haukupatikana'),
                  actionLabel: _s(context, 'Mes projets', 'My projects', 'Miradi yangu'),
                  onAction: () => context.go(ThixIARoutes.projects),
                ),
              ),
            )
          : _content(context, p),
    );
  }

  AppBar _bar(BuildContext context) => AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: SonaDesign.iris),
          onPressed: () => context.go(ThixIARoutes.projects),
        ),
        title: Text(_Sanitizer.text(widget.projectCode, maxLength: 24), style: _ts(14, w: FontWeight.w700)),
      );

  Widget _content(BuildContext context, ThixProject p) {
    final w = MediaQuery.sizeOf(context).width;
    final maxW = w >= 1024 ? 1080.0 : (w >= 600 ? 820.0 : w);
    return Scaffold(
      backgroundColor: SonaDesign.bg,
      body: _Scene(
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverAppBar(
              pinned: true,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              toolbarHeight: 52,
              titleSpacing: 0,
              flexibleSpace: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(color: Colors.white.withValues(alpha: 0.8)),
                ),
              ),
              leading: Semantics(
                button: true,
                label: _s(context, 'Retour', 'Back', 'Nyuma'),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, size: 20, color: SonaDesign.iris),
                  onPressed: () => context.go(ThixIARoutes.projects),
                ),
              ),
              title: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: SonaDesign.iris.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.folder_rounded, size: 16, color: SonaDesign.iris),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _Sanitizer.text(p.projectCode, maxLength: 24),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _ts(13.5, w: FontWeight.w700),
                  ),
                ),
              ]),
              actions: [
                _langSelector(),
                IconButton(
                  tooltip: _s(context, 'Documents', 'Documents', 'Nyaraka'),
                  onPressed: () => context.push(ThixIARoutes.documentsPath(widget.projectCode)),
                  icon: const Icon(Icons.folder_open_rounded, size: 21, color: SonaDesign.soft),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, size: 21, color: SonaDesign.iris),
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: SonaDesign.line),
                  ),
                  onSelected: (v) async {
                    if (v == 'market') await _startMarket();
                    if (v == 'legal') await _startLegal();
                    if (v == 'competitor') await _startCompetitor();
                    if (v == 'finance') await _startFinance();
                    if (v == 'business_plan') await _startBusinessPlan();
                    if (v == 'delete') await _confirmDelete();
                  },
                  itemBuilder: (_) => [
                    _menuItem('market', Icons.query_stats_rounded, _s(context, 'Analyse de marché', 'Market analysis', 'Uchambuzi wa soko'), SonaDesign.orchid),
                    _menuItem('legal', Icons.gavel_rounded, _s(context, 'Analyse juridique', 'Legal analysis', 'Uchambuzi wa kisheria'), SonaDesign.amber),
                    _menuItem('competitor', Icons.groups_rounded, _s(context, 'Concurrence', 'Competitors', 'Washindani'), SonaDesign.orchid),
                    _menuItem('finance', Icons.payments_rounded, 'Finance', SonaDesign.mint),
                    _menuItem('business_plan', Icons.description_rounded, 'Business plan', SonaDesign.iris),
                    const PopupMenuDivider(height: 8),
                    _menuItem('delete', Icons.delete_outline_rounded, _s(context, 'Supprimer', 'Delete', 'Futa'), SonaDesign.coral, destructive: true),
                  ],
                ),
                const SizedBox(width: 4),
              ],
              bottom: PreferredSize(
                preferredSize: Size.fromHeight(_exec ? 62 : 110),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    border: const Border(bottom: BorderSide(color: SonaDesign.line)),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _PhaseSwitcher(
                      isExecutionMode: _exec,
                      onModeChanged: (v) {
                        HapticFeedback.lightImpact();
                        setState(() => _exec = v);
                      },
                    ),
                    if (!_exec)
                      TabBar(
                        controller: _tab,
                        labelColor: SonaDesign.iris,
                        unselectedLabelColor: SonaDesign.soft,
                        indicatorColor: SonaDesign.iris,
                        indicatorWeight: 3,
                        dividerColor: Colors.transparent,
                        labelStyle: _ts(12.5, w: FontWeight.w800, c: SonaDesign.iris),
                        unselectedLabelStyle: _ts(12.5, c: SonaDesign.soft),
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          Tab(text: _s(context, 'Aperçu', 'Overview', 'Muhtasari'), height: 38),
                          Tab(text: _s(context, 'Analyses', 'Analyses', 'Uchambuzi'), height: 38),
                          Tab(text: _s(context, 'Mémoire', 'Memory', 'Kumbukumbu'), height: 38),
                          Tab(text: _s(context, 'Documents', 'Docs', 'Nyaraka'), height: 38),
                        ],
                      ),
                  ]),
                ),
              ),
            ),
            if (!_exec)
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxW),
                    child: _ProjectHeader(project: p),
                  ),
                ),
              ),
          ],
          body: _exec
              ? ExecutionDashboardFinal(
                  projectCode: widget.projectCode,
                  projectName: _Sanitizer.text(p.name, maxLength: 60),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxW),
                    child: TabBarView(controller: _tab, children: [
                      _KeepAlive(child: _OverviewTab(project: p)),
                      _KeepAlive(child: _AnalysesTab(projectCode: widget.projectCode, onRetry: _retry)),
                      _KeepAlive(child: _MemoryTab(projectCode: widget.projectCode)),
                      _KeepAlive(child: _DocsTab(projectCode: widget.projectCode)),
                    ]),
                  ),
                ),
        ),
      ),
      bottomNavigationBar: _exec
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                border: const Border(top: BorderSide(color: SonaDesign.line)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: _AiCommandBar(
                    onSubmit: _handleAiCommand,
                    hintText: _s(
                      context,
                      'Demandez à Sona sur ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…',
                      'Ask Sona about ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…',
                      'Uliza Sona kuhusu ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…',
                    ),
                    isLoading: _sending,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _langSelector() {
    final current = _langCode(context);
    final label = switch (current) { 'fr' => 'FR', 'sw' => 'SW', _ => 'EN' };
    return PopupMenuButton<String>(
      tooltip: _s(context, 'Langue', 'Language', 'Lugha'),
      initialValue: current,
      onSelected: (v) => setState(() => _langNotifier.value = v),
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (_) => [
        _langItem('fr', 'Français', '🇫🇷'),
        _langItem('en', 'English', '🇬🇧'),
        _langItem('sw', 'Kiswahili', '🇹🇿'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        margin: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: SonaDesign.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language_rounded, size: 14, color: SonaDesign.iris),
          const SizedBox(width: 4),
          Text(label, style: _ts(10.5, c: SonaDesign.iris, w: FontWeight.w800)),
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

  PopupMenuItem<String> _menuItem(String v, IconData i, String l, Color t, {bool destructive = false}) =>
      PopupMenuItem<String>(
        value: v,
        height: 42,
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: t.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(i, size: 15, color: t),
          ),
          const SizedBox(width: 10),
          Text(l, style: _ts(12.5, c: destructive ? SonaDesign.coral : SonaDesign.ink, w: FontWeight.w600)),
        ]),
      );
}

// ── Phase switcher (pilule dégradée comme l'accueil) ─────────────────────
class _PhaseSwitcher extends StatelessWidget {
  const _PhaseSwitcher({required this.isExecutionMode, required this.onModeChanged});
  final bool isExecutionMode;
  final ValueChanged<bool> onModeChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: SonaDesign.mist, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            _seg(context, Icons.insights_rounded, _s(context, 'Analyser', 'Analyze', 'Chambua'), !isExecutionMode,
                () => onModeChanged(false)),
            _seg(context, Icons.rocket_launch_rounded, _s(context, 'Exécuter', 'Execute', 'Tekeleza'), isExecutionMode,
                () => onModeChanged(true)),
          ]),
        ),
      );

  Widget _seg(BuildContext c, IconData i, String l, bool sel, VoidCallback onTap) => Expanded(
        child: Semantics(
          button: true,
          selected: sel,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                gradient: sel ? SonaDesign.grad : null,
                borderRadius: BorderRadius.circular(10),
                boxShadow: sel ? _shadow(0.06) : null,
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, size: 14, color: sel ? Colors.white : SonaDesign.soft),
                const SizedBox(width: 6),
                Text(l, style: _ts(12, c: sel ? Colors.white : SonaDesign.soft, w: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
}

// ── En-tête projet ───────────────────────────────────────────────────────
class _ProjectHeader extends StatelessWidget {
  const _ProjectHeader({required this.project});
  final ThixProject project;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final pct = (p.progress.clamp(0.0, 1.0) * 100).round();
    final statusColor = p.isActive ? SonaDesign.mint : (p.isArchived ? SonaDesign.soft : SonaDesign.amber);
    final statusLabel = p.isActive
        ? _s(context, 'Actif', 'Active', 'Hai')
        : (p.isArchived
            ? _s(context, 'Archivé', 'Archived', 'Imehifadhiwa')
            : _s(context, 'Brouillon', 'Draft', 'Rasimu'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: _Glass(
        padding: const EdgeInsets.all(16),
        blur: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(gradient: SonaDesign.grad, borderRadius: BorderRadius.circular(13)),
              child: const Icon(Icons.folder_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_Sanitizer.text(p.name, maxLength: 60),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(17, w: FontWeight.w700, ls: -0.3)),
                const SizedBox(height: 3),
                Text(_Sanitizer.text(p.projectCode, maxLength: 24), style: _ts(11, c: SonaDesign.soft)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(statusLabel, style: _ts(10, c: statusColor, w: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _metaChip(Icons.category_rounded, _Sanitizer.text(p.sector, maxLength: 40), SonaDesign.iris),
            _metaChip(Icons.public_rounded, _Sanitizer.text(p.country, maxLength: 30), SonaDesign.orchid),
            if (p.city != null && p.city!.trim().isNotEmpty)
              _metaChip(Icons.location_on_outlined, _Sanitizer.text(p.city, maxLength: 30), SonaDesign.soft),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _Progress(value: p.progress)),
            const SizedBox(width: 8),
            Text('$pct%', style: _ts(11, c: SonaDesign.iris, w: FontWeight.w800)),
          ]),
        ]),
      ),
    );
  }

  Widget _metaChip(IconData i, String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 12, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(t,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, c: c, w: FontWeight.w600)),
          ),
        ]),
      );
}

// ── Barre de commande IA ─────────────────────────────────────────────────
class _AiCommandBar extends StatefulWidget {
  const _AiCommandBar({required this.onSubmit, required this.hintText, required this.isLoading});
  final ValueChanged<String> onSubmit;
  final String hintText;
  final bool isLoading;

  @override
  State<_AiCommandBar> createState() => _AiCommandBarState();
}

class _AiCommandBarState extends State<_AiCommandBar> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _send() {
    final t = _c.text.trim();
    if (t.isEmpty || widget.isLoading) return;
    _c.clear();
    widget.onSubmit(t);
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: SonaDesign.mist.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: SonaDesign.line),
            ),
            child: TextField(
              controller: _c,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: _ts(13.5, c: SonaDesign.ink),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: _ts(12.5, c: SonaDesign.soft),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: _s(context, 'Envoyer', 'Send', 'Tuma'),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: widget.isLoading ? null : _send,
              child: Ink(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  gradient: SonaDesign.grad,
                  shape: BoxShape.circle,
                ),
                child: widget.isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 20),
              ),
            ),
          ),
        ),
      ]);
}

// ── Carte fait (mémoire) ─────────────────────────────────────────────────
class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact});
  final ProjectFact fact;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (fact.type) {
      'fact' => (_s(context, 'Fait', 'Fact', 'Ukweli'), SonaDesign.mint),
      'estimation' => (_s(context, 'Estimation', 'Estimation', 'Makadirio'), SonaDesign.amber),
      'hypothesis' => (_s(context, 'Hypothèse', 'Hypothesis', 'Dhana'), SonaDesign.orchid),
      _ => (_s(context, 'Note', 'Note', 'Kumbuka'), SonaDesign.soft),
    };
    final src = fact.sourceUrl ?? fact.sourceName;
    return _Glass(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: _ts(9.5, c: color, w: FontWeight.w800)),
          ),
          const Spacer(),
          Text('${(fact.confidence * 100).round()} %', style: _ts(10, c: SonaDesign.soft, w: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        Text(fact.content, style: _ts(12.5, c: SonaDesign.ink, h: 1.45)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              final u = Uri.tryParse(src);
              if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
                try {
                  await launchUrl(u, mode: LaunchMode.externalApplication);
                } catch (_) {}
              }
            },
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaDesign.orchid),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(10.5, c: SonaDesign.orchid, w: FontWeight.w600),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ── Onglet Aperçu ────────────────────────────────────────────────────────
class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.project});
  final ThixProject project;

  Widget _stat(IconData i, Color c, String v, String l) => Expanded(
        child: _Glass(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
              child: Icon(i, size: 15, color: c),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v, style: _ts(15, w: FontWeight.w800)),
                Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(9.5, c: SonaDesign.soft)),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = project;
    final pct = (p.progress.clamp(0.0, 1.0) * 100).round();
    final code = p.projectCode;
    final modules = <(IconData, String, String, Color)>[
      (Icons.query_stats_rounded, _s(context, 'Marché', 'Market', 'Soko'), ThixIARoutes.marketPath(code), SonaDesign.orchid),
      (Icons.payments_rounded, 'Finance', ThixIARoutes.financePath(code), SonaDesign.mint),
      (Icons.gavel_rounded, _s(context, 'Juridique', 'Legal', 'Kisheria'), ThixIARoutes.legalPath(code), SonaDesign.amber),
      (Icons.description_rounded, 'Business', ThixIARoutes.businessPath(code), SonaDesign.iris),
      (Icons.travel_explore_rounded, _s(context, 'Recherche', 'Research', 'Utafiti'), ThixIARoutes.researchPath(code), SonaDesign.orchid),
      (Icons.forum_rounded, 'Copilot', ThixIARoutes.chatPath(code), SonaDesign.iris),
      (Icons.folder_open_rounded, _s(context, 'Documents', 'Docs', 'Nyaraka'), ThixIARoutes.documentsPath(code), SonaDesign.soft),
      (Icons.picture_as_pdf_rounded, _s(context, 'Rapports', 'Reports', 'Ripoti'), ThixIARoutes.reportsPath(code), SonaDesign.coral),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      children: [
        Row(children: [
          _stat(Icons.insights_rounded, SonaDesign.iris, '${p.analysesCount}', _s(context, 'Analyses', 'Analyses', 'Uchambuzi')),
          const SizedBox(width: 8),
          _stat(Icons.description_rounded, SonaDesign.orchid, '${p.documentsCount}', _s(context, 'Documents', 'Docs', 'Nyaraka')),
          const SizedBox(width: 8),
          _stat(Icons.donut_large_rounded, SonaDesign.mint, '$pct%', _s(context, 'Progression', 'Progress', 'Maendeleo')),
        ]),
        const SizedBox(height: 12),
        _Glass(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_Sanitizer.text(p.name, maxLength: 60), style: _ts(17, w: FontWeight.w700, ls: -0.3)),
            if (p.summary != null && p.summary!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(_s(context, 'Résumé', 'Summary', 'Muhtasari'), style: _ts(12.5, w: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(_Sanitizer.text(p.summary, maxLength: 2000), style: _ts(12.5, h: 1.45)),
            ],
            if (p.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in p.tags.take(8))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: SonaDesign.mist, borderRadius: BorderRadius.circular(8)),
                    child: Text('#${_Sanitizer.text(t, maxLength: 24)}',
                        style: _ts(10, c: SonaDesign.iris, w: FontWeight.w700)),
                  ),
              ]),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(color: SonaDesign.line, height: 1),
            ),
            Text('${_s(context, 'Progression', 'Progress', 'Maendeleo')} $pct%', style: _ts(12.5, w: FontWeight.w700)),
            const SizedBox(height: 8),
            _Progress(value: p.progress),
            const SizedBox(height: 8),
            Text(
              '${_s(context, 'Créé le', 'Created', 'Imeundwa')} ${_dateFmt.format(p.createdAt)} · '
              '${_s(context, 'mis à jour', 'updated', 'imesasishwa')} ${_dateFmt.format(p.updatedAt)}',
              style: _ts(10.5, c: SonaDesign.soft),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text(_s(context, 'Accès aux modules', 'Module access', 'Ufikiaji wa moduli'), style: _ts(14, w: FontWeight.w700)),
        const SizedBox(height: 10),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.8,
          children: [
            for (final (icon, label, route, color) in modules)
              _Glass(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.push(route);
                },
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9)),
                    child: Icon(icon, size: 15, color: color),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(label,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(12, c: SonaDesign.ink, w: FontWeight.w700)),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 17, color: SonaDesign.soft),
                ]),
              ),
          ],
        ),
      ],
    );
  }
}

// ── Onglet Analyses ──────────────────────────────────────────────────────
class _AnalysesTab extends ConsumerWidget {
  const _AnalysesTab({required this.projectCode, required this.onRetry});
  final String projectCode;
  final Future<void> Function(ProjectAnalysis) onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(analysesProvider).when(
        loading: () => const Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
        error: (e, _) => Center(
          child: _Empty(
            icon: Icons.error_outline_rounded,
            title: _s(context, 'Erreur analyses', 'Analyses error', 'Hitilafu ya uchambuzi'),
            subtitle: _Sanitizer.err(e),
            actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
            onAction: () => ref.read(analysesProvider.notifier).refresh(),
          ),
        ),
        data: (a) => a.isEmpty
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
                children: [
                  _Empty(
                    icon: Icons.insights_rounded,
                    title: _s(context, 'Aucune analyse', 'No analyses', 'Hakuna uchambuzi'),
                    subtitle: _s(context, 'Lancez une analyse pour démarrer.', 'Run an analysis to begin.', 'Anzisha uchambuzi kuanza.'),
                    actionLabel: _s(context, 'Lancer', 'Start', 'Anza'),
                    onAction: () => context.push(ThixIARoutes.analysisPath(projectCode)),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                itemCount: a.length,
                itemBuilder: (_, i) {
                  final x = a[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AnalysisTile(
                      key: ValueKey(x.id),
                      analysis: x,
                      onRetry: () => onRetry(x),
                      onCancel: () async {
                        try {
                          await ref.read(analysesProvider.notifier).cancelAnalysis(x.id);
                        } catch (_) {}
                      },
                      onDelete: () async {
                        try {
                          await ref.read(analysesProvider.notifier).deleteAnalysis(x.id);
                        } catch (_) {}
                      },
                    ),
                  );
                },
              ),
      );
}

class _AnalysisTile extends StatefulWidget {
  const _AnalysisTile({
    super.key,
    required this.analysis,
    required this.onRetry,
    required this.onCancel,
    required this.onDelete,
  });
  final ProjectAnalysis analysis;
  final VoidCallback onRetry, onCancel, onDelete;

  @override
  State<_AnalysisTile> createState() => _AnalysisTileState();
}

class _AnalysisTileState extends State<_AnalysisTile> {
  bool _open = false;
  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => (_s(context, 'Terminé', 'Done', 'Imekamilika'), SonaDesign.mint),
      AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running', 'Inaendelea'), SonaDesign.orchid),
      AnalysisStatus.failed => (_s(context, 'Échec', 'Failed', 'Imeshindwa'), SonaDesign.coral),
      AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled', 'Imeghairiwa'), SonaDesign.soft),
    };
    final content = a.resultJson?['content']?.toString() ?? a.summary ?? '';
    final conf = _norm(a.confidence);
    return _Glass(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(a.title ?? a.type,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(14, w: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: _ts(9.5, c: color, w: FontWeight.w800)),
          ),
        ]),
        if (a.createdAt != null) ...[
          const SizedBox(height: 4),
          Text(_dateTimeFmt.format(a.createdAt!), style: _ts(10, c: SonaDesign.soft)),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          _Progress(value: a.progress <= 0 ? 0.04 : _norm(a.progress)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(_s(context, 'Génération en cours…', 'Generating…', 'Inatengeneza…'), style: _ts(12, c: SonaDesign.soft)),
            ),
            TextButton(
              onPressed: widget.onCancel,
              child: Text(_s(context, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(11.5, c: SonaDesign.coral, w: FontWeight.w700)),
            ),
          ]),
        ] else if (a.isFailed || a.status == AnalysisStatus.cancelled) ...[
          Text(
            content.isEmpty ? _s(context, 'Aucun résultat. Réessayez.', 'No result. Retry.', 'Hakuna matokeo. Jaribu tena.') : content,
            style: _ts(12.5, c: SonaDesign.ink),
          ),
          const SizedBox(height: 10),
          _Btn(
            label: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
            icon: Icons.replay_rounded,
            onTap: widget.onRetry,
          ),
        ] else ...[
          if (content.isNotEmpty)
            RepaintBoundary(
              child: _open
                  ? MarkdownBody(
                      data: content,
                      selectable: true,
                      shrinkWrap: true,
                      styleSheet: MarkdownStyleSheet(
                        p: _ts(13, c: SonaDesign.ink, h: 1.5),
                        a: _ts(13, c: SonaDesign.orchid, w: FontWeight.w700),
                        listBullet: _ts(13, c: SonaDesign.iris),
                      ),
                    )
                  : Text(content, maxLines: 3, overflow: TextOverflow.ellipsis, style: _ts(12.5, c: SonaDesign.ink, h: 1.45)),
            )
          else
            Text(_s(context, 'Résultat vide.', 'Empty result.', 'Matokeo tupu.'), style: _ts(12.5, c: SonaDesign.soft)),
          if (content.length > 160)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _open = !_open),
                child: Text(
                  _open ? _s(context, 'Réduire', 'Collapse', 'Kunja') : _s(context, 'Lire plus', 'Read more', 'Soma zaidi'),
                  style: _ts(11.5, c: SonaDesign.orchid, w: FontWeight.w700),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _Progress(value: conf)),
            const SizedBox(width: 10),
            Text('${_s(context, 'Confiance', 'Confidence', 'Kujiamini')} ${(conf * 100).round()} %',
                style: _ts(9.5, c: SonaDesign.soft, w: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _Chip(
              icon: Icons.copy_rounded,
              label: _s(context, 'Copier', 'Copy', 'Nakili'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: content));
                HapticFeedback.selectionClick();
              },
            ),
            const SizedBox(width: 8),
            _Chip(
              icon: Icons.delete_outline_rounded,
              label: _s(context, 'Supprimer', 'Delete', 'Futa'),
              onTap: widget.onDelete,
              color: SonaDesign.coral,
            ),
          ]),
        ],
      ]),
    );
  }
}

// ── Onglet Mémoire ───────────────────────────────────────────────────────
class _MemoryTab extends ConsumerStatefulWidget {
  const _MemoryTab({required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<_MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends ConsumerState<_MemoryTab> {
  bool _gen = false;

  Future<void> _generate() async {
    final p = ref.read(activeProjectProvider).value;
    final mem = ref.read(projectMemoryProvider).value;
    final analyses = ref.read(analysesProvider).value ?? [];
    if (p == null || mem == null) return;
    if (analyses.where((a) => a.isCompleted).isEmpty && mem.facts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_s(context, "Lancez d'abord une analyse", 'Run an analysis first', 'Anzisha uchambuzi kwanza'),
            style: _ts(13, c: Colors.white)),
        backgroundColor: SonaDesign.amber,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ));
      return;
    }
    final cfg = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode);
    if (cfg == null || !mounted) return;
    setState(() => _gen = true);
    try {
      await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(
            ideaDescription: [p.name, p.summary ?? ''].join('\n'),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Génération du business plan lancée', 'Business plan generation started',
                  'Uundaji wa mpango wa biashara umeanza'),
              style: _ts(13, c: Colors.white)),
          backgroundColor: SonaDesign.mint,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Erreur : ${_Sanitizer.err(e)}', 'Error: ${_Sanitizer.err(e)}', 'Hitilafu: ${_Sanitizer.err(e)}'),
              style: _ts(13, c: Colors.white)),
          backgroundColor: SonaDesign.coral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
      }
    } finally {
      if (mounted) setState(() => _gen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectMemoryProvider);
    final completed = (ref.watch(analysesProvider).value ?? []).where((a) => a.isCompleted).length;
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
      error: (e, _) => Center(
        child: _Empty(
          icon: Icons.error_outline_rounded,
          title: _s(context, 'Erreur mémoire', 'Memory error', 'Hitilafu ya kumbukumbu'),
          subtitle: _Sanitizer.err(e),
          actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
          onAction: () => ref.read(projectMemoryProvider.notifier).refresh(),
        ),
      ),
      data: (mem) {
        final facts = mem?.facts ?? [];
        final questions = mem?.openQuestions ?? [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
          children: [
            _Glass(
              tint: SonaDesign.iris,
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: SonaDesign.iris.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: SonaDesign.iris, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_s(context, 'Dossier final', 'Final dossier', 'Faili la mwisho'), style: _ts(14.5, w: FontWeight.w700)),
                      Text(
                        '$completed ${_s(context, 'analyses', 'analyses', 'uchambuzi')} • ${facts.length} ${_s(context, 'faits', 'facts', 'ukweli')}',
                        style: _ts(11.5, c: SonaDesign.soft),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                _Btn(
                  expanded: true,
                  icon: Icons.rocket_launch_rounded,
                  label: _gen
                      ? _s(context, 'Génération…', 'Generating…', 'Inatengeneza…')
                      : _s(context, 'Générer le business plan', 'Generate business plan', 'Unda mpango wa biashara'),
                  onTap: _gen ? null : _generate,
                ),
              ]),
            ),
            const SizedBox(height: 18),
            if (facts.isEmpty)
              _Empty(
                icon: Icons.psychology_outlined,
                title: _s(context, 'Aucun fait en mémoire', 'No facts in memory', 'Hakuna ukweli kumbukumbuni'),
                subtitle: _s(context, 'Les analyses alimentent la mémoire projet.', 'Analyses feed the project memory.',
                    'Uchambuzi hulisha kumbukumbu ya mradi.'),
              )
            else ...[
              Text('${_s(context, 'Faits en mémoire', 'Facts in memory', 'Ukweli kumbukumbuni')} (${facts.length})',
                  style: _ts(14, w: FontWeight.w700)),
              const SizedBox(height: 10),
              ...facts.map((f) => Padding(padding: const EdgeInsets.only(bottom: 8), child: _FactTile(fact: f))),
            ],
            if (questions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(_s(context, 'Questions ouvertes', 'Open questions', 'Maswali wazi'), style: _ts(14, w: FontWeight.w700)),
              const SizedBox(height: 10),
              _Glass(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final q in questions.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.help_outline_rounded, size: 15, color: SonaDesign.orchid),
                          const SizedBox(width: 6),
                          Expanded(child: Text(q, style: _ts(12, c: SonaDesign.ink, h: 1.4))),
                        ]),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ── Onglet Documents ─────────────────────────────────────────────────────
class _DocsTab extends ConsumerWidget {
  const _DocsTab({required this.projectCode});
  final String projectCode;

  Future<void> _open(BuildContext context, WidgetRef ref, ProjectDocument d) async {
    try {
      final url = await ref
          .read(supabaseClientProvider)
          .storage
          .from('thix-documents')
          .createSignedUrl(d.filePath, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Ouverture impossible : ${_Sanitizer.err(e)}', 'Could not open: ${_Sanitizer.err(e)}',
                  'Imeshindwa kufungua: ${_Sanitizer.err(e)}'),
              style: _ts(13, c: Colors.white)),
          backgroundColor: SonaDesign.coral,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ));
      }
    }
  }

  String _size(int b) => b >= 1024 * 1024
      ? '${(b / 1048576).toStringAsFixed(1)} Mo'
      : '${(b / 1024).toStringAsFixed(1)} Ko';

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(documentsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
        error: (e, _) => Center(
          child: _Empty(
            icon: Icons.error_outline_rounded,
            title: _s(context, 'Erreur documents', 'Documents error', 'Hitilafu ya nyaraka'),
            subtitle: _Sanitizer.err(e),
            actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
            onAction: () => ref.read(documentsProvider.notifier).refresh(),
          ),
        ),
        data: (docs) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [
            _Glass(
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => BpDocumentEditorPage(projectCode: projectCode),
                ));
              },
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: SonaDesign.iris.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.menu_book_rounded, color: SonaDesign.iris, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_s(context, 'Document Business Plan', 'Business Plan document', 'Nyaraka ya Mpango wa Biashara'),
                        style: _ts(13.5, w: FontWeight.w700)),
                    Text(_s(context, 'Ouvrir et modifier', 'Open and edit', 'Fungua na uhariri'),
                        style: _ts(11.5, c: SonaDesign.soft)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: SonaDesign.iris, size: 22),
              ]),
            ),
            const SizedBox(height: 12),
            _Glass(
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => DocumentsPage(projectCode: projectCode),
                ));
              },
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                const Icon(Icons.folder_open_rounded, size: 19, color: SonaDesign.orchid),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(_s(context, 'Ouvrir le studio documents', 'Open document studio', 'Fungua studio ya nyaraka'),
                      style: _ts(12.5, c: SonaDesign.iris, w: FontWeight.w700)),
                ),
                const Icon(Icons.chevron_right_rounded, color: SonaDesign.soft, size: 19),
              ]),
            ),
            const SizedBox(height: 18),
            if (docs.isEmpty)
              _Empty(
                icon: Icons.folder_open_rounded,
                title: _s(context, 'Aucun autre document', 'No other documents', 'Hakuna nyaraka zingine'),
              )
            else ...[
              Text('${_s(context, 'Documents', 'Documents', 'Nyaraka')} (${docs.length})', style: _ts(14, w: FontWeight.w700)),
              const SizedBox(height: 10),
              ...docs.map((d) => _Glass(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    child: Row(children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: SonaDesign.mist, borderRadius: BorderRadius.circular(10)),
                        child: Icon(d.isPdf ? Icons.picture_as_pdf_rounded : Icons.description_outlined,
                            color: d.isPdf ? SonaDesign.coral : SonaDesign.soft, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_Sanitizer.text(d.fileName, maxLength: 50),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(12.5, w: FontWeight.w700)),
                          Text('${_size(d.fileSize)} · ${d.status.name}', style: _ts(10, c: SonaDesign.soft)),
                        ]),
                      ),
                      _IconBtn(
                        icon: Icons.open_in_new_rounded,
                        tooltip: _s(context, 'Ouvrir', 'Open', 'Fungua'),
                        onTap: () => _open(context, ref, d),
                      ),
                    ]),
                  )),
            ],
          ],
        ),
      );
}
