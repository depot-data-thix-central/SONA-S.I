
// lib/presentation/thix_ia/pages/execution/tasks_page.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/execution_provider.dart';
import '../../models/execution_task.dart';
import '../../core/utils/execution_utils.dart';

class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key, required this.projectCode});

  final String projectCode;

  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _generating = false;
  bool _creating = false;
  bool _loadingAi = false;

  String _search = '';
  String? _filterCategory;
  String? _filterPriority;
  String? _filterAssignee;

  static const Color _primary = Color(0xFF263B80);
  static const Color _gold = Color(0xFFC7A45B);
  static const Color _background = Color(0xFFF5F6FA);

  static const List<String> _statuses = [
    'todo',
    'doing',
    'review',
    'done',
    'blocked',
  ];

  static const Map<String, String> _statusLabels = {
    'todo': 'À faire',
    'doing': 'En cours',
    'review': 'Validation',
    'done': 'Terminé',
    'blocked': 'Bloqué',
  };

  static const List<String> _categories = [
    'Tech',
    'Légal',
    'Finance',
    'RH',
    'Marketing',
    'Ops',
    'Produit',
    'Autre',
  ];

  static const List<String> _priorities = [
    'low',
    'medium',
    'high',
    'critical',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(
      executionTasksProvider(widget.projectCode),
    );

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Gestion des tâches',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: Color(0xFF20243A),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Prochaine action IA',
            onPressed: _loadingAi ? null : _showNextAction,
            icon: _loadingAi
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, color: _primary),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Filtres',
            onPressed: _showFilters,
            icon: Icon(
              Icons.filter_list_rounded,
              color: _hasFilters ? _primary : Colors.grey.shade700,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: _primary,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: _gold,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'À faire'),
            Tab(text: 'En cours'),
            Tab(text: 'Validation'),
            Tab(text: 'Terminé'),
            Tab(text: 'Bloqué'),
          ],
        ),
      ),
      body: tasksAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _primary),
        ),
        error: (error, _) => _ErrorView(
          error: error.toString(),
          onRetry: _refresh,
        ),
        data: (tasks) => _buildContent(tasks),
      ),
      floatingActionButton: _buildFloatingActions(),
    );
  }

  bool get _hasFilters =>
      _filterCategory != null ||
      _filterPriority != null ||
      _filterAssignee != null;

  void _refresh() {
    ref.invalidate(executionTasksProvider(widget.projectCode));
    ref.invalidate(executionDashboardProvider(widget.projectCode));
  }

  Widget _buildFloatingActions() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton.extended(
          heroTag: 'execution_ai',
          onPressed: _generating ? null : _generateAiTasks,
          backgroundColor: _primary,
          foregroundColor: Colors.white,
          icon: _generating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(_generating ? 'Génération...' : 'Générer avec IA'),
        ),
        const SizedBox(height: 10),
        FloatingActionButton.extended(
          heroTag: 'execution_create',
          onPressed: _creating ? null : () => _showTaskSheet(),
          backgroundColor: Colors.white,
          foregroundColor: _primary,
          icon: const Icon(Icons.add_task),
          label: const Text(
            'Nouvelle tâche',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(List<ExecutionTask> tasks) {
    final filtered = _applyFilters(tasks);

    final todo = _sortTasks(
      filtered.where((t) => t.status == 'todo').toList(),
    );
    final doing = _sortTasks(
      filtered.where((t) => t.status == 'doing').toList(),
    );
    final review = _sortTasks(
      filtered.where((t) => t.status == 'review').toList(),
    );
    final done = _sortTasks(
      filtered.where((t) => t.status == 'done').toList(),
    );
    final blocked = _sortTasks(
      filtered.where((t) => t.status == 'blocked').toList(),
    );

    final lateCount = tasks.where((t) => t.isLate).length;
    final blockedCount = tasks.where((t) => t.status == 'blocked').length;
    final completedCount = tasks.where((t) => t.status == 'done').length;

    final progress = tasks.isEmpty
        ? 0
        : (completedCount / tasks.length * 100).round();

    return Column(
      children: [
        _buildDashboard(
          total: tasks.length,
          late: lateCount,
          blocked: blockedCount,
          progress: progress,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            onChanged: (value) => setState(() => _search = value),
            decoration: InputDecoration(
              hintText: 'Rechercher une tâche, un responsable...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _search.isNotEmpty
                  ? IconButton(
                      onPressed: () => setState(() => _search = ''),
                      icon: const Icon(Icons.close),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_hasFilters || _search.isNotEmpty)
          _buildActiveFilters(),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _TaskList(
                tasks: todo,
                allTasks: tasks,
                empty: 'Aucune tâche à faire.',
                onEdit: _editTask,
              ),
              _TaskList(
                tasks: doing,
                allTasks: tasks,
                empty: 'Aucune tâche en cours.',
                onEdit: _editTask,
              ),
              _TaskList(
                tasks: review,
                allTasks: tasks,
                empty: 'Aucune tâche en validation.',
                onEdit: _editTask,
              ),
              _TaskList(
                tasks: done,
                allTasks: tasks,
                empty: 'Aucune tâche terminée.',
                onEdit: _editTask,
              ),
              _TaskList(
                tasks: blocked,
                allTasks: tasks,
                empty: 'Aucune tâche bloquée.',
                onEdit: _editTask,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard({
    required int total,
    required int late,
    required int blocked,
    required int progress,
  }) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  label: 'Total',
                  value: '$total',
                  icon: Icons.task_alt,
                  color: _primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiCard(
                  label: 'En retard',
                  value: '$late',
                  icon: Icons.schedule,
                  color: late > 0 ? Colors.red : Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiCard(
                  label: 'Bloquées',
                  value: '$blocked',
                  icon: Icons.block,
                  color: blocked > 0 ? Colors.orange : Colors.grey,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiCard(
                  label: 'Réalisé',
                  value: '$progress%',
                  icon: Icons.trending_up,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Text(
                'Progression globale',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '$progress%',
                style: const TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress / 100,
              minHeight: 7,
              backgroundColor: Colors.grey.shade200,
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilters() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Row(
        children: [
          const Icon(Icons.filter_alt_outlined, size: 15),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              [
                if (_filterCategory != null) _filterCategory!,
                if (_filterPriority != null)
                  'Priorité ${_filterPriority!.toUpperCase()}',
                if (_filterAssignee != null) _filterAssignee!,
                if (_search.isNotEmpty) 'Recherche : $_search',
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _search = '';
                _filterCategory = null;
                _filterPriority = null;
                _filterAssignee = null;
              });
            },
            child: const Text('Effacer'),
          ),
        ],
      ),
    );
  }

  List<ExecutionTask> _applyFilters(List<ExecutionTask> tasks) {
    return tasks.where((task) {
      final query = _search.trim().toLowerCase();

      final matchesSearch = query.isEmpty ||
          task.title.toLowerCase().contains(query) ||
          (task.description?.toLowerCase().contains(query) ?? false) ||
          task.category.toLowerCase().contains(query) ||
          (task.assigneeName?.toLowerCase().contains(query) ?? false);

      final matchesCategory =
          _filterCategory == null || task.category == _filterCategory;

      final matchesPriority =
          _filterPriority == null || task.priority == _filterPriority;

      final matchesAssignee =
          _filterAssignee == null || task.assigneeName == _filterAssignee;

      return matchesSearch &&
          matchesCategory &&
          matchesPriority &&
          matchesAssignee;
    }).toList();
  }

  List<ExecutionTask> _sortTasks(List<ExecutionTask> tasks) {
    tasks.sort((a, b) {
      if (a.isLate != b.isLate) {
        return a.isLate ? -1 : 1;
      }

      final priorityOrder = {
        'critical': 0,
        'high': 1,
        'medium': 2,
        'low': 3,
      };

      final priorityComparison = (priorityOrder[a.priority] ?? 4)
          .compareTo(priorityOrder[b.priority] ?? 4);

      if (priorityComparison != 0) return priorityComparison;

      if (a.dueDate != null && b.dueDate != null) {
        return a.dueDate!.compareTo(b.dueDate!);
      }

      if (a.dueDate != null) return -1;
      if (b.dueDate != null) return 1;

      return 0;
    });

    return tasks;
  }

  Future<void> _generateAiTasks() async {
    final controller = TextEditingController(
      text: 'Lancement produit',
    );

    final objective = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: _primary),
            SizedBox(width: 8),
            Expanded(child: Text('Génération IA')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Décris l’objectif que tu souhaites atteindre. '
              'SONA IA générera une liste de tâches pour ton projet.',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Objectif du projet',
                hintText: 'Ex : Lancer mon application en 60 jours',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Générer'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (objective == null || objective.isEmpty || !mounted) return;

    setState(() => _generating = true);

    try {
      final created = await ref
          .read(executionAiServiceProvider)
          .autoGenerateTasksFromObjective(
            widget.projectCode,
            objective,
          );

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${created.length} tâches générées et enregistrées.'),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      _showError('Erreur de génération IA : $error');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _showNextAction() async {
    setState(() => _loadingAi = true);

    try {
      final result = await ref
          .read(executionAiServiceProvider)
          .generateNextAction(widget.projectCode);

      if (!mounted) return;

      final title = result['title']?.toString() ?? 'Action recommandée';
      final reason = result['reason']?.toString() ?? '';
      final priority = result['priority']?.toString() ?? 'medium';

      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: _gold),
              SizedBox(width: 8),
              Expanded(child: Text('Recommandation SONA IA')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (reason.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  reason,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ],
              const SizedBox(height: 12),
              _PriorityBadge(priority: priority),
              const SizedBox(height: 12),
              const Text(
                'Cette recommandation est une aide à la décision. '
                'Tu conserves le contrôle des actions à effectuer.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Compris'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _showError('Impossible de récupérer la recommandation : $error');
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  void _editTask(ExecutionTask task, List<ExecutionTask> allTasks) {
    _showTaskSheet(existing: task, allTasks: allTasks);
  }

  Future<void> _showTaskSheet({
    ExecutionTask? existing,
    List<ExecutionTask> allTasks = const [],
  }) async {
    if (_creating) return;

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descriptionCtrl =
        TextEditingController(text: existing?.description ?? '');
    final hoursCtrl = TextEditingController(
      text: existing?.estimatedHours?.toString() ?? '',
    );
    final assigneeNameCtrl =
        TextEditingController(text: existing?.assigneeName ?? '');
    final assigneeIdCtrl =
        TextEditingController(text: existing?.assigneeId ?? '');

    String category = _categories.contains(existing?.category)
        ? existing!.category
        : 'Ops';

    String priority = _priorities.contains(existing?.priority)
        ? existing!.priority
        : 'medium';

    String status = _statuses.contains(existing?.status)
        ? existing!.status
        : 'todo';

    DateTime? startDate = existing?.startDate;
    DateTime? dueDate = existing?.dueDate;

    final dependencies = <String>{
      ...?existing?.dependencies,
    };

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 20,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              existing == null
                                  ? 'Créer une tâche'
                                  : 'Modifier la tâche',
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _FormLabel('Titre *'),
                      TextField(
                        controller: titleCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _inputDecoration(
                          'Nom de la tâche',
                          Icons.task_alt,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _FormLabel('Description'),
                      TextField(
                        controller: descriptionCtrl,
                        maxLines: 3,
                        decoration: _inputDecoration(
                          'Détails et instructions',
                          Icons.description_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _FormLabel('Catégorie'),
                                DropdownButtonFormField<String>(
                                  value: category,
                                  isExpanded: true,
                                  decoration: _inputDecoration('Catégorie'),
                                  items: _categories
                                      .map(
                                        (value) => DropdownMenuItem(
                                          value: value,
                                          child: Text(value),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setModal(() => category = value);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _FormLabel('Priorité'),
                                DropdownButtonFormField<String>(
                                  value: priority,
                                  isExpanded: true,
                                  decoration: _inputDecoration('Priorité'),
                                  items: _priorities
                                      .map(
                                        (value) => DropdownMenuItem(
                                          value: value,
                                          child: Text(
                                            value.toUpperCase(),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setModal(() => priority = value);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const _FormLabel('Statut'),
                      DropdownButtonFormField<String>(
                        value: status,
                        decoration: _inputDecoration('Statut'),
                        items: _statuses
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(_statusLabels[value]!),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setModal(() => status = value);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      const _FormLabel('Responsable'),
                      TextField(
                        controller: assigneeNameCtrl,
                        decoration: _inputDecoration(
                          'Nom du responsable',
                          Icons.person_outline,
                        ),
                      ),
                      const SizedBox(height: 9),
                      TextField(
                        controller: assigneeIdCtrl,
                        decoration: _inputDecoration(
                          'Identifiant utilisateur (facultatif)',
                          Icons.badge_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const _FormLabel('Planification'),
                      Row(
                        children: [
                          Expanded(
                            child: _DateSelector(
                              label: 'Début',
                              date: startDate,
                              onTap: () async {
                                final picked = await _pickDate(
                                  ctx,
                                  startDate,
                                );
                                if (picked != null) {
                                  setModal(() => startDate = picked);
                                }
                              },
                              onClear: startDate == null
                                  ? null
                                  : () => setModal(() => startDate = null),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DateSelector(
                              label: 'Échéance',
                              date: dueDate,
                              onTap: () async {
                                final picked = await _pickDate(ctx, dueDate);
                                if (picked != null) {
                                  setModal(() => dueDate = picked);
                                }
                              },
                              onClear: dueDate == null
                                  ? null
                                  : () => setModal(() => dueDate = null),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const _FormLabel('Temps estimé'),
                      TextField(
                        controller: hoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          'Ex : 8 heures',
                          Icons.schedule,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(
                            child: _FormLabel('Dépendances'),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final selected = await _selectDependencies(
                                ctx,
                                allTasks,
                                dependencies,
                                existing?.id,
                              );

                              if (selected != null) {
                                setModal(() {
                                  dependencies
                                    ..clear()
                                    ..addAll(selected);
                                });
                              }
                            },
                            icon: const Icon(Icons.link, size: 17),
                            label: const Text('Sélectionner'),
                          ),
                        ],
                      ),
                      if (dependencies.isEmpty)
                        Text(
                          'Aucune dépendance',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 6,
                          children: dependencies.map((id) {
                            final task = _findTask(allTasks, id);
                            return Chip(
                              label: Text(
                                task?.title ?? id,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onDeleted: () {
                                setModal(() => dependencies.remove(id));
                              },
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _creating
                              ? null
                              : () async {
                                  if (titleCtrl.text.trim().isEmpty) {
                                    _showError('Le titre est obligatoire.');
                                    return;
                                  }

                                  final hours = double.tryParse(
                                    hoursCtrl.text.trim().replaceAll(',', '.'),
                                  );

                                  if (hoursCtrl.text.trim().isNotEmpty &&
                                      (hours == null || hours < 0)) {
                                    _showError(
                                      'Le nombre d’heures est invalide.',
                                    );
                                    return;
                                  }

                                  if (startDate != null &&
                                      dueDate != null &&
                                      dueDate!.isBefore(startDate!)) {
                                    _showError(
                                      'L’échéance doit être après la date de début.',
                                    );
                                    return;
                                  }

                                  setState(() => _creating = true);

                                  try {
                                    final repository = ref.read(
                                      executionRepositoryProvider,
                                    );

                                    final now = DateTime.now();

                                    final progress = status == 'done'
                                        ? 100
                                        : status == 'review'
                                            ? 80
                                            : status == 'doing'
                                                ? 50
                                                : 0;

                                    if (existing == null) {
                                      final task = ExecutionTask(
                                        id: ExecutionUtils.generateTaskId(
                                          widget.projectCode,
                                        ),
                                        projectCode: widget.projectCode,
                                        title: titleCtrl.text.trim(),
                                        description:
                                            descriptionCtrl.text.trim().isEmpty
                                                ? null
                                                : descriptionCtrl.text.trim(),
                                        category: category,
                                        priority: priority,
                                        status: status,
                                        assigneeName:
                                            assigneeNameCtrl.text.trim().isEmpty
                                                ? null
                                                : assigneeNameCtrl.text.trim(),
                                        assigneeId:
                                            assigneeIdCtrl.text.trim().isEmpty
                                                ? null
                                                : assigneeIdCtrl.text.trim(),
                                        startDate: startDate,
                                        dueDate: dueDate,
                                        dependencies: dependencies.toList(),
                                        estimatedHours: hours,
                                        isAiSuggested: false,
                                        origin: 'manual',
                                        progress: progress,
                                        completedAt:
                                            status == 'done' ? now : null,
                                      );

                                      await repository.createTask(task);
                                    } else {
                                      await repository.updateTask(
                                        existing.id,
                                        {
                                          'title': titleCtrl.text.trim(),
                                          'description':
                                              descriptionCtrl.text.trim().isEmpty
                                                  ? null
                                                  : descriptionCtrl.text.trim(),
                                          'category': category,
                                          'priority': priority,
                                          'status': status,
                                          'assignee_name':
                                              assigneeNameCtrl.text.trim().isEmpty
                                                  ? null
                                                  : assigneeNameCtrl.text.trim(),
                                          'assignee_id':
                                              assigneeIdCtrl.text.trim().isEmpty
                                                  ? null
                                                  : assigneeIdCtrl.text.trim(),
                                          'start_date':
                                              startDate?.toIso8601String(),
                                          'due_date':
                                              dueDate?.toIso8601String(),
                                          'dependencies': dependencies.toList(),
                                          'estimated_hours': hours,
                                          'progress': progress,
                                          'completed_at':
                                              status == 'done' ? now.toIso8601String() : null,
                                        },
                                      );
                                    }

                                    if (!mounted) return;

                                    Navigator.pop(ctx);
                                    _refresh();

                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          existing == null
                                              ? 'Tâche créée avec succès.'
                                              : 'Tâche mise à jour.',
                                        ),
                                        backgroundColor: Colors.green.shade700,
                                      ),
                                    );
                                  } catch (error) {
                                    if (mounted) {
                                      _showError('Erreur : $error');
                                    }
                                  } finally {
                                    if (mounted) {
                                      setState(() => _creating = false);
                                    }
                                  }
                                },
                          icon: const Icon(Icons.save_outlined),
                          label: Text(
                            _creating
                                ? 'Enregistrement...'
                                : existing == null
                                    ? 'Créer la tâche'
                                    : 'Enregistrer les modifications',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    descriptionCtrl.dispose();
    hoursCtrl.dispose();
    assigneeNameCtrl.dispose();
    assigneeIdCtrl.dispose();
  }

  Future<DateTime?> _pickDate(
    BuildContext context,
    DateTime? initial,
  ) {
    final now = DateTime.now();
    final initialDate = initial ?? now.add(const Duration(days: 7));

    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Choisir une date',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
  }

  Future<Set<String>?> _selectDependencies(
    BuildContext context,
    List<ExecutionTask> tasks,
    Set<String> current,
    String? currentTaskId,
  ) {
    final candidates = tasks
        .where((task) => task.id != currentTaskId && task.status != 'done')
        .toList();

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
                ? const Center(
                    child: Text('Aucune autre tâche disponible.'),
                  )
                : ListView.builder(
                    itemCount: candidates.length,
                    itemBuilder: (_, index) {
                      final task = candidates[index];

                      return CheckboxListTile(
                        dense: true,
                        value: selected.contains(task.id),
                        title: Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          _statusLabels[task.status] ?? task.status,
                        ),
                        onChanged: (value) {
                          setDialog(() {
                            if (value == true) {
                              selected.add(task.id);
                            } else {
                              selected.remove(task.id);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Valider'),
            ),
          ],
        ),
      ),
    );
  }

  ExecutionTask? _findTask(List<ExecutionTask> tasks, String id) {
    for (final task in tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  void _showFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final currentTasks = ref
                  .read(executionTasksProvider(widget.projectCode))
                  .valueOrNull ??
              [];

          final assignees = currentTasks
              .map((task) => task.assigneeName)
              .whereType<String>()
              .where((name) => name.trim().isNotEmpty)
              .toSet()
              .toList()
            ..sort();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Filtrer les tâches',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const _FormLabel('Catégorie'),
                    Wrap(
                      spacing: 7,
                      children: [
                        _filterChip(
                          'Toutes',
                          _filterCategory == null,
                          () {
                            setState(() => _filterCategory = null);
                            setModal(() {});
                          },
                        ),
                        ..._categories.map(
                          (category) => _filterChip(
                            category,
                            _filterCategory == category,
                            () {
                              setState(
                                () => _filterCategory = category,
                              );
                              setModal(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const _FormLabel('Priorité'),
                    Wrap(
                      spacing: 7,
                      children: [
                        _filterChip(
                          'Toutes',
                          _filterPriority == null,
                          () {
                            setState(() => _filterPriority = null);
                            setModal(() {});
                          },
                        ),
                        ..._priorities.map(
                          (priority) => _filterChip(
                            priority.toUpperCase(),
                            _filterPriority == priority,
                            () {
                              setState(
                                () => _filterPriority = priority,
                              );
                              setModal(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    if (assignees.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const _FormLabel('Responsable'),
                      Wrap(
                        spacing: 7,
                        children: [
                          _filterChip(
                            'Tous',
                            _filterAssignee == null,
                            () {
                              setState(() => _filterAssignee = null);
                              setModal(() {});
                            },
                          ),
                          ...assignees.map(
                            (name) => _filterChip(
                              name,
                              _filterAssignee == name,
                              () {
                                setState(
                                  () => _filterAssignee = name,
                                );
                                setModal(() {});
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _filterCategory = null;
                                _filterPriority = null;
                                _filterAssignee = null;
                              });
                              setModal(() {});
                            },
                            child: const Text('Réinitialiser'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Appliquer'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterChip(
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: _primary.withOpacity(0.12),
      checkmarkColor: _primary,
    );
  }

  InputDecoration _inputDecoration(String label, [IconData? icon]) {
    return InputDecoration(
      labelText: label,
      prefixIcon: icon == null ? null : Icon(icon, size: 19),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 13,
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// TASK LIST
// ═══════════════════════════════════════════════════════════════

class _TaskList extends ConsumerWidget {
  const _TaskList({
    required this.tasks,
    required this.allTasks,
    required this.empty,
    required this.onEdit,
  });

  final List<ExecutionTask> tasks;
  final List<ExecutionTask> allTasks;
  final String empty;
  final void Function(ExecutionTask, List<ExecutionTask>) onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 44,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 12),
              Text(
                empty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 110),
      itemCount: tasks.length,
      separatorBuilder: (_, __) => const SizedBox(height: 9),
      itemBuilder: (context, index) {
        final task = tasks[index];

        return Dismissible(
          key: ValueKey(task.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: Colors.red.shade500,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.delete_outline,
              color: Colors.white,
              size: 25,
            ),
          ),
          confirmDismiss: (_) async {
            return await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Supprimer cette tâche ?'),
                    content: Text(
                      'La tâche « ${task.title} » sera supprimée '
                      'définitivement.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Annuler'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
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
              await ref
                  .read(executionRepositoryProvider)
                  .deleteTask(task.id);

              ref.invalidate(
                executionTasksProvider(task.projectCode),
              );
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Erreur suppression : $error'),
                  ),
                );
              }
            }
          },
          child: _TaskCard(
            task: task,
            allTasks: allTasks,
            onEdit: () => onEdit(task, allTasks),
            onStatus: (status) async {
              try {
                await ref
                    .read(executionRepositoryProvider)
                    .updateTaskStatus(task.id, status);
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Erreur : $error'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            onComplete: () async {
              try {
                await ref
                    .read(executionAiServiceProvider)
                    .onTaskCompleted(task.projectCode, task.id);
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Erreur : $error'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// TASK CARD
// ═══════════════════════════════════════════════════════════════

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.allTasks,
    required this.onStatus,
    required this.onComplete,
    required this.onEdit,
  });

  final ExecutionTask task;
  final List<ExecutionTask> allTasks;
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

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: task.isLate
              ? Colors.red.shade300
              : task.status == 'blocked'
                  ? Colors.orange.shade300
                  : Colors.grey.shade200,
          width: task.isLate || task.status == 'blocked' ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        decoration: task.status == 'done'
                            ? TextDecoration.lineThrough
                            : null,
                        color: task.status == 'done'
                            ? Colors.grey
                            : const Color(0xFF25283A),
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
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Modifier'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'complete',
                    child: ListTile(
                      dense: true,
                      leading: Icon(Icons.check_circle_outline),
                      title: Text('Terminer'),
                    ),
                  ),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'status:todo',
                    child: Text('Déplacer vers À faire'),
                  ),
                  PopupMenuItem(
                    value: 'status:doing',
                    child: Text('Déplacer vers En cours'),
                  ),
                  PopupMenuItem(
                    value: 'status:review',
                    child: Text('Déplacer vers Validation'),
                  ),
                  PopupMenuItem(
                    value: 'status:blocked',
                    child: Text('Déplacer vers Bloqué'),
                  ),
                ],
              ),
            ],
          ),
          if (task.description != null &&
              task.description!.trim().isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(left: 43, right: 8),
              child: Text(
                task.description!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 43),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _MiniChip(
                  task.category,
                  const Color(0xFFEFF1FA),
                  const Color(0xFF394A83),
                ),
                _MiniChip(
                  task.priority.toUpperCase(),
                  _priorityColor.withOpacity(0.11),
                  _priorityColor,
                ),
                _MiniChip(
                  _labels[task.status] ?? task.status,
                  _statusColor.withOpacity(0.11),
                  _statusColor,
                ),
                if (task.isAiSuggested)
                  const _MiniChip(
                    '✦ SONA IA',
                    Color(0xFFFFF5E2),
                    Color(0xFF9A7029),
                  ),
                if (task.isLate)
                  const _MiniChip(
                    'EN RETARD',
                    Color(0xFFFFEBEE),
                    Colors.red,
                  ),
                if (task.dueDate != null)
                  _MiniChip(
                    'Échéance ${_formatDate(task.dueDate!)}',
                    Colors.grey.shade100,
                    Colors.grey.shade700,
                  ),
                if (task.estimatedHours != null)
                  _MiniChip(
                    '${task.estimatedHours!.toStringAsFixed(1)} h',
                    Colors.grey.shade100,
                    Colors.grey.shade700,
                  ),
              ],
            ),
          ),
          if (task.assigneeName != null &&
              task.assigneeName!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 43),
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 15,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    task.assigneeName!,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade700,
                    ),
                  ),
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
                  Icon(
                    Icons.link,
                    size: 15,
                    color: Colors.orange.shade700,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Dépend de : ${dependencies.join(', ')}',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.orange.shade800,
                      ),
                    ),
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
                  Text(
                    '${task.progress.clamp(0, 100)}%',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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

// ═══════════════════════════════════════════════════════════════
// SMALL COMPONENTS
// ═══════════════════════════════════════════════════════════════

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

class _FormLabel extends StatelessWidget {
  const _FormLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF34384A),
        ),
      ),
    );
  }
}

class _DateSelector extends StatelessWidget {
  const _DateSelector({
    required this.label,
    required this.date,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final DateTime? date;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final dateText = date == null
        ? 'Non définie'
        : '${date!.day.toString().padLeft(2, '0')}/'
            '${date!.month.toString().padLeft(2, '0')}/'
            '${date!.year}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              size: 19,
              color: _TasksPageState._primary,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dateText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              InkWell(
                onTap: onClear,
                child: const Icon(Icons.close, size: 15),
              ),
          ],
        ),
      ),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.priority});

  final String priority;

  @override
  Widget build(BuildContext context) {
    final color = switch (priority.toLowerCase()) {
      'critical' => Colors.red,
      'high' => Colors.deepOrange,
      'medium' => Colors.blue,
      _ => Colors.grey,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'PRIORITÉ ${priority.toUpperCase()}',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.error,
    required this.onRetry,
  });

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 45,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'Impossible de charger les tâches',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 16),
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
