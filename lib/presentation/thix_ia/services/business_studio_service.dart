import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/thix_ia_provider.dart';

class BizResult {
  const BizResult({required this.success, this.spec, this.pptxB64, this.provider, this.model, this.error});
  final bool success;
  final Map<String, dynamic>? spec;
  final String? pptxB64, provider, model, error;
}

class BusinessStudioService {
  BusinessStudioService(this._client);
  final SupabaseClient _client;

  Future<BizResult> _invoke(Map<String, dynamic> body) async {
    try {
      final res = await _client.functions.invoke('thix_business', body: body);
      final d = res.data;
      if (res.status != 200 || d is! Map) return BizResult(success: false, error: 'HTTP ${res.status}');
      final m = Map<String, dynamic>.from(d);
      return BizResult(
        success: m['success'] == true,
        spec: m['spec'] is Map ? Map<String, dynamic>.from(m['spec']) : null,
        pptxB64: m['pptx_b64']?.toString(),
        provider: m['provider']?.toString(), model: m['model']?.toString(), error: m['error']?.toString(),
      );
    } catch (e) {
      debugPrint('❌ BusinessStudio: $e');
      return BizResult(success: false, error: '$e');
    }
  }

  Future<BizResult> run(String action, Map<String, dynamic> digest,
          {String? instruction, String? callText, String provider = 'auto'}) =>
      _invoke({'action': action, 'digest': digest, 'provider': provider,
        if (instruction != null && instruction.isNotEmpty) 'instruction': instruction,
        if (callText != null && callText.isNotEmpty) 'call_text': callText});

  Future<BizResult> pptx(String title, List<Map<String, dynamic>> slides) =>
      _invoke({'action': 'pptx', 'title': title, 'slides': slides});
}

final businessStudioServiceProvider = Provider<BusinessStudioService>(
    (ref) => BusinessStudioService(ref.watch(supabaseClientProvider)));

// ═══════════════ MOTEUR FINANCIER — calculs purs, AUCUNE IA ═══════════════
class FinanceInputs {
  const FinanceInputs({
    this.initialCapital = 0, this.fundingTarget = 0, this.arpu = 0, this.varCost = 0,
    this.fixedMonthly = 0, this.customers0 = 0, this.growthPct = 0, this.churnPct = 0,
    this.months = 24, this.currency = r'$',
  });
  final double initialCapital, fundingTarget, arpu, varCost, fixedMonthly, customers0, growthPct, churnPct;
  final int months; final String currency;

  factory FinanceInputs.fromMap(Map m) => FinanceInputs(
        initialCapital: _d(m['initial_capital']), fundingTarget: _d(m['funding_target']),
        arpu: _d(m['arpu']), varCost: _d(m['var_cost']), fixedMonthly: _d(m['fixed_monthly']),
        customers0: _d(m['customers0']), growthPct: _d(m['growth_pct']), churnPct: _d(m['churn_pct']),
        months: (m['months'] is num ? (m['months'] as num).round() : 24).clamp(6, 60),
        currency: m['currency']?.toString() ?? r'$',
      );
  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
  Map<String, dynamic> toMap() => {'initial_capital': initialCapital, 'funding_target': fundingTarget,
      'arpu': arpu, 'var_cost': varCost, 'fixed_monthly': fixedMonthly, 'customers0': customers0,
      'growth_pct': growthPct, 'churn_pct': churnPct, 'months': months, 'currency': currency};
}

class FinanceRow {
  const FinanceRow(this.month, this.customers, this.revenue, this.costs, this.profit, this.cash);
  final int month; final double customers, revenue, costs, profit, cash;
  Map<String, dynamic> toMap() =>
      {'m': month, 'cust': customers, 'rev': revenue, 'cost': costs, 'profit': profit, 'cash': cash};
  factory FinanceRow.fromMap(Map m) => FinanceRow((m['m'] as num).round(), FinanceInputs._d(m['cust']),
      FinanceInputs._d(m['rev']), FinanceInputs._d(m['cost']), FinanceInputs._d(m['profit']), FinanceInputs._d(m['cash']));
}

class FinanceScenario {
  const FinanceScenario({required this.key, required this.label, required this.assumption,
    required this.rows, required this.year1Revenue, required this.year1Profit,
    required this.breakEvenMonth, required this.breakEvenUnits, required this.minCash});
  final String key, label, assumption;
  final List<FinanceRow> rows;
  final double year1Revenue, year1Profit, breakEvenUnits, minCash;
  final int? breakEvenMonth;
  Map<String, dynamic> toMap() => {'key': key, 'label': label, 'assumption': assumption,
      'rows': [for (final r in rows) r.toMap()], 'year1_revenue': year1Revenue, 'year1_profit': year1Profit,
      'breakeven_month': breakEvenMonth, 'breakeven_units': breakEvenUnits, 'min_cash': minCash};
  factory FinanceScenario.fromMap(Map m) => FinanceScenario(
      key: m['key']?.toString() ?? '', label: m['label']?.toString() ?? '',
      assumption: m['assumption']?.toString() ?? '',
      rows: [for (final r in (m['rows'] is List ? m['rows'] as List : const []).whereType<Map>()) FinanceRow.fromMap(r)],
      year1Revenue: FinanceInputs._d(m['year1_revenue']), year1Profit: FinanceInputs._d(m['year1_profit']),
      breakEvenMonth: m['breakeven_month'] is num ? (m['breakeven_month'] as num).round() : null,
      breakEvenUnits: FinanceInputs._d(m['breakeven_units']), minCash: FinanceInputs._d(m['min_cash']));
}

class FinanceEngine {
  static List<FinanceScenario> compute(FinanceInputs i) => [
        _scenario(i, 'prudent', 'Prudent', 'Croissance ×0.5 · clients initiaux ×0.7', 0.5, 0.7),
        _scenario(i, 'realistic', 'Réaliste', 'Hypothèses telles que saisies', 1, 1),
        _scenario(i, 'optimistic', 'Optimiste', 'Croissance ×1.4 (plafonnée 30 %/mois) · clients ×1.25', 1.4, 1.25),
      ];

  static FinanceScenario _scenario(FinanceInputs i, String key, String label, String note,
      double gMult, double cMult) {
    final g = math.min(0.30, (i.growthPct / 100) * gMult);
    final churn = i.churnPct / 100;
    var customers = i.customers0 * cMult;
    var cash = i.initialCapital + i.fundingTarget; // hypothèse : financement obtenu à M0
    var minCash = cash;
    int? beMonth;
    double y1Rev = 0, y1Profit = 0;
    final rows = <FinanceRow>[];
    for (var m = 1; m <= i.months; m++) {
      if (m > 1) customers = customers * (1 + g - churn);
      final rev = customers * i.arpu;
      final cost = customers * i.varCost + i.fixedMonthly;
      final profit = rev - cost;
      cash += profit;
      minCash = math.min(minCash, cash);
      if (beMonth == null && profit >= 0 && rev > 0) beMonth = m;
      if (m <= 12) { y1Rev += rev; y1Profit += profit; }
      rows.add(FinanceRow(m, customers, rev, cost, profit, cash));
    }
    final margin = i.arpu - i.varCost;
    final beUnits = margin > 0 ? i.fixedMonthly / margin : double.infinity;
    return FinanceScenario(key: key, label: label, assumption: note, rows: rows,
        year1Revenue: y1Rev, year1Profit: y1Profit, breakEvenMonth: beMonth,
        breakEvenUnits: beUnits, minCash: minCash);
  }

  /// Extraction heuristique de montants ($, USD, FC) — pour l'audit de cohérence.
  static List<(double, String)> extractMoney(String text) {
    final out = <(double, String)>[];
    final res = [
      RegExp(r'(?:\$|USD)\s*([\d][\d\s.,]*)(\s*[kKmM])?'),
      RegExp(r'([\d][\d\s.,]*)\s*([kKmM])?\s*(?:\$|USD|FC\b)', caseSensitive: false),
    ];
    for (final re in res) {
      for (final m in re.allMatches(text)) {
        var raw = (m.group(1) ?? '').replaceAll(RegExp(r'\s'), '');
        if (raw.isEmpty) continue;
        final hasComma = raw.contains(','), hasDot = raw.contains('.');
        if (hasComma && hasDot) {
          final lastC = raw.lastIndexOf(','), lastD = raw.lastIndexOf('.');
          if (lastC > lastD) { raw = raw.replaceAll('.', '').replaceAll(',', '.'); }
          else { raw = raw.replaceAll(',', ''); }
        } else if (hasComma || hasDot) {
          final sep = hasComma ? ',' : '.';
          final parts = raw.split(sep);
          if (parts.length == 2 && parts[1].length == 3) { raw = parts.join(); }
          else { raw = raw.replaceAll(sep, '.'); }
        }
        var v = double.tryParse(raw);
        if (v == null || v <= 0) continue;
        final suf = (m.group(2) ?? '').trim().toLowerCase();
        if (suf == 'k') v *= 1000;
        if (suf == 'm') v *= 1000000;
        out.add((v, m.group(0)!.trim()));
      }
    }
    return out;
  }
}
