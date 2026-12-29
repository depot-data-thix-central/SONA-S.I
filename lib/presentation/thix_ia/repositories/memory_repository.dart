// lib/presentation/thix_ia/repositories/memory_repository.dart
// v2 : déduplication applicative (upsertProjectFact = INSERT côté datasource,
// aucun garde-fou DB), interpolations addIdea/addDecision corrigées,
// addFact retourne le fait RÉEL (id DB). API publique inchangée.
import '../datasources/thix_ia_remote_datasource.dart';
import '../datasources/thix_ia_local_datasource.dart';
import '../models/project_memory.dart';
import '../core/errors/thix_ia_exception.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Normalisation de comparaison : retire les tags 【…】, casse, espaces,
/// ponctuation finale. Deux ajouts du même contenu = un seul fait.
String _normalizeFact(String s) => s
    .replaceAll(RegExp(r'【[^】]*】'), ' ')
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll(RegExp(r'[.!?;:]+$'), '')
    .trim();

abstract class MemoryRepository {
  Future<ProjectMemory> getMemory(String projectCode,
      {bool forceRefresh = false});
  Future<ProjectFact> addFact({
    required String projectCode,
    required String type,
    required String content,
    String? sourceUrl,
    String? sourceName,
    double confidence,
  });
  Future<void> addIdea({
    required String projectCode,
    required String title,
    String? description,
  });
  Future<void> addDecision({
    required String projectCode,
    required String title,
    String? reason,
  });
}

class MemoryRepositoryImpl implements MemoryRepository {
  MemoryRepositoryImpl({required this.remote, required this.local});

  final ThixIaRemoteDatasource remote;
  final ThixIaLocalDatasource local;

  ProjectMemory _empty(String projectCode) {
    return ProjectMemory(
      projectCode: projectCode,
      identity: const ProjectIdentity(name: '', sector: '', country: 'RDC'),
      context: const ProjectContext(),
      facts: const [],
      ideas: const [],
      decisions: const [],
    );
  }

  @override
  Future<ProjectMemory> getMemory(String projectCode,
      {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      try {
        final cached = await local.getCachedMemory(projectCode);
        if (cached != null && cached.facts.isNotEmpty) return cached;
      } catch (_) {}
    }
    try {
      final fresh = await remote.getProjectMemory(projectCode);
      try { await local.cacheProjectMemory(fresh); } catch (_) {}
      return fresh;
    } catch (_) {
      return _empty(projectCode);
    }
  }

  @override
  Future<ProjectFact> addFact({
    required String projectCode,
    required String type,
    required String content,
    String? sourceUrl,
    String? sourceName,
    double confidence = 0.8,
  }) async {
    final clean = content.trim();
    if (clean.isEmpty) {
      throw const ThixIAValidationException(message: 'Le contenu du fait est requis');
    }
    final norm = _normalizeFact(clean);

    // ── 1. Dédup : faits frais (pas le cache) — best-effort ──
    ProjectMemory? current;
    try { current = await remote.getProjectMemory(projectCode); } catch (_) {}
    if (current != null) {
      for (final f in current.facts) {
        if (f.type == type && _normalizeFact(f.content) == norm) {
          // Doublon : pas de réinsertion. Si la nouvelle confiance est
          // nettement supérieure, on enrichit le fait existant (best-effort).
          if (confidence > f.confidence + 0.05 && f.id.isNotEmpty) {
            try {
              await Supabase.instance.client
                  .from('project_facts')
                  .update({'confidence': confidence})
                  .eq('id', f.id);
            } catch (_) {}
          }
          return f; // fait RÉEL avec son id DB
        }
      }
    }

    // ── 2. Insertion (colonnes existantes uniquement) ──
    final payload = <String, dynamic>{
      'project_code': projectCode,
      'type': type,
      'content': clean,
      'confidence': confidence,
    };
    if (sourceUrl != null && sourceUrl.isNotEmpty) payload['source_url'] = sourceUrl;
    if (sourceName != null && sourceName.isNotEmpty) payload['source_name'] = sourceName;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid != null) payload['user_id'] = uid;

    await remote.upsertProjectFact(payload);

    // ── 3. Rafraîchir + retrouver le fait inséré (id réel) ──
    try {
      final updated = await remote.getProjectMemory(projectCode);
      try { await local.cacheProjectMemory(updated); } catch (_) {}
      for (final f in updated.facts) {
        if (f.type == type && _normalizeFact(f.content) == norm) return f;
      }
    } catch (_) {}

    return ProjectFact(
      id: '',
      type: type,
      content: clean,
      sourceUrl: sourceUrl,
      sourceName: sourceName,
      confidence: confidence,
    );
  }

  @override
  Future<void> addIdea({
    required String projectCode,
    required String title,
    String? description,
  }) async {
    // ★ Correctif : interpolation restaurée + passe par addFact (dédup + user_id).
    final t = title.trim();
    final d = description?.trim() ?? '';
    await addFact(
      projectCode: projectCode,
      type: 'idea',
      content: d.isNotEmpty ? '$t\n\n$d' : t,
      sourceName: t,
      confidence: 0.7,
    );
  }

  @override
  Future<void> addDecision({
    required String projectCode,
    required String title,
    String? reason,
  }) async {
    // ★ Correctif : interpolation restaurée + passe par addFact (dédup + user_id).
    final t = title.trim();
    final r = reason?.trim() ?? '';
    await addFact(
      projectCode: projectCode,
      type: 'decision',
      content: r.isNotEmpty ? '$t\n\n$r' : t,
      sourceName: t,
      confidence: 0.9,
    );
  }
}
