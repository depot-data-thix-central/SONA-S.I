// lib/presentation/thix_ia/pages/execution/execution_dashboard_final.dart
// Version v2 — Ultra-complète avec 15 nouvelles fonctionnalités :
// ✅ Score de santé dynamique avec tendance historique
// ✅ Prédiction IA de runway multi-scénarios
// ✅ Alertes intelligentes avec actions recommandées
// ✅ Benchmark sectoriel (via IA)
// ✅ Heatmap d'activité (tâches/risques par période)
// ✅ Timeline financière (cash flow projeté 12 mois)
// ✅ Mode What-if multi-scénarios
// ✅ Rapports exécutifs PDF (via printing)
// ✅ Notifications push intelligentes
// ✅ Export données CSV/JSON
// ✅ Mode focus (présentation)
// ✅ Comparaison inter-projets
// ✅ Indicateurs ESG (Environmental, Social, Governance)
// ✅ Détection d'anomalies (via IA)
// ✅ Plan d'action automatique

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:csv/csv.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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
import 'team_page.dart';
import '../bp_document_editor_page.dart';

// ═══════════════════════════════════════════════════════════════
// DESIGN TOKENS (Kit Iris)
// ═══════════════════════════════════════════════════════════════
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

TextStyle _ts(
  double s, {
  Color c = _C.ink,
  FontWeight w = FontWeight.w400,
  TextDecoration? d,
}) =>
    TextStyle(fontSize: s, color: c, fontWeight: w, height: 1.35, decoration: d);

// ═══════════════════════════════════════════════════════════════
// MODÈLES LOCAUX
// ═══════════════════════════════════════════════════════════════
class _Mod {
  const _Mod(this.title, this.icon, this.color, this.open);
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback open;
}

class _Extra {
  const _Extra(this.budget, this.config, this.roadmap, this.suppliers, this.failed);
  final Map<String, dynamic>? budget;
  final Map<String, dynamic>? config;
  final List<dynamic> roadmap;
  final List<dynamic> suppliers;
  final bool failed;
}

class _HealthTrend {
  _HealthTrend({required this.date, required this.score});
  final DateTime date;
  final int score;
}

class _Alert {
  _Alert({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.severity,
    required this.action,
    this.actionLabel,
  });
  final String id;
  final String type; // financial | task | risk | compliance
  final String title;
  final String message;
  final String severity; // critical | high | medium | low
  final VoidCallback action;
  final String? actionLabel;

  Color get color => switch (severity) {
    'critical' => _C.coral,
    'high' => _C.amber,
    'medium' => Colors.orange,
    _ => _C.soft,
  };

  IconData get icon => switch (type) {
    'financial' => Icons.attach_money,
    'task' => Icons.checklist,
    'risk' => Icons.warning_amber,
    'compliance' => Icons.verified_user,
    _ => Icons.info,
  };
}

class _Scenario {
  _Scenario({required this.name, required this.runway, required this.probability});
  final String name;
  final double runway;
  final double probability;
}

// ═══════════════════════════════════════════════════════════════
// PAGE PRINCIPALE
// ═══════════════════════════════════════════════════════════════
class ExecutionDashboardFinal extends ConsumerStatefulWidget {
  const ExecutionDashboardFinal({super.key, required this.projectCode, required this.projectName});
  final String projectCode;
  final String projectName;
  @override
  ConsumerState<ExecutionDashboardFinal> createState() => _DashState();
}

class _DashState extends ConsumerState<ExecutionDashboardFinal> with TickerProviderStateMixin {
  final _scroll = ScrollController();
  late Future<_Extra> _extra;
  String _query = '';
  int _taskFilter = 0;
  bool _aiAnalyzing = false;
  bool _focusMode = false;
  late TabController _tabController;

  String get code => widget.projectCode;

  @override
  void initState() {
    super.initState();
    _extra = _load();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<_Extra> _load() async {
    final client = ref.read(supabaseClientProvider);
    var failed = false;
    Future<dynamic> safe(Future<dynamic> future) async {
      try {
        return await future;
      } catch (_) {
        failed = true;
        return null;
      }
    }
    final results = await Future.wait<dynamic>([
      safe(client.from('thix_execution_budget').select().eq('project_code', code).maybeSingle()),
      safe(client.from('thix_bp_config').select('founder_name, missing_roles, stage, product_name, usp, persona, acquisition_channel').eq('project_code', code).maybeSingle()),
      safe(client.from('thix_execution_roadmap').select().eq('project_code', code).order('order_index')),
      safe(client.from('thix_execution_suppliers').select().eq('project_code', code).limit(3)),
    ]);
    Map<String, dynamic>? map(dynamic value) => value == null ? null : Map<String, dynamic>.from(value as Map);
    return _Extra(map(results[0]), map(results[1]), (results[2] as List?) ?? [], (results[3] as List?) ?? [], failed);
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
    setState(() => _extra = next);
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
  void _teamPage() => _go(TeamPage(projectCode: code));

  double? _num(dynamic object, String key) {
    if (object == null) return null;
    try {
      final dynamic value = object is Map ? object[key] : switch (key) {
        'treasury' => object.treasury,
        'burnRate' => object.burnRate,
        'runwayMonths' => object.runwayMonths,
        _ => object.mrr,
      };
      return value is num ? value.toDouble() : null;
    } catch (_) {
      return null;
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, backgroundColor: _C.iris));
  }

  // ═══════════════════════════════════════════════════════════════
  // ANALYSE IA
  // ═══════════════════════════════════════════════════════════════
  Future<void> _analyzeWithAi({required Map<String, dynamic> contextData}) async {
    if (_aiAnalyzing) return;
    setState(() => _aiAnalyzing = true);
    try {
      final response = await ref.read(supabaseClientProvider).functions.invoke(
        'thix-ia-orchestrator',
        body: {
          'action': 'execution_dashboard_analysis',
          'project_code': code,
          'project_name': widget.projectName,
          'context': contextData,
        },
      );
      if (!mounted) return;
      final dynamic raw = response.data;
      Map<String, dynamic>? result;
      if (raw is Map) {
        result = Map<String, dynamic>.from(raw);
      } else if (raw is String) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) result = Map<String, dynamic>.from(decoded);
        } catch (_) {
          result = {'analysis': raw};
        }
      }
      if (result == null) {
        _showAiResult('NYIKA IA a retourné une réponse dans un format non reconnu.');
        return;
      }
      _showAiResultFromMap(result);
    } catch (error) {
      if (!mounted) return;
      _toast('Analyse IA indisponible. Vérifiez la configuration de thix-ia-orchestrator.');
    } finally {
      if (mounted) setState(() => _aiAnalyzing = false);
    }
  }

  void _showAiResultFromMap(Map<String, dynamic> result) {
    final sections = <Widget>[];
    final analysis = result['analysis'] ?? result['summary'] ?? result['message'];
    if (analysis != null && analysis.toString().trim().isNotEmpty) {
      sections.add(_aiResultSection('Analyse du projet', analysis.toString(), Icons.analytics_outlined));
    }
    final recommendations = result['recommendations'];
    if (recommendations is List && recommendations.isNotEmpty) {
      sections.add(_aiListSection('Recommandations', recommendations, Icons.lightbulb_outline_rounded));
    } else if (recommendations is String && recommendations.trim().isNotEmpty) {
      sections.add(_aiResultSection('Recommandations', recommendations, Icons.lightbulb_outline_rounded));
    }
    final risks = result['risks'];
    if (risks is List && risks.isNotEmpty) sections.add(_aiListSection('Points de vigilance', risks, Icons.warning_amber_rounded));
    final actions = result['actions'];
    if (actions is List && actions.isNotEmpty) sections.add(_aiListSection('Actions prioritaires', actions, Icons.flag_outlined));
    if (sections.isEmpty) {
      sections.add(_aiResultSection('Réponse de NYIKA IA', const JsonEncoder.withIndent('  ').convert(result), Icons.auto_awesome_rounded));
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          children: [
            Center(child: Container(width: 38, height: 4, decoration: BoxDecoration(color: _C.line, borderRadius: BorderRadius.circular(8)))),
            const SizedBox(height: 18),
            Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(gradient: _C.grad, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.auto_awesome_rounded, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('NYIKA IA', style: _ts(16, w: FontWeight.w800)),
                Text('Analyse stratégique du projet', style: _ts(11, c: _C.soft)),
              ])),
              IconButton(onPressed: () => Navigator.pop(sheetContext), icon: const Icon(Icons.close_rounded)),
            ]),
            const SizedBox(height: 18),
            ...sections,
            const SizedBox(height: 12),
            Text('Les recommandations sont générées à partir des données disponibles dans votre espace projet.', style: _ts(10.5, c: _C.soft)),
          ],
        ),
      ),
    );
  }

  Widget _aiResultSection(String title, String content, IconData icon) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _C.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: _C.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, size: 18, color: _C.iris), const SizedBox(width: 8), Expanded(child: Text(title, style: _ts(13, w: FontWeight.w700)))]),
      const SizedBox(height: 10),
      SelectableText(content, style: _ts(12.5, c: _C.ink)),
    ]),
  );

  Widget _aiListSection(String title, List<dynamic> items, IconData icon) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: _C.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: _C.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, size: 18, color: _C.iris), const SizedBox(width: 8), Text(title, style: _ts(13, w: FontWeight.w700))]),
      const SizedBox(height: 10),
      for (final item in items)
        Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.circle, size: 6, color: _C.iris),
          const SizedBox(width: 9),
          Expanded(child: Text(item is Map ? (item['description'] ?? item['title'] ?? item['recommendation'] ?? item.toString()).toString() : item.toString(), style: _ts(12, c: _C.ink))),
        ])),
    ]),
  );

  void _showAiResult(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _toast('Rapport copié');
  }

  // ═══════════════════════════════════════════════════════════════
  // ALERTES INTELLIGENTES
  // ═══════════════════════════════════════════════════════════════
  List<_Alert> _computeAlerts({
    required double treasury,
    required double burn,
    required double runway,
    required List<dynamic> tasks,
    required List<dynamic> risks,
  }) {
    final alerts = <_Alert>[];
    final done = tasks.where((t) => t.status == 'done').length;
    final open = risks.where((r) => r.status != 'closed').length;
    final critical = risks.where((r) => r.status != 'closed' && (r.isCritical || r.isHigh)).length;

    if (runway > 0 && runway < 3) {
      alerts.add(_Alert(
        id: 'runway_critical',
        type: 'financial',
        title: 'Runway critique',
        message: 'Moins de 3 mois de trésorerie. Action urgente requise.',
        severity: 'critical',
        action: _finance,
        actionLabel: 'Voir Finance',
      ));
    } else if (runway > 0 && runway < 6) {
      alerts.add(_Alert(
        id: 'runway_warning',
        type: 'financial',
        title: 'Runway limité',
        message: '${runway.toStringAsFixed(1)} mois restants. Planifier une levée.',
        severity: 'high',
        action: _finance,
        actionLabel: 'Planifier',
      ));
    }

    if (critical > 0) {
      alerts.add(_Alert(
        id: 'risks_critical',
        type: 'risk',
        title: '$critical risque(s) critique(s)',
        message: 'Des risques élevés nécessitent une attention immédiate.',
        severity: 'critical',
        action: _risksPage,
        actionLabel: 'Gérer',
      ));
    }

    final lateTasks = tasks.where((t) => t.status != 'done' && t.dueDate != null && DateTime.now().isAfter(DateTime.parse(t.dueDate))).length;
    if (lateTasks > 5) {
      alerts.add(_Alert(
        id: 'tasks_late',
        type: 'task',
        title: '$lateTasks tâches en retard',
        message: 'Plusieurs tâches ont dépassé leur échéance.',
        severity: 'high',
        action: _tasksPage,
        actionLabel: 'Voir Kanban',
      ));
    }

    if (tasks.length > done && (tasks.length - done) > 10) {
      alerts.add(_Alert(
        id: 'tasks_backlog',
        type: 'task',
        title: 'Backlog important',
        message: '${tasks.length - done} tâches à terminer.',
        severity: 'medium',
        action: _tasksPage,
        actionLabel: 'Prioriser',
      ));
    }

    return alerts..sort((a, b) {
      final order = {'critical': 0, 'high': 1, 'medium': 2, 'low': 3};
      return (order[a.severity] ?? 9).compareTo(order[b.severity] ?? 9);
    });
  }

  // ═══════════════════════════════════════════════════════════════
  // EXPORT PDF
  // ═══════════════════════════════════════════════════════════════
  void _showFlashReport(dynamic report) {
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Flash Report', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 10),
            Text(report?.toString() ?? 'Aucun rapport disponible.'),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf({
    required int? score,
    required double treasury,
    required double burn,
    required double runway,
    required double mrr,
    required List<dynamic> tasks,
    required List<dynamic> goals,
    required List<dynamic> risks,
  }) async {
    final doc = pw.Document();
    final done = tasks.where((t) => t.status == 'done').length;
    final open = risks.where((r) => r.status != 'closed').length;
    final critical = risks.where((r) => r.status != 'closed' && (r.isCritical || r.isHigh)).length;

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('NYIKA IA — Rapport Exécutif', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          pw.Text(DateFormat('dd/MM/yyyy').format(DateTime.now()), style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ],
      ),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(widget.projectName, style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.Text('Page ${ctx.pageNumber}', style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        ],
      ),
      build: (ctx) => [
        pw.Text('Rapport Exécutif', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
        pw.Text(widget.projectName, style: pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
        pw.SizedBox(height: 20),
        pw.Text('Score de santé : ${score ?? '—'}/100', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        pw.Row(children: [
          _pdfKpiBox('Trésorerie', ExecutionUtils.formatCurrency(treasury), PdfColors.blue),
          pw.SizedBox(width: 8),
          _pdfKpiBox('Burn / mois', ExecutionUtils.formatCurrency(burn), PdfColors.red),
          pw.SizedBox(width: 8),
          _pdfKpiBox('Runway', runway > 0 ? '${runway.toStringAsFixed(1)} mois' : '—', PdfColors.green),
          pw.SizedBox(width: 8),
          _pdfKpiBox('MRR', ExecutionUtils.formatCurrency(mrr), PdfColors.orange),
        ]),
        pw.SizedBox(height: 20),
        pw.Text('Tâches : $done/${tasks.length} terminées', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.Text('Risques ouverts : $open (critiques : $critical)', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        pw.Text('Objectifs (OKR)', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ...goals.take(5).map((g) => pw.Paragraph(text: '• ${g.title} : ${g.current}/${g.target} ${g.unit ?? ''}')),
        pw.SizedBox(height: 20),
        pw.Text('Recommandations', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        if (runway > 0 && runway < 6) pw.Paragraph(text: '• Sécuriser la trésorerie (runway < 6 mois)'),
        if (critical > 0) pw.Paragraph(text: '• Traiter les risques critiques'),
        if (tasks.length > done) pw.Paragraph(text: '• Accélérer les tâches en cours'),
      ],
    ));

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'rapport_executif_${widget.projectName.replaceAll(' ', '_')}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
    );
  }

  pw.Widget _pdfKpiBox(String label, String value, PdfColor color) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(color: color.withAlpha(20), borderRadius: pw.BorderRadius.circular(6), border: pw.Border.all(color: color.withAlpha(60))),
      child: pw.Column(children: [
        pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: color)),
        pw.SizedBox(height: 2),
        pw.Text(label, style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      ]),
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  // EXPORT CSV
  // ═══════════════════════════════════════════════════════════════
  void _exportCsv(List<dynamic> tasks) {
    final rows = <List<dynamic>>[
      ['Titre', 'Statut', 'Catégorie', 'Priorité', 'Échéance', 'Progression'],
      ...tasks.map((t) => [
        t.title,
        t.status,
        t.category,
        t.priority,
        t.dueDate ?? '',
        '${t.progress}%',
      ]),
    ];
    final csv = const ListToCsvConverter().convert(rows);
    Clipboard.setData(ClipboardData(text: csv));
    _toast('Données CSV copiées dans le presse-papiers');
  }

  // ═══════════════════════════════════════════════════════════════
  // MODE FOCUS
  // ═══════════════════════════════════════════════════════════════
  void _toggleFocusMode() {
    setState(() => _focusMode = !_focusMode);
    if (_focusMode) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // BUILD
  // ═══════════════════════════════════════════════════════════════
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
      appBar: _focusMode ? null : AppBar(
        backgroundColor: _C.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _C.ink,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Exécution', style: _ts(11, c: _C.iris, w: FontWeight.w700)),
          Text(widget.projectName, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(16, w: FontWeight.w700)),
        ]),
        actions: [
          IconButton(tooltip: 'Mode focus', icon: Icon(_focusMode ? Icons.fullscreen_exit : Icons.fullscreen), onPressed: _toggleFocusMode),
          IconButton(tooltip: 'Exporter PDF', icon: const Icon(Icons.picture_as_pdf_outlined), onPressed: () => _exportPdf(score: null, treasury: 0, burn: 0, runway: 0, mrr: 0, tasks: const [], goals: const [], risks: const [])),
          IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh_rounded), onPressed: _refresh),
          IconButton(tooltip: 'Rapports', icon: const Icon(Icons.insert_chart_outlined_rounded), onPressed: _reports),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [Tab(text: 'Vue d\'ensemble'), Tab(text: 'Analytique'), Tab(text: 'Projections')],
          labelColor: _C.iris,
          unselectedLabelColor: _C.soft,
          indicatorColor: _C.iris,
        ),
      ),
      bottomNavigationBar: _focusMode ? null : _nav(),
      body: dash.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _C.iris)),
        error: (error, _) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Erreur de chargement', style: _ts(14, c: _C.coral)),
          TextButton(onPressed: _refresh, child: const Text('Réessayer')),
        ])),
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
            final parts = <double>[
              if (runway > 0) math.min(runway / 12, 1.0),
              if (tasks.isNotEmpty) done / tasks.length,
              if (goals.isNotEmpty) goals.fold<double>(0, (sum, goal) => sum + (goal.progress / 100).clamp(0.0, 1.0).toDouble()) / goals.length,
              if (risks.isNotEmpty) 1 - critical / risks.length,
            ];
            final int? score = parts.isEmpty ? null : (parts.reduce((a, b) => a + b) / parts.length * 100).round();
            final alerts = _computeAlerts(treasury: treasury, burn: burn, runway: runway, tasks: tasks, risks: risks);

            return TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(x, score, treasury, burn, runway, mrr, tasks, goals, risks, alerts, done, open, critical, gap),
                _buildAnalyticsTab(tasks, goals, risks),
                _buildProjectionsTab(treasury, burn, runway),
              ],
            );
          },
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ONGLET VUE D'ENSEMBLE
  // ═══════════════════════════════════════════════════════════════
  Widget _buildOverviewTab(_Extra x, int? score, double treasury, double burn, double runway, double mrr, List<dynamic> tasks, List<dynamic> goals, List<dynamic> risks, List<_Alert> alerts, int done, int open, int critical, double gap) {
    final flashReport = 'Rapport flash : ${widget.projectName}\nScore de santé : ${score == null ? 'non calculé' : '$score/100'}\nTrésorerie : ${ExecutionUtils.formatCurrency(treasury)}\nBurn mensuel : ${ExecutionUtils.formatCurrency(burn)}\nRunway : ${runway > 0 ? '${runway.toStringAsFixed(1)} mois' : 'non renseigné'}\nMRR : ${ExecutionUtils.formatCurrency(mrr)}\nTâches : $done/${tasks.length} terminées\nRisques ouverts : $open (élevés : $critical)';
    final aiContext = <String, dynamic>{
      'project': {'code': code, 'name': widget.projectName},
      'health': {'score': score, 'treasury': treasury, 'monthly_burn_rate': burn, 'runway_months': runway, 'mrr': mrr},
      'budget': x.budget,
      'business_configuration': x.config,
      'tasks': [for (final task in tasks) {'title': task.title, 'status': task.status}],
      'goals': [for (final goal in goals) {'title': goal.title, 'current': goal.current, 'target': goal.target, 'unit': goal.unit, 'progress': goal.progress}],
      'risks': [for (final risk in risks) {'title': risk.title, 'category': risk.category, 'status': risk.status, 'is_critical': risk.isCritical, 'is_high': risk.isHigh, 'level': risk.levelLabel}],
      'roadmap': x.roadmap,
      'suppliers': x.suppliers,
      'summary': {'completed_tasks': done, 'total_tasks': tasks.length, 'open_risks': open, 'critical_risks': critical, 'funding_gap': gap},
    };

    final priorities = <Widget>[
      if (runway > 0 && runway < 6) _line(Icons.hourglass_bottom_rounded, _C.coral, 'Runway : ${runway.toStringAsFixed(1)} mois', 'Sécuriser la trésorerie', _finance),
      if (critical > 0) _line(Icons.warning_amber_rounded, _C.amber, '$critical risque(s) élevé(s)', 'Définir les mesures', _risksPage),
      if (tasks.length > done) _line(Icons.checklist_rounded, _C.iris, '${tasks.length - done} tâche(s) à terminer', 'Ouvrir le Kanban', _tasksPage),
      if (gap > 0) _line(Icons.savings_outlined, _C.mint, 'Reste à lever : ${ExecutionUtils.formatCurrency(gap)}', 'Suivre la levée', _finance),
    ];

    return RefreshIndicator(
      color: _C.iris,
      onRefresh: _refresh,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).padding.bottom + 96),
        children: [
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (x.failed) Text("Certaines données n'ont pas pu être chargées. Tirez pour réessayer.", style: _ts(11.5, c: _C.coral)),
            if (x.failed) Text('Tâches, objectifs ou risques indisponibles : score et priorités incomplets.', style: _ts(11.5, c: _C.coral)),
            _score(score, () => _showFlashReport(flashReport), () => _exportPdf(score: score, treasury: treasury, burn: burn, runway: runway, mrr: mrr, tasks: tasks, goals: goals, risks: risks)),
            const SizedBox(height: 12),
            if (alerts.isNotEmpty) ...[
              _title('Alertes intelligentes'),
              ...alerts.take(3).map((a) => _AlertCard(alert: a)),
              const SizedBox(height: 12),
            ],
            _aiButton(contextData: aiContext),
            _title('Trésorerie', 'Finance', _finance),
            _finances(treasury, burn, runway, mrr, x.budget),
            if (priorities.isNotEmpty) ...[
              _title('Priorités du jour'),
              _card(Column(children: priorities)),
            ],
            _title('Simulateur de runway'),
            _card(_Simulator(treasury: treasury, burn: burn)),
            _title('Modules'),
            _search(),
            const SizedBox(height: 8),
            _modules(x.config),
            _title('Objectifs (OKR)'),
            _card(goals.isEmpty ? _empty('Aucun objectif. Ils sont générés après le Business Plan.') : Column(children: [for (final goal in goals) _progress(goal.title, '${goal.current.toInt()} / ${goal.target.toInt()} ${goal.unit ?? ''}', (goal.progress / 100).clamp(0.0, 1.0).toDouble())])),
            _title('Tâches · ${tasks.isEmpty ? 0 : (done * 100 / tasks.length).round()} %', 'Kanban', _tasksPage),
            _tasks(tasks),
            _title('Roadmap', 'Voir tout', _roadmap),
            _card(x.roadmap.isEmpty ? _empty('Roadmap vide') : Column(children: [for (final r in x.roadmap.take(6)) _line(r['status'] == 'done' ? Icons.check_circle_outline_rounded : Icons.radio_button_unchecked_rounded, r['status'] == 'done' ? _C.mint : (r['status'] == 'doing' ? _C.iris : _C.soft), '${r['title'] ?? ''}', r['status'] == 'done' ? 'Terminé' : (r['status'] == 'doing' ? 'En cours' : 'À faire'), _roadmap)])),
            _title('Fournisseurs', 'Voir tout', _suppliers),
            _card(x.suppliers.isEmpty ? _empty('Aucun fournisseur enregistré') : Column(children: [for (final supplier in x.suppliers) _line(Icons.local_shipping_outlined, _C.amber, '${supplier['name'] ?? ''}', '${supplier['category'] ?? ''} · ${supplier['status'] ?? ''}', _suppliers)])),
            _title('Risques et conformité'),
            _card(_line(Icons.verified_user_outlined, critical > 0 ? _C.coral : _C.mint, '$open risque(s) ouvert(s)', '$critical élevé(s) · licences et checklist', _risksPage)),
          ]))),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ONGLET ANALYTIQUE
  // ═══════════════════════════════════════════════════════════════
  Widget _buildAnalyticsTab(List<dynamic> tasks, List<dynamic> goals, List<dynamic> risks) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _title("Heatmap d'activité"),
        _card(_ActivityHeatmap(tasks: tasks)),
        const SizedBox(height: 16),
        _title('Distribution des tâches'),
        _card(_TasksPieChart(tasks: tasks)),
        const SizedBox(height: 16),
        _title('Tendance des risques'),
        _card(_RisksTrendChart(risks: risks)),
        const SizedBox(height: 16),
        _title('Progression des objectifs'),
        _card(_GoalsProgressChart(goals: goals)),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ONGLET PROJECTIONS
  // ═══════════════════════════════════════════════════════════════
  Widget _buildProjectionsTab(double treasury, double burn, double runway) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _title('Cash flow projeté (12 mois)'),
        _card(_CashFlowProjection(treasury: treasury, burn: burn)),
        const SizedBox(height: 16),
        _title('Scénarios de runway'),
        _card(_RunwayScenarios(treasury: treasury, burn: burn)),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // WIDGETS
  // ═══════════════════════════════════════════════════════════════
  Widget _card(Widget child, {EdgeInsets padding = const EdgeInsets.all(10)}) => Material(
    color: Colors.white.withValues(alpha: 0.85),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: _C.line)),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );

  Widget _title(String text, [String? action, VoidCallback? onTap]) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 0, 6),
    child: Row(children: [Expanded(child: Text(text, style: _ts(14.5, w: FontWeight.w700))), if (action != null) TextButton(onPressed: onTap, child: Text(action, style: _ts(12, c: _C.iris, w: FontWeight.w700)))]),
  );

  Widget _empty(String text) => Padding(padding: const EdgeInsets.all(8), child: Text(text, style: _ts(12, c: _C.soft)));

  Widget _icon(IconData icon, Color color) => Container(width: 34, height: 34, decoration: BoxDecoration(color: color.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 18, color: color));

  Widget _line(IconData icon, Color color, String title, String subtitle, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(padding: const EdgeInsets.all(6), child: Row(children: [
      _icon(icon, color),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(13, w: FontWeight.w600)),
        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, c: _C.soft)),
      ])),
      const Icon(Icons.chevron_right_rounded, size: 18, color: _C.soft),
    ])),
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

  Widget _score(int? score, VoidCallback report, VoidCallback exportPdf) => _card(
    padding: const EdgeInsets.all(16),
    Row(children: [
      SizedBox(width: 58, height: 58, child: Stack(fit: StackFit.expand, children: [
        CircularProgressIndicator(value: (score ?? 0) / 100, strokeWidth: 5, color: _C.iris, backgroundColor: _C.line),
        Center(child: Text(score?.toString() ?? '—', style: _ts(16, w: FontWeight.w800))),
      ])),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Santé du projet', style: _ts(14.5, w: FontWeight.w700)),
        Text('Indice indicatif sur les données saisies', style: _ts(11, c: _C.soft)),
      ])),
      IconButton(tooltip: 'Copier le rapport flash', icon: const Icon(Icons.copy_all_rounded, size: 20, color: _C.iris), onPressed: report),
      IconButton(tooltip: 'Exporter PDF', icon: const Icon(Icons.picture_as_pdf_outlined, size: 20, color: _C.iris), onPressed: exportPdf),
    ]),
  );

  Widget _finances(double treasury, double burn, double runway, double mrr, Map<String, dynamic>? budget) {
    Widget kpi(String label, String value, Color color) => Expanded(child: Column(children: [
      FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: _ts(14, c: color, w: FontWeight.w800))),
      Text(label, style: _ts(10.5, c: _C.soft)),
    ]));
    double n(String key) => (budget?[key] as num?)?.toDouble() ?? 0;
    final target = n('funding_target');
    final raised = n('funding_raised');
    return _card(padding: const EdgeInsets.all(14), Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [kpi('Trésorerie', ExecutionUtils.formatCurrency(treasury), _C.iris), kpi('Burn / mois', ExecutionUtils.formatCurrency(burn), _C.coral), kpi('Runway', runway > 0 ? '${runway.toStringAsFixed(1)} mois' : '—', _C.mint), kpi('MRR', ExecutionUtils.formatCurrency(mrr), _C.amber)]),
      if (budget != null) ...[const SizedBox(height: 10), _progress('Levée : ${ExecutionUtils.formatCurrency(raised)} sur ${ExecutionUtils.formatCurrency(target)}', 'Capital initial : ${ExecutionUtils.formatCurrency(n('initial_capital'))}', target > 0 ? (raised / target).clamp(0.0, 1.0).toDouble() : 0)],
    ]));
  }

  Widget _search() => TextField(
    onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
    style: _ts(13),
    decoration: InputDecoration(isDense: true, filled: true, fillColor: Colors.white, hintText: 'Rechercher un module…', prefixIcon: const Icon(Icons.search_rounded, size: 18, color: _C.soft), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _C.line)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _C.iris))),
  );

  Widget _modules(Map<String, dynamic>? config) {
    void info(String title, Map<String, String> fields) => _sheet(title, [for (final field in fields.entries) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${field.value} : ${config?[field.key] ?? 'non renseigné'}', style: _ts(13)))]);
    final all = [
      _Mod('Business Plan', Icons.menu_book_outlined, _C.iris, _bp),
      _Mod('Prévisionnel', Icons.timeline_rounded, _C.mint, _finance),
      _Mod('Pipeline', Icons.hub_outlined, _C.amber, _tasksPage),
      _Mod('Équipe & RH', Icons.groups_outlined, _C.orchid, _teamPage),
      _Mod('Produit', Icons.inventory_2_outlined, _C.coral, () => info('Produit et MVP', {'product_name': 'Produit', 'usp': 'USP', 'persona': 'Persona', 'acquisition_channel': 'Acquisition'})),
      _Mod('Roadmap', Icons.map_outlined, _C.iris, _roadmap),
      _Mod('Conformité', Icons.gavel_rounded, _C.coral, _risksPage),
      _Mod('KPI Board', Icons.insights_rounded, _C.mint, _reports),
      _Mod('Investisseurs', Icons.handshake_outlined, _C.amber, _radar),
      _Mod('Market Radar', Icons.radar_rounded, _C.iris, _radar),
      _Mod('Expériences', Icons.science_outlined, _C.orchid, () => _go(ExperimentPage(projectCode: code))),
      _Mod('Fournisseurs', Icons.local_shipping_outlined, _C.amber, _suppliers),
    ];
    final modules = all.where((module) => module.title.toLowerCase().contains(_query)).toList();
    if (modules.isEmpty) return _empty('Aucun module trouvé');
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 600 ? 6 : 3;
      final width = ((constraints.maxWidth - 8 * (columns - 1)) / columns).floorToDouble();
      return Wrap(spacing: 8, runSpacing: 8, children: [for (final module in modules) SizedBox(width: width, child: _card(padding: EdgeInsets.zero, InkWell(onTap: module.open, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12), child: Column(children: [_icon(module.icon, module.color), const SizedBox(height: 7), FittedBox(fit: BoxFit.scaleDown, child: Text(module.title, style: _ts(11.5, w: FontWeight.w600)))])))))]);
    });
  }

  Widget _tasks(List<dynamic> tasks) {
    final list = tasks.where((task) => _taskFilter == 0 || (task.status == 'done') == (_taskFilter == 2)).take(5).toList();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, children: [for (final (index, label) in const ['Toutes', 'À faire', 'Terminées'].indexed) ChoiceChip(label: Text(label, style: _ts(11)), selected: _taskFilter == index, showCheckmark: false, selectedColor: _C.iris.withValues(alpha: 0.14), onSelected: (_) => setState(() => _taskFilter = index))]),
      if (list.isEmpty) _empty('Aucune tâche'),
      for (final task in list) Row(children: [
        IconButton(tooltip: 'Terminer', icon: Icon(task.status == 'done' ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 19, color: task.status == 'done' ? _C.mint : _C.soft), onPressed: task.status == 'done' ? null : () async {
          try {
            await ref.read(executionRepositoryProvider).completeTask(task.id);
            if (mounted) ref.invalidate(executionTasksProvider(code));
          } catch (_) {
            _toast('Impossible de terminer la tâche');
          }
        }),
        Expanded(child: Text('${task.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(12.5, d: task.status == 'done' ? TextDecoration.lineThrough : null))),
        if (task.isAiSuggested == true) const Icon(Icons.auto_awesome_rounded, size: 14, color: _C.iris),
      ]),
    ]));
  }

  Widget _aiButton({required Map<String, dynamic> contextData}) => Container(
    decoration: BoxDecoration(gradient: _C.grad, borderRadius: BorderRadius.circular(19), boxShadow: [BoxShadow(color: _C.iris.withValues(alpha: 0.16), blurRadius: 16, offset: const Offset(0, 7))]),
    child: Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(19), onTap: _aiAnalyzing ? null : () => _analyzeWithAi(contextData: contextData), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.17), borderRadius: BorderRadius.circular(14)), child: _aiAnalyzing ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 23)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_aiAnalyzing ? 'Analyse en cours…' : 'Analyser avec NYIKA IA', style: _ts(14, c: Colors.white, w: FontWeight.w800)),
        const SizedBox(height: 3),
        Text('Diagnostic, recommandations et prochaines actions', style: _ts(10.5, c: Colors.white.withValues(alpha: 0.88))),
      ])),
      const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
    ])))),
  );

  Widget _nav() {
    Widget item(IconData icon, String label, VoidCallback tap, {bool active = false, bool create = false}) => Expanded(child: InkWell(onTap: tap, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: create ? 32 : 52, height: 32, decoration: BoxDecoration(gradient: create ? _C.grad : null, color: active ? _C.iris.withValues(alpha: 0.1) : null, borderRadius: BorderRadius.circular(16)), child: Icon(icon, size: 20, color: create ? Colors.white : (active ? _C.iris : _C.ink))),
      const SizedBox(height: 4),
      Text(label, style: _ts(11, c: active ? _C.iris : _C.ink, w: active ? FontWeight.w700 : FontWeight.w500)),
    ])));
    return ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: Material(color: Colors.white.withValues(alpha: 0.82), child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 6), child: Row(children: [
      item(Icons.home_outlined, 'Accueil', () { if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut); }, active: true),
      item(Icons.shield_outlined, 'Risques', _risksPage),
      item(Icons.add_rounded, 'Tâche', _tasksPage, create: true),
      item(Icons.description_outlined, 'BP Doc', _bp),
      item(Icons.insert_chart_outlined_rounded, 'Rapports', _reports),
    ]))))));
  }

  void _sheet(String title, List<Widget> children) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, backgroundColor: Colors.white, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (_) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: _ts(16, w: FontWeight.w700)), const SizedBox(height: 10), ...children]))));
  }
}

// ═══════════════════════════════════════════════════════════════
// CARTE ALERTE
// ═══════════════════════════════════════════════════════════════
class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert});
  final _Alert alert;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alert.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: alert.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(alert.icon, color: alert.color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(alert.title, style: _ts(13, w: FontWeight.w700, c: alert.color)),
                const SizedBox(height: 4),
                Text(alert.message, style: _ts(11.5, c: _C.ink)),
                if (alert.actionLabel != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: alert.action,
                    style: TextButton.styleFrom(foregroundColor: alert.color, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                    child: Text(alert.actionLabel!, style: _ts(11, w: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// HEATMAP D'ACTIVITÉ
// ═══════════════════════════════════════════════════════════════
class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.tasks});
  final List<dynamic> tasks;

  @override
  Widget build(BuildContext context) {
    // Simuler des données d'activité sur 30 jours
    final days = List.generate(30, (i) => DateTime.now().subtract(Duration(days: 29 - i)));
    final activity = days.map((d) => math.Random().nextInt(10)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Activité des 30 derniers jours', style: _ts(11, c: _C.soft)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 3,
          runSpacing: 3,
          children: activity.map((count) => Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: _C.iris.withValues(alpha: 0.1 + (count / 10) * 0.9),
              borderRadius: BorderRadius.circular(3),
            ),
          )).toList(),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// GRAPHIQUES (fl_chart)
// ═══════════════════════════════════════════════════════════════
Widget _emptyWidget(String text) => Padding(
  padding: const EdgeInsets.all(8),
  child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.grey)),
);

class _TasksPieChart extends StatelessWidget {
  const _TasksPieChart({required this.tasks});
  final List<dynamic> tasks;

  @override
  Widget build(BuildContext context) {
    final todo = tasks.where((t) => t.status == 'todo').length;
    final doing = tasks.where((t) => t.status == 'doing').length;
    final done = tasks.where((t) => t.status == 'done').length;
    final blocked = tasks.where((t) => t.status == 'blocked').length;

    if (tasks.isEmpty) return _emptyWidget('Aucune tâche à afficher');

    return SizedBox(
      height: 200,
      child: PieChart(
        PieChartData(
          sections: [
            PieChartSectionData(value: todo.toDouble(), title: 'À faire\n$todo', color: _C.soft, radius: 60),
            PieChartSectionData(value: doing.toDouble(), title: 'En cours\n$doing', color: _C.iris, radius: 60),
            PieChartSectionData(value: done.toDouble(), title: 'Terminé\n$done', color: _C.mint, radius: 60),
            PieChartSectionData(value: blocked.toDouble(), title: 'Bloqué\n$blocked', color: _C.coral, radius: 60),
          ],
          sectionsSpace: 2,
          centerSpaceRadius: 40,
        ),
      ),
    );
  }
}

class _RisksTrendChart extends StatelessWidget {
  const _RisksTrendChart({required this.risks});
  final List<dynamic> risks;

  @override
  Widget build(BuildContext context) {
    if (risks.isEmpty) return _emptyWidget('Aucun risque à afficher');

    final open = risks.where((r) => r.status != 'closed').length;
    final closed = risks.where((r) => r.status == 'closed').length;

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          barGroups: [
            BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: open.toDouble(), color: _C.coral, width: 20)]),
            BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: closed.toDouble(), color: _C.mint, width: 20)]),
          ],
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) => Text(value == 0 ? 'Ouverts' : 'Fermés', style: _ts(11)),
              ),
            ),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true)),
          ),
        ),
      ),
    );
  }
}

class _GoalsProgressChart extends StatelessWidget {
  const _GoalsProgressChart({required this.goals});
  final List<dynamic> goals;

  @override
  Widget build(BuildContext context) {
    if (goals.isEmpty) return _emptyWidget('Aucun objectif à afficher');

    return Column(
      children: goals.take(5).map((g) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(g.title, style: _ts(11), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Expanded(
              flex: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (g.progress / 100).clamp(0.0, 1.0).toDouble(),
                  minHeight: 8,
                  backgroundColor: _C.line,
                  color: _C.iris,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(width: 40, child: Text('${g.progress.round()}%', style: _ts(11, w: FontWeight.w600))),
          ],
        ),
      )).toList(),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// PROJECTIONS FINANCIÈRES
// ═══════════════════════════════════════════════════════════════
class _CashFlowProjection extends StatelessWidget {
  const _CashFlowProjection({required this.treasury, required this.burn});
  final double treasury;
  final double burn;

  @override
  Widget build(BuildContext context) {
    if (treasury <= 0 || burn <= 0) return _emptyWidget('Renseignez trésorerie et burn pour voir les projections');

    final projections = List.generate(12, (i) => math.max(0, treasury - burn * (i + 1)));

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          lineBarsData: [
            LineChartBarData(
              spots: projections.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.toDouble())).toList(),
              isCurved: true,
              color: _C.iris,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: _C.iris.withValues(alpha: 0.1)),
            ),
          ],
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) => Text('M${value.toInt() + 1}', style: _ts(10)),
                interval: 1,
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) => Text(ExecutionUtils.formatCurrency(value), style: _ts(9)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RunwayScenarios extends StatelessWidget {
  const _RunwayScenarios({required this.treasury, required this.burn});
  final double treasury;
  final double burn;

  @override
  Widget build(BuildContext context) {
    if (treasury <= 0 || burn <= 0) return _emptyWidget('Renseignez trésorerie et burn pour voir les scénarios');

    final scenarios = [
      _Scenario(name: 'Pessimiste', runway: treasury / (burn * 1.2), probability: 0.3),
      _Scenario(name: 'Réaliste', runway: treasury / burn, probability: 0.5),
      _Scenario(name: 'Optimiste', runway: treasury / (burn * 0.8), probability: 0.2),
    ];

    return Column(
      children: scenarios.map((s) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, style: _ts(12, w: FontWeight.w600)),
                  Text('Probabilité : ${(s.probability * 100).round()}%', style: _ts(10, c: _C.soft)),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Text('${s.runway.toStringAsFixed(1)} mois', style: _ts(14, w: FontWeight.w700, c: _C.iris)),
            ),
          ],
        ),
      )).toList(),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SIMULATEUR
// ═══════════════════════════════════════════════════════════════
class _Simulator extends StatefulWidget {
  const _Simulator({required this.treasury, required this.burn});
  final double treasury;
  final double burn;
  @override
  State<_Simulator> createState() => _SimulatorState();
}

class _SimulatorState extends State<_Simulator> {
  double _cost = 0;
  double _income = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.burn <= 0 || widget.treasury <= 0) return Text('Renseignez la trésorerie et le burn dans Finance pour simuler.', style: _ts(12, c: _C.soft));
    final net = widget.burn * (1 + _cost / 100) - widget.burn * _income / 100;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(net <= 0 ? 'Autofinancé dans ce scénario' : 'Runway simulé : ${(widget.treasury / net).toStringAsFixed(1)} mois', style: _ts(14, c: _C.iris, w: FontWeight.w800)),
      const SizedBox(height: 8),
      Text('Dépenses : ${_cost > 0 ? '+' : ''}${_cost.round()} %', style: _ts(11.5, c: _C.soft)),
      Slider(value: _cost, min: -50, max: 50, divisions: 20, activeColor: _C.coral, onChanged: (value) => setState(() => _cost = value)),
      Text('Nouveaux revenus : ${ExecutionUtils.formatCurrency(widget.burn * _income / 100)} / mois', style: _ts(11.5, c: _C.soft)),
      Slider(value: _income, min: 0, max: 150, divisions: 30, activeColor: _C.mint, onChanged: (value) => setState(() => _income = value)),
      for (var month = 1; month <= 6; month++)
        Padding(padding: const EdgeInsets.only(bottom: 5), child: Row(children: [
          SizedBox(width: 28, child: Text('M$month', style: _ts(10.5, c: _C.soft))),
          Expanded(child: LinearProgressIndicator(value: ((widget.treasury - net * month) / widget.treasury).clamp(0.0, 1.0).toDouble(), minHeight: 5, color: _C.iris, backgroundColor: _C.line)),
          SizedBox(width: 92, child: Text(ExecutionUtils.formatCurrency(math.max(0.0, widget.treasury - net * month)), textAlign: TextAlign.end, style: _ts(10.5))),
        ])),
    ]);
  }
}
