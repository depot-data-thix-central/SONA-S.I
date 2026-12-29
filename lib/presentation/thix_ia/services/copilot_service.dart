// Copilot ancré : digest projet, appel thix_copilot, TTS, extraction d'actions.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import 'ai_service.dart';

class CopilotService {
  CopilotService(this._client);
  final SupabaseClient _client;

  // ── Digest : projet + mémoire + analyses + documents (borné) ──
  Map<String, dynamic> buildDigest(WidgetRef ref) {
    final p = ref.read(activeProjectProvider).value;
    final mem = ref.read(projectMemoryProvider).value;
    final analyses = ref.read(analysesProvider).value ?? const <ProjectAnalysis>[];
    final docs = ref.read(documentsProvider).value ?? const [];

    // Dernière analyse terminée par type (les plus utiles au copilot).
    const types = ['market', 'competitor', 'legal', 'finance', 'business_plan',
      'research', 'business_studio', 'regulatory', 'design'];
    final latest = <String, Map<String, dynamic>>{};
    for (final t in types) {
      ProjectAnalysis? best;
      for (final a in analyses) {
        if (a.type != t || !a.isCompleted) continue;
        if (best == null || (a.createdAt ?? DateTime(2000)).isAfter(best.createdAt ?? DateTime(2000))) best = a;
      }
      if (best != null) {
        final content = best.resultJson?['content']?.toString() ?? best.summary ?? '';
        latest[t] = {
          'title': best.title,
          if (best.resultJson?['kind'] != null) 'kind': best.resultJson?['kind'],
          'date': best.createdAt?.toIso8601String(),
          'excerpt': content.length > 300 ? content.substring(0, 300) : content,
        };
      }
    }

    return {
      'project': p == null ? null : {
        'name': p.name, 'sector': p.sector, 'country': p.country, 'city': p.city,
        'summary': p.summary,
      },
      'memory_context': mem == null ? null : {
        'problem': mem.context.problem, 'solution': mem.context.solution,
        'value_proposition': mem.context.valueProposition,
        'target_customers': mem.context.targetCustomers,
      },
      'facts': [
        for (final f in (mem?.facts ?? const []).take(14))
          {'type': f.type, 'content': f.content, 'confidence': f.confidence,
           'source': f.sourceUrl ?? f.sourceName},
      ],
      'open_questions': mem?.openQuestions.take(5).toList() ?? const [],
      'analyses': latest,
      'documents': [
        for (final d in docs.take(10))
          {'name': d.fileName, 'type': d.fileType, 'chunks': d.chunksCount},
      ],
    };
  }

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    final res = await _client.functions.invoke('thix_copilot', body: body);
    final d = res.data;
    if (res.status != 200 || d is! Map) return {'success': false, 'error': 'HTTP ${res.status}'};
    return Map<String, dynamic>.from(d);
  }

  // ── Question ancrée → ThixAiResponse (compatible sendGrounded) ──
  Future<ThixAiResponse> ask({
    required String projectCode,
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> digest,
    required bool research,
    required bool docs,
    required String lang,
  }) async {
    try {
      final m = await _invoke({
        'action': 'chat', 'project_code': projectCode, 'message': message,
        'history': history, 'digest': digest,
        'options': {'research': research, 'docs': docs, 'lang': lang},
      });
      if (m['success'] != true) {
        return ThixAiResponse(success: false, error: m['error']?.toString() ?? 'Échec copilot');
      }
      var content = m['content']?.toString() ?? '';
      final sources = (m['sources'] is List ? m['sources'] as List : const []).whereType<Map>().toList();
      final docHits = (m['doc_hits'] is List ? m['doc_hits'] as List : const []).whereType<Map>().toList();

      // Sources persistées en markdown (cliquables dans l'historique).
      if (sources.isNotEmpty) {
        final b = StringBuffer('\n\n---\n**Sources**\n');
        for (final s in sources) {
          final dt = DateTime.tryParse(s['published_at']?.toString() ?? '');
          b.writeln('- [${s['title'] ?? s['url']}](${s['url']})'
              '${dt != null ? ' (${DateFormat('dd/MM/yyyy').format(dt)})' : ''}');
        }
        content += b.toString();
      }
      if (docHits.isNotEmpty) {
        content += '\n\n📎 ${docHits.length} extrait(s) de vos documents projet utilisé(s).';
      }
      return ThixAiResponse(
        success: true, content: content,
        search: {'sources': sources},
        meta: {'doc_hits': docHits},
        provider: m['provider']?.toString(), model: m['model']?.toString(),
        usage: m['usage'] is Map ? Map<String, dynamic>.from(m['usage']) : null,
      );
    } catch (e) {
      debugPrint('❌ Copilot: $e');
      return ThixAiResponse(success: false, error: '$e');
    }
  }

  // ── Extraction d'actions ──
  Future<List<Map<String, dynamic>>> extractActions(String answer) async {
    final m = await _invoke({'action': 'actions', 'text': answer});
    if (m['success'] != true) throw m['error']?.toString() ?? 'Extraction impossible';
    return (m['actions'] is List ? m['actions'] as List : const [])
        .whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // ── TTS → mp3 bytes ──
  Future<Uint8List> tts(String text) async {
    final plain = text
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1] ?? '')
        .replaceAll(RegExp(r'[#*>`_•📎]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final m = await _invoke({'action': 'tts', 'text': plain});
    if (m['success'] != true || m['audio_b64'] == null) {
      throw m['error']?.toString() ?? 'TTS impossible';
    }
    return base64Decode(m['audio_b64'].toString());
  }
}

final copilotServiceProvider =
    Provider<CopilotService>((ref) => CopilotService(ref.watch(supabaseClientProvider)));
