// lib/presentation/thix_ia/pages/legal_page.dart
// NYIKA IA — Regulatory Intelligence Center, style de l'accueil.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../services/regulatory_service.dart';
import 'regulatory_tabs.dart';

const _bg = Color(0xFFFBFAFF);
const _ink = Color(0xFF221B35);
const _soft = Color(0xFF766F8A);
const _line = Color(0xFFEDEAF6);
const _iris = Color(0xFF6C4CF1);
const _amber = Color(0xFFE8833A);
const _coral = Color(0xFFFF6B6B);
const _maxW = 720.0;

TextStyle _ts(double size,
        {Color c = _ink, FontWeight w = FontWeight.w400, double? h}) =>
    TextStyle(fontSize: size, color: c, fontWeight: w, height: h);

class LegalPage extends ConsumerStatefulWidget {
  const LegalPage({super.key, required this.projectCode});

  final String projectCode;

  @override
  ConsumerState<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends ConsumerState<LegalPage> {
  // ── 54 pays africains + OHADA + Global (ISO-3166-1 alpha-2) ──
  static const jurisdictions = <String, String>{
    // International & régional
    'Global': 'Global — multi-juridictions',
    'OHADA': 'OHADA — espace régional (17 pays)',

    // Afrique du Nord (6)
    'DZ': 'Algérie',
    'EG': 'Égypte',
    'LY': 'Libye',
    'MA': 'Maroc',
    'SD': 'Soudan',
    'TN': 'Tunisie',

    // Afrique de l'Ouest (16)
    'BJ': 'Bénin',
    'BF': 'Burkina Faso',
    'CV': 'Cap-Vert',
    'CI': "Côte d'Ivoire",
    'GM': 'Gambie',
    'GH': 'Ghana',
    'GN': 'Guinée',
    'GW': 'Guinée-Bissau',
    'LR': 'Liberia',
    'ML': 'Mali',
    'MR': 'Mauritanie',
    'NE': 'Niger',
    'NG': 'Nigeria',
    'SN': 'Sénégal',
    'SL': 'Sierra Leone',
    'TG': 'Togo',

    // Afrique centrale (8)
    'CM': 'Cameroun',
    'CF': 'République centrafricaine',
    'TD': 'Tchad',
    'CD': 'RDC — Congo-Kinshasa',
    'CG': 'Congo-Brazzaville',
    'GQ': 'Guinée équatoriale',
    'GA': 'Gabon',
    'ST': 'Sao Tomé-et-Principe',

    // Afrique de l'Est (11)
    'BI': 'Burundi',
    'DJ': 'Djibouti',
    'ER': 'Érythrée',
    'ET': 'Éthiopie',
    'KE': 'Kenya',
    'RW': 'Rwanda',
    'SC': 'Seychelles',
    'SO': 'Somalie',
    'SS': 'Soudan du Sud',
    'TZ': 'Tanzanie',
    'UG': 'Ouganda',

    // Afrique australe (13)
    'AO': 'Angola',
    'BW': 'Botswana',
    'KM': 'Comores',
    'LS': 'Lesotho',
    'MG': 'Madagascar',
    'MW': 'Malawi',
    'MU': 'Maurice',
    'MZ': 'Mozambique',
    'NA': 'Namibie',
    'ZA': 'Afrique du Sud',
    'SZ': 'Eswatini',
    'ZM': 'Zambie',
    'ZW': 'Zimbabwe',
  };

  static const sectors = <String>[
    'General',
    'AgriTech',
    'Fintech',
    'HealthTech',
    'EdTech',
    'E-commerce',
    'Restauration & Alimentation',
    'Beauté & Cosmétique',
    'Mode & Textile',
    'Transport & Logistique',
    'Énergie',
    'Immobilier',
    'Services B2B',
    'Numérique & SaaS',
    'Artisanat',
    'Tourisme',
    'Industrie & Transformation',
  ];

  static const disclaimer =
      "Cette analyse est fournie à titre informatif et ne constitue pas un avis juridique. "
      "Consultez un avocat agréé dans votre juridiction pour validation. "
      "Sources : Journal Officiel, OHADA, autorités de régulation locales.";

  static const _tabs = [
    (Icons.dashboard_outlined, 'Cockpit'),
    (Icons.travel_explore_rounded, 'Recherche'),
    (Icons.checklist_rounded, 'Plan'),
    (Icons.shield_outlined, 'Risques'),
    (Icons.folder_outlined, 'Registre'),
    (Icons.notifications_none_rounded, 'Veille'),
  ];

  String? _jurisdictionOverride, _sectorOverride;
  final activity = TextEditingController();
  Timer? _poll;
  late final RegulatoryController ctrl;

  @override
  void initState() {
    super.initState();
    ctrl = RegulatoryController(ref, widget.projectCode, toast);
    ctrl.busy.addListener(_onBusy);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref
          .read(activeProjectProvider.notifier)
          .setActive(widget.projectCode);
      if (!mounted) return;
      syncPolling(ref.read(analysesProvider).value ?? const []);
    });
  }

  void _onBusy() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ctrl.busy.removeListener(_onBusy);
    ctrl.busy.dispose();
    _poll?.cancel();
    activity.dispose();
    super.dispose();
  }

  void syncPolling(List<ProjectAnalysis> list) {
    final running = list.any((a) => a.isRunning);
    if (running && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.read(analysesProvider.notifier).refresh();
      });
    } else if (!running && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  void toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: _ts(12.5, c: Colors.white)),
        backgroundColor: error ? _coral : _iris,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ));
  }

  // ── Inférence : match code ISO exact, puis nom complet, sinon RDC ──
  String get jurisdiction {
    if (_jurisdictionOverride != null) return _jurisdictionOverride!;
    final project = ref.read(activeProjectProvider).value;
    final country = (project?.country ?? '').trim();
    if (country.isEmpty) return 'CD';
    final upper = country.toUpperCase();
    if (jurisdictions.containsKey(upper)) return upper;
    final c = country.toLowerCase();
    for (final e in jurisdictions.entries) {
      final label = e.value.toLowerCase();
      if (label == c || label.contains(c)) return e.key;
    }
    return 'CD';
  }

  String get sector {
    final project = ref.read(activeProjectProvider).value;
    return _sectorOverride ??
        ((project?.sector.isNotEmpty ?? false) &&
                sectors.contains(project!.sector)
            ? project.sector
            : 'General');
  }

  Future<void> startLegal() async {
    final n = ref.read(analysesProvider.notifier);
    if (n.hasExistingAnalysis('legal')) {
      toast('Une analyse juridique existe déjà. Supprimez-la pour la relancer.');
      return;
    }
    try {
      final a = activity.text.trim();
      await n.startLegalAnalysis(
        jurisdiction: jurisdiction,
        sector: sector,
        ideaDescription: a.isEmpty ? null : a,
      );
      toast('Analyse juridique $jurisdiction lancée.');
    } catch (e) {
      toast('Échec du lancement : $e', error: true);
    }
  }

  Widget _boxed(Widget child) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxW),
            child: child,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(activeProjectProvider).value;
    ref.watch(analysesProvider);
    ref.listen(analysesProvider, (_, n) => syncPolling(n.value ?? const []));
    final busyLabel = ctrl.busy.value;

    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _ink,
          elevation: 0,
          toolbarHeight: 54,
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('NYIKA IA · Juridique',
                  style: _ts(9.5, c: _iris, w: FontWeight.w800)),
              Text(
                project?.name ?? widget.projectCode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(14, w: FontWeight.w700),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Actualiser',
              icon: const Icon(Icons.refresh_rounded, size: 20, color: _iris),
              onPressed: () async {
                await ref.read(analysesProvider.notifier).refresh();
                await ref.read(projectMemoryProvider.notifier).refresh();
              },
            ),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: _line,
            labelColor: _iris,
            unselectedLabelColor: _soft,
            indicatorColor: _iris,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: _ts(11, w: FontWeight.w700),
            unselectedLabelStyle: _ts(11, w: FontWeight.w500),
            tabs: [
              for (final t in _tabs)
                Tab(
                  height: 52,
                  iconMargin: const EdgeInsets.only(bottom: 3),
                  icon: Icon(t.$1, size: 19),
                  text: t.$2,
                ),
            ],
          ),
        ),
        body: Column(
          children: [
            _boxed(
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        color: _amber, size: 15),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(disclaimer,
                          style: _ts(10.5, c: _soft, h: 1.35)),
                    ),
                  ],
                ),
              ),
            ),
            if (busyLabel != null)
              _boxed(
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: _iris.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _iris),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(busyLabel, style: _ts(12))),
                      TextButton(
                        onPressed: ctrl.cancel,
                        child: Text('Annuler',
                            style: _ts(11.5, c: _iris, w: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  RegCockpitTab(ctrl: ctrl),
                  RegResearchTab(
                    ctrl: ctrl,
                    projectCode: widget.projectCode,
                    toast: toast,
                    jurisdictions: jurisdictions,
                    sectors: sectors,
                    jurisdiction: jurisdiction,
                    sector: sector,
                    activity: activity,
                    onJurisdiction: (v) =>
                        setState(() => _jurisdictionOverride = v),
                    onSector: (v) => setState(() => _sectorOverride = v),
                    onLegacy: startLegal,
                  ),
                  RegPlanTab(ctrl: ctrl, toast: toast),
                  RegRiskTab(ctrl: ctrl),
                  RegRecordsTab(
                      ctrl: ctrl,
                      projectCode: widget.projectCode,
                      toast: toast),
                  RegMonitorTab(ctrl: ctrl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
