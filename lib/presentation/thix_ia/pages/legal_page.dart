// lib/presentation/thix_ia/pages/legal_page.dart
//
// SONA S.I — Regulatory Intelligence (Lot 2 refonte White Frosted Glass).
// Cahier des charges : §4.8 (sources officielles, date, juridiction, pas d'avis
// juridique personnalisé), §1.3 (honnêteté), §7.2, §8 (design).
//
// Logique métier préservée : juridictions d'origine (RDC, RW, OHADA, KE, UG),
// fallback secteur 'General', disclaimer exact, filtre de faits historique
// (type == 'legal' || 'loi' || 'réglementation'), startLegalAnalysis.
// Ajouts : description d'activité, badge source officielle (heuristique),
// date de consultation, repères de démarches, états complets, polling cache.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/project_analysis.dart';
import '../models/project_memory.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';

class LegalPage extends ConsumerStatefulWidget {
  const LegalPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends ConsumerState<LegalPage> {
  // Juridictions d'origine conservées + extensions panafricaines.
  static const _jurisdictions = <String, String>{
    'RDC': 'RDC — Congo-Kinshasa',
    'RW': 'Rwanda',
    'KE': 'Kenya',
    'UG': 'Ouganda',
    'OHADA': 'OHADA (espace régional)',
    'TZ': 'Tanzanie',
    'BI': 'Burundi',
    'CM': 'Cameroun',
    'SN': 'Sénégal',
    'CI': "Côte d'Ivoire",
    'NG': 'Nigeria',
    'GH': 'Ghana',
    'ZA': 'Afrique du Sud',
  };

  static const _sectors = <String>[
    'General', 'AgriTech', 'Fintech', 'HealthTech', 'EdTech', 'E-commerce',
    'Restauration & Alimentation', 'Beauté & Cosmétique', 'Mode & Textile',
    'Transport & Logistique', 'Énergie', 'Immobilier', 'Services B2B',
    'Numérique & SaaS', 'Artisanat', 'Tourisme', 'Industrie & Transformation',
  ];

  // Disclaimer d'origine conservé à l'identique (cahier §4.8).
  final _disclaimer =
      "Cette analyse est fournie à titre informatif et ne constitue pas un avis juridique. "
      "Consultez un avocat agréé dans votre juridiction pour validation. "
      "Sources : Journal Officiel RDC, OHADA, ARCA.";

  String? _jurisdictionOverride;
  String? _sectorOverride;
  final _activity = TextEditingController();
  bool _launching = false;
  Timer? _poll;
  List<ProjectAnalysis> _lastAnalyses = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _activity.dispose();
    super.dispose();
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

  Future<void> _startLegal({required String jurisdiction, required String sector}) async {
    if (_launching) return;
    final notifier = ref.read(analysesProvider.notifier);
    if (notifier.hasExistingAnalysis('legal')) {
      _toast('Une analyse juridique existe déjà. Supprimez-la pour la relancer.');
      return;
    }
    setState(() => _launching = true);
    try {
      final activity = _activity.text.trim();
      await notifier.startLegalAnalysis(
        jurisdiction: jurisdiction,
        sector: sector,
        ideaDescription: activity.isEmpty ? null : activity,
      );
      _toast('Analyse juridique $jurisdiction lancée.');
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
        title: Text('Supprimer cette analyse ?', style: SonaGlass.display(size: 16)),
        content: Text('Le résultat et ses sources seront retirés du projet. Action irréversible.',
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
      _toast('Analyse supprimée.');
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

  /// Filtre historique conservé à l'identique.
  bool _isLegalFact(ProjectFact f) =>
      f.type == 'legal' ||
      f.content.toLowerCase().contains('loi') ||
      f.content.toLowerCase().contains('réglementation');

  /// Heuristique de domaine officiel/institutionnel — étiquetée comme telle.
  bool _isOfficialDomain(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return host.contains('.gov') || host.contains('.gouv') || host.contains('.go.') ||
        host.contains('journalofficiel') || host.contains('leganet') || host.contains('ohada');
  }

  String _contentOf(ProjectAnalysis a) => a.resultJson?['content']?.toString() ?? a.summary ?? '';
  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  @override
  Widget build(BuildContext context) {
    final analysesAsync = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final legalFacts = ref.watch(projectFactsProvider).where(_isLegalFact).toList();

    final live = analysesAsync.value;
    if (live != null) _lastAnalyses = live;
    final legal = (live ?? _lastAnalyses).where((a) => a.type == 'legal').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));

    // Juridiction : override utilisateur, sinon pays du projet s'il est connu.
    final projectCountry = project?.country ?? '';
    final inferred = _jurisdictions.entries
        .where((e) => e.value.toLowerCase().contains(projectCountry.toLowerCase()) && projectCountry.isNotEmpty)
        .map((e) => e.key)
        .firstOrNull;
    final jurisdiction = _jurisdictionOverride ?? inferred ?? 'RDC';
    final sector = _sectorOverride ??
        ((project?.sector.isNotEmpty ?? false) && _sectors.contains(project!.sector) ? project.sector : 'General');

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
          Text('Regulatory Intelligence', style: SonaGlass.display(size: 16.5)),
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
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // Disclaimer obligatoire — conservé, mis en avant.
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SonaGlass.warn.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(SonaGlass.rMd),
                        border: Border.all(color: SonaGlass.warn.withValues(alpha: 0.35)),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.warning_amber_rounded, color: SonaGlass.warn, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_disclaimer,
                            style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4))),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    GlassCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(width: 34, height: 34,
                            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)),
                            child: const Icon(Icons.gavel_rounded, size: 18, color: SonaGlass.deep)),
                          const SizedBox(width: 10),
                          Expanded(child: Text('Cadre de la vérification', style: SonaGlass.display(size: 15.5))),
                        ]),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(child: _Dropdown(
                            label: 'Juridiction', value: jurisdiction,
                            items: _jurisdictions.keys.toList(),
                            labelOf: (k) => _jurisdictions[k] ?? k,
                            onChanged: (v) => setState(() => _jurisdictionOverride = v),
                          )),
                          const SizedBox(width: 10),
                          Expanded(child: _Dropdown(
                            label: 'Secteur', value: sector, items: _sectors,
                            onChanged: (v) => setState(() => _sectorOverride = v),
                          )),
                        ]),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _activity,
                          maxLines: 3, maxLength: 600,
                          style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.4),
                          decoration: InputDecoration(
                            labelText: 'Décrivez votre activité (optionnel mais recommandé)',
                            hintText: 'Ex. Transformation et vente de jus de fruits pasteurisés à Kinshasa…',
                            labelStyle: SonaGlass.body(size: 11.5),
                            hintStyle: SonaGlass.body(size: 11.5),
                            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: const BorderSide(color: SonaGlass.blue, width: 1.4)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Opacity(
                          opacity: _launching ? 0.55 : 1,
                          child: IgnorePointer(
                            ignoring: _launching,
                            child: GlassButton(
                              label: 'Vérifier la réglementation',
                              icon: Icons.verified_user_rounded,
                              onTap: () => _startLegal(jurisdiction: jurisdiction, sector: sector),
                              expanded: true,
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    if (analysesAsync.hasError && legal.isEmpty)
                      _ErrorCard(message: 'Impossible de charger les analyses.',
                          onRetry: () => ref.invalidate(analysesProvider))
                    else if (legal.isEmpty && analysesAsync.isLoading)
                      const _LoadingCard()
                    else if (legal.isEmpty)
                      EmptyGlass(
                        icon: Icons.balance_rounded,
                        title: 'Aucune analyse juridique',
                        subtitle: 'Lancez une vérification pour obtenir lois, décrets, licences et autorités compétentes.',
                        actionLabel: 'Vérifier',
                        onAction: () => _startLegal(jurisdiction: jurisdiction, sector: sector),
                      )
                    else ...[
                      SectionTitle(icon: Icons.article_rounded, title: 'Analyses réglementaires',
                          actionLabel: 'Actualiser', onAction: () => ref.read(analysesProvider.notifier).refresh()),
                      const SizedBox(height: 10),
                      for (final a in legal) ...[
                        _LegalAnalysisCard(
                          analysis: a, content: _contentOf(a), norm: _norm,
                          isOfficial: _isOfficialDomain,
                          onCopy: () => _copy(_contentOf(a)),
                          onDelete: () => _confirmDelete(a),
                          onCancel: () async {
                            try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); }
                            catch (e) { _toast('Annulation impossible : $e', error: true); }
                          },
                          onRetry: () => _startLegal(jurisdiction: jurisdiction, sector: sector),
                          onSource: _openSource,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    const SizedBox(height: 6),
                    const _FormalitiesGuide(),
                    if (legalFacts.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(icon: Icons.menu_book_rounded, title: 'Textes de référence du projet'),
                      const SizedBox(height: 10),
                      for (final f in legalFacts) ...[
                        _FactTile(fact: f, onSource: _openSource, isOfficial: _isOfficialDomain),
                        const SizedBox(height: 8),
                      ],
                    ],
                    const SizedBox(height: 18),
                    const _MethodologyCard(),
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

class _Dropdown extends StatelessWidget {
  const _Dropdown({required this.label, required this.value, required this.items,
      required this.onChanged, this.labelOf});
  final String label, value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String Function(String)? labelOf;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label, button: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(SonaGlass.rSm),
            border: Border.all(color: SonaGlass.line),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true, value: value,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: SonaGlass.soft),
              style: SonaGlass.body(size: 12, c: SonaGlass.ink, w: FontWeight.w600),
              borderRadius: BorderRadius.circular(SonaGlass.rSm),
              selectedItemBuilder: (_) => [
                for (final v in items)
                  Align(alignment: Alignment.centerLeft,
                      child: Text(labelOf?.call(v) ?? v, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: SonaGlass.body(size: 12, c: SonaGlass.ink, w: FontWeight.w600))),
              ],
              items: [
                for (final v in items)
                  DropdownMenuItem(value: v, child: Text(labelOf?.call(v) ?? v, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      );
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

class _LegalAnalysisCard extends StatelessWidget {
  const _LegalAnalysisCard({required this.analysis, required this.content, required this.norm,
      required this.isOfficial, required this.onCopy, required this.onDelete,
      required this.onCancel, required this.onRetry, required this.onSource});
  final ProjectAnalysis analysis;
  final String content;
  final double Function(num) norm;
  final bool Function(String) isOfficial;
  final VoidCallback onCopy, onDelete, onRetry;
  final Future<void> Function() onCancel;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final consulted = a.completedAt ?? a.createdAt;
    final date = consulted == null ? null : DateFormat('dd/MM/yyyy').format(consulted);
    final conf = norm(a.confidence);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 30, height: 30,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.gavel_rounded, size: 16, color: SonaGlass.deep)),
          const SizedBox(width: 9),
          Expanded(child: Text(a.title ?? 'Analyse réglementaire', style: SonaGlass.display(size: 14.5),
              maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          _StatusChip(status: a.status),
        ]),
        if (date != null) ...[
          const SizedBox(height: 6),
          Text('Consultation : $date${a.aiModelUsed != null ? ' · ${a.aiModelUsed}' : ''}',
              style: SonaGlass.body(size: 10.5)),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          GlassProgress(value: a.progress <= 0 ? 0.04 : norm(a.progress)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Vérification en cours…', style: SonaGlass.body(size: 12))),
            TextButton(onPressed: () => onCancel(), child: Text('Annuler', style: SonaGlass.label(size: 11.5, c: SonaGlass.danger))),
          ]),
        ] else if (a.isFailed) ...[
          Text(content.isEmpty ? 'La vérification a échoué. Vous pouvez réessayer.' : content,
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
          const SizedBox(height: 10),
          GlassButton(label: 'Réessayer', icon: Icons.replay_rounded, onTap: onRetry),
        ] else if (a.status == AnalysisStatus.cancelled) ...[
          Text('Analyse annulée.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 10),
          GlassButton(label: 'Relancer', icon: Icons.play_arrow_rounded, onTap: onRetry, primary: false),
        ] else ...[
          if (content.isNotEmpty)
            MarkdownBody(data: content, selectable: true, shrinkWrap: true,
                styleSheet: _mdSheet(), onTapLink: (_, href, __) { if (href != null) onSource(href); })
          else
            Text('Résultat vide — relancez la vérification.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GlassProgress(value: conf, height: 5)),
            const SizedBox(width: 10),
            Text('Confiance déclarée : ${(conf * 100).round()} % (indicatif)',
                style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
          ]),
          if (a.sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Sources (${a.sources.length})', style: SonaGlass.label(size: 10.5, c: SonaGlass.deep)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in a.sources.take(10))
                _SourceChip(url: s, official: isOfficial(s), onTap: () => onSource(s)),
            ]),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SonaGlass.mist.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(SonaGlass.rSm),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded, size: 14, color: SonaGlass.blue),
              const SizedBox(width: 7),
              Expanded(child: Text(
                'Points à confirmer auprès de l’autorité compétente ou d’un avocat agréé. '
                'Ceci n’est pas un avis juridique personnalisé.',
                style: SonaGlass.body(size: 10.5, c: SonaGlass.ink),
              )),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            GlassChip(icon: Icons.copy_rounded, label: 'Copier', onTap: onCopy),
            const SizedBox(width: 8),
            GlassChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: onDelete),
          ]),
        ],
      ]),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.url, required this.official, required this.onTap});
  final String url;
  final bool official;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(url)?.host ?? '';
    final label = host.isNotEmpty ? host : (url.length > 30 ? '${url.substring(0, 30)}…' : url);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: official ? SonaGlass.success.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: official ? SonaGlass.success.withValues(alpha: 0.4) : SonaGlass.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(official ? Icons.verified_rounded : Icons.link_rounded, size: 13,
                color: official ? SonaGlass.success : SonaGlass.deep),
            const SizedBox(width: 6),
            Text(label, style: SonaGlass.label(size: 11, w: FontWeight.w800,
                c: official ? SonaGlass.success : SonaGlass.deep)),
            if (official) ...[
              const SizedBox(width: 5),
              Text('officiel*', style: SonaGlass.label(size: 8.5, c: SonaGlass.soft)),
            ],
          ]),
        ),
      ),
    );
  }
}

class _FormalitiesGuide extends StatelessWidget {
  const _FormalitiesGuide();
  @override
  Widget build(BuildContext context) {
    const steps = <(IconData, String, String)>[
      (Icons.business_rounded, 'Immatriculation', 'Registre du commerce / guichet unique selon le pays.'),
      (Icons.receipt_long_rounded, 'Fiscalité', 'Identifiant fiscal, régime d’imposition, déclarations.'),
      (Icons.workspace_premium_rounded, 'Licences sectorielles', 'Autorisations spécifiques au secteur et à l’activité.'),
      (Icons.groups_rounded, 'Obligations sociales', 'Affiliation et cotisations si vous employez du personnel.'),
      (Icons.privacy_tip_rounded, 'Données & consommateurs', 'Protection des données et information des clients.'),
    ];
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Repères de démarches', style: SonaGlass.display(size: 14.5)),
        const SizedBox(height: 4),
        Text('Cadre général — à confirmer selon votre juridiction et votre secteur.',
            style: SonaGlass.body(size: 10.5)),
        const SizedBox(height: 10),
        for (final (icon, title, sub) in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 30, height: 30,
                decoration: BoxDecoration(color: SonaGlass.blue.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 15, color: SonaGlass.blue)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: SonaGlass.label(size: 12, c: SonaGlass.ink)),
                const SizedBox(height: 2),
                Text(sub, style: SonaGlass.body(size: 11)),
              ])),
            ]),
          ),
      ]),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact, required this.onSource, required this.isOfficial});
  final ProjectFact fact;
  final ValueChanged<String> onSource;
  final bool Function(String) isOfficial;
  @override
  Widget build(BuildContext context) {
    final src = fact.sourceUrl ?? fact.sourceName;
    final official = fact.sourceUrl != null && isOfficial(fact.sourceUrl!);
    final verified = fact.dateVerified ?? fact.dateCollected;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (official ? SonaGlass.success : SonaGlass.blue).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8)),
            child: Text(official ? 'Source officielle*' : 'Référence',
                style: SonaGlass.label(size: 9.5, c: official ? SonaGlass.success : SonaGlass.blue, w: FontWeight.w800)),
          ),
          const Spacer(),
          Text('${(fact.confidence * 100).round()} %', style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
        ]),
        const SizedBox(height: 8),
        Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(onTap: () => onSource(src),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue),
              const SizedBox(width: 5),
              Flexible(child: Text(fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10.5, c: SonaGlass.blue))),
              if (verified != null) ...[
                const SizedBox(width: 8),
                Text(DateFormat('dd/MM/yyyy').format(verified), style: SonaGlass.body(size: 9.5)),
              ],
            ])),
        ],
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
        Text('Chargement des analyses…', style: SonaGlass.body(size: 12.5)),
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

class _MethodologyCard extends StatelessWidget {
  const _MethodologyCard();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: SonaGlass.mist.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(SonaGlass.rMd), border: Border.all(color: SonaGlass.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Méthode & limites', style: SonaGlass.label(size: 11, c: SonaGlass.deep)),
          const SizedBox(height: 6),
          Text('• Sources officielles prioritaires ; le badge « officiel* » est une heuristique de domaine, pas une certification.\n'
              '• La date de consultation est affichée ; les textes évoluent — revérifiez avant toute décision.\n'
              '• Les repères de démarches sont généraux et ne remplacent pas une vérification locale.\n'
              '• Cette analyse n’est pas un avis juridique personnalisé.',
              style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
        ]),
      );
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
