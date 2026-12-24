// lib/services/chat/chat_security_service.dart
//
// ============================================================================
// CHAT SECURITY SERVICE — v1.0 (mode sécurisé par conversation)
// ============================================================================
// Table : chat_secure_mode (conversation_id PK, enabled_by)
//  - la clé primaire garantit « le premier qui active » : un 2e insert échoue
//  - seul enabled_by peut supprimer la ligne (policy RLS)
// ============================================================================

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Duration _kSecTimeout = Duration(seconds: 15);
const String _kSecTable = 'chat_secure_mode';

class ChatSecurityService {
  final SupabaseClient _db;
  ChatSecurityService(this._db);

  static String? _clean(dynamic v) {
    final s = v?.toString() ?? '';
    return s.isEmpty ? null : s;
  }

  /// Retourne l'id de celui qui a activé le mode sécurisé, ou null.
  Future<String?> fetch(String conversationId) async {
    final row = await _db
        .from(_kSecTable)
        .select('enabled_by')
        .eq('conversation_id', conversationId)
        .maybeSingle()
        .timeout(_kSecTimeout);
    return _clean(row?['enabled_by']);
  }

  /// Flux temps réel (id de l'activateur, ou null).
  Stream<String?> watch(String conversationId) {
    return _db
        .from(_kSecTable)
        .stream(primaryKey: ['conversation_id'])
        .eq('conversation_id', conversationId)
        .map((rows) => rows.isEmpty ? null : _clean(rows.first['enabled_by']));
  }

  /// true = activé par moi ; false = déjà activé par quelqu'un d'autre.
  Future<bool> enable(String conversationId, String userId) async {
    try {
      await _db
          .from(_kSecTable)
          .insert({'conversation_id': conversationId, 'enabled_by': userId})
          .timeout(_kSecTimeout);
      return true;
    } on PostgrestException catch (e) {
      if (e.code == '23505') return false; // clé dupliquée
      rethrow;
    }
  }

  /// Seul l'activateur peut supprimer (RLS + filtre).
  Future<void> disable(String conversationId, String userId) async {
    await _db
        .from(_kSecTable)
        .delete()
        .eq('conversation_id', conversationId)
        .eq('enabled_by', userId)
        .timeout(_kSecTimeout);
    debugPrint('[ChatSecurity] ✓ disabled');
  }
}
