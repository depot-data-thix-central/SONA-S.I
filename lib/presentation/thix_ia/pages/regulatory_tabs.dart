// Les 6 espaces du Regulatory Intelligence Center (charte violette).
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sona_violet.dart';
import '../models/project_analysis.dart';
import '../models/project_memory.dart';
import '../models/regulatory_spec.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/regulatory_service.dart';

Color sevColor(String s) => switch (s) {
  'high' => SonaViolet.danger, 'medium' => SonaViolet.warn, _ => SonaViolet.primary,
};
(String, Color) kindMeta(String k) => switch (k) {
  'fact' => ('Sourcé', SonaViolet.success),
  'hypothesis' => ('À confirmer', SonaViolet.warn),
  'missing' => ('Non documenté', SonaViolet.danger),
  _ => ('Note', SonaViolet.soft),
};
(String, Color) statusMeta(String s) => switch (s) {
  'todo' => ('À faire', SonaViolet.soft),
  'doing' => ('En cours', SonaViolet.primary),
  'done' => ('Fait', SonaViolet.success),
  _ => ('Annulée', SonaViolet.soft),
};
String fmtD(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy').format(d);

bool isOfficialDomain(String url) {
  final h = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return h.contains('.gov') || h.contains('.gouv') || h.contains('.go.') ||
      h.contains('journalofficiel') || h.contains('leganet') || h.contains('ohada');
}
bool isLegalFact(ProjectFact f) =>
    f.type == 'legal' || f.content.toLowerCase().contains('loi') || f.content.toLowerCase().contains('réglementation');

Future<void> openUrl(String s) async {
  final u = Uri.tryParse(s);
  if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
    try { await launchUrl(u, mode: LaunchMode.externalApplication); return; } catch (_) {}
  }
  await Clipboard.setData(ClipboardData(text: s));
}

MarkdownStyleSheet mdViolet() => MarkdownStyleSheet(
  p: SonaViolet.body(size: 12.5, c: SonaViolet.ink, h: 1.5),
  h1: SonaViolet.display(size: 16), h2: SonaViolet.display(size: 14.5), h3: SonaViolet.display(size: 13),
  strong: SonaViolet.body(size: 12.5, c: SonaViolet.ink, w: FontWeight.w800),
  a: SonaViolet.body(size: 12.5, c: SonaViolet.primary, w: FontWeight.w700),
  listBullet: SonaViolet.body(size: 12.5, c: SonaViolet.primary),
  tableHead: SonaViolet.label(size: 11, c: SonaViolet.primary),
  tableBody: SonaViolet.body(size: 11.5, c: SonaViolet.ink),
  tableBorder: TableBorder.all(color: SonaViolet.line),
  tableCellsPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4));

// ═══════════ 1. COCKPIT ═══════════
class RegCockpitTab extends ConsumerWidget {
  const RegCockpitTab({super.key, required this.ctrl});
  final RegulatoryController ctrl;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(regulatoryProvider);
    final scan = RegScan.tryFrom(st.latestScan?.resultJson);
    final records = st.records;
    final now = DateTime.now();
    final expiring = records.where((r) => r.daysLeft != null && r.daysLeft! <= 30).toList();
    final alerts = <(String, Color, IconData)>[
      if (scan != null) for (final t in scan.tasks.where((t) => t.isOverdue))
        ('Tâche en retard : ${t.title}', SonaViolet.danger, Icons.event_busy_rounded),
      for (final r in expiring)
        (r.daysLeft! < 0 ? 'Expiré : ${r.name}' : 'Renouvellement ${r.name} (J-${r.daysLeft})',
            r.daysLeft! < 0 ? SonaViolet.danger : SonaViolet.warn, Icons.workspace_premium_rounded),
      if (scan?.monitors.isNotEmpty ?? false)
        for (final c in scan!.monitors.first.changes.where((c) => c.impact == 'high'))
          ('Changement réglementaire : ${c.title}', SonaViolet.warn, Icons.campaign_rounded),
      if (scan?.risk != null && scan!.risk!.score < 50)
        ('Score conformité faible : ${scan.risk!.score}/100', SonaViolet.danger, Icons.shield_rounded),
    ];
    final deadlines = <(DateTime, String, Color)>[
      if (scan != null) for (final t in scan.tasks)
        if (t.due != null && t.status != 'done' && t.status != 'cancelled')
          (t.due!, t.title, t.isOverdue ? SonaViolet.danger : SonaViolet.primary),
      for (final r in records) if (r.expiresAt != null)
        (r.expiresAt!, 'Renouveler : ${r.name}', (r.daysLeft ?? 99) < 0 ? SonaViolet.danger : SonaViolet.warn),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    return vPage([
      Row(children: [
        Expanded(child: VStat(value: '${scan?.obligations.length ?? 0}', label: 'Obligations', color: SonaViolet.primary)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '${scan?.tasks.where((t) => t.status != 'done' && t.status != 'cancelled').length ?? 0}',
            label: 'Tâches ouvertes', color: SonaViolet.warn)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '${records.length}', label: 'Registre', color: SonaViolet.success)),
        const SizedBox(width: 8),
        Expanded(child: VStat(value: '${alerts.length}', label: 'Alertes', color: alerts.isEmpty ? SonaViolet.soft : SonaViolet.danger)),
      ]),
      const SizedBox(height: 12),
      if (scan == null)
        VEmpty(icon: Icons.gavel_rounded, title: 'Aucun scan réglementaire',
          subtitle: 'Lancez un scan (juridiction + secteur + activité) pour obtenir obligations, sources officielles et plan d’action.',
          actionLabel: 'Scanner', onAction: () => DefaultTabController.of(context).animateTo(1))
      else ...[
        VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(st.latestScan?.title ?? 'Scan', style: SonaViolet.display(size: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (scan.risk != null) VBadge('${scan.risk!.score}/100',
                scan.risk!.score >= 70 ? SonaViolet.success : scan.risk!.score >= 45 ? SonaViolet.warn : SonaViolet.danger),
          ]),
          const SizedBox(height: 4),
          Text(scan.summary, maxLines: 3, overflow: TextOverflow.ellipsis, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            VChip(icon: Icons.checklist_rounded, label: 'Plan (${scan.tasks.length})', onTap: () => DefaultTabController.of(context).animateTo(2)),
            VChip(icon: Icons.shield_rounded, label: 'Risques', onTap: () => DefaultTabController.of(context).animateTo(3)),
            VChip(icon: Icons.radar_rounded, label: 'Veille', onTap: () => DefaultTabController.of(context).animateTo(5)),
          ]),
        ])),
        if (alerts.isNotEmpty) ...[
          const SizedBox(height: 12),
          VSection(icon: Icons.notifications_active_rounded, title: 'Alertes (${alerts.length})'),
          const SizedBox(height: 8),
          for (final (msg, color, icon) in alerts.take(8))
            Container(margin: const EdgeInsets.only(bottom: 6),
              child: VCard(padding: const EdgeInsets.all(10), tint: color,
                child: Row(children: [
                  Icon(icon, size: 15, color: color), const SizedBox(width: 8),
                  Expanded(child: Text(msg, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: SonaViolet.body(size: 11.5, c: SonaViolet.ink))),
                ]))),
        ],
        if (deadlines.isNotEmpty) ...[
          const SizedBox(height: 12),
          VSection(icon: Icons.event_rounded, title: 'Échéancier'),
          const SizedBox(height: 8),
          for (final (d, title, color) in deadlines.take(10))
            Container(margin: const EdgeInsets.only(bottom: 6),
              child: VCard(padding: const EdgeInsets.all(10),
                child: Row(children: [
                  VBadge(fmtD(d), color), const SizedBox(width: 8),
                  Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: SonaViolet.body(size: 11.5, c: SonaViolet.ink))),
                  Text(d.isBefore(now) ? 'dépassée' : 'J-${d.difference(now).inDays}',
                      style: SonaViolet.label(size: 10, c: color)),
                ]))),
        ],
        const SizedBox(height: 12),
        VSection(icon: Icons.history_rounded, title: 'Scans (${st.scans.length})'),
        const SizedBox(height: 8),
        for (final a in st.scans.take(6))
          Container(margin: const EdgeInsets.only(bottom: 6),
            child: VCard(padding: const EdgeInsets.all(10),
              child: Row(children: [
                const Icon(Icons.gavel_rounded, size: 15, color: SonaViolet.primary), const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title ?? 'Scan', maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaViolet.display(size: 12)),
                  Text(a.createdAt == null ? '' : fmtD(a.createdAt), style: SonaViolet.body(size: 9.5)),
                ])),
                VBadge(a.isRunning ? 'En cours' : a.isFailed ? 'Échec'
                    : a.status == AnalysisStatus.cancelled ? 'Annulé' : 'Terminé',
                    a.isRunning ? SonaViolet.primary : a.isFailed ? SonaViolet.danger
                    : a.status == AnalysisStatus.cancelled ? SonaViolet.soft : SonaViolet.success),
              ]))),
      ],
    ]);
  }
}

// ═══════════ 2. RECHERCHE ═══════════
class RegResearchTab extends ConsumerWidget {
  const RegResearchTab({super.key, required this.ctrl, required this.projectCode, required this.toast,
    required this.jurisdictions, required this.sectors, required this.jurisdiction, required this.sector,
    required this.activity, required this.onJurisdiction, required this.onSector, required this.onLegacy});
  final RegulatoryController ctrl; final String projectCode;
  final void Function(String, {bool error}) toast;
  final Map<String, String> jurisdictions; final List<String> sectors;
  final String jurisdiction, sector; final TextEditingController activity;
  final ValueChanged<String?> onJurisdiction, onSector;
  final Future<void> Function() onLegacy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(regulatoryProvider);
    final scan = RegScan.tryFrom(st.latestScan?.resultJson);
    final all = ref.watch(analysesProvider).value ?? const <ProjectAnalysis>[];
    final legacy = all.where((a) => a.type == 'legal').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    final facts = ref.watch(projectFactsProvider).where(isLegalFact).toList();

    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Legal Research & Official Sources', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Scan sourcé : obligations, licences, fiscalité, autorités compétentes. '
            'Sources officielles prioritaires — badge « officiel* » = heuristique de domaine.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: VDropdown(label: 'Juridiction', value: jurisdiction,
              items: jurisdictions.keys.toList(), labelOf: (k) => jurisdictions[k] ?? k, onChanged: onJurisdiction)),
          const SizedBox(width: 8),
          Expanded(child: VDropdown(label: 'Secteur', value: sector, items: sectors, onChanged: onSector)),
        ]),
        const SizedBox(height: 10),
        VField(controller: activity, label: 'Décrivez votre activité (recommandé)', maxLines: 3,
            hint: 'Ex. Transformation et vente de jus de fruits pasteurisés à Kinshasa…'),
        const SizedBox(height: 10),
        VButton(label: 'Scanner la réglementation', icon: Icons.verified_user_rounded, expanded: true,
            onTap: ctrl.isBusy ? null : () => ctrl.startScan(jurisdiction: jurisdiction, sector: sector, activity: activity.text.trim())),
        const SizedBox(height: 8),
        VButton(label: 'Analyse juridique classique (legacy)', icon: Icons.balance_rounded, primary: false, expanded: true,
            onTap: ctrl.isBusy ? null : () => onLegacy()),
      ])),
      const SizedBox(height: 12),
      if (scan != null) ...[
        VSection(icon: Icons.link_rounded, title: 'Sources (${scan.sources.length})'),
        const SizedBox(height: 8),
        for (final s in scan.sources)
          Container(margin: const EdgeInsets.only(bottom: 6),
            child: VCard(padding: const EdgeInsets.all(10), onTap: () => openUrl(s.url),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VBadge(s.official ? 'Officiel*' : s.type, s.official ? SonaViolet.success : SonaViolet.primary),
                  const SizedBox(width: 6),
                  VBadge('${(s.reliability * 100).round()} %', SonaViolet.soft),
                  const Spacer(),
                  const Icon(Icons.open_in_new_rounded, size: 13, color: SonaViolet.primary),
                ]),
                const SizedBox(height: 5),
                Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SonaViolet.display(size: 12)),
                Text('${s.publisher}${s.jurisdiction.isNotEmpty ? ' · ${s.jurisdiction}' : ''}', style: SonaViolet.body(size: 10)),
                Text('Publié : ${fmtD(s.publishedAt)} · Consulté : ${fmtD(s.accessedAt)}'
                    '${s.effectiveDate != null ? ' · Entrée en vigueur : ${fmtD(s.effectiveDate)}' : ''}',
                    style: SonaViolet.body(size: 9.5)),
              ]))),
        const SizedBox(height: 12),
        VSection(icon: Icons.list_alt_rounded, title: 'Obligations (${scan.obligations.length})'),
        const SizedBox(height: 8),
        for (final o in scan.obligations)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                VBadge(o.category, SonaViolet.primary), const SizedBox(width: 6),
                VBadge(kindMeta(o.kind).$1, kindMeta(o.kind).$2), const SizedBox(width: 6),
                VBadge(o.severity, sevColor(o.severity)),
              ]),
              const SizedBox(height: 6),
              Text(o.title, style: SonaViolet.display(size: 13)),
              if (o.authority.isNotEmpty)
                Text('Autorité : ${o.authority}', style: SonaViolet.label(size: 10.5, c: SonaViolet.primary)),
              const SizedBox(height: 4),
              Text(o.description, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
              if (o.deadlineText.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 4),
                  child: Text('Échéance : ${o.deadlineText}', style: SonaViolet.body(size: 10.5, c: SonaViolet.warn))),
              if (o.evidence.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 5, children: [
                    for (final e in o.evidence)
                      VChip(icon: Icons.link_rounded, label: e,
                          onTap: () { final s = scan.sourceById(e); if (s != null) openUrl(s.url); }),
                  ])),
            ]))),
        if (scan.gaps.isNotEmpty) ...[
          const SizedBox(height: 6),
          VSection(icon: Icons.help_outline_rounded, title: 'Zones à confirmer'),
          const SizedBox(height: 6),
          VCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final g in scan.gaps)
              Padding(padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $g', style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)))])),
        ],
      ],
      // ── Legacy préservé ──
      if (legacy.isNotEmpty) ...[
        const SizedBox(height: 14),
        VSection(icon: Icons.history_rounded, title: 'Analyses juridiques (legacy · ${legacy.length})'),
        const SizedBox(height: 8),
        for (final a in legacy.take(4)) _LegacyLegalCard(analysis: a, toast: toast, onRetry: onLegacy),
      ],
      if (facts.isNotEmpty) ...[
        const SizedBox(height: 14),
        VSection(icon: Icons.menu_book_rounded, title: 'Textes de référence du projet (${facts.length})'),
        const SizedBox(height: 8),
        for (final f in facts.take(8))
          Container(margin: const EdgeInsets.only(bottom: 6),
            child: VCard(padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VBadge(f.sourceUrl != null && isOfficialDomain(f.sourceUrl!) ? 'Source officielle*' : 'Référence',
                      f.sourceUrl != null && isOfficialDomain(f.sourceUrl!) ? SonaViolet.success : SonaViolet.primary),
                  const Spacer(),
                  Text('${(f.confidence * 100).round()} %', style: SonaViolet.label(size: 10)),
                ]),
                const SizedBox(height: 5),
                Text(f.content, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
                if ((f.sourceUrl ?? f.sourceName ?? '').isNotEmpty)
                  Align(alignment: Alignment.centerLeft,
                    child: VChip(icon: Icons.link_rounded,
                      label: f.sourceName?.isNotEmpty == true ? f.sourceName! : (f.sourceUrl ?? ''),
                      onTap: () => openUrl(f.sourceUrl ?? f.sourceName ?? ''))),
              ]))),
      ],
      const SizedBox(height: 14),
      VCard(padding: const EdgeInsets.all(12), tint: SonaViolet.soft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Méthode & limites', style: SonaViolet.label(size: 11, c: SonaViolet.primary)),
          const SizedBox(height: 5),
          Text('• Sources officielles prioritaires ; « officiel* » est une heuristique, pas une certification.\n'
              '• Les textes évoluent — revérifiez avant toute décision (onglet Veille).\n'
              '• Obligations « À confirmer / Non documenté » : ne pas considérer comme acquises.\n'
              '• Ceci n’est pas un avis juridique personnalisé.',
              style: SonaViolet.body(size: 10.5, c: SonaViolet.ink)),
        ])),
    ]);
  }
}

class _LegacyLegalCard extends ConsumerStatefulWidget {
  const _LegacyLegalCard({required this.analysis, required this.toast, required this.onRetry});
  final ProjectAnalysis analysis; final void Function(String, {bool error}) toast;
  final Future<void> Function() onRetry;
  @override
  ConsumerState<_LegacyLegalCard> createState() => _LegacyLegalCardState();
}

class _LegacyLegalCardState extends ConsumerState<_LegacyLegalCard> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final content = a.resultJson?['content']?.toString() ?? a.summary ?? '';
    final (label, color) = switch (a.status) {
      AnalysisStatus.completed => ('Terminé', SonaViolet.success),
      AnalysisStatus.running || AnalysisStatus.queued => ('En cours', SonaViolet.primary),
      AnalysisStatus.failed => ('Échec', SonaViolet.danger),
      AnalysisStatus.cancelled => ('Annulée', SonaViolet.soft),
    };
    return Container(margin: const EdgeInsets.only(bottom: 8),
      child: VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(a.title ?? 'Analyse réglementaire', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaViolet.display(size: 12.5))),
          VBadge(label, color),
        ]),
        if (a.createdAt != null)
          Text('Consultation : ${fmtD(a.completedAt ?? a.createdAt)}', style: SonaViolet.body(size: 9.5)),
        const SizedBox(height: 6),
        if (a.isRunning)
          Row(children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: SonaViolet.primary)),
            const SizedBox(width: 8),
            Expanded(child: Text('Vérification en cours…', style: SonaViolet.body(size: 11.5))),
            VChip(icon: Icons.close_rounded, label: 'Annuler', onTap: () async {
              try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); }
              catch (e) { widget.toast('$e', error: true); }
            }),
          ])
        else ...[
          _open
            ? MarkdownBody(data: content, selectable: true, shrinkWrap: true, styleSheet: mdViolet(),
                onTapLink: (_, href, __) { if (href != null) openUrl(href); })
            : Text(content.isEmpty ? 'Aucun résultat.' : content, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
          if (a.sources.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 5, runSpacing: 5, children: [
                for (final s in a.sources.take(6))
                  VChip(icon: isOfficialDomain(s) ? Icons.verified_rounded : Icons.link_rounded,
                      label: Uri.tryParse(s)?.host ?? s, onTap: () => openUrl(s)),
              ])),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (content.isNotEmpty)
              VChip(icon: _open ? Icons.unfold_less_rounded : Icons.unfold_more_rounded,
                  label: _open ? 'Réduire' : 'Lire', onTap: () => setState(() => _open = !_open)),
            VChip(icon: Icons.copy_rounded, label: 'Copier', onTap: () {
              Clipboard.setData(ClipboardData(text: content)); widget.toast('Copié.');
            }),
            if (a.isFailed || a.status == AnalysisStatus.cancelled)
              VChip(icon: Icons.replay_rounded, label: 'Réessayer', onDark: true, onTap: () => widget.onRetry()),
            VChip(icon: Icons.delete_outline_rounded, label: 'Supprimer', onTap: () async {
              try { await ref.read(analysesProvider.notifier).deleteAnalysis(a.id); widget.toast('Supprimée.'); }
              catch (e) { widget.toast('$e', error: true); }
            }),
          ]),
        ],
      ])));
  }
}

// ═══════════ 3. PLAN D'ACTION ═══════════
class RegPlanTab extends ConsumerStatefulWidget {
  const RegPlanTab({super.key, required this.ctrl, required this.toast});
  final RegulatoryController ctrl; final void Function(String, {bool error}) toast;
  @override
  ConsumerState<RegPlanTab> createState() => _RegPlanTabState();
}

class _RegPlanTabState extends ConsumerState<RegPlanTab> {
  String _filter = 'all';
  @override
  Widget build(BuildContext context) {
    final row = ref.watch(regulatoryProvider).latestScan;
    final scan = RegScan.tryFrom(row?.resultJson);
    final tasks = scan?.tasks ?? const <RegTask>[];
    final shown = tasks.where((t) => switch (_filter) {
      'todo' => t.status == 'todo', 'doing' => t.status == 'doing',
      'done' => t.status == 'done', 'overdue' => t.isOverdue, _ => true,
    }).toList();
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Compliance Action Plan', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Chaque obligation devient une tâche : démarche, autorité compétente, documents, statut, échéance.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: VButton(label: 'Compléter depuis obligations', icon: Icons.auto_awesome_rounded, expanded: true,
              onTap: widget.ctrl.isBusy || row == null || scan == null ? null : () => widget.ctrl.regenerateTasks(row))),
          const SizedBox(width: 8),
          Expanded(child: VButton(label: 'Tâche manuelle', icon: Icons.add_rounded, primary: false, expanded: true,
              onTap: widget.ctrl.isBusy || row == null ? null : () => _addSheet(row!))),
        ]),
      ])),
      const SizedBox(height: 10),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final (k, l) in [('all', 'Toutes ${tasks.length}'), ('todo', 'À faire'), ('doing', 'En cours'),
          ('done', 'Faites'), ('overdue', 'En retard ${scan?.overdue ?? 0}')])
          Padding(padding: const EdgeInsets.only(right: 6),
            child: VChip(icon: Icons.filter_alt_rounded, label: l, onDark: _filter == k,
                onTap: () => setState(() => _filter = k))),
      ])),
      const SizedBox(height: 10),
      if (scan == null)
        VEmpty(icon: Icons.checklist_rounded, title: 'Aucun plan',
          subtitle: 'Lancez d’abord un scan réglementaire (onglet Recherche).',
          actionLabel: 'Scanner', onAction: () => DefaultTabController.of(context).animateTo(1))
      else if (shown.isEmpty)
        VCard(child: Text('Aucune tâche pour ce filtre.', style: SonaViolet.body(size: 12)))
      else
        for (final t in shown)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(tint: t.isOverdue ? SonaViolet.danger : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VBadge(statusMeta(t.status).$1, statusMeta(t.status).$2),
                  const SizedBox(width: 6),
                  VBadge(t.priority, sevColor(t.priority)),
                  const Spacer(),
                  if (t.due != null)
                    VBadge('${t.isOverdue ? "⚠ " : ""}${fmtD(t.due)}',
                        t.isOverdue ? SonaViolet.danger : SonaViolet.primary),
                ]),
                const SizedBox(height: 6),
                Text(t.title, style: SonaViolet.display(size: 13)),
                if (t.authority.isNotEmpty)
                  Text('Autorité : ${t.authority}', style: SonaViolet.label(size: 10.5, c: SonaViolet.primary)),
                if (t.documents.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  for (var i = 0; i < t.documents.length; i++)
                    InkWell(onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.toggleDoc(row!, t.id, i),
                      child: Padding(padding: const EdgeInsets.only(bottom: 3),
                        child: Row(children: [
                          Icon(t.documents[i].done ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                              size: 16, color: t.documents[i].done ? SonaViolet.success : SonaViolet.soft),
                          const SizedBox(width: 6),
                          Expanded(child: Text(t.documents[i].label,
                              style: SonaViolet.body(size: 11, c: SonaViolet.ink,
                                  w: t.documents[i].done ? FontWeight.w400 : FontWeight.w600))),
                        ]))),
                ],
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (s, l) in [('todo', 'À faire'), ('doing', 'En cours'), ('done', 'Fait')])
                    if (t.status != s)
                      VChip(icon: Icons.swap_horiz_rounded, label: l,
                          onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.setTaskStatus(row!, t.id, s)),
                  VChip(icon: Icons.event_rounded, label: t.due == null ? 'Échéance' : 'Modifier',
                      onTap: widget.ctrl.isBusy ? null : () async {
                        final d = await showDatePicker(context: context,
                          initialDate: t.due ?? DateTime.now().add(const Duration(days: 14)),
                          firstDate: DateTime(2024), lastDate: DateTime(2100));
                        if (d != null) await widget.ctrl.setTaskDue(row!, t.id, d);
                      }),
                  if (t.due != null)
                    VChip(icon: Icons.event_busy_rounded, label: 'Retirer',
                        onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.setTaskDue(row!, t.id, null)),
                  VChip(icon: Icons.delete_outline_rounded, label: 'Suppr.',
                      onTap: widget.ctrl.isBusy ? null : () => widget.ctrl.deleteTask(row!, t.id)),
                ]),
              ]))),
    ]);
  }

  Future<void> _addSheet(ProjectAnalysis row) async {
    final title = TextEditingController(); final authority = TextEditingController();
    DateTime? due;
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => StatefulBuilder(builder: (c, setS) => Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Nouvelle tâche de conformité', style: SonaViolet.display(size: 15)),
          const SizedBox(height: 10),
          VField(controller: title, label: 'Démarche / tâche'),
          const SizedBox(height: 8),
          VField(controller: authority, label: 'Autorité compétente'),
          const SizedBox(height: 8),
          VChip(icon: Icons.event_rounded, label: due == null ? 'Choisir une échéance' : fmtD(due),
              onTap: () async {
                final d = await showDatePicker(context: c, initialDate: DateTime.now().add(const Duration(days: 14)),
                  firstDate: DateTime(2024), lastDate: DateTime(2100));
                if (d != null) setS(() => due = d);
              }),
          const SizedBox(height: 12),
          VButton(label: 'Ajouter', icon: Icons.check_rounded, expanded: true,
              onTap: () => Navigator.pop(c, title.text.trim().isNotEmpty)),
        ]))));
    if (ok == true) {
      await widget.ctrl.addTask(row, title: title.text.trim(), authority: authority.text.trim(), due: due);
    }
    title.dispose(); authority.dispose();
  }
}

// ═══════════ 4. RISQUES ═══════════
class RegRiskTab extends ConsumerWidget {
  const RegRiskTab({super.key, required this.ctrl});
  final RegulatoryController ctrl;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(regulatoryProvider).latestScan;
    final scan = RegScan.tryFrom(row?.resultJson);
    final risk = scan?.risk;
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Regulatory Risk Assessment', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Risques, obligations manquantes, zones d’incertitude et priorités de mise en conformité. '
            'Le score reflète tâches en retard, licences expirées et obligations non documentées.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        VButton(label: risk == null ? 'Évaluer les risques' : 'Relancer l’évaluation',
            icon: Icons.shield_rounded, expanded: true,
            onTap: ctrl.isBusy || row == null || scan == null ? null : () => ctrl.runRisk(row)),
      ])),
      const SizedBox(height: 12),
      if (scan == null)
        VEmpty(icon: Icons.shield_outlined, title: 'Aucune évaluation',
          subtitle: 'Lancez un scan puis l’évaluation des risques.',
          actionLabel: 'Scanner', onAction: () => DefaultTabController.of(context).animateTo(1))
      else if (risk == null)
        VCard(child: Text('Pas encore d’évaluation — cliquez sur « Évaluer les risques ».', style: SonaViolet.body(size: 12)))
      else ...[
        VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Score de conformité', style: SonaViolet.display(size: 13))),
            Text('${risk.score}/100', style: SonaViolet.display(size: 20,
                c: risk.score >= 70 ? SonaViolet.success : risk.score >= 45 ? SonaViolet.warn : SonaViolet.danger)),
          ]),
          const SizedBox(height: 8),
          VProgress(value: risk.score / 100, height: 8,
              color: risk.score >= 70 ? SonaViolet.success : risk.score >= 45 ? SonaViolet.warn : SonaViolet.danger),
          const SizedBox(height: 4),
          Text('Évalué le ${fmtD(risk.at)} — indicatif, pas une certification.', style: SonaViolet.body(size: 9.5)),
        ])),
        const SizedBox(height: 10),
        for (final r in risk.risks)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(tint: r.severity == 'high' ? SonaViolet.danger : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VBadge(r.severity, sevColor(r.severity)), const SizedBox(width: 6),
                  VBadge('probabilité ${r.likelihood}', SonaViolet.soft),
                  const SizedBox(width: 8),
                  Expanded(child: Text(r.title, style: SonaViolet.display(size: 12.5))),
                ]),
                const SizedBox(height: 4),
                Text(r.detail, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
                if (r.impact.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 3),
                    child: Text('Impact : ${r.impact}', style: SonaViolet.body(size: 10.5, c: SonaViolet.warn))),
                if (r.mitigation.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 3),
                    child: Text('→ ${r.mitigation}', style: SonaViolet.label(size: 10.5, c: SonaViolet.primary))),
              ]))),
        for (final (title, items, icon) in [
          ('Obligations manquantes', risk.missing, Icons.report_gmailerrorred_rounded),
          ('Zones d’incertitude', risk.uncertainties, Icons.help_outline_rounded),
          ('Priorités de mise en conformité', risk.priorities, Icons.flag_rounded),
        ])
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            VSection(icon: icon, title: '$title (${items.length})'),
            const SizedBox(height: 6),
            VCard(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final x in items)
                Padding(padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $x', style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)))])),
          ],
      ],
    ]);
  }
}

// ═══════════ 5. REGISTRE ═══════════
class RegRecordsTab extends ConsumerWidget {
  const RegRecordsTab({super.key, required this.ctrl, required this.projectCode, required this.toast});
  final RegulatoryController ctrl; final String projectCode;
  final void Function(String, {bool error}) toast;

  static const _types = ['license', 'certificate', 'authorization', 'proof', 'other'];
  static String _typeLabel(String t) => switch (t) {
    'license' => 'Licence', 'certificate' => 'Certificat', 'authorization' => 'Autorisation',
    'proof' => 'Preuve de conformité', _ => 'Autre',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(regulatoryProvider).records;
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Legal Documents & Compliance Records', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Licences, certificats, autorisations, preuves — avec dates de renouvellement et fichiers joints.',
            style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        VButton(label: 'Ajouter un document', icon: Icons.add_rounded, expanded: true,
            onTap: ctrl.isBusy ? null : () => _editSheet(context, null)),
      ])),
      const SizedBox(height: 12),
      if (records.isEmpty)
        VEmpty(icon: Icons.folder_open_rounded, title: 'Registre vide',
          subtitle: 'Centralisez vos licences et preuves de conformité pour suivre les renouvellements.',
          actionLabel: 'Ajouter', onAction: () => _editSheet(context, null))
      else
        for (final r in records)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(tint: (r.daysLeft ?? 99) < 0 ? SonaViolet.danger : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  VBadge(_typeLabel(r.type), SonaViolet.primary), const SizedBox(width: 6),
                  if (r.daysLeft != null)
                    VBadge(r.daysLeft! < 0 ? 'EXPIRÉ' : r.daysLeft! <= 30 ? 'J-${r.daysLeft}' : 'Valide',
                        r.daysLeft! < 0 ? SonaViolet.danger : r.daysLeft! <= 30 ? SonaViolet.warn : SonaViolet.success),
                  const Spacer(),
                  if (r.filePath.isNotEmpty)
                    const Icon(Icons.attach_file_rounded, size: 14, color: SonaViolet.primary),
                ]),
                const SizedBox(height: 6),
                Text(r.name, style: SonaViolet.display(size: 13)),
                Text([
                  if (r.issuer.isNotEmpty) r.issuer,
                  if (r.number.isNotEmpty) 'N° ${r.number}',
                ].join(' · '), style: SonaViolet.body(size: 10.5)),
                Text('Émis : ${fmtD(r.issuedAt)} · Expire : ${fmtD(r.expiresAt)}', style: SonaViolet.body(size: 10)),
                if (r.notes.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 3),
                    child: Text(r.notes, style: SonaViolet.body(size: 10.5, c: SonaViolet.ink))),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  VChip(icon: Icons.edit_rounded, label: 'Modifier / Renouveler',
                      onTap: ctrl.isBusy ? null : () => _editSheet(context, r)),
                  if (r.filePath.isNotEmpty)
                    VChip(icon: Icons.open_in_new_rounded, label: 'Ouvrir la preuve', onTap: () async {
                      try {
                        final url = await ref.read(supabaseClientProvider).storage
                            .from('thix-documents').createSignedUrl(r.filePath, 3600);
                        await openUrl(url);
                      } catch (e) { toast('$e', error: true); }
                    }),
                  VChip(icon: Icons.delete_outline_rounded, label: 'Supprimer',
                      onTap: ctrl.isBusy ? null : () => ctrl.deleteRecord(r.id)),
                ]),
              ]))),
    ]);
  }

  Future<void> _editSheet(BuildContext context, RegRecord? existing) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final issuer = TextEditingController(text: existing?.issuer ?? '');
    final number = TextEditingController(text: existing?.number ?? '');
    final notes = TextEditingController(text: existing?.notes ?? '');
    String type = existing?.type ?? 'license';
    DateTime? issued = existing?.issuedAt, expires = existing?.expiresAt;
    String filePath = existing?.filePath ?? '';
    bool uploading = false;
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => StatefulBuilder(builder: (c, setS) => Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(existing == null ? 'Nouveau document' : 'Modifier / Renouveler', style: SonaViolet.display(size: 15)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final t in _types)
              VChip(icon: Icons.label_rounded, label: _typeLabel(t), onDark: type == t, onTap: () => setS(() => type = t)),
          ]),
          const SizedBox(height: 10),
          VField(controller: name, label: 'Nom (ex. Licence d’exploitation)'),
          const SizedBox(height: 8),
          VField(controller: issuer, label: 'Autorité émettrice'),
          const SizedBox(height: 8),
          VField(controller: number, label: 'Numéro / référence'),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            VChip(icon: Icons.event_rounded, label: 'Émis : ${fmtD(issued)}', onTap: () async {
              final d = await showDatePicker(context: c, initialDate: issued ?? DateTime.now(),
                firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (d != null) setS(() => issued = d);
            }),
            VChip(icon: Icons.event_repeat_rounded, label: 'Expire : ${fmtD(expires)}', onTap: () async {
              final d = await showDatePicker(context: c, initialDate: expires ?? DateTime.now().add(const Duration(days: 365)),
                firstDate: DateTime(2000), lastDate: DateTime(2100));
              if (d != null) setS(() => expires = d);
            }),
          ]),
          const SizedBox(height: 8),
          VField(controller: notes, label: 'Notes', maxLines: 2),
          const SizedBox(height: 8),
          VChip(icon: uploading ? Icons.hourglass_top_rounded : Icons.attach_file_rounded,
              label: uploading ? 'Upload…' : filePath.isEmpty ? 'Joindre une preuve (PDF/image)' : 'Preuve jointe ✓ (remplacer)',
              onTap: uploading ? null : () async {
                final pick = await FilePicker.platform.pickFiles(withData: true);
                final f = pick?.files.single;
                if (f == null || f.bytes == null) return;
                if (f.size > 10 * 1024 * 1024) { toast('Fichier > 10 Mo.', error: true); return; }
                setS(() => uploading = true);
                try {
                  final safe = f.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
                  final path = 'legal/$projectCode/${DateTime.now().millisecondsSinceEpoch}_$safe';
                  await Supabase.instance.client.storage.from('thix-documents').uploadBinary(path, f.bytes!);
                  setS(() => filePath = path);
                  toast('Preuve uploadée.');
                } catch (e) { toast('Upload impossible : $e', error: true); }
                finally { setS(() => uploading = false); }
              }),
          const SizedBox(height: 12),
          VButton(label: 'Enregistrer', icon: Icons.check_rounded, expanded: true,
              onTap: name.text.trim().isEmpty ? null : () => Navigator.pop(c, true)),
        ])))));
    if (ok == true) {
      await ctrl.saveRecord(RegRecord(
        id: existing?.id ?? 'R${DateTime.now().millisecondsSinceEpoch}',
        name: name.text.trim(), type: type, issuer: issuer.text.trim(), number: number.text.trim(),
        issuedAt: issued, expiresAt: expires, filePath: filePath, notes: notes.text.trim()),
        event: existing == null ? 'Document ajouté : ${name.text.trim()}' : 'Document mis à jour : ${name.text.trim()}');
    }
    name.dispose(); issuer.dispose(); number.dispose(); notes.dispose();
  }
}

// ═══════════ 6. VEILLE ═══════════
class RegMonitorTab extends ConsumerStatefulWidget {
  const RegMonitorTab({super.key, required this.ctrl});
  final RegulatoryController ctrl;
  @override
  ConsumerState<RegMonitorTab> createState() => _RegMonitorTabState();
}

class _RegMonitorTabState extends ConsumerState<RegMonitorTab> {
  int _days = 30;
  @override
  Widget build(BuildContext context) {
    final row = ref.watch(regulatoryProvider).latestScan;
    final scan = RegScan.tryFrom(row?.resultJson);
    final latest = (scan?.monitors.isNotEmpty ?? false) ? scan!.monitors.first : null;
    return vPage([
      VCard(tint: SonaViolet.primary, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Regulatory Monitoring', style: SonaViolet.display(size: 15)),
        const SizedBox(height: 4),
        Text('Suivi des changements législatifs et réglementaires. Un changement n’est signalé que s’il est '
            'étayé par une source récente — sinon « incertain ».', style: SonaViolet.body(size: 11.5)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, children: [
          for (final d in [7, 30, 90])
            VChip(icon: Icons.schedule_rounded, label: '$d jours', onDark: _days == d, onTap: () => setState(() => _days = d)),
        ]),
        const SizedBox(height: 10),
        VButton(label: 'Lancer la veille ($_days j)', icon: Icons.radar_rounded, expanded: true,
            onTap: widget.ctrl.isBusy || row == null || scan == null ? null : () => widget.ctrl.runMonitor(row, days: _days)),
      ])),
      const SizedBox(height: 12),
      if (scan == null)
        VEmpty(icon: Icons.radar_rounded, title: 'Aucune veille',
          subtitle: 'Lancez d’abord un scan (onglet Recherche), puis la veille compare les sources récentes.',
          actionLabel: 'Scanner', onAction: () => DefaultTabController.of(context).animateTo(1))
      else if (latest == null)
        VCard(child: Text('Pas encore de veille — lancez-en une.', style: SonaViolet.body(size: 12)))
      else ...[
        VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Veille du ${fmtD(latest.at)} (${latest.days} j)', style: SonaViolet.display(size: 13))),
            VBadge('${latest.changes.length} changement(s)', latest.changes.isEmpty ? SonaViolet.success : SonaViolet.warn),
          ]),
          if (latest.summary.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4),
              child: Text(latest.summary, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink))),
        ])),
        const SizedBox(height: 10),
        for (final c in latest.changes)
          Container(margin: const EdgeInsets.only(bottom: 8),
            child: VCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                VBadge(switch (c.type) { 'new' => 'NOUVEAU', 'amended' => 'MODIFIÉ', 'repealed' => 'ABROGÉ', _ => 'INCERTAIN' },
                    switch (c.type) { 'new' => SonaViolet.success, 'amended' => SonaViolet.warn,
                      'repealed' => SonaViolet.danger, _ => SonaViolet.soft }),
                const SizedBox(width: 6),
                VBadge('impact ${c.impact}', sevColor(c.impact)),
                if (c.effectiveDate != null) ...[const SizedBox(width: 6), VBadge('effet ${fmtD(c.effectiveDate)}', SonaViolet.primary)],
              ]),
              const SizedBox(height: 6),
              Text(c.title, style: SonaViolet.display(size: 12.5)),
              const SizedBox(height: 3),
              Text(c.summary, style: SonaViolet.body(size: 11.5, c: SonaViolet.ink)),
              if (c.url.isNotEmpty)
                Align(alignment: Alignment.centerLeft,
                  child: VChip(icon: Icons.open_in_new_rounded, label: 'Source', onTap: () => openUrl(c.url))),
            ]))),
        if (latest.newSources.isNotEmpty) ...[
          const SizedBox(height: 6),
          VSection(icon: Icons.verified_rounded, title: 'Nouvelles sources fiables'),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final u in latest.newSources)
              VChip(icon: Icons.link_rounded, label: Uri.tryParse(u)?.host ?? u, onTap: () => openUrl(u)),
          ]),
        ],
        if (scan.monitors.length > 1) ...[
          const SizedBox(height: 12),
          VSection(icon: Icons.history_rounded, title: 'Historique des veilles'),
          const SizedBox(height: 6),
          for (final m in scan.monitors.skip(1))
            Container(margin: const EdgeInsets.only(bottom: 6),
              child: VCard(padding: const EdgeInsets.all(10),
                child: Row(children: [
                  const Icon(Icons.radar_rounded, size: 14, color: SonaViolet.primary), const SizedBox(width: 8),
                  Expanded(child: Text('${fmtD(m.at)} · ${m.days} j', style: SonaViolet.body(size: 11, c: SonaViolet.ink))),
                  VBadge('${m.changes.length} chg.', m.changes.isEmpty ? SonaViolet.success : SonaViolet.warn),
                ]))),
        ],
      ],
    ]);
  }
}
