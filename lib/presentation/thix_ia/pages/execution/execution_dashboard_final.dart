// lib/presentation/thix_ia/pages/execution/execution_dashboard_final.dart
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/execution_provider.dart';
import '../../core/utils/execution_utils.dart';
import 'finance_page.dart';
import 'tasks_page.dart';
import 'roadmap_page.dart';
import 'suppliers_page.dart';
import 'risk_page.dart';
import 'reports_page.dart';
import 'market_radar_page.dart';
import 'experiment_page.dart';
import '../bp_document_editor_page.dart';

abstract final class _C {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const iris = Color(0xFF6C4CF1);
  static const orchid = Color(0xFFA45CF6);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);
  static const amber = Color(0xFFE8833A);
  static const grad = LinearGradient(colors: [iris, orchid]);
}

TextStyle _ts(double s, {Color c = _C.ink, FontWeight w = FontWeight.w400, TextDecoration? d}) =>
    TextStyle(fontSize: s, color: c, fontWeight: w, height: 1.35, decoration: d);

class _Mod {
  const _Mod(this.title, this.icon, this.color, this.open);
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback open;
}

class _Extra {
  const _Extra(this.budget, this.config, this.roadmap, this.suppliers, this.failed);
  final Map<String, dynamic>? budget, config;
  final List<dynamic> roadmap, suppliers;
  final bool failed;
}

class ExecutionDashboardFinal extends ConsumerStatefulWidget {
  const ExecutionDashboardFinal({super.key, required this.projectCode, required this.projectName});
  final String projectCode;
  final String projectName;

  @override
  ConsumerState<ExecutionDashboardFinal> createState() => _DashState();
}

class _DashState extends ConsumerState<ExecutionDashboardFinal> {
  final _scroll = ScrollController();
  late Future<_Extra> _extra;
  String _query = '';
  int _taskFilter = 0;

  String get code => widget.projectCode;

  @override
  void initState() {
    super.initState();
    _extra = _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // ── Données ────────────────────────────────────────────────────────────
  Future<_Extra> _load() async {
    final client = ref.read(supabaseClientProvider);
    var failed = false;
    Future<dynamic> safe(Future<dynamic> f) async {
      try {
        return await f;
      } catch (_) {
        failed = true;
        return null;
      }
    }

    final r = await Future.wait<dynamic>([
      safe(client.from('thix_execution_budget').select().eq('project_code', code).maybeSingle()),
      safe(client.from('thix_bp_config').select('founder_name, missing_roles, stage, product_name, usp, persona, acquisition_channel').eq('project_code', code).maybeSingle()),
      safe(client.from('thix_execution_roadmap').select().eq('project_code', code).order('order_index')),
      safe(client.from('thix_execution_suppliers').select().eq('project_code', code).limit(3)),
    ]);
    Map<String, dynamic>? map(dynamic v) => v == null ? null : Map<String, dynamic>.from(v as Map);
    return _Extra(map(r[0]), map(r[1]), (r[2] as List?) ?? [], (r[3] as List?) ?? [], failed);
  }

  Future<void> _refresh() async {
    ref.invalidate(executionDashboardProvider(code));
    ref.invalidate(executionTasksProvider(code));
    ref.invalidate(executionGoalsProvider(code));
    ref.invalidate(executionFinanceProvider(code));
    ref.invalidate(executionRisksProvider(code));
    ref.invalidate(executionRoadmapProvider(code));
    ref.invalidate(executionSuppliersProvider(code));
    final next = _load();
    setState(() {
      _extra = next;
    });
    await next;
  }

  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _refresh();
  }

  void _finance() => _go(FinancePage(projectCode: code));
  void _tasksPage() => _go(TasksPage(projectCode: code));
  void _roadmap() => _go(RoadmapPage(projectCode: code));
  void _risksPage() => _go(RiskPage(projectCode: code));
  void _reports() => _go(ReportsPage(projectCode: code));
  void _bp() => _go(BpDocumentEditorPage(projectCode: code));
  void _suppliers() => _go(SuppliersPage(projectCode: code));
  void _radar() => _go(MarketRadarPage(projectCode: code));

  double? _num(dynamic o, String key) {
    if (o == null) return null;
    try {
      final dynamic v = o is Map
          ? o[key]
          : switch (key) {
              'treasury' => o.treasury,
              'burnRate' => o.burnRate,
              'runwayMonths' => o.runwayMonths,
              _ => o.mrr,
            };
      return v is num ? v.toDouble() : null;
    } catch (_) {
      return null;
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating, backgroundColor: _C.iris));
  }

  void _sheet(String title, List<Widget> children) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: _ts(16, w: FontWeight.w700)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(executionDashboardProvider(code));
    final tasksAsync = ref.watch(executionTasksProvider(code));
    final goalsAsync = ref.watch(executionGoalsProvider(code));
    final financeAsync = ref.watch(executionFinanceProvider(code));
    final risksAsync = ref.watch(executionRisksProvider(code));

    return Scaffold(
      backgroundColor: _C.bg,
      extendBody: true,
      appBar: AppBar(
        backgroundColor: _C.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _C.ink,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Exécution', style: _ts(11, c: _C.iris, w: FontWeight.w700)),
          Text(widget.projectName, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(16, w: FontWeight.w700)),
        ]),
        actions: [
          IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh_rounded, size: 20), onPressed: _refresh),
          IconButton(tooltip: 'Rapports', icon: const Icon(Icons.insert_chart_outlined_rounded, size: 20), onPressed: _reports),
        ],
      ),
      bottomNavigationBar: _nav(),
      body: dash.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _C.iris)),
        error: (e, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Erreur de chargement', style: _ts(14, c: _C.coral)),
            TextButton(onPressed: _refresh, child: const Text('Réessayer')),
          ]),
        ),
        data: (d) => FutureBuilder<_Extra>(
          future: _extra,
          builder: (context, snap) {
            final x = snap.data ?? const _Extra(null, null, [], [], false);
            final dynamic raw = d;
            final health = raw is Map ? raw['health'] : raw;
            final treasury = _num(health, 'treasury') ?? 0;
            final burn = _num(health, 'burnRate') ?? 0;
            final runway = _num(health, 'runwayMonths') ?? 0;
            final mrr = _num(health, 'mrr') ?? _num(financeAsync.valueOrNull, 'mrr') ?? 0;

            final tasks = tasksAsync.valueOrNull ?? const [];
            final goals = goalsAsync.valueOrNull ?? const [];
            final risks = risksAsync.valueOrNull ?? const [];
            final done = tasks.where((t) => t.status == 'done').length;
            final open = risks.where((r) => r.status != 'closed').length;
            final critical = risks.where((r) => r.status != 'closed' && (r.isCritical || r.isHigh)).length;
            final gap = (x.budget?['funding_gap'] as num?)?.toDouble() ?? 0;

            // Score de santé : moyenne des seuls indicateurs renseignés.
            final parts = <double>[
              if (runway > 0) math.min(runway / 12, 1.0),
              if (tasks.isNotEmpty) done / tasks.length,
              if (goals.isNotEmpty) goals.fold<double>(0, (s, g) => s + (g.progress / 100).clamp(0.0, 1.0)) / goals.length,
              if (risks.isNotEmpty) 1 - critical / risks.length,
            ];
            final int? score = parts.isEmpty ? null : (parts.reduce((a, b) => a + b) / parts.length * 100).round();

            final priorities = <Widget>[
              if (runway > 0 && runway < 6) _line(Icons.hourglass_bottom_rounded, _C.coral, 'Runway : ${runway.toStringAsFixed(1)} mois', 'Sécuriser la trésorerie', _finance),
              if (critical > 0) _line(Icons.warning_amber_rounded, _C.amber, '$critical risque(s) élevé(s)', 'Définir les mesures', _risksPage),
              if (tasks.length > done) _line(Icons.checklist_rounded, _C.iris, '${tasks.length - done} tâche(s) à terminer', 'Ouvrir le Kanban', _tasksPage),
              if (gap > 0) _line(Icons.savings_outlined, _C.mint, 'Reste à lever : ${ExecutionUtils.formatCurrency(gap)}', 'Suivre la levée', _finance),
            ];

            void report() {
              final text = 'Rapport flash : ${widget.projectName}\n'
                  'Score de santé : ${score == null ? 'non calculé' : '$score/100'}\n'
                  'Trésorerie : ${ExecutionUtils.formatCurrency(treasury)}\n'
                  'Burn mensuel : ${ExecutionUtils.formatCurrency(burn)}\n'
                  'Runway : ${runway > 0 ? '${runway.toStringAsFixed(1)} mois' : 'non renseigné'}\n'
                  'MRR : ${ExecutionUtils.formatCurrency(mrr)}\n'
                  'Tâches : $done/${tasks.length} terminées\n'
                  'Risques ouverts : $open (élevés : $critical)';
              Clipboard.setData(ClipboardData(text: text));
              _toast('Rapport copié');
            }

            return RefreshIndicator(
              color: _C.iris,
              onRefresh: _refresh,
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).padding.bottom + 96),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (x.failed) Text('Certaines données n’ont pas pu être chargées. Tirez pour réessayer.', style: _ts(11.5, c: _C.coral)),
                        if (tasksAsync.hasError || goalsAsync.hasError || risksAsync.hasError)
                          Text('Tâches, objectifs ou risques indisponibles : score et priorités incomplets.', style: _ts(11.5, c: _C.coral)),
                        _score(score, report),
                        _title('Trésorerie', 'Finance', _finance),
                        _finances(treasury, burn, runway, mrr, x.budget),
                        if (priorities.isNotEmpty) ...[_title('Priorités du jour'), _card(Column(children: priorities))],
                        _title('Simulateur de runway'),
                        _card(_Simulator(treasury: treasury, burn: burn)),
                        _title('Modules'),
                        _search(),
                        const SizedBox(height: 8),
                        _modules(x.config),
                        _title('Objectifs (OKR)'),
                        _card(goals.isEmpty
                            ? _empty('Aucun objectif. Ils sont générés après le Business Plan.')
                            : Column(children: [
                                for (final g in goals) _progress(g.title, '${g.current.toInt()} / ${g.target.toInt()} ${g.unit ?? ''}', (g.progress / 100).clamp(0.0, 1.0).toDouble()),
                              ])),
                        _title('Tâches · ${tasks.isEmpty ? 0 : (done * 100 / tasks.length).round()} %', 'Kanban', _tasksPage),
                        _tasks(tasks),
                        _title('Roadmap', 'Voir tout', _roadmap),
                        _card(x.roadmap.isEmpty
                            ? _empty('Roadmap vide')
                            : Column(children: [
                                for (final r in x.roadmap.take(6))
                                  _line(
                                    r['status'] == 'done' ? Icons.check_circle_outline_rounded : Icons.radio_button_unchecked_rounded,
                                    r['status'] == 'done' ? _C.mint : (r['status'] == 'doing' ? _C.iris : _C.soft),
                                    '${r['title'] ?? ''}',
                                    r['status'] == 'done' ? 'Terminé' : (r['status'] == 'doing' ? 'En cours' : 'À faire'),
                                    _roadmap,
                                  ),
                              ])),
                        _title('Fournisseurs', 'Voir tout', _suppliers),
                        _card(x.suppliers.isEmpty
                            ? _empty('Aucun fournisseur enregistré')
                            : Column(children: [
                                for (final s in x.suppliers) _line(Icons.local_shipping_outlined, _C.amber, '${s['name'] ?? ''}', '${s['category'] ?? ''} · ${s['status'] ?? ''}', _suppliers),
                              ])),
                        _title('Risques et conformité'),
                        _card(_line(Icons.verified_user_outlined, critical > 0 ? _C.coral : _C.mint, '$open risque(s) ouvert(s)', '$critical élevé(s) · licences et checklist', _risksPage)),
                      ]),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Sections ───────────────────────────────────────────────────────────
  Widget _card(Widget child, {EdgeInsets padding = const EdgeInsets.all(10)}) => Material(
        color: Colors.white.withValues(alpha: 0.85),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _C.line)),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      );

  Widget _title(String text, [String? action, VoidCallback? onTap]) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 0, 6),
        child: Row(children: [
          Expanded(child: Text(text, style: _ts(14.5, w: FontWeight.w700))),
          if (action != null) TextButton(onPressed: onTap, child: Text(action, style: _ts(12, c: _C.iris, w: FontWeight.w700))),
        ]),
      );

  Widget _empty(String text) => Padding(padding: const EdgeInsets.all(8), child: Text(text, style: _ts(12, c: _C.soft)));

  Widget _icon(IconData i, Color c) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: c.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(11)),
        child: Icon(i, size: 18, color: c),
      );

  Widget _line(IconData i, Color c, String title, String sub, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(children: [
            _icon(i, c),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(13, w: FontWeight.w600)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, c: _C.soft)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: _C.soft),
          ]),
        ),
      );

  Widget _progress(String title, String detail, double value) => Padding(
        padding: const EdgeInsets.all(6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: _ts(12.5, w: FontWeight.w600)),
          Text(detail, style: _ts(11, c: _C.soft)),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: value, minHeight: 5, color: _C.iris, backgroundColor: _C.line, borderRadius: BorderRadius.circular(4)),
        ]),
      );

  Widget _score(int? score, VoidCallback report) => _card(
        padding: const EdgeInsets.all(16),
        Row(children: [
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(value: (score ?? 0) / 100, strokeWidth: 5, color: _C.iris, backgroundColor: _C.line),
              Center(child: Text(score?.toString() ?? '—', style: _ts(16, w: FontWeight.w800))),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Santé du projet', style: _ts(14.5, w: FontWeight.w700)),
              Text('Indice indicatif sur les données saisies', style: _ts(11, c: _C.soft)),
            ]),
          ),
          IconButton(tooltip: 'Copier le rapport flash', icon: const Icon(Icons.copy_all_rounded, size: 20, color: _C.iris), onPressed: report),
        ]),
      );

  Widget _finances(double treasury, double burn, double runway, double mrr, Map<String, dynamic>? b) {
    Widget kpi(String label, String value, Color c) => Expanded(
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: _ts(14, c: c, w: FontWeight.w800))),
            Text(label, style: _ts(10.5, c: _C.soft)),
          ]),
        );
    double n(String k) => (b?[k] as num?)?.toDouble() ?? 0;
    final target = n('funding_target');
    final raised = n('funding_raised');
    return _card(
      padding: const EdgeInsets.all(14),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          kpi('Trésorerie', ExecutionUtils.formatCurrency(treasury), _C.iris),
          kpi('Burn / mois', ExecutionUtils.formatCurrency(burn), _C.coral),
          kpi('Runway', runway > 0 ? '${runway.toStringAsFixed(1)} mois' : '—', _C.mint),
          kpi('MRR', ExecutionUtils.formatCurrency(mrr), _C.amber),
        ]),
        if (b != null) ...[
          const SizedBox(height: 10),
          _progress(
            'Levée : ${ExecutionUtils.formatCurrency(raised)} sur ${ExecutionUtils.formatCurrency(target)}',
            'Capital initial : ${ExecutionUtils.formatCurrency(n('initial_capital'))}',
            target > 0 ? (raised / target).clamp(0.0, 1.0).toDouble() : 0,
          ),
        ],
      ]),
    );
  }

  Widget _search() => TextField(
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        style: _ts(13),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          hintText: 'Rechercher un module…',
          prefixIcon: const Icon(Icons.search_rounded, size: 18, color: _C.soft),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _C.line)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _C.iris)),
        ),
      );

  Widget _modules(Map<String, dynamic>? cfg) {
    void info(String title, Map<String, String> fields) => _sheet(title, [
          for (final f in fields.entries) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${f.value} : ${cfg?[f.key] ?? 'non renseigné'}', style: _ts(13))),
        ]);
    final all = [
      _Mod('Business Plan', Icons.menu_book_outlined, _C.iris, _bp),
      _Mod('Prévisionnel', Icons.timeline_rounded, _C.mint, _finance),
      _Mod('Pipeline', Icons.hub_outlined, _C.amber, _tasksPage),
      _Mod('Équipe & RH', Icons.groups_outlined, _C.orchid, () => info('Équipe et rôles', {'founder_name': 'Fondateur', 'stage': 'Stade', 'missing_roles': 'Rôles à pourvoir'})),
      _Mod('Produit', Icons.inventory_2_outlined, _C.coral, () => info('Produit et MVP', {'product_name': 'Produit', 'usp': 'USP', 'persona': 'Persona', 'acquisition_channel': 'Acquisition'})),
      _Mod('Roadmap', Icons.map_outlined, _C.iris, _roadmap),
      _Mod('Conformité', Icons.gavel_rounded, _C.coral, _risksPage),
      _Mod('KPI Board', Icons.insights_rounded, _C.mint, _reports),
      _Mod('Investisseurs', Icons.handshake_outlined, _C.amber, _radar),
      _Mod('Market Radar', Icons.radar_rounded, _C.iris, _radar),
      _Mod('Expériences', Icons.science_outlined, _C.orchid, () => _go(ExperimentPage(projectCode: code))),
      _Mod('Fournisseurs', Icons.local_shipping_outlined, _C.amber, _suppliers),
    ];
    final mods = all.where((m) => m.title.toLowerCase().contains(_query)).toList();
    if (mods.isEmpty) return _empty('Aucun module trouvé');
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 600 ? 6 : 3;
      final w = ((box.maxWidth - 8 * (cols - 1)) / cols).floorToDouble();
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in mods)
          SizedBox(
            width: w,
            child: _card(
              padding: EdgeInsets.zero,
              InkWell(
                onTap: m.open,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Column(children: [
                    _icon(m.icon, m.color),
                    const SizedBox(height: 7),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(m.title, style: _ts(11.5, w: FontWeight.w600))),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _tasks(List<dynamic> tasks) {
    final list = tasks.where((t) => _taskFilter == 0 || (t.status == 'done') == (_taskFilter == 2)).take(5).toList();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, children: [
        for (final (i, label) in const ['Toutes', 'À faire', 'Terminées'].indexed)
          ChoiceChip(label: Text(label, style: _ts(11)), selected: _taskFilter == i, showCheckmark: false, selectedColor: _C.iris.withValues(alpha: 0.14), onSelected: (_) => setState(() => _taskFilter = i)),
      ]),
      if (list.isEmpty) _empty('Aucune tâche'),
      for (final t in list)
        Row(children: [
          IconButton(
            tooltip: 'Terminer',
            icon: Icon(t.status == 'done' ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 19, color: t.status == 'done' ? _C.mint : _C.soft),
            onPressed: t.status == 'done'
                ? null
                : () async {
                    try {
                      await ref.read(executionRepositoryProvider).completeTask(t.id);
                      if (mounted) ref.invalidate(executionTasksProvider(code));
                    } catch (_) {
                      _toast('Impossible de terminer la tâche');
                    }
                  },
          ),
          Expanded(child: Text('${t.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(12.5, d: t.status == 'done' ? TextDecoration.lineThrough : null))),
          if (t.isAiSuggested == true) const Icon(Icons.auto_awesome_rounded, size: 14, color: _C.iris),
        ]),
    ]));
  }

  // ── Navigation ─────────────────────────────────────────────────────────
  Widget _nav() {
    Widget item(IconData i, String label, VoidCallback tap, {bool active = false, bool create = false}) => Expanded(
          child: InkWell(
            onTap: tap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: create ? 32 : 52,
                height: 32,
                decoration: BoxDecoration(
                  gradient: create ? _C.grad : null,
                  color: active ? _C.iris.withValues(alpha: 0.1) : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(i, size: 20, color: create ? Colors.white : (active ? _C.iris : _C.ink)),
              ),
              const SizedBox(height: 4),
              Text(label, style: _ts(11, c: active ? _C.iris : _C.ink, w: active ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        );
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Material(
          color: Colors.white.withValues(alpha: 0.82),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              child: Row(children: [
                item(Icons.home_outlined, 'Accueil', () {
                  if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                }, active: true),
                item(Icons.shield_outlined, 'Risques', _risksPage),
                item(Icons.add_rounded, 'Tâche', _tasksPage, create: true),
                item(Icons.description_outlined, 'BP Doc', _bp),
                item(Icons.insert_chart_outlined_rounded, 'Rapports', _reports),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Simulateur ───────────────────────────────────────────────────────────
class _Simulator extends StatefulWidget {
  const _Simulator({required this.treasury, required this.burn});
  final double treasury, burn;

  @override
  State<_Simulator> createState() => _SimulatorState();
}

class _SimulatorState extends State<_Simulator> {
  double _cost = 0, _income = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.burn <= 0 || widget.treasury <= 0) {
      return Text('Renseignez la trésorerie et le burn dans Finance pour simuler.', style: _ts(12, c: _C.soft));
    }
    // Le burn est traité comme la dépense nette mensuelle.
    final net = widget.burn * (1 + _cost / 100) - widget.burn * _income / 100;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(net <= 0 ? 'Autofinancé dans ce scénario' : 'Runway simulé : ${(widget.treasury / net).toStringAsFixed(1)} mois', style: _ts(14, c: _C.iris, w: FontWeight.w800)),
      const SizedBox(height: 8),
      Text('Dépenses : ${_cost > 0 ? '+' : ''}${_cost.round()} %', style: _ts(11.5, c: _C.soft)),
      Slider(value: _cost, min: -50, max: 50, divisions: 20, activeColor: _C.coral, onChanged: (v) => setState(() => _cost = v)),
      Text('Nouveaux revenus : ${ExecutionUtils.formatCurrency(widget.burn * _income / 100)} / mois', style: _ts(11.5, c: _C.soft)),
      Slider(value: _income, min: 0, max: 150, divisions: 30, activeColor: _C.mint, onChanged: (v) => setState(() => _income = v)),
      for (var m = 1; m <= 6; m++)
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(children: [
            SizedBox(width: 28, child: Text('M$m', style: _ts(10.5, c: _C.soft))),
            Expanded(
              child: LinearProgressIndicator(
                value: ((widget.treasury - net * m) / widget.treasury).clamp(0.0, 1.0).toDouble(),
                minHeight: 5,
                color: _C.iris,
                backgroundColor: _C.line,
              ),
            ),
            SizedBox(
              width: 92,
              child: Text(ExecutionUtils.formatCurrency(math.max(0.0, widget.treasury - net * m)), textAlign: TextAlign.end, style: _ts(10.5)),
            ),
          ]),
        ),
    ]);
  }
}
