// lib/presentation/thix_ia/pages/chat_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../design/sona_tokens.dart';
import '../models/chat_message.dart';
import '../models/thix_project.dart';
import '../providers/active_project_provider.dart';
import '../providers/chat_provider.dart';
import '../services/ai_service.dart';
import '../widgets/glass_card.dart';
import '../widgets/empty_state_widget.dart';

/// Business Copilot : assistant conversationnel contextuel.
/// Design system : Iris (violet/orange/vert).
/// Cahier des charges : §4.9 (Copilot), §7.1 (architecture IA), AC-02 (analyse structurée).
class ChatPage extends ConsumerStatefulWidget {
  final String projectCode;

  const ChatPage({super.key, required this.projectCode});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    // Charger l'historique de conversation
    Future.microtask(() {
      ref.read(chatProvider(widget.projectCode).notifier).loadHistory();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();

    // Ajouter le message utilisateur
    final userMessage = ChatMessage(
      id: '',
      projectCode: widget.projectCode,
      role: 'user',
      content: text,
      createdAt: DateTime.now(),
    );
    ref.read(chatProvider(widget.projectCode).notifier).addMessage(userMessage);
    _scrollToBottom();

    // Envoyer à l'IA
    final aiService = ref.read(aiServiceProvider);
    final project = ref.read(activeProjectProvider);

    try {
      // Construire le contexte
      final context = await _buildContext(project);

      // Appel à l'IA via Edge Function thix_ai
      final response = await aiService.call(
        action: ThixAiAction.chat,
        message: text,
        context: context,
        projectCode: widget.projectCode,
      );

      // Ajouter la réponse de l'IA
      final aiMessage = ChatMessage(
        id: '',
        projectCode: widget.projectCode,
        role: 'assistant',
        content: response,
        createdAt: DateTime.now(),
      );
      ref.read(chatProvider(widget.projectCode).notifier).addMessage(aiMessage);
      _scrollToBottom();
    } catch (e) {
      // Message d'erreur
      final errorMessage = ChatMessage(
        id: '',
        projectCode: widget.projectCode,
        role: 'assistant',
        content: '⚠️ **Erreur de connexion**\n\nJe n\'ai pas pu traiter votre demande. Vérifiez votre connexion et réessayez.\n\n*Erreur : ${e.toString()}*',
        createdAt: DateTime.now(),
      );
      ref.read(chatProvider(widget.projectCode).notifier).addMessage(errorMessage);
      _scrollToBottom();
    }
  }

  Future<String> _buildContext(ThixProject? project) async {
    if (project == null) return '';

    // Charger les analyses récentes
    final analyses = await _supabase
        .from('thix_analyses')
        .select('type, summary, created_at')
        .eq('project_code', widget.projectCode)
        .eq('status', 'completed')
        .order('created_at', ascending: false)
        .limit(5);

    final context = StringBuffer();
    context.writeln('## Contexte du projet');
    context.writeln('- **Nom** : ${project.name}');
    context.writeln('- **Secteur** : ${project.sector}');
    context.writeln('- **Pays** : ${project.country}');
    context.writeln('- **Progression** : ${(project.progress * 100).toStringAsFixed(0)}%');
    context.writeln('');

    if (analyses.isNotEmpty) {
      context.writeln('## Analyses récentes');
      for (final analysis in analyses) {
        context.writeln('- **${analysis['type']}** : ${analysis['summary'] ?? 'Résumé non disponible'}');
      }
    }

    return context.toString();
  }

  List<String> _getSuggestions(ThixProject? project) {
    if (project == null) return [];

    final suggestions = <String>[];

    // Suggestions basées sur le statut du projet
    if (project.progress < 0.3) {
      suggestions.addAll([
        'Quelles sont les prochaines étapes pour faire avancer mon projet ?',
        'Quels sont les risques principaux que je devrais surveiller ?',
      ]);
    } else if (project.progress < 0.7) {
      suggestions.addAll([
        'Comment améliorer ma stratégie commerciale ?',
        'Quels indicateurs financiers devrais-je suivre ?',
      ]);
    } else {
      suggestions.addAll([
        'Comment préparer mon projet pour une levée de fonds ?',
        'Quelles opportunités de financement correspondent à mon projet ?',
      ]);
    }

    return suggestions.take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(activeProjectProvider);
    final messagesAsync = ref.watch(chatProvider(widget.projectCode));
    final suggestions = _getSuggestions(project);

    return Scaffold(
      backgroundColor: SonaDesign.bg,
      appBar: AppBar(
        backgroundColor: SonaDesign.ink,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Copilot',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            if (project != null)
              Text(
                project.name,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.7),
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.read(chatProvider(widget.projectCode).notifier).loadHistory();
            },
            tooltip: 'Recharger l\'historique',
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: EmptyStateWidget(
                  icon: Icons.error_outline_rounded,
                  title: 'Erreur de chargement',
                  message: 'Impossible de charger l\'historique.\n${error.toString()}',
                ),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return EmptyStateWidget(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'Commencez la conversation',
                    message: 'Posez-moi une question sur votre projet.',
                  );
                }

                // Scroll automatique vers le bas
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _scrollToBottom();
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    return _MessageBubble(message: message);
                  },
                );
              },
            ),
          ),

          // Suggestions
          if (suggestions.isNotEmpty &&
              (messagesAsync.valueOrNull?.isEmpty ?? true))
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suggestions',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SonaDesign.soft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...suggestions.map((suggestion) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _SuggestionChip(
                          text: suggestion,
                          onTap: () {
                            _messageController.text = suggestion;
                            _sendMessage();
                          },
                        ),
                      )),
                ],
              ),
            ),

          // Zone de saisie
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    maxLines: null,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Posez votre question...',
                      hintStyle: TextStyle(color: SonaDesign.soft.withOpacity(0.5)),
                      filled: true,
                      fillColor: SonaDesign.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    color: SonaDesign.iris,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                    onPressed: _sendMessage,
                    tooltip: 'Envoyer',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: SonaDesign.iris.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: SonaDesign.iris,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUser ? SonaDesign.iris : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: isUser
                    ? null
                    : Border.all(
                        color: SonaDesign.line,
                        width: 1,
                      ),
              ),
              child: isUser
                  ? Text(
                      message.content,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    )
                  : MarkdownBody(
                      data: message.content,
                      styleSheet: MarkdownStyleSheet(
                        p: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 14,
                          height: 1.4,
                        ),
                        strong: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        em: const TextStyle(
                          color: SonaDesign.soft,
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                        ),
                        h1: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        h2: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        h3: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        listBullet: const TextStyle(
                          color: SonaDesign.ink,
                          fontSize: 14,
                        ),
                      ),
                    ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: SonaDesign.iris,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const _SuggestionChip({
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: SonaDesign.iris.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: SonaDesign.iris.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: SonaDesign.iris,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
