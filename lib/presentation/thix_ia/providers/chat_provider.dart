// lib/presentation/thix_ia/providers/chat_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../services/ai_service.dart';
import 'thix_ia_provider.dart';
import 'active_project_provider.dart';

class ChatNotifier extends AsyncNotifier<List<ChatMessage>> {
  @override
  Future<List<ChatMessage>> build() async {
    final code = ref.watch(activeProjectCodeProvider);
    if (code == null) return [];
    return _fetchMessages(code);
  }

  Future<List<ChatMessage>> _fetchMessages(String projectCode) async {
    final client = ref.read(supabaseClientProvider);
    final res = await client
        .from('chat_messages')
        .select()
        .eq('project_code', projectCode)
        .order('created_at', ascending: true)
        .limit(100);

    return (res as List).map((e) => ChatMessage.fromJson(e)).toList();
  }

  /// Envoi ancré au Copilot (digest + recherche + docs + annulation).
  /// Appelé par chat_page.dart → remplace l'ancien sendMessage.
  Future<void> sendGrounded({
    required String content,
    Map<String, dynamic>? userMetadata,
    bool Function()? cancelled,
    String? cancelNote,
    required Future<ThixAiResponse> Function(List<Map<String, String>>) aiCall,
    Map<String, dynamic> Function(ThixAiResponse)? buildAiMetadata,
  }) async {
    final code = ref.read(activeProjectCodeProvider);
    if (code == null || content.trim().isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    final current = state.value ?? const <ChatMessage>[];

    // Historique borné (12 derniers messages, 1500 car. max)
    final history = <Map<String, String>>[];
    for (final m in current.reversed.take(12).toList().reversed) {
      final role = m.role == ChatRole.user ? 'user' : 'assistant';
      final text = m.content.length > 1500
          ? '${m.content.substring(0, 1500)}…'
          : m.content;
      history.add({'role': role, 'content': text});
    }

    // 1. Message utilisateur (optimistic)
    final userMsg = ChatMessage(
      id: 'temp_user_${DateTime.now().millisecondsSinceEpoch}',
      projectCode: code,
      role: ChatRole.user,
      content: content.trim(),
      createdAt: DateTime.now(),
    );
    state = AsyncData([...current, userMsg]);

    try {
      // 2. Persiste message utilisateur
      await client.from('chat_messages').insert(userMsg.toInsertJson());

      // 3. Appel IA injecté (copilot.ask dans chat_page)
      final res = await aiCall(history);

      // 4. Annulation demandée pendant l'appel
      if (cancelled?.call() == true) {
        final cancelMsg = ChatMessage(
          id: 'temp_sys_${DateTime.now().millisecondsSinceEpoch}',
          projectCode: code,
          role: ChatRole.system,
          content: cancelNote ?? 'Génération annulée.',
          createdAt: DateTime.now(),
        );
        state = AsyncData([...current, userMsg, cancelMsg]);
        await client.from('chat_messages').insert(cancelMsg.toInsertJson());
        return;
      }

      // 5. Construit le contenu final
      final replyContent = res.success && (res.content?.isNotEmpty ?? false)
          ? res.content!
          : (res.error ?? "Désolé, je n'ai pas pu générer de réponse.");

      // 6. Message IA + métadonnées (sources, doc_hits, provider, model…)
      final meta = buildAiMetadata?.call(res) ?? const <String, dynamic>{};
      final aiMsg = ChatMessage(
        id: 'temp_ai_${DateTime.now().millisecondsSinceEpoch}',
        projectCode: code,
        role: ChatRole.assistant,
        content: replyContent,
        createdAt: DateTime.now(),
        metadata: meta,
      );

      state = AsyncData([...current, userMsg, aiMsg]);

      // 7. Persiste message IA (avec métadonnées)
      await client.from('chat_messages').insert(aiMsg.toInsertJson());

      // 8. Rafraîchit depuis la base (IDs réels, timestamps serveur)
      final fresh = await _fetchMessages(code);
      state = AsyncData(fresh);
    } catch (e) {
      // Rollback en cas d'échec (garde le message utilisateur en base)
      final fresh = await _fetchMessages(code).catchError((_) => current);
      state = AsyncData(fresh);
      rethrow;
    }
  }

  /// Ancien sendMessage conservé pour compatibilité (legacy).
  Future<void> sendMessage(String content) async {
    final code = ref.read(activeProjectCodeProvider);
    if (code == null || content.trim().isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    final aiService = ref.read(aiServiceProvider);

    final userMsg = ChatMessage(
      id: 'temp_user_${DateTime.now().millisecondsSinceEpoch}',
      projectCode: code,
      role: ChatRole.user,
      content: content.trim(),
      createdAt: DateTime.now(),
    );

    final current = state.value ?? [];
    state = AsyncData([...current, userMsg]);

    try {
      await client.from('chat_messages').insert(userMsg.toInsertJson());

      final history = current
          .map((m) => {
                'role': m.role == ChatRole.user ? 'user' : 'assistant',
                'content': m.content,
              })
          .toList();

      final aiResponse = await aiService.chat(
        message: content.trim(),
        projectCode: code,
        history: history,
        provider: ThixAiProvider.auto,
      );

      final replyContent = (aiResponse.success && (aiResponse.content?.isNotEmpty ?? false))
          ? aiResponse.content!
          : (aiResponse.error ?? "Désolé, je n'ai pas pu générer de réponse.");

      final aiMsg = ChatMessage(
        id: 'temp_ai_${DateTime.now().millisecondsSinceEpoch}',
        projectCode: code,
        role: ChatRole.assistant,
        content: replyContent,
        createdAt: DateTime.now(),
      );

      state = AsyncData([...current, userMsg, aiMsg]);
      await client.from('chat_messages').insert(aiMsg.toInsertJson());

      final fresh = await _fetchMessages(code);
      state = AsyncData(fresh);
    } catch (e) {
      state = AsyncData(current);
      rethrow;
    }
  }

  Future<void> clear() async {
    final code = ref.read(activeProjectCodeProvider);
    if (code == null) return;

    final client = ref.read(supabaseClientProvider);
    await client.from('chat_messages').delete().eq('project_code', code);
    state = const AsyncData([]);
  }
}

final chatProvider = AsyncNotifierProvider<ChatNotifier, List<ChatMessage>>(() {
  return ChatNotifier();
});

final chatHasMessagesProvider = Provider<bool>((ref) {
  final messages = ref.watch(chatProvider).value ?? [];
  return messages.isNotEmpty;
});
