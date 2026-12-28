// lib/presentation/thix_ia/go_to_market/finance/providers/gtm_expense_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_model.dart';
import '../repositories/gtm_expense_repository.dart';

// ============================================================================
// REPOSITORY PROVIDER
// ============================================================================

final gtmExpenseRepositoryProvider =
    Provider<GtmExpenseRepository>((ref) {
  return GtmExpenseRepository(gtmDb);
});

// ============================================================================
// EXPENSE FILTERS
// ============================================================================

class GtmExpenseFilters {
  final String? categoryId;
  final String? accountId;
  final String? supplierId;
  final String? approvalStatus;
  final String? paymentStatus;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? minAmount;
  final double? maxAmount;
  final String? query;
  final String orderBy;
  final bool ascending;
  final int limit;
  final int offset;

  const GtmExpenseFilters({
    this.categoryId,
    this.accountId,
    this.supplierId,
    this.approvalStatus,
    this.paymentStatus,
    this.startDate,
    this.endDate,
    this.minAmount,
    this.maxAmount,
    this.query,
    this.orderBy = 'expense_date',
    this.ascending = false,
    this.limit = 50,
    this.offset = 0,
  });

  GtmExpenseFilters copyWith({
    String? categoryId,
    String? accountId,
    String? supplierId,
    String? approvalStatus,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    double? minAmount,
    double? maxAmount,
    String? query,
    String? orderBy,
    bool? ascending,
    int? limit,
    int? offset,
    bool clearCategory = false,
    bool clearAccount = false,
    bool clearSupplier = false,
    bool clearApprovalStatus = false,
    bool clearPaymentStatus = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
    bool clearMinAmount = false,
    bool clearMaxAmount = false,
    bool clearQuery = false,
  }) {
    return GtmExpenseFilters(
      categoryId: clearCategory ? null : categoryId ?? this.categoryId,
      accountId: clearAccount ? null : accountId ?? this.accountId,
      supplierId: clearSupplier ? null : supplierId ?? this.supplierId,
      approvalStatus:
          clearApprovalStatus ? null : approvalStatus ?? this.approvalStatus,
      paymentStatus:
          clearPaymentStatus ? null : paymentStatus ?? this.paymentStatus,
      startDate: clearStartDate ? null : startDate ?? this.startDate,
      endDate: clearEndDate ? null : endDate ?? this.endDate,
      minAmount: clearMinAmount ? null : minAmount ?? this.minAmount,
      maxAmount: clearMaxAmount ? null : maxAmount ?? this.maxAmount,
      query: clearQuery ? null : query ?? this.query,
      orderBy: orderBy ?? this.orderBy,
      ascending: ascending ?? this.ascending,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }
}

// ============================================================================
// EXPENSE LIST PROVIDER
// ============================================================================

final gtmExpenseFiltersProvider =
    StateProvider<GtmExpenseFilters>((ref) {
  return const GtmExpenseFilters();
});

final gtmExpensesProvider =
    FutureProvider.autoDispose<List<GtmExpenseModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return [];
  }

  final filters = ref.watch(gtmExpenseFiltersProvider);

  return ref.watch(gtmExpenseRepositoryProvider).getExpenses(
        shopId: shop['id'].toString(),
        categoryId: filters.categoryId,
        accountId: filters.accountId,
        supplierId: filters.supplierId,
        approvalStatus: filters.approvalStatus,
        paymentStatus: filters.paymentStatus,
        startDate: filters.startDate,
        endDate: filters.endDate,
        minAmount: filters.minAmount,
        maxAmount: filters.maxAmount,
        query: filters.query,
        orderBy: filters.orderBy,
        ascending: filters.ascending,
        limit: filters.limit,
        offset: filters.offset,
      );
});

// ============================================================================
// SINGLE EXPENSE PROVIDER
// ============================================================================

final gtmExpenseDetailProvider = FutureProvider.autoDispose
    .family<GtmExpenseModel?, String>((ref, expenseId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null || expenseId.isEmpty) {
    return null;
  }

  return ref.watch(gtmExpenseRepositoryProvider).getExpenseById(
        shopId: shop['id'].toString(),
        expenseId: expenseId,
      );
});

// ============================================================================
// EXPENSE COUNT PROVIDER
// ============================================================================

final gtmExpenseCountProvider = FutureProvider.autoDispose
    .family<int, String?>((ref, paymentStatus) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return 0;
  }

  return ref.watch(gtmExpenseRepositoryProvider).countExpenses(
        shopId: shop['id'].toString(),
        paymentStatus: paymentStatus,
      );
});

// ============================================================================
// STATS PROVIDERS
// ============================================================================

final gtmExpenseStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  final filters = ref.watch(gtmExpenseFiltersProvider);

  return ref.watch(gtmExpenseRepositoryProvider).getStats(
        shopId: shop['id'].toString(),
        startDate: filters.startDate,
        endDate: filters.endDate,
      );
});

final gtmExpenseMonthlyStatsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>?>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  return ref.watch(gtmExpenseRepositoryProvider).getMonthlyStats(
        shopId: shop['id'].toString(),
        months: 12,
      );
});

final gtmExpenseCategoryBreakdownProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>?>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  final filters = ref.watch(gtmExpenseFiltersProvider);

  return ref.watch(gtmExpenseRepositoryProvider).getCategoryBreakdown(
        shopId: shop['id'].toString(),
        startDate: filters.startDate,
        endDate: filters.endDate,
      );
});

final gtmExpensePaymentMethodBreakdownProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>?>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) {
    return null;
  }

  final filters = ref.watch(gtmExpenseFiltersProvider);

  return ref.watch(gtmExpenseRepositoryProvider).getPaymentMethodBreakdown(
        shopId: shop['id'].toString(),
        startDate: filters.startDate,
        endDate: filters.endDate,
      );
});

// ============================================================================
// PAYMENT HISTORY PROVIDER
// ============================================================================

final gtmExpensePaymentsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>?, String>((ref, expenseId) async {
  if (expenseId.isEmpty) {
    return null;
  }

  return ref
      .watch(gtmExpenseRepositoryProvider)
      .getPaymentHistory(shopId: '', expenseId: expenseId);
});

// ============================================================================
// EXPENSE ACTIONS
// ============================================================================

class GtmExpenseActions {
  final Ref ref;

  GtmExpenseActions(this.ref);

  GtmExpenseRepository get _repository =>
      ref.read(gtmExpenseRepositoryProvider);

  String? get _currentUserId {
    final user = Supabase.instance.client.auth.currentUser;
    return user?.id;
  }

  Future<GtmExpenseModel> create(GtmExpenseModel expense) async {
    final result = await _repository.createExpense(expense);
    _invalidate();
    return result;
  }

  Future<GtmExpenseModel> update(GtmExpenseModel expense) async {
    final result = await _repository.updateExpense(expense);
    _invalidate(expense.id);
    return result;
  }

  Future<void> deleteDraft({
    required String expenseId,
    required String shopId,
  }) async {
    await _repository.deleteDraftExpense(
      expenseId: expenseId,
      shopId: shopId,
    );
    _invalidate(expenseId);
  }

  // Workflow: draft → pending
  Future<GtmExpenseModel> submit({
    required String expenseId,
    required String shopId,
  }) async {
    final result = await _repository.submitForApproval(
      expenseId: expenseId,
      shopId: shopId,
    );
    _invalidate(expenseId);
    return result;
  }

  // Workflow: pending → approved
  Future<GtmExpenseModel> approve({
    required String expenseId,
    required String shopId,
  }) async {
    final userId = _currentUserId;
    if (userId == null) {
      throw Exception('Utilisateur non connecté');
    }

    final result = await _repository.approveExpense(
      expenseId: expenseId,
      shopId: shopId,
      approvedBy: userId,
    );
    _invalidate(expenseId);
    return result;
  }

  // Workflow: pending → rejected
  Future<GtmExpenseModel> reject({
    required String expenseId,
    required String shopId,
    required String reason,
  }) async {
    final userId = _currentUserId;
    if (userId == null) {
      throw Exception('Utilisateur non connecté');
    }

    final result = await _repository.rejectExpense(
      expenseId: expenseId,
      shopId: shopId,
      rejectedBy: userId,
      reason: reason,
    );
    _invalidate(expenseId);
    return result;
  }

  // Workflow: rejected → draft
  Future<GtmExpenseModel> reopen({
    required String expenseId,
    required String shopId,
  }) async {
    final result = await _repository.reopenExpense(
      expenseId: expenseId,
      shopId: shopId,
    );
    _invalidate(expenseId);
    return result;
  }

  // Workflow: any → cancelled
  Future<GtmExpenseModel> cancel({
    required String expenseId,
    required String shopId,
    required String reason,
  }) async {
    final userId = _currentUserId;
    if (userId == null) {
      throw Exception('Utilisateur non connecté');
    }

    final result = await _repository.cancelExpense(
      expenseId: expenseId,
      shopId: shopId,
      cancelledBy: userId,
      reason: reason,
    );
    _invalidate(expenseId);
    return result;
  }

  // Payments
  Future<Map<String, dynamic>> recordPayment({
    required String expenseId,
    required double amount,
    required String accountId,
    String? paymentMethod,
    String? reference,
    DateTime? paymentDate,
  }) async {
    final expense = await _repository.recordPayment(
      shopId: '',
      expenseId: expenseId,
      amount: amount,
      accountId: accountId,
      paymentMethod: paymentMethod ?? 'cash',
      reference: reference,
      paymentDate: paymentDate,
    );
    final result = <String, dynamic>{
      'expense_id': expense.id,
      'payment_status': expense.paymentStatus,
    };
    _invalidate(expenseId);
    return result;
  }

  void _invalidate([String? expenseId]) {
    ref.invalidate(gtmExpensesProvider);
    ref.invalidate(gtmExpenseStatsProvider);
    ref.invalidate(gtmExpenseMonthlyStatsProvider);
    ref.invalidate(gtmExpenseCategoryBreakdownProvider);
    ref.invalidate(gtmExpensePaymentMethodBreakdownProvider);

    if (expenseId != null) {
      ref.invalidate(gtmExpenseDetailProvider(expenseId));
      ref.invalidate(gtmExpensePaymentsProvider(expenseId));
    }

    // Invalider tous les compteurs
    ref.invalidate(gtmExpenseCountProvider(null));
    ref.invalidate(gtmExpenseCountProvider('draft'));
    ref.invalidate(gtmExpenseCountProvider('pending'));
    ref.invalidate(gtmExpenseCountProvider('approved'));
    ref.invalidate(gtmExpenseCountProvider('rejected'));
    ref.invalidate(gtmExpenseCountProvider('paid'));
    ref.invalidate(gtmExpenseCountProvider('partially_paid'));
    ref.invalidate(gtmExpenseCountProvider('overdue'));
  }
}

final gtmExpenseActionsProvider = Provider<GtmExpenseActions>((ref) {
  return GtmExpenseActions(ref);
});
