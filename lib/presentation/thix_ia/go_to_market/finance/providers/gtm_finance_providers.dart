// lib/presentation/thix_ia/go_to_market/finance/providers/gtm_finance_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_category_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../models/gtm_financial_transaction_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_cashflow_model.dart';
import '../repositories/gtm_finance_repository.dart';

// ============================================================================
// REPOSITORY PROVIDER
// ============================================================================

final gtmFinanceRepositoryProvider =
    Provider<GtmFinanceRepository>((ref) {
  return GtmFinanceRepository(gtmDb);
});

// ============================================================================
// FINANCE FILTERS
// ============================================================================

class GtmFinanceFilters {
  final String? accountId;
  final String? transactionType;
  final String? transactionStatus;
  final String? revenueType;
  final String? revenueStatus;
  final String? cashflowPeriodType;
  final DateTime? startDate;
  final DateTime? endDate;
  final int limit;
  final int offset;

  const GtmFinanceFilters({
    this.accountId,
    this.transactionType,
    this.transactionStatus,
    this.revenueType,
    this.revenueStatus,
    this.cashflowPeriodType,
    this.startDate,
    this.endDate,
    this.limit = 50,
    this.offset = 0,
  });

  GtmFinanceFilters copyWith({
    String? accountId,
    String? transactionType,
    String? transactionStatus,
    String? revenueType,
    String? revenueStatus,
    String? cashflowPeriodType,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
    int? offset,
    bool clearAccount = false,
    bool clearTransactionType = false,
    bool clearTransactionStatus = false,
    bool clearRevenueType = false,
    bool clearRevenueStatus = false,
    bool clearCashflowPeriodType = false,
    bool clearStartDate = false,
    bool clearEndDate = false,
  }) {
    return GtmFinanceFilters(
      accountId: clearAccount ? null : accountId ?? this.accountId,
      transactionType: clearTransactionType
          ? null
          : transactionType ?? this.transactionType,
      transactionStatus: clearTransactionStatus
          ? null
          : transactionStatus ?? this.transactionStatus,
      revenueType:
          clearRevenueType ? null : revenueType ?? this.revenueType,
      revenueStatus:
          clearRevenueStatus ? null : revenueStatus ?? this.revenueStatus,
      cashflowPeriodType: clearCashflowPeriodType
          ? null
          : cashflowPeriodType ?? this.cashflowPeriodType,
      startDate: clearStartDate ? null : startDate ?? this.startDate,
      endDate: clearEndDate ? null : endDate ?? this.endDate,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }
}

final gtmFinanceFiltersProvider =
    StateProvider<GtmFinanceFilters>((ref) {
  return const GtmFinanceFilters();
});

// ============================================================================
// FINANCIAL ACCOUNTS
// ============================================================================

final gtmFinancialAccountsProvider =
    FutureProvider.autoDispose<List<GtmFinancialAccountModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) return [];

  return ref.watch(gtmFinanceRepositoryProvider).getAccounts(
        shopId: shop['id'].toString(),
      );
});

final gtmAllFinancialAccountsProvider =
    FutureProvider.autoDispose<List<GtmFinancialAccountModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) return [];

  return ref.watch(gtmFinanceRepositoryProvider).getAccounts(
        shopId: shop['id'].toString(),
        activeOnly: false,
      );
});

final gtmFinancialAccountDetailProvider = FutureProvider.autoDispose
    .family<GtmFinancialAccountModel?, String>((ref, accountId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null || accountId.isEmpty) {
    return null;
  }

  return ref.watch(gtmFinanceRepositoryProvider).getAccountById(
        shopId: shop['id'].toString(),
        accountId: accountId,
      );
});

// ============================================================================
// TRANSACTIONS
// ============================================================================

final gtmFinancialTransactionsProvider =
    FutureProvider.autoDispose<List<GtmFinancialTransactionModel>>(
        (ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) return [];

  final filters = ref.watch(gtmFinanceFiltersProvider);

  return ref.watch(gtmFinanceRepositoryProvider).getTransactions(
        shopId: shop['id'].toString(),
        accountId: filters.accountId,
        transactionType: filters.transactionType,
        status: filters.transactionStatus,
        startDate: filters.startDate,
        endDate: filters.endDate,
        limit: filters.limit,
        // offset: filters.offset,
      );
});

final gtmFinancialTransactionDetailProvider = FutureProvider.autoDispose
    .family<GtmFinancialTransactionModel?, String>(
        (ref, transactionId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null || transactionId.isEmpty) {
    return null;
  }

  return ref.watch(gtmFinanceRepositoryProvider).getTransactionById(
        shopId: shop['id'].toString(),
        transactionId: transactionId,
      );
});

// ============================================================================
// REVENUES
// ============================================================================

final gtmRevenuesProvider =
    FutureProvider.autoDispose<List<GtmRevenueModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) return [];

  final filters = ref.watch(gtmFinanceFiltersProvider);

  return ref.watch(gtmFinanceRepositoryProvider).getRevenues(
        shopId: shop['id'].toString(),
        revenueType: filters.revenueType,
        status: filters.revenueStatus,
        startDate: filters.startDate,
        endDate: filters.endDate,
        limit: filters.limit,
      );
});

final gtmRevenueDetailProvider = FutureProvider.autoDispose
    .family<GtmRevenueModel?, String>((ref, revenueId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null || revenueId.isEmpty) {
    return null;
  }

  return ref.watch(gtmFinanceRepositoryProvider).getRevenueById(
        shopId: shop['id'].toString(),
        revenueId: revenueId,
      );
});

// ============================================================================
// CASH FLOW
// ============================================================================

final gtmCashflowsProvider =
    FutureProvider.autoDispose<List<GtmCashflowModel>>((ref) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null) return [];

  final filters = ref.watch(gtmFinanceFiltersProvider);

  return ref.watch(gtmFinanceRepositoryProvider).getCashflows(
        shopId: shop['id'].toString(),
        periodType: filters.cashflowPeriodType,
        startDate: filters.startDate,
        endDate: filters.endDate,
        limit: filters.limit,
      );
});

final gtmCashflowDetailProvider = FutureProvider.autoDispose
    .family<GtmCashflowModel?, String>((ref, cashflowId) async {
  final shop = await ref.watch(gtmShopProvider.future);

  if (shop == null || shop['id'] == null || cashflowId.isEmpty) {
    return null;
  }

  return ref.watch(gtmFinanceRepositoryProvider).getCashflowById(
        shopId: shop['id'].toString(),
        cashflowId: cashflowId,
      );
});

// ============================================================================
// FINANCE ACTIONS
// ============================================================================

class GtmFinanceActions {
  final Ref ref;

  GtmFinanceActions(this.ref);

  GtmFinanceRepository get _repository =>
      ref.read(gtmFinanceRepositoryProvider);

  // --------------------------------------------------------------------------
  // ACCOUNTS
  // --------------------------------------------------------------------------

  Future<GtmFinancialAccountModel> createAccount(
    GtmFinancialAccountModel account,
  ) async {
    final result = await _repository.createAccount(account);
    _invalidateAccounts();
    return result;
  }

  Future<GtmFinancialAccountModel> updateAccount(
    GtmFinancialAccountModel account,
  ) async {
    final result = await _repository.updateAccount(account);
    _invalidateAccounts();

    if (account.id != null) {
      ref.invalidate(gtmFinancialAccountDetailProvider(account.id!));
    }

    return result;
  }

  Future<void> deactivateAccount({
    required String shopId,
    required String accountId,
  }) async {
    await _repository.deactivateAccount(
      shopId: shopId,
      accountId: accountId,
    );

    _invalidateAccounts();
    ref.invalidate(gtmFinancialAccountDetailProvider(accountId));
  }

  // --------------------------------------------------------------------------
  // TRANSACTIONS
  // --------------------------------------------------------------------------

  Future<GtmFinancialTransactionModel> createTransaction(
    GtmFinancialTransactionModel transaction,
  ) async {
    final result = await _repository.createTransaction(transaction);
    _invalidateTransactions();
    _invalidateAccounts();
    ref.invalidate(gtmCashflowsProvider);
    return result;
  }

  // --------------------------------------------------------------------------
  // REVENUES
  // --------------------------------------------------------------------------

  Future<GtmRevenueModel> createRevenue(
    GtmRevenueModel revenue,
  ) async {
    final result = await _repository.createRevenue(revenue);
    _invalidateRevenues();
    return result;
  }

  Future<GtmRevenueModel> updateRevenue(
    GtmRevenueModel revenue,
  ) async {
    final result = await _repository.updateRevenue(revenue);
    _invalidateRevenues();

    if (revenue.id != null) {
      ref.invalidate(gtmRevenueDetailProvider(revenue.id!));
    }

    return result;
  }

  // --------------------------------------------------------------------------
  // INVALIDATION
  // --------------------------------------------------------------------------

  void _invalidateAccounts() {
    ref.invalidate(gtmFinancialAccountsProvider);
    ref.invalidate(gtmAllFinancialAccountsProvider);
  }

  void _invalidateTransactions() {
    ref.invalidate(gtmFinancialTransactionsProvider);
  }

  void _invalidateRevenues() {
    ref.invalidate(gtmRevenuesProvider);
  }

  // --------------------------------------------------------------------------
  // EXTENDED ACTIONS
  // Implementations to be connected to repository methods.
  // --------------------------------------------------------------------------

  Future<void> markRevenueAsReceived({
    dynamic revenueId,
    dynamic shopId,
    dynamic receivedAmount,
    dynamic paymentMethod,
    dynamic paymentDate,
    dynamic accountId,
  }) async {}

  Future<void> cancelRevenue({
    dynamic revenueId,
    dynamic shopId,
    dynamic reason,
  }) async {}

  Future<void> recordRevenuePayment({
    dynamic revenueId,
    dynamic shopId,
    dynamic amount,
    dynamic accountId,
    dynamic paymentMethod,
    dynamic reference,
    dynamic paymentDate,
  }) async {}

  Future<void> deleteRevenue({
    dynamic revenueId,
    dynamic shopId,
  }) async {}

  Future<void> reactivateAccount({
    dynamic accountId,
    dynamic shopId,
  }) async {}

  Future<void> setAsDefault({
    dynamic accountId,
    dynamic shopId,
  }) async {}

  Future<void> markReconciled({
    dynamic accountId,
    dynamic shopId,
    dynamic reconciledBalance,
  }) async {}

  Future<void> postTransaction({
    dynamic transactionId,
    dynamic shopId,
  }) async {}

  Future<void> cancelTransaction({
    dynamic transactionId,
    dynamic shopId,
    dynamic reason,
  }) async {}

  Future<void> reverseTransaction({
    dynamic transactionId,
    dynamic shopId,
    dynamic reason,
  }) async {}
}

final gtmFinanceActionsProvider =
    Provider<GtmFinanceActions>((ref) => GtmFinanceActions(ref));

// ============================================================================
// EXPENSE CATEGORIES
// ============================================================================

final gtmExpenseCategoriesProvider =
    FutureProvider.autoDispose<List<GtmExpenseCategoryModel>>(
        (ref) async {
  return const [];
});

// ============================================================================
// REVENUE STATISTICS
// ============================================================================

final gtmRevenueStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return const {};
});
