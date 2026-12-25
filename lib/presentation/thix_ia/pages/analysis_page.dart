// SONA S.I — Analyses (White Frosted Glass, responsive, i18n FR/EN).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/core/theme/sona_glass.dart';
import '../providers/analysis_provider.dart';
import '../providers/thix_ia_provider.dart';
import '../models/thix_project.dart';
import '../widgets/analysis_progress_widget.dart';
import '../widgets/empty_state_widget.dart';

String _lang(BuildContext c) => Localizations.localeOf(c).languageCode.toLowerCase();
String _s(BuildContext c, String fr, String en) => _lang(c) == 'fr' ? fr : en;

class AnalysisPage extends ConsumerStatefulWidget {
  const AnalysisPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends ConsumerState<AnalysisPage> {
  DateTime? _lastTap;
  bool _throttle() {
    final now = DateTime.now();
    if (_lastTap != null && now.difference(_lastTap!) < const Duration(milliseconds: 400)) return false;
    _lastTap = now;
    return true;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(activeProjectProvider.notifier).setActive(widget.projectCode);
      await ref.read(analysesProvider.notifier).refresh();
    });
  }

  ThixProject? get _p => ref.read(activeProjectProvider).value;
  String get _country => _p?.country ?? 'RDC';
  String get _sector => _p?.sector ?? 'Général';
  String get _idea => [_p?.name ?? '', _p?.summary ?? ''].where((e) => e.trim().isNotEmpty).join('\n');

  void _ok(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: SonaGlass.success, behavior: SnackBarBehavior.floating));
  void _err(Object e) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s(context, 'Erreur : $e', 'Error: $e')), backgroundColor: SonaGlass.danger, behavior: SnackBarBehavior.floating));

  Future<void> _run(Future<void> Function() fn, String okMsg) async {
    if (!_throttle()) return;
    HapticFeedback.selectionClick();
    try { await fn(); if (mounted) _ok(okMsg); } catch (e) { if (mounted) _err(e); }
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).width;
    final cols = w >= 900 ? 4 : 2;
    final maxW = w >= 1024 ? 1080.0 : (w >= 600 ? 760.0 : w);
    final async = ref.watch(analysesProvider);

    return Scaffold(
      backgroundColor: SonaGlass.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0,
        flexibleSpace: _frost(),
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: SonaGlass.deep), onPressed: () => context.pop()),
        title: Text(_s(context, 'Analyses', 'Analyses'), style: SonaGlass.display(size: 17)),
      ),
      body: SonaScene(child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxW), child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: GlassCard(
          radius: SonaGlass.rLg, padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle(icon: Icons.bolt_rounded, title: _s(context, 'Lancer une analyse', 'Start an analysis')),
            const SizedBox(height: 14),
            GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.4, children: [
              _ActionBtn(icon: Icons.trending_up_rounded, label: _s(context, 'Marché', 'Market'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startMarketAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse de marché lancée', 'Market analysis started'))),
              _ActionBtn(icon: Icons.gavel_rounded, label: _s(context, 'Juridique', 'Legal'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startLegalAnalysis(jurisdiction: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse juridique lancée', 'Legal analysis started'))),
              _ActionBtn(icon: Icons.calculate_rounded, label: 'Finance', onTap: () => _run(() => ref.read(analysesProvider.notifier).startFinanceAnalysis(ideaDescription: _idea), _s(context, 'Analyse financière lancée', 'Finance analysis started'))),
              _ActionBtn(icon: Icons.people_rounded, label: _s(context, 'Concurrence', 'Competitors'), onTap: () => _run(() => ref.read(analysesProvider.notifier).startCompetitorAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse concurrence lancée', 'Competitor analysis started'))),
            ]),
          ]),
        )),
        Expanded(child: async.when(
          loading: () => const Center(child: CircularProgressIndicator(color: SonaGlass.deep)),
          error: (e, _) => Center(child: EmptyGlass(icon: Icons.error_outline_rounded, title: _s(context, 'Erreur de chargement', 'Loading error'), subtitle: '$e')),
          data: (analyses) => analyses.isEmpty
              ? Center(child: EmptyAnalyses(onStart: () => _run(() => ref.read(analysesProvider.notifier).startMarketAnalysis(country: _country, sector: _sector, ideaDescription: _idea), _s(context, 'Analyse lancée', 'Analysis started'))))
              : RefreshIndicator(
                  color: SonaGlass.deep, backgroundColor: Colors.white,
                  onRefresh: () => ref.read(analysesProvider.notifier).refresh(),
                  child: ListView.separated(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), itemCount: analyses.length, separatorBuilder: (_, __) => const SizedBox(height: 12), itemBuilder: (_, i) => AnalysisProgressWidget(analysis: analyses[i])),
                ),
        )),
      ])))),
    );
  }

  Widget _frost() => ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: Container(color: Colors.white.withValues(alpha: 0.8))));
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({required this.icon, required this.label, required this.onTap});
  final IconData icon; final String label; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassCard(radius: SonaGlass.rMd, padding: const EdgeInsets.symmetric(horizontal: 12), onTap: onTap,
        child: Row(children: [Icon(icon, size: 18, color: SonaGlass.deep), const SizedBox(width: 10), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.display(size: 12.5)))]));
}
