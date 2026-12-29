import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/project_analysis.dart';
import '../models/regulatory_spec.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';

class RegResult {
  const RegResult({required this.success, this.spec, this.provider, this.model, this.error});
  final bool success; final Map<String, dynamic>? spec; final String? provider, model, error;
}

class RegulatoryService {
  RegulatoryService(this._client);
  final SupabaseClient _client;
  Future<RegResult> run(String action, {Map<String, dynamic>? digest, Map<String, dynamic>? inputs, Map<String, dynamic>? options}) async {
    try {
      final res = await _client.functions.invoke('thix_regulatory',
        body: {'action': action, 'digest': digest ?? {}, 'inputs': inputs ?? {}, 'options': options ?? {}});
      final d = res.data;
      if (res.status != 200 || d is! Map) return RegResult(success: false, error: 'HTTP ${res.status}');
      final m = Map<String, dynamic>.from(d);
      return RegResult(success: m['success'] == true,
        spec: m['spec'] is Map ? Map<String, dynamic>.from(m['spec']) : null,
        provider: m['provider']?.toString(), model: m['model']?.toString(), error: m['error']?.toString());
    } catch (e) {
      debugPrint('❌ Regulatory: $e');
      return RegResult(success: false, error: '$e');
    }
  }
}

final regulatoryServiceProvider = Provider<RegulatoryService>((ref) => RegulatoryService(ref.watch(supabaseClientProvider)));

class RegState {
  const RegState(this.scans, this.recordsRow);
  final List<ProjectAnalysis> scans;
  final ProjectAnalysis? recordsRow;
  ProjectAnalysis? get latestScan => scans.isEmpty ? null : scans.first;
  List<RegRecord> get records {
    final raw = recordsRow?.resultJson?['records'];
    return [for (final m in (raw is List ? raw : const []).whereType<Map>()) RegRecord.fromMap(m)];
  }
}

final regulatoryProvider = Provider<RegState>((ref) {
  final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
  final scans = <ProjectAnalysis>[]; ProjectAnalysis? records;
  for (final a in all) {
    if (a.type != 'regulatory') continue;
    if (a.resultJson?['kind'] == 'scan') scans.add(a);
    if (a.resultJson?['kind'] == 'records') {
      if (records == null || (a.createdAt ?? DateTime(2000)).isAfter(records.createdAt ?? DateTime(2000))) records = a;
    }
  }
  scans.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
  return RegState(scans, records);
});

class RegulatoryController {
  RegulatoryController(this.ref, this.projectCode, this._toast);
  final WidgetRef ref; final String projectCode;
  final void Function(String, {bool error}) _toast;
  final busy = ValueNotifier<String?>(null);
  bool _cancel = false; String? _activeId;
  bool get isBusy => busy.value != null;

  Future<T?> _guard<T>(String label, Future<T?> Function() fn) async {
    if (isBusy) return null;
    busy.value = label; _cancel = false;
    try { return await fn(); }
    catch (e) { _toast('Erreur : $e', error: true); return null; }
    finally { busy.value = null; _activeId = null; }
  }

  void cancel() {
    if (!isBusy || _activeId == null) return;
    _cancel = true;
    ref.read(analysisRepositoryProvider).updateStatus(_activeId!, 'cancelled')
        .catchError((_) {});
    _toast('Annulation demandée — résultat en cours ignoré.');
  }

  Map<String, dynamic> _digest() {
    final p = ref.read(activeProjectProvider).value;
    final mem = ref.read(projectMemoryProvider).value;
    return {
      'project': p == null ? null : {'name': p.name, 'sector': p.sector, 'country': p.country, 'city': p.city, 'summary': p.summary},
      'facts': [for (final f in (mem?.facts ?? const []).take(12))
        {'type': f.type, 'content': f.content, 'source': f.sourceUrl ?? f.sourceName, 'confidence': f.confidence}],
    };
  }

  Future<void> _save(ProjectAnalysis row, Map<String, dynamic> patch, String event) async {
    final r = Map<String, dynamic>.from(row.resultJson ?? {})..addAll(patch);
    final j = (r['journal'] is List ? List<dynamic>.from(r['journal']) : [])
      ..insert(0, {'at': DateTime.now().toIso8601String(), 'event': event});
    r['journal'] = j.take(30).toList();
    await ref.read(analysisRepositoryProvider).completeAnalysis(analysisId: row.id, result: r);
    await ref.read(analysesProvider.notifier).refresh();
  }

  // ── SCAN ──
  Future<void> startScan({required String jurisdiction, required String sector, required String activity}) =>
    _guard('Scan réglementaire (Tavily + IA)…', () async {
      final inputs = {'jurisdiction': jurisdiction, 'sector': sector, 'activity': activity};
      final row = await ref.read(analysisRepositoryProvider).startAnalysis(
        projectCode: projectCode, type: 'regulatory',
        title: 'Réglementation · $sector ($jurisdiction)',
        payload: {'engine': 'thix_regulatory', 'kind': 'scan', 'inputs': inputs});
      _activeId = row.id;
      await ref.read(analysesProvider.notifier).refresh();
      final t0 = DateTime.now();
      final res = await ref.read(regulatoryServiceProvider).run('scan', digest: _digest(), inputs: inputs);
      if (_cancel) { _toast('Scan annulé — résultat ignoré.'); return; }
      if (!res.success || res.spec == null) {
        await ref.read(analysisRepositoryProvider).failAnalysis(analysisId: row.id, error: res.error ?? 'Réponse vide');
        await ref.read(analysesProvider.notifier).refresh();
        _toast(res.error ?? 'Échec du scan', error: true); return;
      }
      final scan = RegScan.tryFrom({'kind': 'scan', 'spec': res.spec});
      final tasks = <Map<String, dynamic>>[];
      for (var i = 0; i < (scan?.obligations.length ?? 0); i++) {
        final o = scan!.obligations[i];
        tasks.add(RegTask(id: 'T${i + 1}', title: o.actionTitle.isNotEmpty ? o.actionTitle : o.title,
          authority: o.authority, priority: o.severity, obligation: o.id,
          documents: [for (final d in o.documents) RegDoc(d, false)]).toMap());
      }
      await _save(row, {
        'engine': 'thix_regulatory', 'kind': 'scan', 'inputs': inputs, 'spec': res.spec,
        'tasks': tasks, 'provider': res.provider, 'model': res.model,
        'stats': {'duration_ms': DateTime.now().difference(t0).inMilliseconds},
      }, 'Scan terminé (${res.provider}) — ${tasks.length} tâches générées');
      _toast('Scan terminé : ${scan?.obligations.length ?? 0} obligations, ${tasks.length} tâches.');
    });

  // ── TÂCHES ──
  Future<void> _mutateTasks(ProjectAnalysis row, List<RegTask> tasks, String event) =>
    _guard('Enregistrement…', () async {
      await _save(row, {'tasks': [for (final t in tasks) t.toMap()]}, event);
    });

  Future<void> setTaskStatus(ProjectAnalysis row, String id, String status) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    await _mutateTasks(row, [for (final t in scan.tasks) t.id == id ? t.copy(status: status) : t],
        'Tâche $id → $status');
  }

  Future<void> setTaskDue(ProjectAnalysis row, String id, DateTime? due) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    await _mutateTasks(row, [for (final t in scan.tasks) t.id == id ? t.copy(due: due, clearDue: due == null) : t],
        'Échéance $id : ${due ?? "retirée"}');
  }

  Future<void> toggleDoc(ProjectAnalysis row, String taskId, int idx) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    await _mutateTasks(row, [
      for (final t in scan.tasks)
        t.id == taskId ? t.copy(documents: [
          for (var i = 0; i < t.documents.length; i++)
            i == idx ? RegDoc(t.documents[i].label, !t.documents[i].done) : t.documents[i]]) : t,
    ], 'Document coché ($taskId)');
  }

  Future<void> addTask(ProjectAnalysis row, {required String title, String authority = '', DateTime? due, String priority = 'medium'}) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    final id = 'T${DateTime.now().millisecondsSinceEpoch % 1000000}';
    await _mutateTasks(row, [...scan.tasks, RegTask(id: id, title: title, authority: authority, due: due, priority: priority)],
        'Tâche manuelle ajoutée : $title');
  }

  Future<void> deleteTask(ProjectAnalysis row, String id) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    await _mutateTasks(row, scan.tasks.where((t) => t.id != id).toList(), 'Tâche supprimée : $id');
  }

  Future<void> regenerateTasks(ProjectAnalysis row) async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    final existing = scan.tasks.map((t) => t.obligation).toSet();
    final added = <RegTask>[];
    for (final o in scan.obligations) {
      if (existing.contains(o.id)) continue;
      added.add(RegTask(id: 'T${DateTime.now().millisecondsSinceEpoch % 1000000}${added.length}',
        title: o.actionTitle.isNotEmpty ? o.actionTitle : o.title, authority: o.authority,
        priority: o.severity, obligation: o.id, documents: [for (final d in o.documents) RegDoc(d, false)]));
    }
    if (added.isEmpty) { _toast('Toutes les obligations ont déjà une tâche.'); return; }
    await _mutateTasks(row, [...scan.tasks, ...added], '${added.length} tâche(s) régénérée(s)');
    _toast('${added.length} tâche(s) ajoutée(s).');
  }

  // ── RISQUES ──
  Future<void> runRisk(ProjectAnalysis row) => _guard('Évaluation des risques…', () async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    final st = ref.read(regulatoryProvider);
    final res = await ref.read(regulatoryServiceProvider).run('risk', digest: {
      ..._digest(),
      'obligations': [for (final o in scan.obligations) {'id': o.id, 'title': o.title, 'kind': o.kind, 'severity': o.severity, 'authority': o.authority}],
      'tasks': [for (final t in scan.tasks) {'title': t.title, 'status': t.status, 'due': t.due?.toIso8601String(), 'overdue': t.isOverdue}],
      'records': [for (final r in st.records) {'name': r.name, 'type': r.type, 'expires_at': r.expiresAt?.toIso8601String(), 'days_left': r.daysLeft}],
    });
    if (_cancel) return;
    if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
    await _save(row, {'risk': {...res.spec!, 'at': DateTime.now().toIso8601String()}},
        'Évaluation des risques (${res.provider})');
    _toast('Évaluation terminée.');
  });

  // ── VEILLE ──
  Future<void> runMonitor(ProjectAnalysis row, {int days = 30}) => _guard('Veille réglementaire ($days j)…', () async {
    final scan = RegScan.tryFrom(row.resultJson); if (scan == null) return;
    final inputs = Map<String, dynamic>.from(row.resultJson?['inputs'] ?? {});
    final res = await ref.read(regulatoryServiceProvider).run('monitor',
      inputs: inputs, options: {'days': days},
      digest: {'previous': {
        'obligations': [for (final o in scan.obligations) {'id': o.id, 'title': o.title}],
        'sources': [for (final s in scan.sources.take(8)) {'id': s.id, 'title': s.title, 'url': s.url}],
      }});
    if (_cancel) return;
    if (!res.success || res.spec == null) { _toast(res.error ?? 'Échec IA', error: true); return; }
    final monitors = [
      {'at': DateTime.now().toIso8601String(), 'days': days, ...res.spec!},
      ...(row.resultJson?['monitors'] is List ? row.resultJson!['monitors'] as List : const []),
    ].take(8).toList();
    await _save(row, {'monitors': monitors}, 'Veille $days j (${res.provider})');
    _toast('Veille terminée.');
  });

  // ── REGISTRE ──
  Future<ProjectAnalysis> _ensureRecords() async {
    final existing = ref.read(regulatoryProvider).recordsRow;
    if (existing != null) return existing;
    final row = await ref.read(analysisRepositoryProvider).startAnalysis(
      projectCode: projectCode, type: 'regulatory', title: 'Registre de conformité',
      payload: {'engine': 'thix_regulatory', 'kind': 'records'});
    await ref.read(analysesProvider.notifier).refresh();
    return row;
  }

  Future<void> saveRecord(RegRecord record, {String event = 'Registre mis à jour'}) =>
    _guard('Enregistrement…', () async {
      final row = await _ensureRecords();
      final current = [for (final m in (row.resultJson?['records'] is List ? row.resultJson!['records'] as List : const []).whereType<Map>()) RegRecord.fromMap(m)];
      final idx = current.indexWhere((r) => r.id == record.id);
      if (idx >= 0) { current[idx] = record; } else { current.add(record); }
      await _save(row, {'records': [for (final r in current) r.toMap()]}, event);
    });

  Future<void> deleteRecord(String id) => _guard('Suppression…', () async {
    final row = ref.read(regulatoryProvider).recordsRow; if (row == null) return;
    final current = ref.read(regulatoryProvider).records.where((r) => r.id != id).toList();
    await _save(row, {'records': [for (final r in current) r.toMap()]}, 'Document supprimé : $id');
  });
}
