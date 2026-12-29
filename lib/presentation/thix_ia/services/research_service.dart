import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/thix_ia_provider.dart';

class ResearchResult {
  const ResearchResult({required this.success, this.spec, this.verdicts, this.extraSources,
    this.report, this.queries, this.provider, this.model, this.usage, this.error});
  final bool success;
  final Map<String, dynamic>? spec, report, usage;
  final List<dynamic>? verdicts, extraSources, queries;
  final String? provider, model, error;
}

class ResearchService {
  ResearchService(this._client);
  final SupabaseClient _client;

  Future<ResearchResult> _invoke(Map<String, dynamic> body) async {
    try {
      final res = await _client.functions.invoke('thix_research', body: body);
      final data = res.data;
      if (res.status != 200 || data is! Map) return ResearchResult(success: false, error: 'HTTP ${res.status}');
      final m = Map<String, dynamic>.from(data);
      return ResearchResult(
        success: m['success'] == true,
        spec: m['spec'] is Map ? Map<String, dynamic>.from(m['spec']) : null,
        report: m['report'] is Map ? Map<String, dynamic>.from(m['report']) : null,
        verdicts: m['verdicts'] is List ? m['verdicts'] as List : null,
        extraSources: m['extra_sources'] is List ? m['extra_sources'] as List : null,
        queries: m['queries'] is List ? m['queries'] as List : null,
        provider: m['provider']?.toString(), model: m['model']?.toString(),
        usage: m['usage'] is Map ? Map<String, dynamic>.from(m['usage']) : null,
        error: m['error']?.toString(),
      );
    } catch (e) {
      debugPrint('❌ ResearchService: $e');
      return ResearchResult(success: false, error: '$e');
    }
  }

  Future<ResearchResult> run({required String projectCode, required String dimension,
    required String query, required String country, required Map<String, dynamic> options}) =>
      _invoke({'action': 'research', 'project_code': projectCode, 'dimension': dimension,
        'query': query, 'country': country, 'options': options});

  Future<ResearchResult> verify({required List<Map<String, dynamic>> claims,
    required List<Map<String, dynamic>> sources, bool webCheck = false, String country = ''}) =>
      _invoke({'action': 'verify', 'claims': claims, 'sources': sources, 'web_check': webCheck, 'country': country});

  Future<ResearchResult> synthesize({required Map<String, dynamic> digest}) =>
      _invoke({'action': 'synthesize', 'digest': digest});
}

final researchServiceProvider =
    Provider<ResearchService>((ref) => ResearchService(ref.watch(supabaseClientProvider)));
