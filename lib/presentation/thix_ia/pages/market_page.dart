// lib/presentation/thix_ia/pages/market_page.dart
//
// SONA S.I — Market Intelligence (Lot 1 refonte White Frosted Glass).
// Cahier des charges : §4.3 (TAM/SAM/SOM, concurrents, sources, fraîcheur),
// §1.3 (honnêteté : estimation ≠ fait), §7.2 (sources/confiance), §8 (design).
//
// Logique métier préservée : analysesProvider.startMarketAnalysis /
// startCompetitorAnalysis / cancelAnalysis / deleteAnalysis, projectFactsProvider.
// Aucun import vers les widgets cassés (fact_card / insight_card) : rendu autonome.
// Ajouts : sélecteurs pays/secteur, moteur déterministe MarketSizingEngine,
// sources cliquables, polling avec cache anti-flicker, états complets.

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

/// ============================================================================
/// MOTEUR DÉTERMINISTE — TAM / SAM / SOM (cahier §4.3)
/// Pur, sans I/O, testable unitairement. L'IA n'intervient pas dans le calcul.
/// ============================================================================
class MarketSizingEngine {
  const MarketSizingEngine._();

  /// TAM = audience × valeur annuelle ; SAM = TAM × % adressable ;
  /// SOM = SAM × % pénétration visée. Entrées = hypothèses utilisateur.
  static ({double tam, double sam, double som}) compute({
    required double audience,
    required double addressablePct,
    required double penetrationPct,
    required double annualValue,
  }) {
    assert(audience >= 0 && annualValue >= 0);
    final a = addressablePct.clamp(0, 100) / 100.0;
    final p = penetrationPct.clamp(0, 100) / 100.0;
    final tam = audience * annualValue;
    final sam = tam * a;
    return (tam: tam, sam: sam, som: sam * p);
  }

  static String summary({
    required double audience,
    required double addressablePct,
    required double penetrationPct,
    required double annualValue,
    required String country,
    required String sector,
  }) {
    final r = compute(
      audience: audience,
      addressablePct: addressablePct,
      penetrationPct: penetrationPct,
      annualValue: annualValue,
    );
    final f = NumberFormat.compactCurrency(symbol: r'$', decimalDigits: 1);
    return 'Estimation TAM/SAM/SOM — $country · $sector\n'
        'Hypothèses : audience ${NumberFormat.decimalPattern().format(audience)} pers., '
        'adressable ${addressablePct.toStringAsFixed(1)} %, '
        'pénétration visée ${penetrationPct.toStringAsFixed(1)} %, '
        'panier annuel ${f.format(annualValue)}.\n'
        'TAM ${f.format(r.tam)} · SAM ${f.format(r.sam)} · SOM ${f.format(r.som)}.\n'
        'Estimation fondée sur des hypothèses déclarées — pas une donnée vérifiée.';
  }
}

/// ============================================================================
/// PAGE
/// ============================================================================
class MarketPage extends ConsumerStatefulWidget {
  const MarketPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends ConsumerState<MarketPage> {
  static const _countries = <String>[
    'RDC', 'Rwanda', 'Kenya', 'Tanzanie', 'Burundi', 'Ouganda', 'Congo',
    'Sénégal', "Côte d'Ivoire", 'Cameroun', 'Nigeria', 'Ghana', 'Bénin', 'Togo',
    'Mali', 'Burkina Faso', 'Gabon', 'Zambie', 'Afrique du Sud', 'Éthiopie',
    'Maroc', 'Tunisie', 'Madagascar',
  ];
  static const _sectors = <String>[
    'AgriTech', 'Fintech', 'HealthTech', 'EdTech', 'E-commerce',
    'Restauration & Alimentation', 'Beauté & Cosmétique', 'Mode & Textile',
    'Transport & Logistique', 'Énergie', 'Immobilier', 'Services B2B',
    'Numérique & SaaS', 'Artisanat', 'Tourisme', 'Industrie & Transformation',
    'Élevage & Pêche', 'Médias & Divertissement',
  ];

  String? _countryOverride;
  String? _sectorOverride;
  bool _launching = false;
  Timer? _poll;

  /// Cache anti-flicker : `refresh()` du provider repasse par AsyncLoading sans
  /// valeur ; on conserve le dernier rendu pour ne jamais vider l'écran.
  List<ProjectAnalysis> _lastAnalyses = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _syncPolling(List<ProjectAnalysis> list) {
    final anyRunning = list.any((a) => a.isRunning);
    if (anyRunning && _poll == null) {
      // Reprise progressive : le provider ne pousse pas encore le realtime ici.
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

  Future<void> _launch(String type, {required String country, required String sector, String? idea}) async {
    if (_launching) return;
    final notifier = ref.read(analysesProvider.notifier);
    if (notifier.hasExistingAnalysis(type)) {
      _toast(type == 'market'
          ? 'Une étude de marché existe déjà. Supprimez-la pour la relancer.'
          : 'Une analyse concurrentielle existe déjà. Supprimez-la pour la relancer.');
      return;
    }
    setState(() => _launching = true);
    try {
      if (type == 'market') {
        await notifier.startMarketAnalysis(country: country, sector: sector, ideaDescription: idea);
      } else {
        await notifier.startCompetitorAnalysis(country: country, sector: sector, ideaDescription: idea);
      }
      _toast('Analyse lancée — résultats en cours de génération.');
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Supprimer', style: SonaGlass.label(size: 12, c: SonaGlass.danger)),
          ),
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

  Future<void> _cancel(ProjectAnalysis a) async {
    try {
      await ref.read(analysesProvider.notifier).cancelAnalysis(a.id);
      _toast('Analyse annulée.');
    } catch (e) {
      _toast('Annulation impossible : $e', error: true);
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
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      } catch (_) {/* fallback copie */}
    }
    await _copy(s);
  }

  /// Filtre d'affichage (logique historique conservée : « marché » / « market »,
  /// étendue aux signaux marché évidents — purement présentationnel).
  bool _isMarketFact(ProjectFact f) {
    final c = f.content.toLowerCase();
    return c.contains('marché') || c.contains('market') || c.contains('concurrent') ||
        c.contains('prix') || c.contains('demande') || c.contains('client');
  }

  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  String _contentOf(ProjectAnalysis a) =>
      a.resultJson?['content']?.toString() ?? a.summary ?? '';

  @override
  Widget build(BuildContext context) {
    final analysesAsync = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final facts = ref.watch(projectFactsProvider).where(_isMarketFact).toList();

    final live = analysesAsync.value;
    if (live != null) _lastAnalyses = live;
    final source = live ?? _lastAnalyses;
    final combined = [...source]..sort((a, b) =>
        (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));

    final country = _countryOverride ??
        ((project?.country.isNotEmpty ?? false) ? project!.country : 'RDC');
    final sector = _sectorOverride ??
        ((project?.sector.isNotEmpty ?? false) ? project!.sector : 'AgriTech');

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        foregroundColor: SonaGlass.ink,
        flexibleSpace: const _GlassBar(),
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Market Intelligence', style: SonaGlass.display(size: 16.5)),
            Text(project?.name ?? widget.projectCode,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaGlass.body(size: 10.5)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GlassIconButton(
              icon: Icons.refresh_rounded,
              label: 'Actualiser',
              onTap: () async {
                await ref.read(analysesProvider.notifier).refresh();
                await ref.read(projectMemoryProvider.notifier).refresh();
              },
            ),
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
                    if (analysesAsync.isLoading && source.isNotEmpty) ...[
                      const GlassProgress(value: 0.05, height: 3),
                      const SizedBox(height: 10),
                    ],
                    _ContextCard(
                      country: country,
                      sector: sector,
                      countries: {..._countries, country}.toList(),
                      sectors: {..._sectors, sector}.toList(),
                      launching: _launching,
                      onCountry: (v) => setState(() => _countryOverride = v),
                      onSector: (v) => setState(() => _sectorOverride = v),
                      onMarket: () => _launch('market',
                          country: country, sector: sector, idea: project?.summary),
                      onCompetitor: () => _launch('competitor',
                          country: country, sector: sector, idea: project?.summary),
                    ),
                    const SizedBox(height: 18),
                    if (analysesAsync.hasError && source.isEmpty)
                      _ErrorCard(
                        message: 'Impossible de charger les analyses. Vérifiez votre connexion.',
                        onRetry: () => ref.invalidate(analysesProvider),
                      )
                    else if (combined.isEmpty && analysesAsync.isLoading)
                      const _LoadingCard()
                    else if (combined.isEmpty)
                      EmptyGlass(
                        icon: Icons.travel_explore_rounded,
                        title: 'Aucune étude de marché',
                        subtitle:
                            'Lancez une étude pour obtenir taille de marché, segments, '
                            'concurrents et faits sourcés pour votre pays.',
                        actionLabel: "Lancer l'étude",
                        onAction: () => _launch('market',
                            country: country, sector: sector, idea: project?.summary),
                      )
                    else ...[
                      SectionTitle(
                        icon: Icons.insights_rounded,
                        title: 'Résultats',
                        actionLabel: 'Actualiser',
                        onAction: () => ref.read(analysesProvider.notifier).refresh(),
                      ),
                      const SizedBox(height: 10),
                      for (final a in combined) ...[
                        _AnalysisCard(
                          analysis: a,
                          content: _contentOf(a),
                          norm: _norm,
                          onCopy: () => _copy(_contentOf(a)),
                          onDelete: () => _confirmDelete(a),
                          onCancel: () => _cancel(a),
                          onRetry: () => _launch(a.type,
                              country: country, sector: sector, idea: project?.summary),
                          onSource: _openSource,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    const SizedBox(height: 6),
                    SectionTitle(icon: Icons.pie_chart_rounded, title: 'Taille de marché'),
                    const SizedBox(height: 10),
                    GlassCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Estimateur TAM · SAM · SOM',
                            style: SonaGlass.display(size: 14.5)),
                        const SizedBox(height: 6),
                        Text(
                          'Calcul déterministe à partir de vos hypothèses (audience, '
                          'part adressable, pénétration visée, panier annuel). '
                          'Formules et limites affichées — rien n’est présenté comme un fait vérifié.',
                          style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
                        ),
                        const SizedBox(height: 12),
                        GlassButton(
                          label: "Ouvrir l'estimateur",
                          icon: Icons.calculate_rounded,
                          onTap: () => _SizingSheet.show(context, country: country, sector: sector),
                        ),
                      ]),
                    ),
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(icon: Icons.verified_rounded, title: 'Faits & signaux marché'),
                      const SizedBox(height: 10),
                      for (final f in facts) ...[
                        _FactTile(fact: f, onSource: _openSource),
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
/// WIDGETS PRIVÉS — design system SonaGlass, blur limité aux surfaces clés.
/// ============================================================================

class _GlassBar extends StatelessWidget {
  const _GlassBar();
  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white.withValues(alpha: 0.92),
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: SonaGlass.line)),
          ),
        ),
      );
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({
    required this.country, required this.sector,
    required this.countries, required this.sectors,
    required this.launching,
    required this.onCountry, required this.onSector,
    required this.onMarket, required this.onCompetitor,
  });
  final String country, sector;
  final List<String> countries, sectors;
  final bool launching;
  final ValueChanged<String?> onCountry, onSector;
  final VoidCallback onMarket, onCompetitor;

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 34, height: 34,
              decoration: BoxDecoration(
                color: SonaGlass.deep.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.public_rounded, size: 18, color: SonaGlass.deep),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Contexte de l’étude', style: SonaGlass.display(size: 15.5)),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _Dropdown(label: 'Pays', value: country, items: countries, onChanged: onCountry)),
            const SizedBox(width: 10),
            Expanded(child: _Dropdown(label: 'Secteur', value: sector, items: sectors, onChanged: onSector)),
          ]),
          const SizedBox(height: 12),
          Opacity(
            opacity: launching ? 0.55 : 1,
            child: IgnorePointer(
              ignoring: launching,
              child: Column(children: [
                GlassButton(label: 'Étude de marché', icon: Icons.travel_explore_rounded, onTap: onMarket, expanded: true),
                const SizedBox(height: 8),
                GlassButton(label: 'Analyse concurrentielle', icon: Icons.groups_rounded, onTap: onCompetitor, primary: false, expanded: true),
              ]),
            ),
          ),
          if (launching) ...[
            const SizedBox(height: 10),
            Text('Lancement en cours…', style: SonaGlass.body(size: 11)),
          ],
        ]),
      );
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({required this.label, required this.value, required this.items, required this.onChanged});
  final String label, value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(SonaGlass.rSm),
            border: Border.all(color: SonaGlass.line),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: value,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: SonaGlass.soft),
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, w: FontWeight.w600),
              borderRadius: BorderRadius.circular(SonaGlass.rSm),
              items: [
                for (final v in items)
                  DropdownMenuItem(value: v, child: Text(v, maxLines: 1, overflow: TextOverflow.ellipsis)),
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
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(label, style: SonaGlass.label(size: 10, c: color, w: FontWeight.w800)),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({
    required this.analysis, required this.content, required this.norm,
    required this.onCopy, required this.onDelete, required this.onCancel,
    required this.onRetry, required this.onSource,
  });
  final ProjectAnalysis analysis;
  final String content;
  final double Function(num) norm;
  final VoidCallback onCopy, onDelete, onCancel, onRetry;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final title = a.title ?? (a.type == 'competitor' ? 'Analyse concurrentielle' : 'Étude de marché');
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!);
    final conf = norm(a.confidence);

    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              color: SonaGlass.deep.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(a.type == 'competitor' ? Icons.groups_rounded : Icons.insights_rounded,
                size: 16, color: SonaGlass.deep),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(title, style: SonaGlass.display(size: 14.5), maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          _StatusChip(status: a.status),
        ]),
        if (date != null || a.aiModelUsed != null) ...[
          const SizedBox(height: 6),
          Text(
            [
              if (date != null) date,
              if (a.aiModelUsed != null) a.aiModelUsed!,
              if (a.executionTimeMs != null) '${(a.executionTimeMs! / 1000).toStringAsFixed(1)} s',
            ].join(' · '),
            style: SonaGlass.body(size: 10.5),
          ),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          GlassProgress(value: a.progress <= 0 ? 0.04 : norm(a.progress)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Génération en cours…', style: SonaGlass.body(size: 12))),
            TextButton(onPressed: onCancel, child: Text('Annuler', style: SonaGlass.label(size: 11.5, c: SonaGlass.danger))),
          ]),
        ] else if (a.isFailed) ...[
          Text(content.isEmpty ? 'La génération a échoué. Vous pouvez réessayer.' : content,
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
          const SizedBox(height: 10),
          GlassButton(label: 'Réessayer', icon: Icons.replay_rounded, onTap: onRetry),
        ] else if (a.status == AnalysisStatus.cancelled) ...[
          Text('Analyse annulée.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 10),
          GlassButton(label: 'Relancer', icon: Icons.play_arrow_rounded, onTap: onRetry, primary: false),
        ] else ...[
          if (content.isNotEmpty)
            MarkdownBody(
              data: content,
              selectable: true,
              shrinkWrap: true,
              styleSheet: _mdSheet(context),
              onTapLink: (_, href, __) { if (href != null) onSource(href); },
            )
          else
            Text('Résultat vide — relancez l’analyse.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 12),
          // Confiance honnête (cahier §1.3 / §7.2) : déclarée, indicative.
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
              for (final s in a.sources.take(8))
                GlassChip(
                  icon: Icons.link_rounded,
                  label: Uri.tryParse(s)?.host.isNotEmpty == true ? Uri.parse(s).host : (s.length > 34 ? '${s.substring(0, 34)}…' : s),
                  onTap: () => onSource(s),
                ),
            ]),
          ],
          if (a.citations.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${a.citations.length} citation(s) vérifiable(s) associée(s).',
                style: SonaGlass.body(size: 10.5)),
          ],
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

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact, required this.onSource});
  final ProjectFact fact;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (fact.type) {
      'fact' => ('Fait', SonaGlass.success),
      'estimation' => ('Estimation', SonaGlass.warn),
      'hypothesis' => ('Hypothèse', SonaGlass.blue),
      _ => ('Signal', SonaGlass.soft),
    };
    final src = fact.sourceUrl ?? fact.sourceName;
    final verified = fact.dateVerified ?? fact.dateCollected;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SonaGlass.rMd),
        border: Border.all(color: SonaGlass.line),
        boxShadow: SonaGlass.shadow(0.04),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800)),
          ),
          const Spacer(),
          Text('${(fact.confidence * 100).round()} %', style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
        ]),
        const SizedBox(height: 8),
        Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: () => onSource(src),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: SonaGlass.label(size: 10.5, c: SonaGlass.blue),
                ),
              ),
              if (verified != null) ...[
                const SizedBox(width: 8),
                Text(DateFormat('dd/MM/yyyy').format(verified), style: SonaGlass.body(size: 9.5)),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}

class _SizingIntro extends StatelessWidget {
  const _SizingIntro();
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();
  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(children: [
          const GlassProgress(value: 0.1, height: 4),
          const SizedBox(height: 12),
          Text('Chargement des analyses…', style: SonaGlass.body(size: 12.5)),
        ]),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.wifi_off_rounded, size: 18, color: SonaGlass.danger),
            const SizedBox(width: 8),
            Expanded(child: Text(message, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink))),
          ]),
          const SizedBox(height: 12),
          GlassButton(label: 'Réessayer', icon: Icons.refresh_rounded, onTap: onRetry),
        ]),
      );
}

class _MethodologyCard extends StatelessWidget {
  const _MethodologyCard();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SonaGlass.mist.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Méthode & limites', style: SonaGlass.label(size: 11, c: SonaGlass.deep)),
          const SizedBox(height: 6),
          Text(
            '• Les estimations ne sont pas des faits vérifiés.\n'
            '• Sources et dates affichées lorsqu’elles sont disponibles.\n'
            '• La confiance est déclarée par le moteur d’analyse, à titre indicatif.\n'
            '• Relancez l’étude après mise à jour des données du projet.',
            style: SonaGlass.body(size: 11.5, c: SonaGlass.ink),
          ),
        ]),
      );
}

MarkdownStyleSheet _mdSheet(BuildContext context) => MarkdownStyleSheet(
      p: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.5),
      h1: SonaGlass.display(size: 17),
      h2: SonaGlass.display(size: 15.5),
      h3: SonaGlass.display(size: 14),
      strong: SonaGlass.body(size: 13, c: SonaGlass.ink, w: FontWeight.w800),
      em: SonaGlass.body(size: 13, c: SonaGlass.ink).copyWith(fontStyle: FontStyle.italic),
      a: SonaGlass.body(size: 13, c: SonaGlass.blue, w: FontWeight.w700),
      listBullet: SonaGlass.body(size: 13, c: SonaGlass.deep),
      blockquoteDecoration: BoxDecoration(
        color: SonaGlass.mist,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: SonaGlass.blue, width: 3)),
      ),
      blockquotePadding: const EdgeInsets.all(10),
      code: SonaGlass.body(size: 12, c: SonaGlass.deep).copyWith(fontFamily: 'monospace', backgroundColor: SonaGlass.mist),
      tableHead: SonaGlass.label(size: 11.5, c: SonaGlass.deep),
      tableBody: SonaGlass.body(size: 12, c: SonaGlass.ink),
      tableBorder: TableBorder.all(color: SonaGlass.line),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );

/// ============================================================================
/// ESTIMATEUR TAM / SAM / SOM — bottom sheet, hypothèses utilisateur uniquement.
/// ============================================================================
class _SizingSheet extends StatefulWidget {
  const _SizingSheet({required this.country, required this.sector});
  final String country, sector;

  static Future<void> show(BuildContext context, {required String country, required String sector}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl)),
      ),
      builder: (_) => _SizingSheet(country: country, sector: sector),
    );
  }

  @override
  State<_SizingSheet> createState() => _SizingSheetState();
}

class _SizingSheetState extends State<_SizingSheet> {
  final _formKey = GlobalKey<FormState>();
  final _audience = TextEditingController();
  final _addressable = TextEditingController(text: '40');
  final _penetration = TextEditingController(text: '5');
  final _value = TextEditingController();
  ({double tam, double sam, double som})? _result;

  @override
  void dispose() {
    _audience.dispose(); _addressable.dispose(); _penetration.dispose(); _value.dispose();
    super.dispose();
  }

  double? _num(String s) => double.tryParse(s.trim().replaceAll(' ', '').replaceAll(',', '.'));

  String? _positive(String? v, {double max = double.infinity}) {
    final n = _num(v ?? '');
    if (n == null || n <= 0) return 'Valeur > 0 requise';
    if (n > max) return 'Maximum ${max.toStringAsFixed(0)}';
    return null;
  }

  void _compute() {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _result = MarketSizingEngine.compute(
        audience: _num(_audience.text)!,
        addressablePct: _num(_addressable.text)!,
        penetrationPct: _num(_penetration.text)!,
        annualValue: _num(_value.text)!,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = NumberFormat.compactCurrency(symbol: r'$', decimalDigits: 1);
    final r = _result;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
            child: r == null ? Form(
              key: _formKey,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2)))),
                const SizedBox(height: 14),
                Text('Estimateur TAM · SAM · SOM', style: SonaGlass.display(size: 17)),
                const SizedBox(height: 4),
                Text('${widget.country} · ${widget.sector} — vos hypothèses, calcul reproductible.', style: SonaGlass.body(size: 11.5)),
                const SizedBox(height: 16),
                _field(_audience, 'Audience totale (personnes)', 'Ex. 2000000', (v) => _positive(v)),
                _field(_addressable, 'Part réellement adressable (%)', 'Ex. 40', (v) => _positive(v, max: 100)),
                _field(_penetration, 'Pénétration visée à 3 ans (%)', 'Ex. 5', (v) => _positive(v, max: 100)),
                _field(_value, 'Panier annuel moyen par client (USD)', 'Ex. 24', (v) => _positive(v)),
                const SizedBox(height: 8),
                GlassButton(label: 'Calculer', icon: Icons.calculate_rounded, onTap: _compute, expanded: true),
              ]),
            ) : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Résultat — estimation indicative', style: SonaGlass.display(size: 17)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: KpiTile(value: f.format(r.tam, tint: SonaGlass.blue), label: 'TAM', icon: Icons.public_rounded)),
                const SizedBox(width: 8),
                Expanded(child: KpiTile(value: f.format(r.sam, tint: SonaGlass.blue), label: 'SAM', icon: Icons.filter_alt_rounded, tint: SonaGlass.blue)),
                const SizedBox(width: 8),
                Expanded(child: KpiTile(value: f.format(r.som, tint: SonaGlass.blue), label: 'SOM (3 ans)', icon: Icons.flag_rounded, tint: SonaGlass.success)),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: SonaGlass.mist, borderRadius: BorderRadius.circular(SonaGlass.rSm)),
                child: Text(
                  'Formules : TAM = audience × panier annuel · SAM = TAM × part adressable · SOM = SAM × pénétration visée.\n'
                  'Hypothèses : audience ${_audience.text}, adressable ${_addressable.text} %, pénétration ${_penetration.text} %, panier ${_value.text} USD/an.',
                  style: SonaGlass.body(size: 11.5, c: SonaGlass.ink),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SonaGlass.warn.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(SonaGlass.rSm),
                  border: Border.all(color: SonaGlass.warn.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '⚠ Estimation fondée sur vos hypothèses déclarées. À confronter aux sources '
                  'de l’étude de marché (INS, Banque Mondiale, terrain). Ce n’est pas une donnée vérifiée.',
                  style: SonaGlass.body(size: 11.5, c: SonaGlass.ink),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: GlassButton(
                    label: 'Copier la synthèse',
                    icon: Icons.copy_rounded,
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(
                        text: MarketSizingEngine.summary(
                          audience: _num(_audience.text)!,
                          addressablePct: _num(_addressable.text)!,
                          penetrationPct: _num(_penetration.text)!,
                          annualValue: _num(_value.text)!,
                          country: widget.country,
                          sector: widget.sector,
                        ),
                      ));
                      HapticFeedback.selectionClick();
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                GlassButton(label: 'Modifier', icon: Icons.edit_rounded, primary: false, onTap: () => setState(() => _result = null)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint, FormFieldValidator<String> v) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: SonaGlass.body(size: 13.5, c: SonaGlass.ink, w: FontWeight.w600),
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            labelStyle: SonaGlass.body(size: 12),
            filled: true,
            fillColor: SonaGlass.mist.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: const BorderSide(color: SonaGlass.blue, width: 1.4)),
          ),
          validator: v,
        ),
      );
}
