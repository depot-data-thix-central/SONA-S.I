import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/thix_ia_provider.dart';

class StudioResult {
  const StudioResult({
    required this.success, this.spec, this.assets = const [], this.sources = const [],
    this.provider, this.model, this.usage, this.error,
  });
  final bool success;
  final Map<String, dynamic>? spec;
  final List<dynamic> assets, sources;
  final String? provider, model, error;
  final Map<String, dynamic>? usage;
}

class DesignStudioService {
  DesignStudioService(this._client);
  final SupabaseClient _client;

  Future<StudioResult> generate({
    required String projectCode,
    required String kind,
    required String context,
    required Map<String, dynamic> options,
  }) async {
    try {
      final res = await _client.functions.invoke('thix_design_studio', body: {
        'project_code': projectCode, 'kind': kind, 'context': context, 'options': options,
      });
      final data = res.data;
      if (res.status != 200 || data is! Map) {
        return StudioResult(success: false, error: 'HTTP ${res.status}');
      }
      final m = Map<String, dynamic>.from(data);
      return StudioResult(
        success: m['success'] == true,
        spec: m['spec'] is Map ? Map<String, dynamic>.from(m['spec']) : null,
        assets: m['assets'] is List ? m['assets'] as List : const [],
        sources: m['sources'] is List ? m['sources'] as List : const [],
        provider: m['provider']?.toString(),
        model: m['model']?.toString(),
        usage: m['usage'] is Map ? Map<String, dynamic>.from(m['usage']) : null,
        error: m['error']?.toString(),
      );
    } catch (e) {
      debugPrint('❌ DesignStudio: $e');
      return StudioResult(success: false, error: '$e');
    }
  }
}

final designStudioServiceProvider = Provider<DesignStudioService>(
    (ref) => DesignStudioService(ref.watch(supabaseClientProvider)));
