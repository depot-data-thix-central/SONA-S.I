// SONA S.I — Design & Prototype v2 (White Frosted Glass).
// ─────────────────────────────────────────────────────────────────────────────
// Correctif conservé : analyse réellement typée 'design' via la Edge Function
// thix_ai (AiService.call), persistée par analysisRepository.
//
// Nouveautés v2 (alignées sur les API réelles du dépôt) :
//  • Options de génération (livrables, plateforme, écrans, température,
//    provider IA, Mermaid, langue) persistées dans result_json.options
//    → régénération à l'identique, y compris sur les analyses échouées.
//  • Annulation réelle : AnalysesNotifier.cancelAnalysis + updateStatus
//    ('cancelled') ; le résultat IA en cours est ignoré, jamais persisté.
//  • Temps réel : AnalysisRepository.watchAnalysis (stream Supabase) pour
//    l'analyse active + polling adaptatif (backoff) + pause en arrière-plan.
//  • Export PDF (pdf + printing, déjà au pubspec), envoi en Mémoire projet
//    (projectMemoryProvider.addFact), copie, lecteur plein écran avec
//    sommaire H2 navigable, toggle brut/rendu et zoom typographique.
//  • Recherche débouncée, filtres statut, tri, stats, squelette shimmer,
//    bannière de génération (phases + chrono + GlassProgress), suppression
//    confirmée, raccourcis clavier, FAB retour haut, animations d'entrée.
//  • Fichiers design : vignettes (URLs signées cachées), aperçu zoomable,
//    filtres, statuts DocumentStatus, tailles.
//  • Carte Design Tokens : palette copiable, échelle typo, contrastes WCAG
//    calculés en direct. i18n FR/EN intégral. Zéro nouvelle dépendance.
// ─────────────────────────────────────────────────────────────────────────────
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../models/document.dart';
import '../models/project_analysis.dart';
import '../models/thix_project.dart';
import '../providers/analysis_provider.dart';
import '../providers/document_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/ai_service.dart';
import 'analysis_report_page.dart';

String _s(BuildContext c, String fr, String en) =>
    Localizations.localeOf(c).languageCode.toLowerCase() == 'fr' ? fr : en;

// ═══════════════════════════════════════════════════════════════════════════
// PALETTE DU DESIGN SYSTEM GÉNÉRÉ (direction artistique White Frosted Glass)
// ═══════════════════════════════════════════════════════════════════════════
class _PaletteToken {
  const _PaletteToken(this.name, this.hex, this.color, this.role);
  final String name, hex, role;
  final Color color;
}

const _kPalette = <_PaletteToken>[
  _PaletteToken('Fond', '#F8FAFC', Color(0xFFF8FAFC), 'Background'),
  _PaletteToken('Surface', '#FFFFFF', Color(0xFFFFFFFF), 'Cartes / verre'),
  _PaletteToken('Bleu profond', '#153B65', Color(0xFF153B65), 'Primaire'),
  _PaletteToken('Accent', '#477DAF', Color(0xFF477DAF), 'Liens / focus'),
  _PaletteToken('Or discret', '#C6A66B', Color(0xFFC6A66B), 'Highlights'),
  _PaletteToken('Encre', '#263445', Color(0xFF263445), 'Texte'),
];

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

int _words(String s) =>
    s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

String _contentOf(ProjectAnalysis a) =>
    a.resultJson?['content']?.toString() ?? a.summary ?? '';

String _timeAgo(BuildContext c, DateTime dt) {
  final d = DateTime.now().difference(dt);
  if (d.inSeconds < 60) return _s(c, 'à l’instant', 'just now');
  if (d.inMinutes < 60) return _s(c, 'il y a ${d.inMinutes} min', '${d.inMinutes} min ago');
  if (d.inHours < 24) return _s(c, 'il y a ${d.inHours} h', '${d.inHours} h ago');
  return DateFormat('dd/MM/yyyy').format(dt);
}

String _fmtBytes(int b) {
  if (b <= 0) return '—';
  if (b < 1024) return '$b o';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} Ko';
  return '${(b / (1024 * 1024)).toStringAsFixed(1)} Mo';
}

void _openLink(String text, String? href, String title) {
  if (href == null || href.isEmpty) return;
  final u = Uri.tryParse(href);
  if (u != null) unawaited(launchUrl(u, mode: LaunchMode.externalApplication));
}

MarkdownStyleSheet _mdStyle(BuildContext c, double s) => MarkdownStyleSheet(
      p: SonaGlass.body(size: 13 * s, c: SonaGlass.ink, h: 1.5),
      h1: SonaGlass.display(size: 19 * s, c: SonaGlass.deep),
      h2: SonaGlass.display(size: 16 * s),
      h3: SonaGlass.display(size: 14 * s),
      h4: SonaGlass.display(size: 13 * s, c: SonaGlass.deep),
      strong: SonaGlass.body(size: 13 * s, c: SonaGlass.ink, w: FontWeight.w700),
      em: SonaGlass.body(size: 13 * s, c: SonaGlass.ink).copyWith(fontStyle: FontStyle.italic),
      listBullet: SonaGlass.body(size: 13 * s, c: SonaGlass.deep),
      listIndent: 20,
      a: SonaGlass.body(size: 13 * s, c: SonaGlass.blue, w: FontWeight.w700),
      code: SonaGlass.body(size: 11.5 * s, c: SonaGlass.deep).copyWith(fontFamily: 'monospace'),
      codeblockDecoration: BoxDecoration(
        color: SonaGlass.mist,
        borderRadius: BorderRadius.circular(SonaGlass.rSm),
        border: Border.all(color: SonaGlass.line),
      ),
      blockquote: SonaGlass.body(size: 12.5 * s, c: SonaGlass.soft),
      blockquoteDecoration: BoxDecoration(
        color: SonaGlass.deep.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: SonaGlass.deep, width: 3)),
      ),
      horizontalRuleDecoration: const BoxDecoration(
        border: Border(top: BorderSide(color: SonaGlass.line)),
      ),
      tableHead: SonaGlass.label(size: 12 * s, c: SonaGlass.deep),
      tableBody: SonaGlass.body(size: 12 * s, c: SonaGlass.ink),
      tableBorder: TableBorder.all(color: SonaGlass.line, width: 0.8),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );

// ═══════════════════════════════════════════════════════════════════════════
// LIVRABLES & OPTIONS DE GÉNÉRATION
// ═══════════════════════════════════════════════════════════════════════════
enum _Deliverable {
  wireframes('wireframes', Icons.dashboard_customize_rounded, 'Wireframes', 'Wireframes'),
  userFlow('user_flow', Icons.alt_route_rounded, 'User flows', 'User flows'),
  uiGuidelines('ui_guidelines', Icons.palette_rounded, 'UI kit', 'UI kit'),
  tokens('design_tokens', Icons.style_rounded, 'Design tokens', 'Design tokens'),
  accessibility('accessibility', Icons.accessibility_new_rounded, 'Accessibilité', 'Accessibility'),
  motion('motion', Icons.animation_rounded, 'Motion & micro-interactions', 'Motion & micro-interactions'),
  microcopy('microcopy', Icons.text_fields_rounded, 'Microcopy UX', 'UX microcopy');

  const _Deliverable(this.key, this.icon, this.fr, this.en);
  final String key;
  final IconData icon;
  final String fr, en;

  String instruction(_DesignOptions o) => switch (this) {
        _Deliverable.wireframes =>
          'Wireframes textuels détaillés (zones, hiérarchie, composants, états loading/empty/error) pour ${o.screens} écrans clés.',
        _Deliverable.userFlow =>
          'User flows principaux : étapes, décisions, cas d’erreur et de succès.',
        _Deliverable.uiGuidelines =>
          'UI kit White Frosted Glass : cartes, boutons, chips, champs, navigation, élévation, flou et bordures.',
        _Deliverable.tokens =>
          'Design tokens complets : couleurs (hex + rôles), typographie (échelle), espacements (grille 4 pt), rayons, ombres, opacités du verre.',
        _Deliverable.accessibility =>
          'Audit accessibilité WCAG AA : contrastes ≥ 4.5:1, cibles tactiles ≥ 44 px, focus visibles, lecteurs d’écran, motion réduit.',
        _Deliverable.motion =>
          'Micro-interactions & motion : durées 150–300 ms, courbes, transitions d’écrans, feedback haptique.',
        _Deliverable.microcopy =>
          'Microcopy UX : titres, CTA, messages d’erreur et états vides, ton de voix cohérent.',
      };
}

class _DesignOptions {
  const _DesignOptions({
    required this.deliverables,
    this.platform = 'mobile',
    this.screens = 6,
    this.temperature = 0.4,
    this.mermaid = true,
    this.lang = 'auto',
    this.provider = ThixAiProvider.auto,
  });

  final Set<_Deliverable> deliverables;
  final String platform; // mobile | web | both
  final int screens;
  final double temperature;
  final bool mermaid;
  final String lang; // auto | fr | en
  final ThixAiProvider provider;

  static const defaults = _DesignOptions(deliverables: {
    _Deliverable.wireframes,
    _Deliverable.userFlow,
    _Deliverable.uiGuidelines,
    _Deliverable.accessibility,
  });

  Map<String, dynamic> toPayload() => {
        'deliverables': [for (final d in deliverables) d.key],
        'platform': platform,
        'screens': screens,
        'temperature': temperature,
        'mermaid': mermaid,
        'lang': lang,
        'provider': provider.name,
      };

  static _DesignOptions? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final keys = (raw['deliverables'] as List?)?.map((e) => e.toString()).toSet() ?? {};
      final del = _Deliverable.values.where((d) => keys.contains(d.key)).toSet();
      if (del.isEmpty) return null;
      return _DesignOptions(
        deliverables: del,
        platform: raw['platform']?.toString() ?? 'mobile',
        screens: raw['screens'] is num ? (raw['screens'] as num).round().clamp(3, 12).toInt() : 6,
        temperature: raw['temperature'] is num
            ? (raw['temperature'] as num).toDouble().clamp(0.2, 0.9).toDouble()
            : 0.4,
        mermaid: raw['mermaid'] != false,
        lang: raw['lang']?.toString() ?? 'auto',
        provider: ThixAiProvider.values.firstWhere(
          (p) => p.name == raw['provider']?.toString(),
          orElse: () => ThixAiProvider.auto,
        ),
      );
    } catch (_) {
      return null;
    }
  }
}

String _platformLabel(BuildContext c, String p) => switch (p) {
      'web' => _s(c, 'Web responsive', 'Responsive web'),
      'both' => _s(c, 'Mobile + Web', 'Mobile + Web'),
      _ => _s(c, 'Application mobile (iOS/Android)', 'Mobile app (iOS/Android)'),
    };

String _platformShort(String p) => switch (p) { 'web' => 'Web', 'both' => 'Mobile + Web', _ => 'Mobile' };

enum _GenPhase { idle, context, ai, save }

// ═══════════════════════════════════════════════════════════════════════════
// PAGE
// ═══════════════════════════════════════════════════════════════════════════
class DesignPage extends ConsumerStatefulWidget {
  const DesignPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<DesignPage> createState() => _DesignPageState();
}

enum _StatusFilter { all, completed, running, failed }

enum _DocFilter { all, images, design }

class _DesignPageState extends ConsumerState<DesignPage> with WidgetsBindingObserver {
  // Génération
  bool _generating = false;
  bool _cancelRequested = false;
  _GenPhase _phase = _GenPhase.idle;
  DateTime? _genStart;
  String? _activeRowId;
  ProjectAnalysis? _liveRow;
  StreamSubscription<ProjectAnalysis>? _liveSub;
  final Map<String, String> _errorsById = {};

  // Polling / cycle de vie
  Timer? _poll;
  int _pollTick = 0, _pollFails = 0;
  bool _appActive = true;
  bool _refreshing = false;
  List<ProjectAnalysis> _last = const [];

  // UI
  _DesignOptions _options = _DesignOptions.defaults;
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  String _query = '';
  _StatusFilter _filter = _StatusFilter.all;
  bool _sortDesc = true;
  bool _showTokens = false;
  _DocFilter _docFilter = _DocFilter.all;
  final _scrollCtrl = ScrollController();
  bool _showTopFab = false;
  final Map<String, Future<String>> _signedCache = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollCtrl.addListener(() {
      final show = _scrollCtrl.hasClients && _scrollCtrl.offset > 420;
      if (show != _showTopFab && mounted) setState(() => _showTopFab = show);
    });
    Future.microtask(() async {
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      if (!mounted) return;
      await _refresh();
      if (mounted) _syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _debounce?.cancel();
    _liveSub?.cancel();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appActive = true;
      unawaited(_refresh());
      _syncPolling(_last);
    } else {
      _appActive = false;
      _poll?.cancel();
      _poll = null;
    }
  }

  // ── Polling adaptatif : 8 s, backoff ×2/×4 en cas d'erreurs, arrêt à 6 ──
  void _syncPolling(List<ProjectAnalysis> list) {
    final running = list.any((a) => a.isRunning);
    if (running && _poll == null && _appActive) {
      _pollTick = 0;
      _pollFails = 0;
      _poll = Timer.periodic(const Duration(seconds: 8), (_) async {
        if (!mounted) return;
        _pollTick++;
        final factor = _pollFails >= 3 ? 4 : (_pollFails >= 1 ? 2 : 1);
        if (_pollTick % factor != 0) return;
        try {
          await ref.read(analysesProvider.notifier).refresh();
          _pollFails = 0;
        } catch (_) {
          _pollFails++;
          if (_pollFails >= 6) {
            _poll?.cancel();
            _poll = null;
          }
        }
      });
    } else if (!running && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      await Future.wait([
        ref.read(analysesProvider.notifier).refresh(),
        ref.read(documentsProvider.notifier).refresh(),
      ]);
    } catch (e) {
      _toast(_s(context, 'Rafraîchissement impossible : $e', 'Refresh failed: $e'), error: true);
    } finally {
      _refreshing = false;
    }
  }

  void _toast(String m, {bool error = false, SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(child: Text(m, style: SonaGlass.body(size: 12.5, c: Colors.white))),
        ]),
        backgroundColor: error ? SonaGlass.danger : SonaGlass.deep,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm)),
        margin: const EdgeInsets.all(16),
        action: action,
      ));
  }

  // ── Contexte projet (mémoire + fiche) ──
  String _buildContext(ThixProject? p) {
    final facts = ref.read(projectFactsProvider).take(8);
    final b = StringBuffer();
    if (p != null) {
      b.writeln('Projet : ${p.name}');
      b.writeln('Secteur : ${p.sector} · Pays : ${p.country}${p.city != null ? ' · Ville : ${p.city}' : ''}');
      if (p.summary != null && p.summary!.isNotEmpty) b.writeln('Idée : ${p.summary}');
    }
    if (facts.isNotEmpty) {
      b.writeln('Faits connus :');
      for (final f in facts) {
        b.writeln('- ${f.content}');
      }
    }
    return b.toString();
  }

  String _systemPrompt(_DesignOptions o) {
    final outLang = o.lang == 'auto'
        ? (Localizations.localeOf(context).languageCode.toLowerCase() == 'fr' ? 'français' : 'anglais')
        : (o.lang == 'fr' ? 'français' : 'anglais');
    final b = StringBuffer()
      ..writeln('Tu es un designer produit senior (mobile & web), expert design systems et accessibilité.')
      ..writeln('Direction artistique imposée : White Frosted Glass — fond #F8FAFC, surfaces blanc #FFFFFF, '
          'bleu profond #153B65, accent #477DAF, or discret #C6A66B, texte #263445. '
          'Verre dépoli : blancs translucides, bordures fines, flou léger, ombres douces.')
      ..writeln('Plateforme cible : ${_platformLabel(context, o.platform)}. Écrans clés à couvrir : ${o.screens}.')
      ..writeln('Livrables demandés (une section "##" par livrable, dans cet ordre) :');
    for (final d in _Deliverable.values.where(o.deliverables.contains)) {
      b.writeln('- ${d.fr} : ${d.instruction(o)}');
    }
    if (o.mermaid && o.deliverables.contains(_Deliverable.userFlow)) {
      b.writeln('Pour les user flows, fournis aussi un diagramme ```mermaid (flowchart TD)``` valide.');
    }
    b
      ..writeln('Contraintes : appuie-toi UNIQUEMENT sur le contexte fourni ; n’invente aucune donnée marché. '
          'Accessibilité WCAG AA : contraste ≥ 4.5:1, cibles tactiles ≥ 44 px, focus visibles, '
          'support lecteur d’écran, motion réduit.')
      ..writeln('Termine par une section "## Checklist QA" avec des cases à cocher markdown.')
      ..writeln('Réponds en $outLang, en markdown structuré, sans préambule.');
    return b.toString();
  }

  // ── Lancement d'une analyse 'design' via thix_ai ──
  Future<void> _startDesign({_DesignOptions? options}) async {
    if (_generating) return;
    final opts = options ?? _options;
    if (opts.deliverables.isEmpty) {
      _toast(_s(context, 'Sélectionnez au moins un livrable.', 'Select at least one deliverable.'), error: true);
      return;
    }
    setState(() {
      _generating = true;
      _cancelRequested = false;
      _phase = _GenPhase.context;
      _genStart = DateTime.now();
      _liveRow = null;
    });
    HapticFeedback.mediumImpact();
    final repo = ref.read(analysisRepositoryProvider);
    final ai = ref.read(aiServiceProvider);
    ProjectAnalysis? row;
    try {
      final created = await repo.startAnalysis(
        projectCode: widget.projectCode,
        type: 'design', // ★ le correctif : jamais 'finance'
        title: _s(context, 'Design UX/UI · ${opts.screens} écrans', 'UX/UI design · ${opts.screens} screens'),
        payload: {
          'engine': 'thix_ai',
          'deliverables': [for (final d in opts.deliverables) d.key],
          'options': opts.toPayload(),
        },
      );
      row = created;
      _activeRowId = created.id;
      // Temps réel sur la ligne active (progression / statut / annulation distante).
      _liveSub?.cancel();
      _liveSub = repo.watchAnalysis(created.id).listen((a) {
        if (!mounted) return;
        setState(() => _liveRow = a);
        if (!a.isRunning) {
          _liveSub?.cancel();
          _liveSub = null;
        }
      }, onError: (Object _) {/* repli : polling */});
      if (mounted) await _refresh();
      if (mounted) setState(() => _phase = _GenPhase.ai);

      final res = await ai.call(
        action: ThixAiAction.businessPlan, // même Edge Function que les autres modules
        projectCode: widget.projectCode,
        provider: opts.provider,
        temperature: opts.temperature,
        maxTokens: (3072 + 512 * opts.deliverables.length).clamp(3072, 8192).toInt(),
        systemPrompt: _systemPrompt(opts),
        message: 'Contexte du projet :\n${_buildContext(ref.read(activeProjectProvider).value)}\n\n'
            'Génère le design system complet selon les livrables demandés.',
      );

      if (_cancelRequested) {
        // Déjà marquée 'cancelled' en base : on ignore le résultat, on ne persiste rien.
        _toast(_s(context, 'Génération annulée — résultat ignoré.', 'Generation cancelled — result discarded.'));
      } else if (res.success && (res.content?.trim().isNotEmpty ?? false)) {
        if (mounted) setState(() => _phase = _GenPhase.save);
        final content = res.content!.trim();
        await repo.completeAnalysis(analysisId: created.id, result: {
          'content': content,
          'provider': res.provider,
          'model': res.model,
          'engine': 'thix_ai',
          'options': opts.toPayload(),
          if (res.usage != null) 'usage': res.usage,
          if (res.meta != null) 'meta': res.meta,
          'stats': {
            'words': _words(content),
            'chars': content.length,
            'duration_ms': DateTime.now().difference(_genStart!).inMilliseconds,
          },
        });
        _toast(
          _s(context, 'Design UX/UI généré', 'UX/UI design generated'),
          action: SnackBarAction(
            label: _s(context, 'Voir', 'View'),
            textColor: const Color(0xFFC6A66B),
            onPressed: () => _openReportById(created.id),
          ),
        );
      } else {
        final err = res.error ?? _s(context, 'Réponse IA vide', 'Empty AI response');
        _errorsById[created.id] = err;
        await repo.failAnalysis(analysisId: created.id, error: err);
        _toast(
          _s(context, 'Échec : $err', 'Failed: $err'),
          error: true,
          action: SnackBarAction(
            label: _s(context, 'Réessayer', 'Retry'),
            textColor: Colors.white,
            onPressed: () => _startDesign(options: opts),
          ),
        );
      }
      if (mounted) await _refresh();
    } catch (e) {
      if (row != null && !_cancelRequested) {
        _errorsById[row.id] = '$e';
        try {
          await repo.failAnalysis(analysisId: row.id, error: '$e');
        } catch (_) {}
      }
      _toast(_s(context, 'Erreur : $e', 'Error: $e'), error: true);
      if (mounted) await _refresh();
    } finally {
      _liveSub?.cancel();
      _liveSub = null;
      _activeRowId = null;
      if (mounted) {
        setState(() {
          _generating = false;
          _cancelRequested = false;
          _phase = _GenPhase.idle;
          _liveRow = null;
        });
      }
    }
  }

  Future<void> _cancelGeneration() async {
    if (!_generating || _cancelRequested || _activeRowId == null) return;
    setState(() => _cancelRequested = true);
    HapticFeedback.lightImpact();
    final id = _activeRowId!;
    try {
      if (mounted) {
        await ref.read(analysesProvider.notifier).cancelAnalysis(id);
      } else {
        await ref.read(analysisRepositoryProvider).updateStatus(id, 'cancelled');
      }
    } catch (_) {
      try {
        await ref.read(analysisRepositoryProvider).updateStatus(id, 'cancelled');
      } catch (_) {}
    }
    _toast(_s(context, 'Annulation demandée — le résultat en cours sera ignoré.',
        'Cancellation requested — pending result will be discarded.'));
  }

  void _regenerateFrom(ProjectAnalysis a) {
    final opts = _DesignOptions.fromMap(a.resultJson?['options']);
    unawaited(_startDesign(options: opts));
  }

  // ── Actions ──
  Future<void> _copy(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    HapticFeedback.selectionClick();
    _toast(_s(context, 'Markdown copié dans le presse-papiers', 'Markdown copied to clipboard'));
  }

  Future<void> _sendToMemory(ProjectAnalysis a) async {
    final content = _contentOf(a).trim();
    if (content.isEmpty) {
      _toast(_s(context, 'Aucun contenu à envoyer en mémoire', 'No content to save'), error: true);
      return;
    }
    try {
      final payload = content.length > 8000 ? '${content.substring(0, 8000)}…' : content;
      await ref.read(projectMemoryProvider.notifier).addFact(
            type: 'validated_analysis',
            content: '【DESIGN】 ${a.title ?? 'Design UX/UI'}\n$payload',
            sourceName: a.title ?? 'Design UX/UI',
            confidence: a.confidence > 0 ? a.confidence : 0.9,
          );
      _toast(_s(context, 'Design envoyé en Mémoire projet', 'Design saved to project Memory'));
    } catch (e) {
      _toast(_s(context, 'Erreur mémoire : $e', 'Memory error: $e'), error: true);
    }
  }

  Future<void> _exportPdf(ProjectAnalysis a) async {
    final content = _contentOf(a);
    if (content.trim().isEmpty) {
      _toast(_s(context, 'Rien à exporter.', 'Nothing to export.'), error: true);
      return;
    }
    _toast(_s(context, 'Préparation du PDF…', 'Preparing PDF…'));
    try {
      await _shareDesignPdf(
        content: content,
        projectCode: widget.projectCode,
        title: a.title ?? 'Design UX/UI',
      );
    } catch (e) {
      _toast(_s(context, 'Export PDF impossible : $e', 'PDF export failed: $e'), error: true);
    }
  }

  Future<bool> _confirmDelete(ProjectAnalysis a) async {
    final r = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SonaGlass.rMd),
          side: const BorderSide(color: SonaGlass.line),
        ),
        title: Text(_s(c, 'Supprimer cette analyse ?', 'Delete this analysis?'),
            style: SonaGlass.display(size: 15)),
        content: Text(
          _s(c, '« ${a.title ?? 'Design'} » sera définitivement supprimée. Cette action est irréversible.',
              '"${a.title ?? 'Design'}" will be permanently deleted. This cannot be undone.'),
          style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(_s(c, 'Annuler', 'Cancel'), style: SonaGlass.label(size: 12, c: SonaGlass.blue)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(_s(c, 'Supprimer', 'Delete'),
                style: SonaGlass.label(size: 12, c: SonaGlass.danger, w: FontWeight.w800)),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _delete(ProjectAnalysis a) async {
    if (!await _confirmDelete(a)) return;
    try {
      await ref.read(analysesProvider.notifier).deleteAnalysis(a.id);
      _errorsById.remove(a.id);
      _toast(_s(context, 'Analyse supprimée', 'Analysis deleted'));
    } catch (e) {
      _toast('$e', error: true);
    }
  }

  // ── Documents design ──
  Future<String> _signed(String path) => _signedCache.putIfAbsent(path, () async {
        try {
          return await ref
              .read(supabaseClientProvider)
              .storage
              .from('thix-documents')
              .createSignedUrl(path, 3600);
        } catch (e) {
          _signedCache.remove(path);
          rethrow;
        }
      });

  Future<void> _openDoc(String path) async {
    try {
      final url = await ref
          .read(supabaseClientProvider)
          .storage
          .from('thix-documents')
          .createSignedUrl(path, 3600);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _toast('$e', error: true);
    }
  }

  void _previewImage(ProjectDocument d) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (c) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SonaGlass.rLg),
          side: const BorderSide(color: SonaGlass.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.image_rounded, size: 18, color: SonaGlass.deep),
              const SizedBox(width: 8),
              Expanded(
                child: Text(d.fileName,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 13)),
              ),
              GlassIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.pop(c)),
            ]),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.55),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(SonaGlass.rMd),
                child: FutureBuilder<String>(
                  future: _signed(d.filePath),
                  builder: (c, snap) {
                    if (snap.hasError) {
                      return _thumbError(c);
                    }
                    if (!snap.hasData) {
                      return const SizedBox(
                        height: 200,
                        child: Center(
                          child: SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue),
                          ),
                        ),
                      );
                    }
                    return InteractiveViewer(
                      maxScale: 5,
                      child: Image.network(
                        snap.data!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => _thumbError(c),
                        loadingBuilder: (_, child, p) => p == null
                            ? child
                            : const SizedBox(
                                height: 200,
                                child: Center(
                                  child: SizedBox(
                                    width: 22, height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue),
                                  ),
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: GlassChip(
                icon: Icons.open_in_new_rounded,
                label: _s(c, 'Ouvrir l’original', 'Open original'),
                onTap: () {
                  Navigator.pop(c);
                  unawaited(_openDoc(d.filePath));
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _thumbError(BuildContext c) => SizedBox(
        height: 160,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.broken_image_outlined, size: 26, color: SonaGlass.soft),
            const SizedBox(height: 6),
            Text(_s(c, 'Aperçu indisponible', 'Preview unavailable'), style: SonaGlass.body(size: 11)),
          ]),
        ),
      );

  // ── Navigation ──
  void _openReportById(String id) {
    if (!mounted) return;
    final list = ref.read(analysesProvider).value ?? const <ProjectAnalysis>[];
    ProjectAnalysis? a;
    for (final x in list) {
      if (x.id == id) {
        a = x;
        break;
      }
    }
    if (a == null) {
      _toast(_s(context, 'Analyse introuvable.', 'Analysis not found.'), error: true);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnalysisReportPage(analysis: a!)));
  }

  void _openViewer(ProjectAnalysis a) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _DesignViewerPage(
        analysis: a,
        content: _contentOf(a),
        onPdf: () => _exportPdf(a),
      ),
    ));
  }

  Future<void> _openOptions() async {
    final r = await showModalBottomSheet<_DesignOptions>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (_) => _OptionsSheet(initial: _options),
    );
    if (r != null && mounted) setState(() => _options = r);
  }

  bool _matches(ProjectAnalysis a) {
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      final hay = '${a.title ?? ''} ${_contentOf(a)}'.toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return switch (_filter) {
      _StatusFilter.all => true,
      _StatusFilter.completed => a.status == AnalysisStatus.completed,
      _StatusFilter.running => a.isRunning,
      _StatusFilter.failed => a.status == AnalysisStatus.failed,
    };
  }

  // ═════════════════════════════════ BUILD ═════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final docs = ref.watch(documentsProvider).value ?? const [];

    final live = async.value;
    if (live != null) _last = live;
    final all = (live ?? _last).where((a) => a.type == 'design').toList()
      ..sort((a, b) {
        final da = a.createdAt ?? DateTime(2000), db = b.createdAt ?? DateTime(2000);
        return _sortDesc ? db.compareTo(da) : da.compareTo(db);
      });
    final visible = all.where(_matches).toList();
    final nDone = all.where((a) => a.status == AnalysisStatus.completed).length;
    final nRun = all.where((a) => a.isRunning).length;
    final nFail = all.where((a) => a.status == AnalysisStatus.failed).length;
    DateTime? lastDone;
    for (final a in all) {
      if (a.status == AnalysisStatus.completed && a.createdAt != null) {
        if (lastDone == null || a.createdAt!.isAfter(lastDone)) lastDone = a.createdAt;
      }
    }

    ref.listen(analysesProvider, (_, n) => _syncPolling(n.value ?? const []));

    final designDocs = docs.where((d) {
      final n = d.fileName.toLowerCase();
      return d.fileType.contains('image') ||
          n.contains('figma') || n.contains('design') || n.contains('sketch') ||
          n.contains('wireframe') || n.contains('maquette') || n.contains('.xd');
    }).toList();
    final nImg = designDocs.where((d) => d.fileType.contains('image')).length;
    final shownDocs = _docFilter == _DocFilter.all
        ? designDocs
        : designDocs.where((d) => _docFilter == _DocFilter.images
            ? d.fileType.contains('image')
            : !d.fileType.contains('image')).toList();

    final loading = async.isLoading && _last.isEmpty;
    final loadError = async.hasError && _last.isEmpty;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyG, control: true): () => unawaited(_startDesign()),
        const SingleActivator(LogicalKeyboardKey.keyG, meta: true): () => unawaited(_startDesign()),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () => unawaited(_refresh()),
        const SingleActivator(LogicalKeyboardKey.keyR, meta: true): () => unawaited(_refresh()),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => _searchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_generating) unawaited(_cancelGeneration());
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: SonaGlass.bg,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            toolbarHeight: 64,
            foregroundColor: SonaGlass.ink,
            flexibleSpace: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.88),
                    border: const Border(bottom: BorderSide(color: SonaGlass.line)),
                  ),
                ),
              ),
            ),
            titleSpacing: 4,
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(_s(context, 'Design & Prototype', 'Design & Prototype'), style: SonaGlass.display(size: 16.5)),
              Text(project?.name ?? widget.projectCode,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 10.5)),
            ]),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GlassIconButton(
                  icon: Icons.refresh_rounded,
                  label: '${_s(context, 'Rafraîchir', 'Refresh')} (Ctrl+R)',
                  onTap: () => unawaited(_refresh()),
                ),
              ),
            ],
          ),
          floatingActionButton: AnimatedOpacity(
            opacity: _showTopFab ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_showTopFab,
              child: FloatingActionButton.small(
                backgroundColor: Colors.white,
                foregroundColor: SonaGlass.deep,
                elevation: 2,
                onPressed: () => _scrollCtrl.animateTo(0,
                    duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic),
                child: const Icon(Icons.keyboard_arrow_up_rounded),
              ),
            ),
          ),
          body: SonaScene(
            child: RefreshIndicator(
              color: SonaGlass.deep,
              onRefresh: _refresh,
              child: ListView(
                controller: _scrollCtrl,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _headerCard(),
                        const SizedBox(height: 12),
                        _tokensCard(),
                        if (_generating) ...[const SizedBox(height: 12), _generationBanner()],
                        const SizedBox(height: 18),
                        if (loading)
                          _skeleton()
                        else if (loadError)
                          GlassCard(
                            tint: SonaGlass.danger,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_s(context, 'Chargement impossible', 'Loading failed'),
                                  style: SonaGlass.display(size: 14)),
                              const SizedBox(height: 6),
                              Text('${async.error}', style: SonaGlass.body(size: 12, c: SonaGlass.danger)),
                              const SizedBox(height: 10),
                              GlassButton(
                                label: _s(context, 'Réessayer', 'Retry'),
                                icon: Icons.refresh_rounded,
                                onTap: () => unawaited(_refresh()),
                              ),
                            ]),
                          )
                        else if (all.isEmpty && !_generating)
                          EmptyGlass(
                            icon: Icons.design_services_outlined,
                            title: _s(context, 'Aucun design', 'No design'),
                            subtitle: _s(context, 'Générez wireframes, user flows et recommandations UI/UX.',
                                'Generate wireframes, user flows and UI/UX recommendations.'),
                            actionLabel: _s(context, 'Générer', 'Generate'),
                            onAction: () => unawaited(_startDesign()),
                          )
                        else ...[
                          _statsRow(all.length, nDone, nRun, nFail, lastDone),
                          const SizedBox(height: 12),
                          _searchAndFilters(all.length, nDone, nRun, nFail),
                          const SizedBox(height: 14),
                          SectionTitle(
                            icon: Icons.dashboard_customize_rounded,
                            title: _s(context, 'Analyses design (${visible.length})', 'Design analyses (${visible.length})'),
                            actionLabel: _s(context, 'Options', 'Options'),
                            onAction: () => unawaited(_openOptions()),
                          ),
                          const SizedBox(height: 10),
                          if (visible.isEmpty)
                            GlassCard(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(_s(context, 'Aucun résultat pour ces filtres.', 'No results for these filters.'),
                                    style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
                                const SizedBox(height: 8),
                                GlassChip(
                                  icon: Icons.close_rounded,
                                  label: _s(context, 'Réinitialiser', 'Reset'),
                                  onTap: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _query = '';
                                      _filter = _StatusFilter.all;
                                    });
                                  },
                                ),
                              ]),
                            )
                          else
                            for (var i = 0; i < visible.length; i++) ...[
                              _FadeIn(
                                index: i,
                                child: _DesignCard(
                                  key: ValueKey(visible[i].id),
                                  analysis: visible[i],
                                  isCurrent: _generating && visible[i].id == _activeRowId,
                                  phaseLabel: _phaseLabel(),
                                  sessionError: _errorsById[visible[i].id],
                                  onCancel: () => unawaited(_cancelGeneration()),
                                  onRegenerate: () => _regenerateFrom(visible[i]),
                                  onDelete: () => unawaited(_delete(visible[i])),
                                  onOpen: () => _openReportById(visible[i].id),
                                  onPreview: () => _openViewer(visible[i]),
                                  onCopy: () => unawaited(_copy(_contentOf(visible[i]))),
                                  onPdf: () => unawaited(_exportPdf(visible[i])),
                                  onMemory: () => unawaited(_sendToMemory(visible[i])),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                        ],
                        if (designDocs.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          SectionTitle(
                            icon: Icons.image_rounded,
                            title: _s(context, 'Fichiers design importés (${designDocs.length})',
                                'Imported design files (${designDocs.length})'),
                            actionLabel: _s(context, 'Rafraîchir', 'Refresh'),
                            onAction: () => unawaited(ref.read(documentsProvider.notifier).refresh()),
                          ),
                          const SizedBox(height: 10),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            _SelectChip(
                              label: '${_s(context, 'Tous', 'All')} ${designDocs.length}',
                              selected: _docFilter == _DocFilter.all,
                              onTap: () => setState(() => _docFilter = _DocFilter.all),
                            ),
                            _SelectChip(
                              label: '${_s(context, 'Images', 'Images')} $nImg',
                              selected: _docFilter == _DocFilter.images,
                              onTap: () => setState(() => _docFilter = _DocFilter.images),
                            ),
                            _SelectChip(
                              label: 'Figma & design ${designDocs.length - nImg}',
                              selected: _docFilter == _DocFilter.design,
                              onTap: () => setState(() => _docFilter = _DocFilter.design),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          for (final d in shownDocs)
                            _DocTile(
                              key: ValueKey(d.filePath),
                              doc: d,
                              thumb: d.fileType.contains('image') ? _signed(d.filePath) : null,
                              onOpen: () => unawaited(_openDoc(d.filePath)),
                              onPreview: d.fileType.contains('image') ? () => _previewImage(d) : null,
                            ),
                        ],
                        const SizedBox(height: 26),
                        Center(
                          child: Text('SONA S.I · thix_ai · White Frosted Glass',
                              style: SonaGlass.body(size: 10)),
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Sous-blocs UI ──
  Widget _headerCard() {
    final o = _options;
    return GlassCard(
      radius: SonaGlass.rLg,
      tint: SonaGlass.deep,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(
              color: SonaGlass.deep.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.design_services_rounded, size: 18, color: SonaGlass.deep),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_s(context, 'Design system & prototype', 'Design system & prototype'),
                style: SonaGlass.display(size: 15.5)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          _s(context,
              'Wireframes, user flows, UI kit White Frosted Glass et règles d’accessibilité, générés par l’IA à partir du contexte projet.',
              'Wireframes, user flows, White Frosted Glass UI kit and accessibility rules, AI-generated from project context.'),
          style: SonaGlass.body(size: 11.5),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _InfoPill(icon: Icons.tune_rounded, text: '${o.deliverables.length} ${_s(context, 'livrables', 'deliverables')}'),
          _InfoPill(icon: Icons.devices_rounded, text: _platformShort(o.platform)),
          _InfoPill(icon: Icons.dashboard_customize_rounded, text: '${o.screens} ${_s(context, 'écrans', 'screens')}'),
          _InfoPill(icon: Icons.thermostat_rounded, text: 'T° ${o.temperature.toStringAsFixed(1)}'),
          _InfoPill(icon: Icons.smart_toy_outlined, text: o.provider.name),
          if (o.mermaid) _InfoPill(icon: Icons.alt_route_rounded, text: 'Mermaid'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 3,
            child: Opacity(
              opacity: _generating ? 0.6 : 1,
              child: Tooltip(
                message: 'Ctrl/⌘ + G',
                child: GlassButton(
                  label: _generating
                      ? _s(context, 'Génération…', 'Generating…')
                      : _s(context, 'Générer le design system', 'Generate design system'),
                  icon: Icons.auto_awesome_rounded,
                  expanded: true,
                  onTap: _generating ? null : () => unawaited(_startDesign()),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: GlassButton(
              label: _s(context, 'Options', 'Options'),
              icon: Icons.tune_rounded,
              primary: false,
              expanded: true,
              onTap: () => unawaited(_openOptions()),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _tokensCard() {
    return GlassCard(
      onTap: () => setState(() => _showTokens = !_showTokens),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.style_rounded, size: 17, color: SonaGlass.deep),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_s(context, 'Design tokens White Frosted Glass', 'White Frosted Glass design tokens'),
                style: SonaGlass.display(size: 13)),
          ),
          AnimatedRotation(
            turns: _showTokens ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.expand_more_rounded, size: 20, color: SonaGlass.soft),
          ),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showTokens
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _TokensBody(onCopyHex: (hex) => unawaited(_copy(hex))),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }

  String _phaseLabel() => switch (_phase) {
        _GenPhase.context => _s(context, 'Préparation du contexte…', 'Preparing context…'),
        _GenPhase.ai => _s(context, 'Génération IA (thix_ai)…', 'AI generating (thix_ai)…'),
        _GenPhase.save => _s(context, 'Sauvegarde du résultat…', 'Saving result…'),
        _GenPhase.idle => '',
      };

  double get _phaseValue => switch (_phase) {
        _GenPhase.context => 0.12,
        _GenPhase.ai => 0.55,
        _GenPhase.save => 0.90,
        _GenPhase.idle => 0,
      };

  Widget _generationBanner() {
    final steps = [
      _s(context, 'Contexte', 'Context'),
      _s(context, 'IA thix_ai', 'thix_ai AI'),
      _s(context, 'Sauvegarde', 'Saving'),
    ];
    final liveProgress = (_liveRow?.progress ?? 0) / 100.0;
    final value = liveProgress > _phaseValue ? liveProgress : _phaseValue;
    return GlassCard(
      tint: SonaGlass.blue,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const SizedBox(
            width: 16, height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _cancelRequested
                  ? _s(context, 'Annulation en cours…', 'Cancelling…')
                  : _s(context, 'Génération du design system', 'Generating design system'),
              style: SonaGlass.display(size: 13.5),
            ),
          ),
          if (_genStart != null) _ElapsedText(start: _genStart!),
        ]),
        const SizedBox(height: 10),
        GlassProgress(value: value),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: _PhaseStep(
                label: steps[i],
                state: (i + 1) < _phase.index ? 2 : ((i + 1) == _phase.index ? 1 : 0),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: Text(
              _s(context, 'L’appel IA peut prendre 30 à 90 s. Vous pouvez quitter cette page : l’analyse continue.',
                  'The AI call may take 30–90 s. You can leave this page: the analysis keeps running.'),
              style: SonaGlass.body(size: 10.5),
            ),
          ),
          const SizedBox(width: 8),
          GlassChip(
            icon: Icons.close_rounded,
            label: _cancelRequested ? _s(context, 'Annulation…', 'Cancelling…') : _s(context, 'Annuler', 'Cancel'),
            onTap: _cancelRequested ? null : () => unawaited(_cancelGeneration()),
          ),
        ]),
      ]),
    );
  }

  Widget _statsRow(int total, int done, int run, int fail, DateTime? lastDone) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _StatTile(value: '$total', label: _s(context, 'Total', 'Total'), color: SonaGlass.deep)),
        const SizedBox(width: 8),
        Expanded(child: _StatTile(value: '$done', label: _s(context, 'Terminés', 'Done'), color: SonaGlass.success)),
        const SizedBox(width: 8),
        Expanded(child: _StatTile(value: '$run', label: _s(context, 'En cours', 'Running'), color: SonaGlass.blue)),
        const SizedBox(width: 8),
        Expanded(child: _StatTile(value: '$fail', label: _s(context, 'Échecs', 'Failed'), color: SonaGlass.danger)),
      ]),
      if (lastDone != null) ...[
        const SizedBox(height: 8),
        Text('${_s(context, 'Dernière génération', 'Last generated')} · ${_timeAgo(context, lastDone)}',
            style: SonaGlass.body(size: 10)),
      ],
    ]);
  }

  Widget _searchAndFilters(int total, int done, int run, int fail) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: SonaGlass.mist,
              borderRadius: BorderRadius.circular(SonaGlass.rMd),
              border: Border.all(color: SonaGlass.line),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Semantics(
              label: _s(context, 'Rechercher une analyse', 'Search analyses'),
              textField: true,
              child: TextField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
                decoration: InputDecoration(
                  icon: const Icon(Icons.search_rounded, size: 18, color: SonaGlass.soft),
                  hintText: '${_s(context, 'Rechercher…', 'Search…')} (Ctrl/⌘+K)',
                  hintStyle: SonaGlass.body(size: 12),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16, color: SonaGlass.soft),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 250), () {
                    if (mounted) setState(() => _query = v.trim());
                  });
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GlassIconButton(
          icon: _sortDesc ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
          label: _s(context, 'Inverser le tri', 'Toggle sort'),
          onTap: () => setState(() => _sortDesc = !_sortDesc),
        ),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _SelectChip(
          label: '${_s(context, 'Tous', 'All')} $total',
          selected: _filter == _StatusFilter.all,
          onTap: () => setState(() => _filter = _StatusFilter.all),
        ),
        _SelectChip(
          label: '${_s(context, 'Terminés', 'Done')} $done',
          selected: _filter == _StatusFilter.completed,
          onTap: () => setState(() => _filter = _StatusFilter.completed),
        ),
        _SelectChip(
          label: '${_s(context, 'En cours', 'Running')} $run',
          selected: _filter == _StatusFilter.running,
          onTap: () => setState(() => _filter = _StatusFilter.running),
        ),
        _SelectChip(
          label: '${_s(context, 'Échecs', 'Failed')} $fail',
          selected: _filter == _StatusFilter.failed,
          onTap: () => setState(() => _filter = _StatusFilter.failed),
        ),
      ]),
    ]);
  }

  Widget _skeleton() {
    return Shimmer.fromColors(
      baseColor: SonaGlass.mist,
      highlightColor: Colors.white,
      child: Column(children: [
        for (final h in [90.0, 130.0, 110.0]) ...[
          Container(
            height: h,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd)),
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PETITS WIDGETS PARTAGÉS
// ═══════════════════════════════════════════════════════════════════════════
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final i = index > 6 ? 6 : index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + 50 * i),
      curve: Curves.easeOutCubic,
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: SonaGlass.mist,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: SonaGlass.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: SonaGlass.soft),
          const SizedBox(width: 4),
          Text(text, style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
        ]),
      );
}

class _SelectChip extends StatelessWidget {
  const _SelectChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? SonaGlass.deep : SonaGlass.mist,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line),
          ),
          child: Text(label,
              style: SonaGlass.label(
                size: 11,
                c: selected ? Colors.white : SonaGlass.soft,
                w: selected ? FontWeight.w800 : FontWeight.w600,
              )),
        ),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.color});
  final String value, label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(SonaGlass.rSm),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Column(children: [
          Text(value, style: SonaGlass.display(size: 16, c: color)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 9.5)),
        ]),
      );
}

class _ElapsedText extends StatefulWidget {
  const _ElapsedText({required this.start});
  final DateTime start;
  @override
  State<_ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends State<_ElapsedText> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(widget.start);
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return Text('$m:$s', style: SonaGlass.label(size: 12, c: SonaGlass.blue, w: FontWeight.w800));
  }
}

class _PhaseStep extends StatelessWidget {
  const _PhaseStep({required this.label, required this.state});
  final String label;
  final int state; // 0 pending, 1 active, 2 done
  @override
  Widget build(BuildContext context) {
    final color = state == 2 ? SonaGlass.success : (state == 1 ? SonaGlass.blue : SonaGlass.soft);
    return Column(children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 26, height: 26,
        decoration: BoxDecoration(
          color: color.withValues(alpha: state == 0 ? 0.06 : 0.12),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Center(
          child: state == 2
              ? Icon(Icons.check_rounded, size: 14, color: color)
              : state == 1
                  ? SizedBox(
                      width: 12, height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2, color: color),
                    )
                  : Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
      ),
      const SizedBox(height: 4),
      Text(label,
          textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: SonaGlass.label(size: 9, c: color, w: state == 1 ? FontWeight.w800 : FontWeight.w600)),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// DESIGN TOKENS (palette copiable + typo + contrastes WCAG)
// ═══════════════════════════════════════════════════════════════════════════
class _TokensBody extends StatelessWidget {
  const _TokensBody({required this.onCopyHex});
  final void Function(String hex) onCopyHex;

  @override
  Widget build(BuildContext context) {
    final inkOnBg = _contrastRatio(const Color(0xFF263445), const Color(0xFFF8FAFC));
    final deepOnWhite = _contrastRatio(const Color(0xFF153B65), Colors.white);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
        spacing: 8, runSpacing: 8,
        children: [
          for (final t in _kPalette)
            GestureDetector(
              onTap: () => onCopyHex(t.hex),
              child: Tooltip(
                message: '${t.role} — ${_s(context, 'tap pour copier', 'tap to copy')}',
                child: SizedBox(
                  width: 104,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: t.color,
                        borderRadius: BorderRadius.circular(SonaGlass.rSm),
                        border: Border.all(color: SonaGlass.line),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: SonaGlass.label(size: 10, c: SonaGlass.ink)),
                    Text(t.hex, style: SonaGlass.body(size: 9.5)),
                  ]),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      Text(_s(context, 'Échelle typographique', 'Type scale'), style: SonaGlass.label(size: 10.5, c: SonaGlass.soft)),
      const SizedBox(height: 6),
      Text('Display 24', style: SonaGlass.display(size: 24)),
      Text('Titre 16', style: SonaGlass.display(size: 16)),
      Text(_s(context, 'Corps 13 — lisibilité 1.5', 'Body 13 — readability 1.5'),
          style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5)),
      Text('LABEL 11 · W800', style: SonaGlass.label(size: 11, c: SonaGlass.deep, w: FontWeight.w800)),
      const SizedBox(height: 14),
      Wrap(spacing: 6, runSpacing: 6, children: [
        _InfoPill(icon: Icons.rounded_corner_rounded, text: 'rSm ${SonaGlass.rSm.toStringAsFixed(0)} · rMd ${SonaGlass.rMd.toStringAsFixed(0)} · rLg ${SonaGlass.rLg.toStringAsFixed(0)}'),
        _InfoPill(icon: Icons.grid_4x4_rounded, text: _s(context, 'Grille 4 pt', '4 pt grid')),
        _InfoPill(icon: Icons.blur_on_rounded, text: _s(context, 'Verre 88–92 %', 'Glass 88–92%')),
        _InfoPill(
          icon: Icons.contrast_rounded,
          text: '${_s(context, 'Encre/Fond', 'Ink/Bg')} ${inkOnBg.toStringAsFixed(1)}:1 ${inkOnBg >= 4.5 ? 'AA ✓' : '✗'}',
        ),
        _InfoPill(
          icon: Icons.contrast_rounded,
          text: '${_s(context, 'Bleu/Blanc', 'Deep/White')} ${deepOnWhite.toStringAsFixed(1)}:1 ${deepOnWhite >= 4.5 ? 'AA ✓' : '✗'}',
        ),
      ]),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// BOTTOM SHEET D'OPTIONS
// ═══════════════════════════════════════════════════════════════════════════
class _OptionsSheet extends StatefulWidget {
  const _OptionsSheet({required this.initial});
  final _DesignOptions initial;
  @override
  State<_OptionsSheet> createState() => _OptionsSheetState();
}

class _OptionsSheetState extends State<_OptionsSheet> {
  late Set<_Deliverable> _del = Set.of(widget.initial.deliverables);
  late String _platform = widget.initial.platform;
  late int _screens = widget.initial.screens;
  late double _temp = widget.initial.temperature;
  late bool _mermaid = widget.initial.mermaid;
  late String _lang = widget.initial.lang;
  late ThixAiProvider _provider = widget.initial.provider;

  Widget _section(String title, IconData icon, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 15, color: SonaGlass.deep),
            const SizedBox(width: 6),
            Text(title, style: SonaGlass.display(size: 13)),
          ]),
          const SizedBox(height: 8),
          child,
        ]),
      );

  Widget _choice(String label, bool selected, VoidCallback onTap) =>
      _SelectChip(label: label, selected: selected, onTap: onTap);

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Container(
      height: h * 0.86,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: SonaGlass.line)),
      ),
      child: Column(children: [
        const SizedBox(height: 10),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(children: [
            const Icon(Icons.tune_rounded, size: 18, color: SonaGlass.deep),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_s(context, 'Options de génération', 'Generation options'),
                  style: SonaGlass.display(size: 15)),
            ),
            GlassIconButton(icon: Icons.close_rounded, label: 'Close', onTap: () => Navigator.pop(context)),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            children: [
              _section(_s(context, 'Livrables', 'Deliverables'), Icons.checklist_rounded,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in _Deliverable.values)
                    _SelectChip(
                      label: Localizations.localeOf(context).languageCode == 'fr' ? d.fr : d.en,
                      selected: _del.contains(d),
                      onTap: () => setState(() => _del.contains(d) ? _del.remove(d) : _del.add(d)),
                    ),
                ]),
              ),
              _section(_s(context, 'Plateforme cible', 'Target platform'), Icons.devices_rounded,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _choice('Mobile', _platform == 'mobile', () => setState(() => _platform = 'mobile')),
                  _choice('Web', _platform == 'web', () => setState(() => _platform = 'web')),
                  _choice('Mobile + Web', _platform == 'both', () => setState(() => _platform = 'both')),
                ]),
              ),
              _section('${_s(context, 'Écrans clés', 'Key screens')} · $_screens', Icons.dashboard_customize_rounded,
                Slider(
                  value: _screens.toDouble(), min: 3, max: 12, divisions: 9,
                  activeColor: SonaGlass.deep, label: '$_screens',
                  onChanged: (v) => setState(() => _screens = v.round()),
                ),
              ),
              _section('${_s(context, 'Créativité (température)', 'Creativity (temperature)')} · ${_temp.toStringAsFixed(1)}',
                Icons.thermostat_rounded,
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Slider(
                    value: _temp, min: 0.2, max: 0.9, divisions: 7,
                    activeColor: SonaGlass.deep, label: _temp.toStringAsFixed(1),
                    onChanged: (v) => setState(() => _temp = v),
                  ),
                  Text(_s(context, 'Précis (0.2) ↔ Créatif (0.9)', 'Precise (0.2) ↔ Creative (0.9)'),
                      style: SonaGlass.body(size: 10)),
                ]),
              ),
              _section(_s(context, 'Fournisseur IA', 'AI provider'), Icons.smart_toy_outlined,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in ThixAiProvider.values)
                    _choice(p.name, _provider == p, () => setState(() => _provider = p)),
                ]),
              ),
              _section(_s(context, 'Langue de sortie', 'Output language'), Icons.translate_rounded,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _choice(_s(context, 'Auto', 'Auto'), _lang == 'auto', () => setState(() => _lang = 'auto')),
                  _choice('Français', _lang == 'fr', () => setState(() => _lang = 'fr')),
                  _choice('English', _lang == 'en', () => setState(() => _lang = 'en')),
                ]),
              ),
              Row(children: [
                const Icon(Icons.alt_route_rounded, size: 15, color: SonaGlass.deep),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(_s(context, 'Diagramme Mermaid (user flows)', 'Mermaid diagram (user flows)'),
                      style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
                ),
                Switch(
                  value: _mermaid,
                  activeColor: SonaGlass.deep,
                  onChanged: (v) => setState(() => _mermaid = v),
                ),
              ]),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              TextButton(
                onPressed: () => setState(() {
                  const d = _DesignOptions.defaults;
                  _del = Set.of(d.deliverables);
                  _platform = d.platform;
                  _screens = d.screens;
                  _temp = d.temperature;
                  _mermaid = d.mermaid;
                  _lang = d.lang;
                  _provider = d.provider;
                }),
                child: Text(_s(context, 'Réinitialiser', 'Reset'), style: SonaGlass.label(size: 12, c: SonaGlass.blue)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Opacity(
                  opacity: _del.isEmpty ? 0.5 : 1,
                  child: GlassButton(
                    label: _s(context, 'Appliquer', 'Apply'),
                    icon: Icons.check_rounded,
                    expanded: true,
                    onTap: _del.isEmpty
                        ? null
                        : () => Navigator.pop(
                              context,
                              _DesignOptions(
                                deliverables: Set.of(_del),
                                platform: _platform,
                                screens: _screens,
                                temperature: _temp,
                                mermaid: _mermaid,
                                lang: _lang,
                                provider: _provider,
                              ),
                            ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// CARTE D'ANALYSE DESIGN
// ═══════════════════════════════════════════════════════════════════════════
class _DesignCard extends StatefulWidget {
  const _DesignCard({
    super.key,
    required this.analysis,
    required this.isCurrent,
    required this.phaseLabel,
    required this.sessionError,
    required this.onCancel,
    required this.onRegenerate,
    required this.onDelete,
    required this.onOpen,
    required this.onPreview,
    required this.onCopy,
    required this.onPdf,
    required this.onMemory,
  });
  final ProjectAnalysis analysis;
  final bool isCurrent;
  final String phaseLabel;
  final String? sessionError;
  final VoidCallback onCancel, onRegenerate, onDelete, onOpen, onPreview, onCopy, onPdf, onMemory;

  @override
  State<_DesignCard> createState() => _DesignCardState();
}

class _DesignCardState extends State<_DesignCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final content = _contentOf(a);
    final (label, color, icon) = switch (a.status) {
      AnalysisStatus.completed => (_s(context, 'Terminé', 'Done'), SonaGlass.success, Icons.check_circle_rounded),
      AnalysisStatus.running || AnalysisStatus.queued => (_s(context, 'En cours', 'Running'), SonaGlass.blue, Icons.autorenew_rounded),
      AnalysisStatus.failed => (_s(context, 'Échec', 'Failed'), SonaGlass.danger, Icons.error_outline_rounded),
      AnalysisStatus.cancelled => (_s(context, 'Annulée', 'Cancelled'), SonaGlass.soft, Icons.cancel_rounded),
    };
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy · HH:mm').format(a.createdAt!);
    final model = a.resultJson?['model']?.toString() ?? a.aiModelUsed;
    final provider = a.resultJson?['provider']?.toString();
    final usage = a.resultJson?['usage'];
    final tokens = (usage is Map ? usage['total_tokens'] : null) ?? a.tokensUsed;
    final stats = a.resultJson?['stats'];
    final durationMs = (stats is Map ? stats['duration_ms'] : null) ?? a.executionTimeMs;
    final w = _words(content);
    final opts = _DesignOptions.fromMap(a.resultJson?['options']);

    return GlassCard(
      tint: a.isFailed ? SonaGlass.danger : (a.isRunning ? SonaGlass.blue : null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(a.title ?? 'Design',
                style: SonaGlass.display(size: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 11, color: color),
              const SizedBox(width: 4),
              Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800)),
            ]),
          ),
        ]),
        if (date != null) ...[
          const SizedBox(height: 4),
          Text('$date · ${_timeAgo(context, a.createdAt!)}', style: SonaGlass.body(size: 10)),
        ],
        if (a.status == AnalysisStatus.completed &&
            (model != null || tokens != null || durationMs != null || w > 0)) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (model != null) _InfoPill(icon: Icons.smart_toy_outlined, text: provider != null ? '$provider · $model' : model),
            if (tokens is num) _InfoPill(icon: Icons.data_usage_rounded, text: '$tokens tokens'),
            if (durationMs is num)
              _InfoPill(icon: Icons.timer_outlined, text: '${(durationMs / 1000).toStringAsFixed(1)} s'),
            if (w > 0)
              _InfoPill(
                icon: Icons.notes_rounded,
                text: '$w ${_s(context, 'mots', 'words')} · ~${(w / 220).ceil()} min',
              ),
            if (opts != null)
              _InfoPill(icon: Icons.tune_rounded, text: '${opts.deliverables.length} ${_s(context, 'livrables', 'deliverables')} · ${opts.screens} ${_s(context, 'écrans', 'screens')}'),
          ]),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(
              minHeight: 4, color: SonaGlass.blue, backgroundColor: SonaGlass.line,
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            const SizedBox(
              width: 15, height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.isCurrent && widget.phaseLabel.isNotEmpty
                    ? widget.phaseLabel
                    : _s(context, 'Génération IA en cours…', 'AI generating…'),
                style: SonaGlass.body(size: 12),
              ),
            ),
            if (widget.isCurrent)
              GlassChip(icon: Icons.close_rounded, label: _s(context, 'Annuler', 'Cancel'), onTap: widget.onCancel),
          ]),
        ] else if (a.isFailed) ...[
          Text(
            widget.sessionError ??
                (content.isEmpty
                    ? _s(context, 'La génération a échoué.', 'Generation failed.')
                    : content),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GlassChip(icon: Icons.refresh_rounded, label: _s(context, 'Réessayer', 'Retry'), onDark: true, onTap: widget.onRegenerate),
            GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: widget.onDelete),
          ]),
        ] else if (a.status == AnalysisStatus.cancelled) ...[
          Text(_s(context, 'Génération annulée par l’utilisateur.', 'Generation cancelled by user.'),
              style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GlassChip(icon: Icons.refresh_rounded, label: _s(context, 'Relancer', 'Relaunch'), onDark: true, onTap: widget.onRegenerate),
            GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: widget.onDelete),
          ]),
        ] else ...[
          if (content.isNotEmpty)
            _open
                ? MarkdownBody(
                    data: content,
                    selectable: true,
                    shrinkWrap: true,
                    onTapLink: _openLink,
                    styleSheet: _mdStyle(context, 1),
                  )
                : Text(content,
                    maxLines: 4, overflow: TextOverflow.ellipsis,
                    style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45))
          else
            Text(_s(context, 'Résultat vide.', 'Empty result.'), style: SonaGlass.body(size: 12.5)),
          if (content.length > 280)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _open = !_open),
                child: Text(
                  _open ? _s(context, 'Réduire', 'Collapse') : _s(context, 'Lire plus', 'Read more'),
                  style: SonaGlass.label(size: 11.5, c: SonaGlass.blue),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GlassChip(icon: Icons.open_in_new_rounded, label: _s(context, 'Rapport', 'Report'), onDark: true, onTap: widget.onOpen),
            GlassChip(icon: Icons.visibility_rounded, label: _s(context, 'Aperçu', 'Preview'), onTap: widget.onPreview),
            GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onTap: widget.onPdf),
            GlassChip(icon: Icons.copy_rounded, label: _s(context, 'Copier', 'Copy'), onTap: widget.onCopy),
            GlassChip(icon: Icons.psychology_rounded, label: _s(context, 'Mémoire', 'Memory'), onTap: widget.onMemory),
            GlassChip(icon: Icons.refresh_rounded, label: _s(context, 'Régénérer', 'Regenerate'), onTap: widget.onRegenerate),
            GlassChip(icon: Icons.delete_outline_rounded, label: _s(context, 'Supprimer', 'Delete'), onTap: widget.onDelete),
          ]),
        ],
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// TUILE DOCUMENT DESIGN
// ═══════════════════════════════════════════════════════════════════════════
class _DocTile extends StatelessWidget {
  const _DocTile({super.key, required this.doc, required this.thumb, required this.onOpen, this.onPreview});
  final ProjectDocument doc;
  final Future<String>? thumb;
  final VoidCallback onOpen;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (doc.status) {
      DocumentStatus.indexed => SonaGlass.success,
      DocumentStatus.failed => SonaGlass.danger,
      _ => SonaGlass.blue,
    };
    final isImage = doc.fileType.contains('image');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(10),
        onTap: onPreview ?? onOpen,
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(SonaGlass.rSm),
            child: SizedBox(
              width: 44, height: 44,
              child: isImage && thumb != null
                  ? FutureBuilder<String>(
                      future: thumb,
                      builder: (_, snap) => snap.hasData
                          ? Image.network(snap.data!, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _docIcon())
                          : Container(color: SonaGlass.mist, child: const Icon(Icons.image_rounded, size: 19, color: SonaGlass.soft)),
                    )
                  : _docIcon(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(doc.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
              const SizedBox(height: 2),
              Row(children: [
                Container(width: 7, height: 7, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '${doc.status.name} · ${doc.chunksCount} chunks · ${_fmtBytes(doc.fileSize)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: SonaGlass.body(size: 10),
                  ),
                ),
              ]),
            ]),
          ),
          GlassIconButton(icon: Icons.open_in_new_rounded, label: 'Open', onTap: onOpen),
        ]),
      ),
    );
  }

  Widget _docIcon() => Container(
        color: SonaGlass.deep.withValues(alpha: 0.06),
        child: const Icon(Icons.design_services_rounded, size: 19, color: SonaGlass.deep),
      );
}

// ═══════════════════════════════════════════════════════════════════════════
// LECTEUR PLEIN ÉCRAN (sommaire H2 navigable, brut/rendu, zoom typo)
// ═══════════════════════════════════════════════════════════════════════════
class _MdSection {
  const _MdSection(this.title, this.body);
  final String? title;
  final String body;
}

List<_MdSection> _splitMd(String md) {
  final sections = <_MdSection>[];
  final buf = StringBuffer();
  String? title;
  void flush() {
    final t = buf.toString().trim();
    if (t.isNotEmpty || title != null) sections.add(_MdSection(title, t));
    buf.clear();
  }

  for (final raw in md.split('\n')) {
    final line = raw.trimRight();
    if (line.startsWith('## ')) {
      flush();
      title = line.substring(3).trim();
      buf.writeln(line);
    } else {
      buf.writeln(line);
    }
  }
  flush();
  if (sections.isEmpty) sections.add(_MdSection(null, md));
  return sections;
}

class _DesignViewerPage extends StatefulWidget {
  const _DesignViewerPage({required this.analysis, required this.content, required this.onPdf});
  final ProjectAnalysis analysis;
  final String content;
  final VoidCallback onPdf;
  @override
  State<_DesignViewerPage> createState() => _DesignViewerPageState();
}

class _DesignViewerPageState extends State<_DesignViewerPage> {
  bool _raw = false;
  double _scale = 1.0;
  late final List<_MdSection> _sections = _splitMd(widget.content);
  late final List<GlobalKey> _keys = List.generate(_sections.length, (_) => GlobalKey());

  void _jump(int i) {
    final ctx = _keys[i].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic, alignment: 0.02);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final w = _words(widget.content);
    final titled = [for (var i = 0; i < _sections.length; i++) if (_sections[i].title != null) i];
    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: SonaGlass.ink,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                border: const Border(bottom: BorderSide(color: SonaGlass.line)),
              ),
            ),
          ),
        ),
        title: Text(a.title ?? 'Design', style: SonaGlass.display(size: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          GlassIconButton(
            icon: _raw ? Icons.article_rounded : Icons.code_rounded,
            label: _raw ? _s(context, 'Rendu', 'Rendered') : _s(context, 'Markdown brut', 'Raw markdown'),
            onTap: () => setState(() => _raw = !_raw),
          ),
          GlassIconButton(
            icon: Icons.copy_rounded,
            label: _s(context, 'Copier', 'Copy'),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: widget.content));
              HapticFeedback.selectionClick();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(_s(context, 'Markdown copié', 'Markdown copied'),
                      style: SonaGlass.body(size: 12.5, c: Colors.white)),
                  backgroundColor: SonaGlass.deep,
                  behavior: SnackBarBehavior.floating,
                ));
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GlassIconButton(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onTap: widget.onPdf),
          ),
        ],
      ),
      body: SonaScene(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  if (a.createdAt != null)
                    _InfoPill(icon: Icons.schedule_rounded, text: DateFormat('dd/MM/yyyy · HH:mm').format(a.createdAt!)),
                  _InfoPill(icon: Icons.notes_rounded, text: '$w ${_s(context, 'mots', 'words')} · ~${(w / 220).ceil()} min'),
                  if (a.resultJson?['model'] != null)
                    _InfoPill(icon: Icons.smart_toy_outlined, text: '${a.resultJson?['provider'] ?? 'IA'} · ${a.resultJson?['model']}'),
                ]),
              ),
              if (!_raw && titled.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: titled.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final idx = titled[i];
                      return _SelectChip(
                        label: _sections[idx].title!,
                        selected: false,
                        onTap: () => _jump(idx),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: _raw
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        child: SelectableText(
                          widget.content,
                          style: SonaGlass.body(size: 12 * _scale, c: SonaGlass.ink, h: 1.5)
                              .copyWith(fontFamily: 'monospace'),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          for (var i = 0; i < _sections.length; i++)
                            Container(
                              key: _keys[i],
                              padding: const EdgeInsets.only(bottom: 6),
                              child: MarkdownBody(
                                data: _sections[i].body,
                                selectable: true,
                                shrinkWrap: true,
                                onTapLink: _openLink,
                                styleSheet: _mdStyle(context, _scale),
                              ),
                            ),
                        ],
                      ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: SonaGlass.line)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: SafeArea(
                  top: false,
                  child: Row(children: [
                    const Icon(Icons.remove_rounded, size: 16, color: SonaGlass.soft),
                    Expanded(
                      child: Slider(
                        value: _scale, min: 0.85, max: 1.4, divisions: 11,
                        activeColor: SonaGlass.deep, label: '${(_scale * 100).round()}%',
                        onChanged: (v) => setState(() => _scale = v),
                      ),
                    ),
                    const Icon(Icons.add_rounded, size: 16, color: SonaGlass.soft),
                    const SizedBox(width: 8),
                    GlassChip(
                      icon: Icons.open_in_new_rounded,
                      label: _s(context, 'Rapport', 'Report'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => AnalysisReportPage(analysis: a)),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// EXPORT PDF (pdf + printing — déjà présents au pubspec, zéro ajout)
// ═══════════════════════════════════════════════════════════════════════════
String _pdfSanitize(String s, {required bool latin1Only}) {
  var t = s
      .replaceAll('’', "'").replaceAll('‘', "'")
      .replaceAll('“', '"').replaceAll('”', '"')
      .replaceAll('–', '-').replaceAll('—', '-')
      .replaceAll('…', '...').replaceAll('•', '-')
      .replaceAllMapped(RegExp(r'!\[([^\]]*)\]\([^)]*\)'), (m) => m[1] ?? '')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1] ?? '')
      .replaceAll('**', '').replaceAll('__', '').replaceAll('`', '');
  if (latin1Only) t = t.replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '');
  return t;
}

Future<void> _shareDesignPdf({
  required String content,
  required String projectCode,
  required String title,
}) async {
  pw.Font regular, bold, mono;
  var latin1Only = false;
  try {
    regular = await PdfGoogleFonts.notoSansRegular();
    bold = await PdfGoogleFonts.notoSansBold();
    mono = await PdfGoogleFonts.notoSansMonoRegular();
  } catch (_) {
    regular = pw.Font.helvetica();
    bold = pw.Font.helveticaBold();
    mono = pw.Font.courier();
    latin1Only = true;
  }
  String clean(String s) => _pdfSanitize(s, latin1Only: latin1Only);

  final blocks = <pw.Widget>[];
  final codeBuf = StringBuffer();
  var inCode = false;
  void flushCode() {
    if (codeBuf.isEmpty) return;
    blocks.add(pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(codeBuf.toString().trimRight(), style: pw.TextStyle(font: mono, fontSize: 8.5)),
    ));
    codeBuf.clear();
  }

  for (final raw in content.split('\n')) {
    final line = raw.trimRight();
    if (line.trimLeft().startsWith('```')) {
      if (inCode) {
        flushCode();
        inCode = false;
      } else {
        inCode = true;
      }
      continue;
    }
    if (inCode) {
      codeBuf.writeln(raw);
      continue;
    }
    final t = clean(line.trim());
    if (t.isEmpty) {
      blocks.add(pw.SizedBox(height: 4));
    } else if (t.startsWith('# ')) {
      blocks.add(pw.Header(level: 0, child: pw.Text(t.substring(2), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold))));
    } else if (t.startsWith('## ')) {
      blocks.add(pw.Header(level: 1, child: pw.Text(t.substring(3), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))));
    } else if (t.startsWith('### ') || t.startsWith('#### ')) {
      final hashes = t.startsWith('#### ') ? 5 : 4;
      blocks.add(pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
        child: pw.Text(t.substring(hashes), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      ));
    } else if (t == '---' || t == '***') {
      blocks.add(pw.Divider());
    } else if (t.startsWith('- ') || t.startsWith('* ') || RegExp(r'^\d+\. ').hasMatch(t)) {
      blocks.add(pw.Padding(
        padding: const pw.EdgeInsets.only(left: 12, bottom: 2),
        child: pw.Paragraph(text: '•  $t', margin: pw.EdgeInsets.zero),
      ));
    } else if (t.startsWith('> ')) {
      blocks.add(pw.Padding(
        padding: const pw.EdgeInsets.only(left: 12, bottom: 4),
        child: pw.Paragraph(
          text: t.substring(2),
          margin: pw.EdgeInsets.zero,
          style: pw.TextStyle(fontStyle: pw.FontStyle.italic, color: PdfColors.grey700),
        ),
      ));
    } else if (t.startsWith('|')) {
      blocks.add(pw.Text(t, style: pw.TextStyle(font: mono, fontSize: 8.5)));
    } else {
      blocks.add(pw.Paragraph(text: t, margin: const pw.EdgeInsets.only(bottom: 4)));
    }
  }
  flushCode();

  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold, italic: regular, boldItalic: bold),
    title: title,
    author: 'SONA S.I — thix_ai',
  );
  final stamp = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 30, 36, 30),
    header: (ctx) => pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('SONA S.I · Design & Prototype',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        pw.Text(clean(projectCode),
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
      ]),
    ),
    footer: (ctx) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('thix_ai · White Frosted Glass · $stamp',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
        pw.Text('${ctx.pageNumber} / ${ctx.pageCount}',
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
      ]),
    ),
    build: (ctx) => [
      pw.Text(clean(title),
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 10),
      ...blocks,
    ],
  ));

  final bytes = await doc.save();
  final safeCode = projectCode.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  await Printing.sharePdf(
    bytes: bytes,
    filename: 'design_${safeCode}_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
  );
}
