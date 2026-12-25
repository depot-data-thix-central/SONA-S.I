// lib/presentation/thix_ia/pages/business_page.dart
//
// SONA S.I — Business Model & Plan / BP Studio (Lot 3 refonte White Frosted Glass).
// Cahier des charges : §4.10 (réutiliser les données validées, placeholders si
// manquants), §1.3 (honnêteté), §7.2, §8 (design).
//
// Logique métier préservée : canevas depuis projectMemoryProvider, génération
// startBusinessPlanAnalysis(ideaDescription: valueProposition ?? fallback),
// nettoyeur _cleanSummary, faits type=='fact'. Ajouts : config fondateur
// (thix_bp_config) via preflight sheet, garde anti-doublon, états complets,
// accès Studio documents / Éditeur BP, polling anti-flicker.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/business_plan_config.dart';
import '../models/project_analysis.dart';
import '../models/project_memory.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../repositories/bp_config_repository.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'bp_document_editor_page.dart';
import 'documents_page.dart';

class BusinessPage extends ConsumerStatefulWidget {
  const BusinessPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<BusinessPage> createState() => _BusinessPageState();
}

class _BusinessPageState extends ConsumerState<BusinessPage> {
  BusinessPlanConfig? _config;
  bool _configLoading = true;
  bool _launching = false;
  Timer? _poll;
  List<ProjectAnalysis> _lastAnalyses = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _syncPolling(ref.read(analysesProvider).value ?? const []);
      await _loadConfig();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    try {
      final cfg = await BpConfigRepository().getByProject(widget.projectCode);
      if (mounted) setState(() { _config = cfg; _configLoading = false; });
    } catch (_) {
      if (mounted) setState(() => _configLoading = false);
    }
  }

  Future<void> _openPreflight() async {
    final saved = await showBusinessPlanPreflightSheet(context, projectCode: widget.projectCode);
    if (saved != null && mounted) {
      setState(() => _config = saved);
      _toast('Configuration enregistrée.');
    }
  }

  void _syncPolling(List<ProjectAnalysis> list) {
    final anyRunning = list.any((a) => a.isRunning);
    if (anyRunning && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.read(analysesProvider.notifier).refresh();
      });
    } else if (!anyRunning && _poll != null) {
      _poll!.cancel();
      _poll = null;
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

  Future<void> _generate() async {
    if (_launching) return;
    final notifier = ref.read(analysesProvider.notifier);
    if (notifier.hasExistingAnalysis('business_plan')) {
      _toast('Un Business Plan existe déjà. Supprimez-le pour le régénérer.');
      return;
    }
    setState(() => _launching = true);
    try {
      final memory = ref.read(projectMemoryProvider).value;
      final idea = memory?.context.valueProposition ??
          'Générer un business plan complet pour ce projet';
      await notifier.startBusinessPlanAnalysis(ideaDescription: idea);
      _toast('Génération du Business Plan lancée.');
    } catch (e) {
      _toast('Échec du lancement : $e', error: true);
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  Future<void> _confirmDelete(ProjectAnalysis a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaGlass.rLg)),
        title: Text('Supprimer ce Business Plan ?', style: SonaGlass.display(size: 16)),
        content: Text('Le résultat sera retiré du projet. Action irréversible.',
            style: SonaGlass.body(size: 13, c: SonaGlass.ink)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('Supprimer', style: SonaGlass.label(size: 12, c: SonaGlass.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(analysesProvider.notifier).deleteAnalysis(a.id);
      _toast('Business Plan supprimé.');
    } catch (e) {
      _toast('Suppression impossible : $e', error: true);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    _toast('Copié dans le presse-papier.');
  }

  Future<void> _openSource(String s) async {
    final uri = Uri.tryParse(s);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      try { await launchUrl(uri, mode: LaunchMode.externalApplication); return; } catch (_) {}
    }
    await _copy(s);
  }

  /// Nettoyeur d'origine conservé à l'identique (aperçu sans JSON brut).
  String _cleanSummary(String? raw) {
    if (raw == null || raw.isEmpty) return 'Analyse en cours...';
    String text = raw.trim();
    if (text.startsWith('{')) {
      text = text.replaceAll(RegExp(r'["{}\[\]_]'), ' ').replaceAll(':', ' - ').trim();
      return text.length > 120 ? '${text.substring(0, 120)}...' : text;
    }
    return text;
  }

  String _contentOf(ProjectAnalysis a) => a.resultJson?['content']?.toString() ?? a.summary ?? '';
  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  int _configFilled(BusinessPlanConfig? c) {
    if (c == null) return 0;
    final values = <Object?>[
      c.productName, c.slogan, c.stage, c.revenueSources, c.persona,
      c.initialCapital, c.fundingTarget, c.fundAllocation, c.year1Goal,
      c.usp, c.acquisitionChannel, c.founderName, c.missingRoles,
    ];
    return values.where((v) => v != null && (v is! String || v.trim().isNotEmpty)).length;
  }

  @override
  Widget build(BuildContext context) {
    final analysesAsync = ref.watch(analysesProvider);
    final memoryAsync = ref.watch(projectMemoryProvider);
    final memory = memoryAsync.value;
    final project = ref.watch(activeProjectProvider).value;

    final live = analysesAsync.value;
    if (live != null) _lastAnalyses = live;
    final plans = (live ?? _lastAnalyses).where((a) => a.type == 'business_plan').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));

    final facts = memory?.facts.where((f) => f.type == 'fact').take(5).toList() ?? const <ProjectFact>[];

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        toolbarHeight: 64, foregroundColor: SonaGlass.ink,
        flexibleSpace: Container(decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          border: Border(bottom: BorderSide(color: SonaGlass.line)))),
        titleSpacing: 4,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Business Model & Plan', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser',
                onTap: () async {
                  await ref.read(analysesProvider.notifier).refresh();
                  await ref.read(projectMemoryProvider.notifier).refresh();
                  await _loadConfig();
                }),
          ),
        ],
      ),
      body: SonaScene(
        child: RefreshIndicator(
          color: SonaGlass.deep,
          onRefresh: () async {
            await ref.read(analysesProvider.notifier).refresh();
            await ref.read(projectMemoryProvider.notifier).refresh();
            await _loadConfig();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _ConfigCard(
                      config: _config, loading: _configLoading,
                      filled: _configFilled(_config), total: 13,
                      onConfigure: _openPreflight,
                    ),
                    const SizedBox(height: 14),
                    _CanvasCard(memory: memory, config: _config),
                    const SizedBox(height: 14),
                    GlassCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(width: 34, height: 34,
                            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)),
                            child: const Icon(Icons.auto_awesome_rounded, size: 18, color: SonaGlass.deep)),
                          const SizedBox(width: 10),
                          Expanded(child: Text('Génération du Business Plan', style: SonaGlass.display(size: 15.5))),
                        ]),
                        const SizedBox(height: 6),
                        Text('Réutilise la mémoire projet et la configuration fondateur. '
                            'Les champs manquants sont signalés — aucun chiffre n’est inventé.',
                            style: SonaGlass.body(size: 11.5)),
                        const SizedBox(height: 12),
                        Opacity(
                          opacity: _launching ? 0.55 : 1,
                          child: IgnorePointer(
                            ignoring: _launching,
                            child: GlassButton(
                              label: 'Générer le Business Plan complet',
                              icon: Icons.auto_awesome_rounded, onTap: _generate, expanded: true,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(child: GlassButton(
                            label: 'Studio documents', icon: Icons.folder_rounded, primary: false, expanded: true,
                            onTap: () => Navigator.push(context, MaterialPageRoute(
                                builder: (_) => DocumentsPage(projectCode: widget.projectCode))),
                          )),
                          const SizedBox(width: 8),
                          Expanded(child: GlassButton(
                            label: 'Éditeur BP', icon: Icons.edit_note_rounded, primary: false, expanded: true,
                            onTap: () => Navigator.push(context, MaterialPageRoute(
                                builder: (_) => BpDocumentEditorPage(projectCode: widget.projectCode))),
                          )),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    if (analysesAsync.hasError && plans.isEmpty)
                      _ErrorCard(message: 'Impossible de charger les Business Plans.',
                          onRetry: () => ref.invalidate(analysesProvider))
                    else if (plans.isEmpty && analysesAsync.isLoading)
                      const _LoadingCard()
                    else if (plans.isEmpty)
                      EmptyGlass(
                        icon: Icons.description_rounded,
                        title: 'Aucun Business Plan généré',
                        subtitle: 'Complétez la mémoire projet et la configuration, puis générez.',
                        actionLabel: 'Générer',
                        onAction: _generate,
                      )
                    else ...[
                      SectionTitle(icon: Icons.menu_book_rounded, title: 'Business Plans',
                          actionLabel: 'Actualiser', onAction: () => ref.read(analysesProvider.notifier).refresh()),
                      const SizedBox(height: 10),
                      for (final a in plans) ...[
                        _PlanCard(
                          analysis: a, content: _contentOf(a), preview: _cleanSummary(a.summary),
                          norm: _norm,
                          onCopy: () => _copy(_contentOf(a)),
                          onDelete: () => _confirmDelete(a),
                          onCancel: () async {
                            try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); }
                            catch (e) { _toast('Annulation impossible : $e', error: true); }
                          },
                          onRetry: _generate,
                          onSource: _openSource,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    if (memory != null && memory.openQuestions.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(icon: Icons.help_outline_rounded, title: 'Questions ouvertes'),
                      const SizedBox(height: 10),
                      GlassCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final q in memory.openQuestions.take(6))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const Icon(Icons.arrow_right_rounded, size: 16, color: SonaGlass.blue),
                                const SizedBox(width: 4),
                                Expanded(child: Text(q, style: SonaGlass.body(size: 12, c: SonaGlass.ink))),
                              ]),
                            ),
                        ]),
                      ),
                    ],
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(icon: Icons.verified_rounded, title: 'Faits business'),
                      const SizedBox(height: 10),
                      for (final f in facts) ...[_FactTile(fact: f, onSource: _openSource), const SizedBox(height: 8)],
                    ],
                    const SizedBox(height: 18),
                    const _StructureCard(),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ============================================================================
/// WIDGETS PRIVÉS
/// ============================================================================

class _ConfigCard extends StatelessWidget {
  const _ConfigCard({required this.config, required this.loading, required this.filled,
      required this.total, required this.onConfigure});
  final BusinessPlanConfig? config;
  final bool loading;
  final int filled, total;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final c = config;
    final money = NumberFormat.currency(symbol: r'$', decimalDigits: 0);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 34, height: 34,
            decoration: BoxDecoration(color: SonaGlass.gold.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
            child: const Icon(Icons.tune_rounded, size: 18, color: SonaGlass.gold)),
          const SizedBox(width: 10),
          Expanded(child: Text('Configuration fondateur', style: SonaGlass.display(size: 15.5))),
          if (!loading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: (filled >= total ? SonaGlass.success : SonaGlass.blue).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(9)),
              child: Text('$filled/$total', style: SonaGlass.label(size: 10.5,
                  c: filled >= total ? SonaGlass.success : SonaGlass.blue, w: FontWeight.w800)),
            ),
        ]),
        const SizedBox(height: 10),
        if (loading)
          const GlassProgress(value: 0.1, height: 4)
        else if (c == null)
          Text('Aucune configuration. Renseignez le produit, le modèle, le financement et l’équipe '
              'pour un Business Plan fidèle à votre projet.', style: SonaGlass.body(size: 12, c: SonaGlass.ink))
        else ...[
          if (c.productName != null) _kv('Produit', c.productName!),
          if (c.stage != null) _kv('Stade', c.stage!),
          if (c.initialCapital != null) _kv('Capital initial', money.format(c.initialCapital)),
          if (c.fundingTarget != null) _kv('Montant recherché', money.format(c.fundingTarget)),
          if (c.persona != null) _kv('Cible', c.persona!),
          if (filled < total)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${total - filled} champ(s) manquant(s) — des placeholders seront utilisés.',
                  style: SonaGlass.body(size: 10.5, c: SonaGlass.warn)),
            ),
        ],
        const SizedBox(height: 12),
        GlassButton(
          label: c == null ? 'Configurer le Business Plan' : 'Modifier la configuration',
          icon: Icons.edit_rounded, onTap: onConfigure, expanded: true,
        ),
      ]),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(k, style: SonaGlass.body(size: 11.5))),
          Expanded(child: Text(v, style: SonaGlass.label(size: 11.5, c: SonaGlass.ink))),
        ]),
      );
}

class _CanvasCard extends StatelessWidget {
  const _CanvasCard({required this.memory, required this.config});
  final ProjectMemory? memory;
  final BusinessPlanConfig? config;

  @override
  Widget build(BuildContext context) {
    final ctx = memory?.context;
    final rows = <(String, String)>[
      ('Problème', ctx?.problem ?? 'Non défini'),
      ('Solution', ctx?.solution ?? 'Non défini'),
      ('Proposition de valeur', ctx?.valueProposition ?? 'Non défini'),
      ('Clients cibles', (ctx?.targetCustomers.isEmpty ?? true) ? 'Non défini' : ctx!.targetCustomers.join(', ')),
      ('Sources de revenus', config?.revenueSources ?? 'Non défini'),
      ('Canaux', config?.acquisitionChannel ?? 'Non défini'),
      ('Avantage (USP)', config?.usp ?? 'Non défini'),
    ];
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 34, height: 34,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)),
            child: const Icon(Icons.dashboard_customize_rounded, size: 18, color: SonaGlass.deep)),
          const SizedBox(width: 10),
          Expanded(child: Text('Business Model Canvas', style: SonaGlass.display(size: 15.5))),
        ]),
        const SizedBox(height: 12),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 130, child: Text(label, style: SonaGlass.label(size: 11, c: SonaGlass.soft))),
              Expanded(child: Text(value,
                  style: SonaGlass.body(size: 12, c: value == 'Non défini' ? SonaGlass.soft : SonaGlass.ink))),
            ]),
          ),
      ]),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final AnalysisStatus status;
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      AnalysisStatus.completed => ('Terminé', SonaGlass.success),
      AnalysisStatus.running || AnalysisStatus.queued => ('En cours', SonaGlass.blue),
      AnalysisStatus.failed => ('Échec', SonaGlass.danger),
      AnalysisStatus.cancelled => ('Annulée', SonaGlass.soft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9),
          border: Border.all(color: color.withValues(alpha: 0.35))),
      child: Text(label, style: SonaGlass.label(size: 10, c: color, w: FontWeight.w800)),
    );
  }
}

class _PlanCard extends StatefulWidget {
  const _PlanCard({required this.analysis, required this.content, required this.preview,
      required this.norm, required this.onCopy, required this.onDelete,
      required this.onCancel, required this.onRetry, required this.onSource});
  final ProjectAnalysis analysis;
  final String content, preview;
  final double Function(num) norm;
  final VoidCallback onCopy, onDelete, onRetry;
  final Future<void> Function() onCancel;
  final ValueChanged<String> onSource;

  @override
  State<_PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends State<_PlanCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!);
    final conf = widget.norm(a.confidence);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 30, height: 30,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.description_rounded, size: 16, color: SonaGlass.deep)),
          const SizedBox(width: 9),
          Expanded(child: Text(a.title ?? 'Business Plan', style: SonaGlass.display(size: 14.5),
              maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          _StatusChip(status: a.status),
        ]),
        if (date != null || a.aiModelUsed != null) ...[
          const SizedBox(height: 6),
          Text([if (date != null) date, if (a.aiModelUsed != null) a.aiModelUsed!].join(' · '),
              style: SonaGlass.body(size: 10.5)),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          GlassProgress(value: a.progress <= 0 ? 0.04 : widget.norm(a.progress)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Génération en cours…', style: SonaGlass.body(size: 12))),
            TextButton(onPressed: () => widget.onCancel(),
                child: Text('Annuler', style: SonaGlass.label(size: 11.5, c: SonaGlass.danger))),
          ]),
        ] else if (a.isFailed) ...[
          Text(widget.content.isEmpty ? 'La génération a échoué. Vous pouvez réessayer.' : widget.content,
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
          const SizedBox(height: 10),
          GlassButton(label: 'Réessayer', icon: Icons.replay_rounded, onTap: widget.onRetry),
        ] else if (a.status == AnalysisStatus.cancelled) ...[
          Text('Génération annulée.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 10),
          GlassButton(label: 'Relancer', icon: Icons.play_arrow_rounded, onTap: widget.onRetry, primary: false),
        ] else ...[
          // Aperçu nettoyé (logique d'origine) + contenu complet dépliable.
          Text(_expanded ? widget.content : widget.preview,
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.5)),
          if (widget.content.length > widget.preview.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? 'Réduire' : 'Lire le plan complet',
                    style: SonaGlass.label(size: 11.5, c: SonaGlass.blue)),
              ),
            ),
          if (_expanded && widget.content.isNotEmpty)
            MarkdownBody(data: widget.content, selectable: true, shrinkWrap: true,
                styleSheet: _mdSheet(), onTapLink: (_, href, __) { if (href != null) widget.onSource(href); }),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GlassProgress(value: conf, height: 5)),
            const SizedBox(width: 10),
            Text('Confiance déclarée : ${(conf * 100).round()} % (indicatif)',
                style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
          ]),
          if (a.sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in a.sources.take(8))
                GlassChip(icon: Icons.link_rounded,
                    label: Uri.tryParse(s)?.host.isNotEmpty == true ? Uri.parse(s).host : (s.length > 34 ? '${s.substring(0, 34)}…' : s),
                    onTap: () => widget.onSource(s)),
            ]),
          ],
          const SizedBox(height: 12),
          Row(children: [
            GlassChip(icon: Icons.copy_rounded, label: 'Copier', onTap: widget.onCopy),
            const SizedBox(width: 8),
            GlassChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: widget.onDelete),
          ]),
        ],
      ]),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact, required this.onSource});
  final ProjectFact fact;
  final ValueChanged<String> onSource;
  @override
  Widget build(BuildContext context) {
    final src = fact.sourceUrl ?? fact.sourceName;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(onTap: () => onSource(src),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue),
              const SizedBox(width: 5),
              Flexible(child: Text(fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10.5, c: SonaGlass.blue))),
            ])),
        ],
      ]),
    );
  }
}

class _StructureCard extends StatelessWidget {
  const _StructureCard();
  @override
  Widget build(BuildContext context) {
    const sections = [
      'Résumé exécutif', 'Proposition de valeur', 'Marché', 'Stratégie',
      'Équipe', 'Finances', 'Risques', 'Feuille de route',
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Structure du Business Plan', style: SonaGlass.label(size: 11, c: SonaGlass.deep)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < sections.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: SonaGlass.line)),
              child: Text('${i + 1}. ${sections[i]}', style: SonaGlass.label(size: 10, c: SonaGlass.ink)),
            ),
        ]),
        const SizedBox(height: 8),
        Text('Les sections suivent ce canevas. Les données manquantes apparaissent comme placeholders, '
            'jamais comme des chiffres inventés.', style: SonaGlass.body(size: 10.5)),
      ]),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();
  @override
  Widget build(BuildContext context) => GlassCard(child: Column(children: [
        const GlassProgress(value: 0.1, height: 4),
        const SizedBox(height: 12),
        Text('Chargement des Business Plans…', style: SonaGlass.body(size: 12.5)),
      ]));
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.wifi_off_rounded, size: 18, color: SonaGlass.danger),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink))),
        ]),
        const SizedBox(height: 12),
        GlassButton(label: 'Réessayer', icon: Icons.refresh_rounded, onTap: onRetry),
      ]));
}

MarkdownStyleSheet _mdSheet() => MarkdownStyleSheet(
      p: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5),
      h1: SonaGlass.display(size: 17), h2: SonaGlass.display(size: 15.5), h3: SonaGlass.display(size: 14),
      strong: SonaGlass.body(size: 13, c: SonaGlass.ink, w: FontWeight.w800),
      a: SonaGlass.body(size: 13, c: SonaGlass.blue, w: FontWeight.w700),
      listBullet: SonaGlass.body(size: 13, c: SonaGlass.deep),
      code: SonaGlass.body(size: 12, c: SonaGlass.deep).copyWith(fontFamily: 'monospace', backgroundColor: SonaGlass.mist),
      blockquoteDecoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: SonaGlass.blue, width: 3))),
      blockquotePadding: const EdgeInsets.all(10),
      tableHead: SonaGlass.label(size: 11.5, c: SonaGlass.deep),
      tableBody: SonaGlass.body(size: 12, c: SonaGlass.ink),
      tableBorder: TableBorder.all(color: SonaGlass.line),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
