// lib/presentation/thix_ia/pages/legal_page.dart
// SONA S.I — Regulatory Intelligence Center v2 (charte violette).
// Fondations préservées : juridictions/secteurs, disclaimer exact, startLegalAnalysis,
// filtre faits legal/loi/réglementation, heuristique officiel, polling 8 s.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/sona_violet.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/regulatory_service.dart';
import 'regulatory_tabs.dart';

class LegalPage extends ConsumerStatefulWidget {
  const LegalPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends ConsumerState<LegalPage> {
  static const jurisdictions = <String, String>{
    'RDC': 'RDC — Congo-Kinshasa', 'RW': 'Rwanda', 'KE': 'Kenya', 'UG': 'Ouganda',
    'OHADA': 'OHADA (espace régional)', 'TZ': 'Tanzanie', 'BI': 'Burundi', 'CM': 'Cameroun',
    'SN': 'Sénégal', 'CI': "Côte d'Ivoire", 'NG': 'Nigeria', 'GH': 'Ghana', 'ZA': 'Afrique du Sud',
  };
  static const sectors = <String>[
    'General', 'AgriTech', 'Fintech', 'HealthTech', 'EdTech', 'E-commerce',
    'Restauration & Alimentation', 'Beauté & Cosmétique', 'Mode & Textile',
    'Transport & Logistique', 'Énergie', 'Immobilier', 'Services B2B',
    'Numérique & SaaS', 'Artisanat', 'Tourisme', 'Industrie & Transformation',
  ];
  static const disclaimer =
      "Cette analyse est fournie à titre informatif et ne constitue pas un avis juridique. "
      "Consultez un avocat agréé dans votre juridiction pour validation. "
      "Sources : Journal Officiel RDC, OHADA, ARCA.";

  String? _jurisdictionOverride, _sectorOverride;
  final activity = TextEditingController();
  Timer? _poll;
  List<ProjectAnalysis> _last = const [];
  late final RegulatoryController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = RegulatoryController(ref, widget.projectCode, toast);
    ctrl.busy.addListener(_onBusy);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      if (!mounted) return;
      syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  void _onBusy() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    ctrl.busy.removeListener(_onBusy); ctrl.busy.dispose();
    _poll?.cancel(); activity.dispose();
    super.dispose();
  }

  void syncPolling(List<ProjectAnalysis> list) {
    final running = list.any((a) => a.isRunning);
    if (running && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.read(analysesProvider.notifier).refresh();
      });
    } else if (!running && _poll != null) { _poll!.cancel(); _poll = null; }
  }

  void toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: SonaViolet.body(size: 12.5, c: Colors.white)),
        backgroundColor: error ? SonaViolet.danger : SonaViolet.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SonaViolet.rSm)),
        margin: const EdgeInsets.all(16)));
  }

  String get jurisdiction {
    final project = ref.read(activeProjectProvider).value;
    final country = project?.country ?? '';
    final inferred = jurisdictions.entries
        .where((e) => country.isNotEmpty && e.value.toLowerCase().contains(country.toLowerCase()))
        .map((e) => e.key).firstOrNull;
    return _jurisdictionOverride ?? inferred ?? 'RDC';
  }

  String get sector {
    final project = ref.read(activeProjectProvider).value;
    return _sectorOverride ??
        ((project?.sector.isNotEmpty ?? false) && sectors.contains(project!.sector) ? project.sector : 'General');
  }

  // Fondation legacy préservée à l'identique.
  Future<void> startLegal() async {
    final n = ref.read(analysesProvider.notifier);
    if (n.hasExistingAnalysis('legal')) { toast('Une analyse juridique existe déjà. Supprimez-la pour la relancer.'); return; }
    try {
      final a = activity.text.trim();
      await n.startLegalAnalysis(jurisdiction: jurisdiction, sector: sector, ideaDescription: a.isEmpty ? null : a);
      toast('Analyse juridique $jurisdiction lancée.');
    } catch (e) { toast('Échec du lancement : $e', error: true); }
  }

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(activeProjectProvider).value;
    final live = ref.watch(analysesProvider).value;
    if (live != null) _last = live;
    ref.listen(analysesProvider, (_, n) => syncPolling(n.value ?? const []));
    final busyLabel = ctrl.busy.value;

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        backgroundColor: SonaViolet.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
          toolbarHeight: 60, foregroundColor: SonaViolet.ink,
          flexibleSpace: Container(decoration: const BoxDecoration(
            color: Colors.white, border: Border(bottom: BorderSide(color: SonaViolet.line)))),
          titleSpacing: 4,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Regulatory Intelligence', style: SonaViolet.display(size: 16)),
            Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaViolet.body(size: 10.5)),
          ]),
          actions: [
            IconButton(icon: const Icon(Icons.refresh_rounded, size: 20, color: SonaViolet.primary),
              onPressed: () async {
                await ref.read(analysesProvider.notifier).refresh();
                await ref.read(projectMemoryProvider.notifier).refresh();
              }),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true, tabAlignment: TabAlignment.start,
            labelColor: SonaViolet.primary, unselectedLabelColor: SonaViolet.soft,
            indicatorColor: SonaViolet.primary, indicatorSize: TabBarIndicatorSize.label,
            labelStyle: SonaViolet.label(size: 12, w: FontWeight.w800),
            unselectedLabelStyle: SonaViolet.label(size: 12),
            tabs: const [
              Tab(text: 'Cockpit'), Tab(text: 'Recherche'), Tab(text: 'Plan'),
              Tab(text: 'Risques'), Tab(text: 'Registre'), Tab(text: 'Veille'),
            ]),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: SonaViolet.maxW),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: SonaViolet.warn.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(SonaViolet.rSm),
                  border: Border.all(color: SonaViolet.warn.withValues(alpha: 0.3))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.warning_amber_rounded, color: SonaViolet.warn, size: 16),
                  const SizedBox(width: 7),
                  Expanded(child: Text(disclaimer, style: SonaViolet.body(size: 10, c: SonaViolet.ink, h: 1.35))),
                ]))))),
          if (busyLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Center(child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SonaViolet.maxW),
                child: VCard(tint: SonaViolet.primary, padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    const SizedBox(width: 15, height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: SonaViolet.primary)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(busyLabel, style: SonaViolet.body(size: 12, c: SonaViolet.ink))),
                    VChip(icon: Icons.close_rounded, label: 'Annuler', onTap: ctrl.cancel),
                  ]))))),
          Expanded(child: TabBarView(children: [
            RegCockpitTab(ctrl: ctrl),
            RegResearchTab(
              ctrl: ctrl, projectCode: widget.projectCode, toast: toast,
              jurisdictions: jurisdictions, sectors: sectors,
              jurisdiction: jurisdiction, sector: sector, activity: activity,
              onJurisdiction: (v) => setState(() => _jurisdictionOverride = v),
              onSector: (v) => setState(() => _sectorOverride = v),
              onLegacy: startLegal,
            ),
            RegPlanTab(ctrl: ctrl, toast: toast),
            RegRiskTab(ctrl: ctrl),
            RegRecordsTab(ctrl: ctrl, projectCode: widget.projectCode, toast: toast),
            RegMonitorTab(ctrl: ctrl),
          ])),
        ]),
      ),
    );
  }
}
