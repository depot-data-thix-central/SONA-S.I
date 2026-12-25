// lib/presentation/thix_ia/pages/finance_page.dart
//
// SONA S.I — Financial Intelligence (Lot 2 refonte White Frosted Glass).
// Cahier des charges : §4.4 (calculs déterministes testés, l'IA explique mais
// ne calcule pas), §1.3 (honnêteté), §7.2 (sources/confiance), §8 (design).
//
// Logique métier préservée : les 4 entrées historiques (investissement, revenu,
// coût, croissance) et le contrat startFinanceAnalysis(inputs: {...}) avec les
// mêmes clés. Ajouts : moteur FinancialEngine pur (VAN, TRI, runway, payback,
// scénarios), graphique de projection, préremplissage depuis thix_bp_config.
// L'affirmation non vérifiée « backend Python NPV/IRR » est retirée (AC-13).

import 'dart:async';
import 'dart:math' as math;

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
import '../repositories/bp_config_repository.dart';

/// ============================================================================
/// MOTEUR DÉTERMINISTE — pur, sans I/O, testable unitairement (cahier §4.4).
/// ============================================================================

class FinanceHypotheses {
  const FinanceHypotheses({
    required this.initialInvestment,
    required this.monthlyRevenue,
    required this.monthlyCost,
    required this.revenueGrowthPct,
    this.costGrowthPct = 0,
    this.discountRateAnnualPct = 12,
    this.horizonMonths = 36,
    this.currency = 'USD',
  });

  final double initialInvestment;
  final double monthlyRevenue;
  final double monthlyCost;
  final double revenueGrowthPct;
  final double costGrowthPct;
  final double discountRateAnnualPct;
  final int horizonMonths;
  final String currency;

  FinanceHypotheses copyWith({
    double? initialInvestment, double? monthlyRevenue, double? monthlyCost,
    double? revenueGrowthPct, double? costGrowthPct,
    double? discountRateAnnualPct, int? horizonMonths, String? currency,
  }) => FinanceHypotheses(
        initialInvestment: initialInvestment ?? this.initialInvestment,
        monthlyRevenue: monthlyRevenue ?? this.monthlyRevenue,
        monthlyCost: monthlyCost ?? this.monthlyCost,
        revenueGrowthPct: revenueGrowthPct ?? this.revenueGrowthPct,
        costGrowthPct: costGrowthPct ?? this.costGrowthPct,
        discountRateAnnualPct: discountRateAnnualPct ?? this.discountRateAnnualPct,
        horizonMonths: horizonMonths ?? this.horizonMonths,
        currency: currency ?? this.currency,
      );
}

class FinanceMonth {
  const FinanceMonth(this.month, this.revenue, this.cost, this.net, this.cumulativeNet);
  final int month;
  final double revenue, cost, net, cumulativeNet;
}

class FinanceComputation {
  const FinanceComputation({
    required this.operatingResult,
    required this.operatingMarginPct,
    required this.runwayMonths,
    required this.breakEvenMonth,
    required this.paybackMonth,
    required this.projection,
    required this.npv,
    required this.irrAnnualPct,
    required this.totalRevenue,
    required this.totalCost,
    required this.warnings,
  });

  /// Résultat opérationnel du mois 1 (revenu − coût).
  final double operatingResult;

  /// Marge opérationnelle du mois 1, en % (null si revenu nul).
  final double? operatingMarginPct;

  /// Runway statique = trésorerie / burn mensuel (null si pas de burn).
  final double? runwayMonths;

  /// Premier mois où revenu ≥ coût (null si jamais atteint sur l'horizon).
  final int? breakEvenMonth;

  /// Premier mois où le cumul net couvre l'investissement initial.
  final int? paybackMonth;

  final List<FinanceMonth> projection;
  final double npv;

  /// TRI annualisé en % (null si non calculable : pas de changement de signe).
  final double? irrAnnualPct;

  final double totalRevenue, totalCost;
  final List<String> warnings;
}

class FinancialEngine {
  const FinancialEngine._();

  static FinanceComputation compute(FinanceHypotheses h) {
    assert(h.horizonMonths > 0 && h.horizonMonths <= 120);
    final rg = h.revenueGrowthPct / 100.0;
    final cg = h.costGrowthPct / 100.0;

    final months = <FinanceMonth>[];
    double cum = 0, totalR = 0, totalC = 0;
    int? breakEven, payback;

    for (var t = 1; t <= h.horizonMonths; t++) {
      final rev = h.monthlyRevenue * math.pow(1 + rg, t - 1);
      final cost = h.monthlyCost * math.pow(1 + cg, t - 1);
      final net = rev - cost;
      cum += net;
      totalR += rev;
      totalC += cost;
      if (breakEven == null && rev > 0 && rev >= cost) breakEven = t;
      if (payback == null && h.initialInvestment > 0 && cum >= h.initialInvestment) payback = t;
      months.add(FinanceMonth(t, rev, cost, net, cum));
    }

    final op = h.monthlyRevenue - h.monthlyCost;
    final margin = h.monthlyRevenue > 0 ? (op / h.monthlyRevenue) * 100 : null;
    final burn = h.monthlyCost - h.monthlyRevenue;
    final runway = burn > 0 ? (h.initialInvestment <= 0 ? 0.0 : h.initialInvestment / burn) : null;

    // VAN : flux mensuels actualisés au taux mensuel équivalent.
    final rm = math.pow(1 + h.discountRateAnnualPct / 100, 1 / 12) - 1;
    double npv = -h.initialInvestment;
    final flows = <double>[-h.initialInvestment];
    for (final m in months) {
      npv += m.net / math.pow(1 + rm, m.month);
      flows.add(m.net);
    }

    // TRI : uniquement si un investissement initial sortant existe.
    final irrM = h.initialInvestment > 0 ? _irrMonthly(flows) : null;
    final irrA = irrM == null ? null : (math.pow(1 + irrM, 12) - 1) * 100;

    final warnings = <String>[
      if (h.monthlyRevenue <= 0) 'Aucun revenu saisi : les indicateurs de rentabilité ne sont pas significatifs.',
      if (h.monthlyCost <= 0) 'Coûts mensuels nuls : vérifiez vos hypothèses (salaires, loyers, intrants).',
      if (burn > 0) 'Burn mensuel de ${burn.toStringAsFixed(0)} : activité déficitaire au rythme actuel.',
      if (breakEven == null) 'Seuil de rentabilité non atteint sur ${h.horizonMonths} mois avec ces hypothèses.',
      if (h.initialInvestment <= 0) 'Investissement initial nul : TRI non calculable et runway non borné.',
    ];

    return FinanceComputation(
      operatingResult: op, operatingMarginPct: margin, runwayMonths: runway,
      breakEvenMonth: breakEven, paybackMonth: payback, projection: months,
      npv: npv, irrAnnualPct: irrA is double ? irrA.toDouble() : (irrA as num?)?.toDouble(),
      totalRevenue: totalR, totalCost: totalC, warnings: warnings,
    );
  }

  /// TRI mensuel par bissection sur la VAN. Null si pas de changement de signe.
  static double? _irrMonthly(List<double> flows) {
    if (flows.length < 2) return null;
    double f(double r) {
      double s = 0;
      for (var t = 0; t < flows.length; t++) {
        s += flows[t] / math.pow(1 + r, t);
      }
      return s;
    }

    double lo = -0.9, hi = 1.0;
    double flo = f(lo), fhi = f(hi);
    if (flo.isNaN || fhi.isNaN || flo * fhi > 0) return null;
    for (var i = 0; i < 80; i++) {
      final mid = (lo + hi) / 2;
      final fm = f(mid);
      if (fm.abs() < 1e-7) return mid;
      if (flo * fm < 0) { hi = mid; fhi = fm; } else { lo = mid; flo = fm; }
    }
    return (lo + hi) / 2;
  }

  /// Scénarios (facteurs affichés à l'écran, hypothèses explicites).
  static Map<String, FinanceComputation> scenarios(FinanceHypotheses h) => {
        'Prudent': compute(h.copyWith(monthlyRevenue: h.monthlyRevenue * 0.7, revenueGrowthPct: h.revenueGrowthPct * 0.5)),
        'Central': compute(h),
        'Ambitieux': compute(h.copyWith(monthlyRevenue: h.monthlyRevenue * 1.2, revenueGrowthPct: h.revenueGrowthPct * 1.5)),
      };

  /// Contrat d'entrée IA : clés historiques préservées + résultats calculés.
  static Map<String, dynamic> toAnalysisInputs(FinanceHypotheses h, FinanceComputation c) => {
        'initial_investment': h.initialInvestment,
        'monthly_revenue': h.monthlyRevenue,
        'monthly_cost': h.monthlyCost,
        'growth_rate': h.revenueGrowthPct,
        'deterministic': true,
        'currency': h.currency,
        'cost_growth_rate': h.costGrowthPct,
        'discount_rate_annual': h.discountRateAnnualPct,
        'horizon_months': h.horizonMonths,
        'computed': {
          'operating_result_month1': c.operatingResult,
          'operating_margin_pct': c.operatingMarginPct,
          'runway_months': c.runwayMonths,
          'break_even_month': c.breakEvenMonth,
          'payback_month': c.paybackMonth,
          'npv': c.npv,
          'irr_annual_pct': c.irrAnnualPct,
          'total_revenue_horizon': c.totalRevenue,
          'total_cost_horizon': c.totalCost,
        },
        'instruction': 'Ces chiffres sont calculés par un moteur déterministe local. '
            'Explique-les, challenge les hypothèses, signale les incohérences. Ne recalcule pas au hasard.',
      };

  static String summary(FinanceHypotheses h, FinanceComputation c) {
    final f = NumberFormat.currency(symbol: '${h.currency} ', decimalDigits: 0);
    return 'Modèle financier — hypothèses déclarées (${h.currency})\n'
        'Investissement ${f.format(h.initialInvestment)} · Revenu/mois ${f.format(h.monthlyRevenue)} · '
        'Coût/mois ${f.format(h.monthlyCost)} · Croissance revenus ${h.revenueGrowthPct}%/mois · '
        'Croissance coûts ${h.costGrowthPct}%/mois · Actualisation ${h.discountRateAnnualPct}%/an · Horizon ${h.horizonMonths} mois.\n'
        'Résultat M1 ${f.format(c.operatingResult)} · Marge op. ${c.operatingMarginPct?.toStringAsFixed(1) ?? 'n/d'} % · '
        'Runway ${c.runwayMonths?.toStringAsFixed(1) ?? 'pas de burn'} mois · '
        'Seuil rentabilité M${c.breakEvenMonth ?? '—'} · Payback M${c.paybackMonth ?? '—'} · '
        'VAN ${f.format(c.npv)} · TRI ${c.irrAnnualPct?.toStringAsFixed(1) ?? 'non calculable'} %/an.\n'
        'Calculs reproductibles à partir des mêmes entrées. Estimation fondée sur hypothèses — pas une donnée vérifiée.';
  }
}

/// ============================================================================
/// PAGE
/// ============================================================================
class FinancePage extends ConsumerStatefulWidget {
  const FinancePage({super.key, required this.projectCode});
  final String projectCode;

  @override
  ConsumerState<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends ConsumerState<FinancePage> {
  // Entrées historiques préservées (valeurs par défaut d'origine).
  final _investment = TextEditingController(text: '50000');
  final _revenue = TextEditingController(text: '10000');
  final _cost = TextEditingController(text: '6000');
  final _growth = TextEditingController(text: '15');
  // Hypothèses avancées ajoutées (explicites, modifiables).
  final _costGrowth = TextEditingController(text: '0');
  final _discount = TextEditingController(text: '12');

  static const _currencies = ['USD', 'CDF', 'KES', 'TZS', 'RWF', 'BIF', 'UGX', 'XOF', 'XAF', 'NGN', 'GHS', 'ZAR', 'EUR'];
  String _currency = 'USD';

  FinanceHypotheses? _hypotheses;
  FinanceComputation? _result;
  Map<String, FinanceComputation>? _scenarios;
  double? _bpCapital;
  bool _launching = false;
  Timer? _poll;
  List<ProjectAnalysis> _lastAnalyses = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _syncPolling(ref.read(analysesProvider).value ?? const []);
      // Préremplissage optionnel depuis le Business Plan (donnée réelle existante).
      try {
        final cfg = await BpConfigRepository().getByProject(widget.projectCode);
        final cap = cfg?.initialCapital;
        if (mounted && cap != null && cap > 0) setState(() => _bpCapital = cap);
      } catch (_) {/* table absente ou hors ligne : silencieux, non bloquant */}
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _investment.dispose(); _revenue.dispose(); _cost.dispose();
    _growth.dispose(); _costGrowth.dispose(); _discount.dispose();
    super.dispose();
  }

  double _num(TextEditingController c, double fallback) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.')) ?? fallback;

  FinanceHypotheses _readHypotheses() => FinanceHypotheses(
        initialInvestment: _num(_investment, 50000),
        monthlyRevenue: _num(_revenue, 10000),
        monthlyCost: _num(_cost, 6000),
        revenueGrowthPct: _num(_growth, 15),
        costGrowthPct: _num(_costGrowth, 0),
        discountRateAnnualPct: _num(_discount, 12),
        currency: _currency,
      );

  void _compute() {
    final h = _readHypotheses();
    setState(() {
      _hypotheses = h;
      _result = FinancialEngine.compute(h);
      _scenarios = FinancialEngine.scenarios(h);
    });
    HapticFeedback.selectionClick();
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

  Future<void> _startFinance() async {
    if (_launching) return;
    final notifier = ref.read(analysesProvider.notifier);
    if (notifier.hasExistingAnalysis('finance')) {
      _toast('Un modèle financier existe déjà. Supprimez-le pour le relancer.');
      return;
    }
    setState(() => _launching = true);
    try {
      final h = _hypotheses ?? _readHypotheses();
      final c = _result ?? FinancialEngine.compute(h);
      final project = ref.read(activeProjectProvider).value;
      await notifier.startFinanceAnalysis(
        inputs: FinancialEngine.toAnalysisInputs(h, c),
        ideaDescription: project?.summary,
      );
      _toast('Modèle financier lancé — l’IA explique vos chiffres calculés.');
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
        title: Text('Supprimer ce modèle ?', style: SonaGlass.display(size: 16)),
        content: Text('Le résultat sera retiré du projet. Action irréversible.',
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
      _toast('Modèle supprimé.');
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

  bool _isFinanceFact(ProjectFact f) {
    final c = f.content.toLowerCase();
    return c.contains('prix') || c.contains('coût') || c.contains('cout') || c.contains('revenu') ||
        c.contains('marge') || c.contains('finance') || c.contains('capital') ||
        c.contains('trésorerie') || c.contains('budget') || c.contains('financement');
  }

  String _contentOf(ProjectAnalysis a) => a.resultJson?['content']?.toString() ?? a.summary ?? '';
  double _norm(num v) => v <= 1 ? v.toDouble() : v / 100.0;

  @override
  Widget build(BuildContext context) {
    final analysesAsync = ref.watch(analysesProvider);
    final project = ref.watch(activeProjectProvider).value;
    final facts = ref.watch(projectFactsProvider).where(_isFinanceFact).toList();

    final live = analysesAsync.value;
    if (live != null) _lastAnalyses = live;
    final finance = (live ?? _lastAnalyses).where((a) => a.type == 'finance').toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

    ref.listen(analysesProvider, (_, next) => _syncPolling(next.value ?? const []));

    final money = NumberFormat.currency(symbol: '$_currency ', decimalDigits: 0);
    final compact = NumberFormat.compactCurrency(symbol: '$_currency ');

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
          Text('Financial Intelligence', style: SonaGlass.display(size: 16.5)),
          Text(project?.name ?? widget.projectCode, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: SonaGlass.body(size: 10.5)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GlassIconButton(icon: Icons.refresh_rounded, label: 'Actualiser',
                onTap: () => ref.read(analysesProvider.notifier).refresh()),
          ),
        ],
      ),
      body: SonaScene(
        child: RefreshIndicator(
          color: SonaGlass.deep,
          onRefresh: () => ref.read(analysesProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: SonaGlass.maxW),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _HypothesesCard(
                      investment: _investment, revenue: _revenue, cost: _cost,
                      growth: _growth, costGrowth: _costGrowth, discount: _discount,
                      currency: _currency, currencies: _currencies,
                      bpCapital: _bpCapital, money: money,
                      onCurrency: (v) => setState(() => _currency = v ?? 'USD'),
                      onApplyBp: () => setState(() => _investment.text = _bpCapital!.toStringAsFixed(0)),
                      onCompute: _compute,
                      onAnalyze: _launching ? null : _startFinance,
                      launching: _launching,
                      hasResult: _result != null,
                    ),
                    if (_result != null && _hypotheses != null) ...[
                      const SizedBox(height: 16),
                      _ResultsSection(
                        h: _hypotheses!, c: _result!, scenarios: _scenarios!,
                        money: money, compact: compact,
                        onCopy: () => _copy(FinancialEngine.summary(_hypotheses!, _result!)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (analysesAsync.hasError && finance.isEmpty)
                      _ErrorCard(message: 'Impossible de charger les analyses.',
                          onRetry: () => ref.invalidate(analysesProvider))
                    else if (finance.isEmpty && analysesAsync.isLoading)
                      const _LoadingCard()
                    else if (finance.isEmpty)
                      EmptyGlass(
                        icon: Icons.account_balance_rounded,
                        title: 'Aucun modèle financier',
                        subtitle: 'Calculez vos indicateurs déterministes puis faites-les expliquer par l’IA.',
                        actionLabel: 'Calculer',
                        onAction: _compute,
                      )
                    else ...[
                      SectionTitle(icon: Icons.insights_rounded, title: 'Analyses IA',
                          actionLabel: 'Actualiser', onAction: () => ref.read(analysesProvider.notifier).refresh()),
                      const SizedBox(height: 10),
                      for (final a in finance) ...[
                        _AnalysisCard(
                          analysis: a, content: _contentOf(a), norm: _norm,
                          onCopy: () => _copy(_contentOf(a)),
                          onDelete: () => _confirmDelete(a),
                          onCancel: () async {
                            try { await ref.read(analysesProvider.notifier).cancelAnalysis(a.id); }
                            catch (e) { _toast('Annulation impossible : $e', error: true); }
                          },
                          onRetry: _startFinance,
                          onSource: _openSource,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      SectionTitle(icon: Icons.verified_rounded, title: 'Faits financiers du projet'),
                      const SizedBox(height: 10),
                      for (final f in facts) ...[_FactTile(fact: f, onSource: _openSource), const SizedBox(height: 8)],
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

class _HypothesesCard extends StatelessWidget {
  const _HypothesesCard({
    required this.investment, required this.revenue, required this.cost,
    required this.growth, required this.costGrowth, required this.discount,
    required this.currency, required this.currencies, required this.bpCapital,
    required this.money, required this.onCurrency, required this.onApplyBp,
    required this.onCompute, required this.onAnalyze, required this.launching, required this.hasResult,
  });
  final TextEditingController investment, revenue, cost, growth, costGrowth, discount;
  final String currency;
  final List<String> currencies;
  final double? bpCapital;
  final NumberFormat money;
  final ValueChanged<String?> onCurrency;
  final VoidCallback onApplyBp, onCompute;
  final VoidCallback? onAnalyze;
  final bool launching, hasResult;

  @override
  Widget build(BuildContext context) => GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 34, height: 34,
              decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11)),
              child: const Icon(Icons.calculate_rounded, size: 18, color: SonaGlass.deep)),
            const SizedBox(width: 10),
            Expanded(child: Text('Hypothèses financières', style: SonaGlass.display(size: 15.5))),
            _CurrencyDropdown(value: currency, items: currencies, onChanged: onCurrency),
          ]),
          const SizedBox(height: 6),
          Text('Calcul 100 % local et reproductible. L’IA explique ensuite vos chiffres — elle ne les calcule pas.',
              style: SonaGlass.body(size: 11.5)),
          if (bpCapital != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: onApplyBp,
              borderRadius: BorderRadius.circular(SonaGlass.rSm),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: SonaGlass.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(SonaGlass.rSm),
                  border: Border.all(color: SonaGlass.gold.withValues(alpha: 0.4)),
                ),
                child: Row(children: [
                  const Icon(Icons.auto_awesome_rounded, size: 14, color: SonaGlass.gold),
                  const SizedBox(width: 7),
                  Expanded(child: Text('Capital Business Plan détecté : ${money.format(bpCapital)} — appliquer',
                      style: SonaGlass.label(size: 10.5, c: SonaGlass.ink))),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _field(investment, 'Investissement initial / trésorerie ($currency)'),
          Row(children: [
            Expanded(child: _field(revenue, 'Revenu mensuel ($currency)')),
            const SizedBox(width: 10),
            Expanded(child: _field(cost, 'Coût mensuel ($currency)')),
          ]),
          _field(growth, 'Croissance revenus (%/mois)'),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text('Hypothèses avancées', style: SonaGlass.label(size: 11.5, c: SonaGlass.deep)),
              children: [
                Row(children: [
                  Expanded(child: _field(costGrowth, 'Croissance coûts (%/mois)')),
                  const SizedBox(width: 10),
                  Expanded(child: _field(discount, 'Actualisation (%/an)')),
                ]),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Horizon fixe : 36 mois. Scénarios : Prudent = revenus −30 %, croissance ×0,5 · Ambitieux = revenus +20 %, croissance ×1,5.',
                      style: SonaGlass.body(size: 10.5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          GlassButton(label: 'Calculer les indicateurs', icon: Icons.functions_rounded, onTap: onCompute, expanded: true),
          const SizedBox(height: 8),
          Opacity(
            opacity: launching ? 0.55 : 1,
            child: IgnorePointer(
              ignoring: launching,
              child: GlassButton(
                label: hasResult ? 'Expliquer mes chiffres avec l’IA' : 'Lancer l’analyse IA',
                icon: Icons.auto_awesome_rounded, onTap: onAnalyze, primary: false, expanded: true,
              ),
            ),
          ),
        ]),
      );

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: SonaGlass.body(size: 13, c: SonaGlass.ink, w: FontWeight.w600),
          decoration: InputDecoration(
            labelText: label, labelStyle: SonaGlass.body(size: 11.5),
            filled: true, fillColor: SonaGlass.mist.withValues(alpha: 0.5), isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: BorderSide(color: SonaGlass.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(SonaGlass.rSm), borderSide: const BorderSide(color: SonaGlass.blue, width: 1.4)),
          ),
        ),
      );
}

class _CurrencyDropdown extends StatelessWidget {
  const _CurrencyDropdown({required this.value, required this.items, required this.onChanged});
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(SonaGlass.rSm),
          border: Border.all(color: SonaGlass.line),
        ),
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

class _ResultsSection extends StatelessWidget {
  const _ResultsSection({required this.h, required this.c, required this.scenarios,
      required this.money, required this.compact, required this.onCopy});
  final FinanceHypotheses h;
  final FinanceComputation c;
  final Map<String, FinanceComputation> scenarios;
  final NumberFormat money, compact;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final opColor = c.operatingResult >= 0 ? SonaGlass.success : SonaGlass.danger;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(icon: Icons.speed_rounded, title: 'Indicateurs calculés', actionLabel: 'Copier', onAction: onCopy),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: KpiTile(value: compact.format(c.operatingResult), label: 'Résultat / mois', icon: Icons.trending_up_rounded, tint: opColor)),
        const SizedBox(width: 8),
        Expanded(child: KpiTile(
          value: c.operatingMarginPct == null ? 'n/d' : '${c.operatingMarginPct!.toStringAsFixed(1)} %',
          label: 'Marge opérationnelle', icon: Icons.pie_chart_rounded, tint: SonaGlass.blue)),
        const SizedBox(width: 8),
        Expanded(child: KpiTile(
          value: c.runwayMonths == null ? '∞' : '${c.runwayMonths!.toStringAsFixed(1)} mois',
          label: 'Runway (statique)', icon: Icons.hourglass_bottom_rounded,
          tint: c.runwayMonths != null && c.runwayMonths! < 6 ? SonaGlass.danger : SonaGlass.deep)),
      ]),
      const SizedBox(height: 10),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _line('Seuil de rentabilité', c.breakEvenMonth == null ? 'Non atteint sur ${h.horizonMonths} mois' : 'Mois ${c.breakEvenMonth} (revenu ≥ coût)'),
          _line('Retour sur investissement', c.paybackMonth == null ? 'Non atteint sur l’horizon' : 'Mois ${c.paybackMonth} (cumul net ≥ investissement)'),
          _line('VAN (${h.discountRateAnnualPct}%/an, ${h.horizonMonths} mois)', money.format(c.npv)),
          _line('TRI annualisé', c.irrAnnualPct == null ? 'Non calculable (pas de changement de signe)' : '${c.irrAnnualPct!.toStringAsFixed(1)} %'),
          _line('Cumul revenus / coûts', '${compact.format(c.totalRevenue)} / ${compact.format(c.totalCost)}'),
          const SizedBox(height: 8),
          Text('Formules : résultat = revenu − coût · marge = résultat / revenu · runway = trésorerie / burn · '
              'VAN = −I + Σ fluxₜ/(1+r)ᵗ · TRI = taux qui annule la VAN (bissection).',
              style: SonaGlass.body(size: 10.5)),
        ]),
      ),
      const SizedBox(height: 10),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Projection du cumul net — ${h.horizonMonths} mois', style: SonaGlass.display(size: 13.5)),
          const SizedBox(height: 10),
          SizedBox(height: 120, child: CustomPaint(painter: _ProjectionPainter(c.projection, c.paybackMonth), size: Size.infinite)),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('M1', style: SonaGlass.label(size: 9, c: SonaGlass.soft)),
            Text('M${h.horizonMonths}', style: SonaGlass.label(size: 9, c: SonaGlass.soft)),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Scénarios (hypothèses explicites)', style: SonaGlass.display(size: 13.5)),
          const SizedBox(height: 10),
          for (final e in scenarios.entries) ...[
            _scenarioRow(e.key, e.value),
            if (e.key != 'Ambitieux') Divider(color: SonaGlass.line, height: 14),
          ],
        ]),
      ),
      if (c.warnings.isNotEmpty) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SonaGlass.warn.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(SonaGlass.rSm),
            border: Border.all(color: SonaGlass.warn.withValues(alpha: 0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Alertes de cohérence', style: SonaGlass.label(size: 11, c: SonaGlass.warn)),
            const SizedBox(height: 6),
            for (final w in c.warnings) Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $w', style: SonaGlass.body(size: 11.5, c: SonaGlass.ink)),
            ),
          ]),
        ),
      ],
    ]);
  }

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: Text(k, style: SonaGlass.body(size: 11.5))),
          Expanded(flex: 2, child: Text(v, textAlign: TextAlign.right, style: SonaGlass.label(size: 11.5, c: SonaGlass.ink))),
        ]),
      );

  Widget _scenarioRow(String name, FinanceComputation s) {
    final color = s.operatingResult >= 0 ? SonaGlass.success : SonaGlass.danger;
    return Row(children: [
      Expanded(flex: 2, child: Text(name, style: SonaGlass.label(size: 11.5, c: SonaGlass.deep))),
      Expanded(flex: 3, child: Text('${compact.format(s.operatingResult)}/mois', style: SonaGlass.body(size: 11.5, c: color, w: FontWeight.w700))),
      Expanded(flex: 3, child: Text('VAN ${compact.format(s.npv)}', style: SonaGlass.body(size: 11))),
      Expanded(flex: 2, child: Text(s.breakEvenMonth == null ? 'Seuil —' : 'Seuil M${s.breakEvenMonth}',
          textAlign: TextAlign.right, style: SonaGlass.body(size: 10.5))),
    ]);
  }
}

class _ProjectionPainter extends CustomPainter {
  _ProjectionPainter(this.months, this.paybackMonth);
  final List<FinanceMonth> months;
  final int? paybackMonth;

  @override
  void paint(Canvas canvas, Size size) {
    if (months.isEmpty) return;
    final values = months.map((m) => m.cumulativeNet).toList();
    double minV = values.reduce(math.min), maxV = values.reduce(math.max);
    if (minV > 0) minV = 0;
    if (maxV < 0) maxV = 0;
    if (maxV - minV == 0) maxV = minV + 1;
    double x(int i) => i / (months.length - 1) * size.width;
    double y(double v) => size.height - (v - minV) / (maxV - minV) * size.height;

    final zeroPaint = Paint()..color = SonaGlass.line..strokeWidth = 1;
    canvas.drawLine(Offset(0, y(0)), Offset(size.width, y(0)), zeroPaint);

    final path = Path()..moveTo(x(0), y(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(x(i), y(values[i]));
    }
    canvas.drawPath(path, Paint()
      ..color = SonaGlass.deep ..style = PaintingStyle.stroke
      ..strokeWidth = 2 ..strokeCap = StrokeCap.round);

    if (paybackMonth != null && paybackMonth! <= months.length) {
      final px = x(paybackMonth! - 1);
      canvas.drawLine(Offset(px, 0), Offset(px, size.height),
          Paint()..color = SonaGlass.gold..strokeWidth = 1.4);
      canvas.drawCircle(Offset(px, y(values[paybackMonth! - 1])), 3.5, Paint()..color = SonaGlass.gold);
    }
  }

  @override
  bool shouldRepaint(covariant _ProjectionPainter old) =>
      old.months != months || old.paybackMonth != paybackMonth;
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
        color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.35))),
      child: Text(label, style: SonaGlass.label(size: 10, c: color, w: FontWeight.w800)),
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.analysis, required this.content, required this.norm,
      required this.onCopy, required this.onDelete, required this.onCancel,
      required this.onRetry, required this.onSource});
  final ProjectAnalysis analysis;
  final String content;
  final double Function(num) norm;
  final VoidCallback onCopy, onDelete, onRetry;
  final Future<void> Function() onCancel;
  final ValueChanged<String> onSource;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final date = a.createdAt == null ? null : DateFormat('dd/MM/yyyy HH:mm').format(a.createdAt!);
    final conf = norm(a.confidence);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 30, height: 30,
            decoration: BoxDecoration(color: SonaGlass.deep.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.account_balance_rounded, size: 16, color: SonaGlass.deep)),
          const SizedBox(width: 9),
          Expanded(child: Text(a.title ?? 'Modèle financier', style: SonaGlass.display(size: 14.5),
              maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          _StatusChip(status: a.status),
        ]),
        if (date != null || a.aiModelUsed != null) ...[
          const SizedBox(height: 6),
          Text([if (date != null) date, if (a.aiModelUsed != null) a.aiModelUsed!].join(' · '),
              style: SonaGlass.body(size: 10.5)),
        ],
        const SizedBox(height: 10),
        if (a.isRunning) ...[
          GlassProgress(value: a.progress <= 0 ? 0.04 : norm(a.progress)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Génération en cours…', style: SonaGlass.body(size: 12))),
            TextButton(onPressed: () => onCancel(), child: Text('Annuler', style: SonaGlass.label(size: 11.5, c: SonaGlass.danger))),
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
            MarkdownBody(data: content, selectable: true, shrinkWrap: true,
                styleSheet: _mdSheet(), onTapLink: (_, href, __) { if (href != null) onSource(href); })
          else
            Text('Résultat vide — relancez l’analyse.', style: SonaGlass.body(size: 12.5)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GlassProgress(value: conf, height: 5)),
            const SizedBox(width: 10),
            Text('Confiance déclarée : ${(conf * 100).round()} % (indicatif)',
                style: SonaGlass.label(size: 10, c: SonaGlass.soft)),
          ]),
          if (a.sources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in a.sources.take(8))
                GlassChip(icon: Icons.link_rounded,
                    label: Uri.tryParse(s)?.host.isNotEmpty == true ? Uri.parse(s).host : (s.length > 34 ? '${s.substring(0, 34)}…' : s),
                    onTap: () => onSource(s)),
            ]),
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
    final src = fact.sourceUrl ?? fact.sourceName;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(SonaGlass.rMd),
          border: Border.all(color: SonaGlass.line), boxShadow: SonaGlass.shadow(0.04)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(fact.content, style: SonaGlass.body(size: 12.5, c: SonaGlass.ink)),
        if (src != null && src.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(onTap: () => onSource(src),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.link_rounded, size: 12, color: SonaGlass.blue),
              const SizedBox(width: 5),
              Flexible(child: Text(fact.sourceName?.isNotEmpty == true ? fact.sourceName! : src,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SonaGlass.label(size: 10.5, c: SonaGlass.blue))),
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
          Text('• Calculs déterministes locaux, reproductibles à entrées identiques.\n'
              '• Les scénarios appliquent des facteurs explicites aux revenus et à la croissance.\n'
              '• Le runway est statique (sans croissance) ; la projection intègre la croissance saisie.\n'
              '• La VAN et le TRI dépendent du taux d’actualisation et de l’horizon choisis.\n'
              '• Ce sont des estimations fondées sur vos hypothèses — pas des données vérifiées.\n'
              '• L’IA commente les chiffres calculés ; elle ne produit pas le calcul.',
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
