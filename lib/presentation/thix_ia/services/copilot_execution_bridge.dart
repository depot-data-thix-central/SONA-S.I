// Pont Copilot → Exécution : transforme les actions extraites en VRAIES tâches
// (ExecutionRepository.createTask), avec dédup, catégorie, priorité, échéance
// indicative, provenance, et rafraîchissement santé. N'importe QUE
// execution_provider.dart → pas de conflit supabaseClientProvider.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/execution_utils.dart';
import '../models/execution_task.dart';
import '../providers/execution_provider.dart';

class BridgeResult {
  const BridgeResult({this.created = 0, this.skipped = 0, this.failed = 0});
  final int created, skipped, failed;
}

class CopilotExecutionBridge {
  CopilotExecutionBridge(this.ref);
  final WidgetRef ref;

  static const _priorities = {'low', 'medium', 'high', 'critical'};
  static const _categories = {'Légal', 'Finance', 'RH', 'Tech', 'Marketing', 'Ops'};

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[.!?;:]+$'), '')
      .trim();

  /// Catégorie : fournie par l'IA sinon heuristique mots-clés, sinon Ops.
  String _category(Map a) {
    final c = a['category']?.toString().trim() ?? '';
    if (_categories.contains(c)) return c;
    final text = '${a['title']} ${a['rationale']}'.toLowerCase();
    if (RegExp(r'loi|licen|réglement|conform|juridi|contrat|fiscal|impôt').hasMatch(text)) return 'Légal';
    if (RegExp(r'financ|trésor|budget|levée|investiss|prix|coût|factur|cash').hasMatch(text)) return 'Finance';
    if (RegExp(r'recrut|équipe|rh|embauch|formation').hasMatch(text)) return 'RH';
    if (RegExp(r'produit|app|code|technique|développ|test|bug|feature').hasMatch(text)) return 'Tech';
    if (RegExp(r'client|prospect|market|campagne|vente|acquisition|communiqu|marque').hasMatch(text)) return 'Marketing';
    return 'Ops';
  }

  /// Échéance INDICATIVE : due_days (IA) prioritaire, sinon due_hint texte.
  DateTime? _due(Map a) {
    final days = a['due_days'];
    if (days is num && days >= 0 && days <= 365) {
      return DateTime.now().add(Duration(days: days.round()));
    }
    final hint = a['due_hint']?.toString().toLowerCase() ?? '';
    if (hint.isEmpty) return null;
    if (hint.contains("aujourd")) return DateTime.now();
    if (hint.contains('demain')) return DateTime.now().add(const Duration(days: 1));
    if (hint.contains('semaine')) return DateTime.now().add(const Duration(days: 7));
    if (hint.contains('mois')) return DateTime.now().add(const Duration(days: 30));
    if (hint.contains('trimestre')) return DateTime.now().add(const Duration(days: 90));
    final n = int.tryParse(RegExp(r'(\d+)\s*j').firstMatch(hint)?.group(1) ?? '');
    return n == null ? null : DateTime.now().add(Duration(days: n.clamp(0, 365)));
  }

  Future<BridgeResult> pushActions({
    required String projectCode,
    required List<Map<String, dynamic>> actions,
    String? sourceQuestion,
  }) async {
    final repo = ref.read(executionRepositoryProvider);

    // Dédup contre les tâches existantes non terminées.
    final existingTitles = <String>{};
    try {
      final existing = await repo.getTasks(projectCode, limit: 300);
      existingTitles.addAll(
          existing.where((t) => t.status != 'done').map((t) => _norm(t.title)));
    } catch (_) {}

    var created = 0, skipped = 0, failed = 0;
    for (final a in actions) {
      final title = a['title']?.toString().trim() ?? '';
      if (title.isEmpty) continue;
      final norm = _norm(title);
      if (existingTitles.contains(norm)) { skipped++; continue; }

      final priority = _priorities.contains(a['priority']?.toString())
          ? a['priority'].toString() : 'medium';
      final due = _due(a);
      final rationale = a['rationale']?.toString().trim() ?? '';
      final description = [
        if (rationale.isNotEmpty) rationale,
        'Source : Copilot SONA${sourceQuestion != null && sourceQuestion.isNotEmpty ? ' — question « $sourceQuestion »' : ''}.',
        if (due != null) 'Échéance indicative (suggestion IA, à confirmer).',
      ].join('\n');

      try {
        await repo.createTask(ExecutionTask(
          id: ExecutionUtils.generateTaskId(projectCode),
          projectCode: projectCode,
          title: title.length > 120 ? '${title.substring(0, 120)}…' : title,
          description: description,
          category: _category(a),
          priority: priority,
          status: 'todo',
          dueDate: due,
          isAiSuggested: true,
          origin: 'ai',
          progress: 0,
        ));
        existingTitles.add(norm);
        created++;
      } catch (e) {
        debugPrint('❌ Bridge createTask: $e');
        failed++;
      }
    }

    if (created > 0) {
      // Rafraîchir les vues Exécution + santé (best-effort, non bloquant si échec).
      ref.invalidate(executionTasksProvider(projectCode));
      ref.invalidate(executionTasksFutureProvider(projectCode));
      try {
        await ref.read(executionServiceProvider).refreshHealth(projectCode);
        ref.invalidate(executionProjectProvider(projectCode));
        ref.invalidate(executionDashboardProvider(projectCode));
      } catch (_) {}
    }
    return BridgeResult(created: created, skipped: skipped, failed: failed);
  }
}
