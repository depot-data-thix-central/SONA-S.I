// Les 6 espaces du Business Studio. Rendu déterministe, tags d'honnêteté partout.
import 'dart:convert';
import 'dart:typed_data';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sona_glass.dart';
import '../models/business_plan_config.dart';
import '../models/business_spec.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../services/business_studio_controller.dart';
import '../services/business_studio_service.dart';
import 'bp_document_editor_page.dart';

// ═══════════════ HELPERS PARTAGÉS ═══════════════
(String, Color) kindMeta(String k) => switch (k) {
  'fact' => ('Fait', SonaGlass.success),
  'declared' => ('Déclaré', SonaGlass.deep),
  'estimation' => ('Estimation', SonaGlass.warn),
  'hypothesis' => ('Hypothèse', SonaGlass.blue),
  'forecast' => ('Prévision', SonaGlass.gold),
  'missing' => ('À définir', SonaGlass.danger),
  _ => ('Note', SonaGlass.soft),
};

Color sevColor(String s) => switch (s) {
  'blocker' || 'high' => SonaGlass.danger,
  'warning' || 'medium' => SonaGlass.warn,
  _ => SonaGlass.blue,
};

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.color);
  final String label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(7)),
    child: Text(label, style: SonaGlass.label(size: 9, c: color, w: FontWeight.w800)));
}

Widget studioPage(List<Widget> children) => ListView(
  physics: const AlwaysScrollableScrollPhysics(),
  padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
  children: [Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)))],
);

Future<String?> editTextSheet(BuildContext context,
    {required String title, String initial = '', String hint = '', int lines = 6}) {
  final ctrl = TextEditingController(text: initial);
  return showModalBottomSheet<String>(
    context: context, isScrollControlled: true, backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.viewInsetsOf(c).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: SonaGlass.display(size: 15)),
        const SizedBox(height: 10),
        TextField(controller: ctrl, maxLines: lines,
          style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.4),
          decoration: InputDecoration(hintText: hint, hintStyle: SonaGlass.body(size: 12),
            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm),
                borderSide: const BorderSide(color: SonaGlass.line)))),
        const SizedBox(height: 10),
        GlassButton(label: 'Enregistrer', icon: Icons.check_rounded, expanded: true,
            onTap: () => Navigator.pop(c, ctrl.text)),
      ]),
    ),
  );
}

Future<void> shareMdPdf(BuildContext context, String md, String filename,
    void Function(String, {bool error}) toast) async {
  toast('Préparation du PDF…');
  try {
    pw.Font reg, bold; var latin = false;
    try { reg = await PdfGoogleFonts.notoSansRegular(); bold = await PdfGoogleFonts.notoSansBold(); }
    catch (_) { reg = pw.Font.helvetica(); bold = pw.Font.helveticaBold(); latin = true; }
    String clean(String s) {
      var t = s.replaceAll('’', "'").replaceAll('“', '"').replaceAll('”', '"')
        .replaceAll('–', '-').replaceAll('—', '-').replaceAll('…', '...')
        .replaceAll('**', '').replaceAll('`', '');
      if (latin) t = t.replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '');
      return t;
    }
    final blocks = <pw.Widget>[];
    for (final raw in md.split('\n')) {
      final t = clean(raw.trim());
      if (t.isEmpty) { blocks.add(pw.SizedBox(height: 4)); }
      else if (t.startsWith('# ')) { blocks.add(pw.Header(level: 0, child: pw.Text(t.substring(2), style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold)))); }
      else if (t.startsWith('## ')) { blocks.add(pw.Header(level: 1, child: pw.Text(t.substring(3), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)))); }
      else if (t.startsWith('### ')) { blocks.add(pw.Padding(padding: const pw.EdgeInsets.only(top: 6, bottom: 3), child: pw.Text(t.substring(4), style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)))); }
      else if (t.startsWith('- ')) { blocks.add(pw.Padding(padding: const pw.EdgeInsets.only(left: 10, bottom: 2), child: pw.Paragraph(text: '•  ${t.substring(2)}', margin: pw.EdgeInsets.zero))); }
      else { blocks.add(pw.Paragraph(text: t, margin: const pw.EdgeInsets.only(bottom: 3))); }
    }
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold), author: 'SONA S.I');
    doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 30, 36, 30),
      footer: (ctx) => pw.Text('SONA S.I · Business Studio · ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())} · p.${ctx.pageNumber}',
        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
      build: (_) => blocks));
    await Printing.sharePdf(bytes: await doc.save(), filename: filename);
  } catch (e) { toast('Export PDF impossible : $e', error: true); }
}

Future<void> shareMdDoc(String md, String filename) async {
  final body = md.split('\n').map((l) {
    final t = l.trim();
    if (t.startsWith('### ')) return '<h3>${t.substring(4)}</h3>';
    if (t.startsWith('## ')) return '<h2>${t.substring(3)}</h2>';
    if (t.startsWith('# ')) return '<h1>${t.substring(2)}</h1>';
    if (t.startsWith('- ')) return '<li>${t.substring(2)}</li>';
    if (t.isEmpty) return '';
    return '<p>$t</p>';
  }).join('\n');
  final html = '<html><head><meta charset="utf-8"><style>body{font-family:Calibri,Arial;font-size:11pt}'
      'h1,h2{color:#153B65}</style></head><body>$body</body></html>';
  await Share.shareXFiles([XFile.fromData(Uint8List.fromList(utf8.encode(html)),
      name: filename, mimeType: 'application/msword')]);
}

MarkdownStyleSheet mdSheet() => MarkdownStyleSheet(
  p: SonaGlass.body(size: 12.5, c: SonaGlass.ink, h: 1.5),
  h2: SonaGlass.display(size: 14.5), h3: SonaGlass.display(size: 13),
  strong: SonaGlass.body(size: 12.5, c: SonaGlass.ink, w: FontWeight.w800),
  listBullet: SonaGlass.body(size: 12.5, c: SonaGlass.deep),
  a: SonaGlass.body(size: 12.5, c: SonaGlass.blue, w: FontWeight.w700),
  tableHead: SonaGlass.label(size: 11, c: SonaGlass.deep),
  tableBody: SonaGlass.body(size: 11.5, c: SonaGlass.ink),
  tableBorder: TableBorder.all(color: SonaGlass.line),
  tableCellsPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4));

// ═══════════════ ONGLET 1 : MODÈLE ═══════════════
class CanvasTab extends ConsumerWidget {
  const CanvasTab({super.key, required this.ctrl, required this.configMap});
  final BusinessStudioController ctrl;
  final Map<String, dynamic>? configMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(businessStudioProvider).row('canvas');
    final spec = CanvasSpec.tryFrom(row?.resultJson);
    final mem = ref.watch(projectMemoryProvider).value;
    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Business Model Intelligence', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text('Canvas interactif rempli depuis la mémoire et la configuration. '
            'Chaque item est taggé : fait sourcé, déclaré fondateur, hypothèse, ou à définir.',
            style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        GlassButton(label: spec == null ? 'Générer le canvas' : 'Régénérer (IA)',
            icon: Icons.auto_awesome_rounded, expanded: true,
            onTap: ctrl.isBusy ? null : () => ctrl.generateCanvas(configMap)),
      ])),
      const SizedBox(height: 12),
      if (spec == null)
        EmptyGlass(icon: Icons.dashboard_customize_outlined, title: 'Aucun canvas',
          subtitle: 'Complétez la mémoire projet puis générez. Les blocs vides seront signalés, jamais inventés.',
          actionLabel: 'Générer', onAction: () => ctrl.generateCanvas(configMap))
      else ...[
        for (final k in CanvasSpec.keys) ...[
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(CanvasSpec.labels[k]!, style: SonaGlass.display(size: 13))),
              GlassChip(icon: Icons.edit_rounded, label: 'Modifier',
                onTap: () async {
                  final current = spec.blocks[k]!.items.map((i) => i.text).join('\n');
                  final r = await editTextSheet(context,
                    title: CanvasSpec.labels[k]!, initial: current,
                    hint: 'Une ligne par item. Vos saisies sont taguées « Déclaré ».', lines: 5);
                  if (r != null) await ctrl.editCanvasBlock(k, r.split('\n'), configMap);
                }),
            ]),
            const SizedBox(height: 6),
            if (spec.blocks[k]!.items.isEmpty)
              Text('[À COMPLÉTER]', style: SonaGlass.body(size: 11.5, c: SonaGlass.danger))
            else
              for (final i in spec.blocks[k]!.items)
                Padding(padding: const EdgeInsets.only(bottom: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _Badge(kindMeta(i.kind).$1, kindMeta(i.kind).$2),
                    const SizedBox(width: 7),
                    Expanded(child: Text(i.text, style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.4))),
                  ])),
          ])),
          const SizedBox(height: 8),
        ],
        if (spec.issues.isNotEmpty) ...[
          const SizedBox(height: 6),
          SectionTitle(icon: Icons.report_rounded, title: 'Incohérences du modèle (${spec.issues.length})'),
          const SizedBox(height: 8),
          for (final i in spec.issues) _IssueTile(issue: i),
        ],
        if (spec.recommendations.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionTitle(icon: Icons.lightbulb_rounded, title: 'Recommandations'),
          const SizedBox(height: 8),
          for (final r in spec.recommendations) _IssueTile(issue: r),
        ],
      ],
      if (mem != null && mem.openQuestions.isNotEmpty) ...[
        const SizedBox(height: 12),
        SectionTitle(icon: Icons.help_outline_rounded, title: 'Questions ouvertes'),
        const SizedBox(height: 8),
        GlassCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final q in mem.openQuestions.take(6))
              Padding(padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $q', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
          ])),
      ],
    ]);
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue});
  final CanvasIssue issue;
  @override
  Widget build(BuildContext context) {
    final c = sevColor(issue.severity);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: GlassCard(tint: issue.severity == 'blocker' ? SonaGlass.danger : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Badge(issue.severity.toUpperCase(), c),
            if (issue.origin == 'heuristique') ...[const SizedBox(width: 5), _Badge('CHIFFRÉ', SonaGlass.deep)],
            const SizedBox(width: 8),
            Expanded(child: Text(issue.title, style: SonaGlass.display(size: 12.5))),
          ]),
          const SizedBox(height: 4),
          Text(issue.detail, style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4)),
          if (issue.fix.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4),
              child: Text('→ ${issue.fix}', style: SonaGlass.label(size: 10.5, c: SonaGlass.blue))),
        ])),
    );
  }
}

// ═══════════════ ONGLET 2 : PLAN ═══════════════
class PlanTab extends ConsumerWidget {
  const PlanTab({super.key, required this.ctrl, required this.configMap,
    required this.projectCode, required this.toast});
  final BusinessStudioController ctrl;
  final Map<String, dynamic>? configMap;
  final String projectCode;
  final void Function(String, {bool error}) toast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(businessStudioProvider);
    final bpRow = st.row('bp');
    final bp = BpSpec.tryFrom(bpRow?.resultJson);
    final audit = AuditResult.tryFrom(bpRow?.resultJson);
    final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
    final legacy = all.where((a) => a.type == 'business_plan').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    final done = bp?.sections.where((s) => !s.isEmpty).length ?? 0;

    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Business Plan Studio', style: SonaGlass.display(size: 15))),
          _Badge('$done/8 sections', done == 8 ? SonaGlass.success : SonaGlass.blue),
        ]),
        const SizedBox(height: 4),
        Text('Génération section par section, régénération ciblée, historique de versions. '
            'Chiffres uniquement depuis mémoire/config/finances — placeholders sinon.',
            style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: GlassButton(label: 'Générer les manquantes', icon: Icons.auto_awesome_rounded,
            expanded: true, onTap: ctrl.isBusy ? null : () => ctrl.generateMissingSections(configMap))),
          const SizedBox(width: 8),
          Expanded(child: GlassButton(label: 'Cohérence', icon: Icons.fact_check_rounded, primary: false,
            expanded: true, onTap: ctrl.isBusy || bp == null ? null : () => ctrl.runAudit(configMap))),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF',
            onTap: bp == null || done == 0 ? null : () => shareMdPdf(context, bp.toMarkdown(), 'business_plan_$projectCode.pdf', toast)),
          GlassChip(icon: Icons.description_rounded, label: 'Word (.doc)',
            onTap: bp == null || done == 0 ? null : () => shareMdDoc(bp.toMarkdown(), 'business_plan_$projectCode.doc')),
          GlassChip(icon: Icons.edit_note_rounded, label: 'Éditeur BP',
            onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => BpDocumentEditorPage(projectCode: projectCode)))),
        ]),
      ])),
      if (audit != null) ...[
        const SizedBox(height: 12),
        GlassCard(
          tint: audit.hasBlocker ? SonaGlass.danger : SonaGlass.success,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(audit.hasBlocker ? Icons.report_rounded : Icons.verified_rounded,
                  size: 16, color: audit.hasBlocker ? SonaGlass.danger : SonaGlass.success),
              const SizedBox(width: 8),
              Expanded(child: Text(
                audit.hasBlocker ? 'Incohérences bloquantes — ne pas valider le dossier' : 'Contrôle de cohérence OK',
                style: SonaGlass.display(size: 13))),
              Text(DateFormat('dd/MM HH:mm').format(audit.at), style: SonaGlass.body(size: 9.5)),
            ]),
            const SizedBox(height: 8),
            for (final i in audit.issues) _IssueTile(issue: i),
            if (audit.issues.isEmpty)
              Text('Aucune incohérence détectée entre canvas, sections, finances et pitch.',
                  style: SonaGlass.body(size: 11.5)),
          ]),
        ),
      ],
      const SizedBox(height: 12),
      for (final (k, title) in BpSpec.canonical) ...[
        _SectionCard(
          section: bp?.section(k) ?? BpSection(key: k, title: title),
          busy: ctrl.isBusy,
          onGenerate: () async {
            final instruction = await editTextSheet(context,
              title: 'Instruction pour « $title » (optionnel)',
              hint: 'Ex. : insiste sur le marché de Kinshasa, ton institutionnel…', lines: 3);
            if (instruction != null) await ctrl.generateSection(k, configMap, instruction: instruction);
          },
          onEdit: () async {
            final r = await editTextSheet(context, title: title,
              initial: bp?.section(k).body ?? '', hint: 'Markdown…', lines: 10);
            if (r != null) await ctrl.editSection(k, r);
          },
          onHistory: () => _showHistory(context, bp?.section(k) ?? BpSection(key: k, title: title)),
        ),
        const SizedBox(height: 8),
      ],
      // ── Fondations legacy préservées ──
      const SizedBox(height: 12),
      SectionTitle(icon: Icons.history_rounded, title: 'Business Plans complets (legacy · ${legacy.length})',
        actionLabel: 'Générer', onAction: () async {
          final n = ref.read(analysesProvider.notifier);
          if (n.hasExistingAnalysis('business_plan')) { toast('Un Business Plan existe déjà.'); return; }
          try {
            final idea = ref.read(projectMemoryProvider).value?.context.valueProposition ??
                'Générer un business plan complet pour ce projet';
            await n.startBusinessPlanAnalysis(ideaDescription: idea);
            toast('Génération du Business Plan lancée.');
          } catch (e) { toast('Échec : $e', error: true); }
        }),
      const SizedBox(height: 8),
      for (final a in legacy.take(5)) ...[
        _LegacyPlanCard(analysis: a, toast: toast),
        const SizedBox(height: 8),
      ],
    ]);
  }

  void _showHistory(BuildContext context, BpSection s) {
    showModalBottomSheet<void>(
      context: context, backgroundColor: Colors.white, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SizedBox(
        height: MediaQuery.sizeOf(c).height * 0.6,
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(14),
            child: Text('Historique — ${s.title}', style: SonaGlass.display(size: 15))),
          Expanded(child: s.versions.isEmpty
            ? Center(child: Text('Aucune version.', style: SonaGlass.body(size: 12)))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                for (var i = 0; i < s.versions.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(padding: const EdgeInsets.all(10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('v${s.versions.length - i} · ${s.versions[i].note}',
                              style: SonaGlass.label(size: 11, c: SonaGlass.ink))),
                          Text(DateFormat('dd/MM HH:mm').format(s.versions[i].at), style: SonaGlass.body(size: 9.5)),
                        ]),
                        const SizedBox(height: 4),
                        Text(s.versions[i].body, maxLines: 3, overflow: TextOverflow.ellipsis,
                            style: SonaGlass.body(size: 11, c: SonaGlass.ink)),
                        Align(alignment: Alignment.centerRight,
                          child: GlassChip(icon: Icons.restore_rounded, label: 'Restaurer',
                            onTap: () { Navigator.pop(c); ctrl.restoreVersion(s.key, i); })),
                      ])),
                  ),
              ])),
        ]),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, required this.busy,
    required this.onGenerate, required this.onEdit, required this.onHistory});
  final BpSection section; final bool busy;
  final VoidCallback onGenerate, onEdit, onHistory;
  @override
  Widget build(BuildContext context) {
    final s = section;
    return GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(s.title, style: SonaGlass.display(size: 13))),
        _Badge(s.isEmpty ? 'Manquante' : '${s.words} mots', s.isEmpty ? SonaGlass.danger : SonaGlass.success),
        if (s.versions.isNotEmpty) ...[const SizedBox(width: 5), _Badge('${s.versions.length} v.', SonaGlass.blue)],
      ]),
      if (!s.isEmpty) ...[
        const SizedBox(height: 6),
        Text(s.body, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4)),
      ],
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        GlassChip(icon: Icons.auto_awesome_rounded, label: s.isEmpty ? 'Générer' : 'Régénérer',
            onDark: true, onTap: busy ? null : onGenerate),
        GlassChip(icon: Icons.edit_rounded, label: 'Modifier', onTap: busy ? null : onEdit),
        GlassChip(icon: Icons.history_rounded, label: 'Historique', onTap: onHistory),
      ]),
    ]));
  }
}

class _LegacyPlanCard extends ConsumerStatefulWidget {
  const _LegacyPlanCard({required this.analysis, required this.toast});
  final ProjectAnalysis analysis;
  final void Function(String, {bool error}) toast;
  @override
  ConsumerState<_LegacyPlanCard> createState() => _LegacyPlanCardState();
}

class _LegacyPlanCardState extends ConsumerState<_LegacyPlanCard> {
  bool _open = false;
  String _contentOf(ProjectAnalysis a) => a.resultJson?['content']?.toString() ?? a.summary ?? '';
  String _clean(String? raw) {
    if (raw == null || raw.isEmpty) return 'Analyse en cours...';
    var t = raw.trim();
    if (t.startsWith('{')) {
      t = t.replaceAll(RegExp(r'["{}\[\]_]'), ' ').replaceAll(':', ' - ').trim();
      return t.length > 120 ? '${t.substring(0, 120)}...' : t;
    }
    return t;
  }
  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final content = _contentOf(a);
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => ('Terminé', SonaGlass.success),
      AnalysisStatus.running || AnalysisStatus.queued => ('En cours', SonaGlass.blue),
      AnalysisStatus.failed => ('Échec', SonaGlass.danger),
      AnalysisStatus.cancelled => ('Annulée', SonaGlass.soft),
    };
    return GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(a.title ?? 'Business Plan', style: SonaGlass.display(size: 13),
            maxLines: 1, overflow: TextOverflow.ellipsis)),
        _Badge(label, color),
      ]),
      if (a.createdAt != null)
        Padding(padding: const EdgeInsets.only(top: 2),
          child: Text(DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!), style: SonaGlass.body(size: 9.5))),
      const SizedBox(height: 6),
      if (a.isRunning)
        Row(children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue)),
          const SizedBox(width: 8),
          Expanded(child: Text('Génération en cours…', style: SonaGlass.body(size: 11.5))),
          GlassChip(icon: Icons.close_rounded, label: 'Annuler', onTap: () async {
            try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); }
            catch (e) { widget.toast('$e', error: true); }
          }),
        ])
      else ...[
        _open
          ? MarkdownBody(data: content, selectable: true, shrinkWrap: true, styleSheet: mdSheet(),
              onTapLink: (_, href, __) { if (href != null) launchUrl(Uri.parse(href), mode: LaunchMode.externalApplication); })
          : Text(_clean(a.summary), maxLines: 3, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (content.isNotEmpty)
            GlassChip(icon: _open ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
                label: _open ? 'Réduire' : 'Lire', onTap: () => setState(() => _open = !_open)),
          GlassChip(icon: Icons.copy_rounded, label: 'Copier', onTap: () {
            Clipboard.setData(ClipboardData(text: content));
            widget.toast('Copié.');
          }),
          GlassChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: () async {
            final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
              backgroundColor: Colors.white,
              title: Text('Supprimer ce Business Plan ?', style: SonaGlass.display(size: 15)),
              content: Text('Action irréversible.', style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
                TextButton(onPressed: () => Navigator.pop(c, true),
                    child: Text('Supprimer', style: SonaGlass.label(size: 12, c: SonaGlass.danger))),
              ],
            ));
            if (ok == true) {
              try { await ref.read(analysesProvider.notifier).deleteAnalysis(a.id); widget.toast('Supprimé.'); }
              catch (e) { widget.toast('$e', error: true); }
            }
          }),
        ]),
      ],
    ]));
  }
}

// ═══════════════ ONGLET 3 : PITCH ═══════════════
class PitchTab extends ConsumerStatefulWidget {
  const PitchTab({super.key, required this.ctrl, required this.configMap,
    required this.projectCode, required this.toast});
  final BusinessStudioController ctrl;
  final Map<String, dynamic>? configMap;
  final String projectCode;
  final void Function(String, {bool error}) toast;
  @override
  ConsumerState<PitchTab> createState() => _PitchTabState();
}

class _PitchTabState extends ConsumerState<PitchTab> {
  String _duration = 's60';

  @override
  Widget build(BuildContext context) {
    final row = ref.watch(businessStudioProvider).row('pitch');
    final spec = PitchSpec.tryFrom(row?.resultJson);
    final pitch = spec?.pitch(_duration) ?? '';
    final words = pitch.trim().isEmpty ? 0 : pitch.trim().split(RegExp(r'\s+')).length;
    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Pitch & Pitch Deck Studio', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text('Pitchs oraux calibrés, deck structuré éditable, Q&A jury. '
            'Traction uniquement documentée — sinon placeholder.', style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        GlassButton(label: spec == null ? 'Générer pitch + deck' : 'Régénérer (IA)',
            icon: Icons.record_voice_over_rounded, expanded: true,
            onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.generatePitch(widget.configMap)),
      ])),
      const SizedBox(height: 12),
      if (spec == null)
        EmptyGlass(icon: Icons.slideshow_outlined, title: 'Aucun pitch',
          subtitle: 'Générez d’abord le canvas et quelques sections du plan pour un pitch fidèle.',
          actionLabel: 'Générer', onAction: () => widget.ctrl.generatePitch(widget.configMap))
      else ...[
        Wrap(spacing: 6, children: [
          for (final (k, l) in const [('s30', '30 secondes'), ('s60', '1 minute'), ('s180', '3 minutes')])
            GlassChip(icon: Icons.timer_rounded, label: l, onDark: _duration == k,
                onTap: () => setState(() => _duration = k)),
        ]),
        const SizedBox(height: 8),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Pitch oral · $words mots', style: SonaGlass.display(size: 13))),
            GlassChip(icon: Icons.copy_rounded, label: 'Copier', onTap: () {
              Clipboard.setData(ClipboardData(text: pitch));
              widget.toast('Pitch copié.');
            }),
          ]),
          const SizedBox(height: 6),
          Text(pitch.isEmpty ? '[À COMPLÉTER]' : pitch,
              style: SonaGlass.body(size: 13, c: SonaGlass.ink, h: 1.6)),
        ])),
        const SizedBox(height: 12),
        SectionTitle(icon: Icons.slideshow_rounded, title: 'Deck (${spec.deck.length} slides)'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onDark: true,
              onTap: () => _exportDeckPdf(spec)),
          GlassChip(icon: Icons.co_present_rounded, label: 'PPTX (PowerPoint)',
              onTap: widget.ctrl.isBusy ? null : () => _exportPptx(spec)),
        ]),
        const SizedBox(height: 8),
        for (var i = 0; i < spec.deck.length; i++) ...[
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _Badge('${i + 1}', SonaGlass.deep),
              const SizedBox(width: 8),
              Expanded(child: Text(spec.deck[i].title, style: SonaGlass.display(size: 13))),
              GlassChip(icon: Icons.edit_rounded, label: 'Modifier', onTap: () async {
                final s = spec.deck[i];
                final r = await editTextSheet(context, title: 'Slide ${i + 1}',
                  initial: '${s.title}\n${s.bullets.join('\n')}',
                  hint: 'Ligne 1 = titre, suivantes = bullets', lines: 7);
                if (r != null) {
                  final lines = r.split('\n').where((l) => l.trim().isNotEmpty).toList();
                  if (lines.isNotEmpty) {
                    await widget.ctrl.editSlide(i, DeckSlide(
                      title: lines.first.trim(),
                      bullets: lines.skip(1).map((l) => l.trim()).toList(),
                      notes: s.notes));
                  }
                }
              }),
            ]),
            const SizedBox(height: 6),
            for (final b in spec.deck[i].bullets)
              Padding(padding: const EdgeInsets.only(bottom: 3),
                child: Text('• $b', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.35))),
            if (spec.deck[i].notes.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 5),
                child: Text('🎤 ${spec.deck[i].notes}', style: SonaGlass.body(size: 10.5))),
          ])),
          const SizedBox(height: 8),
        ],
        if (spec.qa.isNotEmpty) ...[
          const SizedBox(height: 6),
          SectionTitle(icon: Icons.quiz_rounded, title: 'Questions jury / investisseurs (${spec.qa.length})'),
          const SizedBox(height: 8),
          for (final q in spec.qa)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(q.q, style: SonaGlass.display(size: 12.5))),
                  _Badge(q.risk, sevColor(q.risk)),
                ]),
                const SizedBox(height: 4),
                Text(q.a, style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.45)),
              ])),
            ),
        ],
      ],
    ]);
  }

  Future<void> _exportDeckPdf(PitchSpec spec) async {
    widget.toast('Préparation du PDF…');
    try {
      pw.Font reg, bold; var latin = false;
      try { reg = await PdfGoogleFonts.poppinsRegular(); bold = await PdfGoogleFonts.poppinsBold(); }
      catch (_) { reg = pw.Font.helvetica(); bold = pw.Font.helveticaBold(); latin = true; }
      String clean(String s) {
        var t = s.replaceAll('**', '');
        if (latin) t = t.replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '');
        return t;
      }
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold), author: 'SONA S.I');
      for (var i = 0; i < spec.deck.length; i++) {
        final s = spec.deck[i];
        doc.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(40),
          build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('${i + 1} / ${spec.deck.length}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
            pw.SizedBox(height: 10),
            pw.Text(clean(s.title), style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF153B65))),
            pw.SizedBox(height: 16),
            for (final b in s.bullets)
              pw.Padding(padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Text('•  ${clean(b)}', style: const pw.TextStyle(fontSize: 14))),
            pw.Spacer(),
            if (s.notes.isNotEmpty)
              pw.Text('Notes : ${clean(s.notes)}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          ]),
        ));
      }
      await Printing.sharePdf(bytes: await doc.save(), filename: 'pitch_deck_${widget.projectCode}.pdf');
    } catch (e) { widget.toast('Export PDF impossible : $e', error: true); }
  }

  Future<void> _exportPptx(PitchSpec spec) async {
    widget.toast('Génération du PPTX…');
    final res = await ref.read(businessStudioServiceProvider).pptx(
      'Pitch — ${widget.projectCode}',
      [for (final s in spec.deck) {'title': s.title, 'bullets': s.bullets}],
    );
    if (!res.success || res.pptxB64 == null) { widget.toast(res.error ?? 'PPTX impossible', error: true); return; }
    await Share.shareXFiles([XFile.fromData(base64Decode(res.pptxB64!),
      name: 'pitch_deck_${widget.projectCode}.pptx',
      mimeType: 'application/vnd.openxmlformats-officedocument.presentationml.presentation')]);
    widget.toast('PPTX prêt.');
  }
}

// ═══════════════ ONGLET 4 : FINANCES ═══════════════
class FinanceTab extends ConsumerStatefulWidget {
  const FinanceTab({super.key, required this.ctrl, required this.config, required this.toast});
  final BusinessStudioController ctrl;
  final BusinessPlanConfig? config;
  final void Function(String, {bool error}) toast;
  @override
  ConsumerState<FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends ConsumerState<FinanceTab> {
  final _f = <String, TextEditingController>{};
  String _scenario = 'realistic';
  bool _prefilled = false;

  static const _fields = <(String, String, String)>[
    ('initial_capital', 'Capital initial', r'$'),
    ('funding_target', 'Financement recherché', r'$'),
    ('arpu', 'Revenu mensuel / client (ARPU)', r'$'),
    ('var_cost', 'Coût variable / client / mois', r'$'),
    ('fixed_monthly', 'Charges fixes / mois', r'$'),
    ('customers0', 'Clients initiaux', 'nb'),
    ('growth_pct', 'Croissance clients / mois', '%'),
    ('churn_pct', 'Attrition (churn) / mois', '%'),
    ('months', 'Horizon', 'mois'),
  ];

  TextEditingController _c(String k) => _f.putIfAbsent(k, () => TextEditingController());

  @override
  void dispose() {
    for (final c in _f.values) { c.dispose(); }
    super.dispose();
  }

  void _prefill(FinanceInputs? saved) {
    if (_prefilled) return;
    _prefilled = true;
    final i = saved ?? FinanceInputs(
      initialCapital: (widget.config?.initialCapital ?? 0).toDouble(),
      fundingTarget: (widget.config?.fundingTarget ?? 0).toDouble(),
      months: 24,
    );
    final m = i.toMap();
    for (final (k, _, __) in _fields) {
      _c(k).text = (m[k] ?? '').toString();
    }
  }

  FinanceInputs _inputs() => FinanceInputs.fromMap({
        for (final (k, _, __) in _fields) k: double.tryParse(_c(k).text.replaceAll(',', '.')) ?? 0,
      });

  @override
  Widget build(BuildContext context) {
    final row = ref.watch(businessStudioProvider).row('finance');
    final specRaw = row?.resultJson?['spec'];
    final saved = specRaw is Map && specRaw['inputs'] is Map
        ? FinanceInputs.fromMap(specRaw['inputs'] as Map) : null;
    _prefill(saved);
    final scenarios = (specRaw is Map && specRaw['scenarios'] is List)
        ? (specRaw['scenarios'] as List).whereType<Map>().map(FinanceScenario.fromMap).toList()
        : const <FinanceScenario>[];
    FinanceScenario? current;
    for (final s in scenarios) { if (s.key == _scenario) current = s; }
    final money = NumberFormat.currency(symbol: r'$ ', decimalDigits: 0);

    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Plan financier — 3 scénarios', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text('Calculs 100 % déterministes à partir de VOS hypothèses (jamais l’IA). '
            'Trésorerie, cash-flow, compte de résultat, seuil de rentabilité. '
            'Ce sont des PRÉVISIONS, pas des faits.', style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (k, label, unit) in _fields)
            SizedBox(width: 150, child: TextField(
              controller: _c(k), keyboardType: TextInputType.number,
              style: SonaGlass.body(size: 12.5, c: SonaGlass.ink),
              decoration: InputDecoration(
                labelText: label, suffixText: unit,
                labelStyle: SonaGlass.body(size: 9.5),
                filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
                isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm),
                    borderSide: const BorderSide(color: SonaGlass.line))),
            )),
        ]),
        const SizedBox(height: 10),
        GlassButton(label: 'Calculer & enregistrer (3 scénarios)', icon: Icons.calculate_rounded,
            expanded: true, onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.saveFinance(_inputs())),
      ])),
      const SizedBox(height: 12),
      if (current == null)
        EmptyGlass(icon: Icons.query_stats_rounded, title: 'Aucun plan financier',
          subtitle: 'Saisissez vos hypothèses (ARPU, charges, croissance…) puis calculez.',
          actionLabel: 'Calculer', onAction: () => widget.ctrl.saveFinance(_inputs()))
      else ...[
        Wrap(spacing: 6, children: [
          for (final s in scenarios)
            GlassChip(icon: Icons.science_rounded, label: s.label,
                onDark: _scenario == s.key, onTap: () => setState(() => _scenario = s.key)),
        ]),
        const SizedBox(height: 6),
        Text('Hypothèses : ${current.assumption} · cash initial = capital + financement (hypothèse : levée obtenue).',
            style: SonaGlass.body(size: 10.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _FinStat(money.format(current.year1Revenue), 'CA an 1', SonaGlass.deep)),
          const SizedBox(width: 8),
          Expanded(child: _FinStat(money.format(current.year1Profit), 'Résultat an 1',
              current.year1Profit >= 0 ? SonaGlass.success : SonaGlass.danger)),
          const SizedBox(width: 8),
          Expanded(child: _FinStat(current.breakEvenMonth == null ? '—' : 'M${current.breakEvenMonth}',
              'Rentable dès', SonaGlass.blue)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _FinStat(
              current.breakEvenUnits.isFinite ? current.breakEvenUnits.ceil().toString() : '∞',
              'Seuil (clients/mois)', SonaGlass.gold)),
          const SizedBox(width: 8),
          Expanded(child: _FinStat(money.format(current.minCash), 'Cash minimum',
              current.minCash >= 0 ? SonaGlass.success : SonaGlass.danger)),
          const SizedBox(width: 8),
          Expanded(child: _FinStat(money.format(current.rows.last.cash), 'Cash final', SonaGlass.deep)),
        ]),
        const SizedBox(height: 12),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Revenus & trésorerie — ${current.label}', style: SonaGlass.display(size: 13)),
          const SizedBox(height: 12),
          SizedBox(height: 200, child: _FinChart(rows: current.rows)),
          const SizedBox(height: 6),
          Row(children: [
            _Badge('Revenus', SonaGlass.deep), const SizedBox(width: 6),
            _Badge('Trésorerie', SonaGlass.gold),
          ]),
        ])),
        const SizedBox(height: 10),
        GlassCard(padding: const EdgeInsets.all(10), child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingTextStyle: SonaGlass.label(size: 10, c: SonaGlass.deep, w: FontWeight.w800),
            dataTextStyle: SonaGlass.body(size: 10, c: SonaGlass.ink),
            columns: const [
              DataColumn(label: Text('Mois')), DataColumn(label: Text('Clients')),
              DataColumn(label: Text('Revenus')), DataColumn(label: Text('Charges')),
              DataColumn(label: Text('Résultat')), DataColumn(label: Text('Cash')),
            ],
            rows: [
              for (final r in current.rows)
                DataRow(cells: [
                  DataCell(Text('M${r.month}')), DataCell(Text(r.customers.round().toString())),
                  DataCell(Text(money.format(r.revenue))), DataCell(Text(money.format(r.costs))),
                  DataCell(Text(money.format(r.profit),
                      style: SonaGlass.body(size: 10, c: r.profit >= 0 ? SonaGlass.success : SonaGlass.danger))),
                  DataCell(Text(money.format(r.cash),
                      style: SonaGlass.body(size: 10, c: r.cash >= 0 ? SonaGlass.ink : SonaGlass.danger))),
                ]),
            ],
          ),
        )),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          GlassChip(icon: Icons.table_chart_rounded, label: 'CSV (Excel)', onDark: true, onTap: () async {
            final rows = <List<dynamic>>[
              ['scenario', 'mois', 'clients', 'revenus', 'charges', 'resultat', 'cash'],
              for (final s in scenarios)
                for (final r in s.rows)
                  [s.key, r.month, r.customers.round(), r.revenue.toStringAsFixed(2),
                   r.costs.toStringAsFixed(2), r.profit.toStringAsFixed(2), r.cash.toStringAsFixed(2)],
            ];
            await Share.shareXFiles([XFile.fromData(
                Uint8List.fromList(utf8.encode(const ListToCsvConverter().convert(rows))),
                name: 'plan_financier.csv', mimeType: 'text/csv')]);
          }),
          GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onTap: () {
            final b = StringBuffer('# Plan financier — prévisions\n\n'
                '## Hypothèses (déclarées)\n');
            final m = _inputs().toMap();
            for (final (k, label, unit) in _fields) { b.writeln('- $label : ${m[k]} $unit'); }
            for (final s in scenarios) {
              b.writeln('\n## Scénario ${s.label}\n${s.assumption}\n'
                  '- CA an 1 : ${money.format(s.year1Revenue)}\n'
                  '- Résultat an 1 : ${money.format(s.year1Profit)}\n'
                  '- Seuil : ${s.breakEvenUnits.isFinite ? s.breakEvenUnits.ceil() : "∞"} clients/mois\n'
                  '- Rentable dès : ${s.breakEvenMonth == null ? "non atteint" : "M${s.breakEvenMonth}"}\n'
                  '- Cash minimum : ${money.format(s.minCash)}');
            }
            shareMdPdf(context, b.toString(), 'plan_financier.pdf', widget.toast);
          }),
        ]),
      ],
    ]);
  }
}

class _FinStat extends StatelessWidget {
  const _FinStat(this.value, this.label, this.color);
  final String value, label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(SonaGlass.rSm),
      border: Border.all(color: color.withValues(alpha: 0.22))),
    child: Column(children: [
      FittedBox(child: Text(value, style: SonaGlass.display(size: 14, c: color))),
      const SizedBox(height: 2),
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.body(size: 8.5)),
    ]));
}

class _FinChart extends StatelessWidget {
  const _FinChart({required this.rows});
  final List<FinanceRow> rows;
  @override
  Widget build(BuildContext context) {
    final maxRev = rows.map((r) => r.revenue).fold<double>(1, (a, b) => a > b ? a : b);
    return LineChart(LineChartData(
      gridData: FlGridData(show: true, drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: SonaGlass.line, strokeWidth: 0.6)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44,
          getTitlesWidget: (v, _) => Text(v >= 1000 ? '${(v / 1000).toStringAsFixed(0)}k' : v.toStringAsFixed(0),
              style: SonaGlass.body(size: 8.5)))),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 6,
          getTitlesWidget: (v, _) => Text('M${v.round()}', style: SonaGlass.body(size: 8.5)))),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [for (final r in rows) FlSpot(r.month.toDouble(), r.revenue)],
          isCurved: true, color: SonaGlass.deep, barWidth: 2.5,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: true, color: SonaGlass.deep.withValues(alpha: 0.07))),
        LineChartBarData(
          spots: [for (final r in rows) FlSpot(r.month.toDouble(), r.cash)],
          isCurved: true, color: SonaGlass.gold, barWidth: 2,
          dotData: const FlDotData(show: false)),
      ],
      maxY: maxRev * 1.15,
    ));
  }
}

// ═══════════════ ONGLET 5 : READINESS ═══════════════
class ReadinessTab extends ConsumerStatefulWidget {
  const ReadinessTab({super.key, required this.ctrl, required this.configMap, required this.config});
  final BusinessStudioController ctrl;
  final Map<String, dynamic>? configMap;
  final BusinessPlanConfig? config;
  @override
  ConsumerState<ReadinessTab> createState() => _ReadinessTabState();
}

class _ReadinessTabState extends ConsumerState<ReadinessTab> {
  final _preMoney = TextEditingController();

  @override
  void dispose() { _preMoney.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(businessStudioProvider);
    final spec = ReadinessSpec.tryFrom(st.row('readiness')?.resultJson);
    final audit = AuditResult.tryFrom(st.row('bp')?.resultJson);
    final raise = (widget.config?.fundingTarget ?? 0).toDouble();
    final pre = double.tryParse(_preMoney.text.replaceAll(',', '.')) ?? 0;
    final money = NumberFormat.currency(symbol: r'$ ', decimalDigits: 0);

    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Investor Readiness', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text('Audit du dossier, traction documentée, documents manquants, questions d’investisseurs. '
            'Valorisation et dilution : hypothèses explicites, jamais des promesses.',
            style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        GlassButton(label: spec == null ? 'Lancer l’audit investisseur' : 'Relancer l’audit',
            icon: Icons.verified_user_rounded, expanded: true,
            onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.runReadiness(widget.configMap)),
      ])),
      const SizedBox(height: 12),
      if (audit != null && audit.issues.isNotEmpty) ...[
        SectionTitle(icon: Icons.fact_check_rounded, title: 'Cohérence du dossier'),
        const SizedBox(height: 8),
        for (final i in audit.issues.take(4)) _IssueTile(issue: i),
        const SizedBox(height: 8),
      ],
      if (spec == null)
        EmptyGlass(icon: Icons.verified_user_outlined, title: 'Aucun audit',
          subtitle: 'Générez canvas + plan + pitch + finances, puis lancez l’audit.',
          actionLabel: 'Auditer', onAction: () => widget.ctrl.runReadiness(widget.configMap))
      else ...[
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Score global', style: SonaGlass.display(size: 13))),
            Text('${spec.globalScore}/100', style: SonaGlass.display(size: 18,
                c: spec.globalScore >= 70 ? SonaGlass.success : spec.globalScore >= 45 ? SonaGlass.warn : SonaGlass.danger)),
          ]),
          const SizedBox(height: 10),
          for (final a in spec.axes) ...[
            Row(children: [
              SizedBox(width: 90, child: Text(a['label']?.toString() ?? '', style: SonaGlass.label(size: 10.5, c: SonaGlass.ink))),
              Expanded(child: GlassProgress(value: ((a['score'] as num?)?.toDouble() ?? 0) / 100, height: 5)),
              const SizedBox(width: 8),
              Text('${a['score'] ?? 0}', style: SonaGlass.label(size: 10.5, c: SonaGlass.deep)),
            ]),
            if ((a['comment']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(left: 90, bottom: 6, top: 2),
                child: Text(a['comment'].toString(), style: SonaGlass.body(size: 10))),
          ],
        ])),
        if (spec.traction.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionTitle(icon: Icons.trending_up_rounded, title: 'Traction — documentée ou non'),
          const SizedBox(height: 8),
          for (final t in spec.traction)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              child: GlassCard(padding: const EdgeInsets.all(10), child: Row(children: [
                Icon(t['documented'] == true ? Icons.verified_rounded : Icons.warning_amber_rounded,
                    size: 16, color: t['documented'] == true ? SonaGlass.success : SonaGlass.warn),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t['claim']?.toString() ?? '', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
                  Text(t['documented'] == true
                      ? 'Source : ${t['source'] ?? '—'}'
                      : 'NON DOCUMENTÉ — ne pas présenter comme acquis',
                      style: SonaGlass.body(size: 9.5, c: t['documented'] == true ? SonaGlass.soft : SonaGlass.warn)),
                ])),
              ])),
            ),
        ],
        if (spec.missingDocs.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionTitle(icon: Icons.folder_off_rounded, title: 'Documents manquants'),
          const SizedBox(height: 8),
          for (final d in spec.missingDocs)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              child: GlassCard(padding: const EdgeInsets.all(10), child: Row(children: [
                _Badge(d['priority']?.toString() ?? 'medium', sevColor(d['priority']?.toString() ?? 'medium')),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d['name']?.toString() ?? '', style: SonaGlass.display(size: 12)),
                  Text(d['why']?.toString() ?? '', style: SonaGlass.body(size: 10.5)),
                ])),
              ])),
            ),
        ],
        if (spec.questions.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionTitle(icon: Icons.psychology_rounded, title: 'Simulation — questions investisseurs'),
          const SizedBox(height: 8),
          for (final q in spec.questions)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(q['q']?.toString() ?? '', style: SonaGlass.display(size: 12.5)),
                if ((q['why']?.toString() ?? '').isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 2),
                    child: Text('Pourquoi : ${q['why']}', style: SonaGlass.body(size: 10))),
                const SizedBox(height: 4),
                Text('Réponse suggérée : ${q['answer'] ?? ''}',
                    style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4)),
              ])),
            ),
        ],
        if (spec.steps.isNotEmpty) ...[
          const SizedBox(height: 12),
          SectionTitle(icon: Icons.checklist_rounded, title: 'Préparation au financement'),
          const SizedBox(height: 8),
          GlassCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in spec.steps)
                Padding(padding: const EdgeInsets.only(bottom: 4),
                  child: Text('→ $s', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
            ])),
        ],
      ],
      const SizedBox(height: 14),
      SectionTitle(icon: Icons.pie_chart_rounded, title: 'Valorisation & dilution (hypothèses)'),
      const SizedBox(height: 8),
      GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Levée visée (config) : ${money.format(raise)}. Saisissez une hypothèse de valorisation pré-money :',
            style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
        const SizedBox(height: 8),
        TextField(
          controller: _preMoney, keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          style: SonaGlass.body(size: 13, c: SonaGlass.ink),
          decoration: InputDecoration(
            labelText: 'Pré-money (hypothèse)', suffixText: r'$',
            labelStyle: SonaGlass.body(size: 11),
            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm),
                borderSide: const BorderSide(color: SonaGlass.line))),
        ),
        if (pre > 0 && raise > 0) ...[
          const SizedBox(height: 10),
          for (final (label, mult) in const [('Prudente', 0.7), ('Centrale', 1.0), ('Haute', 1.5)])
            Builder(builder: (_) {
              final p = pre * mult;
              final dil = raise / (p + raise) * 100;
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(children: [
                  _Badge('HYPOTHÈSE $label', SonaGlass.blue),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Pré-money ${money.format(p)} → post ${money.format(p + raise)}',
                      style: SonaGlass.body(size: 11, c: SonaGlass.ink))),
                  Text('dilution ${dil.toStringAsFixed(1)} %',
                      style: SonaGlass.label(size: 11, c: SonaGlass.deep, w: FontWeight.w800)),
                ]),
              );
            }),
          Text('Calcul : dilution = levée / (pré-money + levée). Aucune valorisation n’est un fait.',
              style: SonaGlass.body(size: 9.5)),
        ],
      ])),
    ]);
  }
}

// ═══════════════ ONGLET 6 : PROFIL ═══════════════
class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key, required this.ctrl, required this.configMap,
    required this.projectCode, required this.toast});
  final BusinessStudioController ctrl;
  final Map<String, dynamic>? configMap;
  final String projectCode;
  final void Function(String, {bool error}) toast;
  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  final _call = TextEditingController();
  @override
  void dispose() { _call.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final row = ref.watch(businessStudioProvider).row('profile');
    final spec = ProfileSpec.tryFrom(row?.resultJson);
    return studioPage([
      GlassCard(tint: SonaGlass.deep, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Company Profile & Funding Dossier', style: SonaGlass.display(size: 15)),
        const SizedBox(height: 4),
        Text('Profil professionnel, produits/services, dossier de financement, présentation institutionnelle. '
            'Collez un appel à projets pour adapter le dossier à ses critères.',
            style: SonaGlass.body(size: 11.5)),
        const SizedBox(height: 10),
        TextField(
          controller: _call, maxLines: 4,
          style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.4),
          decoration: InputDecoration(
            labelText: 'Appel à projets / bailleur (optionnel)',
            hintText: 'Collez ici les critères, objectifs et conditions de l’appel…',
            labelStyle: SonaGlass.body(size: 11), hintStyle: SonaGlass.body(size: 11),
            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm),
                borderSide: const BorderSide(color: SonaGlass.line))),
        ),
        const SizedBox(height: 10),
        GlassButton(
          label: spec == null ? 'Générer le profil' : (_call.text.trim().isEmpty ? 'Régénérer' : 'Adapter à l’appel à projets'),
          icon: Icons.business_center_rounded, expanded: true,
          onTap: widget.ctrl.isBusy ? null
              : () => widget.ctrl.generateProfile(widget.configMap, callText: _call.text.trim())),
      ])),
      const SizedBox(height: 12),
      if (spec == null)
        EmptyGlass(icon: Icons.business_center_outlined, title: 'Aucun profil',
          subtitle: 'Le profil réutilise mémoire, configuration et business plan.',
          actionLabel: 'Générer', onAction: () => widget.ctrl.generateProfile(widget.configMap))
      else ...[
        Wrap(spacing: 6, runSpacing: 6, children: [
          GlassChip(icon: Icons.picture_as_pdf_rounded, label: 'PDF', onDark: true,
              onTap: () => shareMdPdf(context, spec.toMarkdown(), 'company_profile_${widget.projectCode}.pdf', widget.toast)),
          GlassChip(icon: Icons.description_rounded, label: 'Word (.doc)',
              onTap: () => shareMdDoc(spec.toMarkdown(), 'company_profile_${widget.projectCode}.doc')),
        ]),
        const SizedBox(height: 10),
        GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(spec.identity['name']?.toString() ?? 'Entreprise', style: SonaGlass.display(size: 17)),
          if ((spec.identity['tagline']?.toString() ?? '').isNotEmpty)
            Text(spec.identity['tagline'].toString(), style: SonaGlass.body(size: 12, c: SonaGlass.blue)),
          const SizedBox(height: 6),
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final k in const ['sector', 'country', 'stage'])
              if ((spec.identity[k]?.toString() ?? '').isNotEmpty)
                _Badge(spec.identity[k].toString(), SonaGlass.deep),
          ]),
          const SizedBox(height: 10),
          Text('Vision', style: SonaGlass.label(size: 10.5, c: SonaGlass.soft)),
          Text(spec.vision, style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.45)),
          const SizedBox(height: 8),
          Text('Mission', style: SonaGlass.label(size: 10.5, c: SonaGlass.soft)),
          Text(spec.mission, style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.45)),
        ])),
        if (spec.products.isNotEmpty || spec.services.isNotEmpty) ...[
          const SizedBox(height: 10),
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Produits & services', style: SonaGlass.display(size: 13)),
            const SizedBox(height: 6),
            for (final p in spec.products)
              Padding(padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Badge(p['status']?.toString() ?? '—', SonaGlass.blue),
                  const SizedBox(width: 7),
                  Expanded(child: Text('${p['name']} — ${p['description'] ?? ''}',
                      style: SonaGlass.body(size: 11.5, c: SonaGlass.ink, h: 1.4))),
                ])),
            for (final s in spec.services)
              Padding(padding: const EdgeInsets.only(bottom: 3),
                child: Text('• $s', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
          ])),
        ],
        if (spec.institutional.isNotEmpty) ...[
          const SizedBox(height: 10),
          GlassCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Présentation institutionnelle', style: SonaGlass.display(size: 13)),
            const SizedBox(height: 6),
            Text(spec.institutional, style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.5)),
          ])),
        ],
        if (spec.funding.isNotEmpty) ...[
          const SizedBox(height: 10),
          GlassCard(tint: SonaGlass.gold, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Dossier de financement', style: SonaGlass.display(size: 13)),
            const SizedBox(height: 6),
            Text(spec.funding['summary']?.toString() ?? '', style: SonaGlass.body(size: 12, c: SonaGlass.ink, h: 1.45)),
            const SizedBox(height: 8),
            for (final u in (spec.funding['use_of_funds'] is List ? spec.funding['use_of_funds'] as List : const []).whereType<Map>())
              Padding(padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [
                  const Icon(Icons.arrow_right_rounded, size: 15, color: SonaGlass.gold),
                  Expanded(child: Text(u['label']?.toString() ?? '', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
                  Text(u['amount']?.toString() ?? u['pct']?.toString() ?? '[À COMPLÉTER]',
                      style: SonaGlass.label(size: 11, c: SonaGlass.deep, w: FontWeight.w800)),
                ])),
            if ((spec.funding['impact']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Impact : ${spec.funding['impact']}', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
            ],
            if ((spec.funding['eligibility']?.toString() ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 4),
                child: Text('Éligibilité : ${spec.funding['eligibility']}', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink))),
          ])),
        ],
      ],
    ]);
  }
}
