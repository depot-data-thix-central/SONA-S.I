// lib/presentation/thix_ia/pages/research_page.dart
//
// SONA S.I — Research & Sources (Lot 4 refonte White Frosted Glass).
// Cahier des charges : §4.3 / §7.2 (sources, dates, confiance, fraîcheur),
// §1.3 (honnêteté : fait ≠ estimation ≠ hypothèse), §8 (design).
//
// Logique métier préservée : projectFactsProvider / verifiedFactsProvider,
// lanceur startMarketAnalysis (pays sélectionnable au lieu de 'RDC' en dur).
// Ajouts : saisie manuelle de fait/source via addFact (persisté), filtres,
// recherche interne, ouverture des sources, états complets. Widgets cassés
// (fact_card / source_card) remplacés par des tuiles autonomes.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/sona_glass.dart';
import '../models/project_memory.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';

class ResearchPage extends ConsumerStatefulWidget {
  const ResearchPage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<ResearchPage> createState() => _ResearchPageState();
}

class _ResearchPageState extends ConsumerState<ResearchPage> {
  static const _countries = <String>[
    'RDC', 'Rwanda', 'Kenya', 'Tanzanie', 'Burundi', 'Ouganda', 'Congo',
    'Sénégal', "Côte d'Ivoire", 'Cameroun', 'Nigeria', 'Ghana', 'Afrique du Sud',
  ];

  final _query = TextEditingController();
  final _factSearch = TextEditingController();
  String _country = 'RDC';
  String _filter = 'all';
  bool _launching = false;

  @override
  void dispose() {
    _query.dispose();
    _factSearch.dispose();
    super.dispose();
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

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.isEmpty || _launching) return;
    final notifier = ref.read(analysesProvider.notifier);
    if (notifier.hasExistingAnalysis('market')) {
      _toast('Une étude de marché existe déjà — consultez Market Intelligence pour la relancer.');
      return;
    }
    setState(() => _launching = true);
    try {
      await notifier.startMarketAnalysis(country: _country, sector: q);
      _query.clear();
      _toast('Recherche « $q » lancée ($_country).');
    } catch (e) {
      _toast('Échec de la recherche : $e', error: true);
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  Future<void> _openSource(String s) async {
    final uri = Uri.tryParse(s);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
      try { await launchUrl(uri, mode: LaunchMode.externalApplication); return; } catch (_) {}
    }
    await Clipboard.setData(ClipboardData(text: s));
    _toast('Référence copiée.');
  }

  Future<void> _openAddFact() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(SonaGlass.rXl))),
      builder: (_) => const _AddFactSheet(),
    );
    if (added == true) _toast('Source ajoutée à la mémoire projet.');
  }

  bool _matchFilter(ProjectFact f) {
    switch (_filter) {
      case 'verified': return f.type == 'fact' && f.confidence >= 0.85;
      case 'fact': return f.type == 'fact';
      case 'estimation': return f.type == 'estimation';
      case 'hypothesis': return f.type == 'hypothesis';
      default: return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final memoryAsync = ref.watch(projectMemoryProvider);
    final facts = ref.watch(projectFactsProvider);
    final verified = ref.watch(verifiedFactsProvider);
    final project = ref.watch(activeProjectProvider).value;

    final q = _factSearch.text.trim().toLowerCase();
    final filtered = facts.where(_matchFilter)
        .where((f) => q.isEmpty || f.content.toLowerCase().contains(q))
        .toList();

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
          Text('Research & Sources', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser',
              onTap: () => ref.read(projectMemoryProvider.notifier).refresh()),
          const SizedBox(width: 12),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: project == null ? null : _openAddFact,
        backgroundColor: SonaGlass.deep,
        icon: const Icon(Icons.add_link_rounded, color: Colors.white),
        label: Text('Ajouter une source', style: SonaGlass.label(size: 12.5, c: Colors.white)),
      ),
      body: SonaScene(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                child: Column(children: [
                  GlassCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Recherche approfondie', style: SonaGlass.display(size: 14.5)),
                      const SizedBox(height: 4),
                      Text('Lance une étude sourcée (marché, concurrents, lois) et alimente la mémoire projet.',
                          style: SonaGlass.body(size: 11.5)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: SonaGlass.mist.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(SonaGlass.rSm),
                              border: Border.all(color: SonaGlass.line)),
                            child: TextField(
                              controller: _query,
                              onSubmitted: (_) => _search(),
                              style: SonaGlass.body(size: 13, c: SonaGlass.ink),
                              decoration: InputDecoration(
                                hintText: 'Marché, loi, concurrent…',
                                hintStyle: SonaGlass.body(size: 12.5),
                                border: InputBorder.none, isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CountryDropdown(value: _country, items: _countries,
                            onChanged: (v) => setState(() => _country = v ?? 'RDC')),
                        const SizedBox(width: 8),
                        Semantics(
                          button: true, label: 'Lancer la recherche',
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(SonaGlass.rSm),
                              onTap: _launching ? null : _search,
                              child: Container(
                                width: 44, height: 44,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [SonaGlass.deep, SonaGlass.blue]),
                                  borderRadius: BorderRadius.circular(SonaGlass.rSm)),
                                child: _launching
                                    ? const Padding(padding: EdgeInsets.all(12),
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                    : const Icon(Icons.arrow_upward_rounded, size: 20, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Icon(Icons.verified_rounded, size: 15, color: SonaGlass.success),
                    const SizedBox(width: 6),
                    Text('${verified.length} faits vérifiés sur ${facts.length}',
                        style: SonaGlass.label(size: 11, c: SonaGlass.ink)),
                    const Spacer(),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(SonaGlass.rSm),
                          border: Border.all(color: SonaGlass.line)),
                        child: TextField(
                          controller: _factSearch,
                          onChanged: (_) => setState(() {}),
                          style: SonaGlass.body(size: 12, c: SonaGlass.ink),
                          decoration: InputDecoration(
                            icon: const Icon(Icons.filter_list_rounded, size: 15, color: SonaGlass.soft),
                            hintText: 'Filtrer les faits…', hintStyle: SonaGlass.body(size: 11.5),
                            border: InputBorder.none, isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 9)),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final (key, label) in const [
                        ('all', 'Tous'), ('verified', 'Vérifiés'), ('fact', 'Faits'),
                        ('estimation', 'Estimations'), ('hypothesis', 'Hypothèses'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _FilterChip(label: label, selected: _filter == key,
                              onTap: () => setState(() => _filter = key)),
                        ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: project == null
                ? const Center(child: Padding(padding: EdgeInsets.all(24),
                    child: EmptyGlass(icon: Icons.folder_open_rounded, title: 'Aucun projet actif',
                        subtitle: 'Sélectionnez un projet pour collecter ses sources.')))
                : memoryAsync.isLoading && facts.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: SonaGlass.deep))
                    : memoryAsync.hasError && facts.isEmpty
                        ? Center(child: Padding(padding: const EdgeInsets.all(24),
                            child: EmptyGlass(icon: Icons.wifi_off_rounded, title: 'Chargement impossible',
                                subtitle: 'Vérifiez votre connexion puis réessayez.',
                                actionLabel: 'Réessayer',
                                onAction: () => ref.read(projectMemoryProvider.notifier).refresh())))
                        : filtered.isEmpty
                            ? Center(child: Padding(padding: const EdgeInsets.all(24),
                                child: EmptyGlass(
                                  icon: Icons.travel_explore_rounded,
                                  title: facts.isEmpty ? 'Aucune source collectée' : 'Aucun résultat',
                                  subtitle: facts.isEmpty
                                      ? 'Lancez une recherche ou ajoutez une source officielle à la mémoire projet.'
                                      : 'Aucun fait ne correspond à ce filtre.',
                                  actionLabel: facts.isEmpty ? 'Ajouter une source' : null,
                                  onAction: facts.isEmpty ? _openAddFact : null,
                                )))
                            : RefreshIndicator(
                                color: SonaGlass.deep,
                                onRefresh: () => ref.read(projectMemoryProvider.notifier).refresh(),
                                child: ListView.builder(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                                  itemCount: filtered.length,
                                  itemBuilder: (_, i) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _FactTile(fact: filtered[i], onSource: _openSource),
                                  ),
                                ),
                              ),
          ),
        ]),
      ),
    );
  }
}

/// ============================================================================
/// WIDGETS PRIVÉS
/// ============================================================================

class _CountryDropdown extends StatelessWidget {
  const _CountryDropdown({required this.value, required this.items, required this.onChanged});
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(SonaGlass.rSm),
          border: Border.all(color: SonaGlass.line)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value, isDense: true,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: SonaGlass.soft),
            style: SonaGlass.label(size: 11.5, c: SonaGlass.ink),
            borderRadius: BorderRadius.circular(SonaGlass.rSm),
            items: [for (final v in items) DropdownMenuItem(value: v, child: Text(v))],
            onChanged: onChanged,
          ),
        ),
      );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? SonaGlass.deep : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: selected ? SonaGlass.deep : SonaGlass.line)),
            child: Text(label, style: SonaGlass.label(size: 11,
                c: selected ? Colors.white : SonaGlass.deep, w: FontWeight.w800)),
          ),
        ),
      );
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
      'recommendation' => ('Recommandation', SonaGlass.gold),
      _ => ('Note', SonaGlass.soft),
    };
    final verified = fact.type == 'fact' && fact.confidence >= 0.85;
    final src = fact.sourceUrl ?? fact.sourceName;
    final date = fact.dateVerified ?? fact.dateCollected;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: SonaGlass.label(size: 9.5, c: color, w: FontWeight.w800)),
          ),
          if (verified) ...[
            const SizedBox(width: 6),
            const Icon(Icons.verified_rounded, size: 14, color: SonaGlass.success),
          ],
          const Spacer(),
          Text('${(fact.confidence * 100).round()} %', style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
        ]),
        const SizedBox(height: 8),
        Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.45)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(onTap: () => onSource(src),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue),
              const SizedBox(width: 5),
              Flexible(child: Text(fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10.5, c: SonaGlass.blue))),
              if (date != null) ...[
                const SizedBox(width: 8),
                Text(DateFormat('dd/MM/yyyy').format(date), style: SonaGlass.body(size: 9.5)),
              ],
            ])),
        ],
      ]),
    );
  }
}

class _AddFactSheet extends ConsumerStatefulWidget {
  const _AddFactSheet();
  @override
  ConsumerState<_AddFactSheet> createState() => _AddFactSheetState();
}

class _AddFactSheetState extends ConsumerState<_AddFactSheet> {
  final _content = TextEditingController();
  final _sourceName = TextEditingController();
  final _sourceUrl = TextEditingController();
  String _type = 'fact';
  double _confidence = 0.8;
  bool _saving = false;

  @override
  void dispose() {
    _content.dispose(); _sourceName.dispose(); _sourceUrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final content = _content.text.trim();
    if (content.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(projectMemoryProvider.notifier).addFact(
        type: _type,
        content: content,
        sourceName: _sourceName.text.trim().isEmpty ? null : _sourceName.text.trim(),
        sourceUrl: _sourceUrl.text.trim().isEmpty ? null : _sourceUrl.text.trim(),
        confidence: _confidence,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Enregistrement impossible : $e'), backgroundColor: SonaGlass.danger));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: SonaGlass.line, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 14),
            Text('Ajouter une source / un fait', style: SonaGlass.display(size: 17)),
            const SizedBox(height: 4),
            Text('Distinguez fait vérifié, estimation et hypothèse. N’inventez jamais une source.',
                style: SonaGlass.body(size: 11.5)),
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (key, label) in const [
                ('fact', 'Fait'), ('estimation', 'Estimation'),
                ('hypothesis', 'Hypothèse'), ('recommendation', 'Recommandation'),
              ])
                ChoiceChip(
                  label: Text(label, style: SonaGlass.label(size: 11,
                      c: _type == key ? Colors.white : SonaGlass.deep)),
                  selected: _type == key,
                  selectedColor: SonaGlass.deep,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: SonaGlass.line),
                  onSelected: (_) => setState(() => _type = key),
                ),
            ]),
            const SizedBox(height: 12),
            _field(_content, 'Contenu du fait / de la source', maxLines: 3),
            _field(_sourceName, 'Nom de la source (ex. INS RDC, Banque Mondiale)'),
            _field(_sourceUrl, 'URL de la source (https://…)'),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text('Confiance : ${(_confidence * 100).round()} %',
                  style: SonaGlass.label(size: 11.5, c: SonaGlass.ink))),
            ]),
            Slider(value: _confidence, min: 0.1, max: 1, divisions: 18,
                activeColor: SonaGlass.deep, onChanged: (v) => setState(() => _confidence = v)),
            const SizedBox(height: 8),
            GlassButton(label: _saving ? 'Enregistrement…' : 'Enregistrer dans la mémoire',
                icon: Icons.save_rounded, onTap: _saving ? null : _save, expanded: true),
          ]),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c, maxLines: maxLines,
          style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.4),
          decoration: InputDecoration(
            labelText: label, labelStyle: SonaGlass.body(size: 11.5),
            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: const BorderSide(color: SonaGlass.blue, width: 1.4)),
          ),
        ),
      );
}
