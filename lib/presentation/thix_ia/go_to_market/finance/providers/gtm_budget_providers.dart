
// lib/presentation/thix_ia/go_to_market/finance/providers/gtm_budget_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_budget_model.dart';
import '../repositories/gtm_budget_repository.dart';

/// ---------------------------------------------------------------------------
/// Repository
/// ---------------------------------------------------------------------------

final gtmBudgetRepositoryProvider = Provider<GtmBudgetRepository>((ref) {
  return GtmBudgetRepository(gtmDb);
});

/// ---------------------------------------------------------------------------
/// Filters
/// ---------------------------------------------------------------------------

class GtmBudgetFilters {
  const GtmBudgetFilters({
    this.status,
    this.periodType,
    this.categoryId,
    this.departmentId,
    this.startDate,
    this.endDate,
    this.limit = 50,
    this.offset = 0,
  });

  final String? status;
  final String? periodType;
  final String? categoryId;
  final String? departmentId;
  final DateTime? startDate;
  final DateTime? endDate;
  final int limit;
  final int offset;

  GtmBudgetFilters copyWith({
    String? status,
    String? periodType,
    String? categoryId,
    String? departmentId,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
    int? offset,
    bool clearStatus = false,
    bool clearPeriodType = false,
    bool clearCategoryId = false,
    bool clearDepartmentId = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
  }) {
    return GtmBudgetFilters(
      status: clearStatus ? null : status ?? this.status,
      periodType:
          clearPeriodType ? null : periodType ?? this.periodType,
      categoryId:
          clearCategoryId ? null : categoryId ?? this.categoryId,
      departmentId:
          clearDepartmentId ? null : departmentId ?? this.departmentId,
      startDate: clearStartDate ? null : startDate ?? this.startDate,
      endDate: clearEndDate ? null : endDate ?? this.endDate,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  GtmBudgetFilters resetPagination() {
    return copyWith(offset: 0);
  }
}

final gtmBudgetFiltersProvider =
    StateProvider<GtmBudgetFilters>((ref) {
  return const GtmBudgetFilters();
});

/// ---------------------------------------------------------------------------
/// Budgets list
/// ---------------------------------------------------------------------------

final gtmBudgetsProvider =
    FutureProvider.autoDispose<List<GtmBudgetModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  final filters = ref.watch(gtmBudgetFiltersProvider);
  final repository = ref.watch(gtmBudgetRepositoryProvider);

  return repository.getBudgets(
    shopId: shop['id'].toString(),
    status: filters.status,
    periodType: filters.periodType,
    categoryId: filters.categoryId,
    departmentId: filters.departmentId,
    startDate: filters.startDate,
    endDate: filters.endDate,
    limit: filters.limit,
    offset: filters.offset,
  );
});

/// ---------------------------------------------------------------------------
/// Budget detail
/// ---------------------------------------------------------------------------

final gtmBudgetDetailProvider = FutureProvider.autoDispose
    .family<GtmBudgetModel?, String>((ref, budgetId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  return ref.watch(gtmBudgetRepositoryProvider).getBudgetById(
        shopId: shop['id'].toString(),
        budgetId: budgetId,
      );
});

/// ---------------------------------------------------------------------------
/// Active budgets
/// ---------------------------------------------------------------------------

final gtmActiveBudgetsProvider =
    FutureProvider.autoDispose<List<GtmBudgetModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  return ref.watch(gtmBudgetRepositoryProvider).getActiveBudgets(
        shopId: shop['id'].toString(),
      );
});

/// ---------------------------------------------------------------------------
/// Budgets exceeding their allocation
/// ---------------------------------------------------------------------------

final gtmOverBudgetProvider =
    FutureProvider.autoDispose<List<GtmBudgetModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  return ref.watch(gtmBudgetRepositoryProvider).getOverBudget(
        shopId: shop['id'].toString(),
      );
});

/// ---------------------------------------------------------------------------
/// Budget summary
/// ---------------------------------------------------------------------------

final gtmBudgetSummaryProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return {
      'budget_count': 0,
      'total_budget': 0.0,
      'total_spent': 0.0,
      'total_committed': 0.0,
      'total_available': 0.0,
      'over_budget_count': 0,
    };
  }

  return ref.watch(gtmBudgetRepositoryProvider).getBudgetSummary(
        shopId: shop['id'].toString(),
      );
});

/// ---------------------------------------------------------------------------
/// Actions
/// ---------------------------------------------------------------------------

class GtmBudgetActions {
  GtmBudgetActions(this.ref);

  final Ref ref;

  GtmBudgetRepository get _repository =>
      ref.read(gtmBudgetRepositoryProvider);

  Future<GtmBudgetModel> create(GtmBudgetModel budget) async {
    budget.validate();

    final created = await _repository.createBudget(budget);

    _invalidateLists();
    return created;
  }

  Future<GtmBudgetModel> update(GtmBudgetModel budget) async {
    budget.validate();

    final updated = await _repository.updateBudget(budget);

    _invalidateLists();
    if (budget.id != null) { ref.invalidate(gtmBudgetDetailProvider(budget.id!)); }

    return updated;
  }

  Future<GtmBudgetModel> changeStatus({
    required String budgetId,
    required String status,
  }) async {
    if (!GtmBudgetModel.statuses.contains(status)) {
      throw ArgumentError('Statut de budget invalide : $status');
    }

    final shop = await ref.read(gtmShopProvider.future);

    if (shop == null || shop['id'] == null) {
      throw StateError('Aucune boutique active.');
    }

    final updated = await _repository.changeBudgetStatus(
      shopId: shop['id'].toString(),
      budgetId: budgetId,
      status: status,
    );

    _invalidateLists();
    ref.invalidate(gtmBudgetDetailProvider(budgetId));

    return updated;
  }

  Future<void> deleteDraft({required String budgetId}) async {
    final shop = await ref.read(gtmShopProvider.future);

    if (shop == null || shop['id'] == null) {
      throw StateError('Aucune boutique active.');
    }

    await _repository.deleteBudget(
      shopId: shop['id'].toString(),
      budgetId: budgetId,
    );

    _invalidateLists();
    ref.invalidate(gtmBudgetDetailProvider(budgetId));
  }

  void _invalidateLists() {
    ref.invalidate(gtmBudgetsProvider);
    ref.invalidate(gtmActiveBudgetsProvider);
    ref.invalidate(gtmOverBudgetProvider);
    ref.invalidate(gtmBudgetSummaryProvider);
  }

  Future<void> _transition({
    required String budgetId,
    required bool Function(GtmBudgetModel) canTransition,
    required String status,
    required String actionLabel,
  }) async {
    final budget = await ref.read(gtmBudgetDetailProvider(budgetId).future);

    if (budget == null) {
      throw StateError('Budget introuvable ou inaccessible.');
    }

    if (!canTransition(budget)) {
      throw StateError('Transition impossible : $actionLabel.');
    }

    await changeStatus(budgetId: budgetId, status: status);
  }

  Future<void> delete({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await deleteDraft(budgetId: budgetId.toString());
  }

  Future<void> activate({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canActivate,
      status: 'active',
      actionLabel: 'activation',
    );
  }

  Future<void> complete({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canComplete,
      status: 'completed',
      actionLabel: 'clôture',
    );
  }

  Future<void> archive({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canArchive,
      status: 'archived',
      actionLabel: 'archivage',
    );
  }

  Future<void> reopen({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canReopen,
      status: 'active',
      actionLabel: 'réactivation',
    );
  }
}

final gtmBudgetActionsProvider = Provider<GtmBudgetActions>((ref) => GtmBudgetActions(ref));
