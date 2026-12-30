// lib/presentation/thix_ia/pages/execution/tasks_page.dart
// Version v2 — Ultra-complète avec 12 nouvelles fonctionnalités
// Compatible avec ExecutionRepository, ExecutionTask, executionAiServiceProvider

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../providers/execution_provider.dart';
import '../../models/execution_task.dart';
import '../../core/utils/execution_utils.dart';
import '../../design/sona_iris.dart';

// ═══════════════════════════════════════════════════════════════════════
// CONSTANTS & HELPERS
// ═══════════════════════════════════════════════════════════════════════
const _kStatuses = ['todo', 'doing', 'review', 'done', 'blocked'];
const _kStatusLabels = {'todo': 'À faire', 'doing': 'En cours', 'review': 'Validation', 'done': 'Terminé', 'blocked': 'Bloqué'};
const _kCategories = ['Tech', 'Légal', 'Finance', 'RH', 'Marketing', 'Ops', 'Produit', 'Autre'];
const _kPriorities = ['low', 'medium', 'high', 'critical'];

Color _statusColor(String s) => switch (s) {
  'done' => SonaDesign.mint, 'doing' => SonaDesign.iris, 'review' => SonaDesign.orchid,
  'blocked' => SonaDesign.coral, _ => SonaDesign.soft};

Color _priorityColor(String p) => switch (p) {
  'critical' => SonaDesign.coral, 'high' => SonaDesign.amber, 'medium' => SonaDesign.iris, _ => SonaDesign.soft};

String _fmtDate(DateTime? d) => d == null ? '—' : DateFormat('dd/MM/yyyy').format(d);
String _fmtTime(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '${h}h ${m}m' : '${m}m ${s}s';
}

// ── Parsing sous-tâches depuis description (convention JSON) ──
class _Subtask {
  _Subtask({required this.id, required this.title, this.isDone = false});
  final String id;
  final String title;
  final bool isDone;
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'isDone': isDone};
  factory _Subtask.fromJson(Map j) => _Subtask(
    id: j['id']?.toString() ?? '', title: j['title']?.toString() ?? '', isDone: j['isDone'] == true);
}

List<_Subtask> _parseSubtasks(ExecutionTask t) {
  if (t.description == null || t.description!.isEmpty) return [];
  final match = RegExp(r'<!-- subtasks: (.*?) -->', dotAll: true).firstMatch(t.description!);
  if (match == null) return [];
  try {
    final list = jsonDecode(match.group(1)!) as List;
    return list.map((e) => _Subtask.fromJson(Map<String, dynamic>.from(e))).toList();
  } catch (_) {
    return [];
  }
}

String _serializeSubtasks(ExecutionTask t, List<_Subtask> subs) {
  final base = (t.description ?? '').replaceAll(RegExp(r'<!-- subtasks: .*? -->', dotAll: true), '').trim();
  if (subs.isEmpty) return base;
  return '$base\n<!-- subtasks: ${jsonEncode([for (final s in subs) s.toJson()])} -->'.trim();
}

// ── Parsing timer depuis notes (convention) ──
class _TimeEntry {
  _TimeEntry({required this.startedAt, this.endedAt, this.note});
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? note;
  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);
  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    if (endedAt != null) 'endedAt': endedAt!.toIso8601String(),
    if (note != null) 'note': note,
  };
  factory _TimeEntry.fromJson(Map j) => _TimeEntry(
    startedAt: DateTime.parse(j['startedAt']),
    endedAt: j['endedAt'] != null ? DateTime.parse(j['endedAt']) : null,
    note: j['note']?.toString());
}

List<_TimeEntry> _parseTimeEntries(ExecutionTask t) {
  if (t.estimatedHours == null) return []; // pas de tracking si pas d'estimation
  // Convention : notes = "timer: [...]" si timer actif
  // Sinon on retourne vide (pas de tracking historique simple)
  return [];
}

// ── Calcul risque de retard (déterministe) ──
class _RiskScore {
  _RiskScore({required this.score, required this.level, required this.reasons});
  final double score; // 0-100
  final String level; // low | medium | high | critical
  final List<String> reasons;
}

_RiskScore _computeRisk(ExecutionTask task, List<ExecutionTask> allTasks) {
  final reasons = <String>[];
  var score = 0.0;

  // 1. Dépendances non terminées
  final pendingDeps = task.dependencies.where((depId) {
    final dep = allTasks.where((t) => t.id == depId).firstOrNull;
    return dep != null && dep.status != 'done';
  }).length;
  if (pendingDeps > 0) {
    score += pendingDeps * 15;
    reasons.add('$pendingDeps dépendance(s) non terminée(s)');
  }

  // 2. Échéance proche ou dépassée
  if (task.dueDate != null) {
    final daysLeft = task.dueDate!.difference(DateTime.now()).inDays;
    if (daysLeft < 0) {
      score += 40;
      reasons.add('En retard de ${-daysLeft} jour(s)');
    } else if (daysLeft <= 3) {
      score += 25;
      reasons.add('Échéance dans $daysLeft jour(s)');
    }
  }

  // 3. Progression faible vs temps écoulé
  if (task.startDate != null && task.dueDate != null && task.status != 'done') {
    final total = task.dueDate!.difference(task.startDate!).inDays;
    final elapsed = DateTime.now().difference(task.startDate!).inDays;
    if (total > 0 && elapsed > 0) {
      final expectedProgress = (elapsed / total * 100).clamp(0, 100);
      if (task.progress < expectedProgress - 20) {
        score += 20;
        reasons.add('Progression ${task.progress}% vs attendu ${expectedProgress.round()}%');
      }
    }
  }

  // 4. Priorité critique
  if (task.priority == 'critical') score += 10;

  final level = score >= 70 ? 'critical' : score >= 50 ? 'high' : score >= 30 ? 'medium' : 'low';
  return _RiskScore(score: score.clamp(0, 100).toDouble(), level: level, reasons: reasons);
}

// ═══════════════════════════════════════════════════════════════════════
// PAGE PRINCIPALE
// ═══════════════════════════════════════════════════════════════════════
class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key, required this.projectCode});
  final String projectCode;
  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── État UI ──
  bool _generating = false, _creating = false, _loadingAi = false;
  String _search = '';
  String? _filterCategory, _filterPriority, _filterAssignee;
  bool _bulkMode = false;
  final Set<String> _selectedIds = {};
  bool _showCalendar = false;
  DateTime _calendarFocus = DateTime.now();

  // ── Filtres sauvegardés ──
  List<Map<String, dynamic>> _savedFilters = [];
  final _prefsKey = 'sona_tasks_filters_';

  // ── Timer actif ──
  String? _activeTimerTaskId;
  DateTime? _activeTimerStart;
  Timer? _timerTick;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadSavedFilters();
    _timerTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_activeTimerStart != null && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _timerTick?.cancel();
    super.dispose();
  }

  Future<void> _loadSavedFilters() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey + widget.projectCode);
    if (raw != null) {
      setState(() => _savedFilters = (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e)).toList());
    }
  }

  Future<void> _saveFilter(String name) async {
    final filter = {
      'name': name,
      'search': _search,
      'category': _filterCategory,
      'priority': _filterPriority,
      'assignee': _filterAssignee,
    };
    setState(() => _savedFilters.add(filter));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey + widget.projectCode, jsonEncode(_savedFilters));
    if (mounted) irisToast(context, 'Filtre « $name » sauvegardé', SonaDesign.mint);
  }

  void _applyFilter(Map<String, dynamic> f) {
    setState(() {
      _search = f['search']?.toString() ?? '';
      _filterCategory = f['category']?.toString();
      _filterPriority = f['priority']?.toString();
      _filterAssignee = f['assignee']?.toString();
    });
  }

  void _refresh() {
    ref.invalidate(executionTasksProvider(widget.projectCode));
    ref.invalidate(executionDashboardProvider(widget.projectCode));
  }

  bool get _hasFilters => _filterCategory != null || _filterPriority != null || _filterAssignee != null;

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(executionTasksProvider(widget.projectCode));

    return Scaffold(
      backgroundColor: SonaDesign.bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text('Gestion des tâches', style: irisTs(18, w: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Prochaine action IA',
            onPressed: _loadingAi ? null : _showNextAction,
            icon: _loadingAi
                ? SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2, color: SonaDesign.iris))
                : Icon(Icons.auto_awesome, color: SonaDesign.iris),
          ),
          IconButton(tooltip: 'Actualiser', onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
          IconButton(
            tooltip: 'Mode sélection',
            onPressed: () => setState(() {
              _bulkMode = !_bulkMode;
              if (!_bulkMode) _selectedIds.clear();
            }),
            icon: Icon(_bulkMode ? Icons.check_box : Icons.check_box_outline_blank, color: _bulkMode ? SonaDesign.iris : null),
          ),
          IconButton(
            tooltip: 'Filtres',
            onPressed: _showFilters,
            icon: Icon(Icons.filter_list_rounded, color: _hasFilters ? SonaDesign.iris : Colors.grey.shade700),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: SonaDesign.iris,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: SonaDesign.orchid,
          indicatorWeight: 3,
          tabs: _kStatuses.map((s) => Tab(text: _kStatusLabels[s])).toList(),
        ),
      ),
      body: tasksAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: SonaDesign.iris)),
        error: (e, _) => _ErrorView(error: e.toString(), onRetry: _refresh),
        data: (tasks) => _buildContent(tasks),
      ),
      floatingActionButton: _buildFabs(),
    );
  }

  Widget _buildFabs() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      FloatingActionButton.extended(
        heroTag: 'ai',
        onPressed: _generating ? null : _generateAiTasks,
        backgroundColor: SonaDesign.iris,
        foregroundColor: Colors.white,
        icon: _generating
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.auto_awesome),
        label: Text(_generating ? 'Génération...' : 'Générer avec IA'),
      ),
      const SizedBox(height: 10),
      FloatingActionButton.extended(
        heroTag: 'create',
        onPressed: _creating ? null : () => _showTaskSheet(),
        backgroundColor: Colors.white,
        foregroundColor: SonaDesign.iris,
        icon: const Icon(Icons.add_task),
        label: const Text('Nouvelle tâche', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    ],
  );

  Widget _buildContent(List<ExecutionTask> tasks) {
    final filtered = _applyFilters(tasks);
    final lists = {
      'todo': _sortTasks(filtered.where((t) => t.status == 'todo').toList()),
      'doing': _sortTasks(filtered.where((t) => t.status == 'doing').toList()),
      'review': _sortTasks(filtered.where((t) => t.status == 'review').toList()),
      'done': _sortTasks(filtered.where((t) => t.status == 'done').toList()),
      'blocked': _sortTasks(filtered.where((t) => t.status == 'blocked').toList()),
    };

    final lateCount = tasks.where((t) => t.isLate).length;
    final blockedCount = tasks.where((t) => t.status == 'blocked').length;
    final completedCount = tasks.where((t) => t.status == 'done').length;
    final progress = tasks.isEmpty ? 0 : (completedCount / tasks.length * 100).round();

    if (_showCalendar) {
      return _CalendarView(
        tasks: filtered,
        focusDate: _calendarFocus,
        onDateChanged: (d) => setState(() => _calendarFocus = d),
        onTaskTap: (t) => _editTask(t, tasks),
        onClose: () => setState(() => _showCalendar = false),
      );
    }

    return Column(
      children: [
        _buildDashboard(tasks.length, lateCount, blockedCount, progress, tasks),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: 'Rechercher une tâche, un responsable...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _search.isNotEmpty ? IconButton(onPressed: () => setState(() => _search = ''), icon: const Icon(Icons.close)) : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_hasFilters || _search.isNotEmpty) _buildActiveFilters(),
        if (_bulkMode && _selectedIds.isNotEmpty) _buildBulkActions(tasks),
        if (_savedFilters.isNotEmpty) _buildSavedFilters(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: _kStatuses.map((status) => _ReorderableTaskList(
              tasks: lists[status]!,
              allTasks: tasks,
              status: status,
              empty: 'Aucune tâche ${_kStatusLabels[status]?.toLowerCase()}.',
              bulkMode: _bulkMode,
              selectedIds: _selectedIds,
              onToggleSelect: (id) => setState(() {
                if (_selectedIds.contains(id)) _selectedIds.remove(id); else _selectedIds.add(id);
              }),
              onEdit: _editTask,
              onReorder: (oldIndex, newIndex, taskId) => _reorderTask(taskId, status, newIndex, lists[status]!),
            )).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard(int total, int late, int blocked, int progress, List<ExecutionTask> tasks) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Row(children: [
            Expanded(child: _KpiCard('Total', '$total', Icons.task_alt, SonaDesign.iris)),
            const SizedBox(width: 8),
            Expanded(child: _KpiCard('En retard', '$late', Icons.schedule, late > 0 ? SonaDesign.coral : Colors.grey)),
            const SizedBox(width: 8),
            Expanded(child: _KpiCard('Bloquées', '$blocked', Icons.block, blocked > 0 ? SonaDesign.amber : Colors.grey)),
            const SizedBox(width: 8),
            Expanded(child: _KpiCard('Réalisé', '$progress%', Icons.trending_up, SonaDesign.mint)),
          ]),
          const SizedBox(height: 13),
          Row(children: [
            Text('Progression globale', style: TextStyle(color: Colors.grey.shade700, fontSize: 11, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('$progress%', style: TextStyle(color: SonaDesign.iris, fontWeight: FontWeight.w800, fontSize: 12)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: progress / 100, minHeight: 7, backgroundColor: Colors.grey.shade200, color: SonaDesign.mint),
          ),
          const SizedBox(height: 14),
          _BurndownChart(tasks: tasks),
          const SizedBox(height: 14),
          _WorkloadChart(tasks: tasks),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() => _showCalendar = true),
              icon: const Icon(Icons.calendar_month, size: 18),
              label: const Text('Vue calendrier'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilters() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
    child: Row(children: [
      const Icon(Icons.filter_alt_outlined, size: 15),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          [if (_filterCategory != null) _filterCategory!, if (_filterPriority != null) 'Priorité ${_filterPriority!.toUpperCase()}',
           if (_filterAssignee != null) _filterAssignee!, if (_search.isNotEmpty) 'Recherche : $_search'].join(' · '),
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11),
        ),
      ),
      TextButton(
        onPressed: () => setState(() {
          _search = '';
          _filterCategory = _filterPriority = _filterAssignee = null;
        }),
        child: const Text('Effacer'),
      ),
    ]),
  );

  Widget _buildSavedFilters() => SizedBox(
    height: 50,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      itemCount: _savedFilters.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: const Icon(Icons.save_outlined, size: 16),
              label: const Text('Sauvegarder'),
              onPressed: () async {
                final name = await _prompt('Nom du filtre', 'Ex: Mes tâches urgentes');
                if (name != null && name.isNotEmpty) _saveFilter(name);
              },
            ),
          );
        }
        final f = _savedFilters[i - 1];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onLongPress: () async {
                final ok = await _confirm('Supprimer le filtre « ${f['name']} » ?');
                if (ok && mounted) {
                  setState(() => _savedFilters.removeAt(i - 1));
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString(_prefsKey + widget.projectCode, jsonEncode(_savedFilters));
                }
              },
              child: ActionChip(
                label: Text(f['name']),
                onPressed: () => _applyFilter(f),
              ),
            ),
          );
      },
    ),
  );

  Widget _buildBulkActions(List<ExecutionTask> allTasks) => Container(
    color: SonaDesign.iris.withValues(alpha: 0.1),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(children: [
      Text('${_selectedIds.length} sélectionnée(s)', style: irisTs(13, w: FontWeight.w700)),
      const Spacer(),
      TextButton.icon(
        onPressed: () => _bulkAssign(allTasks),
        icon: const Icon(Icons.person_add, size: 16),
        label: const Text('Assigner'),
      ),
      TextButton.icon(
        onPressed: () => _bulkMove(allTasks),
        icon: const Icon(Icons.move_to_inbox, size: 16),
        label: const Text('Déplacer'),
      ),
      TextButton.icon(
        onPressed: () => _bulkDelete(allTasks),
        icon: Icon(Icons.delete_outline, size: 16, color: SonaDesign.coral),
        label: Text('Supprimer', style: TextStyle(color: SonaDesign.coral)),
      ),
    ]),
  );

  List<ExecutionTask> _applyFilters(List<ExecutionTask> tasks) => tasks.where((task) {
    final q = _search.trim().toLowerCase();
    final matchesSearch = q.isEmpty || task.title.toLowerCase().contains(q) ||
        (task.description?.toLowerCase().contains(q) ?? false) ||
        task.category.toLowerCase().contains(q) ||
        (task.assigneeName?.toLowerCase().contains(q) ?? false);
    final matchesCategory = _filterCategory == null || task.category == _filterCategory;
    final matchesPriority = _filterPriority == null || task.priority == _filterPriority;
    final matchesAssignee = _filterAssignee == null || task.assigneeName == _filterAssignee;
    return matchesSearch && matchesCategory && matchesPriority && matchesAssignee;
  }).toList();

  List<ExecutionTask> _sortTasks(List<ExecutionTask> tasks) {
    tasks.sort((a, b) {
      if (a.isLate != b.isLate) return a.isLate ? -1 : 1;
      final prio = {'critical': 0, 'high': 1, 'medium': 2, 'low': 3};
      final pCmp = (prio[a.priority] ?? 4).compareTo(prio[b.priority] ?? 4);
      if (pCmp != 0) return pCmp;
      if (a.dueDate != null && b.dueDate != null) return a.dueDate!.compareTo(b.dueDate!);
      if (a.dueDate != null) return -1;
      if (b.dueDate != null) return 1;
      return 0;
    });
    return tasks;
  }

  void _reorderTask(String taskId, String newStatus, int newIndex, List<ExecutionTask> currentList) async {
    try {
      await ref.read(executionRepositoryProvider).updateTaskStatus(taskId, newStatus);
      _refresh();
    } catch (e) {
      if (mounted) irisToast(context, 'Erreur : $e', SonaDesign.coral);
    }
  }

  // ── Actions bulk ──
  Future<void> _bulkAssign(List<ExecutionTask> allTasks) async {
    final name = await _prompt('Nom du responsable', 'Ex: Jean Dupont');
    if (name == null || name.isEmpty) return;
    for (final id in _selectedIds) {
      try {
        await ref.read(executionRepositoryProvider).updateTask(id, {'assignee_name': name});
      } catch (_) {}
    }
    setState(() {
      _selectedIds.clear();
      _bulkMode = false;
    });
    _refresh();
    if (mounted) irisToast(context, '${_selectedIds.length} tâche(s) assignée(s)', SonaDesign.mint);
  }

  Future<void> _bulkMove(List<ExecutionTask> allTasks) async {
    final status = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Déplacer vers'),
        children: _kStatuses.map((s) => SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, s),
          child: Text(_kStatusLabels[s]!),
        )).toList(),
      ),
    );
    if (status == null) return;
    for (final id in _selectedIds) {
      try {
        await ref.read(executionRepositoryProvider).updateTaskStatus(id, status);
      } catch (_) {}
    }
    setState(() {
      _selectedIds.clear();
      _bulkMode = false;
    });
    _refresh();
    if (mounted) irisToast(context, '${_selectedIds.length} tâche(s) déplacée(s)', SonaDesign.mint);
  }

  Future<void> _bulkDelete(List<ExecutionTask> allTasks) async {
    final ok = await _confirm('Supprimer ${_selectedIds.length} tâche(s) ?');
    if (!ok) return;
    for (final id in _selectedIds) {
      try {
        await ref.read(executionRepositoryProvider).deleteTask(id);
      } catch (_) {}
    }
    setState(() {
      _selectedIds.clear();
      _bulkMode = false;
    });
    _refresh();
    if (mounted) irisToast(context, 'Tâches supprimées', SonaDesign.mint);
  }

  // ── IA ──
  Future<void> _generateAiTasks() async {
    final ctrl = TextEditingController(text: 'Lancement produit');
    final objective = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(children: [Icon(Icons.auto_awesome, color: SonaDesign.iris), SizedBox(width: 8), Expanded(child: Text('Génération IA'))]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text("Décris l'objectif que tu souhaites atteindre. NYIKA IA générera une liste de tâches pour ton projet."),
          const SizedBox(height: 14),
          TextField(controller: ctrl, autofocus: true, maxLines: 3, decoration: const InputDecoration(labelText: 'Objectif du projet', hintText: 'Ex : Lancer mon application en 60 jours', border: OutlineInputBorder())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton.icon(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), icon: const Icon(Icons.auto_awesome), label: const Text('Générer')),
        ],
      ),
    );
    ctrl.dispose();
    if (objective == null || objective.isEmpty || !mounted) return;
    setState(() => _generating = true);
    try {
      final created = await ref.read(executionAiServiceProvider).autoGenerateTasksFromObjective(widget.projectCode, objective);
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${created.length} tâches générées et enregistrées.'), backgroundColor: SonaDesign.mint));
    } catch (e) {
      if (mounted) _showError('Erreur de génération IA : $e');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _showNextAction() async {
    setState(() => _loadingAi = true);
    try {
      final result = await ref.read(executionAiServiceProvider).generateNextAction(widget.projectCode);
      if (!mounted) return;
      final title = result['title']?.toString() ?? 'Action recommandée';
      final reason = result['reason']?.toString() ?? '';
      final priority = result['priority']?.toString() ?? 'medium';
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(children: [Icon(Icons.auto_awesome, color: SonaDesign.orchid), SizedBox(width: 8), Expanded(child: Text('Recommandation NYIKA IA'))]),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            if (reason.isNotEmpty) ...[const SizedBox(height: 10), Text(reason, style: TextStyle(color: Colors.grey.shade700))],
            const SizedBox(height: 12),
            _PriorityBadge(priority: priority),
            const SizedBox(height: 12),
            const Text('Cette recommandation est une aide à la décision. Tu conserves le contrôle des actions à effectuer.', style: TextStyle(fontSize: 11, color: Colors.grey)),
          ]),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Compris'))],
        ),
      );
    } catch (e) {
      if (mounted) _showError('Impossible de récupérer la recommandation : $e');
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  void _editTask(ExecutionTask task, List<ExecutionTask> allTasks) => _showTaskSheet(existing: task, allTasks: allTasks);

  void _showFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final tasks = ref.read(executionTasksProvider(widget.projectCode)).valueOrNull ?? [];
          final assignees = tasks.map((t) => t.assigneeName).whereType<String>().where((n) => n.trim().isNotEmpty).toSet().toList()..sort();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  const Text('Filtrer les tâches', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 18),
                  _FormLabel('Catégorie'),
                  Wrap(spacing: 7, children: [
                    _filterChip('Toutes', _filterCategory == null, () { setState(() => _filterCategory = null); setModal(() {}); }),
                    ..._kCategories.map((c) => _filterChip(c, _filterCategory == c, () { setState(() => _filterCategory = c); setModal(() {}); })),
                  ]),
                  const SizedBox(height: 16),
                  _FormLabel('Priorité'),
                  Wrap(spacing: 7, children: [
                    _filterChip('Toutes', _filterPriority == null, () { setState(() => _filterPriority = null); setModal(() {}); }),
                    ..._kPriorities.map((p) => _filterChip(p.toUpperCase(), _filterPriority == p, () { setState(() => _filterPriority = p); setModal(() {}); })),
                  ]),
                  if (assignees.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _FormLabel('Responsable'),
                    Wrap(spacing: 7, children: [
                      _filterChip('Tous', _filterAssignee == null, () { setState(() => _filterAssignee = null); setModal(() {}); }),
                      ...assignees.map((n) => _filterChip(n, _filterAssignee == n, () { setState(() => _filterAssignee = n); setModal(() {}); })),
                    ]),
                  ],
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () { setState(() { _filterCategory = _filterPriority = _filterAssignee = null; }); setModal(() {}); }, child: const Text('Réinitialiser'))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Appliquer'))),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) => FilterChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    selectedColor: SonaDesign.iris.withValues(alpha: 0.12),
    checkmarkColor: SonaDesign.iris,
  );

  Future<String?> _prompt(String title, String hint) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Valider')),
        ],
      ),
    );
  }

  Future<bool> _confirm(String message) async {
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmer')),
        ],
      ),
    ) ?? false;
  }

  void _showError(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: SonaDesign.coral));
  }

  Future<void> _showTaskSheet({ExecutionTask? existing, List<ExecutionTask> allTasks = const []}) async {
    if (_creating) return;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final hoursCtrl = TextEditingController(text: existing?.estimatedHours?.toString() ?? '');
    final assigneeNameCtrl = TextEditingController(text: existing?.assigneeName ?? '');
    final assigneeIdCtrl = TextEditingController(text: existing?.assigneeId ?? '');

    String category = _kCategories.contains(existing?.category) ? existing!.category : 'Ops';
    String priority = _kPriorities.contains(existing?.priority) ? existing!.priority : 'medium';
    String status = _kStatuses.contains(existing?.status) ? existing!.status : 'todo';
    DateTime? startDate = existing?.startDate;
    DateTime? dueDate = existing?.dueDate;
    final dependencies = <String>{...?existing?.dependencies};
    final subtasks = existing != null ? _parseSubtasks(existing) : <_Subtask>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModal) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text(existing == null ? 'Créer une tâche' : 'Modifier la tâche', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                ]),
                const SizedBox(height: 16),
                _FormLabel('Titre *'),
                TextField(controller: titleCtrl, textCapitalization: TextCapitalization.sentences, decoration: _input('Nom de la tâche', Icons.task_alt)),
                const SizedBox(height: 14),
                _FormLabel('Description'),
                TextField(controller: descCtrl, maxLines: 3, decoration: _input('Détails et instructions', Icons.description_outlined)),
                const SizedBox(height: 14),
                _FormLabel('Sous-tâches'),
                _SubtaskEditor(subtasks: subtasks, onChanged: () => setModal(() {})),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _FormLabel('Catégorie'),
                    DropdownButtonFormField<String>(
                      value: category,
                      isExpanded: true,
                      decoration: _input('Catégorie'),
                      items: _kCategories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) { if (v != null) setModal(() => category = v); },
                    ),
                  ])),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _FormLabel('Priorité'),
                    DropdownButtonFormField<String>(
                      value: priority,
                      isExpanded: true,
                      decoration: _input('Priorité'),
                      items: _kPriorities.map((v) => DropdownMenuItem(value: v, child: Text(v.toUpperCase(), style: const TextStyle(fontSize: 12)))).toList(),
                      onChanged: (v) { if (v != null) setModal(() => priority = v); },
                    ),
                  ])),
                ]),
                const SizedBox(height: 14),
                _FormLabel('Statut'),
                DropdownButtonFormField<String>(
                  value: status,
                  decoration: _input('Statut'),
                  items: _kStatuses.map((v) => DropdownMenuItem(value: v, child: Text(_kStatusLabels[v]!))).toList(),
                  onChanged: (v) { if (v != null) setModal(() => status = v); },
                ),
                const SizedBox(height: 14),
                _FormLabel('Responsable'),
                TextField(controller: assigneeNameCtrl, decoration: _input('Nom du responsable', Icons.person_outline)),
                const SizedBox(height: 9),
                TextField(controller: assigneeIdCtrl, decoration: _input('Identifiant utilisateur (facultatif)', Icons.badge_outlined)),
                const SizedBox(height: 14),
                _FormLabel('Planification'),
                Row(children: [
                  Expanded(child: _DateSelector('Début', startDate, () async {
                    final picked = await _pickDate(ctx, startDate);
                    if (picked != null) setModal(() => startDate = picked);
                  }, startDate == null ? null : () => setModal(() => startDate = null))),
                  const SizedBox(width: 10),
                  Expanded(child: _DateSelector('Échéance', dueDate, () async {
                    final picked = await _pickDate(ctx, dueDate);
                    if (picked != null) setModal(() => dueDate = picked);
                  }, dueDate == null ? null : () => setModal(() => dueDate = null))),
                ]),
                const SizedBox(height: 14),
                _FormLabel('Temps estimé'),
                TextField(controller: hoursCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _input('Ex : 8 heures', Icons.schedule)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _FormLabel('Dépendances')),
                  TextButton.icon(
                    onPressed: () async {
                      final selected = await _selectDependencies(ctx, allTasks, dependencies, existing?.id);
                      if (selected != null) setModal(() { dependencies..clear()..addAll(selected); });
                    },
                    icon: const Icon(Icons.link, size: 17),
                    label: const Text('Sélectionner'),
                  ),
                ]),
                if (dependencies.isEmpty)
                  Text('Aucune dépendance', style: TextStyle(color: Colors.grey.shade600, fontSize: 12))
                else
                  Wrap(spacing: 6, children: dependencies.map((id) {
                    final task = _findTask(allTasks, id);
                    return Chip(label: Text(task?.title ?? id, overflow: TextOverflow.ellipsis), onDeleted: () => setModal(() => dependencies.remove(id)));
                  }).toList()),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: SonaDesign.iris, foregroundColor: Colors.white),
                    onPressed: _creating ? null : () async {
                      if (titleCtrl.text.trim().isEmpty) { _showError('Le titre est obligatoire.'); return; }
                      final hours = double.tryParse(hoursCtrl.text.trim().replaceAll(',', '.'));
                      if (hoursCtrl.text.trim().isNotEmpty && (hours == null || hours < 0)) { _showError("Le nombre d'heures est invalide."); return; }
                      if (startDate != null && dueDate != null && dueDate!.isBefore(startDate!)) { _showError("L'échéance doit être après la date de début."); return; }

                      setState(() => _creating = true);
                      try {
                        final repo = ref.read(executionRepositoryProvider);
                        final now = DateTime.now();
                        final progress = status == 'done' ? 100 : status == 'review' ? 80 : status == 'doing' ? 50 : 0;

                        // Serialize subtasks into description
                        String finalDesc = descCtrl.text.trim();
                        if (subtasks.isNotEmpty) {
                          finalDesc = '${finalDesc.isEmpty ? '' : '$finalDesc\n'}<!-- subtasks: ${jsonEncode([for (final s in subtasks) s.toJson()])} -->';
                        }

                        if (existing == null) {
                          final task = ExecutionTask(
                            id: ExecutionUtils.generateTaskId(widget.projectCode),
                            projectCode: widget.projectCode,
                            title: titleCtrl.text.trim(),
                            description: finalDesc.isEmpty ? null : finalDesc,
                            category: category,
                            priority: priority,
                            status: status,
                            assigneeName: assigneeNameCtrl.text.trim().isEmpty ? null : assigneeNameCtrl.text.trim(),
                            assigneeId: assigneeIdCtrl.text.trim().isEmpty ? null : assigneeIdCtrl.text.trim(),
                            startDate: startDate,
                            dueDate: dueDate,
                            dependencies: dependencies.toList(),
                            estimatedHours: hours,
                            isAiSuggested: false,
                            origin: 'manual',
                            progress: progress,
                            completedAt: status == 'done' ? now : null,
                          );
                          await repo.createTask(task);
                        } else {
                          await repo.updateTask(existing.id, {
                            'title': titleCtrl.text.trim(),
                            'description': finalDesc.isEmpty ? null : finalDesc,
                            'category': category,
                            'priority': priority,
                            'status': status,
                            'assignee_name': assigneeNameCtrl.text.trim().isEmpty ? null : assigneeNameCtrl.text.trim(),
                            'assignee_id': assigneeIdCtrl.text.trim().isEmpty ? null : assigneeIdCtrl.text.trim(),
                            'start_date': startDate?.toIso8601String(),
                            'due_date': dueDate?.toIso8601String(),
                            'dependencies': dependencies.toList(),
                            'estimated_hours': hours,
                            'progress': progress,
                            'completed_at': status == 'done' ? now.toIso8601String() : null,
                          });
                        }
                        if (!mounted) return;
                        Navigator.pop(ctx);
                        _refresh();
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(existing == null ? 'Tâche créée avec succès.' : 'Tâche mise à jour.'), backgroundColor: SonaDesign.mint));
                      } catch (e) {
                        if (mounted) _showError('Erreur : $e');
                      } finally {
                        if (mounted) setState(() => _creating = false);
                      }
                    },
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_creating ? 'Enregistrement...' : existing == null ? 'Créer la tâche' : 'Enregistrer les modifications'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    descCtrl.dispose();
    hoursCtrl.dispose();
    assigneeNameCtrl.dispose();
    assigneeIdCtrl.dispose();
  }

  Future<DateTime?> _pickDate(BuildContext context, DateTime? initial) => showDatePicker(
    context: context,
    initialDate: initial ?? DateTime.now().add(const Duration(days: 7)),
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
    helpText: 'Choisir une date',
    cancelText: 'Annuler',
    confirmText: 'Valider',
  );

  Future<Set<String>?> _selectDependencies(BuildContext context, List<ExecutionTask> tasks, Set<String> current, String? currentTaskId) {
    final candidates = tasks.where((t) => t.id != currentTaskId && t.status != 'done').toList();
    final selected = Set<String>.from(current);
    return showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Dépendances'),
          content: SizedBox(
            width: double.maxFinite,
            height: 320,
            child: candidates.isEmpty
                ? const Center(child: Text('Aucune autre tâche disponible.'))
                : ListView.builder(
                    itemCount: candidates.length,
                    itemBuilder: (_, i) {
                      final t = candidates[i];
                      return CheckboxListTile(
                        dense: true,
                        value: selected.contains(t.id),
                        title: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(_kStatusLabels[t.status] ?? t.status),
                        onChanged: (v) => setDialog(() { if (v == true) selected.add(t.id); else selected.remove(t.id); }),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, selected), child: const Text('Valider')),
          ],
        ),
      ),
    );
  }

  ExecutionTask? _findTask(List<ExecutionTask> tasks, String id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  InputDecoration _input(String label, [IconData? icon]) => InputDecoration(
    labelText: label,
    prefixIcon: icon == null ? null : Icon(icon, size: 19),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
  );
}
// ═══════════════════════════════════════════════════════════════
// REORDERABLE TASK LIST (Drag & Drop Kanban)
// ═══════════════════════════════════════════════════════════════
class _ReorderableTaskList extends ConsumerWidget {
  const _ReorderableTaskList({
    required this.tasks,
    required this.allTasks,
    required this.status,
    required this.empty,
    required this.bulkMode,
    required this.selectedIds,
    required this.onToggleSelect,
    required this.onEdit,
    required this.onReorder,
  });

  final List<ExecutionTask> tasks;
  final List<ExecutionTask> allTasks;
  final String status;
  final String empty;
  final bool bulkMode;
  final Set<String> selectedIds;
  final void Function(String id) onToggleSelect;
  final void Function(ExecutionTask, List<ExecutionTask>) onEdit;
  final void Function(int oldIndex, int newIndex, String taskId) onReorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inbox_outlined, size: 44, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(empty, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, height: 1.5)),
            ],
          ),
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 110),
      buildDefaultDragHandles: false,
      itemCount: tasks.length,
      onReorder: (oldIndex, newIndex) {
        if (oldIndex < newIndex) newIndex -= 1;
        final task = tasks[oldIndex];
        onReorder(oldIndex, newIndex, task.id);
      },
      itemBuilder: (context, index) {
        final task = tasks[index];
        return Dismissible(
          key: ValueKey(task.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(color: Colors.red.shade500, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.delete_outline, color: Colors.white, size: 25),
          ),
          confirmDismiss: (_) async {
            return await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Supprimer cette tâche ?'),
                    content: Text('La tâche « ${task.title} » sera supprimée définitivement.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Supprimer'),
                      ),
                    ],
                  ),
                ) ??
                false;
          },
          onDismissed: (_) async {
            try {
              await ref.read(executionRepositoryProvider).deleteTask(task.id);
              ref.invalidate(executionTasksProvider(task.projectCode));
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur suppression : $error')));
              }
            }
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _TaskCard(
              task: task,
              allTasks: allTasks,
              bulkMode: bulkMode,
              isSelected: selectedIds.contains(task.id),
              onToggleSelect: () => onToggleSelect(task.id),
              onEdit: () => onEdit(task, allTasks),
              onStatus: (newStatus) async {
                try {
                  await ref.read(executionRepositoryProvider).updateTaskStatus(task.id, newStatus);
                  ref.invalidate(executionTasksProvider(task.projectCode));
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $error'), backgroundColor: Colors.red));
                  }
                }
              },
              onComplete: () async {
                try {
                  await ref.read(executionAiServiceProvider).onTaskCompleted(task.projectCode, task.id);
                  ref.invalidate(executionTasksProvider(task.projectCode));
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $error'), backgroundColor: Colors.red));
                  }
                }
              },
            ),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// BURNDOWN CHART (CustomPainter)
// ═══════════════════════════════════════════════════════════════
class _BurndownChart extends StatelessWidget {
  const _BurndownChart({required this.tasks});
  final List<ExecutionTask> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) return const SizedBox.shrink();

    final now = DateTime.now();
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));

    // Calculer les tâches terminées par jour sur les 30 derniers jours
    final completedByDay = <String, int>{};
    for (final task in tasks) {
      if (task.status == 'done' && task.completedAt != null && task.completedAt!.isAfter(thirtyDaysAgo)) {
        final day = DateFormat('yyyy-MM-dd').format(task.completedAt!);
        completedByDay[day] = (completedByDay[day] ?? 0) + 1;
      }
    }

    // Générer les 30 derniers jours
    final days = <String>[];
    for (var i = 29; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      days.add(DateFormat('yyyy-MM-dd').format(date));
    }

    // Calculer la courbe cumulative
    final cumulative = <int>[];
    var total = 0;
    for (final day in days) {
      total += completedByDay[day] ?? 0;
      cumulative.add(total);
    }

    final maxCompleted = cumulative.isEmpty ? 1 : cumulative.reduce((a, b) => a > b ? a : b);
    final totalDone = tasks.where((t) => t.status == 'done').length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.trending_down, size: 15, color: SonaDesign.iris),
            const SizedBox(width: 5),
            Text('Burndown (30 jours)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
            const Spacer(),
            Text('$totalDone tâches terminées', style: TextStyle(fontSize: 10, color: SonaDesign.mint, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 80,
          child: CustomPaint(
            size: const Size(double.infinity, 80),
            painter: _BurndownPainter(cumulative: cumulative, maxCompleted: maxCompleted),
          ),
        ),
      ],
    );
  }
}

class _BurndownPainter extends CustomPainter {
  _BurndownPainter({required this.cumulative, required this.maxCompleted});
  final List<int> cumulative;
  final int maxCompleted;

  @override
  void paint(Canvas canvas, Size size) {
    if (cumulative.isEmpty || maxCompleted == 0) return;

    final paint = Paint()
      ..color = SonaDesign.iris
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path();
    final stepX = size.width / (cumulative.length - 1);
    final stepY = size.height / maxCompleted;

    for (var i = 0; i < cumulative.length; i++) {
      final x = i * stepX;
      final y = size.height - (cumulative[i] * stepY);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);

    // Points
    final dotPaint = Paint()..color = SonaDesign.iris;
    for (var i = 0; i < cumulative.length; i += 5) {
      final x = i * stepX;
      final y = size.height - (cumulative[i] * stepY);
      canvas.drawCircle(Offset(x, y), 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════════════
// WORKLOAD CHART (Barres par assignee)
// ═══════════════════════════════════════════════════════════════
class _WorkloadChart extends StatelessWidget {
  const _WorkloadChart({required this.tasks});
  final List<ExecutionTask> tasks;

  @override
  Widget build(BuildContext context) {
    // Grouper les heures estimées par assignee
    final workload = <String, double>{};
    for (final task in tasks) {
      if (task.assigneeName != null && task.estimatedHours != null && task.status != 'done') {
        workload[task.assigneeName!] = (workload[task.assigneeName!] ?? 0) + task.estimatedHours!;
      }
    }

    if (workload.isEmpty) return const SizedBox.shrink();

    final maxHours = workload.values.fold<double>(0, (a, b) => a > b ? a : b);
    final entries = workload.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.people_outline, size: 15, color: SonaDesign.orchid),
            const SizedBox(width: 5),
            Text('Charge de travail', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
          ],
        ),
        const SizedBox(height: 8),
        ...entries.take(5).map((entry) {
          final ratio = maxHours > 0 ? entry.value / maxHours : 0.0;
          final isOverloaded = entry.value > 40;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(entry.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      backgroundColor: Colors.grey.shade200,
                      color: isOverloaded ? SonaDesign.coral : SonaDesign.orchid,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 40,
                  child: Text('${entry.value.toStringAsFixed(0)}h',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: isOverloaded ? SonaDesign.coral : Colors.grey.shade700)),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// CALENDAR VIEW (Vue mensuelle)
// ═══════════════════════════════════════════════════════════════
class _CalendarView extends StatelessWidget {
  const _CalendarView({
    required this.tasks,
    required this.focusDate,
    required this.onDateChanged,
    required this.onTaskTap,
    required this.onClose,
  });

  final List<ExecutionTask> tasks;
  final DateTime focusDate;
  final void Function(DateTime) onDateChanged;
  final void Function(ExecutionTask) onTaskTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final firstDayOfMonth = DateTime(focusDate.year, focusDate.month, 1);
    final lastDayOfMonth = DateTime(focusDate.year, focusDate.month + 1, 0);
    final daysInMonth = lastDayOfMonth.day;
    final firstWeekday = firstDayOfMonth.weekday; // 1 = lundi, 7 = dimanche

    // Tâches par date d'échéance
    final tasksByDate = <String, List<ExecutionTask>>{};
    for (final task in tasks) {
      if (task.dueDate != null) {
        final key = DateFormat('yyyy-MM-dd').format(task.dueDate!);
        tasksByDate.putIfAbsent(key, () => []).add(task);
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => onDateChanged(DateTime(focusDate.year, focusDate.month - 1, 1)),
              ),
              Expanded(
                child: Text(DateFormat('MMMM yyyy').format(focusDate),
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => onDateChanged(DateTime(focusDate.year, focusDate.month + 1, 1)),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: onClose),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim']
                .map((d) => Expanded(child: Text(d, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade600))))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 0.85),
            itemCount: daysInMonth + (firstWeekday - 1),
            itemBuilder: (context, index) {
              if (index < firstWeekday - 1) return const SizedBox.shrink();
              final day = index - (firstWeekday - 1) + 1;
              final date = DateTime(focusDate.year, focusDate.month, day);
              final key = DateFormat('yyyy-MM-dd').format(date);
              final dayTasks = tasksByDate[key] ?? [];
              final isToday = date.year == DateTime.now().year && date.month == DateTime.now().month && date.day == DateTime.now().day;

              return Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isToday ? SonaDesign.iris.withValues(alpha: 0.1) : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isToday ? SonaDesign.iris : Colors.grey.shade300, width: isToday ? 2 : 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$day', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isToday ? SonaDesign.iris : Colors.grey.shade800)),
                      const SizedBox(height: 2),
                      ...dayTasks.take(3).map((task) => GestureDetector(
                            onTap: () => onTaskTap(task),
                            child: Container(
                              margin: const EdgeInsets.only(top: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              decoration: BoxDecoration(
                                color: _statusColor(task.status).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)),
                            ),
                          )),
                      if (dayTasks.length > 3) Text('+${dayTasks.length - 3}', style: const TextStyle(fontSize: 9, color: Colors.grey)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// SUBTASK EDITOR (Checklist par tâche)
// ═══════════════════════════════════════════════════════════════
class _SubtaskEditor extends StatefulWidget {
  const _SubtaskEditor({required this.subtasks, required this.onChanged});
  final List<_Subtask> subtasks;
  final VoidCallback onChanged;

  @override
  State<_SubtaskEditor> createState() => _SubtaskEditorState();
}

class _SubtaskEditorState extends State<_SubtaskEditor> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      widget.subtasks.add(_Subtask(id: 'st_${DateTime.now().millisecondsSinceEpoch}', title: text));
      _ctrl.clear();
      widget.onChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                decoration: const InputDecoration(
                  hintText: 'Ajouter une sous-tâche',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.add_circle, color: SonaDesign.iris),
              onPressed: _add,
            ),
          ],
        ),
        if (widget.subtasks.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...widget.subtasks.asMap().entries.map((entry) {
            final i = entry.key;
            final st = entry.value;
            return CheckboxListTile(
              dense: true,
              value: st.isDone,
              onChanged: (v) {
                setState(() {
                  widget.subtasks[i] = _Subtask(id: st.id, title: st.title, isDone: v ?? false);
                  widget.onChanged();
                });
              },
              title: Text(st.title, style: TextStyle(decoration: st.isDone ? TextDecoration.lineThrough : null, color: st.isDone ? Colors.grey : null)),
              secondary: IconButton(
                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                onPressed: () {
                  setState(() {
                    widget.subtasks.removeAt(i);
                    widget.onChanged();
                  });
                },
              ),
            );
          }),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// TASK CARD EXTENDED (avec bulk mode + subtasks)
// ═══════════════════════════════════════════════════════════════
class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.allTasks,
    required this.bulkMode,
    required this.isSelected,
    required this.onToggleSelect,
    required this.onStatus,
    required this.onComplete,
    required this.onEdit,
  });

  final ExecutionTask task;
  final List<ExecutionTask> allTasks;
  final bool bulkMode;
  final bool isSelected;
  final VoidCallback onToggleSelect;
  final void Function(String) onStatus;
  final VoidCallback onComplete;
  final VoidCallback onEdit;

  static const Map<String, String> _labels = {
    'todo': 'À faire',
    'doing': 'En cours',
    'review': 'Validation',
    'done': 'Terminé',
    'blocked': 'Bloqué',
  };

  Color get _priorityColor {
    switch (task.priority) {
      case 'critical':
        return Colors.red;
      case 'high':
        return Colors.deepOrange;
      case 'medium':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Color get _statusColor {
    switch (task.status) {
      case 'done':
        return Colors.green;
      case 'doing':
        return Colors.blue;
      case 'review':
        return Colors.deepPurple;
      case 'blocked':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dependencies = task.dependencies
        .map((id) {
          for (final candidate in allTasks) {
            if (candidate.id == id) return candidate.title;
          }
          return id;
        })
        .toList();

    final subtasks = _parseSubtasks(task);
    final risk = _computeRisk(task, allTasks);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isSelected ? SonaDesign.iris.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: task.isLate
              ? Colors.red.shade300
              : task.status == 'blocked'
                  ? Colors.orange.shade300
                  : isSelected
                      ? SonaDesign.iris
                      : Colors.grey.shade200,
          width: task.isLate || task.status == 'blocked' || isSelected ? 1.4 : 1,
        ),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.025), blurRadius: 9, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (bulkMode) ...[
                Checkbox(value: isSelected, onChanged: (_) => onToggleSelect()),
                const SizedBox(width: 4),
              ],
              Checkbox(
                value: task.status == 'done',
                activeColor: Colors.green,
                onChanged: (value) {
                  if (value == true) {
                    onComplete();
                  } else {
                    onStatus('doing');
                  }
                },
              ),
              Expanded(
                child: InkWell(
                  onTap: onEdit,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                        decoration: task.status == 'done' ? TextDecoration.lineThrough : null,
                        color: task.status == 'done' ? Colors.grey : const Color(0xFF25283A),
                      ),
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Actions',
                icon: const Icon(Icons.more_vert, size: 21),
                onSelected: (value) {
                  if (value == 'edit') {
                    onEdit();
                  } else if (value == 'complete') {
                    onComplete();
                  } else if (value.startsWith('status:')) {
                    onStatus(value.substring(7));
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: ListTile(dense: true, leading: Icon(Icons.edit_outlined), title: Text('Modifier'))),
                  PopupMenuItem(value: 'complete', child: ListTile(dense: true, leading: Icon(Icons.check_circle_outline), title: Text('Terminer'))),
                  PopupMenuDivider(),
                  PopupMenuItem(value: 'status:todo', child: Text('Déplacer vers À faire')),
                  PopupMenuItem(value: 'status:doing', child: Text('Déplacer vers En cours')),
                  PopupMenuItem(value: 'status:review', child: Text('Déplacer vers Validation')),
                  PopupMenuItem(value: 'status:blocked', child: Text('Déplacer vers Bloqué')),
                ],
              ),
            ],
          ),
          if (task.description != null && task.description!.trim().isNotEmpty && !task.description!.contains('<!-- subtasks:')) ...[
            Padding(
              padding: const EdgeInsets.only(left: 43, right: 8),
              child: Text(task.description!, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.4, color: Colors.grey.shade600)),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 43),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _MiniChip(task.category, const Color(0xFFEFF1FA), const Color(0xFF394A83)),
                _MiniChip(task.priority.toUpperCase(), _priorityColor.withOpacity(0.11), _priorityColor),
                _MiniChip(_labels[task.status] ?? task.status, _statusColor.withOpacity(0.11), _statusColor),
                if (task.isAiSuggested) _MiniChip('✦ NYIKA IA', Color(0xFFFFF5E2), Color(0xFF9A7029)),
                if (task.isLate) _MiniChip('EN RETARD', Color(0xFFFFEBEE), Colors.red),
                if (risk.level == 'high' || risk.level == 'critical')
                  _MiniChip('RISQUE ${risk.level.toUpperCase()}', SonaDesign.coral.withOpacity(0.1), SonaDesign.coral),
                if (task.dueDate != null)
                  _MiniChip('Échéance ${_formatDate(task.dueDate!)}', Colors.grey.shade100, Colors.grey.shade700),
                if (task.estimatedHours != null)
                  _MiniChip('${task.estimatedHours!.toStringAsFixed(1)} h', Colors.grey.shade100, Colors.grey.shade700),
                if (subtasks.isNotEmpty) _MiniChip('${subtasks.where((s) => s.isDone).length}/${subtasks.length} sous-tâches', SonaDesign.mist, SonaDesign.soft),
              ],
            ),
          ),
          if (task.assigneeName != null && task.assigneeName!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 43),
              child: Row(
                children: [
                  Icon(Icons.person_outline, size: 15, color: Colors.grey.shade600),
                  const SizedBox(width: 5),
                  Text(task.assigneeName!, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                ],
              ),
            ),
          ],
          if (dependencies.isNotEmpty) ...[
            const SizedBox(height: 9),
            Padding(
              padding: const EdgeInsets.only(left: 43),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.link, size: 15, color: Colors.orange.shade700),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text('Dépend de : ${dependencies.join(', ')}', style: TextStyle(fontSize: 10, color: Colors.orange.shade800)),
                  ),
                ],
              ),
            ),
          ],
          if (task.status != 'done') ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 43),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: (task.progress.clamp(0, 100)) / 100,
                        minHeight: 5,
                        backgroundColor: Colors.grey.shade200,
                        color: _priorityColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${task.progress.clamp(0, 100)}%', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }
}


class _MiniChip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _MiniChip(this.label, this.bg, this.fg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: SonaDesign.coral, size: 36),
            const SizedBox(height: 10),
            Text(error, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _KpiCard(this.label, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final String priority;
  const _PriorityBadge({required this.priority});

  @override
  Widget build(BuildContext context) {
    final c = _priorityColor(priority);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        priority.toUpperCase(),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  final String text;
  _FormLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class _DateSelector extends StatelessWidget {
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const _DateSelector(this.label, this.value, this.onTap, [this.onClear]);

  @override
  Widget build(BuildContext context) {
    final text = value == null ? 'Choisir' : DateFormat('dd/MM/yyyy').format(value!);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onTap,
            child: Text('$label : $text', overflow: TextOverflow.ellipsis),
          ),
        ),
        if (onClear != null && value != null)
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: onClear,
            tooltip: 'Effacer',
          ),
      ],
    );
  }
}
