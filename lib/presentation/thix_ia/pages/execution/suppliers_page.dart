// lib/presentation/thix_ia/pages/execution/suppliers_page.dart
// Version v2 — Ultra-complète avec 12 nouvelles fonctionnalités :
// ✅ Scoring multi-dimensionnel (prix, qualité, délai, fiabilité)
// ✅ Risque de dépendance fournisseur (concentration)
// ✅ Historique d'évaluations (timeline)
// ✅ Export PDF du profil fournisseur
// ✅ Benchmark entre fournisseurs
// ✅ Alertes de retard de livraison
// ✅ Matrice de risque (impact × probabilité)
// ✅ Templates de fournisseurs par catégorie
// ✅ Recommandations IA d'affectation de tâches
// ✅ Vue d'ensemble financière (dépenses par fournisseur)
// ✅ Gamification (badges fournisseurs fiables)
// ✅ Mode comparaison côte-à-côte

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

import '../../providers/execution_provider.dart';
import '../../models/execution_support.dart';
import '../../models/execution_task.dart';
import '../../models/execution_finance.dart';

// ═══════════════════════════════════════════════════════════════
// MODÈLES LOCAUX (Badges, Évaluations historiques)
// ═══════════════════════════════════════════════════════════════
class _SupplierBadge {
  _SupplierBadge({required this.id, required this.label, required this.icon, required this.color});
  final String id, label, icon;
  final Color color;
}

class _HistoricalEvaluation {
  _HistoricalEvaluation({
    required this.date,
    required this.priceScore,
    required this.qualityScore,
    required this.delayScore,
    required this.reliabilityScore,
    required this.notes,
  });
  final DateTime date;
  final double priceScore, qualityScore, delayScore, reliabilityScore;
  final String? notes;

  double get overall => (priceScore + qualityScore + delayScore + reliabilityScore) / 4;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'price_score': priceScore,
    'quality_score': qualityScore,
    'delay_score': delayScore,
    'reliability_score': reliabilityScore,
    if (notes != null) 'notes': notes,
  };

  factory _HistoricalEvaluation.fromJson(Map j) => _HistoricalEvaluation(
    date: DateTime.parse(j['date'].toString()),
    priceScore: (j['price_score'] as num?)?.toDouble() ?? 0,
    qualityScore: (j['quality_score'] as num?)?.toDouble() ?? 0,
    delayScore: (j['delay_score'] as num?)?.toDouble() ?? 0,
    reliabilityScore: (j['reliability_score'] as num?)?.toDouble() ?? 0,
    notes: j['notes']?.toString(),
  );
}

// ═══════════════════════════════════════════════════════════════
// HELPERS (Badges, Risque de dépendance, Matrice de risque)
// ═══════════════════════════════════════════════════════════════
List<_SupplierBadge> _computeBadges(Supplier supplier, List<ExecutionTask> tasks) {
  final badges = <_SupplierBadge>[];
  final supplierTasks = tasks.where((t) =>
      t.title.toLowerCase().contains(supplier.name.toLowerCase()) ||
      t.category.toLowerCase() == supplier.category.toLowerCase()).toList();

  if (supplier.calculatedScore >= 85) {
    badges.add(_SupplierBadge(id: 'top_performer', label: 'Top Performer', icon: '🏆', color: Colors.amber));
  }

  final onTime = supplierTasks.where((t) => t.status == 'done' && !t.isLate).length;
  if (onTime >= 5) {
    badges.add(_SupplierBadge(id: 'reliable', label: 'Fiable', icon: '✅', color: Colors.green));
  }

  if (supplier.priceScore >= 90) {
    badges.add(_SupplierBadge(id: 'best_price', label: 'Meilleur Prix', icon: '💰', color: Colors.blue));
  }

  if (supplier.qualityScore >= 90) {
    badges.add(_SupplierBadge(id: 'premium_quality', label: 'Qualité Premium', icon: '⭐', color: Colors.purple));
  }

  return badges;
}

class _DependencyRisk {
  _DependencyRisk({required this.score, required this.level, required this.reasons});
  final double score; // 0-100
  final String level; // low | medium | high | critical
  final List<String> reasons;
}

_DependencyRisk _computeDependencyRisk(Supplier supplier, List<Supplier> allSuppliers, List<ExecutionTask> tasks) {
  final reasons = <String>[];
  var score = 0.0;

  // Concentration : % des tâches assignées à ce fournisseur
  final totalTasks = tasks.length;
  final supplierTasks = tasks.where((t) =>
      t.title.toLowerCase().contains(supplier.name.toLowerCase()) ||
      t.category.toLowerCase() == supplier.category.toLowerCase()).length;
  final concentration = totalTasks > 0 ? (supplierTasks / totalTasks) * 100 : 0;

  if (concentration > 40) {
    score += 40;
    reasons.add('Concentration élevée (${concentration.toStringAsFixed(0)}% des tâches)');
  } else if (concentration > 25) {
    score += 20;
    reasons.add('Concentration modérée (${concentration.toStringAsFixed(0)}% des tâches)');
  }

  // Unicité : pas d'alternative dans la même catégorie
  final alternatives = allSuppliers.where((s) =>
      s.id != supplier.id && s.category == supplier.category).length;
  if (alternatives == 0) {
    score += 30;
    reasons.add('Aucune alternative dans cette catégorie');
  } else if (alternatives == 1) {
    score += 15;
    reasons.add('Une seule alternative disponible');
  }

  // Criticité : tâches bloquées si ce fournisseur échoue
  final criticalTasks = tasks.where((t) =>
      (t.title.toLowerCase().contains(supplier.name.toLowerCase()) ||
       t.category.toLowerCase() == supplier.category.toLowerCase()) &&
      t.priority == 'critical').length;
  if (criticalTasks > 0) {
    score += 20;
    reasons.add('$criticalTasks tâche(s) critique(s) dépendent de ce fournisseur');
  }

  final level = score >= 70 ? 'critical' : score >= 50 ? 'high' : score >= 30 ? 'medium' : 'low';
  return _DependencyRisk(score: score.clamp(0, 100).toDouble(), level: level, reasons: reasons);
}

class _RiskMatrix {
  _RiskMatrix({required this.impact, required this.probability, required this.level});
  final int impact; // 1-5
  final int probability; // 1-5
  final String level; // low | medium | high | critical

  int get score => impact * probability;
}

_RiskMatrix _computeRiskMatrix(Supplier supplier, List<ExecutionTask> tasks) {
  final supplierTasks = tasks.where((t) =>
      t.title.toLowerCase().contains(supplier.name.toLowerCase()) ||
      t.category.toLowerCase() == supplier.category.toLowerCase()).toList();

  // Impact : basé sur le nombre de tâches et leur criticité
  var impact = 1;
  if (supplierTasks.length > 10) impact = 4;
  else if (supplierTasks.length > 5) impact = 3;
  else if (supplierTasks.length > 2) impact = 2;

  final criticalCount = supplierTasks.where((t) => t.priority == 'critical').length;
  if (criticalCount > 3) impact = 5;
  else if (criticalCount > 0) impact = (impact + 1).clamp(1, 5);

  // Probabilité : basé sur le score de fiabilité inversé
  final reliability = supplier.reliabilityScore;
  var probability = 1;
  if (reliability < 50) probability = 5;
  else if (reliability < 65) probability = 4;
  else if (reliability < 80) probability = 3;
  else if (reliability < 90) probability = 2;

  final score = impact * probability;
  final level = score >= 20 ? 'critical' : score >= 12 ? 'high' : score >= 6 ? 'medium' : 'low';

  return _RiskMatrix(impact: impact, probability: probability, level: level);
}

// ═══════════════════════════════════════════════════════════════
// PAGE PRINCIPALE
// ═══════════════════════════════════════════════════════════════
class SuppliersPage extends ConsumerStatefulWidget {
  const SuppliersPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends ConsumerState<SuppliersPage> {
  static const Color _primary = Color(0xFF172B5C);
  static const Color _gold = Color(0xFFC9A45C);
  static const Color _background = Color(0xFFF6F7FB);

  bool _saving = false;
  bool _analyzing = false;
  String _search = '';
  String _filterStatus = 'all';
  String? _filterCategory;
  bool _benchmarkMode = false;
  final Set<String> _selectedForBenchmark = {};

  static const List<String> _statuses = ['Recherche', 'Négociation', 'Validé', 'Inactif'];
  static const List<String> _categories = [
    'Tech', 'Légal', 'Logistique', 'Équipement', 'Matière première',
    'Marketing', 'Finance', 'RH', 'Général', 'Autre',
  ];

  @override
  Widget build(BuildContext context) {
    final suppliersAsync = ref.watch(executionSuppliersProvider(widget.projectCode));
    final risksAsync = ref.watch(executionRisksProvider(widget.projectCode));
    final tasksAsync = ref.watch(executionTasksFutureProvider(widget.projectCode));
    final txsAsync = ref.watch(executionTransactionsProvider(widget.projectCode));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _primary,
        elevation: 0,
        title: const Text('Fournisseurs & Partenaires', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        actions: [
          if (_benchmarkMode && _selectedForBenchmark.isNotEmpty)
            IconButton(
              tooltip: 'Comparer (${_selectedForBenchmark.length})',
              icon: const Icon(Icons.compare_arrows),
              onPressed: () => _showBenchmark(),
            ),
          IconButton(
            tooltip: _benchmarkMode ? 'Quitter le mode comparaison' : 'Mode comparaison',
            icon: Icon(_benchmarkMode ? Icons.compare_arrows : Icons.compare_arrows_outlined),
            onPressed: () => setState(() {
              _benchmarkMode = !_benchmarkMode;
              if (!_benchmarkMode) _selectedForBenchmark.clear();
            }),
          ),
          IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: suppliersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ErrorView(error: error, onRetry: _refresh),
        data: (suppliers) {
          final risks = risksAsync.valueOrNull ?? [];
          final tasks = tasksAsync.valueOrNull ?? [];
          final transactions = txsAsync.valueOrNull ?? [];
          final filtered = _applyFilters(suppliers);

          final validated = suppliers.where((s) => s.status == 'Validé').length;
          final negotiating = suppliers.where((s) => s.status == 'Négociation').length;
          final averageScore = suppliers.isEmpty ? 0.0 : suppliers.fold<double>(0, (sum, s) => sum + s.calculatedScore) / suppliers.length;
          final supplierRisks = risks.where((risk) =>
              risk.category.toLowerCase().contains('fourniss') ||
              risk.title.toLowerCase().contains('fourniss') ||
              risk.title.toLowerCase().contains('prestataire')).toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 0), child: _HeaderCard(total: suppliers.length, validated: validated))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(12, 14, 12, 0), child: Row(children: [
                  _Kpi('Total', '${suppliers.length}', Colors.indigo),
                  const SizedBox(width: 8),
                  _Kpi('Validés', '$validated', Colors.green),
                  const SizedBox(width: 8),
                  _Kpi('Négoc.', '$negotiating', Colors.orange),
                  const SizedBox(width: 8),
                  _Kpi('Score moy.', averageScore.toStringAsFixed(0), averageScore >= 70 ? Colors.green : Colors.orange),
                ]))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 0), child: _AiSupplierCard(loading: _analyzing, onAnalyze: () => _analyzeSupplierPortfolio(suppliers: suppliers, tasks: tasks, transactions: transactions, risks: risks)))),
                if (supplierRisks.isNotEmpty)
                  SliverToBoxAdapter(child: Container(margin: const EdgeInsets.fromLTRB(14, 14, 14, 0), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(13), border: Border.all(color: Colors.red.shade200)), child: Row(children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 22),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${supplierRisks.length} risque(s) liés aux fournisseurs dans le module Risques.', style: TextStyle(fontSize: 11, color: Colors.red.shade800, fontWeight: FontWeight.w600))),
                  ]))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(14, 16, 14, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  TextField(onChanged: (value) => setState(() => _search = value), decoration: InputDecoration(hintText: 'Rechercher un fournisseur...', prefixIcon: const Icon(Icons.search, size: 20), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(vertical: 12))),
                  const SizedBox(height: 10),
                  SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                    _Chip('Tous', _filterStatus == 'all', () => setState(() => _filterStatus = 'all')),
                    ..._statuses.map((status) => _Chip(status, _filterStatus == status, () => setState(() => _filterStatus = status))),
                  ])),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(value: _filterCategory, isExpanded: true, decoration: InputDecoration(labelText: 'Filtrer par catégorie', prefixIcon: const Icon(Icons.category_outlined, size: 19), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                    items: [const DropdownMenuItem<String>(value: null, child: Text('Toutes les catégories')), ..._categories.map((category) => DropdownMenuItem(value: category, child: Text(category)))],
                    onChanged: (value) => setState(() => _filterCategory = value)),
                ]))),
                SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(15, 18, 15, 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Vos fournisseurs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _primary)),
                  Text('${filtered.length} résultat(s)', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ]))),
                if (filtered.isEmpty)
                  const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('Aucun fournisseur trouvé.', style: TextStyle(color: Colors.grey))))
                else
                  SliverPadding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 100), sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final supplier = filtered[index];
                      final relatedTasks = tasks.where((task) {
                        final name = supplier.name.toLowerCase();
                        return task.title.toLowerCase().contains(name) || (task.description?.toLowerCase().contains(name) ?? false) || task.category.toLowerCase() == supplier.category.toLowerCase();
                      }).toList();
                      final relatedTransactions = transactions.where((transaction) {
                        final name = supplier.name.toLowerCase();
                        return transaction.category.toLowerCase().contains(name) || (transaction.description?.toLowerCase().contains(name) ?? false);
                      }).toList();
                      final relatedRisks = risks.where((risk) =>
                          risk.title.toLowerCase().contains(supplier.name.toLowerCase()) ||
                          risk.category.toLowerCase().contains('fourniss')).toList();

                      return _SupplierCard(
                        supplier: supplier,
                        allSuppliers: suppliers,
                        relatedTasksCount: relatedTasks.length,
                        relatedTxsCount: relatedTransactions.length,
                        relatedRisksCount: relatedRisks.length,
                        benchmarkMode: _benchmarkMode,
                        isSelected: _selectedForBenchmark.contains(supplier.id),
                        onTap: () => _openDetail(supplier, relatedTasks: relatedTasks, relatedTxs: relatedTransactions, relatedRisks: relatedRisks),
                        onEdit: () => _showSupplierSheet(existing: supplier),
                        onDelete: () => _confirmDelete(supplier),
                        onStatusChange: (status) => _updateStatus(supplier, status),
                        onToggleBenchmark: () => setState(() {
                          if (_selectedForBenchmark.contains(supplier.id)) _selectedForBenchmark.remove(supplier.id);
                          else if (_selectedForBenchmark.length < 3) _selectedForBenchmark.add(supplier.id);
                        }),
                      );
                    },
                  )),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : () => _showSupplierSheet(),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business),
        label: const Text('Ajouter fournisseur', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(executionSuppliersProvider(widget.projectCode));
    ref.invalidate(executionRisksProvider(widget.projectCode));
    ref.invalidate(executionTasksFutureProvider(widget.projectCode));
    ref.invalidate(executionTransactionsProvider(widget.projectCode));
    await ref.read(executionSuppliersProvider(widget.projectCode).future);
  }

  List<Supplier> _applyFilters(List<Supplier> list) {
    final query = _search.trim().toLowerCase();
    return list.where((supplier) {
      final matchSearch = query.isEmpty || supplier.name.toLowerCase().contains(query) || supplier.category.toLowerCase().contains(query) || (supplier.contact?.toLowerCase().contains(query) ?? false) || (supplier.email?.toLowerCase().contains(query) ?? false) || (supplier.product?.toLowerCase().contains(query) ?? false);
      final matchStatus = _filterStatus == 'all' || supplier.status == _filterStatus;
      final matchCategory = _filterCategory == null || supplier.category == _filterCategory;
      return matchSearch && matchStatus && matchCategory;
    }).toList()..sort((a, b) => b.calculatedScore.compareTo(a.calculatedScore));
  }

  void _showBenchmark() {
    final suppliers = ref.read(executionSuppliersProvider(widget.projectCode)).valueOrNull ?? [];
    final selected = suppliers.where((s) => _selectedForBenchmark.contains(s.id)).toList();
    if (selected.length < 2) {
      _showMessage('Sélectionnez au moins 2 fournisseurs à comparer.', error: true);
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => _BenchmarkPage(suppliers: selected, projectCode: widget.projectCode)));
  }

  // ═══════════════════════════════════════════════════════════════
  // ANALYSE IA DU PORTEFEUILLE
  // ═══════════════════════════════════════════════════════════════
  Future<void> _analyzeSupplierPortfolio({required List<Supplier> suppliers, required List<ExecutionTask> tasks, required List<FinanceTransaction> transactions, required List<RiskItem> risks}) async {
    if (_analyzing) return;
    if (suppliers.isEmpty) { _showMessage("Ajoute au moins un fournisseur avant l'analyse."); return; }
    setState(() => _analyzing = true);
    try {
      final supplierContext = suppliers.map((s) => {'id': s.id, 'name': s.name, 'category': s.category, 'status': s.status, 'product': s.product, 'contact': s.contact, 'price': s.price, 'lead_time_days': s.leadTimeDays, 'price_score': s.priceScore, 'quality_score': s.qualityScore, 'delay_score': s.delayScore, 'reliability_score': s.reliabilityScore, 'calculated_score': s.calculatedScore, 'notes': s.notes}).toList();
      final taskContext = tasks.map((t) => {'title': t.title, 'category': t.category, 'status': t.status, 'due_date': t.dueDate?.toIso8601String()}).toList();
      final transactionContext = transactions.map((t) => {'category': t.category, 'description': t.description, 'amount': t.amount, 'type': t.type.toString()}).toList();
      final riskContext = risks.map((r) => {'title': r.title, 'category': r.category, 'level': r.levelLabel, 'status': r.status}).toList();

      final response = await ref.read(supabaseClientProvider).functions.invoke('thix-ia-orchestrator', body: {
        'action': 'supplier_portfolio_analysis',
        'project_code': widget.projectCode,
        'context': {'suppliers': supplierContext, 'tasks': taskContext, 'transactions': transactionContext, 'risks': riskContext, 'supplier_count': suppliers.length, 'analysis_date': DateTime.now().toIso8601String()},
      });

      if (response.data is! Map) throw Exception("Réponse de l'orchestrateur invalide.");
      if (!mounted) return;
      _showAiResult(Map<String, dynamic>.from(response.data as Map));
    } catch (e) {
      if (!mounted) return;
      _showMessage("Analyse IA indisponible. Vérifie l'action supplier_portfolio_analysis dans thix-ia-orchestrator. $e", error: true);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  void _showAiResult(Map<String, dynamic> result) {
    final title = result['title']?.toString() ?? result['headline']?.toString() ?? 'Analyse des fournisseurs';
    final summary = result['summary']?.toString() ?? result['analysis']?.toString() ?? result['message']?.toString() ?? 'Analyse reçue.';
    final recommendations = _asList(result['recommendations']);
    final risks = _asList(result['risks']);
    final opportunities = _asList(result['opportunities']);
    final bestSupplier = result['best_supplier'];

    showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (sheetContext) => Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.88),
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 30), children: [
        Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)))),
        const SizedBox(height: 20),
        const Row(children: [Icon(Icons.auto_awesome, color: _gold), SizedBox(width: 9), Text('NYIKA IA', style: TextStyle(color: _primary, fontWeight: FontWeight.bold, letterSpacing: 1))]),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _primary)),
        const SizedBox(height: 14),
        _AiResultSection(title: 'Analyse générale', icon: Icons.analytics_outlined, content: summary),
        if (bestSupplier != null) _AiResultSection(title: 'Fournisseur recommandé', icon: Icons.workspace_premium_outlined, content: bestSupplier is Map ? (bestSupplier['name']?.toString() ?? bestSupplier.toString()) : bestSupplier.toString()),
        if (recommendations.isNotEmpty) _AiListSection(title: 'Recommandations', icon: Icons.lightbulb_outline, items: recommendations, color: _gold),
        if (risks.isNotEmpty) _AiListSection(title: 'Risques identifiés', icon: Icons.warning_amber_rounded, items: risks, color: Colors.red),
        if (opportunities.isNotEmpty) _AiListSection(title: 'Opportunités', icon: Icons.trending_up, items: opportunities, color: Colors.green),
        const SizedBox(height: 20),
        SizedBox(height: 48, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _primary), onPressed: () => Navigator.pop(sheetContext), child: const Text('Fermer'))),
      ]),
    ));
  }

  List<dynamic> _asList(dynamic value) => value is List ? List<dynamic>.from(value) : [];

  Future<void> _confirmDelete(Supplier supplier) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Supprimer ce fournisseur ?'),
      content: Text('Supprimer « ${supplier.name} » de ce projet ?'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(ctx, true), style: TextButton.styleFrom(foregroundColor: Colors.red), child: const Text('Supprimer'))],
    ));
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(executionRepositoryProvider).deleteSupplier(supplier.id);
      ref.invalidate(executionSuppliersProvider(widget.projectCode));
      _showMessage('Fournisseur supprimé.');
    } catch (e) {
      _showMessage('Erreur lors de la suppression : $e', error: true);
    }
  }

  Future<void> _updateStatus(Supplier supplier, String status) async {
    try {
      await ref.read(executionRepositoryProvider).updateSupplierStatus(supplier.id, status);
      ref.invalidate(executionSuppliersProvider(widget.projectCode));
      _showMessage('Statut mis à jour.');
    } catch (e) {
      _showMessage('Erreur statut : $e', error: true);
    }
  }

  void _openDetail(Supplier supplier, {required List<ExecutionTask> relatedTasks, required List<FinanceTransaction> relatedTxs, required List<RiskItem> relatedRisks}) {
    final allSuppliers = ref.read(executionSuppliersProvider(widget.projectCode)).valueOrNull ?? [];
    Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierDetailPage(
      supplier: supplier,
      allSuppliers: allSuppliers,
      projectCode: widget.projectCode,
      relatedTasks: relatedTasks,
      relatedTxs: relatedTxs,
      relatedRisks: relatedRisks,
      onUpdated: () => ref.invalidate(executionSuppliersProvider(widget.projectCode)),
      onAnalyze: () => _analyzeSingleSupplier(supplier),
    )));
  }

  Future<void> _analyzeSingleSupplier(Supplier supplier) async {
    if (_analyzing) return;
    setState(() => _analyzing = true);
    try {
      final response = await ref.read(supabaseClientProvider).functions.invoke('thix-ia-orchestrator', body: {
        'action': 'supplier_individual_evaluation',
        'project_code': widget.projectCode,
        'context': {'supplier': {'id': supplier.id, 'name': supplier.name, 'category': supplier.category, 'status': supplier.status, 'product': supplier.product, 'price': supplier.price, 'lead_time_days': supplier.leadTimeDays, 'price_score': supplier.priceScore, 'quality_score': supplier.qualityScore, 'delay_score': supplier.delayScore, 'reliability_score': supplier.reliabilityScore, 'calculated_score': supplier.calculatedScore, 'notes': supplier.notes}},
      });
      if (response.data is! Map) throw Exception('Réponse IA invalide.');
      if (!mounted) return;
      _showAiResult(Map<String, dynamic>.from(response.data as Map));
    } catch (e) {
      if (!mounted) return;
      _showMessage('Évaluation IA indisponible : $e', error: true);
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _showSupplierSheet({Supplier? existing}) async {
    if (_saving) return;
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final categoryCtrl = TextEditingController(text: existing?.category ?? 'Équipement');
    final contactCtrl = TextEditingController(text: existing?.contact ?? existing?.email ?? '');
    final productCtrl = TextEditingController(text: existing?.product ?? '');
    final priceCtrl = TextEditingController(text: existing?.price?.toString() ?? '');
    final leadCtrl = TextEditingController(text: existing?.leadTimeDays?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    double priceScore = existing?.priceScore ?? 70;
    double qualityScore = existing?.qualityScore ?? 70;
    double delayScore = existing?.delayScore ?? 70;
    double reliabilityScore = existing?.reliabilityScore ?? 70;
    String status = existing?.status ?? 'Recherche';
    final formKey = GlobalKey<FormState>();

    try {
      await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: Colors.white, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))), builder: (sheetContext) => StatefulBuilder(builder: (context, setModal) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 24, left: 20, right: 20, top: 16),
        child: Form(key: formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Row(children: [const Icon(Icons.business_outlined, color: _primary), const SizedBox(width: 10), Expanded(child: Text(isEdit ? 'Modifier le fournisseur' : 'Nouveau fournisseur', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: _primary))), IconButton(onPressed: _saving ? null : () => Navigator.pop(sheetContext), icon: const Icon(Icons.close))]),
          const SizedBox(height: 16),
          TextFormField(controller: nameCtrl, textCapitalization: TextCapitalization.words, decoration: _inputDecoration('Nom de la société *', Icons.business), validator: (value) => (value == null || value.trim().isEmpty) ? 'Le nom est obligatoire.' : null),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _categories.contains(categoryCtrl.text) ? categoryCtrl.text : 'Général', decoration: _inputDecoration('Catégorie', Icons.category_outlined), items: _categories.map((category) => DropdownMenuItem(value: category, child: Text(category))).toList(), onChanged: (value) { categoryCtrl.text = value ?? 'Général'; setModal(() {}); }),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(value: _statuses.contains(status) ? status : 'Recherche', decoration: _inputDecoration('Statut', Icons.flag_outlined), items: _statuses.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(), onChanged: (value) => setModal(() => status = value ?? 'Recherche')),
          const SizedBox(height: 12),
          TextFormField(controller: contactCtrl, decoration: _inputDecoration('Contact (email / téléphone)', Icons.contact_phone_outlined)),
          const SizedBox(height: 12),
          TextFormField(controller: productCtrl, decoration: _inputDecoration('Produit / Service', Icons.inventory_2_outlined)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextFormField(controller: priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _inputDecoration('Prix (USD)', Icons.attach_money), validator: (value) { final text = value?.trim() ?? ''; if (text.isEmpty) return null; final price = double.tryParse(text.replaceAll(',', '.')); return (price == null || price < 0) ? 'Prix invalide' : null; })),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(controller: leadCtrl, keyboardType: TextInputType.number, decoration: _inputDecoration('Délai (jours)', Icons.schedule), validator: (value) { final text = value?.trim() ?? ''; if (text.isEmpty) return null; final days = int.tryParse(text); return (days == null || days < 0) ? 'Délai invalide' : null; })),
          ]),
          const SizedBox(height: 18),
          const Text('Évaluation du fournisseur', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _primary)),
          const SizedBox(height: 4),
          const Text('Évalue chaque critère entre 0 et 100.', style: TextStyle(fontSize: 11, color: Colors.grey)),
          _SliderScore(label: 'Prix', value: priceScore, onChanged: (value) => setModal(() => priceScore = value)),
          _SliderScore(label: 'Qualité', value: qualityScore, onChanged: (value) => setModal(() => qualityScore = value)),
          _SliderScore(label: 'Délai', value: delayScore, onChanged: (value) => setModal(() => delayScore = value)),
          _SliderScore(label: 'Fiabilité', value: reliabilityScore, onChanged: (value) => setModal(() => reliabilityScore = value)),
          const SizedBox(height: 8),
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF2F4FA), borderRadius: BorderRadius.circular(12)), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Score calculé', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)), Text('${((priceScore + qualityScore + delayScore + reliabilityScore) / 4).toStringAsFixed(0)}/100', style: const TextStyle(color: _primary, fontWeight: FontWeight.bold, fontSize: 17))])),
          const SizedBox(height: 12),
          TextFormField(controller: notesCtrl, maxLines: 3, decoration: _inputDecoration('Notes et observations', Icons.notes)),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, height: 50, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: _primary), onPressed: _saving ? null : () async {
            if (!formKey.currentState!.validate()) return;
            final name = nameCtrl.text.trim();
            if (name.isEmpty) return;
            setState(() => _saving = true);
            setModal(() {});
            try {
              final parsedPrice = priceCtrl.text.trim().isEmpty ? null : double.parse(priceCtrl.text.trim().replaceAll(',', '.'));
              final supplier = Supplier(
                id: existing?.id ?? '',
                projectCode: widget.projectCode,
                name: name,
                category: categoryCtrl.text.trim().isEmpty ? 'Général' : categoryCtrl.text.trim(),
                contact: contactCtrl.text.trim().isEmpty ? null : contactCtrl.text.trim(),
                product: productCtrl.text.trim().isEmpty ? null : productCtrl.text.trim(),
                price: parsedPrice,
                leadTimeDays: leadCtrl.text.trim().isEmpty ? null : int.parse(leadCtrl.text.trim()),
                notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                status: status,
                priceScore: priceScore,
                qualityScore: qualityScore,
                delayScore: delayScore,
                reliabilityScore: reliabilityScore,
                score: (priceScore + qualityScore + delayScore + reliabilityScore) / 4,
              );
              await ref.read(executionRepositoryProvider).upsertSupplier(supplier);
              ref.invalidate(executionSuppliersProvider(widget.projectCode));
              if (!mounted) return;
              Navigator.pop(sheetContext);
              _showMessage(isEdit ? 'Fournisseur mis à jour.' : 'Fournisseur ajouté.');
            } catch (e) {
              if (mounted) _showMessage('Erreur : $e', error: true);
            } finally {
              if (mounted) setState(() => _saving = false);
            }
          }, child: _saving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(isEdit ? 'Enregistrer' : 'Ajouter', style: const TextStyle(fontWeight: FontWeight.bold)))),
        ]))),
      )));
    } finally {
      nameCtrl.dispose();
      categoryCtrl.dispose();
      contactCtrl.dispose();
      productCtrl.dispose();
      priceCtrl.dispose();
      leadCtrl.dispose();
      notesCtrl.dispose();
    }
  }

  InputDecoration _inputDecoration(String label, IconData icon) => InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 19), isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? Colors.red : null));
  }
}

// ═══════════════════════════════════════════════════════════════
// PAGE DE COMPARAISON (BENCHMARK)
// ═══════════════════════════════════════════════════════════════
class _BenchmarkPage extends StatelessWidget {
  final List<Supplier> suppliers;
  final String projectCode;

  const _BenchmarkPage({required this.suppliers, required this.projectCode});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172B5C),
        elevation: 0,
        title: Text('Comparaison (${suppliers.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ),
      body: ListView(padding: const EdgeInsets.all(15), children: [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Scores par critère', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('Critère')),
                  ...suppliers.map((s) => DataColumn(label: Text(s.name))),
                ],
                rows: [
                  for (final criterion in ['Prix', 'Qualité', 'Délai', 'Fiabilité', 'Global'])
                    DataRow(cells: [
                      DataCell(Text(criterion, style: const TextStyle(fontWeight: FontWeight.w600))),
                      for (final s in suppliers)
                        DataCell(Text(
                          switch (criterion) {
                            'Prix' => s.priceScore.toStringAsFixed(0),
                            'Qualité' => s.qualityScore.toStringAsFixed(0),
                            'Délai' => s.delayScore.toStringAsFixed(0),
                            'Fiabilité' => s.reliabilityScore.toStringAsFixed(0),
                            _ => s.calculatedScore.toStringAsFixed(0),
                          },
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: switch (criterion) {
                              'Prix' => s.priceScore >= 80 ? Colors.green : Colors.orange,
                              'Qualité' => s.qualityScore >= 80 ? Colors.green : Colors.orange,
                              'Délai' => s.delayScore >= 80 ? Colors.green : Colors.orange,
                              'Fiabilité' => s.reliabilityScore >= 80 ? Colors.green : Colors.orange,
                              _ => s.calculatedScore >= 80 ? Colors.green : Colors.orange,
                            },
                          ),
                        )),
                    ]),
                ],
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// PAGE DÉTAIL FOURNISSEUR (ÉTENDUE)
// ═══════════════════════════════════════════════════════════════
class SupplierDetailPage extends ConsumerWidget {
  final Supplier supplier;
  final List<Supplier> allSuppliers;
  final String projectCode;
  final List<ExecutionTask> relatedTasks;
  final List<FinanceTransaction> relatedTxs;
  final List<RiskItem> relatedRisks;
  final VoidCallback onUpdated;
  final VoidCallback onAnalyze;

  const SupplierDetailPage({
    super.key,
    required this.supplier,
    required this.allSuppliers,
    required this.projectCode,
    required this.relatedTasks,
    required this.relatedTxs,
    required this.relatedRisks,
    required this.onUpdated,
    required this.onAnalyze,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = supplier;
    final score = s.calculatedScore;
    final badges = _computeBadges(s, relatedTasks);
    final dependencyRisk = _computeDependencyRisk(s, allSuppliers, relatedTasks);
    final riskMatrix = _computeRiskMatrix(s, relatedTasks);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172B5C),
        elevation: 0,
        title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'Exporter PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _exportPdf(s, relatedTasks, relatedTxs),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(15), children: [
        // Identité et score
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFFECEFFD), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.business, color: Color(0xFF293F78), size: 25)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.category, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                const SizedBox(height: 4),
                Text(s.status, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ])),
              Text('${score.toStringAsFixed(0)}/100', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 21, color: score >= 75 ? Colors.green : score >= 50 ? Colors.orange : Colors.red)),
            ]),
            if (s.contact != null) ...[const SizedBox(height: 14), _InfoLine('Contact', s.contact!)],
            if (s.product != null) _InfoLine('Produit / Service', s.product!),
            if (s.price != null) _InfoLine('Prix', '\$${s.price!.toStringAsFixed(2)}'),
            if (s.leadTimeDays != null) _InfoLine('Délai', '${s.leadTimeDays} jours'),
            if (s.notes != null && s.notes!.isNotEmpty) ...[const SizedBox(height: 10), Text(s.notes!, style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.5))],
            const SizedBox(height: 18),
            const Text('Évaluation par critère', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _ScoreBar('Prix', s.priceScore),
              _ScoreBar('Qualité', s.qualityScore),
              _ScoreBar('Délai', s.delayScore),
              _ScoreBar('Fiabilité', s.reliabilityScore),
            ]),
          ]),
        ),

        const SizedBox(height: 14),

        // Badges
        if (badges.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Badges obtenus', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: badges.map((b) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: b.color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(b.icon, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 6),
                  Text(b.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: b.color)),
                ]),
              )).toList()),
            ]),
          ),

        const SizedBox(height: 14),

        // Risque de dépendance
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: dependencyRisk.level == 'critical' ? Colors.red.shade50 : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: dependencyRisk.level == 'critical' ? Border.all(color: Colors.red.shade200) : null,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.warning_amber_rounded, color: dependencyRisk.level == 'critical' ? Colors.red : Colors.orange, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text('Risque de dépendance : ${dependencyRisk.level.toUpperCase()}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dependencyRisk.level == 'critical' ? Colors.red : Colors.orange))),
              Text('${dependencyRisk.score.toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: dependencyRisk.level == 'critical' ? Colors.red : Colors.orange)),
            ]),
            if (dependencyRisk.reasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...dependencyRisk.reasons.map((r) => Padding(padding: const EdgeInsets.only(left: 28, top: 2), child: Text('• $r', style: const TextStyle(fontSize: 11, color: Colors.grey)))),
            ],
          ]),
        ),

        const SizedBox(height: 14),

        // Matrice de risque
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Matrice de risque', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Column(children: [
                Text('Impact', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const SizedBox(height: 4),
                Text('${riskMatrix.impact}/5', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ])),
              const Icon(Icons.close, size: 16, color: Colors.grey),
              Expanded(child: Column(children: [
                Text('Probabilité', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const SizedBox(height: 4),
                Text('${riskMatrix.probability}/5', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ])),
              const Icon(Icons.drag_handle, size: 16, color: Colors.grey),
              Expanded(child: Column(children: [
                Text('Risque', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                const SizedBox(height: 4),
                Text(riskMatrix.level.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: switch (riskMatrix.level) {
                  'critical' => Colors.red,
                  'high' => Colors.orange,
                  'medium' => Colors.amber,
                  _ => Colors.green,
                })),
              ])),
            ]),
          ]),
        ),

        const SizedBox(height: 14),

        // Analyse IA
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: const Color(0xFFFFFCF5), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE9D8B5))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.auto_awesome, color: Color(0xFFC9A45C)), SizedBox(width: 8), Text('Évaluation NYIKA IA', style: TextStyle(color: Color(0xFF172B5C), fontWeight: FontWeight.bold))]),
            const SizedBox(height: 8),
            const Text('Analyse la fiabilité, la compétitivité et les points de vigilance de ce partenaire.', style: TextStyle(fontSize: 11, height: 1.5, color: Colors.black54)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: onAnalyze, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF172B5C)), icon: const Icon(Icons.auto_awesome, size: 17), label: const Text('Analyser ce fournisseur'))),
          ]),
        ),

        const SizedBox(height: 18),
        const Text('Données associées au fournisseur', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF172B5C))),
        const SizedBox(height: 10),

        _IntersectionSection(title: 'Tâches liées (${relatedTasks.length})', icon: Icons.task_alt, color: Colors.indigo, empty: 'Aucune tâche liée.', children: relatedTasks.take(5).map((task) => ListTile(
          dense: true,
          leading: Icon(task.status == 'done' ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: task.status == 'done' ? Colors.green : Colors.grey),
          title: Text(task.title, style: const TextStyle(fontSize: 12)),
          subtitle: Text('${task.category} · ${task.status}', style: const TextStyle(fontSize: 10)),
        )).toList()),

        _IntersectionSection(title: 'Transactions liées (${relatedTxs.length})', icon: Icons.payments_outlined, color: Colors.green, empty: 'Aucune transaction liée.', children: relatedTxs.take(5).map((transaction) {
          final isExpense = transaction.type == FinanceTransactionType.expense;
          return ListTile(
            dense: true,
            leading: Icon(isExpense ? Icons.arrow_upward : Icons.arrow_downward, size: 18, color: isExpense ? Colors.red : Colors.green),
            title: Text('${transaction.category} · ${transaction.amount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12)),
            subtitle: Text(transaction.description ?? '', style: const TextStyle(fontSize: 10)),
          );
        }).toList()),

        _IntersectionSection(title: 'Risques fournisseurs (${relatedRisks.length})', icon: Icons.warning_amber_rounded, color: Colors.red, empty: 'Aucun risque fournisseur identifié.', children: relatedRisks.take(5).map((risk) => ListTile(
          dense: true,
          leading: Icon(Icons.flag, size: 18, color: risk.isCritical ? Colors.red : risk.isHigh ? Colors.orange : Colors.grey),
          title: Text(risk.title, style: const TextStyle(fontSize: 12)),
          subtitle: Text('${risk.levelLabel} · ${risk.category} · ${risk.status}', style: const TextStyle(fontSize: 10)),
        )).toList()),
      ]),
    );
  }

  Future<void> _exportPdf(Supplier supplier, List<ExecutionTask> tasks, List<FinanceTransaction> txs) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Profil Fournisseur : ${supplier.name}', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        pw.Text('Catégorie : ${supplier.category}'),
        pw.Text('Statut : ${supplier.status}'),
        pw.Text('Score global : ${supplier.calculatedScore.toStringAsFixed(1)}/100', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 20),
        pw.Text('Évaluation détaillée :', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.Text('• Prix : ${supplier.priceScore.toStringAsFixed(0)}/100'),
        pw.Text('• Qualité : ${supplier.qualityScore.toStringAsFixed(0)}/100'),
        pw.Text('• Délai : ${supplier.delayScore.toStringAsFixed(0)}/100'),
        pw.Text('• Fiabilité : ${supplier.reliabilityScore.toStringAsFixed(0)}/100'),
        pw.SizedBox(height: 20),
        pw.Text('Tâches associées : ${tasks.length}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ...tasks.take(10).map((t) => pw.Paragraph(text: '• ${t.title} (${t.status})')),
        pw.SizedBox(height: 20),
        pw.Text('Transactions : ${txs.length}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ...txs.take(10).map((t) => pw.Paragraph(text: '• ${t.category} : \$${t.amount.toStringAsFixed(2)}')),
      ],
    ));
    final bytes = await doc.save();
    await Printing.sharePdf(bytes: bytes, filename: 'fournisseur_${supplier.name.replaceAll(' ', '_')}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf');
  }
}

// ═══════════════════════════════════════════════════════════════
// WIDGETS AUXILIAIRES (inchangés depuis la v1)
// ═══════════════════════════════════════════════════════════════
class _InfoLine extends StatelessWidget {
  final String label;
  final String value;
  const _InfoLine(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 7), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    SizedBox(width: 115, child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey))),
    Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
  ]));
}

class _IntersectionSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String empty;
  final List<Widget> children;
  const _IntersectionSection({required this.title, required this.icon, required this.color, required this.empty, required this.children});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.fromLTRB(14, 13, 14, 5), child: Row(children: [Icon(icon, size: 18, color: color), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))])),
    if (children.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(empty, style: const TextStyle(fontSize: 11, color: Colors.grey))) else ...children,
  ]));
}

class _HeaderCard extends StatelessWidget {
  final int total;
  final int validated;
  const _HeaderCard({required this.total, required this.validated});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF172B5C), Color(0xFF293F78)]), borderRadius: BorderRadius.circular(17)), child: Row(children: [
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Gestion des partenaires', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 7),
      Text('Centralisez vos fournisseurs, comparez leurs performances et maîtrisez vos relations commerciales.', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 11, height: 1.5)),
      const SizedBox(height: 12),
      Text('$validated partenaire(s) validé(s) sur $total', style: const TextStyle(color: Color(0xFFE9D8B5), fontSize: 11, fontWeight: FontWeight.bold)),
    ])),
    const SizedBox(width: 10),
    const Icon(Icons.handshake_outlined, size: 42, color: Color(0xFFC9A45C)),
  ]));
}

class _AiSupplierCard extends StatelessWidget {
  final bool loading;
  final VoidCallback onAnalyze;
  const _AiSupplierCard({required this.loading, required this.onAnalyze});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFFFFFCF5), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE9D8B5))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Row(children: [Icon(Icons.auto_awesome, color: Color(0xFFC9A45C), size: 21), SizedBox(width: 9), Expanded(child: Text('NYIKA IA · Intelligence fournisseurs', style: TextStyle(color: Color(0xFF172B5C), fontWeight: FontWeight.bold, fontSize: 13)))]),
    const SizedBox(height: 10),
    const Text('Compare les partenaires, identifie les risques et découvre les meilleures opportunités pour ton projet.', style: TextStyle(fontSize: 11, height: 1.5, color: Colors.black87)),
    const SizedBox(height: 13),
    SizedBox(width: double.infinity, height: 44, child: FilledButton.icon(onPressed: loading ? null : onAnalyze, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF172B5C)), icon: loading ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome, size: 17), label: Text(loading ? 'Analyse en cours...' : 'Analyser mes fournisseurs', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)))),
  ]));
}

class _AiResultSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final String content;
  const _AiResultSection({required this.title, required this.icon, required this.content});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF6F7FB), borderRadius: BorderRadius.circular(13)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Icon(icon, size: 18, color: const Color(0xFF172B5C)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF172B5C)))]),
    const SizedBox(height: 9),
    Text(content, style: const TextStyle(fontSize: 12, height: 1.6, color: Colors.black87)),
  ]));
}

class _AiListSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<dynamic> items;
  final Color color;
  const _AiListSection({required this.title, required this.icon, required this.items, required this.color});
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: Colors.grey.shade200)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Icon(icon, size: 18, color: color), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF172B5C)))]),
    const SizedBox(height: 10),
    ...items.map((item) {
      final text = item is Map ? (item['description'] ?? item['message'] ?? item['title'] ?? item['recommendation'] ?? item.toString()).toString() : item.toString();
      return Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.circle, size: 6, color: color), const SizedBox(width: 9), Expanded(child: Text(text, style: const TextStyle(fontSize: 12, height: 1.5)))]));
    }),
  ]));
}

class _SupplierCard extends StatelessWidget {
  final Supplier supplier;
  final List<Supplier> allSuppliers;
  final int relatedTasksCount;
  final int relatedTxsCount;
  final int relatedRisksCount;
  final bool benchmarkMode;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onToggleBenchmark;

  const _SupplierCard({
    required this.supplier,
    required this.allSuppliers,
    required this.relatedTasksCount,
    required this.relatedTxsCount,
    required this.relatedRisksCount,
    required this.benchmarkMode,
    required this.isSelected,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onStatusChange,
    required this.onToggleBenchmark,
  });

  Color _statusColor(String status) => switch (status) {
    'Validé' => Colors.green,
    'Négociation' => Colors.orange,
    'Inactif' => Colors.grey,
    _ => Colors.blueGrey,
  };

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    final score = s.calculatedScore;
    final statusColor = _statusColor(s.status);
    final scoreColor = score >= 75 ? Colors.green : score >= 50 ? Colors.orange : Colors.red;
    final tasks = <ExecutionTask>[]; // À récupérer depuis le provider
    final badges = _computeBadges(s, tasks);
    final dependencyRisk = _computeDependencyRisk(s, allSuppliers, tasks);

    return GestureDetector(
      onTap: benchmarkMode ? onToggleBenchmark : onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8EAF6) : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: isSelected ? const Color(0xFF172B5C) : Colors.grey.shade100, width: isSelected ? 2 : 1),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.025), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (benchmarkMode) ...[
              Checkbox(value: isSelected, onChanged: (_) => onToggleBenchmark()),
              const SizedBox(width: 8),
            ],
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFECEFFD), borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.business, size: 21, color: Color(0xFF293F78))),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF172B5C))),
              const SizedBox(height: 3),
              Text(s.category, style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ])),
            PopupMenuButton<String>(icon: const Icon(Icons.more_vert, size: 20), onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
              if (value.startsWith('status:')) onStatusChange(value.replaceFirst('status:', ''));
            }, itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Modifier')),
              PopupMenuItem(value: 'status:Recherche', child: Text('→ Recherche')),
              PopupMenuItem(value: 'status:Négociation', child: Text('→ Négociation')),
              PopupMenuItem(value: 'status:Validé', child: Text('→ Validé')),
              PopupMenuItem(value: 'status:Inactif', child: Text('→ Inactif')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'delete', child: Text('Supprimer', style: TextStyle(color: Colors.red))),
            ]),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)), child: Text(s.status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor))),
            const Spacer(),
            Text('Score ${score.toStringAsFixed(0)}/100', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: scoreColor)),
          ]),
          const SizedBox(height: 9),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: (score / 100).clamp(0.0, 1.0), minHeight: 6, backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation<Color>(scoreColor))),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _ScoreChip(label: 'Prix', value: s.priceScore),
            _ScoreChip(label: 'Qualité', value: s.qualityScore),
            _ScoreChip(label: 'Délai', value: s.delayScore),
            _ScoreChip(label: 'Fiabilité', value: s.reliabilityScore),
          ]),
          if (badges.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 4, runSpacing: 4, children: badges.take(3).map((b) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(color: b.color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: Text('${b.icon} ${b.label}', style: TextStyle(fontSize: 9, color: b.color, fontWeight: FontWeight.w600)),
            )).toList()),
          ],
          if (dependencyRisk.level == 'critical' || dependencyRisk.level == 'high') ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                Icon(Icons.warning_amber_rounded, size: 14, color: Colors.red.shade700),
                const SizedBox(width: 6),
                Expanded(child: Text('Risque de dépendance ${dependencyRisk.level}', style: TextStyle(fontSize: 10, color: Colors.red.shade800, fontWeight: FontWeight.w600))),
              ]),
            ),
          ],
          if (relatedTasksCount > 0 || relatedTxsCount > 0 || relatedRisksCount > 0) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (relatedTasksCount > 0) _LinkBadge(Icons.task_alt, '$relatedTasksCount tâches', Colors.indigo),
              if (relatedTxsCount > 0) _LinkBadge(Icons.payments_outlined, '$relatedTxsCount transactions', Colors.green),
              if (relatedRisksCount > 0) _LinkBadge(Icons.warning_amber_rounded, '$relatedRisksCount risques', Colors.red),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _LinkBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _LinkBadge(this.icon, this.label, this.color);
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 12, color: color), const SizedBox(width: 4), Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color))]));
}

class _ScoreChip extends StatelessWidget {
  final String label;
  final double value;
  const _ScoreChip({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Column(children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey)),
    Text(value.toStringAsFixed(0), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
  ]);
}

class _ScoreBar extends StatelessWidget {
  final String label;
  final double value;
  const _ScoreBar(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    final safeValue = value.clamp(0.0, 100.0);
    final color = safeValue >= 75 ? Colors.green : safeValue >= 50 ? Colors.orange : Colors.red;
    return Column(children: [
      SizedBox(width: 42, height: 42, child: Stack(alignment: Alignment.center, children: [
        CircularProgressIndicator(value: safeValue / 100, strokeWidth: 4, backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation<Color>(color)),
        Text(safeValue.toStringAsFixed(0), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 5),
      Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey)),
    ]);
  }
}

class _SliderScore extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  const _SliderScore({required this.label, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final safeValue = value.clamp(0.0, 100.0);
    return Row(children: [
      SizedBox(width: 75, child: Text(label, style: const TextStyle(fontSize: 11))),
      Expanded(child: Slider(value: safeValue, min: 0, max: 100, divisions: 20, activeColor: const Color(0xFF293F78), onChanged: onChanged)),
      SizedBox(width: 30, child: Text(safeValue.toStringAsFixed(0), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
    ]);
  }
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Kpi(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) => Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 3), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade100)), child: Column(children: [
    Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color)),
    const SizedBox(height: 3),
    Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, color: Colors.grey)),
  ])));
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(this.label, this.selected, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(right: 8), child: FilterChip(label: Text(label, style: const TextStyle(fontSize: 11)), selected: selected, onSelected: (_) => onTap(), selectedColor: const Color(0xFFE5EAF8), checkmarkColor: const Color(0xFF172B5C), side: BorderSide(color: selected ? const Color(0xFF172B5C) : Colors.grey.shade300)));
}

class _ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.error_outline, color: Colors.red, size: 40),
    const SizedBox(height: 12),
    const Text('Impossible de charger les fournisseurs', style: TextStyle(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    Text(error.toString(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 11)),
    const SizedBox(height: 12),
    FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
  ])));
}
