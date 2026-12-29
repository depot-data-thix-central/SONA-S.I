// Contrôleur Business Studio : persistance thix_analyses + versions + journal.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/business_spec.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import 'business_studio_service.dart';

class StudioState {
  const StudioState(this.rows);
  final Map<String, ProjectAnalysis> rows; // kind → dernière ligne
  ProjectAnalysis? row(String kind) => rows[kind];
}

final businessStudioProvider = Provider<StudioState>((ref) {
  final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
  final map = <String, ProjectAnalysis>{};
  for (final a in all) {
    if (a.type != 'business_studio') continue;
    final k = a.resultJson?['kind']?.toString() ?? '';
    if (k.isEmpty) continue;
    final old = map[k];
    if (old == null || (a.createdAt ?? DateTime(2000)).isAfter(old.createdAt ?? DateTime(2000))) map[k] = a;
  }
  return StudioState(map);
});

class BusinessStudioController {
  BusinessStudioController(this.ref, this.projectCode, this._toast);
  final WidgetRef ref;
  final String projectCode;
  final void Function(String, {bool error}) _toast;
  final busy = ValueNotifier<String?>(null);

  bool get isBusy => busy.value != null;

  Future<T?> _guard<T>(String label, Future<T?> Function() fn) async {
    if (isBusy) return null;
    busy.value = label;
    try { return await fn(); }
    catch (e) { _toast('Erreur : $e', error: true); return null; }
    finally { busy.value = null; }
  }

  Future<ProjectAnalysis> _ensure(String kind, String title) async {
    final existing = ref.read(businessStudioProvider).row(kind);
    if (existing != null) return existing;
    final created = await ref.read(analysisRepositoryProvider).startAnalysis(
      projectCode: projectCode, type: 'business_studio', title: title,
      payload: {'engine': 'thix_business', 'kind': kind},
    );
    await ref.read(analysesProvider.notifier).refresh();
    return created;
  }

  Future<void> _save(ProjectAnalysis row, String kind, Map<String, dynamic> spec, String event,
      {Map<String, dynamic>? extra}) async {
    final r = Map<String, dynamic>.from(row.resultJson ?? {});
    final versions = (r['versions'] is List ? List<dynamic>.from(r['versions']) : [])
      ..insert(0, {'at': DateTime.now().toIso8601String(), 'spec': r['spec']});
    r['engine'] = 'thix_business';
    r['kind'] = kind;
    r['spec'] = spec;
    r['versions'] = versions.where((v) => v is Map && v['spec'] != null).take(5).toList();
    final j = (r['journal'] is List ? List<dynamic>.from(r['journal']) : [])
      ..insert(0, {'at': DateTime.now().toIso8601String(), 'event': event});
    r['journal'] = j.take(30).toList();
    if (extra != null) r.addAll(extra);
    await ref.read(analysisRepositoryProvider).completeAnalysis(analysisId: row.id, result: r);
    await ref.read(analysesProvider.notifier).refresh();
  }

  // ── Digest : mémoire + config + artefacts (borné) ──
  Map<String, dynamic> digest(Map<String, dynamic>? config) {
    final mem = ref.read(projectMemoryProvider).value;
    final st = ref.read(businessStudioProvider);
    final canvas = CanvasSpec.tryFrom(st.row('canvas')?.resultJson);
    final bp = BpSpec.tryFrom(st.row('bp')?.resultJson);
    final pitch = PitchSpec.tryFrom(st.row('pitch')?.resultJson);
    final fin = st.row('finance')?.resultJson?['spec'];
    return {
      'project_code': projectCode,
      if (config != null) 'config': config,
      'memory_context': mem == null ? null : {
        'problem': mem.context.problem, 'solution': mem.context.solution,
        'value_proposition': mem.context.valueProposition, 'target_customers': mem.context.targetCustomers,
      },
      'facts': [
        for (final f in (mem?.facts ?? const []).take(12))
          {'type': f.type, 'content': f.content, 'source': f.sourceUrl ?? f.sourceName, 'confidence': f.confidence},
      ],
      'open_questions': mem?.openQuestions.take(6).toList() ?? const [],
      'canvas': canvas == null ? null : {
        for (final e in canvas.blocks.entries)
          e.key: [for (final i in e.value.items) '${i.text} [${i.kind}]'],
      },
      'bp_sections': bp == null ? null : {
        for (final s in bp.sections) if (!s.isEmpty) s.key: s.body.substring(0, s.body.length > 600 ? 600 : s.body.length),
      },
      'finance_totals': fin is Map ? {
        'inputs': fin['inputs'],
        'realistic_year1_revenue': (fin['scenarios'] is List)
            ? (fin['scenarios'] as List).whereType<Map>()
                .firstWhere((s) => s['key'] == 'realistic', orElse: () => {})['year1_revenue']
            : null,
      } : null,
      'pitch_deck_titles': pitch?.deck.map((s) => s.title).toList(),
    };
  }

  // ── Canvas ──
  Future<void> generateCanvas(Map<String, dynamic>? config) => _guard('Génération du canvas…', () async {
        final row = await _ensure('canvas', 'Business Model Canvas');
        final res = await ref.read(businessStudioServiceProvider).run('canvas', digest(config));
        if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
        await _save(row, 'canvas', res.spec!, 'Canvas généré (${res.provider})');
        _toast('Canvas généré — blocs manquants signalés.');
      });

  Future<void> editCanvasBlock(String key, List<String> lines, Map<String, dynamic>? config) =>
      _guard('Enregistrement…', () async {
        final row = await _ensure('canvas', 'Business Model Canvas');
        final spec = CanvasSpec.tryFrom(row.resultJson) ??
            CanvasSpec(blocks: {for (final k in CanvasSpec.keys) k: const CanvasBlock([])});
        final blocks = Map<String, CanvasBlock>.from(spec.blocks);
        blocks[key] = CanvasBlock([for (final l in lines) if (l.trim().isNotEmpty) CanvasItem(l.trim(), 'declared')]);
        await _save(row, 'canvas',
            CanvasSpec(blocks: blocks, issues: spec.issues, recommendations: spec.recommendations).toMap(),
            'Bloc « ${CanvasSpec.labels[key]} » modifié (déclaré fondateur)');
      });

  // ── Business Plan ──
  Future<void> generateSection(String key, Map<String, dynamic>? config, {String? instruction}) =>
      _guard('Section « $key »…', () async {
        final row = await _ensure('bp', 'Business Plan Studio');
        final spec = BpSpec.tryFrom(row.resultJson) ?? BpSpec([
          for (final (k, t) in BpSpec.canonical) BpSection(key: k, title: t),
        ]);
        final target = spec.section(key);
        final d = digest(config)
          ..['section_key'] = key ..['section_title'] = target.title
          ..['current_body'] = target.body;
        final res = await ref.read(businessStudioServiceProvider)
            .run('section', d, instruction: instruction);
        final body = res.spec?['body_md']?.toString() ?? '';
        if (!res.success || body.trim().isEmpty) { _toast(res.error ?? 'Réponse vide', error: true); return; }
        final updated = BpSpec([
          for (final s in spec.sections)
            s.key == key ? s.withBody(body.trim(), instruction?.isNotEmpty == true ? 'Instruction : $instruction' : 'IA ${res.provider ?? ""}', prov: res.provider ?? '') : s,
        ]);
        await _save(row, 'bp', updated.toMap(), 'Section « ${target.title} » ${target.isEmpty ? "générée" : "régénérée"}');
        _toast('Section « ${target.title} » prête.');
      });

  Future<void> generateMissingSections(Map<String, dynamic>? config) async {
    final row = ref.read(businessStudioProvider).row('bp');
    final spec = BpSpec.tryFrom(row?.resultJson);
    final missing = [for (final (k, _) in BpSpec.canonical) if (spec?.section(k).isEmpty ?? true) k];
    if (missing.isEmpty) { _toast('Toutes les sections existent déjà.'); return; }
    for (final k in missing) {
      await generateSection(k, config);
      if (isBusy) break; // erreur ou annulation
    }
  }

  Future<void> editSection(String key, String body) => _guard('Enregistrement…', () async {
        final row = await _ensure('bp', 'Business Plan Studio');
        final spec = BpSpec.tryFrom(row.resultJson) ??
            BpSpec([for (final (k, t) in BpSpec.canonical) BpSection(key: k, title: t)]);
        final updated = BpSpec([
          for (final s in spec.sections) s.key == key ? s.withBody(body, 'Édition manuelle') : s,
        ]);
        await _save(row, 'bp', updated.toMap(), 'Section « $key » éditée manuellement');
      });

  Future<void> restoreVersion(String key, int idx) => _guard('Restauration…', () async {
        final row = ref.read(businessStudioProvider).row('bp');
        final spec = BpSpec.tryFrom(row?.resultJson);
        if (row == null || spec == null) return;
        final s = spec.section(key);
        if (idx >= s.versions.length) return;
        final v = s.versions[idx];
        final updated = BpSpec([
          for (final x in spec.sections) x.key == key ? x.withBody(v.body, 'Restauration (${v.note})') : x,
        ]);
        await _save(row, 'bp', updated.toMap(), 'Version restaurée : $key');
        _toast('Version restaurée.');
      });

  // ── Audit de cohérence (heuristique montants + IA) ──
  Future<void> runAudit(Map<String, dynamic>? config) => _guard('Contrôle de cohérence…', () async {
        final st = ref.read(businessStudioProvider);
        final bpRow = st.row('bp');
        final bp = BpSpec.tryFrom(bpRow?.resultJson);
        if (bpRow == null || bp == null) { _toast('Générez d’abord des sections du Business Plan.', error: true); return; }
        final issues = <CanvasIssue>[];
        // 1) Heuristique déterministe : BP/pitch vs plan financier.
        final finSpec = st.row('finance')?.resultJson?['spec'];
        final scenarios = (finSpec is Map && finSpec['scenarios'] is List)
            ? (finSpec['scenarios'] as List).whereType<Map>().map(FinanceScenario.fromMap).toList()
            : const <FinanceScenario>[];
        FinanceScenario? realistic;
        for (final s in scenarios) { if (s.key == 'realistic') realistic = s; }
        if (realistic != null && realistic.year1Revenue > 0) {
          final texts = '${bp.section('exec').body}\n${bp.section('finance').body}';
          for (final (v, raw) in FinanceEngine.extractMoney(texts)) {
            final ratio = v / realistic.year1Revenue;
            if (v >= 1000 && (ratio > 1.6 || ratio < 0.625)) {
              issues.add(CanvasIssue('blocker',
                  'Écart de revenus : $raw vs plan financier',
                  'Le BP mentionne $raw alors que le scénario réaliste du plan financier prévoit '
                  '${realistic.year1Revenue.toStringAsFixed(0)} ${finSpec?['inputs']?['currency'] ?? r'$'} de revenus sur 12 mois. '
                  'Alignez les deux avant de valider le dossier.',
                  fix: 'Corriger la section Finances/Résumé ou les hypothèses du plan financier.',
                  origin: 'heuristique', domain: 'finance'));
            }
          }
        }
        final target = config?['funding_target'];
        if (target is num && target > 0) {
          for (final (v, raw) in FinanceEngine.extractMoney(bp.toMarkdown())) {
            if (v >= 1000 && (v / target > 1.6 || v / target < 0.625) && v != target) {
              // Heuristique volontairement prudente : signalée en warning, pas blocker.
              issues.add(CanvasIssue('warning', 'Montant différent de la cible de financement ($raw)',
                  'La configuration fondateur vise ${target.toStringAsFixed(0)} ; le BP mentionne $raw. Vérifiez qu’il ne s’agit pas d’un autre poste.',
                  origin: 'heuristique', domain: 'bp'));
            }
          }
        }
        // 2) Audit sémantique IA.
        final res = await ref.read(businessStudioServiceProvider).run('audit', digest(config));
        if (res.success && res.spec != null) {
          final ai = CanvasSpec.tryFrom({'spec': {'blocks': {}, 'issues': res.spec!['issues']}});
          issues.addAll(ai?.issues ?? const []);
        } else {
          issues.add(CanvasIssue('info', 'Audit IA indisponible', res.error ?? '—', origin: 'system'));
        }
        final r = Map<String, dynamic>.from(bpRow.resultJson ?? {});
        r['audit'] = AuditResult(DateTime.now(), issues).toMap();
        await ref.read(analysisRepositoryProvider).completeAnalysis(analysisId: bpRow.id, result: r);
        await ref.read(analysesProvider.notifier).refresh();
        final blockers = issues.where((i) => i.severity == 'blocker').length;
        _toast(blockers > 0 ? '$blockers incohérence(s) bloquante(s) détectée(s).' : 'Audit terminé — aucun blocage.',
            error: blockers > 0);
      });

  // ── Pitch ──
  Future<void> generatePitch(Map<String, dynamic>? config) => _guard('Génération du pitch…', () async {
        final row = await _ensure('pitch', 'Pitch & Deck Studio');
        final res = await ref.read(businessStudioServiceProvider).run('pitch', digest(config));
        if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
        await _save(row, 'pitch', res.spec!, 'Pitch + deck générés (${res.provider})');
        _toast('Pitchs 30 s / 1 min / 3 min + deck prêts.');
      });

  Future<void> editSlide(int index, DeckSlide slide) => _guard('Enregistrement…', () async {
        final row = ref.read(businessStudioProvider).row('pitch');
        final spec = PitchSpec.tryFrom(row?.resultJson);
        if (row == null || spec == null || index >= spec.deck.length) return;
        final deck = [...spec.deck]..[index] = slide;
        await _save(row, 'pitch',
            PitchSpec(s30: spec.s30, s60: spec.s60, s180: spec.s180, deck: deck, qa: spec.qa).toMap(),
            'Slide « ${slide.title} » modifiée');
      });

  // ── Finances (calcul local, aucune IA) ──
  Future<void> saveFinance(FinanceInputs inputs) => _guard('Calcul & sauvegarde…', () async {
        final row = await _ensure('finance', 'Plan financier');
        final scenarios = FinanceEngine.compute(inputs);
        final r = Map<String, dynamic>.from(row.resultJson ?? {});
        final history = (r['inputs_history'] is List ? List<dynamic>.from(r['inputs_history']) : [])
          ..insert(0, {'at': DateTime.now().toIso8601String(), 'inputs': r['spec'] is Map ? (r['spec'] as Map)['inputs'] : null});
        await _save(row, 'finance', {
          'inputs': inputs.toMap(),
          'scenarios': [for (final s in scenarios) s.toMap()],
          'computed_at': DateTime.now().toIso8601String(),
        }, 'Plan financier recalculé (3 scénarios)', extra: {
          'inputs_history': history.where((h) => h is Map && h['inputs'] != null).take(8).toList(),
        });
        _toast('Plan financier calculé — prévisions, jamais des faits.');
      });

  // ── Readiness ──
  Future<void> runReadiness(Map<String, dynamic>? config) => _guard('Audit investisseur…', () async {
        final row = await _ensure('readiness', 'Investor Readiness');
        final res = await ref.read(businessStudioServiceProvider).run('readiness', digest(config));
        if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
        await _save(row, 'readiness', res.spec!, 'Audit investisseur (${res.provider})');
        _toast('Audit investisseur terminé.');
      });

  // ── Profil ──
  Future<void> generateProfile(Map<String, dynamic>? config, {String? callText}) =>
      _guard('Génération du profil…', () async {
        final row = await _ensure('profile', 'Company Profile & Funding');
        final res = await ref.read(businessStudioServiceProvider)
            .run('profile', digest(config), callText: callText);
        if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
        await _save(row, 'profile', res.spec!,
            callText?.isNotEmpty == true ? 'Profil adapté à un appel à projets' : 'Profil généré (${res.provider})');
        _toast('Company Profile prêt.');
      });
}
