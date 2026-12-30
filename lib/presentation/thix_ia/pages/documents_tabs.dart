// Les 4 espaces du Document Intelligence Center (charte violette).
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/sona_violet.dart';
import '../models/doc_intel.dart';
import '../models/document.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../services/document_generation_service.dart';
import '../services/document_intelligence_service.dart';

String _fmtD(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy').format(d);
String _size(int b) => b >= 1024 * 1024
    ? '${(b / (1024 * 1024)).toStringAsFixed(1)} Mo' : '${(b / 1024).toStringAsFixed(1)} Ko';
Color _sev(String s) => switch (s) {
  'high' || 'critical' => SonaViolet.danger, 'medium' => SonaViolet.warn, _ => SonaViolet.primary };
(String, Color) _kind(String k) => switch (k) {
  'fact' => ('Fait', SonaViolet.success),
  'estimation' => ('Estimation', SonaViolet.warn),
  'hypothesis' => ('Hypothèse', SonaViolet.primary),
  _ => ('Note', SonaViolet.soft) };

MarkdownStyleSheet _md() => MarkdownStyleSheet(
  p: SonaViolet.body(size: 12.5, c: SonaViolet.ink, h: 1.5),
  h2: SonaViolet.display(size: 14), h3: SonaViolet.display(size: 13),
  strong: SonaViolet.body(size: 12.5, c: SonaViolet.ink, w: FontWeight.w800),
  a: SonaViolet.body(size: 12.5, c: SonaViolet.primary, w: FontWeight.w700),
  listBullet: SonaViolet.body(size: 12.5, c: SonaViolet.primary));

IconData _docIcon(ProjectDocument d) {
  if (d.isPdf) return Icons.picture_as_pdf_rounded;
  if (d.isSpreadsheet) return Icons.table_chart_rounded;
  if (['png', 'jpg', 'jpeg'].contains(d.fileType.toLowerCase())) return Icons.image_rounded;
  return Icons.description_rounded;
}

// ═══════════ 1. BIBLIOTHÈQUE ═══════════
class DocLibraryTab extends StatefulWidget {
  const DocLibraryTab({super.key, required this.docs, required this.loading, required this.hasError,
    required this.uploading, required this.onUpload, required this.onOpen, required this.onAnalyze,
    required this.onAsk, required this.busy, required this.onRefresh});
  final List<ProjectDocument> docs;
  final bool loading, hasError, uploading, busy;
  final VoidCallback onUpload, onRefresh;
  final void Function(ProjectDocument) onOpen, onAnalyze, onAsk;
  @override
  State<DocLibraryTab> createState() => _DocLibraryTabState();
}

class _DocLibraryTabState extends State<DocLibraryTab> {
  String _query = '', _filter = 'all';
  bool _desc = true;

  bool _match(ProjectDocument d) {
    final ok = switch (_filter) {
      'pdf' => d.isPdf,
      'docx' => d.fileType.toLowerCase() == 'docx',
      'xlsx' => d.isSpreadsheet,
      'image' => ['png', 'jpg', 'jpeg'].contains(d.fileType.toLowerCase()),
      'indexed' => d.isIndexed,
      _ => true,
    };
    return ok && (_query.isEmpty || d.fileName.toLowerCase().contains(_query.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    final docs = widget.docs.where(_match).toList()
      ..sort((a, b) {
        final da = a.createdAt ?? DateTime(2000), db = b.createdAt ?? DateTime(2000);
        return _desc ? db.compareTo(da) : da.compareTo(db);
      });
    final indexed = widget.docs.where((d) => d.isIndexed).length;
    final pending = widget.docs.where((d) =>
        d.status == DocumentStatus.uploading || d.status == DocumentStatus.processing).length;
    final failed = widget.docs.where((d) => d.status == DocumentStatus.failed).length;

    return vPage([
      Row(children: [
        Expanded(child: VStat(value: '${widget.docs.length}', label: 'Documents', color: SonaViolet.primary)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '$indexed', label: 'Indexés', color: SonaViolet.success)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '$pending', label: 'En cours', color: SonaViolet.warn)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '$failed', label: 'Échecs', color: SonaViolet.danger)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: VField(controller: TextEditingController(text: _query), label: 'Rechercher un document…',
            onSubmitted: (v) => setState(() => _query = v))),
        const SizedBox(width: 8),
        VChip(icon: _desc ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
            label: 'Tri', onTap: () => setState(() => _desc = !_desc)),
        const SizedBox(width: 6),
        VChip(icon: Icons.upload_file_rounded, label: widget.uploading ? 'Envoi…' : 'Importer',
            onDark: true, onTap: widget.uploading ? null : widget.onUpload),
      ]),
      const SizedBox(height: 8),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final (k, l) in const [('all', 'Tous'), ('pdf', 'PDF'), ('docx', 'DOCX'),
          ('xlsx', 'Tableurs'), ('image', 'Images'), ('indexed', 'Prêts IA')])
          Padding(padding: const EdgeInsets.only(right: 6),
            child: VChip(icon: Icons.filter_alt_rounded, label: l, onDark: _filter == k,
                onTap: () => setState(() => _filter = k))),
      ])),
      const SizedBox(height: 10),
      if (widget.loading && widget.docs.isEmpty)
        const Center(child: Padding(padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(color: SonaViolet.primary)))
      else if (widget.hasError && widget.docs.isEmpty)
        VEmpty(icon: Icons.wifi_off_rounded, title: 'Chargement impossible',
          subtitle: 'Vérifiez votre connexion puis réessayez.',
          actionLabel: 'Réessayer', onAction: widget.onRefresh)
      else if (docs.isEmpty)
        VEmpty(icon: Icons.folder_open_rounded,
          title: widget.docs.isEmpty ? 'Aucun document' : 'Aucun résultat',
          subtitle: widget.docs.isEmpty
              ? 'Importez un PDF, DOCX, XLSX ou une image, ou générez un document à partir des données validées.'
              : 'Aucun document ne correspond à votre recherche.',
          actionLabel: widget.docs.isEmpty ? 'Importer un document' : null,
          onAction: widget.docs.isEmpty ? widget.onUpload : null)
      else
        for (final d in docs)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: Consumer(builder: (context, ref, _) {
              final intel = DocIntel.tryFrom(ref.watch(docIntelProvider).rowFor(d.id)?.resultJson);
              final pending = d.status == DocumentStatus.uploading || d.status == DocumentStatus.processing;
              final (stLabel, stColor) = switch (d.status) {
                DocumentStatus.indexed => ('Indexé', SonaViolet.success),
                DocumentStatus.processing => ('Indexation…', SonaViolet.primary),
                DocumentStatus.uploading => ('Envoi…', SonaViolet.primary),
                DocumentStatus.failed => ('Échec', SonaViolet.danger),
              };
              return VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 38, height: 38,
                    decoration: BoxDecoration(color: SonaViolet.lavender, borderRadius: BorderRadius.circular(10)),
                    child: Icon(_docIcon(d), size: 19, color: SonaViolet.primary)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: SonaViolet.display(size: 12.5)),
                    Text('${_size(d.fileSize)} · ${d.chunksCount} chunks · ${_fmtD(d.createdAt)}',
                        style: SonaViolet.body(size: 10)),
                  ])),
                  if (pending)
                    const SizedBox(width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: SonaViolet.primary))
                  else
                    VBadge(stLabel, stColor),
                ]),
                if (d.summary != null && d.summary!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(d.summary!, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                ],
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  VChip(icon: Icons.open_in_new_rounded, label: 'Ouvrir', onTap: () => widget.onOpen(d)),
                  if (d.isIndexed)
                    VChip(icon: Icons.auto_awesome_rounded,
                        label: intel == null ? 'Analyser' : 'Réanalyser',
                        onDark: true, onTap: widget.busy ? null : () => widget.onAnalyze(d)),
                  if (d.isIndexed)
                    VChip(icon: Icons.question_answer_rounded, label: 'Question', onTap: () => widget.onAsk(d)),
                  if (intel != null)
                    VBadge('${intel.facts.length} faits · ${intel.typeLabel}', SonaViolet.primary),
                ]),
              ]));
            })),
    ]);
  }
}

// ═══════════ 2. INTELLIGENCE ═══════════
class DocIntelTab extends ConsumerWidget {
  const DocIntelTab({super.key, required this.ctrl, required this.docs, required this.onAsk, required this.onOpen});
  final DocumentIntelController ctrl;
  final List<ProjectDocument> docs;
  final void Function({ProjectDocument? doc, String? question}) onAsk;
  final void Function(ProjectDocument) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(docIntelProvider);
    final indexed = docs.where((d) => d.isIndexed).toList();
    final analyzed = indexed.where((d) => st.rowFor(d.id) != null).length;
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Document Intelligence', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Comprendre vos business plans, contrats, rapports et factures : résumé, parties, '
            'montants, dates, faits vérifiables, obligations et risques — uniquement depuis le contenu réel.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 8),
        VBadge('$analyzed/${indexed.length} document(s) analysé(s)', SonaViolet.primary),
      ])),
      const SizedBox(height: 12),
      if (indexed.isEmpty)
        VEmpty(icon: Icons.auto_awesome_rounded, title: 'Aucun document indexé',
          subtitle: 'Importez un document (Bibliothèque) et attendez la fin d’indexation.',
          actionLabel: 'Bibliothèque', onAction: () => DefaultTabController.of(context).animateTo(0))
      else
        for (final d in indexed)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: Builder(builder: (_) {
              final row = st.rowFor(d.id);
              final intel = DocIntel.tryFrom(row?.resultJson);
              return VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(_docIcon(d), size: 16, color: SonaViolet.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(d.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: SonaViolet.display(size: 12.5))),
                  if (intel != null) VBadge(intel.typeLabel, SonaViolet.primary),
                ]),
                if (intel != null) ...[
                  const SizedBox(height: 6),
                  Text(intel.summary, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 5, runSpacing: 5, children: [
                    VBadge('${intel.facts.length} faits', SonaViolet.success),
                    VBadge('${intel.obligations.length} obligations', SonaViolet.warn),
                    VBadge('${intel.risks.length} risques', SonaViolet.danger),
                    if (intel.missing.isNotEmpty) VBadge('${intel.missing.length} lacunes', SonaViolet.soft),
                  ]),
                ],
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (intel != null)
                    VChip(icon: Icons.visibility_rounded, label: 'Détails', onDark: true,
                        onTap: () => _detail(context, row!.resultJson!, d)),
                  VChip(icon: Icons.auto_awesome_rounded,
                      label: intel == null ? 'Analyser' : 'Réanalyser',
                      onTap: ctrl.isBusy ? null : () => ctrl.extract(d)),
                  VChip(icon: Icons.open_in_new_rounded, label: 'Ouvrir', onTap: () => onOpen(d)),
                ]),
              ]));
            })),
    ]);
  }

  void _detail(BuildContext context, Map<String, dynamic> result, ProjectDocument d) {
    final intel = DocIntel.tryFrom(result)!;
    final row = result; // capturé pour les actions
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SizedBox(
        height: MediaQuery.sizeOf(c).height * 0.9,
        child: Consumer(builder: (c, ref, _) {
          // Relit la ligne vivante (validation → badges à jour).
          final liveRow = ref.watch(docIntelProvider).rowFor(d.id);
          final live = DocIntel.tryFrom(liveRow?.resultJson) ?? intel;
          final analysis = liveRow;
          return Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(children: [
                Expanded(child: Text(live.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: SonaViolet.display(size: 15))),
                IconButton(icon: const Icon(Icons.close_rounded, color: SonaViolet.soft),
                    onPressed: () => Navigator.pop(c)),
              ])),
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
              VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                VBadge(live.typeLabel, SonaViolet.primary),
                const SizedBox(height: 6),
                Text(live.summary, style: SonaViolet.body(size: 12, c: SonaViolet.ink, h: 1.5)),
                if (live.model.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4),
                    child: Text('${live.provider} · ${live.model}', style: SonaViolet.body(size: 9.5))),
              ])),
              if (live.parties.isNotEmpty || live.amounts.isNotEmpty || live.dates.isNotEmpty) ...[
                const SizedBox(height: 10),
                VCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Parties · Montants · Dates', style: SonaViolet.display(size: 12.5)),
                  const SizedBox(height: 6),
                  for (final p in live.parties)
                    Text('👤 ${p['name']}${(p['role']?.toString() ?? '').isNotEmpty ? ' — ${p['role']}' : ''}',
                        style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                  for (final a in live.amounts)
                    Text('💰 ${a['label']} : ${a['value']} ${a['currency'] ?? ''} [${(a['evidence'] as List? ?? []).join(', ')}]',
                        style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                  for (final dt in live.dates)
                    Text('📅 ${dt['label']} : ${dt['date_text']}',
                        style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                ])),
              ],
              const SizedBox(height: 12),
              VSection(icon: Icons.fact_check_rounded, title: 'Faits (${live.facts.length})'),
              const SizedBox(height: 6),
              for (final f in live.facts)
                Container(margin: const EdgeInsets.only(bottom: 6),
                  child: VCard(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      VBadge(_kind(f.kind).$1, _kind(f.kind).$2),
                      const SizedBox(width: 6),
                      if (f.validated) VBadge('En mémoire ✓', SonaViolet.gold),
                      const Spacer(),
                      Text('${(f.confidence * 100).round()} %', style: SonaViolet.label(size: 10)),
                    ]),
                    const SizedBox(height: 5),
                    Text(f.text, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink, h: 1.4)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 5, runSpacing: 5, children: [
                      for (final e in f.evidence)
                        VChip(icon: Icons.numbers_rounded, label: e,
                            onTap: () => _excerpt(c, live.excerptOf(e))),
                      VChip(icon: Icons.psychology_rounded,
                          label: f.validated ? 'Validé' : 'Valider en mémoire',
                          onDark: !f.validated,
                          onTap: f.validated || analysis == null || ctrl.isBusy
                              ? null : () => ctrl.validateFact(analysis, live, f)),
                    ]),
                  ]))),
              if (live.obligations.isNotEmpty) ...[
                const SizedBox(height: 10),
                VSection(icon: Icons.assignment_rounded, title: 'Obligations (${live.obligations.length})',
                  actionLabel: '→ Tâches',
                  onAction: analysis == null || ctrl.isBusy ? null : () => _push(c, analysis, live)),
                const SizedBox(height: 6),
                for (final o in live.obligations)
                  Container(margin: const EdgeInsets.only(bottom: 6),
                    child: VCard(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        VBadge(o.severity, _sev(o.severity)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(o.title, style: SonaViolet.display(size: 12))),
                      ]),
                      if (o.party.isNotEmpty || o.dueText.isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 3),
                          child: Text([
                            if (o.party.isNotEmpty) 'Partie : ${o.party}',
                            if (o.dueText.isNotEmpty) 'Échéance : ${o.dueText}',
                          ].join(' · '), style: SonaViolet.body(size: 10, c: SonaViolet.warn))),
                    ]))),
              ],
              if (live.risks.isNotEmpty) ...[
                const SizedBox(height: 10),
                VSection(icon: Icons.warning_amber_rounded, title: 'Risques (${live.risks.length})'),
                const SizedBox(height: 6),
                for (final r in live.risks)
                  Container(margin: const EdgeInsets.only(bottom: 6),
                    child: VCard(padding: const EdgeInsets.all(10), tint: r['severity'] == 'high' ? SonaViolet.danger : null,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r['title']?.toString() ?? '', style: SonaViolet.display(size: 12)),
                        Text(r['detail']?.toString() ?? '', style: SonaViolet.body(size: 11, c: SonaViolet.ink)),
                      ]))),
              ],
              if (live.missing.isNotEmpty) ...[
                const SizedBox(height: 10),
                VSection(icon: Icons.help_outline_rounded, title: 'Informations manquantes'),
                const SizedBox(height: 6),
                VCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final m in live.missing)
                    Padding(padding: const EdgeInsets.only(bottom: 3),
                      child: Text('• $m', style: SonaViolet.body(size: 11, c: SonaViolet.ink)))])),
              ],
              if (live.questions.isNotEmpty) ...[
                const SizedBox(height: 10),
                VSection(icon: Icons.question_answer_rounded, title: 'Questions suggérées'),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final q in live.questions)
                    VChip(icon: Icons.north_east_rounded, label: q, onTap: () {
                      Navigator.pop(c);
                      onAsk(doc: d, question: q);
                    }),
                ]),
              ],
            ])),
          ]);
        }),
      ),
    );
  }

  void _excerpt(BuildContext c, String? text) {
    if (text == null) return;
    showModalBottomSheet<void>(context: c, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (b) => SafeArea(child: Padding(padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Extrait du document', style: SonaViolet.display(size: 14)),
          const SizedBox(height: 8),
          Text(text, style: SonaViolet.body(size: 12, c: SonaViolet.ink, h: 1.5)),
        ]))));
  }

  Future<void> _push(BuildContext c, dynamic analysis, DocIntel intel) async {
    String dest = 'execution';
    final ok = await showDialog<bool>(context: c, builder: (d) => StatefulBuilder(
      builder: (d, setS) => AlertDialog(
        backgroundColor: Colors.white, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaViolet.rMd)),
        title: Text('Créer ${intel.obligations.length} tâche(s)', style: SonaViolet.display(size: 15)),
        content: Wrap(spacing: 6, runSpacing: 6, children: [
          VChip(icon: Icons.rocket_launch_rounded, label: dest == 'execution' ? '✓ Exécution' : 'Exécution',
              onTap: () => setS(() => dest = 'execution')),
          VChip(icon: Icons.psychology_rounded, label: dest == 'memory' ? '✓ Mémoire' : 'Mémoire',
              onTap: () => setS(() => dest = 'memory')),
          VChip(icon: Icons.done_all_rounded, label: dest == 'both' ? '✓ Les deux' : 'Les deux',
              onTap: () => setS(() => dest = 'both')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false),
              child: Text('Annuler', style: SonaViolet.label(size: 12, c: SonaViolet.soft))),
          TextButton(onPressed: () => Navigator.pop(d, true),
              child: Text('Créer', style: SonaViolet.label(size: 12, c: SonaViolet.primary, w: FontWeight.w800))),
        ],
      )));
    if (ok == true) await ctrl.pushObligations(analysis, intel, dest: dest);
  }
}

// ═══════════ 3. QUESTIONS (RAG) ═══════════
class DocAskTab extends ConsumerWidget {
  const DocAskTab({super.key, required this.ctrl, required this.docs,
    required this.selectedDocId, required this.draft, required this.onSelectDoc});
  final DocumentIntelController ctrl;
  final List<ProjectDocument> docs;
  final String? selectedDocId;
  final TextEditingController draft;
  final ValueChanged<String?> onSelectDoc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final indexed = docs.where((d) => d.isIndexed).toList();
    final qa = ref.watch(docIntelProvider).qa;
    final items = ['all', ...indexed.map((d) => d.id)];
    final value = items.contains(selectedDocId ?? 'all') ? (selectedDocId ?? 'all') : 'all';
    ProjectDocument? target;
    for (final d in indexed) { if (d.id == value) target = d; }
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Questions sur vos documents', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Réponses ancrées sur les extraits indexés (RAG), avec citations [C#]. '
            'Si l’information n’est pas dans vos documents, SONA le dit.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        VDropdown(label: 'Périmètre', value: value, items: items,
            labelOf: (k) => k == 'all' ? 'Tous les documents indexés'
                : indexed.firstWhere((d) => d.id == k).fileName,
            onChanged: (v) => onSelectDoc(v == 'all' ? null : v)),
        const SizedBox(height: 8),
        VField(controller: draft, label: 'Votre question…', maxLines: 2,
            hint: 'Ex. : Quelles sont les obligations de paiement dans ce contrat ?'),
        const SizedBox(height: 10),
        VButton(label: 'Poser la question', icon: Icons.question_answer_rounded, expanded: true,
            onTap: ctrl.isBusy || indexed.isEmpty
                ? null : () {
                    final q = draft.text.trim();
                    if (q.isEmpty) return;
                    ctrl.ask(question: q, doc: target);
                    draft.clear();
                  }),
        if (indexed.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 6),
            child: Text('Aucun document indexé — importez d’abord un document.',
                style: SonaViolet.body(size: 10, c: SonaViolet.warn))),
      ])),
      const SizedBox(height: 12),
      if (qa.isEmpty)
        VEmpty(icon: Icons.forum_outlined, title: 'Aucune question posée',
          subtitle: 'L’historique des réponses est conservé pour ce projet.',
          actionLabel: null, onAction: null)
      else
        for (final e in qa)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.person_rounded, size: 14, color: SonaViolet.soft),
                const SizedBox(width: 6),
                Expanded(child: Text(e.q, style: SonaViolet.display(size: 12.5))),
              ]),
              Text('${e.fileName} · ${DateFormat('dd/MM HH:mm').format(e.at)}',
                  style: SonaViolet.body(size: 9.5)),
              const SizedBox(height: 8),
              MarkdownBody(data: e.a, selectable: true, shrinkWrap: true, styleSheet: _md()),
              if (e.sources.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 5, runSpacing: 5, children: [
                  for (final s in e.sources)
                    VChip(icon: Icons.numbers_rounded,
                        label: '${s['id']} · ${(s['similarity'] ?? 0)}',
                        onTap: () => showModalBottomSheet<void>(context: context,
                          backgroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                          builder: (b) => SafeArea(child: Padding(padding: const EdgeInsets.all(16),
                            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Extrait ${s['id']}', style: SonaViolet.display(size: 14)),
                              const SizedBox(height: 8),
                              Text(s['excerpt']?.toString() ?? '',
                                  style: SonaViolet.body(size: 12, c: SonaViolet.ink, h: 1.5)),
                            ]))))),
                ]),
              ],
            ]))),
    ]);
  }
}

// ═══════════ 4. GÉNÉRATION (legacy préservé) ═══════════
class DocGenerateTab extends ConsumerWidget {
  const DocGenerateTab({super.key, required this.generating, required this.onGenerate});
  final bool generating;
  final Future<void> Function(DocumentType) onGenerate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memory = ref.watch(projectMemoryProvider).value;
    final validated = (ref.watch(analysesProvider).value ?? []).where((a) => a.isCompleted).length;
    final facts = memory?.facts.length ?? 0;
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Générer un document', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Réutilise la mémoire projet et les analyses validées. Les champs manquants '
            'deviennent des placeholders — aucun chiffre inventé.', style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        VCard(padding: const EdgeInsets.all(10), child: Row(children: [
          const Icon(Icons.data_usage_rounded, size: 15, color: SonaViolet.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('$facts fait(s) · $validated analyse(s) validée(s)',
              style: SonaViolet.label(size: 11, c: SonaViolet.ink))),
        ])),
        if (memory == null)
          Padding(padding: const EdgeInsets.only(top: 6),
            child: Text('Mémoire projet indisponible — génération bloquée tant qu’elle n’est pas chargée.',
                style: SonaViolet.body(size: 10, c: SonaViolet.warn))),
      ])),
      const SizedBox(height: 12),
      for (final type in DocumentType.values)
        Container(margin: const EdgeInsets.only(bottom: 8),
          child: VCard(onTap: generating || memory == null ? null : () => onGenerate(type),
            child: Row(children: [
              Container(width: 34, height: 34,
                decoration: BoxDecoration(color: SonaViolet.lavender, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.description_rounded, size: 17, color: SonaViolet.primary)),
              const SizedBox(width: 11),
              Expanded(child: Text(type.label, style: SonaViolet.label(size: 12.5, c: SonaViolet.ink))),
              if (generating)
                const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: SonaViolet.primary))
              else
                const Icon(Icons.arrow_forward_rounded, size: 16, color: SonaViolet.primary),
            ]))),
      const SizedBox(height: 6),
      Text('Pour les exports avancés (slides, dépliant, pitch PPTX, dossier de financement), '
          'utilisez Design Studio et Business Studio — ils réutilisent les mêmes données validées.',
          style: SonaViolet.body(size: 10)),
    ]);
  }
}
