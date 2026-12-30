// lib/presentation/thix_ia/pages/chat_page.dart
// NYIKA IA — Business Copilot v2 (thème « Iris » — design inchangé).
// ─────────────────────────────────────────────────────────────────────────────
// Logique métier préservée : chatProvider (sendMessage / clear / historique).
// ★ v2 — améliorations techniques (zéro changement visuel, zéro dépendance neuve) :
//  • Copilot ancré : digest automatique (projet + mémoire + analyses + documents)
//    injecté à chaque question via Edge Function thix_copilot.
//  • Modes : Recherche web (Tavily → sources [S#] datées, cliquables, persistées
//    en metadata) et Docs IA (RAG pgvector → extraits [D#]).
//  • Annulation réelle de la génération (sendGrounded + cancelled()).
//  • Brouillon persisté (SharedPreferences) — restauré au retour sur la page.
//  • Garde offline (connectivity_plus), historique borné (12 × 1500 car.).
//  • Dictée (speech_to_text, locale FR/EN/SW) + écoute des réponses (TTS mp3).
//  • Par réponse : Mémoire (avec provenance), Sauvegarder en Analyses ('copilot'),
//    Extraire des actions → vraies tâches Exécution (bridge, dédup) et/ou Mémoire.
//  • Export conversation : copier / Markdown / PDF. cacheExtent scroll.
// Prérequis : chat_provider.sendGrounded, services/copilot_service.dart,
// services/copilot_execution_bridge.dart, Edge thix_copilot déployée.
// ─────────────────────────────────────────────────────────────────────────────
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_message.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/copilot_execution_bridge.dart';
import '../services/copilot_service.dart';
import 'analysis_report_page.dart';

// ── Design tokens « Iris » (INCHANGÉS) ───────────────────────────────────
abstract final class SonaDesign {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const mist = Color(0xFFF4F1FB);
  static const iris = Color(0xFF6C4CF1);
  static const orchid = Color(0xFFA45CF6);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);
  static const amber = Color(0xFFE8833A);
  static const rSm = 10.0;
  static const rMd = 14.0;
  static const rLg = 20.0;
  static const maxW = 720.0;
  static const grad = LinearGradient(
    colors: [iris, orchid],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static TextStyle text(double s, {Color c = ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
      TextStyle(fontSize: s, color: c, fontWeight: w, height: h, letterSpacing: ls);
}

abstract final class _C {
  static const bg = SonaDesign.bg;
  static const ink = SonaDesign.ink;
  static const soft = SonaDesign.soft;
  static const line = SonaDesign.line;
  static const mist = SonaDesign.mist;
  static const iris = SonaDesign.iris;
  static const orchid = SonaDesign.orchid;
  static const coral = SonaDesign.coral;
  static const mint = SonaDesign.mint;
  static const amber = SonaDesign.amber;
  static const rSm = SonaDesign.rSm;
  static const rMd = SonaDesign.rMd;
  static const rLg = SonaDesign.rLg;
  static const maxW = SonaDesign.maxW;
  static const grad = SonaDesign.grad;
}

TextStyle _ts(double s, {Color c = _C.ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
    SonaDesign.text(s, c: c, w: w, h: h, ls: ls);

List<BoxShadow> _shadow([double s = 0.08]) => [
      BoxShadow(color: _C.iris.withValues(alpha: s), blurRadius: 12, blurStyle: BlurStyle.outer),
    ];

// ── Langue ───────────────────────────────────────────────────────────────
String? _selLang;
String _langCode(BuildContext c) =>
    _selLang ?? Localizations.maybeLocaleOf(c)?.languageCode ?? 'fr';
String _s(BuildContext c, String fr, String en, [String? sw]) =>
    switch (_langCode(c)) { 'fr' => fr, 'sw' => sw ?? en, _ => en };

// ── Formatters cachés (zéro allocation par build) ────────────────────────
final _timeFmt = DateFormat('HH:mm');
final _dayFmt = DateFormat('dd/MM/yyyy');

// ── Composants Iris locaux (INCHANGÉS) ───────────────────────────────────
class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = EdgeInsets.zero, this.radius = _C.rMd, this.blur = false});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: blur ? 0.6 : 0.78),
        borderRadius: r,
        border: Border.all(color: Colors.white, width: 1.1),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (blur) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: _shadow()),
      child: ClipRRect(borderRadius: r, child: body),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.icon, this.onTap});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _C.iris.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(_C.rSm),
        border: Border.all(color: _C.iris.withValues(alpha: 0.18)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: _C.iris),
          const SizedBox(width: 5),
        ],
        Text(label, style: _ts(11, c: _C.iris, w: FontWeight.w600)),
      ]),
    );
    return onTap != null
        ? InkWell(borderRadius: BorderRadius.circular(_C.rSm), onTap: onTap, child: child)
        : child;
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({required this.icon, this.onTap, this.tooltip, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(_C.rSm),
            onTap: onTap,
            child: Tooltip(
              message: tooltip ?? '',
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: color ?? _C.iris),
              ),
            ),
          ),
        ),
      );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value, this.height = 4});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: height,
          color: _C.iris,
          backgroundColor: _C.line,
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, this.subtitle, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _C.iris.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, size: 28, color: _C.iris),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: _ts(14, w: FontWeight.w700)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, textAlign: TextAlign.center, style: _ts(12, c: _C.soft, h: 1.4)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            _Btn(label: actionLabel!, onTap: onAction),
          ],
        ]),
      );
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, this.icon, this.onTap});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          height: 40,
          decoration: BoxDecoration(gradient: _C.grad, borderRadius: BorderRadius.circular(13)),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                ],
                Text(label, style: _ts(13, c: Colors.white, w: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
}

class _Halo extends StatelessWidget {
  const _Halo(this.color, this.size);
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)]),
            ),
          ),
        ),
      );
}

class _Scene extends StatelessWidget {
  const _Scene({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(children: [
        const Positioned(top: -80, right: -60, child: _Halo(_C.orchid, 200)),
        const Positioned(top: 150, left: -90, child: _Halo(_C.coral, 180)),
        child,
      ]);
}

// ── Page ─────────────────────────────────────────────────────────────────
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.projectCode, this.initialMessage});
  final String projectCode;
  final String? initialMessage;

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
  List<ChatMessage> _lastMessages = const [];

  // ★ v2 — Copilot ancré
  bool _research = false, _docs = false;
  bool _cancelSend = false;
  final _speech = stt.SpeechToText();
  bool _micAvailable = false, _listening = false;
  final _player = AudioPlayer();
  String? _playingId;
  bool _ttsBusy = false;
  SharedPreferences? _prefs;
  String get _draftKey => 'copilot_draft_${widget.projectCode}';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    // ✅ initialMessage (fix route) : envoi automatique après 1ʳᵉ frame
    if (widget.initialMessage != null && widget.initialMessage!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send(widget.initialMessage);
      });
    }
    // ★ v2 — audio, brouillon, dictée
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingId = null);
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      _prefs = p;
      final draft = p.getString(_draftKey);
      if (draft != null && draft.isNotEmpty && _input.text.isEmpty && widget.initialMessage == null) {
        setState(() => _input.text = draft);
      }
    });
    _speech.initialize(
      onStatus: (s) {
        if (mounted && (s == 'done' || s == 'notListening')) setState(() => _listening = false);
      },
      onError: (_) { if (mounted) setState(() => _listening = false); },
    ).then((ok) { if (mounted) setState(() => _micAvailable = ok); });
  }

  @override
  void dispose() {
    _speech.stop();
    _player.dispose();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final nearBottom = _scroll.position.pixels >= _scroll.position.maxScrollExtent - 140;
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
        content: Text(msg, style: _ts(12.5, c: Colors.white)),
        backgroundColor: error ? _C.coral : _C.iris,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rMd)),
        margin: const EdgeInsets.all(16),
      ));
  }

  // ★ v2 — envoi ancré (digest + recherche + docs), annulable, garde offline.
  Future<void> _send([String? text]) async {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty || _sending) return;
    if (ref.read(activeProjectProvider).value == null) {
      _toast(
          _s(context, 'Sélectionnez un projet pour discuter avec le copilot.',
              'Select a project to chat with the copilot.', 'Chagua mradi kuzungumza na copilot.'),
          error: true);
      return;
    }
    final conn = await Connectivity().checkConnectivity();
    if (conn.contains(ConnectivityResult.none)) {
      _toast(_s(context, 'Hors ligne — reconnectez-vous pour interroger SONA.',
          'Offline — reconnect to ask SONA.', 'Nje ya mtandao — unganisha tena.'), error: true);
      return;
    }
    if (_listening) { await _speech.stop(); setState(() => _listening = false); }
    setState(() { _sending = true; _cancelSend = false; _error = null; _failedDraft = null; });
    _input.clear();
    _prefs?.remove(_draftKey);
    final lang = _langCode(context);
    final copilot = ref.read(copilotServiceProvider);
    final digest = copilot.buildDigest(ref);
    try {
      await ref.read(chatProvider.notifier).sendGrounded(
        content: t,
        userMetadata: {'research': _research, 'docs': _docs, 'lang': lang},
        cancelled: () => _cancelSend,
        cancelNote: _s(context, 'Génération annulée.', 'Generation cancelled.', 'Uzalishaji umeghairiwa.'),
        aiCall: (history) => copilot.ask(
          projectCode: widget.projectCode, message: t, history: history,
          digest: digest, research: _research, docs: _docs, lang: lang,
        ),
        buildAiMetadata: (res) => {
          'engine': 'thix_copilot', 'question': t,
          'research': _research, 'docs': _docs,
          if (res.search?['sources'] != null) 'sources': res.search!['sources'],
          if (res.meta?['doc_hits'] != null) 'doc_hits': res.meta!['doc_hits'],
          if (res.provider != null) 'provider': res.provider,
          if (res.model != null) 'model': res.model,
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _s(
              context,
              'Envoi impossible. Vérifiez votre connexion puis réessayez.',
              'Could not send. Check your connection and retry.',
              'Imeshindwa kutuma. Angalia mtandao kisha ujaribu tena.');
          _failedDraft = t;
        });
        _input.text = t;
      }
    } finally {
      if (mounted) {
        setState(() { _sending = false; _cancelSend = false; });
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
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rLg)),
        title: Text(_s(ctx, 'Effacer la conversation ?', 'Clear conversation?', 'Futa mazungumzo?'),
            style: _ts(16, w: FontWeight.w700)),
        content: Text(
          _s(
              ctx,
              'Tout l’historique du copilot pour ce projet sera supprimé. Action irréversible.',
              'All copilot history for this project will be deleted. Irreversible action.',
              'Historia yote ya copilot ya mradi huu itafutwa. Hatua isiyoweza kutenduliwa.'),
          style: _ts(13, c: _C.soft, h: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_s(ctx, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(13, c: _C.soft, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_s(ctx, 'Effacer', 'Clear', 'Futa'), style: _ts(13, c: _C.coral, w: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(chatProvider.notifier).clear();
      _lastMessages = const [];
      _toast(_s(context, 'Conversation effacée.', 'Conversation cleared.', 'Mazungumzo yamefutwa.'));
    } catch (e) {
      _toast('${_s(context, 'Effacement impossible :', 'Could not clear:', 'Imeshindwa kufuta:')} $e', error: true);
    }
  }

  Future<void> _copyMessage(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    HapticFeedback.selectionClick();
    _toast(_s(context, 'Réponse copiée.', 'Response copied.', 'Jibu limenakiliwa.'));
  }

  Future<void> _openLink(String href) async {
    final uri = Uri.tryParse(href);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _toast(_s(context, 'Lien impossible à ouvrir.', 'Could not open link.', 'Imeshindwa kufungua kiungo.'),
          error: true);
    }
  }

  // ── ★ v2 : Dictée ──
  Future<void> _toggleMic() async {
    if (!_micAvailable) {
      _toast(_s(context, 'Dictée indisponible sur cet appareil.',
          'Dictation unavailable on this device.', 'Uandishi wa sauti haupatikani.'), error: true);
      return;
    }
    if (_listening) { await _speech.stop(); setState(() => _listening = false); return; }
    final locale = switch (_langCode(context)) { 'fr' => 'fr_FR', 'sw' => 'sw_KE', _ => 'en_US' };
    setState(() => _listening = true);
    await _speech.listen(
      localeId: locale,
      listenOptions: stt.SpeechListenOptions(partialResults: true, listenMode: stt.ListenMode.dictation),
      onResult: (r) {
        if (!mounted) return;
        setState(() {
          _input.text = r.recognizedWords;
          _input.selection = TextSelection.collapsed(offset: _input.text.length);
        });
        _prefs?.setString(_draftKey, _input.text);
      },
    );
  }

  // ── ★ v2 : Écouter une réponse (TTS serveur → audioplayers) ──
  Future<void> _toggleListen(ChatMessage m) async {
    if (_playingId == m.id) { await _player.stop(); setState(() => _playingId = null); return; }
    if (_ttsBusy) return;
    await _player.stop();
    setState(() { _ttsBusy = true; _playingId = m.id; });
    try {
      final bytes = await ref.read(copilotServiceProvider).tts(m.content);
      if (!mounted || _playingId != m.id) return;
      await _player.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
    } catch (e) {
      if (mounted) { setState(() => _playingId = null); _toast('$e', error: true); }
    } finally {
      if (mounted) setState(() => _ttsBusy = false);
    }
  }

  // ── ★ v2 : Mémoire projet (avec provenance) ──
  Future<void> _saveToMemory(ChatMessage m) async {
    String type = 'recommendation';
    final ctrl = TextEditingController(
        text: m.content.length > 1200 ? '${m.content.substring(0, 1200)}…' : m.content);
    final ok = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rLg)),
      builder: (c) => StatefulBuilder(builder: (c, setS) => Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_s(context, 'Mémoriser (avec provenance)', 'Save to memory (with provenance)',
              'Hifadhi kwenye kumbukumbu'), style: _ts(15, w: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (k, fr, en) in const [
              ('decision', 'Décision validée', 'Validated decision'),
              ('recommendation', 'Recommandation', 'Recommendation'),
              ('preference', 'Préférence', 'Preference'),
              ('goal', 'Objectif', 'Goal'),
              ('note', 'Note', 'Note'),
            ])
              _Chip(
                  label: '${type == k ? '✓ ' : ''}${_s(context, fr, en)}',
                  icon: Icons.label_rounded,
                  onTap: () => setS(() => type = k)),
          ]),
          const SizedBox(height: 8),
          TextField(controller: ctrl, maxLines: 6, style: _ts(12.5, h: 1.4),
            decoration: InputDecoration(filled: true, fillColor: _C.mist,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(_C.rSm),
                  borderSide: const BorderSide(color: _C.line)))),
          const SizedBox(height: 10),
          _Btn(label: _s(context, 'Enregistrer en mémoire', 'Save to memory', 'Hifadhi'),
              icon: Icons.psychology_rounded, onTap: () => Navigator.pop(c, ctrl.text.trim().isNotEmpty)),
        ]),
      )),
    );
    if (ok == true && mounted) {
      try {
        final sources = (m.metadata['sources'] as List?)?.whereType<Map>().toList() ?? const [];
        await ref.read(projectMemoryProvider.notifier).addFact(
          type: type,
          content: '【COPILOT】 ${ctrl.text.trim()}',
          sourceName: 'Copilot SONA${m.metadata['model'] != null ? ' · ${m.metadata['model']}' : ''}',
          sourceUrl: sources.isNotEmpty ? sources.first['url']?.toString() : null,
          confidence: type == 'decision' ? 0.9 : 0.7,
        );
        _toast(_s(context, 'Ajouté à la Mémoire projet.', 'Saved to project Memory.', 'Imehifadhiwa kwenye kumbukumbu.'));
      } catch (e) { _toast('$e', error: true); }
    }
    ctrl.dispose();
  }

  // ── ★ v2 : Sauvegarder comme analyse (type 'copilot') ──
  Future<void> _saveAsAnalysis(ChatMessage m) async {
    try {
      final repo = ref.read(analysisRepositoryProvider);
      final question = m.metadata['question']?.toString() ?? 'Conversation copilot';
      final title = 'Copilot · ${question.length > 60 ? '${question.substring(0, 60)}…' : question}';
      final row = await repo.startAnalysis(
        projectCode: widget.projectCode, type: 'copilot', title: title,
        payload: {'engine': 'thix_copilot'},
      );
      await repo.completeAnalysis(analysisId: row.id, result: {
        'engine': 'thix_copilot', 'content': m.content, 'question': question,
        if (m.metadata['sources'] != null) 'sources': m.metadata['sources'],
        if (m.metadata['provider'] != null) 'provider': m.metadata['provider'],
        if (m.metadata['model'] != null) 'model': m.metadata['model'],
        'options': {'research': m.metadata['research'] == true, 'docs': m.metadata['docs'] == true},
      });
      await ref.read(analysesProvider.notifier).refresh();
      if (!mounted) return;
      final rowId = row.id;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(_s(context, 'Réponse sauvegardée dans Analyses.', 'Saved to Analyses.',
              'Imehifadhiwa kwenye Uchambuzi.'), style: _ts(12.5, c: Colors.white)),
          backgroundColor: _C.iris,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rMd)),
          margin: const EdgeInsets.all(16),
          action: SnackBarAction(
            label: _s(context, 'Voir', 'View', 'Ona'),
            textColor: Colors.white,
            onPressed: () {
              if (!mounted) return;
              final list = ref.read(analysesProvider).value ?? const <ProjectAnalysis>[];
              ProjectAnalysis? fresh;
              for (final x in list) {
                if (x.id == rowId) { fresh = x; break; }
              }
              if (fresh != null) {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => AnalysisReportPage(analysis: fresh!)));
              }
            },
          ),
        ));
    } catch (e) { _toast('$e', error: true); }
  }

  // ── ★ v2 : Extraire des actions → Exécution (vraies tâches) et/ou Mémoire ──
  Future<void> _extractActions(ChatMessage m) async {
    _toast(_s(context, 'Extraction des actions…', 'Extracting actions…', 'Inatoa hatua…'));
    try {
      final actions = await ref.read(copilotServiceProvider).extractActions(m.content);
      if (!mounted) return;
      if (actions.isEmpty) {
        _toast(_s(context, 'Aucune action concrète détectée.', 'No concrete action found.', 'Hakuna hatua.'));
        return;
      }
      final selected = List<bool>.filled(actions.length, true);
      String dest = 'execution'; // execution | memory | both
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(builder: (c, setS) => AlertDialog(
          backgroundColor: Colors.white, surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_C.rLg)),
          title: Text(_s(context, 'Actions à créer', 'Actions to create', 'Hatua za kuunda'),
              style: _ts(15, w: FontWeight.w700)),
          content: SizedBox(width: 440, child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                _Chip(icon: Icons.rocket_launch_rounded,
                    label: dest == 'execution' ? '✓ Exécution' : 'Exécution',
                    onTap: () => setS(() => dest = 'execution')),
                _Chip(icon: Icons.psychology_rounded,
                    label: dest == 'memory' ? '✓ Mémoire' : 'Mémoire',
                    onTap: () => setS(() => dest = 'memory')),
                _Chip(icon: Icons.done_all_rounded,
                    label: dest == 'both' ? '✓ Les deux' : 'Les deux',
                    onTap: () => setS(() => dest = 'both')),
              ]),
              const SizedBox(height: 8),
              for (var i = 0; i < actions.length; i++)
                CheckboxListTile(
                  dense: true, contentPadding: EdgeInsets.zero, activeColor: _C.iris,
                  value: selected[i],
                  onChanged: (v) => setS(() => selected[i] = v ?? false),
                  title: Text(actions[i]['title']?.toString() ?? '',
                      style: _ts(12.5, w: FontWeight.w600)),
                  subtitle: Text([
                    if ((actions[i]['category']?.toString() ?? '').isNotEmpty) actions[i]['category'].toString(),
                    if ((actions[i]['priority']?.toString() ?? '').isNotEmpty) 'priorité ${actions[i]['priority']}',
                    if ((actions[i]['due_hint']?.toString() ?? '').isNotEmpty) actions[i]['due_hint'].toString(),
                  ].join(' · '), style: _ts(10.5, c: _C.soft)),
                ),
            ]),
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false),
                child: Text(_s(context, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(12.5, c: _C.soft))),
            TextButton(onPressed: () => Navigator.pop(c, true),
                child: Text(_s(context, 'Créer', 'Create', 'Unda'), style: _ts(12.5, c: _C.iris, w: FontWeight.w700))),
          ],
        )),
      );
      if (ok != true || !mounted) return;

      final chosen = <Map<String, dynamic>>[
        for (var i = 0; i < actions.length; i++) if (selected[i]) actions[i],
      ];
      if (chosen.isEmpty) return;
      final question = m.metadata['question']?.toString();

      // 1) Exécution : vraies tâches (dédup + catégorie + échéance indicative).
      if (dest == 'execution' || dest == 'both') {
        final r = await CopilotExecutionBridge(ref).pushActions(
          projectCode: widget.projectCode, actions: chosen, sourceQuestion: question,
        );
        _toast(_s(context,
            '${r.created} tâche(s) Exécution créée(s)'
            '${r.skipped > 0 ? ' · ${r.skipped} doublon(s) ignoré(s)' : ''}'
            '${r.failed > 0 ? ' · ${r.failed} échec(s)' : ''}.',
            '${r.created} task(s) created · ${r.skipped} duplicate(s) skipped · ${r.failed} failed.'),
            error: r.created == 0 && r.failed > 0);
      }

      // 2) Mémoire : trace des recommandations (dédup repository v2).
      if (dest == 'memory' || dest == 'both') {
        var n = 0;
        for (final a in chosen) {
          await ref.read(projectMemoryProvider.notifier).addFact(
            type: 'recommendation',
            content: '【ACTION】 ${a['title']}'
                '${(a['rationale']?.toString() ?? '').isNotEmpty ? ' — ${a['rationale']}' : ''}'
                ' (priorité ${a['priority'] ?? 'medium'}'
                '${(a['due_hint']?.toString() ?? '').isNotEmpty ? ', ${a['due_hint']}' : ''})',
            sourceName: 'Copilot SONA',
            confidence: 0.7,
          );
          n++;
        }
        if (dest == 'memory') {
          _toast(_s(context, '$n action(s) en mémoire.', '$n action(s) saved.', 'Hatua $n zimehifadhiwa.'));
        }
      }
    } catch (e) { _toast('$e', error: true); }
  }

  // ── ★ v2 : Export conversation ──
  Future<void> _exportConversation() async {
    final messages = ref.read(chatProvider).value ?? const <ChatMessage>[];
    if (messages.isEmpty) return;
    final md = messages.map((m) {
      final who = m.isUser ? 'Moi' : (m.isSystem ? 'Système' : 'SONA');
      final time = m.createdAt == null ? '' : ' (${_dayFmt.format(m.createdAt!)} ${_timeFmt.format(m.createdAt!)})';
      return '**$who$time**\n\n${m.content}';
    }).join('\n\n---\n\n');
    await showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(_C.rLg))),
      builder: (c) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_s(context, 'Exporter la conversation', 'Export conversation', 'Hamisha mazungumzo'),
              style: _ts(15, w: FontWeight.w700)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Chip(icon: Icons.copy_rounded, label: _s(context, 'Copier tout', 'Copy all', 'Nakili yote'),
                onTap: () { Navigator.pop(c); _copyMessage(md); }),
            _Chip(icon: Icons.description_rounded, label: 'Markdown (.md)', onTap: () async {
              Navigator.pop(c);
              await Share.shareXFiles([XFile.fromData(Uint8List.fromList(utf8.encode(md)),
                  name: 'copilot_${widget.projectCode}.md', mimeType: 'text/markdown')]);
            }),
            _Chip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onTap: () async {
              Navigator.pop(c);
              try {
                pw.Font reg, bold;
                try { reg = await PdfGoogleFonts.notoSansRegular(); bold = await PdfGoogleFonts.notoSansBold(); }
                catch (_) { reg = pw.Font.helvetica(); bold = pw.Font.helveticaBold(); }
                final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold), author: 'NYIKA IA');
                doc.addPage(pw.MultiPage(
                  pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(32),
                  build: (_) => [
                    pw.Text('Copilot SONA — ${widget.projectCode}',
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 12),
                    for (final m in messages) ...[
                      pw.Text(m.isUser ? 'Moi' : (m.isSystem ? 'Système' : 'SONA'),
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.deepPurple)),
                      pw.Paragraph(text: m.content.replaceAll('**', '').replaceAll('`', ''),
                          style: const pw.TextStyle(fontSize: 10)),
                      pw.SizedBox(height: 6),
                    ],
                  ],
                ));
                await Printing.sharePdf(bytes: await doc.save(), filename: 'copilot_${widget.projectCode}.pdf');
              } catch (e) { _toast('$e', error: true); }
            }),
          ]),
        ]),
      )),
    );
  }

  List<_Entry> _buildEntries(List<ChatMessage> messages) {
    final entries = <_Entry>[];
    String? lastDay;
    for (final m in messages) {
      final day = m.createdAt == null ? null : _dayFmt.format(m.createdAt!);
      if (day != null && day != lastDay) {
        entries.add(_Entry.day(day));
        lastDay = day;
      }
      entries.add(_Entry.message(m));
    }
    if (_sending) entries.add(_Entry.typing());
    return entries;
  }

  Widget _langSelector() {
    final current = _langCode(context);
    final label = switch (current) { 'fr' => 'FR', 'sw' => 'SW', _ => 'EN' };
    return PopupMenuButton<String>(
      tooltip: _s(context, 'Langue', 'Language', 'Lugha'),
      initialValue: current,
      onSelected: (v) => setState(() => _selLang = v),
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (_) => [
        _langItem('fr', 'Français', '🇫🇷'),
        _langItem('en', 'English', '🇬🇧'),
        _langItem('sw', 'Kiswahili', '🇹🇿'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _C.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language_rounded, size: 13, color: _C.iris),
          const SizedBox(width: 4),
          Text(label, style: _ts(9.5, c: _C.iris, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _langItem(String code, String label, String flag) => PopupMenuItem<String>(
        value: code,
        height: 36,
        child: Row(children: [
          Text(flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(label, style: _ts(12, w: FontWeight.w600)),
        ]),
      );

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
      backgroundColor: _C.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        foregroundColor: _C.ink,
        // ✅ Top bar frosted (blur 22), identique à l'accueil
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.82),
                border: const Border(bottom: BorderSide(color: _C.line)),
              ),
            ),
          ),
        ),
        leading: Semantics(
          button: true,
          label: _s(context, 'Retour', 'Back', 'Nyuma'),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 20, color: _C.iris),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(_s(context, 'Copilot SONA', 'SONA Copilot', 'Copilot SONA'),
              style: _ts(15.5, w: FontWeight.w700, ls: -0.2)),
          Text(
            project?.name ?? widget.projectCode,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _ts(10.5, c: _C.soft),
          ),
        ]),
        actions: [
          _langSelector(),
          const SizedBox(width: 4),
          if (messages.isNotEmpty)
            _IconBtn(
              icon: Icons.ios_share_rounded,
              tooltip: _s(context, 'Exporter la conversation', 'Export conversation', 'Hamisha'),
              color: _C.soft,
              onTap: _exportConversation,
            ),
          _IconBtn(
            icon: Icons.refresh_rounded,
            tooltip: _s(context, 'Recharger l’historique', 'Reload history', 'Pakia upya historia'),
            color: _C.soft,
            onTap: () => ref.invalidate(chatProvider),
          ),
          if (messages.isNotEmpty)
            _IconBtn(
              icon: Icons.delete_outline_rounded,
              tooltip: _s(context, 'Effacer la conversation', 'Clear conversation', 'Futa mazungumzo'),
              color: _C.coral,
              onTap: _confirmClear,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _Scene(
        child: Column(children: [
          if (_error != null)
            _ErrorBanner(
              message: _error!,
              onRetry: _failedDraft == null ? null : () => _send(_failedDraft),
              onDismiss: () => setState(() { _error = null; _failedDraft = null; }),
            ),
          Expanded(
            child: project == null
                ? Center(
                    child: _Empty(
                      icon: Icons.folder_open_rounded,
                      title: _s(context, 'Aucun projet actif', 'No active project', 'Hakuna mradi hai'),
                      subtitle: _s(
                          context,
                          'Sélectionnez ou créez un projet pour discuter avec votre copilot.',
                          'Select or create a project to chat with your copilot.',
                          'Chagua au unda mradi kuzungumza na copilot wako.'),
                    ),
                  )
                : chatAsync.isLoading && messages.isEmpty
                    ? const _LoadingState()
                    : chatAsync.hasError && messages.isEmpty
                        ? Center(
                            child: _Empty(
                              icon: Icons.wifi_off_rounded,
                              title: _s(context, 'Historique indisponible', 'History unavailable', 'Historia haipatikani'),
                              subtitle: _s(context, 'Vérifiez votre connexion puis réessayez.',
                                  'Check your connection and retry.', 'Angalia mtandao kisha ujaribu tena.'),
                              actionLabel: _s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
                              onAction: () => ref.invalidate(chatProvider),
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
                                  cacheExtent: 800,
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                                  itemCount: entries.length,
                                  itemBuilder: (_, i) {
                                    final e = entries[i];
                                    if (e.day != null) return _DaySeparator(label: e.day!);
                                    if (e.typing) {
                                      return Row(children: [
                                        const _TypingBubble(),
                                        const SizedBox(width: 8),
                                        if (_cancelSend)
                                          Text(_s(context, 'Annulation…', 'Cancelling…', 'Inaghairi…'),
                                              style: _ts(10.5, c: _C.soft, w: FontWeight.w600))
                                        else
                                          _Chip(
                                            icon: Icons.close_rounded,
                                            label: _s(context, 'Annuler', 'Cancel', 'Ghairi'),
                                            onTap: () => setState(() => _cancelSend = true),
                                          ),
                                      ]);
                                    }
                                    final m = e.message!;
                                    if (m.isSystem) return _SystemBubble(content: m.content);
                                    if (m.isUser) return _UserBubble(message: m);
                                    return _AiBubble(
                                      message: m,
                                      onCopy: _copyMessage,
                                      onLink: _openLink,
                                      onMemory: () => _saveToMemory(m),
                                      onSave: () => _saveAsAnalysis(m),
                                      onActions: () => _extractActions(m),
                                      onListen: () => _toggleListen(m),
                                      playing: _playingId == m.id,
                                      ttsBusy: _ttsBusy && _playingId == m.id,
                                    );
                                  },
                                ),
                                if (_showJump)
                                  Positioned(
                                    left: 0, right: 0, bottom: 10,
                                    child: Center(
                                      child: _Chip(
                                        icon: Icons.arrow_downward_rounded,
                                        label: _s(context, 'Derniers messages', 'Latest messages', 'Ujumbe wa hivi karibuni'),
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
            onChanged: () {
              setState(() {});
              _prefs?.setString(_draftKey, _input.text);
            },
            research: _research,
            docs: _docs,
            onToggleResearch: () => setState(() => _research = !_research),
            onToggleDocs: () => setState(() => _docs = !_docs),
            onMic: _toggleMic,
            listening: _listening,
            micAvailable: _micAvailable,
            memoryCount: ref.watch(projectFactsProvider).length,
            analysesCount: (ref.watch(analysesProvider).value ?? const []).where((a) => a.isCompleted).length,
            docsCount: (ref.watch(documentsProvider).value ?? const []).length,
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
          Expanded(child: Divider(color: _C.line, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, style: _ts(10, c: _C.soft, w: FontWeight.w600)),
          ),
          Expanded(child: Divider(color: _C.line, height: 1)),
        ]),
      );
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt == null ? null : _timeFmt.format(message.createdAt!);
    return Semantics(
      label: 'Votre message',
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          // ✅ Dégradé iris → orchidée (cohérent avec CTA accueil)
          decoration: BoxDecoration(
            gradient: _C.grad,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
            boxShadow: _shadow(0.12),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Text(message.content, style: _ts(13.5, c: Colors.white, h: 1.45)),
            if (time != null) ...[
              const SizedBox(height: 4),
              Text(time, style: _ts(9, c: Colors.white.withValues(alpha: 0.75), w: FontWeight.w600)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _AiBubble extends StatelessWidget {
  const _AiBubble({
    required this.message,
    required this.onCopy,
    required this.onLink,
    this.onMemory,
    this.onSave,
    this.onActions,
    this.onListen,
    this.playing = false,
    this.ttsBusy = false,
  });
  final ChatMessage message;
  final ValueChanged<String> onCopy, onLink;
  final VoidCallback? onMemory, onSave, onActions, onListen;
  final bool playing, ttsBusy;

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt == null ? null : _timeFmt.format(message.createdAt!);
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
              topLeft: Radius.circular(6),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: _C.line),
            boxShadow: _shadow(0.05),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: _C.iris.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Icon(Icons.auto_awesome_rounded, size: 12, color: _C.iris),
              ),
              const SizedBox(width: 7),
              Text('SONA', style: _ts(10.5, c: _C.iris, w: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            // ✅ RepaintBoundary : isole le repaint du Markdown
            RepaintBoundary(
              child: MarkdownBody(
                data: message.content,
                selectable: true,
                shrinkWrap: true,
                styleSheet: MarkdownStyleSheet(
                  p: _ts(13.5, c: _C.ink, h: 1.5),
                  strong: _ts(13.5, c: _C.ink, w: FontWeight.w800),
                  em: _ts(13.5, c: _C.ink).copyWith(fontStyle: FontStyle.italic),
                  a: _ts(13.5, c: _C.iris, w: FontWeight.w700),
                  h1: _ts(16, w: FontWeight.w700),
                  h2: _ts(15, w: FontWeight.w700),
                  h3: _ts(14, w: FontWeight.w700),
                  listBullet: _ts(13.5, c: _C.iris),
                  code: _ts(12, c: _C.iris).copyWith(fontFamily: 'monospace', backgroundColor: _C.mist),
                  blockquoteDecoration: BoxDecoration(
                    color: _C.mist,
                    borderRadius: BorderRadius.circular(8),
                    border: const Border(left: BorderSide(color: _C.iris, width: 3)),
                  ),
                  blockquotePadding: const EdgeInsets.all(10),
                ),
                onTapLink: (_, href, __) {
                  if (href != null) onLink(href);
                },
              ),
            ),
            const SizedBox(height: 4),
            Row(children: [
              if (time != null) Text(time, style: _ts(9, c: _C.soft, w: FontWeight.w600)),
              const Spacer(),
              if (onListen != null)
                Tooltip(
                  message: _s(context, 'Écouter', 'Listen', 'Sikiliza'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: ttsBusy ? null : onListen,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: ttsBusy
                          ? const SizedBox(width: 14, height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _C.iris))
                          : Icon(playing ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                              size: 14, color: playing ? _C.iris : _C.soft),
                    ),
                  ),
                ),
              if (onActions != null)
                Tooltip(
                  message: _s(context, 'Extraire des tâches', 'Extract tasks', 'Toa hatua'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onActions,
                    child: const Padding(padding: EdgeInsets.all(6),
                      child: Icon(Icons.checklist_rounded, size: 14, color: _C.soft)),
                  ),
                ),
              if (onSave != null)
                Tooltip(
                  message: _s(context, 'Sauvegarder en analyse', 'Save as analysis', 'Hifadhi uchambuzi'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onSave,
                    child: const Padding(padding: EdgeInsets.all(6),
                      child: Icon(Icons.bookmark_add_rounded, size: 14, color: _C.soft)),
                  ),
                ),
              if (onMemory != null)
                Tooltip(
                  message: _s(context, 'Envoyer en Mémoire projet', 'Send to project Memory', 'Tuma kwenye kumbukumbu'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onMemory,
                    child: const Padding(padding: EdgeInsets.all(6),
                      child: Icon(Icons.psychology_rounded, size: 14, color: _C.soft)),
                  ),
                ),
              Tooltip(
                message: _s(context, 'Copier la réponse', 'Copy response', 'Nakili jibu'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onCopy(message.content),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.copy_rounded, size: 14, color: _C.soft),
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
          decoration: BoxDecoration(color: _C.mist, borderRadius: BorderRadius.circular(10)),
          child: Text(content, style: _ts(11, c: _C.soft)),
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
            border: Border.all(color: _C.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const _Dots(),
            const SizedBox(width: 8),
            Text(_s(context, 'SONA réfléchit…', 'SONA is thinking…', 'SONA anafikiri…'),
                style: _ts(11, c: _C.soft, w: FontWeight.w600)),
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
  void dispose() {
    _c.dispose();
    super.dispose();
  }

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
        width: 6,
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: _C.iris.withValues(alpha: opacity),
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
    final prompts = <(IconData, String)>[
      (Icons.flag_rounded, _s(context, 'Quelles sont mes 3 prochaines actions prioritaires ?',
          'What are my top 3 next actions?', 'Hatua zipi 3 za kwanza zinazofuata?')),
      (Icons.shield_rounded, _s(context, 'Quels sont les risques les plus graves de mon projet ?',
          'What are the most serious risks in my project?', 'Hatari kubwa za mradi wangu ni zipi?')),
      (Icons.diamond_rounded, _s(context, 'Comment améliorer mon offre et ma différenciation ?',
          'How can I improve my offer and differentiation?', 'Ninawezaje kuboresha ofa yangu?')),
      (Icons.summarize_rounded, _s(context, 'Résume la situation actuelle de mon projet.',
          'Summarize the current state of my project.', 'Fupisha hali ya sasa ya mradi wangu.')),
    ];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _C.maxW),
            child: _Glass(
              blur: true,
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: _C.grad,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.forum_rounded, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(_s(context, 'Votre copilot d’affaires', 'Your business copilot', 'Copilot wako wa biashara'),
                        style: _ts(16, w: FontWeight.w700, ls: -0.2)),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(
                  _s(
                    context,
                    'Je connais le contexte de « $projectName » : analyses, mémoire et objectifs. Posez une question ou choisissez une suggestion. Les réponses sont indicatives — vérifiez toujours les chiffres importants.',
                    'I know the context of "$projectName": analyses, memory and objectives. Ask a question or pick a suggestion. Answers are indicative — always verify important figures.',
                    'Najua muktadha wa "$projectName": uchambuzi, kumbukumbu na malengo. Uliza swali au chagua pendekezo. Majibu ni ya mwongozo — hakikisha nambari muhimu.',
                  ),
                  style: _ts(12.5, c: _C.soft, h: 1.5),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (icon, label) in prompts)
                    _Chip(icon: icon, label: label, onTap: () => onPrompt(label)),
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
          color: _C.coral.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(_C.rMd),
          border: Border.all(color: _C.coral.withValues(alpha: 0.35)),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: _C.coral),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: _ts(11.5, c: _C.ink, h: 1.35))),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(_s(context, 'Réessayer', 'Retry', 'Jaribu tena'),
                  style: _ts(11.5, c: _C.coral, w: FontWeight.w700)),
            ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close_rounded, size: 15, color: _C.soft),
            tooltip: _s(context, 'Fermer', 'Close', 'Funga'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          ),
        ]),
      );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 180, child: _Progress(value: 0.15, height: 4)),
          const SizedBox(height: 12),
          Text(_s(context, 'Chargement de la conversation…', 'Loading conversation…', 'Inapakia mazungumzo…'),
              style: _ts(12, c: _C.soft)),
        ]),
      );
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.maxChars,
    required this.sending,
    required this.canSend,
    required this.onSend,
    required this.onChanged,
    this.research = false,
    this.docs = false,
    this.onToggleResearch,
    this.onToggleDocs,
    this.onMic,
    this.listening = false,
    this.micAvailable = false,
    this.memoryCount = 0,
    this.analysesCount = 0,
    this.docsCount = 0,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final int maxChars;
  final bool sending, canSend;
  final VoidCallback onSend, onChanged;
  final bool research, docs, listening, micAvailable;
  final VoidCallback? onToggleResearch, onToggleDocs, onMic;
  final int memoryCount, analysesCount, docsCount;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          border: const Border(top: BorderSide(color: _C.line)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ★ v2 : contexte projet + modes (mêmes composants Iris)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _Chip(icon: Icons.psychology_rounded,
                      label: '${_s(context, 'Mémoire', 'Memory', 'Kumbukumbu')} $memoryCount'),
                  const SizedBox(width: 6),
                  _Chip(icon: Icons.analytics_rounded,
                      label: '${_s(context, 'Analyses', 'Analyses', 'Uchambuzi')} $analysesCount'),
                  const SizedBox(width: 6),
                  _Chip(icon: Icons.folder_rounded,
                      label: '${_s(context, 'Docs', 'Docs', 'Nyaraka')} $docsCount'),
                  const SizedBox(width: 10),
                  _Chip(
                      icon: Icons.travel_explore_rounded,
                      label: research
                          ? '✓ ${_s(context, 'Recherche', 'Research', 'Utafiti')}'
                          : _s(context, 'Recherche', 'Research', 'Utafiti'),
                      onTap: onToggleResearch),
                  const SizedBox(width: 6),
                  _Chip(icon: Icons.description_rounded,
                      label: docs ? '✓ Docs IA' : 'Docs IA',
                      onTap: onToggleDocs),
                ]),
              ),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: _C.mist.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _C.line),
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
                            ? Text('$currentLength / $maxLength', style: _ts(9, c: _C.soft))
                            : const SizedBox.shrink(),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    onChanged: (_) => onChanged(),
                    style: _ts(13.5, c: _C.ink, h: 1.4),
                    decoration: InputDecoration(
                      hintText: sending
                          ? _s(context, 'SONA répond…', 'SONA is replying…', 'SONA anajibu…')
                          : _s(context, 'Posez votre question…', 'Ask your question…', 'Uliza swali lako…'),
                      hintStyle: _ts(13, c: _C.soft),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              // ★ v2 : dictée
              if (onMic != null) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: _s(context, 'Dictée vocale', 'Voice dictation', 'Uandishi wa sauti'),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: micAvailable ? onMic : null,
                      child: Ink(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: listening ? _C.iris : _C.mist,
                          border: Border.all(color: _C.line),
                        ),
                        child: Icon(listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                            size: 18, color: listening ? Colors.white : (micAvailable ? _C.iris : _C.soft)),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: _s(context, 'Envoyer le message', 'Send message', 'Tuma ujumbe'),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: canSend ? onSend : null,
                    child: Ink(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: canSend ? _C.grad : null,
                        color: canSend ? null : _C.mist,
                        shape: BoxShape.circle,
                        boxShadow: canSend ? _shadow(0.16) : null,
                      ),
                      child: sending
                          ? const Padding(
                              padding: EdgeInsets.all(13),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Icon(Icons.arrow_upward_rounded,
                              size: 20, color: canSend ? Colors.white : _C.soft),
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              _s(context, 'SONA peut se tromper. Vérifiez les informations importantes.',
                  'SONA can make mistakes. Verify important information.',
                  'SONA anaweza kukosea. Hakikisha taarifa muhimu.'),
              style: _ts(9, c: _C.soft),
            ),
          ]),
        ),
      );
}
