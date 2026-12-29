// lib/presentation/thix_ia/pages/business_page.dart
// SONA S.I — Business Studio v2 (White Frosted Glass).
// Fondations préservées : config fondateur (thix_bp_config + preflight), mémoire,
// faits, analyses business_plan legacy, Studio documents, Éditeur BP, polling.
// Nouveautés : 6 espaces (Modèle · Plan · Pitch · Finances · Readiness · Profil),
// versions, audit de cohérence, moteur financier déterministe.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/sona_glass.dart';
import '../models/business_plan_config.dart';
import '../models/project_analysis.dart';
import '../providers/analysis_provider.dart';
import '../providers/project_memory_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../repositories/bp_config_repository.dart';
import '../services/business_studio_controller.dart';
import '../widgets/business_plan_preflight_sheet.dart';
import 'business_studio_tabs.dart';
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
  bool _showConfig = false;
  Timer? _poll;
  List<ProjectAnalysis> _lastAnalyses = const [];
  late final BusinessStudioController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = BusinessStudioController(ref, widget.projectCode, _toast);
    _ctrl.busy.addListener(_onBusy);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      if (!mounted) return;
      _syncPolling(ref.read(analysesProvider).value ?? const []);
      await _loadConfig();
    });
  }

  void _onBusy() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    _ctrl.busy.removeListener(_onBusy);
    _ctrl.busy.dispose();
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

  Map<String, dynamic>? get _configMap => _config == null ? null : {
        'product_name': _config!.productName, 'slogan': _config!.slogan, 'stage': _config!.stage,
        'revenue_sources': _config!.revenueSources, 'persona': _config!.persona,
        'initial_capital': _config!.initialCapital, 'funding_target': _config!.fundingTarget,
        'fund_allocation': _config!.fundAllocation, 'year1_goal': _config!.year1Goal,
        'usp': _config!.usp, 'acquisition_channel': _config!.acquisitionChannel,
        'founder_name': _config!.founderName, 'missing_roles': _config!.missingRoles,
      };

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
      _poll!.cancel(); _poll = null;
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

  int _configFilled(BusinessPlanConfig? c) {
    if (c == null) return 0;
    final values = <Object?>[
      c.productName, c.slogan, c.stage, c.revenueSources, c.persona,
      c.initialCapital, c.fundingTarget, c.fundAllocation, c.year1Goal,
      c.usp, c.acquisitionChannel, c.founderName, c.missingRoles,
    ];
    return values.where((v) => v != null && (v is! String || v.trim().isNotEmpty)).length;
  }

  Future<void> _refreshAll() async {
    await ref.read(analysesProvider.notifier).refresh();
    await ref.read(projectMemoryProvider.notifier).refresh();
    await _loadConfig();
  }

  @override
  Widget build(BuildContext context) {
    final analysesAsync = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final live = analysesAsync.value;
    if (live != null) _lastAnalyses = live;
    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));
    final filled = _configFilled(_config);
    final busyLabel = _ctrl.busy.value;

    return DefaultTabController(
      length: 6,
      child: Scaffold(
        backgroundColor: SonaGlass.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
          toolbarHeight: 60, foregroundColor: SonaGlass.ink,
          flexibleSpace: Container(decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            border: const Border(bottom: BorderSide(color: SonaGlass.line)))),
          titleSpacing: 4,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Business Studio', style: SonaGlass.display(size: 16.5)),
            Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: SonaGlass.body(size: 10.5)),
          ]),
          actions: [
            GlassIconButton(icon: Icons.folder_rounded, label: 'Studio documents',
                onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => DocumentsPage(projectCode: widget.projectCode)))),
            GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser', onTap: _refreshAll),
            const SizedBox(width: 10),
          ],
          bottom: TabBar(
            isScrollable: true, tabAlignment: TabAlignment.start,
            labelColor: SonaGlass.deep, unselectedLabelColor: SonaGlass.soft,
            indicatorColor: SonaGlass.deep, indicatorSize: TabBarIndicatorSize.label,
            labelStyle: SonaGlass.label(size: 12, w: FontWeight.w800),
            unselectedLabelStyle: SonaGlass.label(size: 12),
            tabs: const [
              Tab(text: 'Modèle'), Tab(text: 'Plan'), Tab(text: 'Pitch'),
              Tab(text: 'Finances'), Tab(text: 'Readiness'), Tab(text: 'Profil'),
            ],
          ),
        ),
        body: SonaScene(
          child: Column(children: [
            // Bandeau config fondateur (compact, dépliable) — fondation préservée.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                  child: GlassCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => setState(() => _showConfig = !_showConfig),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.tune_rounded, size: 16, color: SonaGlass.gold),
                        const SizedBox(width: 8),
                        Expanded(child: Text('Configuration fondateur · $filled/13',
                            style: SonaGlass.label(size: 11.5, c: SonaGlass.ink))),
                        if (filled < 13)
                          Text('${13 - filled} manquant(s)', style: SonaGlass.body(size: 10, c: SonaGlass.warn)),
                        const SizedBox(width: 6),
                        GlassChip(icon: Icons.edit_rounded, label: 'Configurer', onTap: _openPreflight),
                      ]),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        alignment: Alignment.topCenter,
                        child: _showConfig && _config != null
                            ? Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  if (_config!.productName != null) Text('Produit : ${_config!.productName}', style: SonaGlass.body(size: 11, c: SonaGlass.ink)),
                                  if (_config!.stage != null) Text('Stade : ${_config!.stage}', style: SonaGlass.body(size: 11, c: SonaGlass.ink)),
                                  if (_config!.fundingTarget != null) Text('Financement visé : ${_config!.fundingTarget}', style: SonaGlass.body(size: 11, c: SonaGlass.ink)),
                                  Text('Les champs manquants produisent des placeholders — jamais de chiffres inventés.',
                                      style: SonaGlass.body(size: 10)),
                                ]),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            if (busyLabel != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                    child: GlassCard(
                      tint: SonaGlass.blue, padding: const EdgeInsets.all(10),
                      child: Row(children: [
                        const SizedBox(width: 15, height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2, color: SonaGlass.blue)),
                        const SizedBox(width: 10),
                        Expanded(child: Text(busyLabel, style: SonaGlass.body(size: 12, c: SonaGlass.ink))),
                      ]),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: TabBarView(children: [
                CanvasTab(ctrl: _ctrl, configMap: _configMap),
                PlanTab(ctrl: _ctrl, configMap: _configMap, projectCode: widget.projectCode, toast: _toast),
                PitchTab(ctrl: _ctrl, configMap: _configMap, projectCode: widget.projectCode, toast: _toast),
                FinanceTab(ctrl: _ctrl, config: _config, toast: _toast),
                ReadinessTab(ctrl: _ctrl, configMap: _configMap, config: _config),
                ProfileTab(ctrl: _ctrl, configMap: _configMap, projectCode: widget.projectCode, toast: _toast),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
