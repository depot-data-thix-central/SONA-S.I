// Service + provider + contrôleur Document Intelligence.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/doc_intel.dart';
import '../models/document.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import 'copilot_execution_bridge.dart';

class DocIntelState {
  const DocIntelState(this.byDoc, this.qaRow);
  final Map<String, ProjectAnalysis> byDoc;
  final ProjectAnalysis? qaRow;
  ProjectAnalysis? rowFor(String docId) => byDoc[docId];
  List<DocQa> get qa => [
    for (final m in ((qaRow?.resultJson?['qa'] is List ? qaRow!.resultJson!['qa'] as List : const [])).whereType<Map>())
      DocQa.fromMap(m),
  ];
}

final docIntelProvider = Provider<DocIntelState>((ref) {
  final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
  final map = <String, ProjectAnalysis>{};
  ProjectAnalysis? qa;
  for (final a in all) {
    if (a.type != 'doc_intel') continue;
    final r = a.resultJson;
    if (r?['kind'] == 'extract') {
      final id = r?['document_id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final old = map[id];
      if (old == null || (a.createdAt ?? DateTime(2000)).isAfter(old.createdAt ?? DateTime(2000))) map[id] = a;
    } else if (r?['kind'] == 'qa') {
      if (qa == null || (a.createdAt ?? DateTime(2000)).isAfter(qa.createdAt ?? DateTime(2000))) qa = a;
    }
  }
  return DocIntelState(map, qa);
});

class DocumentIntelligenceService {
  DocumentIntelligenceService(this._client);
  final SupabaseClient _client;

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    final res = await _client.functions.invoke('thix_documents', body: body);
    final d = res.data;
    if (res.status != 200 || d is! Map) return {'success': false, 'error': 'HTTP ${res.status}'};
    return Map<String, dynamic>.from(d);
  }

  Future<Map<String, dynamic>> extract({required String documentId, required String fileName}) =>
      _invoke({'action': 'extract', 'document_id': documentId, 'file_name': fileName});

  Future<Map<String, dynamic>> ask({required String projectCode, required String question, String? documentId}) =>
      _invoke({'action': 'ask', 'project_code': projectCode, 'question': question,
        if (documentId != null) 'document_id': documentId});
}

final documentIntelligenceServiceProvider = Provider<DocumentIntelligenceService>(
    (ref) => DocumentIntelligenceService(ref.watch(supabaseClientProvider)));

class DocumentIntelController {
  DocumentIntelController(this.ref, this.projectCode, this._toast);
  final WidgetRef ref;
  final String projectCode;
  final void Function(String, {bool error}) _toast;
  final busy = ValueNotifier<String?>(null);
  bool _cancel = false;
  String? _activeId;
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
    ref.read(analysisRepositoryProvider).updateStatus(_activeId!, 'cancelled').catchError((_) {});
    _toast('Annulation demandée — résultat en cours ignoré.');
  }

  Future<void> _save(ProjectAnalysis row, Map<String, dynamic> patch, String event) async {
    final r = Map<String, dynamic>.from(row.resultJson ?? {})..addAll(patch);
    r['updated_at'] = DateTime.now().toIso8601String();
    final j = (r['journal'] is List ? List<dynamic>.from(r['journal']) : [])
      ..insert(0, {'at': DateTime.now().toIso8601String(), 'event': event});
    r['journal'] = j.take(20).toList();
    await ref.read(analysisRepositoryProvider).completeAnalysis(analysisId: row.id, result: r);
    await ref.read(analysesProvider.notifier).refresh();
  }

  // ── Extraction IA d'un document ──
  Future<void> extract(ProjectDocument doc) => _guard('Analyse de « ${doc.fileName} »…', () async {
    final existing = ref.read(docIntelProvider).rowFor(doc.id);
    final row = existing ?? await ref.read(analysisRepositoryProvider).startAnalysis(
      projectCode: projectCode, type: 'doc_intel',
      title: 'Intelligence · ${doc.fileName}',
      payload: {'engine': 'thix_documents', 'kind': 'extract',
        'document_id': doc.id, 'file_name': doc.fileName},
    );
    _activeId = row.id;
    await ref.read(analysesProvider.notifier).refresh();
    final res = await ref.read(documentIntelligenceServiceProvider)
        .extract(documentId: doc.id, fileName: doc.fileName);
    if (_cancel) { _toast('Analyse annulée — résultat ignoré.'); return; }
    if (res['success'] != true || res['spec'] is! Map) {
      final err = res['error']?.toString() ?? 'Réponse vide';
      await ref.read(analysisRepositoryProvider).failAnalysis(analysisId: row.id, error: err);
      await ref.read(analysesProvider.notifier).refresh();
      _toast(err, error: true); return;
    }
    await _save(row, {
      'engine': 'thix_documents', 'kind': 'extract',
      'document_id': doc.id, 'file_name': doc.fileName,
      'spec': res['spec'], 'chunks': res['chunks'] ?? [],
      'provider': res['provider'], 'model': res['model'],
      if (res['usage'] != null) 'usage': res['usage'],
    }, 'Extraction IA (${res['provider']})');
    _toast('Document analysé — faits, obligations, risques extraits.');
  });

  // ── Valider un fait → Mémoire projet (provenance = fichier) ──
  Future<void> validateFact(ProjectAnalysis row, DocIntel intel, DocFact fact) =>
    _guard('Enregistrement…', () async {
      await ref.read(projectMemoryProvider.notifier).addFact(
        type: fact.kind == 'fact' ? 'fact' : fact.kind == 'estimation' ? 'estimation' : 'hypothesis',
        content: '【DOC: ${intel.fileName}】 ${fact.text}',
        sourceName: intel.fileName,
        confidence: fact.confidence,
      );
      final sp = Map<String, dynamic>.from(row.resultJson?['spec'] ?? {});
      sp['facts'] = [
        for (final f in intel.facts)
          f.id == fact.id ? (f.toMap()..['validated'] = true) : f.toMap(),
      ];
      await _save(row, {'spec': sp}, 'Fait validé en mémoire : ${fact.id}');
      _toast('Fait ajouté à la Mémoire projet (source : ${intel.fileName}).');
    });

  // ── Obligations → Exécution (vraies tâches) et/ou Mémoire ──
  Future<void> pushObligations(ProjectAnalysis row, DocIntel intel,
      {required String dest, List<int>? indexes}) => _guard('Création des tâches…', () async {
    final obs = [
      for (var i = 0; i < intel.obligations.length; i++)
        if (indexes == null || indexes.contains(i)) intel.obligations[i],
    ];
    if (obs.isEmpty) return;
    final actions = [
      for (final o in obs) {
        'title': o.title,
        'category': 'Légal',
        'priority': o.severity == 'high' ? 'high' : 'medium',
        'due_hint': o.dueText,
        'rationale': 'Obligation extraite de « ${intel.fileName} »'
            '${o.party.isNotEmpty ? ' — partie : ${o.party}' : ''}. À confirmer.',
      },
    ];
    if (dest == 'execution' || dest == 'both') {
      final r = await CopilotExecutionBridge(ref).pushActions(
        projectCode: projectCode, actions: actions,
        sourceQuestion: 'Document : ${intel.fileName}',
      );
      _toast('${r.created} tâche(s) Exécution créée(s)'
          '${r.skipped > 0 ? ' · ${r.skipped} doublon(s) ignoré(s)' : ''}'
          '${r.failed > 0 ? ' · ${r.failed} échec(s)' : ''}.',
          error: r.created == 0 && r.failed > 0);
    }
    if (dest == 'memory' || dest == 'both') {
      for (final o in obs) {
        await ref.read(projectMemoryProvider.notifier).addFact(
          type: 'recommendation',
          content: '【DOC: ${intel.fileName}】 Obligation : ${o.title}'
              '${o.dueText.isNotEmpty ? ' (échéance : ${o.dueText})' : ''}',
          sourceName: intel.fileName, confidence: 0.75,
        );
      }
      if (dest == 'memory') _toast('${obs.length} obligation(s) en Mémoire.');
    }
    await _save(row, {}, 'Obligations poussées vers $dest (${obs.length})');
  });

  // ── Q&R RAG (persistée) ──
  Future<void> ask({required String question, ProjectDocument? doc}) =>
    _guard('Question sur ${doc?.fileName ?? 'tous les documents'}…', () async {
      final st = ref.read(docIntelProvider);
      final row = st.qaRow ?? await ref.read(analysisRepositoryProvider).startAnalysis(
        projectCode: projectCode, type: 'doc_intel', title: 'Q&R documents',
        payload: {'engine': 'thix_documents', 'kind': 'qa'},
      );
      _activeId = row.id;
      final res = await ref.read(documentIntelligenceServiceProvider)
          .ask(projectCode: projectCode, question: question, documentId: doc?.id);
      if (_cancel) { _toast('Question annulée.'); return; }
      if (res['success'] != true || res['answer'] == null) {
        _toast(res['error']?.toString() ?? 'Réponse vide', error: true); return;
      }
      final entry = DocQa(
        q: question, a: res['answer'].toString(), at: DateTime.now(),
        documentId: doc?.id, fileName: doc?.fileName ?? 'Tous les documents',
        sources: (res['sources'] is List ? res['sources'] as List : const []).whereType<Map>().toList(),
        provider: res['provider']?.toString() ?? '',
      );
      final qa = [entry.toMap(),
        ...(row.resultJson?['qa'] is List ? row.resultJson!['qa'] as List : const [])].take(30).toList();
      await _save(row, {'engine': 'thix_documents', 'kind': 'qa', 'qa': qa},
          'Question posée (${doc?.fileName ?? "tous"})');
      _toast('Réponse prête (${entry.sources.length} extrait(s) cité(s)).');
    });
}
