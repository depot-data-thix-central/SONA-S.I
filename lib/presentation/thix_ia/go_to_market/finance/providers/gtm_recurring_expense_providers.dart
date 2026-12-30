
// lib/presentation/thix_ia/go_to_market/finance/providers/gtm_recurring_expense_providers.dart
//
// NYIKA IA — Go to Market · Recurring Expense Providers
// Providers Riverpod pour les dépenses récurrentes.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_recurring_expense_model.dart';
import '../repositories/gtm_recurring_expense_repository.dart';

// -----------------------------------------------------------------------------
// Repository
// -----------------------------------------------------------------------------

final gtmRecurringExpenseRepositoryProvider =
    Provider<GtmRecurringExpenseRepository>((ref) {
  return GtmRecurringExpenseRepository(gtmDb);
});

// -----------------------------------------------------------------------------
// Filters
// -----------------------------------------------------------------------------

class GtmRecurringExpenseFilters {
  final String? status;
  final String? frequency;
  final int limit;
  final int offset;

  const GtmRecurringExpenseFilters({
    this.status,
    this.frequency,
    this.limit = 100,
    this.offset = 0,
  });

  GtmRecurringExpenseFilters copyWith({
    String? status,
    bool clearStatus = false,
    String? frequency,
    bool clearFrequency = false,
    int? limit,
    int? offset,
  }) {
    return GtmRecurringExpenseFilters(
      status: clearStatus ? null : (status ?? this.status),
      frequency: clearFrequency ? null : (frequency ?? this.frequency),
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  bool get hasFilters => status != null || frequency != null;

  GtmRecurringExpenseFilters reset() {
    return const GtmRecurringExpenseFilters();
  }
}

final gtmRecurringExpenseFiltersProvider =
    StateProvider<GtmRecurringExpenseFilters>((ref) {
  return const GtmRecurringExpenseFilters();
});

// -----------------------------------------------------------------------------
// List
// -----------------------------------------------------------------------------

final gtmRecurringExpensesProvider =
    FutureProvider.autoDispose<List<GtmRecurringExpenseModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);
  final shopId = shop['id']?.toString();

  if (shopId == null || shopId.isEmpty) {
    return [];
  }

  final filters = ref.watch(gtmRecurringExpenseFiltersProvider);
  final repository = ref.watch(gtmRecurringExpenseRepositoryProvider);

  return repository.getRecurringExpenses(
    shopId: shopId,
    status: filters.status,
    frequency: filters.frequency,
    limit: filters.limit,
    offset: filters.offset,
  );
});

// -----------------------------------------------------------------------------
// Detail
// -----------------------------------------------------------------------------

final gtmRecurringExpenseDetailProvider =
    FutureProvider.autoDispose.family<GtmRecurringExpenseModel?, String>(
  (ref, recurringExpenseId) async {
    final shop = await ref.watch(gtmShopProvider.future);
    final shopId = shop['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      return null;
    }

    final repository = ref.watch(gtmRecurringExpenseRepositoryProvider);

    return repository.getRecurringExpenseById(
      shopId: shopId,
      recurringExpenseId: recurringExpenseId,
    );
  },
);

// -----------------------------------------------------------------------------
// Status counts
// -----------------------------------------------------------------------------

final gtmRecurringExpenseStatusCountsProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);
  final shopId = shop['id']?.toString();

  if (shopId == null || shopId.isEmpty) {
    return {};
  }

  final repository = ref.watch(gtmRecurringExpenseRepositoryProvider);

  return repository.getStatusCounts(shopId: shopId);
});

// -----------------------------------------------------------------------------
// Due expenses
// -----------------------------------------------------------------------------

final gtmDueRecurringExpensesProvider =
    FutureProvider.autoDispose<List<GtmRecurringExpenseModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);
  final shopId = shop['id']?.toString();

  if (shopId == null || shopId.isEmpty) {
    return [];
  }

  final repository = ref.watch(gtmRecurringExpenseRepositoryProvider);

  return repository.getDueRecurringExpenses(
    shopId: shopId,
  );
});

// -----------------------------------------------------------------------------
// Actions
// -----------------------------------------------------------------------------

class GtmRecurringExpenseActions {
  final Ref ref;

  GtmRecurringExpenseActions(this.ref);

  GtmRecurringExpenseRepository get _repository =>
      ref.read(gtmRecurringExpenseRepositoryProvider);

  Future<GtmRecurringExpenseModel> create(
    GtmRecurringExpenseModel expense,
  ) async {
    final result = await _repository.createRecurringExpense(
      expense: expense,
    );

    _invalidateAll();
    return result;
  }

  Future<GtmRecurringExpenseModel> update(
    GtmRecurringExpenseModel expense,
  ) async {
    final result = await _repository.updateRecurringExpense(
      expense: expense,
    );

    _invalidateAll();
    if (expense.id != null) {
      ref.invalidate(gtmRecurringExpenseDetailProvider(expense.id!));
    }

    return result;
  }

  Future<GtmRecurringExpenseModel> pause(String id) async {
    final shop = await ref.read(gtmShopProvider.future);
    final shopId = shop['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      throw Exception('Boutique introuvable.');
    }

    final result = await _repository.pause(
      shopId: shopId,
      recurringExpenseId: id,
    );

    _invalidateAll();
    ref.invalidate(gtmRecurringExpenseDetailProvider(id));
    return result;
  }

  Future<GtmRecurringExpenseModel> resume(String id) async {
    final shop = await ref.read(gtmShopProvider.future);
    final shopId = shop['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      throw Exception('Boutique introuvable.');
    }

    final result = await _repository.resume(
      shopId: shopId,
      recurringExpenseId: id,
    );

    _invalidateAll();
    ref.invalidate(gtmRecurringExpenseDetailProvider(id));
    return result;
  }

  Future<GtmRecurringExpenseModel> cancel(String id) async {
    final shop = await ref.read(gtmShopProvider.future);
    final shopId = shop['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      throw Exception('Boutique introuvable.');
    }

    final result = await _repository.cancel(
      shopId: shopId,
      recurringExpenseId: id,
    );

    _invalidateAll();
    ref.invalidate(gtmRecurringExpenseDetailProvider(id));
    return result;
  }

  Future<void> deleteDraft(String id) async {
    final shop = await ref.read(gtmShopProvider.future);
    final shopId = shop['id']?.toString();

    if (shopId == null || shopId.isEmpty) {
      throw Exception('Boutique introuvable.');
    }

    await _repository.deleteDraft(
      shopId: shopId,
      recurringExpenseId: id,
    );

    _invalidateAll();
    ref.invalidate(gtmRecurringExpenseDetailProvider(id));
  }

  void _invalidateAll() {
    ref.invalidate(gtmRecurringExpensesProvider);
    ref.invalidate(gtmRecurringExpenseStatusCountsProvider);
    ref.invalidate(gtmDueRecurringExpensesProvider);
  }
}

final gtmRecurringExpenseActionsProvider =
    Provider<GtmRecurringExpenseActions>((ref) {
  return GtmRecurringExpenseActions(ref);
});
