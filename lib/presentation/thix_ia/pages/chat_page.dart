// lib/presentation/thix_ia/pages/chat_page.dart
//
// SONA S.I — Business Copilot (Lot 1 refonte White Frosted Glass).
// Cahier des charges : §4.9 (copilot contextuel), §8 (design, états complets),
// §1.3 (honnêteté), §12.1 (performance, accessibilité, reprise réseau).
//
// Logique métier préservée : chatProvider (sendMessage / clear / historique).
// Le provider n'est PAS modifié dans ce lot (rebranchement thix_ia_sessions
// prévu en Phase 3 après vérification serveur). Rendu autonome : plus aucune
// dépendance au widget cassé widgets/chat_message.dart.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/chat_message.dart';
import '../providers/chat_provider.dart';
import '../providers/thix_ia_provider.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  static const _maxChars = 4000;

  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  bool _sending = false;
  bool _showJump = false;
  String? _error;
  String? _failedDraft;

  /// Cache anti-flicker lors d'un invalidate/refresh (AsyncLoading sans valeur).
  List<ChatMessage> _lastMessages = const [];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final nearBottom =
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 140;
    if (_showJump != !nearBottom) setState(() => _showJump = !nearBottom);
  }

  void _jumpToBottom({bool animate = true}) {
    if (!_scroll.hasClients) return;
    final target = _scroll.position.maxScrollExtent;
    if (animate && !MediaQuery.of(context).disableAnimations) {
      _scroll.animateTo(target, duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
    } else {
      _scroll.jumpTo(target);
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: SonaGlass.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16),
      ));
  }

  Future<void> _send([String? text]) async {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty || _sending) return;
    if (ref.read(activeProjectProvider).value == null) {
      _toast('Sélectionnez un projet pour discuter avec le copilot.', error: true);
      return;
    }
    setState(() { _sending = true; _error = null; _failedDraft = null; });
    _input.clear();
    try {
      await ref.read(chatProvider.notifier).sendMessage(t);
    } catch (_) {
      // Reprise réseau (cahier §12) : le brouillon est restauré, réessai en 1 tap.
      if (mounted) {
        setState(() {
          _error = 'Envoi impossible. Vérifiez votre connexion puis réessayez.';
          _failedDraft = t;
        });
        _input.text = t;
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_showJump) _jumpToBottom();
        });
      }
    }
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rLg)),
        title: Text('Effacer la conversation ?', style: SonaGlass.display(size: 16)),
        content: Text(
          'Tout l’historique du copilot pour ce projet sera supprimé. Action irréversible.',
          style: SonaGlass.body(size: 13, c: SonaGlass.ink),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Effacer', style: SonaGlass.label(size: 12, c: SonaGlass.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(chatProvider.notifier).clear();
      _lastMessages = const [];
      _toast('Conversation effacée.');
    } catch (e) {
      _toast('Effacement impossible : $e', error: true);
    }
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    HapticFeedback.selectionClick();
    _toast('Réponse copiée.');
  }

  Future<void> _openLink(String href) async {
    final uri = Uri.tryParse(href);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _toast('Lien impossible à ouvrir.', error: true);
    }
  }

  List<_Entry> _buildEntries(List<ChatMessage> messages) {
    final entries = <_Entry>[];
    String? lastDay;
    final dayFmt = DateFormat('dd/MM/yyyy');
    for (final m in messages) {
      final day = m.createdAt == null ? null : dayFmt.format(m.createdAt!);
      if (day != null && day != lastDay) {
        entries.add(_Entry.day(day));
        lastDay = day;
      }
      entries.add(_Entry.message(m));
    }
    if (_sending) entries.add(_Entry.typing());
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final chatAsync = ref.watch(chatProvider);
    final project = ref.watch(activeProjectProvider).value;

    final live = chatAsync.value;
    if (live != null) _lastMessages = live;
    final messages = live ?? _lastMessages;
    final entries = _buildEntries(messages);

    ref.listen(chatProvider, (prev, next) {
      final before = prev?.value?.length ?? 0;
      final after = next.value?.length ?? 0;
      if (after > before) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_showJump) _jumpToBottom();
        });
      }
    });

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            border: Border(bottom: BorderSide(color: SonaGlass.line)),
          ),
        ),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Copilot SONA', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          GlassIconButton(
            icon: Icons.refresh_rounded,
            label: 'Recharger l’historique',
            onTap: () => ref.invalidate(chatProvider),
          ),
          const SizedBox(width: 8),
          if (messages.isNotEmpty)
            GlassIconButton(icon: Icons.delete_outline_rounded, label: 'Effacer la conversation', onTap: _confirmClear),
          const SizedBox(width: 12),
        ],
      ),
      body: SonaScene(
        child: Column(children: [
          if (_error != null)
            _ErrorBanner(
              message: _error!,
              onRetry: _failedDraft == null ? null : () => _send(_failedDraft),
              onDismiss: () => setState(() { _error = null; _failedDraft = null; }),
            ),
          Expanded(
            child: project == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: EmptyGlass(
                        icon: Icons.folder_open_rounded,
                        title: 'Aucun projet actif',
                        subtitle: 'Sélectionnez ou créez un projet pour discuter avec votre copilot.',
                      ),
                    ),
                  )
                : chatAsync.isLoading && messages.isEmpty
                    ? const _LoadingState()
                    : chatAsync.hasError && messages.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: EmptyGlass(
                                icon: Icons.wifi_off_rounded,
                                title: 'Historique indisponible',
                                subtitle: 'Vérifiez votre connexion puis réessayez.',
                                actionLabel: 'Réessayer',
                                onAction: () => ref.invalidate(chatProvider),
                              ),
                            ),
                          )
                        : messages.isEmpty && !_sending
                            ? _EmptyChat(
                                projectName: project.name,
                                onPrompt: (s) {
                                  setState(() => _input.text = s);
                                  _focus.requestFocus();
                                },
                              )
                            : Stack(children: [
                                ListView.builder(
                                  controller: _scroll,
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                                  itemCount: entries.length,
                                  itemBuilder: (_, i) {
                                    final e = entries[i];
                                    if (e.day != null) return _DaySeparator(label: e.day!);
                                    if (e.typing) return const _TypingBubble();
                                    final m = e.message!;
                                    if (m.isSystem) return _SystemBubble(content: m.content);
                                    if (m.isUser) return _UserBubble(message: m);
                                    return _AiBubble(message: m, onCopy: _copyMessage, onLink: _openLink);
                                  },
                                ),
                                if (_showJump)
                                  Positioned(
                                    left: 0, right: 0, bottom: 10,
                                    child: Center(
                                      child: GlassChip(
                                        icon: Icons.arrow_downward_rounded,
                                        label: 'Derniers messages',
                                        onTap: _jumpToBottom,
                                      ),
                                    ),
                                  ),
                              ]),
          ),
          _InputBar(
            controller: _input,
            focusNode: _focus,
            maxChars: _maxChars,
            sending: _sending,
            canSend: _input.text.trim().isNotEmpty && !_sending && project != null,
            onSend: _send,
            onChanged: () => setState(() {}),
          ),
        ]),
      ),
    );
  }
}

/// Entrée de liste : séparateur de jour, message ou indicateur de frappe.
class _Entry {
  const _Entry._({this.day, this.message, this.typing = false});
  factory _Entry.day(String d) => _Entry._(day: d);
  factory _Entry.message(ChatMessage m) => _Entry._(message: m);
  factory _Entry.typing() => const _Entry._(typing: true);
  final String? day;
  final ChatMessage? message;
  final bool typing;
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          Expanded(child: Divider(color: SonaGlass.line, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
          ),
          Expanded(child: Divider(color: SonaGlass.line, height: 1)),
        ]),
      );
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});
  final ChatMessage message;
  @override
  Widget build(BuildContext context) {
    final time = message.createdAt == null ? null : DateFormat('HH:mm').format(message.createdAt!);
    return Semantics(
      label: 'Votre message',
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18), topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18), bottomRight: Radius.circular(6),
            ),
            boxShadow: SonaGlass.shadow(0.12),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Text(message.content, style: SonaGlass.body(size: 13.5, c: Colors.white, h: 1.45)),
            if (time != null) ...[
              const SizedBox(height: 4),
              Text(time, style: SonaGlass.label(size: 9, c: Colors.white.withValues(alpha: 0.75))),
            ],
          ]),
        ),
      ),
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({required this.message, required this.onCopy, required this.onLink});
  final ChatMessage message;
  final ValueChanged<String> onCopy, onLink;

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt == null ? null : DateFormat('HH:mm').format(message.createdAt!);
    return Semantics(
      label: 'Réponse de SONA',
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, right: 32),
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6), topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18), bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: SonaGlass.line),
            boxShadow: SonaGlass.shadow(0.05),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  color: SonaGlass.deep.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Icon(Icons.auto_awesome_rounded, size: 12, color: SonaGlass.deep),
              ),
              const SizedBox(width: 7),
              Text('SONA', style: SonaGlass.label(size: 10.5, c: SonaGlass.deep, w: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            MarkdownBody(
              data: message.content,
              selectable: true,
              shrinkWrap: true,
              styleSheet: MarkdownStyleSheet(
                p: SonaGlass.body(size: 13.5, c: SonaGlass.ink, h: 1.5),
                strong: SonaGlass.body(size: 13.5, c: SonaGlass.ink, w: FontWeight.w800),
                a: SonaGlass.body(size: 13.5, c: SonaGlass.blue, w: FontWeight.w700),
                h1: SonaGlass.display(size: 16), h2: SonaGlass.display(size: 15), h3: SonaGlass.display(size: 14),
                listBullet: SonaGlass.body(size: 13.5, c: SonaGlass.deep),
                code: SonaGlass.body(size: 12, c: SonaGlass.deep).copyWith(fontFamily: 'monospace', backgroundColor: SonaGlass.mist),
                blockquoteDecoration: BoxDecoration(
                  color: SonaGlass.mist, borderRadius: BorderRadius.circular(8),
                  border: Border(left: BorderSide(color: SonaGlass.blue, width: 3)),
                ),
                blockquotePadding: const EdgeInsets.all(10),
              ),
              onTapLink: (_, href, __) { if (href != null) onLink(href); },
            ),
            const SizedBox(height: 4),
            Row(children: [
              if (time != null) Text(time, style: SonaGlass.label(size: 9, c: SonaGlass.soft)),
              const Spacer(),
              Tooltip(
                message: 'Copier la réponse',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onCopy(message.content),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.copy_rounded, size: 14, color: SonaGlass.soft),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _SystemBubble extends StatelessWidget {
  const _SystemBubble({required this.content});
  final String content;
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(10)),
          child: Text(content, style: SonaGlass.body(size: 11)),
        ),
      );
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SonaGlass.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const _Dots(),
            const SizedBox(width: 8),
            Text('SONA réfléchit…', style: SonaGlass.body(size: 11)),
          ]),
        ),
      );
}

class _Dots extends StatefulWidget {
  const _Dots();
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (_) => _dot(0.6)));
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final t = (_c.value - i * 0.18) % 1.0;
          final o = 0.3 + 0.7 * math.max(0, math.sin(t * math.pi));
          return _dot(o);
        }),
      ),
    );
  }

  Widget _dot(double opacity) => Container(
        width: 6, height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: SonaGlass.blue.withValues(alpha: opacity),
          shape: BoxShape.circle,
        ),
      );
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.projectName, required this.onPrompt});
  final String projectName;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    const prompts = <(IconData, String)>[
      (Icons.flag_rounded, 'Quelles sont mes 3 prochaines actions prioritaires ?'),
      (Icons.shield_rounded, 'Quels sont les risques les plus graves de mon projet ?'),
      (Icons.diamond_rounded, 'Comment améliorer mon offre et ma différenciation ?'),
      (Icons.summarize_rounded, 'Résume la situation actuelle de mon projet.'),
    ];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
            child: GlassCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 38, height: 38,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.forum_rounded, size: 19, color: Colors.white),
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: Text('Votre copilot d’affaires', style: SonaGlass.display(size: 16))),
                ]),
                const SizedBox(height: 10),
                Text(
                  'Je connais le contexte de « $projectName » : analyses, mémoire et objectifs. '
                  'Posez une question ou choisissez une suggestion. Les réponses sont indicatives — '
                  'vérifiez toujours les chiffres importants.',
                  style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.5),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (icon, label) in prompts)
                    GlassChip(icon: icon, label: label, onTap: () => onPrompt(label)),
                ]),
              ]),
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onDismiss, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback onDismiss;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        decoration: BoxDecoration(
          color: SonaGlass.danger.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(SonaGlass.rSm),
          border: Border.all(color: SonaGlass.danger.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: SonaGlass.danger),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text('Réessayer', style: SonaGlass.label(size: 11, c: SonaGlass.danger))),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 15, color: SonaGlass.soft),
            tooltip: 'Fermer',
          ),
        ]),
      );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 180, child: GlassProgress(value: 0.15, height: 4)),
          const SizedBox(height: 12),
          Text('Chargement de la conversation…', style: SonaGlass.body(size: 12)),
        ]),
      );
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller, required this.focusNode, required this.maxChars,
    required this.sending, required this.canSend, required this.onSend, required this.onChanged,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final int maxChars;
  final bool sending, canSend;
  final VoidCallback onSend, onChanged;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          border: Border(top: BorderSide(color: SonaGlass.line)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: SonaGlass.mist.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: SonaGlass.line),
                  ),
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: maxChars,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                        currentLength > maxChars - 500
                            ? Text('$currentLength / $maxLength', style: SonaGlass.label(size: 9, c: SonaGlass.soft))
                            : const SizedBox.shrink(),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    onChanged: (_) => onChanged(),
                    style: SonaGlass.body(size: 13.5, c: SonaGlass.ink, h: 1.4),
                    decoration: InputDecoration(
                      hintText: sending ? 'SONA répond…' : 'Posez votre question…',
                      hintStyle: SonaGlass.body(size: 13, c: SonaGlass.soft),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Envoyer le message',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: canSend ? onSend : null,
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        gradient: canSend ? const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]) : null,
                        color: canSend ? null : SonaGlass.mist,
                        shape: BoxShape.circle,
                        boxShadow: canSend ? SonaGlass.shadow(0.16) : null,
                      ),
                      child: sending
                          ? const Padding(
                              padding: EdgeInsets.all(13),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(Icons.arrow_upward_rounded, size: 20, color: canSend ? Colors.white : SonaGlass.soft),
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              'SONA peut se tromper. Vérifiez les informations importantes.',
              style: SonaGlass.label(size: 9, c: SonaGlass.soft),
            ),
          ]),
        ),
      );
}
