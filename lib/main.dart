import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'presentation/thix_ia/services/ai_service.dart';

const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
    );
  }

  runApp(const ProviderScope(child: SonaAiApp()));
}

class SonaAiApp extends StatelessWidget {
  const SonaAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SONA AI — THIX IA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A1F44),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const SonaChatPage(),
    );
  }
}

class _ChatMsg {
  final String role; // 'user' | 'assistant'
  final String content;
  final String? meta;
  final bool isError;

  const _ChatMsg({
    required this.role,
    required this.content,
    this.meta,
    this.isError = false,
  });
}

class SonaChatPage extends StatefulWidget {
  const SonaChatPage({super.key});

  @override
  State<SonaChatPage> createState() => _SonaChatPageState();
}

class _SonaChatPageState extends State<SonaChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMsg> _messages = [];

  AiService? _aiService;
  ThixAiProvider _provider = ThixAiProvider.auto;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (_supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty) {
      _aiService = AiService(Supabase.instance.client);
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _messages.add(_ChatMsg(role: 'user', content: text));
    });
    _controller.clear();
    _scrollToBottom();

    try {
      if (_aiService == null) {
        throw Exception('Supabase non configuré sur ce build');
      }

      // Historique au format attendu par AiService.chat()
      final history = _messages
          .where((m) => !m.isError)
          .map((m) => {'role': m.role, 'content': m.content})
          .toList();

      final res = await _aiService!.chat(
        message: text,
        provider: _provider,
        history: history,
      );

      if (!mounted) return;

      if (res.success && (res.content?.isNotEmpty ?? false)) {
        final info = [res.provider, res.model]
            .where((e) => e != null && e.isNotEmpty)
            .join(' · ');
        setState(() {
          _messages.add(
            _ChatMsg(
              role: 'assistant',
              content: res.content!,
              meta: info.isNotEmpty ? info : null,
            ),
          );
        });
      } else {
        setState(() {
          _messages.add(
            _ChatMsg(
              role: 'assistant',
              content: 'Erreur THIX IA : ${res.error ?? 'Réponse vide'}',
              isError: true,
            ),
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            _ChatMsg(
              role: 'assistant',
              content: 'Erreur : $e',
              isError: true,
            ),
          );
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 160,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0A1F44);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        title: const Text('THIX IA · SONA'),
        actions: [
          DropdownButtonHideUnderline(
            child: DropdownButton<ThixAiProvider>(
              value: _provider,
              dropdownColor: navy,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              iconEnabledColor: Colors.white,
              items: ThixAiProvider.values
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text(p.name.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _provider = v);
              },
            ),
          ),
          IconButton(
            tooltip: 'Nouvelle discussion',
            icon: const Icon(Icons.refresh),
            onPressed: _sending ? null : () => setState(() => _messages.clear()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Pose ta question à THIX IA.\n(Edge Function: thix_ai · mode invité)',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final m = _messages[index];
                      final isUser = m.role == 'user';
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          constraints: const BoxConstraints(maxWidth: 620),
                          decoration: BoxDecoration(
                            color: isUser
                                ? navy
                                : (m.isError
                                    ? const Color(0xFFFEE2E2)
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                m.content,
                                style: TextStyle(
                                  color: isUser
                                      ? Colors.white
                                      : (m.isError
                                          ? const Color(0xFF991B1B)
                                          : const Color(0xFF0F172A)),
                                ),
                              ),
                              if (m.meta != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  m.meta!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_sending) const LinearProgressIndicator(minHeight: 2),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Écrire à THIX IA...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _sending ? null : _send,
                    style: FilledButton.styleFrom(backgroundColor: navy),
                    child: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
