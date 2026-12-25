// lib/presentation/thix_ia/pages/project_detail_page.dart
//
// ProjectDetailPage — Sona S.I · compact light (v2)
//
// • Textes FR/EN en dur (plus d'AppLocalizations)
// • Design aligné sur la page d'accueil Sona S.I (compact, propre)
// • Sécurité : sanitization des entrées, throttling, HapticFeedback

import 'package:flutter/foundation.dart';
import 'package:sona_ai/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/thix_design_policy.dart';

import '../core/constants/thix_ia_routes.dart';
import '../models/thix_project.dart';
import '../providers/thix_ia_provider.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/document_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/project_header.dart';
import '../widgets/fact_card.dart';
import '../widgets/analysis_progress_widget.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/ai_command_bar.dart';
import '../widgets/phase_switcher.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'execution/execution_dashboard_final.dart';
import 'bp_document_editor_page.dart';

// ─── i18n minimaliste FR/EN ─────────────────────────────────────────────────
String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

// ============================================================================
// PALETTE (identique à l'accueil Sona S.I)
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

  static List<BoxShadow> soft([double a = 0.04, double b = 12, double y = 4]) =>
      [BoxShadow(color: Colors.black.withValues(alpha: a), blurRadius: b, offset: Offset(0, y))];
}

// ============================================================================
// CONSTANTS & SANITIZER
// ============================================================================

const int _kMaxNameLength = 60;
const int _kMaxSectorLength = 40;
const Duration _kTapThrottle = Duration(milliseconds: 400);

class _Sanitizer {
  _Sanitizer._();

  static String text(String? input, {required int maxLength}) {
    if (input == null) return '';
    final s = input.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
    return s.length > maxLength ? '${s.substring(0, maxLength)}…' : s;
  }

  static String errorMessage(Object error) {
    final msg = error.toString().replaceFirst('Exception: ', '');
    return msg.length > 120 ? '${msg.substring(0, 120)}…' : msg;
  }

  static bool alreadyExists(String msg) {
    final m = msg.toLowerCase();
    return m.contains('existe déjà') || m.contains('already exists');
  }
}

// ============================================================================
// LOGGING
// ============================================================================

class _ProjectDetailLogger {
  static const _tag = 'ProjectDetail';
  static void info(String m, [Map<String, dynamic>? d]) => _log('INFO', m, d);
  static void error(String m, [Map<String, dynamic>? d]) => _log('ERROR', m, d);
  static void _log(String l, String m, Map<String, dynamic>? d) {
    if (!kDebugMode && l == 'INFO') return;
    final data = d != null ? ' ${d.entries.map((e) => '${e.key}=${e.value}').join(', ')}' : '';
    debugPrint('[$_tag] [$l] $m$data');
  }
}

// ============================================================================
// CARTE
// ============================================================================

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding, this.margin, this.color, this.radius = 16});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? _K.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: _K.line),
        boxShadow: _K.soft(),
      ),
      child: child,
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.title, required this.error, required this.onRetry});
  final String title;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: _Card(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: ThixPolicy.danger.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.error_outline_rounded, color: ThixPolicy.danger, size: 21),
              ),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _K.ink)),
              const SizedBox(height: 4),
              Text(_Sanitizer.errorMessage(error), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: _K.inkSoft)),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: ThixPolicy.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(_s(context, 'Réessayer', 'Retry'), style: const TextStyle(fontSize: 12.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// PAGE
// ============================================================================

class ProjectDetailPage extends ConsumerStatefulWidget {
  const ProjectDetailPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends ConsumerState<ProjectDetailPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isSending = false;
  bool _isExecutionMode = false;
  DateTime? _lastTap;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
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
        _ProjectDetailLogger.info('Project loaded', {'projectCode': widget.projectCode});
      } catch (e) {
        _ProjectDetailLogger.error('Init error', {'error': '$e'});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool _throttle() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) < _kTapThrottle) return false;
    _lastTap = now;
    return true;
  }

  // ════════════════════════════════════════════════════════════════════
  // HELPERS
  // ════════════════════════════════════════════════════════════════════

  String _buildIdeaContext(ThixProject p) {
    return [
      _Sanitizer.text(p.name, maxLength: 200),
      if (p.summary != null && p.summary!.trim().isNotEmpty) _Sanitizer.text(p.summary!, maxLength: 2000),
    ].where((e) => e.trim().isNotEmpty).join('\n');
  }

  void _onAnalysisStarted(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: ThixPolicy.success, behavior: SnackBarBehavior.floating),
    );
    _tabController.animateTo(1);
  }

  void _showError(Object e) {
    if (!mounted) return;
    final msg = _Sanitizer.errorMessage(e);
    final exists = _Sanitizer.alreadyExists(msg);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: exists ? ThixPolicy.warning : ThixPolicy.danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (exists) _tabController.animateTo(1);
  }

  // ════════════════════════════════════════════════════════════════════
  // ACTIONS
  // ════════════════════════════════════════════════════════════════════

  Future<void> _startMarket() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.selectionClick();
    try {
      await ref.read(analysesProvider.notifier).startMarketAnalysis(country: p.country, sector: p.sector, ideaDescription: _buildIdeaContext(p));
      if (!mounted) return;
      _onAnalysisStarted(_s(context, 'Analyse de marché lancée', 'Market analysis started'));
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
      await ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: p.country, sector: p.sector, ideaDescription: _buildIdeaContext(p));
      if (!mounted) return;
      _onAnalysisStarted(_s(context, 'Analyse juridique lancée', 'Legal analysis started'));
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
      await ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: p.country, sector: p.sector, ideaDescription: _buildIdeaContext(p));
      if (!mounted) return;
      _onAnalysisStarted(_s(context, 'Analyse de la concurrence lancée', 'Competitor analysis started'));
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
      await ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _buildIdeaContext(p));
      if (!mounted) return;
      _onAnalysisStarted(_s(context, 'Analyse financière lancée', 'Finance analysis started'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _startBusinessPlan() async {
    if (!_throttle()) return;
    final p = ref.read(activeProjectProvider).value;
    if (p == null) return;
    HapticFeedback.mediumImpact();

    final config = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode);
    if (config == null || !mounted) return;

    try {
      await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(ideaDescription: _buildIdeaContext(p));
      if (!mounted) return;
      _onAnalysisStarted(_s(context, 'Génération du business plan lancée', 'Business plan generation started'));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _handleAiCommand(String text) async {
    final lower = text.toLowerCase().trim();
    if (lower.isEmpty) return;

    final isMarket = lower.contains('marché') || lower.contains('market') || lower.contains('etude') || lower.contains('étude');
    final isLegal = lower.contains('réglement') || lower.contains('reglement') || lower.contains('legal') || lower.contains('loi') || lower.contains('fiscal');
    final isCompetitor = lower.contains('concurrent') || lower.contains('compétiteur') || lower.contains('competitor');
    final isBusinessPlan = lower.contains('business plan') || lower.contains('businessplan') || lower.contains('dossier final') || lower.contains('génère le business') || lower.contains('genere le business');

    if (isMarket) {
      await _startMarket();
      return;
    }
    if (isLegal) {
      await _startLegal();
      return;
    }
    if (isCompetitor) {
      try {
        final p = ref.read(activeProjectProvider).value;
        if (p != null) {
          await ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: p.country, sector: p.sector, ideaDescription: _buildIdeaContext(p));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_s(context, 'Analyse de la concurrence lancée', 'Competitor analysis started')),
              behavior: SnackBarBehavior.floating,
            ));
            _tabController.animateTo(1);
          }
        }
      } catch (_) {
        await _sendToChat(text);
      }
      return;
    }
    if (isBusinessPlan) {
      await _startBusinessPlan();
      return;
    }

    await _sendToChat(text);
  }

  Future<void> _sendToChat(String text) async {
    setState(() => _isSending = true);
    try {
      await ref.read(chatProvider.notifier).sendMessage(text);
      if (mounted) context.push(ThixIARoutes.chatPath(widget.projectCode));
    } catch (e) {
      if (mounted) {
        final m = _Sanitizer.errorMessage(e);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_s(context, 'Erreur du chat : $m', 'Chat error: $m')),
          backgroundColor: ThixPolicy.danger,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _confirmDeleteProject() async {
    if (!_throttle()) return;
    final safeCode = _Sanitizer.text(widget.projectCode, maxLength: 24);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _K.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(_s(ctx, 'Supprimer le projet ?', 'Delete project?'), style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 16)),
        content: Text(
          _s(ctx, 'Le projet $safeCode et toutes ses données seront supprimés définitivement.',
              'Project $safeCode and all its data will be permanently deleted.'),
          style: const TextStyle(color: _K.inkSoft, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_s(ctx, 'Annuler', 'Cancel'), style: const TextStyle(color: _K.inkSoft)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ThixPolicy.danger),
            child: Text(_s(ctx, 'Supprimer', 'Delete')),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await ref.read(projectServiceProvider).deleteProject(widget.projectCode);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_s(context, 'Projet supprimé', 'Project deleted')),
            backgroundColor: ThixPolicy.success,
            behavior: SnackBarBehavior.floating,
          ));
          context.go(ThixIARoutes.projects);
        }
      } catch (e) {
        if (mounted) {
          final m = _Sanitizer.errorMessage(e);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_s(context, 'Suppression impossible : $m', 'Could not delete: $m')),
            backgroundColor: ThixPolicy.danger,
            behavior: SnackBarBehavior.floating,
          ));
        }
      }
    }
  }

  // ════════════════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final activeAsync = ref.watch(activeProjectProvider);

    return activeAsync.when(
      loading: () => const Scaffold(backgroundColor: _K.bg, body: Center(child: CircularProgressIndicator(color: ThixPolicy.primary))),
      error: (e, _) => Scaffold(
        backgroundColor: _K.bg,
        appBar: _simpleAppBar(context),
        body: _ErrorBox(
          title: _s(context, 'Impossible de charger le projet', 'Could not load the project'),
          error: e,
          onRetry: () => ref.read(activeProjectProvider.notifier).setActive(widget.projectCode),
        ),
      ),
      data: (activeProject) {
        if (activeProject == null) {
          return Scaffold(
            backgroundColor: _K.bg,
            appBar: _simpleAppBar(context),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _K.line)),
                    child: const Icon(Icons.search_off_rounded, size: 26, color: _K.muted),
                  ),
                  const SizedBox(height: 12),
                  Text(_s(context, 'Projet introuvable', 'Project not found'), style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.go(ThixIARoutes.projects),
                    child: Text(_s(context, 'Mes projets', 'My projects'), style: const TextStyle(color: ThixPolicy.primary, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          );
        }
        return _buildContent(context, activeProject);
      },
    );
  }

  AppBar _simpleAppBar(BuildContext context) => AppBar(
        backgroundColor: _K.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 54,
        shape: const Border(bottom: BorderSide(color: _K.line)),
        title: Text(_Sanitizer.text(widget.projectCode, maxLength: 24), style: const TextStyle(color: _K.ink, fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w700)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _K.ink),
          onPressed: () => context.go(ThixIARoutes.projects),
        ),
      );

  Widget _buildContent(BuildContext context, ThixProject activeProject) {
    return Scaffold(
      backgroundColor: _K.bg,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverAppBar(
            pinned: true,
            backgroundColor: _K.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 52,
            titleSpacing: 0,
            title: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.folder_rounded, size: 16, color: ThixPolicy.primary),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _Sanitizer.text(activeProject.projectCode, maxLength: 24),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 13.5, color: _K.ink),
                  ),
                ),
              ],
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _K.ink),
              onPressed: () {
                HapticFeedback.selectionClick();
                context.go(ThixIARoutes.projects);
              },
            ),
            actions: [
              IconButton(
                tooltip: _s(context, 'Documents', 'Documents'),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  context.push(ThixIARoutes.documentsPath(widget.projectCode));
                },
                icon: const Icon(Icons.folder_open_rounded, size: 21, color: _K.inkSoft),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 21, color: _K.ink),
                color: _K.surface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: _K.line)),
                onSelected: (value) async {
                  if (value == 'market') await _startMarket();
                  if (value == 'legal') await _startLegal();
                  if (value == 'competitor') await _startCompetitor();
                  if (value == 'finance') await _startFinance();
                  if (value == 'business_plan') await _startBusinessPlan();
                  if (value == 'delete') await _confirmDeleteProject();
                },
                itemBuilder: (context) => [
                  _popupItem('market', Icons.query_stats_rounded, _s(context, 'Analyse de marché', 'Market analysis'), _K.violet),
                  _popupItem('legal', Icons.gavel_rounded, _s(context, 'Analyse juridique', 'Legal analysis'), _K.amber),
                  _popupItem('competitor', Icons.groups_rounded, _s(context, 'Concurrence', 'Competitors'), _K.cyan),
                  _popupItem('finance', Icons.payments_rounded, 'Finance', _K.green),
                  _popupItem('business_plan', Icons.description_rounded, 'Business plan', ThixPolicy.primary),
                  const PopupMenuDivider(),
                  _popupItem('delete', Icons.delete_outline_rounded, _s(context, 'Supprimer le projet', 'Delete project'), ThixPolicy.danger, isDestructive: true),
                ],
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(_isExecutionMode ? 64 : 112),
              child: Container(
                decoration: const BoxDecoration(color: _K.surface, border: Border(bottom: BorderSide(color: _K.line))),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhaseSwitcher(
                      isExecutionMode: _isExecutionMode,
                      onModeChanged: (val) {
                        HapticFeedback.lightImpact();
                        setState(() => _isExecutionMode = val);
                      },
                    ),
                    if (!_isExecutionMode)
                      TabBar(
                        controller: _tabController,
                        labelColor: ThixPolicy.primary,
                        unselectedLabelColor: _K.muted,
                        indicatorColor: ThixPolicy.primary,
                        indicatorWeight: 3.0,
                        dividerColor: Colors.transparent,
                        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                        unselectedLabelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        tabs: [
                          Tab(text: _s(context, 'Aperçu', 'Overview'), height: 38),
                          Tab(text: _s(context, 'Analyses', 'Analyses'), height: 38),
                          Tab(text: _s(context, 'Mémoire', 'Memory'), height: 38),
                          Tab(text: _s(context, 'Documents', 'Docs'), height: 38),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (!_isExecutionMode)
            SliverToBoxAdapter(child: ProjectHeader(project: activeProject, progress: activeProject.progress))
          else
            const SliverToBoxAdapter(child: SizedBox.shrink()),
        ],
        body: _isExecutionMode
            ? ExecutionDashboardFinal(projectCode: widget.projectCode, projectName: _Sanitizer.text(activeProject.name, maxLength: _kMaxNameLength))
            : TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(project: activeProject),
                  _AnalysesTab(projectCode: widget.projectCode),
                  _MemoryTab(projectCode: widget.projectCode),
                  _DocsTab(projectCode: widget.projectCode),
                ],
              ),
      ),
      bottomNavigationBar: _isExecutionMode
          ? null
          : Container(
              decoration: BoxDecoration(
                color: _K.surface,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, -2))],
                border: const Border(top: BorderSide(color: _K.line)),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: AiCommandBar(
                    onSubmit: _handleAiCommand,
                    hintText: _s(context, 'Demandez à Sona sur ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…',
                        'Ask Sona about ${_Sanitizer.text(widget.projectCode, maxLength: 15)}…'),
                    isLoading: _isSending,
                  ),
                ),
              ),
            ),
    );
  }

  PopupMenuItem<String> _popupItem(String value, IconData icon, String label, Color tint, {bool isDestructive = false}) {
    return PopupMenuItem<String>(
      value: value,
      height: 42,
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 15, color: tint),
          ),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: isDestructive ? ThixPolicy.danger : _K.ink)),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// ONGLET APERÇU
// ════════════════════════════════════════════════════════════════════

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.project});
  final ThixProject project;

  Widget _chip(IconData i, String t, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 12, color: c),
          const SizedBox(width: 4),
          Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c))),
        ]),
      );

  Widget _stat(IconData icon, Color c, String value, String label) => Expanded(
        child: _Card(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 16, color: c),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _K.ink, height: 1.05)),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: _K.inkSoft)),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final city = project.city != null && project.city!.trim().isNotEmpty ? _Sanitizer.text(project.city, maxLength: 30) : null;
    final pct = (project.progress.clamp(0.0, 1.0) * 100).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      children: [
        Row(children: [
          _stat(Icons.insights_rounded, ThixPolicy.primary, '${project.analysesCount}', _s(context, 'Analyses', 'Analyses')),
          const SizedBox(width: 8),
          _stat(Icons.description_rounded, _K.violet, '${project.documentsCount}', _s(context, 'Documents', 'Docs')),
          const SizedBox(width: 8),
          _stat(Icons.donut_large_rounded, _K.green, '$pct%', _s(context, 'Progression', 'Progress')),
        ]),
        const SizedBox(height: 12),
        _Card(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_Sanitizer.text(project.name, maxLength: _kMaxNameLength),
                  style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: -0.3)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _chip(Icons.category_rounded, _Sanitizer.text(project.sector, maxLength: _kMaxSectorLength), ThixPolicy.primary),
                _chip(Icons.public_rounded, _Sanitizer.text(project.country, maxLength: 30), _K.cyan),
                if (city != null) _chip(Icons.location_on_outlined, city, _K.inkSoft),
              ]),
              if (project.summary != null && project.summary!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(_s(context, 'Résumé', 'Summary'), style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                const SizedBox(height: 5),
                Text(_Sanitizer.text(project.summary, maxLength: 2000), style: const TextStyle(color: _K.inkSoft, fontSize: 12.5, height: 1.45)),
              ],
              const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: _K.line, height: 1)),
              Row(children: [
                Text('${_s(context, 'Progression', 'Progress')} $pct%', style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: project.progress.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: _K.line,
                  valueColor: const AlwaysStoppedAnimation(ThixPolicy.primary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// ONGLET ANALYSES
// ════════════════════════════════════════════════════════════════════

class _AnalysesTab extends ConsumerWidget {
  const _AnalysesTab({required this.projectCode});
  final String projectCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(analysesProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: ThixPolicy.primary)),
      error: (e, _) => _ErrorBox(
        title: _s(context, 'Erreur de chargement des analyses', 'Could not load analyses'),
        error: e,
        onRetry: () => ref.read(analysesProvider.notifier).refresh(),
      ),
      data: (analyses) {
        if (analyses.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
            children: [EmptyAnalyses(onStart: () => context.push(ThixIARoutes.analysisPath(projectCode)))],
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          itemCount: analyses.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnalysisProgressWidget(analysis: analyses[index]),
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// ONGLET MÉMOIRE
// ════════════════════════════════════════════════════════════════════

class _MemoryTab extends ConsumerStatefulWidget {
  const _MemoryTab({required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<_MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends ConsumerState<_MemoryTab> {
  bool _isGenerating = false;
  DateTime? _lastTap;

  bool _throttle() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) < _kTapThrottle) return false;
    _lastTap = now;
    return true;
  }

  Future<void> _generateFinalDossier() async {
    if (!_throttle()) return;
    HapticFeedback.mediumImpact();

    final project = ref.read(activeProjectProvider).value;
    final memory = ref.read(projectMemoryProvider).value;
    final analyses = ref.read(analysesProvider).value ?? [];

    if (project == null) {
      _showSnack(_s(context, 'Aucun projet actif', 'No active project'), isError: true);
      return;
    }
    if (memory == null) {
      _showSnack(_s(context, 'Mémoire du projet non chargée', 'Project memory not loaded'), isError: true);
      return;
    }

    final validated = analyses.where((a) => a.isCompleted).toList();
    if (validated.isEmpty && memory.facts.isEmpty) {
      _showSnack(_s(context, 'Lancez d\'abord au moins une analyse', 'Run at least one analysis first'), isError: true);
      return;
    }

    final config = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode);
    if (config == null || !mounted) return;

    setState(() => _isGenerating = true);

    try {
      await ref.read(analysesProvider.notifier).startBusinessPlanAnalysis(
            ideaDescription: [
              _Sanitizer.text(project.name, maxLength: 200),
              if (project.summary != null) _Sanitizer.text(project.summary!, maxLength: 2000),
            ].join('\n'),
          );

      if (!mounted) return;
      _showSnack(_s(context, 'Génération du business plan lancée', 'Business plan generation started'));
    } catch (e) {
      if (mounted) {
        final m = _Sanitizer.errorMessage(e);
        _showSnack(_s(context, 'Erreur business plan : $m', 'Business plan error: $m'), isError: true);
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? ThixPolicy.danger : ThixPolicy.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(projectMemoryProvider);
    final analyses = ref.watch(analysesProvider).value ?? [];
    final completedCount = analyses.where((a) => a.isCompleted).length;

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator(color: ThixPolicy.primary)),
      error: (e, _) => _ErrorBox(
        title: _s(context, 'Erreur de chargement de la mémoire', 'Could not load memory'),
        error: e,
        onRetry: () => ref.read(projectMemoryProvider.notifier).refresh(),
      ),
      data: (memory) {
        final facts = memory?.facts ?? [];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
          children: [
            _Card(
              padding: const EdgeInsets.all(14),
              color: ThixPolicy.primary.withValues(alpha: 0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
                        child: const Icon(Icons.auto_awesome_rounded, color: ThixPolicy.primary, size: 20),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_s(context, 'Dossier final', 'Final dossier'), style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w900, fontSize: 14.5)),
                            const SizedBox(height: 2),
                            Text(
                              '$completedCount ${_s(context, 'analyses', 'analyses')} • ${facts.length} ${_s(context, 'faits', 'facts')}',
                              style: const TextStyle(color: _K.inkSoft, fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: _isGenerating ? null : _generateFinalDossier,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ThixPolicy.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: _isGenerating
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                          : const Icon(Icons.rocket_launch_rounded, size: 18),
                      label: Text(
                        _isGenerating ? _s(context, 'Génération…', 'Generating…') : _s(context, 'Générer le business plan', 'Generate business plan'),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _s(context, 'Un court questionnaire précède la génération pour affiner le résultat.',
                        'A short questionnaire precedes generation to refine the result.'),
                    style: const TextStyle(color: _K.muted, fontSize: 10.5, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (facts.isEmpty)
              const EmptyFacts()
            else ...[
              Text('${_s(context, 'Faits en mémoire', 'Facts in memory')} (${facts.length})',
                  style: const TextStyle(color: _K.ink, fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 10),
              ...facts.map((f) => Padding(padding: const EdgeInsets.only(bottom: 8), child: FactCard(fact: f))),
            ],
          ],
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// ONGLET DOCUMENTS
// ════════════════════════════════════════════════════════════════════

class _DocsTab extends ConsumerWidget {
  const _DocsTab({required this.projectCode});
  final String projectCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docsAsync = ref.watch(documentsProvider);

    return docsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator(color: ThixPolicy.primary)),
      error: (e, _) => _ErrorBox(
        title: _s(context, 'Erreur de chargement des documents', 'Could not load documents'),
        error: e,
        onRetry: () => ref.read(documentsProvider.notifier).refresh(),
      ),
      data: (docs) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [
            Semantics(
              button: true,
              label: _s(context, 'Document Business Plan', 'Business Plan document'),
              child: Material(
                color: ThixPolicy.primary.withValues(alpha: 0.04),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _K.line)),
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => BpDocumentEditorPage(projectCode: projectCode)));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: ThixPolicy.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.menu_book_rounded, color: ThixPolicy.primary, size: 21),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_s(context, 'Document Business Plan', 'Business Plan document'),
                              style: const TextStyle(fontWeight: FontWeight.w800, color: _K.ink, fontSize: 13.5)),
                          const SizedBox(height: 2),
                          Text(_s(context, 'Ouvrir et modifier votre business plan', 'Open and edit your business plan'),
                              style: const TextStyle(color: _K.inkSoft, fontSize: 11.5, fontWeight: FontWeight.w500)),
                        ]),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: ThixPolicy.primary, size: 22),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (docs.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: _K.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _K.line)),
                      child: const Icon(Icons.folder_open_rounded, size: 22, color: _K.muted),
                    ),
                    const SizedBox(height: 10),
                    Text(_s(context, 'Aucun autre document', 'No other documents'), style: const TextStyle(color: _K.muted, fontWeight: FontWeight.w600, fontSize: 12.5)),
                  ]),
                ),
              )
            else
              ...List.generate(docs.length, (index) {
                return _Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(color: _K.bg, borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.description_outlined, color: _K.inkSoft, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Text('${_s(context, 'Document', 'Document')} ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w700, color: _K.ink, fontSize: 13)),
                  ]),
                );
              }),
          ],
        );
      },
    );
  }
}
