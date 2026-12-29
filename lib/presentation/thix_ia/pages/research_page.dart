// lib/presentation/thix_ia/pages/research_page.dart
// SONA S.I — Research & Intelligence Center v2 (White Frosted Glass).
// 6 onglets : Cockpit · Recherche · Sources · Preuves · Intelligence · Rapports.
// Pipeline : thix_research (Tavily + Claude/OpenAI) → thix_analyses(type:'research')
// → spec JSON (claims + evidence + sources) → validation vers Mémoire projet.
// Honnêteté §1.3 : fait ≠ estimation ≠ prévision ≠ hypothèse, partout.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sona_glass.dart';
import '../models/project_memory.dart';
import '../models/project_analysis.dart';
import '../models/research_spec.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/research_service.dart';

// ═══════════════════════════ DIMENSIONS ═══════════════════════════
enum _Dim {
  market('market', Icons.storefront_rounded, 'Marché', 'Taille, demande, prix, croissance — chiffres sourcés.'),
  competitor('competitor', Icons.groups_rounded, 'Concurrents', 'Prix, produits, clients, positionnement, PDM estimée, forces/faiblesses.'),
  company('company', Icons.business_rounded, 'Entreprise', 'Profil d’une entreprise : activités, chiffres, actualités.'),
  regulatory('regulatory', Icons.gavel_rounded, 'Réglementation', 'Lois, fiscalité, licences, normes, changements — par pays et secteur.'),
  opportunity('opportunity', Icons.flag_rounded, 'Opportunités', 'Appels à projets, subventions, financements, échéances, éligibilité.'),
  investment('investment', Icons.trending_up_rounded, 'Investissement', 'Investisseurs, montants, rendements, risques.'),
  trends('trends', Icons.insights_rounded, 'Tendances', 'Demande, prix, indicateurs, projections — fait ≠ prévision.');
  const _Dim(this.key, this.icon, this.label, this.desc);
  final String key; final IconData icon; final String label, desc;
}

const _countries = <String>[
  'Global', 'RDC', 'Rwanda', 'Kenya', 'Tanzanie', 'Burundi', 'Ouganda', 'Congo',
  'Sénégal', "Côte d'Ivoire", 'Cameroun', 'Nigeria', 'Ghana', 'Afrique du Sud',
];

(String, Color) _kindMeta(String k) => switch (k) {
  'fact' => ('Fait', SonaGlass.success),
  'estimation' => ('Estimation', SonaGlass.warn),
  'forecast' => ('Prévision', SonaGlass.gold),
  'hypothesis' => ('Hypothèse', SonaGlass.blue),
  _ => ('Note', SonaGlass.soft),
};

(String, Color, IconData) _statusMeta(String s) => switch (s) {
  'verified' => ('Vérifié', SonaGlass.success, Icons.verified_rounded),
  'insufficient' => ('Insuffisant', SonaGlass.warn, Icons.help_outline_rounded),
  'contradicted' => ('Contredit', SonaGlass.danger, Icons.report_rounded),
  _ => ('Non vérifié', SonaGlass.soft, Icons.radio_button_unchecked_rounded),
};

String _normUrl(String u) => u.trim().toLowerCase().replaceAll(RegExp(r'/+$'), '');
String _ago(DateTime d) {
  final x = DateTime.now().difference(d);
  if (x.inMinutes < 1) return 'à l’instant';
  if (x.inHours < 1) return 'il y a ${x.inMinutes} min';
  if (x.inHours < 24) return 'il y a ${x.inHours} h';
  return DateFormat('dd/MM/yyyy').format(d);
}

// ═══════════════════════════ PAGE ═══════════════════════════
class ResearchPage extends ConsumerStatefulWidget {
  const ResearchPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<ResearchPage> createState() => _ResearchPageState();
}

class _ResearchPageState extends ConsumerState<ResearchPage> {
  final _query = TextEditingController();
  final _srcSearch = TextEditingController();
  _Dim _dim = _Dim.market;
  String _country = 'RDC', _depth = 'advanced', _srcType = 'all', _claimFilter = 'all';
  int _maxResults = 6;
  bool _fresh = false;
  bool _busy = false, _cancel = false, _reportBusy = false, _verifying = false;
  String? _activeId;
  StreamSubscription<ProjectAnalysis>? _watch;
  Timer? _poll;
  final Map<String, String> _errors = {};
  final Set<String> _selected = {};
  String? _reportMd;
  ResearchReport? _aiReport;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      if (!mounted) return;
      await ref.read(analysesProvider.notifier).refresh();
      if (mounted) await ref.read(projectMemoryProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _query.dispose(); _srcSearch.dispose();
    _watch?.cancel(); _poll?.cancel();
    super.dispose();
  }

  void _toast(String m, {bool error = false, SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16), action: action,
      ));
  }

  void _syncPoll(List<ProjectAnalysis> runs) {
    final running = runs.any((a) => a.isRunning);
    if (running && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) async {
        if (!mounted) return;
        try { await ref.read(analysesProvider.notifier).refresh(); } catch (_) {}
      });
    } else if (!running && _poll != null) { _poll!.cancel(); _poll = null; }
  }

  // ── Lancement d'une recherche multi-dimensionnelle ──
  Future<void> _start({_Dim? dim, String? query, String? country, Map<String, dynamic>? options}) async {
    if (_busy) return;
    final d = dim ?? _dim;
    final q = (query ?? _query.text).trim();
    final c = country ?? _country;
    if (q.isEmpty) { _toast('Saisissez une requête.', error: true); return; }
    final opts = options ?? {'depth': _depth, 'max_results': _maxResults, if (_fresh) 'days': 90};
    setState(() { _busy = true; _cancel = false; });
    HapticFeedback.mediumImpact();
    final repo = ref.read(analysisRepositoryProvider);
    final svc = ref.read(researchServiceProvider);
    ProjectAnalysis? row;
    final t0 = DateTime.now();
    try {
      final created = await repo.startAnalysis(
        projectCode: widget.projectCode, type: 'research',
        title: '${d.label} · $q ($c)',
        payload: {'engine': 'thix_research', 'dimension': d.key, 'query': q, 'country': c, 'options': opts},
      );
      row = created; _activeId = created.id;
      _watch?.cancel();
      _watch = repo.watchAnalysis(created.id).listen((a) {
        if (!mounted || !a.isRunning) { _watch?.cancel(); _watch = null; }
      }, onError: (Object _) {});
      await ref.read(analysesProvider.notifier).refresh();
      final res = await svc.run(projectCode: widget.projectCode, dimension: d.key, query: q, country: c, options: opts);
      if (_cancel) {
        _toast('Recherche annulée — résultat ignoré.');
      } else if (res.success && res.spec != null) {
        await repo.completeAnalysis(analysisId: created.id, result: {
          'engine': 'thix_research', 'dimension': d.key, 'query': q, 'country': c, 'options': opts,
          'spec': res.spec, 'provider': res.provider, 'model': res.model,
          if (res.usage != null) 'usage': res.usage, if (res.queries != null) 'queries': res.queries,
          'stats': {'duration_ms': DateTime.now().difference(t0).inMilliseconds},
          'journal': [{'at': t0.toIso8601String(), 'event': 'Recherche créée (${res.provider})'}],
        });
        _query.clear();
        _toast('Recherche terminée — sources collectées.',
          action: SnackBarAction(label: 'Ouvrir', textColor: const Color(0xFFC6A66B),
            onPressed: () => _openRunById(created.id)));
      } else {
        final err = res.error ?? 'Réponse IA vide';
        _errors[created.id] = err;
        await repo.failAnalysis(analysisId: created.id, error: err);
        _toast('Échec : $err', error: true,
          action: SnackBarAction(label: 'Réessayer', textColor: Colors.white,
            onPressed: () => _start(dim: d, query: q, country: c, options: opts)));
      }
      if (mounted) await ref.read(analysesProvider.notifier).refresh();
    } catch (e) {
      if (row != null && !_cancel) {
        _errors[row.id] = '$e';
        try { await repo.failAnalysis(analysisId: row.id, error: '$e'); } catch (_) {}
      }
      _toast('Erreur : $e', error: true);
    } finally {
      _watch?.cancel(); _watch = null; _activeId = null;
      if (mounted) setState(() { _busy = false; _cancel = false; });
    }
  }

  Future<void> _cancelRun() async {
    if (!_busy || _cancel || _activeId == null) return;
    setState(() => _cancel = true);
    try { await ref.read(analysesProvider.notifier).cancelAnalysis(_activeId!); }
    catch (_) {
      try { await ref.read(analysisRepositoryProvider).updateStatus(_activeId!, 'cancelled'); } catch (_) {}
    }
    _toast('Annulation demandée.');
  }

  void _regenerate(ProjectAnalysis a) {
    final r = a.resultJson ?? {};
    final d = _Dim.values.firstWhere((x) => x.key == r['dimension'], orElse: () => _Dim.market);
    _start(dim: d, query: r['query']?.toString() ?? a.title ?? '',
      country: r['country']?.toString() ?? _country,
      options: r['options'] is Map ? Map<String, dynamic>.from(r['options']) : null);
  }

  Future<void> _delete(ProjectAnalysis a) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: Colors.white, surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rMd),
        side: const BorderSide(color: SonaGlass.line)),
      title: Text('Supprimer cette recherche ?', style: SonaGlass.display(size: 15)),
      content: Text('« ${a.title ?? 'Recherche'} » sera définitivement supprimée.',
        style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false),
          child: Text('Annuler', style: SonaGlass.label(size: 12, c: SonaGlass.blue))),
        TextButton(onPressed: () => Navigator.pop(c, true),
          child: Text('Supprimer', style: SonaGlass.label(size: 12, c: SonaGlass.danger, w: FontWeight.w800))),
      ],
    ));
    if (ok != true) return;
    try {
      await ref.read(analysesProvider.notifier).deleteAnalysis(a.id);
      _selected.remove(a.id); _errors.remove(a.id);
      _toast('Recherche supprimée.');
    } catch (e) { _toast('$e', error: true); }
  }

  // ── Persistance : merge spec + journal ──
  Future<void> _persistSpec(ProjectAnalysis run, ResearchSpec spec, String event) async {
    final r = Map<String, dynamic>.from(run.resultJson ?? {});
    r['spec'] = spec.toMap();
    final j = (r['journal'] is List ? List<dynamic>.from(r['journal']) : [])
      ..add({'at': DateTime.now().toIso8601String(), 'event': event});
    r['journal'] = j;
    await ref.read(analysisRepositoryProvider).completeAnalysis(analysisId: run.id, result: r);
    await ref.read(analysesProvider.notifier).refresh();
  }

  // ── Vérification IA (lot ou claim unique) ──
  Future<void> _verify(ProjectAnalysis run, {RClaim? only, bool webCheck = false}) async {
    if (_verifying) return;
    final spec = ResearchSpec.tryFrom(run.resultJson);
    if (spec == null || spec.claims.isEmpty) { _toast('Aucune affirmation à vérifier.', error: true); return; }
    setState(() => _verifying = true);
    try {
      final targets = only != null ? [only] : spec.claims;
      final res = await ref.read(researchServiceProvider).verify(
        claims: [for (final c in targets) c.toMap()],
        sources: [for (final s in spec.sources) s.toMap()],
        webCheck: webCheck, country: run.resultJson?['country']?.toString() ?? '',
      );
      if (!res.success || res.verdicts == null) { _toast(res.error ?? 'Vérification impossible.', error: true); return; }
      final byId = <String, Map>{};
      for (final v in res.verdicts!) { if (v is Map) byId[v['claim_id']?.toString() ?? ''] = v; }
      final extra = <RSource>[
        for (final s in (res.extraSources ?? const []).whereType<Map>()) RSource.fromJson(s),
      ];
      final merged = ResearchSpec(
        summary: spec.summary, gaps: spec.gaps, nextQueries: spec.nextQueries,
        competitors: spec.competitors, regulatory: spec.regulatory, trends: spec.trends,
        decision: spec.decision, rationale: spec.rationale, risks: spec.risks,
        sources: [...spec.sources, ...extra],
        claims: [for (final c in spec.claims) byId[c.id] != null ? c.merge(byId[c.id]!) : c],
      );
      await _persistSpec(run, merged, 'Vérification IA (${targets.length} affirmation(s)${webCheck ? ", web check" : ""})');
      final n = byId.values.where((v) => v['status'] == 'verified').length;
      _toast('$n vérifiée(s) sur ${targets.length}.');
    } catch (e) { _toast('Erreur : $e', error: true); }
    finally { if (mounted) setState(() => _verifying = false); }
  }

  // ── Validation d'un claim → Mémoire projet (addFact existant) ──
  Future<void> _validate(ProjectAnalysis run, RClaim claim) async {
    final spec = ResearchSpec.tryFrom(run.resultJson);
    final src = spec?.sourceById(claim.evidence.isNotEmpty ? claim.evidence.first : '');
    try {
      await ref.read(projectMemoryProvider.notifier).addFact(
        type: claim.kind == 'forecast' ? 'estimation' : claim.kind,
        content: claim.text,
        sourceName: src != null ? (src.publisher.isNotEmpty ? src.publisher : src.title) : null,
        sourceUrl: src?.url, confidence: claim.confidence,
      );
      if (spec != null) {
        final merged = ResearchSpec(
          summary: spec.summary, sources: spec.sources, gaps: spec.gaps, nextQueries: spec.nextQueries,
          competitors: spec.competitors, regulatory: spec.regulatory, trends: spec.trends,
          decision: spec.decision, rationale: spec.rationale, risks: spec.risks,
          claims: [
            for (final c in spec.claims)
              c.id == claim.id
                  ? RClaim(id: c.id, text: c.text, kind: c.kind, confidence: c.confidence,
                      evidence: c.evidence, status: 'verified', note: c.note, validated: true)
                  : c,
          ],
        );
        await _persistSpec(run, merged, 'Fait validé en mémoire : ${claim.id}');
      }
      _toast('Ajouté à la Mémoire projet.');
    } catch (e) { _toast('Erreur mémoire : $e', error: true); }
  }

  Future<void> _openUrl(String url) async {
    final u = Uri.tryParse(url);
    if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
      try { await launchUrl(u, mode: LaunchMode.externalApplication); return; } catch (_) {}
    }
    await Clipboard.setData(ClipboardData(text: url));
    _toast('Référence copiée.');
  }

  void _openRunById(String id) {
    final runs = ref.read(analysesProvider).value ?? const <ProjectAnalysis>[];
    for (final a in runs) { if (a.id == id) { _openRun(a); return; } }
  }

  void _openRun(ProjectAnalysis a) {
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (_) => _RunSheet(
        analysis: a,
        onVerify: (web) => _verify(a, webCheck: web),
        onRegenerate: () { Navigator.pop(context); _regenerate(a); },
        onExport: () { Navigator.pop(context); setState(() { _selected..clear()..add(a.id); _reportMd = null; _aiReport = null; }); DefaultTabController.of(context).animateTo(5); },
        onSource: _openUrl,
        onValidate: (c) => _validate(a, c),
        validating: _verifying,
      ),
    );
  }

  void _goSearch({_Dim? dim, String? query}) {
    setState(() { if (dim != null) _dim = dim; if (query != null) _query.text = query; });
    DefaultTabController.of(context).animateTo(1);
  }

  // ── Agrégations ──
  List<ProjectAnalysis> _runsOf(List<ProjectAnalysis> all) =>
      all.where((a) => a.type == 'research').toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

  List<(ProjectAnalysis, ResearchSpec)> _specs(List<ProjectAnalysis> runs) => [
    for (final r in runs)
      if (ResearchSpec.tryFrom(r.resultJson) case final s?) (r, s),
  ];

  List<RSource> _allSources(List<(ProjectAnalysis, ResearchSpec)> specs, List<ProjectFact> facts) {
    final map = <String, RSource>{};
    for (final (_, s) in specs) {
      for (final src in s.sources) {
        final k = _normUrl(src.url);
        if (k.isEmpty) continue;
        final old = map[k];
        if (old == null || src.reliability > old.reliability) map[k] = src;
      }
    }
    for (final f in facts) {
      final u = f.sourceUrl ?? '';
      if (u.isEmpty) continue;
      final k = _normUrl(u);
      map.putIfAbsent(k, () => RSource(
        id: 'M', url: u, title: f.sourceName?.isNotEmpty == true ? f.sourceName! : u,
        publisher: f.sourceName ?? '', accessedAt: f.dateVerified ?? f.dateCollected,
        type: 'memory', reliability: f.confidence,
      ));
    }
    final out = map.values.toList()..sort((a, b) => b.reliability.compareTo(a.reliability));
    return out;
  }

  // ═══════════════════════════ BUILD ═══════════════════════════
  @override
  Widget build(BuildContext context) {
    final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
    final project = ref.watch(activeProjectProvider).value;
    final facts = ref.watch(projectFactsProvider);
    final verified = ref.watch(verifiedFactsProvider);
    final runs = _runsOf(all);
    final specs = _specs(runs);
    final sources = _allSources(specs, facts);
    final claims = <(ProjectAnalysis, RClaim)>[
      for (final (r, s) in specs) for (final c in s.claims) (r, c),
    ];
    final alerts = <(String, Color, IconData)>[
      for (final (_, c) in claims)
        if (c.status == 'contradicted') ('Contredit : ${c.text}', SonaGlass.danger, Icons.report_rounded),
      for (final (_, c) in claims)
        if (c.status == 'insufficient') ('Preuves insuffisantes : ${c.text}', SonaGlass.warn, Icons.help_outline_rounded),
      for (final (_, s) in specs)
        for (final r in s.regulatory)
          if (r.impact == 'high') ('Réglementation à impact fort : ${r.title}', SonaGlass.warn, Icons.gavel_rounded),
    ];
    ref.listen(analysesProvider, (_, n) => _syncPoll(_runsOf(n.value ?? const [])));

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        backgroundColor: SonaGlass.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
          toolbarHeight: 60, foregroundColor: SonaGlass.ink,
          flexibleSpace: Container(decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            border: const Border(bottom: BorderSide(color: SonaGlass.line)))),
          titleSpacing: 4,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Research & Intelligence Center', style: SonaGlass.display(size: 15.5)),
            Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
          ]),
          actions: [
            GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser', onTap: () async {
              await ref.read(analysesProvider.notifier).refresh();
              await ref.read(projectMemoryProvider.notifier).refresh();
            }),
            const SizedBox(width: 10),
          ],
          bottom: TabBar(
            isScrollable: true, tabAlignment: TabAlignment.start,
            labelColor: SonaGlass.deep, unselectedLabelColor: SonaGlass.soft,
            indicatorColor: SonaGlass.deep, indicatorSize: TabBarIndicatorSize.label,
            labelStyle: SonaGlass.label(size: 12, w: FontWeight.w800),
            unselectedLabelStyle: SonaGlass.label(size: 12),
            tabs: const [
              Tab(text: 'Cockpit'), Tab(text: 'Recherche'), Tab(text: 'Sources'),
              Tab(text: 'Preuves'), Tab(text: 'Intelligence'), Tab(text: 'Rapports'),
            ],
          ),
        ),
        body: SonaScene(
          child: TabBarView(children: [
            _cockpit(runs, specs, sources, claims, verified.length, facts.length, alerts),
            _search(specs),
            _sourcesTab(sources, claims),
            _evidence(claims, specs),
            _intelligence(specs),
            _reports(runs, specs),
          ]),
        ),
      ),
    );
  }

  Widget _page(List<Widget> children) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
    children: [Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)))],
  );

  // ═══════════ ONGLET 1 : COCKPIT ═══════════
  Widget _cockpit(List<ProjectAnalysis> runs, List<(ProjectAnalysis, ResearchSpec)> specs,
      List<RSource> sources, List<(ProjectAnalysis, RClaim)> claims, int verified, int factCount,
      List<(String, Color, IconData)> alerts) {
    final running = runs.where((a) => a.isRunning).toList();
    final journal = <(DateTime, String)>[];
    for (final (r, _) in specs) {
      for (final j in (r.resultJson?['journal'] is List ? r.resultJson!['journal'] as List : const []).whereType<Map>()) {
        final at = DateTime.tryParse(j['at']?.toString() ?? '');
        if (at != null) journal.add((at, j['event']?.toString() ?? ''));
      }
    }
    journal.sort((a, b) => b.$1.compareTo(a.$1));
    return _page([
      Row(children: [
        Expanded(child: _Stat(value: '${runs.length}', label: 'Recherches', color: SonaGlass.deep)),
        const SizedBox(width: 8),
        Expanded(child: _Stat(value: '${sources.length}', label: 'Sources', color: SonaGlass.blue)),
        const SizedBox(width: 8),
        Expanded(child: _Stat(value: '$verified/$factCount', label: 'Faits vérifiés', color: SonaGlass.success)),
        const SizedBox(width: 8),
        Expanded(child: _Stat(value: '${alerts.length}', label: 'Alertes', color: alerts.isEmpty ? SonaGlass.soft : SonaGlass.danger)),
      ]),
      const SizedBox(height: 12),
      if (_busy) GlassCard(tint: SonaGlass.blue, child: Row(children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue)),
        const SizedBox(width: 10),
        Expanded(child: Text(_cancel ? 'Annulation…' : 'Recherche IA en cours (Tavily + synthèse)…',
          style: SonaGlass.body(size: 12, c: SonaGlass.ink))),
        GlassChip(icon: Icons.close_rounded, label: 'Annuler', onTap: _cancel ? null : _cancelRun),
      ])),
      if (_busy) const SizedBox(height: 12),
      GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Nouvelle recherche', style: SonaGlass.display(size: 14)),
        const SizedBox(height: 8),
        GlassButton(label: 'Ouvrir le lanceur multi-dimensionnel', icon: Icons.travel_explore_rounded,
          expanded: true, onTap: () => _goSearch()),
      ])),
      if (alerts.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionTitle(icon: Icons.notifications_active_rounded, title: 'Alertes (${alerts.length})'),
        const SizedBox(height: 8),
        for (final (msg, color, icon) in alerts.take(6))
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(SonaGlass.rSm),
              border: Border.all(color: color.withValues(alpha: 0.25))),
            child: Row(children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
            ]),
          ),
      ],
      const SizedBox(height: 14),
      SectionTitle(icon: Icons.history_rounded, title: 'Recherches récentes (${runs.length})'),
      const SizedBox(height: 8),
      if (runs.isEmpty)
        EmptyGlass(icon: Icons.travel_explore_rounded, title: 'Aucune recherche',
          subtitle: 'Lancez une recherche marché, concurrents, réglementation, opportunités…',
          actionLabel: 'Rechercher', onAction: () => _goSearch())
      else
        for (final a in runs.take(12)) ...[
          _RunCard(analysis: a, error: _errors[a.id],
            isActive: _busy && a.id == _activeId,
            onOpen: () => _openRun(a), onRetry: () => _regenerate(a),
            onDelete: () => _delete(a), onCancel: _cancelRun),
          const SizedBox(height: 8),
        ],
      if (running.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 4),
          child: Text('${running.length} recherche(s) en cours — mise à jour automatique.',
            style: SonaGlass.body(size: 10.5))),
      if (journal.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionTitle(icon: Icons.receipt_long_rounded, title: 'Journal'),
        const SizedBox(height: 8),
        GlassCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (at, ev) in journal.take(8))
              Padding(padding: const EdgeInsets.only(bottom: 5),
                child: Text('${DateFormat('dd/MM HH:mm').format(at)} · $ev',
                  style: SonaGlass.body(size: 10.5, c: SonaGlass.ink))),
          ])),
      ],
    ]);
  }

  // ═══════════ ONGLET 2 : RECHERCHE ═══════════
  Widget _search(List<(ProjectAnalysis, ResearchSpec)> specs) {
    final suggestions = <String>{
      for (final (_, s) in specs.take(3)) ...s.nextQueries,
    }.take(6).toList();
    final gaps = <String>{for (final (_, s) in specs.take(3)) ...s.gaps}.take(4).toList();
    return _page([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Recherche multi-dimensionnelle', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text(_dim.desc, style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final d in _Dim.values)
            _Chip(label: d.label, icon: d.icon, selected: _dim == d,
              onTap: _busy ? () {} : () => setState(() => _dim = d)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _Field(controller: _query, hint: 'Marché, entreprise, loi, concurrent…',
            onSubmit: (_) => _start())),
          const SizedBox(width: 8),
          _Country(value: _country, onChanged: (v) => setState(() => _country = v ?? 'RDC')),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _Chip(label: 'Basique', selected: _depth == 'basic', onTap: () => setState(() => _depth = 'basic')),
          _Chip(label: 'Approfondie', selected: _depth == 'advanced', onTap: () => setState(() => _depth = 'advanced')),
          _Chip(label: 'Récent (90 j)', icon: Icons.schedule_rounded, selected: _fresh,
            onTap: () => setState(() => _fresh = !_fresh)),
          _Chip(label: '$_maxResults sources', icon: Icons.format_list_numbered_rounded, selected: false,
            onTap: () => setState(() => _maxResults = _maxResults >= 10 ? 4 : _maxResults + 2)),
        ]),
        const SizedBox(height: 12),
        GlassButton(
          label: _busy ? 'Recherche en cours…' : 'Lancer la recherche',
          icon: Icons.arrow_upward_rounded, expanded: true,
          onTap: _busy ? null : () => _start(),
        ),
        const SizedBox(height: 8),
        Text('Tavily collecte des sources réelles ; l’IA synthétise en affirmations vérifiables. '
            'Aucun chiffre inventé : fait ≠ estimation ≠ prévision.',
          style: SonaGlass.body(size: 10)),
      ])),
      const SizedBox(height: 12),
      GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Étude de marché complète (module Market)', style: SonaGlass.display(size: 13)),
        const SizedBox(height: 6),
        Text('Lance l’analyse_market historique du projet (onglet Marché).', style: SonaGlass.body(size: 11)),
        const SizedBox(height: 8),
        GlassButton(label: 'Lancer via Market Intelligence', icon: Icons.storefront_rounded, primary: false,
          expanded: true, onTap: () async {
            final q = _query.text.trim();
            if (q.isEmpty) { _toast('Saisissez d’abord un secteur.', error: true); return; }
            final n = ref.read(analysesProvider.notifier);
            if (n.hasExistingAnalysis('market')) { _toast('Une étude de marché existe déjà — voir Market Intelligence.'); return; }
            try {
              await n.startMarketAnalysis(country: _country == 'Global' ? 'RDC' : _country, sector: q);
              _toast('Étude de marché lancée.');
            } catch (e) { _toast('$e', error: true); }
          }),
      ])),
      if (suggestions.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionTitle(icon: Icons.auto_awesome_rounded, title: 'Recherches suggérées par l’IA'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in suggestions)
            _Chip(label: s, icon: Icons.north_east_rounded, selected: false, onTap: () => _goSearch(query: s)),
        ]),
      ],
      if (gaps.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionTitle(icon: Icons.report_gmailerrorred_rounded, title: 'Lacunes identifiées'),
        const SizedBox(height: 8),
        GlassCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final g in gaps)
              Padding(padding: const EdgeInsets.only(bottom: 5),
                child: Text('• $g', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
          ])),
      ],
    ]);
  }

  // ═══════════ ONGLET 3 : SOURCES ═══════════
  Widget _sourcesTab(List<RSource> sources, List<(ProjectAnalysis, RClaim)> claims) {
    final usage = <String, int>{};
    for (final (r, c) in claims) {
      final spec = ResearchSpec.tryFrom(r.resultJson);
      for (final e in c.evidence) {
        final u = spec?.sourceById(e)?.url;
        if (u != null) usage[_normUrl(u)] = (usage[_normUrl(u)] ?? 0) + 1;
      }
    }
    final q = _srcSearch.text.trim().toLowerCase();
    final shown = sources.where((s) =>
      (_srcType == 'all' || s.type == _srcType) &&
      (q.isEmpty || '${s.title} ${s.publisher} ${s.url} ${s.author}'.toLowerCase().contains(q))).toList();
    return _page([
      _Field(controller: _srcSearch, hint: 'Rechercher une source (titre, organisme, URL)…',
        icon: Icons.search_rounded, onSubmit: (_) => setState(() {})),
      const SizedBox(height: 8),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final (k, l) in const [('all', 'Toutes'), ('official', 'Officielles'), ('academic', 'Académiques'),
          ('media', 'Médias'), ('web', 'Web'), ('memory', 'Mémoire')])
          Padding(padding: const EdgeInsets.only(right: 6),
            child: _Chip(label: l, selected: _srcType == k, onTap: () => setState(() => _srcType = k))),
      ])),
      const SizedBox(height: 10),
      Text('${shown.length} source(s) — triées par fiabilité. URL · auteur · dates · pays · type.',
        style: SonaGlass.body(size: 10.5)),
      const SizedBox(height: 8),
      if (shown.isEmpty)
        EmptyGlass(icon: Icons.link_off_rounded, title: 'Aucune source',
          subtitle: 'Lancez une recherche pour collecter des sources réelles.',
          actionLabel: 'Rechercher', onAction: () => _goSearch())
      else
        for (final s in shown)
          _SourceTile(source: s, usedBy: usage[_normUrl(s.url)] ?? 0, onOpen: () => _openUrl(s.url)),
    ]);
  }

  // ═══════════ ONGLET 4 : PREUVES ═══════════
  Widget _evidence(List<(ProjectAnalysis, RClaim)> claims, List<(ProjectAnalysis, ResearchSpec)> specs) {
    final shown = claims.where((rec) {
      final c = rec.$2;
      return switch (_claimFilter) {
        'verified' => c.status == 'verified',
        'issues' => c.status == 'contradicted' || c.status == 'insufficient',
        'unverified' => c.status == 'unverified',
        'fact' => c.kind == 'fact',
        'forecast' => c.kind == 'forecast' || c.kind == 'estimation',
        _ => true,
      };
    }).toList();
    final latest = specs.isNotEmpty ? specs.first.$1 : null;
    return _page([
      Row(children: [
        Expanded(child: Text('${claims.length} affirmation(s) liées à des preuves',
          style: SonaGlass.label(size: 11.5, c: SonaGlass.ink))),
        if (latest != null)
          GlassChip(icon: Icons.fact_check_rounded,
            label: _verifying ? 'Vérification…' : 'Vérifier le dernier lot',
            onDark: true, onTap: _verifying ? null : () => _verify(latest, webCheck: true)),
      ]),
      const SizedBox(height: 8),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final (k, l) in const [('all', 'Toutes'), ('verified', 'Vérifiées'), ('issues', 'À problème'),
          ('unverified', 'Non vérifiées'), ('fact', 'Faits'), ('forecast', 'Estim./prévisions')])
          Padding(padding: const EdgeInsets.only(right: 6),
            child: _Chip(label: l, selected: _claimFilter == k, onTap: () => setState(() => _claimFilter = k))),
      ])),
      const SizedBox(height: 10),
      if (shown.isEmpty)
        EmptyGlass(icon: Icons.fact_check_outlined, title: 'Aucune affirmation',
          subtitle: 'Les recherches produisent des affirmations reliées à leurs preuves (S1, S2…).',
          actionLabel: 'Rechercher', onAction: () => _goSearch())
      else
        for (final (run, c) in shown)
          _ClaimTile(
            claim: c,
            sourceOf: (id) => ResearchSpec.tryFrom(run.resultJson)?.sourceById(id),
            onSource: _openUrl,
            onVerify: _verifying ? null : () => _verify(run, only: c),
            onValidate: c.validated ? null : () => _validate(run, c),
          ),
    ]);
  }

  // ═══════════ ONGLET 5 : INTELLIGENCE ═══════════
  Widget _intelligence(List<(ProjectAnalysis, ResearchSpec)> specs) {
    final comp = <RCompetitor>[for (final (_, s) in specs) ...s.competitors];
    final reg = <RRegulation>[for (final (_, s) in specs) ...s.regulatory];
    final trends = <RTrend>[for (final (_, s) in specs) ...s.trends];
    return DefaultTabController(length: 3, child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start,
          labelColor: SonaGlass.deep, unselectedLabelColor: SonaGlass.soft,
          indicatorColor: SonaGlass.deep,
          labelStyle: SonaGlass.label(size: 11.5, w: FontWeight.w800),
          unselectedLabelStyle: SonaGlass.label(size: 11.5),
          tabs: [Tab(text: 'Concurrence (${comp.length})'), Tab(text: 'Réglementaire (${reg.length})'), Tab(text: 'Tendances (${trends.length})')]),
      ),
      Expanded(child: TabBarView(children: [
        _page([
          if (comp.isEmpty)
            EmptyGlass(icon: Icons.groups_outlined, title: 'Aucune matrice concurrentielle',
              subtitle: 'Lancez une recherche dimension « Concurrents ».',
              actionLabel: 'Lancer', onAction: () => _goSearch(dim: _Dim.competitor))
          else
            GlassCard(padding: const EdgeInsets.all(10), child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingTextStyle: SonaGlass.label(size: 10.5, c: SonaGlass.deep, w: FontWeight.w800),
                dataTextStyle: SonaGlass.body(size: 10.5, c: SonaGlass.ink),
                columns: const [
                  DataColumn(label: Text('Concurrent')), DataColumn(label: Text('Prix')),
                  DataColumn(label: Text('Produit')), DataColumn(label: Text('Clients')),
                  DataColumn(label: Text('Positionnement')), DataColumn(label: Text('PDM est.')),
                  DataColumn(label: Text('Forces')), DataColumn(label: Text('Faiblesses')),
                ],
                rows: [
                  for (final c in comp)
                    DataRow(cells: [
                      DataCell(Text(c.name)), DataCell(Text(c.price.isEmpty ? '—' : c.price)),
                      DataCell(SizedBox(width: 140, child: Text(c.product, maxLines: 3))),
                      DataCell(SizedBox(width: 120, child: Text(c.customers, maxLines: 3))),
                      DataCell(SizedBox(width: 140, child: Text(c.positioning, maxLines: 3))),
                      DataCell(Text(c.shareEst.isEmpty ? '—' : c.shareEst)),
                      DataCell(SizedBox(width: 160, child: Text(c.strengths.join('; '), maxLines: 4))),
                      DataCell(SizedBox(width: 160, child: Text(c.weaknesses.join('; '), maxLines: 4))),
                    ]),
                ],
              ),
            )),
          if (comp.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6),
              child: Text('PDM = estimation, jamais un fait audité. Sources : voir onglet Sources.',
                style: SonaGlass.body(size: 10))),
        ]),
        _page([
          if (reg.isEmpty)
            EmptyGlass(icon: Icons.gavel_outlined, title: 'Aucune veille réglementaire',
              subtitle: 'Lancez une recherche dimension « Réglementation » (pays + secteur).',
              actionLabel: 'Lancer', onAction: () => _goSearch(dim: _Dim.regulatory))
          else
            for (final r in reg)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  tint: r.impact == 'high' ? SonaGlass.warn : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      _Badge(label: r.category.toUpperCase(), color: SonaGlass.deep),
                      const SizedBox(width: 6),
                      _Badge(label: 'impact ${r.impact}', color: r.impact == 'high' ? SonaGlass.danger : SonaGlass.warn),
                      const Spacer(),
                      if (r.effectiveDate.isNotEmpty)
                        Text('Effet : ${r.effectiveDate}', style: SonaGlass.body(size: 10)),
                    ]),
                    const SizedBox(height: 6),
                    Text(r.title, style: SonaGlass.display(size: 13)),
                    const SizedBox(height: 4),
                    Text('${r.country.isNotEmpty ? '${r.country} · ' : ''}${r.summary}',
                      style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4)),
                    if (r.evidence.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 6),
                        child: Text('Preuves : ${r.evidence.join(", ")}', style: SonaGlass.label(size: 10, c: SonaGlass.blue))),
                  ]),
                ),
              ),
        ]),
        _page([
          if (trends.isEmpty)
            EmptyGlass(icon: Icons.insights_outlined, title: 'Aucune tendance',
              subtitle: 'Lancez une recherche dimension « Tendances ». Chaque prévision est étiquetée.',
              actionLabel: 'Lancer', onAction: () => _goSearch(dim: _Dim.trends))
          else
            for (final t in trends)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                child: GlassCard(child: Row(children: [
                  Icon(t.direction == 'up' ? Icons.trending_up_rounded
                      : t.direction == 'down' ? Icons.trending_down_rounded : Icons.trending_flat_rounded,
                    size: 22, color: t.direction == 'up' ? SonaGlass.success
                      : t.direction == 'down' ? SonaGlass.danger : SonaGlass.soft),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.label, style: SonaGlass.display(size: 12.5)),
                    Text('${t.value.isNotEmpty ? '${t.value} ${t.unit} · ' : ''}${t.horizon}',
                      style: SonaGlass.body(size: 10.5)),
                  ])),
                  _Badge(label: t.kind == 'fact' ? 'FAIT' : 'PRÉVISION',
                    color: t.kind == 'fact' ? SonaGlass.success : SonaGlass.gold),
                ])),
              ),
        ]),
      ])),
    ]));
  }

  // ═══════════ ONGLET 6 : RAPPORTS ═══════════
  Widget _reports(List<ProjectAnalysis> runs, List<(ProjectAnalysis, ResearchSpec)> specs) {
    final completed = specs;
    final selected = completed.where((s) => _selected.contains(s.$1.id)).toList();
    final md = _aiReport?.toMarkdown() ?? _reportMd ?? _localReport(selected);
    return _page([
      SectionTitle(icon: Icons.picture_as_pdf_rounded, title: 'Rapports & Export'),
      const SizedBox(height: 8),
      if (completed.isEmpty)
        EmptyGlass(icon: Icons.description_outlined, title: 'Rien à exporter',
          subtitle: 'Terminez au moins une recherche pour construire un rapport.',
          actionLabel: 'Rechercher', onAction: () => _goSearch())
      else ...[
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sélection des recherches (${selected.length})', style: SonaGlass.display(size: 13)),
          for (final (r, s) in completed.take(10))
            CheckboxListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              activeColor: SonaGlass.deep,
              value: _selected.contains(r.id),
              title: Text(r.title ?? 'Recherche', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaGlass.body(size: 12, c: SonaGlass.ink)),
              subtitle: Text('${s.claims.length} affirmations · ${s.sources.length} sources',
                style: SonaGlass.body(size: 10)),
              onChanged: (v) => setState(() {
                if (v == true) { _selected.add(r.id); } else { _selected.remove(r.id); }
                _reportMd = null; _aiReport = null;
              }),
            ),
        ])),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: GlassButton(label: 'Construire le rapport', icon: Icons.build_rounded,
            expanded: true, onTap: selected.isEmpty ? null : () => setState(() { _aiReport = null; _reportMd = _localReport(selected); }))),
          const SizedBox(width: 8),
          Expanded(child: GlassButton(
            label: _reportBusy ? 'Synthèse…' : 'Synthèse IA', icon: Icons.auto_awesome_rounded,
            primary: false, expanded: true,
            onTap: selected.isEmpty || _reportBusy ? null : () => _synthesize(selected))),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onDark: true,
            onTap: md == null ? null : () => _exportPdf(md, selected)),
          GlassChip(icon: Icons.table_chart_rounded, label: 'CSV (Excel)',
            onTap: selected.isEmpty ? null : () => _exportCsv(selected)),
          GlassChip(icon: Icons.description_rounded, label: 'Word (.doc)',
            onTap: md == null ? null : () => _exportDoc(md)),
          GlassChip(icon: Icons.data_object_rounded, label: 'JSON',
            onTap: selected.isEmpty ? null : () => _exportJson(selected)),
        ]),
        if (md != null) ...[
          const SizedBox(height: 12),
          GlassCard(child: MarkdownBody(data: md, selectable: true, shrinkWrap: true,
            styleSheet: MarkdownStyleSheet(
              p: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.5),
              h1: SonaGlass.display(size: 17, c: SonaGlass.deep),
              h2: SonaGlass.display(size: 14),
              listBullet: SonaGlass.body(size: 12, c: SonaGlass.deep),
              strong: SonaGlass.body(size: 12, c: SonaGlass.ink, w: FontWeight.w700),
            ))),
        ],
        const SizedBox(height: 8),
        Text('Word : export .doc compatible (HTML). PDF : méthodologie + sources + conclusions incluses.',
          style: SonaGlass.body(size: 10)),
      ],
    ]);
  }

  String? _localReport(List<(ProjectAnalysis, ResearchSpec)> sel) {
    if (sel.isEmpty) return null;
    final b = StringBuffer('# Rapport de recherche — ${widget.projectCode}\n\n'
        '## Méthodologie\nRecherches web sourcées (Tavily), synthèse IA structurée, '
        'vérification des affirmations par preuves. ${sel.length} recherche(s) agrégée(s) '
        'le ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}. '
        'Distinction stricte : fait / estimation / prévision / hypothèse.\n');
    for (final (r, s) in sel) {
      b.writeln('\n---\n\n# ${r.title ?? 'Recherche'}\n');
      b.writeln(s.toMarkdown());
    }
    return b.toString();
  }

  Future<void> _synthesize(List<(ProjectAnalysis, ResearchSpec)> sel) async {
    setState(() => _reportBusy = true);
    try {
      final digest = {
        'project': widget.projectCode,
        'runs': [
          for (final (r, s) in sel)
            {
              'title': r.title, 'dimension': r.resultJson?['dimension'], 'country': r.resultJson?['country'],
              'date': r.createdAt?.toIso8601String(), 'summary': s.summary,
              'claims': [for (final c in s.claims.take(10)) c.toMap()],
              'sources': [for (final x in s.sources) {'id': x.id, 'title': x.title, 'url': x.url, 'reliability': x.reliability}],
              'gaps': s.gaps,
            },
        ],
      };
      final res = await ref.read(researchServiceProvider).synthesize(digest: digest);
      final rep = ResearchReport.tryFrom(res.report);
      if (!res.success || rep == null) { _toast(res.error ?? 'Synthèse impossible.', error: true); return; }
      setState(() { _aiReport = rep; _reportMd = null; });
      _toast('Rapport IA généré (${res.provider}).');
    } catch (e) { _toast('$e', error: true); }
    finally { if (mounted) setState(() => _reportBusy = false); }
  }

  Future<void> _exportPdf(String md, List<(ProjectAnalysis, ResearchSpec)> sel) async {
    _toast('Préparation du PDF…');
    try {
      pw.Font reg, bold;
      var latin = false;
      try { reg = await PdfGoogleFonts.notoSansRegular(); bold = await PdfGoogleFonts.notoSansBold(); }
      catch (_) { reg = pw.Font.helvetica(); bold = pw.Font.helveticaBold(); latin = true; }
      String clean(String s) {
        var t = s.replaceAll('’', "'").replaceAll('“', '"').replaceAll('”', '"')
          .replaceAll('–', '-').replaceAll('—', '-').replaceAll('…', '...')
          .replaceAll('**', '').replaceAll('`', '');
        if (latin) t = t.replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '');
        return t;
      }
      final blocks = <pw.Widget>[];
      for (final raw in md.split('\n')) {
        final t = clean(raw.trim());
        if (t.isEmpty) { blocks.add(pw.SizedBox(height: 4)); }
        else if (t.startsWith('# ')) { blocks.add(pw.Header(level: 0, child: pw.Text(t.substring(2), style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold)))); }
        else if (t.startsWith('## ')) { blocks.add(pw.Header(level: 1, child: pw.Text(t.substring(3), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)))); }
        else if (t == '---') { blocks.add(pw.Divider()); }
        else if (t.startsWith('- ')) { blocks.add(pw.Padding(padding: const pw.EdgeInsets.only(left: 10, bottom: 2), child: pw.Paragraph(text: '•  ${t.substring(2)}', margin: pw.EdgeInsets.zero))); }
        else { blocks.add(pw.Paragraph(text: t, margin: const pw.EdgeInsets.only(bottom: 3))); }
      }
      final refs = <RSource>[];
      final seen = <String>{};
      for (final (_, s) in sel) {
        for (final x in s.sources) { if (seen.add(_normUrl(x.url))) refs.add(x); }
      }
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold),
        title: 'Research Report', author: 'SONA S.I — thix_research');
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.fromLTRB(36, 30, 36, 30),
        footer: (ctx) => pw.Text('SONA S.I · Research & Intelligence Center · ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())} · p.${ctx.pageNumber}',
          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
        build: (_) => [
          ...blocks,
          if (refs.isNotEmpty) ...[
            pw.Header(level: 1, child: pw.Text('Références (${refs.length})', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))),
            for (final x in refs)
              pw.Paragraph(text: clean('${x.id} · ${x.reference} (fiabilité ${(x.reliability * 100).round()} %)'),
                style: const pw.TextStyle(fontSize: 8.5), margin: const pw.EdgeInsets.only(bottom: 3)),
          ],
        ],
      ));
      await Printing.sharePdf(bytes: await doc.save(),
        filename: 'research_${widget.projectCode}_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf');
    } catch (e) { _toast('Export PDF impossible : $e', error: true); }
  }

  Future<void> _exportCsv(List<(ProjectAnalysis, ResearchSpec)> sel) async {
    try {
      final rows = <List<dynamic>>[
        ['type', 'recherche', 'id', 'contenu', 'kind', 'statut', 'confiance', 'preuves', 'url', 'organisme', 'publie_le', 'consulte_le', 'fiabilite'],
        for (final (r, s) in sel) ...[
          for (final c in s.claims)
            ['claim', r.title ?? '', c.id, c.text, c.kind, c.status, c.confidence, c.evidence.join(' '), '', '', '', '', ''],
          for (final x in s.sources)
            ['source', r.title ?? '', x.id, x.title, '', '', '', '', x.url, x.publisher,
              x.publishedAt?.toIso8601String() ?? '', x.accessedAt?.toIso8601String() ?? '', x.reliability],
          for (final c in s.competitors)
            ['competitor', r.title ?? '', '', c.name, c.price, c.positioning, '', c.evidence.join(' '), '', '', '', '', ''],
        ],
      ];
      final csv = const ListToCsvConverter().convert(rows);
      await Share.shareXFiles([XFile.fromData(Uint8List.fromList(utf8.encode(csv)),
        name: 'research_${widget.projectCode}.csv', mimeType: 'text/csv')]);
    } catch (e) { _toast('Export CSV impossible : $e', error: true); }
  }

  Future<void> _exportDoc(String md) async {
    try {
      final body = md.split('\n').map((l) {
        final t = l.trim();
        if (t.startsWith('# ')) return '<h1>${t.substring(2)}</h1>';
        if (t.startsWith('## ')) return '<h2>${t.substring(3)}</h2>';
        if (t.startsWith('- ')) return '<li>${t.substring(2)}</li>';
        if (t == '---') return '<hr/>';
        if (t.isEmpty) return '';
        return '<p>$t</p>';
      }).join('\n');
      final html = '<html><head><meta charset="utf-8"><style>body{font-family:Calibri,Arial;font-size:11pt}'
          'h1{color:#153B65}h2{color:#477DAF}</style></head><body>$body</body></html>';
      await Share.shareXFiles([XFile.fromData(Uint8List.fromList(utf8.encode(html)),
        name: 'research_${widget.projectCode}.doc', mimeType: 'application/msword')]);
    } catch (e) { _toast('Export Word impossible : $e', error: true); }
  }

  Future<void> _exportJson(List<(ProjectAnalysis, ResearchSpec)> sel) async {
    try {
      final data = jsonEncode({
        'project': widget.projectCode, 'exported_at': DateTime.now().toIso8601String(),
        'runs': [for (final (r, s) in sel) {'title': r.title, 'result': r.resultJson, 'spec': s.toMap()}],
        if (_aiReport != null) 'ai_report': {'title': _aiReport!.title, 'markdown': _aiReport!.toMarkdown()},
      });
      await Share.shareXFiles([XFile.fromData(Uint8List.fromList(utf8.encode(data)),
        name: 'research_${widget.projectCode}.json', mimeType: 'application/json')]);
    } catch (e) { _toast('Export JSON impossible : $e', error: true); }
  }
}

// ═══════════════════════════ WIDGETS PRIVÉS ═══════════════════════════
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap, this.icon});
  final String label; final bool selected; final VoidCallback onTap; final IconData? icon;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? SonaGlass.deep : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: selected ? Colors.white : SonaGlass.deep), const SizedBox(width: 4)],
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: SonaGlass.label(size: 11, c: selected ? Colors.white : SonaGlass.deep,
              w: selected ? FontWeight.w800 : FontWeight.w600))),
      ]),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(7)),
    child: Text(label, style: SonaGlass.label(size: 9, c: color, w: FontWeight.w800)),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});
  final String value, label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(SonaGlass.rSm),
      border: Border.all(color: color.withValues(alpha: 0.22))),
    child: Column(children: [
      Text(value, style: SonaGlass.display(size: 15, c: color)),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 9)),
    ]),
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.hint, this.icon, this.onSubmit});
  final TextEditingController controller; final String hint;
  final IconData? icon; final ValueChanged<String>? onSubmit;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.line)),
    child: TextField(
      controller: controller, onSubmitted: onSubmit,
      onChanged: onSubmit == null ? (_) {} : null,
      style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
      decoration: InputDecoration(
        icon: icon == null ? null : Icon(icon, size: 16, color: SonaGlass.soft),
        hintText: hint, hintStyle: SonaGlass.body(size: 12),
        border: InputBorder.none, isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 12)),
    ),
  );
}

class _Country extends StatelessWidget {
  const _Country({required this.value, required this.onChanged});
  final String value; final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(SonaGlass.rSm), border: Border.all(color: SonaGlass.line)),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value, isDense: true,
        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: SonaGlass.soft),
        style: SonaGlass.label(size: 11.5, c: SonaGlass.ink),
        borderRadius: BorderRadius.circular(SonaGlass.rSm),
        items: [for (final v in _countries) DropdownMenuItem(value: v, child: Text(v))],
        onChanged: onChanged,
      ),
    ),
  );
}

class _RunCard extends StatelessWidget {
  const _RunCard({required this.analysis, required this.error, required this.isActive,
    required this.onOpen, required this.onRetry, required this.onDelete, required this.onCancel});
  final ProjectAnalysis analysis; final String? error; final bool isActive;
  final VoidCallback onOpen, onRetry, onDelete, onCancel;
  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final spec = ResearchSpec.tryFrom(a.resultJson);
    final dim = _Dim.values.firstWhere((d) => d.key == a.resultJson?['dimension'], orElse: () => _Dim.market);
    final (label, color) = a.isRunning ? ('En cours', SonaGlass.blue)
        : a.isFailed ? ('Échec', SonaGlass.danger)
        : a.status == AnalysisStatus.cancelled ? ('Annulée', SonaGlass.soft)
        : ('Terminée', SonaGlass.success);
    return GlassCard(
      tint: a.isFailed ? SonaGlass.danger : (a.isRunning ? SonaGlass.blue : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(dim.icon, size: 16, color: SonaGlass.deep),
          const SizedBox(width: 8),
          Expanded(child: Text(a.title ?? 'Recherche', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: SonaGlass.display(size: 13))),
          _Badge(label: label, color: color),
        ]),
        if (a.createdAt != null)
          Padding(padding: const EdgeInsets.only(top: 3),
            child: Text(_ago(a.createdAt!), style: SonaGlass.body(size: 9.5))),
        if (a.isRunning) ...[
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(minHeight: 4, color: SonaGlass.blue, backgroundColor: SonaGlass.line)),
          if (isActive)
            Align(alignment: Alignment.centerRight,
              child: GlassChip(icon: Icons.close_rounded, label: 'Annuler', onTap: onCancel)),
        ] else if (a.isFailed) ...[
          const SizedBox(height: 6),
          Text(error ?? 'La recherche a échoué.', maxLines: 2, overflow: TextOverflow.ellipsis,
            style: SonaGlass.body(size: 11.5, c: SonaGlass.danger)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            GlassChip(icon: Icons.refresh_rounded, label: 'Réessayer', onDark: true, onTap: onRetry),
            GlassChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: onDelete),
          ]),
        ] else ...[
          if (spec != null)
            Padding(padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                _Badge(label: '${spec.sources.length} sources', color: SonaGlass.blue),
                _Badge(label: '${spec.claims.length} affirmations', color: SonaGlass.deep),
                _Badge(label: '${spec.claims.where((c) => c.status == 'verified').length} vérifiées', color: SonaGlass.success),
                if (spec.competitors.isNotEmpty) _Badge(label: '${spec.competitors.length} concurrents', color: SonaGlass.gold),
                if (spec.regulatory.isNotEmpty) _Badge(label: '${spec.regulatory.length} réglementations', color: SonaGlass.warn),
              ])),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            GlassChip(icon: Icons.open_in_new_rounded, label: 'Ouvrir', onDark: true, onTap: onOpen),
            GlassChip(icon: Icons.refresh_rounded, label: 'Relancer', onTap: onRetry),
            GlassChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: onDelete),
          ]),
        ],
      ]),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.source, required this.usedBy, required this.onOpen});
  final RSource source; final int usedBy; final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final s = source;
    final (typeLabel, typeColor) = switch (s.type) {
      'official' => ('Officielle', SonaGlass.success),
      'academic' => ('Académique', SonaGlass.deep),
      'media' => ('Média', SonaGlass.blue),
      'memory' => ('Mémoire', SonaGlass.gold),
      _ => ('Web', SonaGlass.soft),
    };
    final relColor = s.reliability >= 0.8 ? SonaGlass.success : s.reliability >= 0.6 ? SonaGlass.warn : SonaGlass.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: GlassCard(padding: const EdgeInsets.all(12), onTap: onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Badge(label: typeLabel, color: typeColor),
            const SizedBox(width: 6),
            _Badge(label: '${(s.reliability * 100).round()} %', color: relColor),
            if (usedBy > 0) ...[const SizedBox(width: 6), _Badge(label: '$usedBy preuve(s)', color: SonaGlass.deep)],
            const Spacer(),
            const Icon(Icons.open_in_new_rounded, size: 14, color: SonaGlass.blue),
          ]),
          const SizedBox(height: 6),
          Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 12.5)),
          const SizedBox(height: 3),
          Text([
            if (s.author.isNotEmpty) s.author,
            if (s.publisher.isNotEmpty) s.publisher,
            if (s.country.isNotEmpty) s.country,
          ].join(' · '), style: SonaGlass.body(size: 10.5)),
          const SizedBox(height: 3),
          Text('Publié : ${s.publishedAt == null ? "—" : DateFormat('dd/MM/yyyy').format(s.publishedAt!)}'
              ' · Consulté : ${s.accessedAt == null ? "—" : DateFormat('dd/MM/yyyy').format(s.accessedAt!)}',
            style: SonaGlass.body(size: 9.5)),
          const SizedBox(height: 3),
          Text(s.url, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10, c: SonaGlass.blue)),
        ])),
    );
  }
}

class _ClaimTile extends StatelessWidget {
  const _ClaimTile({required this.claim, required this.sourceOf, required this.onSource,
    required this.onVerify, required this.onValidate});
  final RClaim claim; final RSource? Function(String) sourceOf;
  final ValueChanged<String> onSource; final VoidCallback? onVerify, onValidate;
  @override
  Widget build(BuildContext context) {
    final c = claim;
    final (kindLabel, kindColor) = _kindMeta(c.kind);
    final (stLabel, stColor, stIcon) = _statusMeta(c.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        tint: c.status == 'contradicted' ? SonaGlass.danger : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Badge(label: kindLabel, color: kindColor),
            const SizedBox(width: 6),
            Icon(stIcon, size: 13, color: stColor),
            const SizedBox(width: 3),
            Text(stLabel, style: SonaGlass.label(size: 9.5, c: stColor, w: FontWeight.w800)),
            if (c.validated) ...[const SizedBox(width: 6), const Icon(Icons.bookmark_added_rounded, size: 13, color: SonaGlass.gold)],
            const Spacer(),
            Text('${(c.confidence * 100).round()} %', style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
          ]),
          const SizedBox(height: 6),
          Text(c.text, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45)),
          if (c.note.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4),
              child: Text(c.note, style: SonaGlass.body(size: 10.5))),
          if (c.evidence.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 5, runSpacing: 5, children: [
              for (final e in c.evidence)
                GestureDetector(
                  onTap: () { final s = sourceOf(e); if (s != null) onSource(s.url); },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: SonaGlass.blue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: SonaGlass.blue.withValues(alpha: 0.3))),
                    child: Text(e, style: SonaGlass.label(size: 9.5, c: SonaGlass.blue, w: FontWeight.w800)),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            GlassChip(icon: Icons.fact_check_rounded, label: 'Vérifier', onTap: onVerify),
            GlassChip(icon: Icons.bookmark_add_rounded, label: c.validated ? 'En mémoire' : 'Valider en mémoire',
              onDark: !c.validated, onTap: onValidate),
          ]),
        ]),
      ),
    );
  }
}

class _RunSheet extends StatelessWidget {
  const _RunSheet({required this.analysis, required this.onVerify, required this.onRegenerate,
    required this.onExport, required this.onSource, required this.onValidate, required this.validating});
  final ProjectAnalysis analysis;
  final void Function(bool web) onVerify;
  final VoidCallback onRegenerate, onExport;
  final ValueChanged<String> onSource;
  final ValueChanged<RClaim> onValidate;
  final bool validating;
  @override
  Widget build(BuildContext context) {
    final spec = ResearchSpec.tryFrom(analysis.resultJson);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.88,
      decoration: const BoxDecoration(color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: SonaGlass.line))),
      child: Column(children: [
        const SizedBox(height: 10),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(children: [
            Expanded(child: Text(analysis.title ?? 'Recherche', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.display(size: 15))),
            GlassIconButton(icon: Icons.close_rounded, label: 'Fermer', onTap: () => Navigator.pop(context)),
          ]),
        ),
        Expanded(child: spec == null
          ? const Center(child: EmptyGlass(icon: Icons.hourglass_empty_rounded, title: 'Pas encore de résultat',
              subtitle: 'La recherche est en cours ou a échoué.'))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
              Text(spec.summary, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.5)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                GlassChip(icon: Icons.fact_check_rounded, label: validating ? 'Vérification…' : 'Vérifier tout',
                  onDark: true, onTap: validating ? null : () => onVerify(false)),
                GlassChip(icon: Icons.travel_explore_rounded, label: 'Vérifier + web',
                  onTap: validating ? null : () => onVerify(true)),
                GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'Exporter', onTap: onExport),
                GlassChip(icon: Icons.refresh_rounded, label: 'Relancer', onTap: onRegenerate),
              ]),
              const SizedBox(height: 12),
              SectionTitle(icon: Icons.list_alt_rounded, title: 'Affirmations (${spec.claims.length})'),
              const SizedBox(height: 6),
              for (final c in spec.claims)
                _ClaimTile(claim: c, sourceOf: spec.sourceById, onSource: onSource,
                  onVerify: null, onValidate: c.validated ? null : () => onValidate(c)),
              if (spec.decision.isNotEmpty) ...[
                const SizedBox(height: 8),
                GlassCard(tint: SonaGlass.gold, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Décision recommandée', style: SonaGlass.display(size: 13)),
                  const SizedBox(height: 4),
                  Text(spec.decision, style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.45)),
                  if (spec.rationale.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(top: 4),
                      child: Text(spec.rationale, style: SonaGlass.body(size: 11))),
                ])),
              ],
              const SizedBox(height: 10),
              SectionTitle(icon: Icons.link_rounded, title: 'Sources (${spec.sources.length})'),
              const SizedBox(height: 6),
              for (final s in spec.sources)
                _SourceTile(source: s, usedBy: 0, onOpen: () => onSource(s.url)),
            ])),
      ]),
    );
  }
}
