

// lib/presentation/billing/providers/billing_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/subscription_model.dart';
import '../repositories/billing_repository.dart';

/// ===============================================================
/// NYIKA IA — BILLING PROVIDER
/// ===============================================================
/// Contrôleur central du système SaaS Billing.
///
/// Gère :
/// - Plans et tarifs
/// - Comptes de facturation
/// - Abonnements
/// - Paiements et transactions
/// - Factures et remboursements
/// - Crédits et avoirs
/// - Quotas et consommations
/// - Entitlements
/// - Notifications
/// - Permissions
/// - Tableau de bord
///
/// Les décisions financières définitives restent côté serveur.
/// ===============================================================

/// Repository partagé.
final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return BillingRepository();
});

/// ===============================================================
/// BILLING STATE
/// ===============================================================

class BillingState {
  final bool isLoading;
  final String? errorMessage;
  final DateTime? lastUpdated;

  final Map<String, dynamic>? dashboard;
  final Map<String, dynamic>? billingAccount;

  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> planPrices;
  final List<Map<String, dynamic>> planFeatures;
  final List<Map<String, dynamic>> planLimits;

  final SubscriptionModel? subscription;
  final List<SubscriptionModel> subscriptionHistory;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> subscriptionEvents;

  final List<Map<String, dynamic>> paymentAttempts;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> paymentMethods;
  final List<Map<String, dynamic>> refunds;

  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> invoicePayments;

  final List<Map<String, dynamic>> credits;
  final List<Map<String, dynamic>> creditLedger;

  final List<Map<String, dynamic>> usageEvents;
  final List<Map<String, dynamic>> usagePeriods;
  final List<Map<String, dynamic>> entitlements;

  final List<Map<String, dynamic>> notifications;
  final List<Map<String, dynamic>> permissions;

  const BillingState({
    this.isLoading = false,
    this.errorMessage,
    this.lastUpdated,
    this.dashboard,
    this.billingAccount,
    this.plans = const [],
    this.planPrices = const [],
    this.planFeatures = const [],
    this.planLimits = const [],
    this.subscription,
    this.subscriptionHistory = const [],
    this.subscriptions = const [],
    this.subscriptionEvents = const [],
    this.paymentAttempts = const [],
    this.transactions = const [],
    this.paymentMethods = const [],
    this.refunds = const [],
    this.invoices = const [],
    this.invoicePayments = const [],
    this.credits = const [],
    this.creditLedger = const [],
    this.usageEvents = const [],
    this.usagePeriods = const [],
    this.entitlements = const [],
    this.notifications = const [],
    this.permissions = const [],
  });

  BillingState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastUpdated,
    Map<String, dynamic>? dashboard,
    bool clearDashboard = false,
    Map<String, dynamic>? billingAccount,
    bool clearBillingAccount = false,
    List<Map<String, dynamic>>? plans,
    List<Map<String, dynamic>>? planPrices,
    List<Map<String, dynamic>>? planFeatures,
    List<Map<String, dynamic>>? planLimits,
    SubscriptionModel? subscription,
    bool clearSubscription = false,
    List<SubscriptionModel>? subscriptionHistory,
    List<Map<String, dynamic>>? subscriptions,
    List<Map<String, dynamic>>? subscriptionEvents,
    List<Map<String, dynamic>>? paymentAttempts,
    List<Map<String, dynamic>>? transactions,
    List<Map<String, dynamic>>? paymentMethods,
    List<Map<String, dynamic>>? refunds,
    List<Map<String, dynamic>>? invoices,
    List<Map<String, dynamic>>? invoicePayments,
    List<Map<String, dynamic>>? credits,
    List<Map<String, dynamic>>? creditLedger,
    List<Map<String, dynamic>>? usageEvents,
    List<Map<String, dynamic>>? usagePeriods,
    List<Map<String, dynamic>>? entitlements,
    List<Map<String, dynamic>>? notifications,
    List<Map<String, dynamic>>? permissions,
  }) {
    return BillingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      dashboard:
          clearDashboard ? null : dashboard ?? this.dashboard,
      billingAccount: clearBillingAccount
          ? null
          : billingAccount ?? this.billingAccount,
      plans: plans ?? this.plans,
      planPrices: planPrices ?? this.planPrices,
      planFeatures: planFeatures ?? this.planFeatures,
      planLimits: planLimits ?? this.planLimits,
      subscription: clearSubscription
          ? null
          : subscription ?? this.subscription,
      subscriptionHistory:
          subscriptionHistory ?? this.subscriptionHistory,
      subscriptions: subscriptions ?? this.subscriptions,
      subscriptionEvents:
          subscriptionEvents ?? this.subscriptionEvents,
      paymentAttempts: paymentAttempts ?? this.paymentAttempts,
      transactions: transactions ?? this.transactions,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      refunds: refunds ?? this.refunds,
      invoices: invoices ?? this.invoices,
      invoicePayments: invoicePayments ?? this.invoicePayments,
      credits: credits ?? this.credits,
      creditLedger: creditLedger ?? this.creditLedger,
      usageEvents: usageEvents ?? this.usageEvents,
      usagePeriods: usagePeriods ?? this.usagePeriods,
      entitlements: entitlements ?? this.entitlements,
      notifications: notifications ?? this.notifications,
      permissions: permissions ?? this.permissions,
    );
  }

  bool get hasSubscription => subscription != null;

  bool get hasPlans => plans.isNotEmpty;

  int get unreadNotificationsCount => notifications
      .where((item) => item['is_read'] != true)
      .length;

  int get pendingPaymentsCount => paymentAttempts
      .where((item) =>
          item['status'] == 'pending' ||
          item['status'] == 'processing')
      .length;

  int get unpaidInvoicesCount => invoices
      .where((item) =>
          item['status'] == 'pending' ||
          item['status'] == 'overdue' ||
          item['status'] == 'unpaid')
      .length;
}

/// ===============================================================
/// BILLING NOTIFIER
/// ===============================================================

class BillingNotifier extends AsyncNotifier<BillingState> {
  late BillingRepository _repository;

  BillingState get currentState =>
      state.valueOrNull ?? const BillingState();

  @override
  Future<BillingState> build() async {
    _repository = ref.watch(billingRepositoryProvider);
    return const BillingState();
  }

  /// Exécute une opération en conservant les données précédentes
  /// si une erreur survient.
  Future<T> _execute<T>(
    Future<T> Function() operation,
  ) async {
    final previous = currentState;

    state = AsyncData(
      previous.copyWith(
        isLoading: true,
        clearError: true,
      ),
    );

    try {
      final result = await operation();

      state = AsyncData(
        currentState.copyWith(
          isLoading: false,
          lastUpdated: DateTime.now(),
          clearError: true,
        ),
      );

      return result;
    } catch (error, stackTrace) {
      state = AsyncData(
        currentState.copyWith(
          isLoading: false,
          errorMessage: error.toString(),
        ),
      );

      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  void _update(BillingState Function(BillingState) transform) {
    state = AsyncData(transform(currentState));
  }

  void clearError() {
    _update((value) => value.copyWith(clearError: true));
  }

  void clearLocalCache() {
    _repository.clearLocalCache();
  }

  void resetState() {
    _repository.clearLocalCache();
    state = const AsyncData(BillingState());
  }

  /// =============================================================
  /// 1. GLOBAL BILLING
  /// =============================================================

  Future<void> loadBilling() async {
    await _execute(() async {
      final results = await Future.wait<dynamic>([
        _repository.getPlans(),
        _repository.getCurrentSubscription(),
      ]);

      _update((value) => value.copyWith(
            plans: results[0] as List<Map<String, dynamic>>,
            subscription: results[1] as SubscriptionModel?,
            clearSubscription: results[1] == null,
          ));
    });
  }

  Future<void> refreshBilling() => loadBilling();

  /// =============================================================
  /// 2. PLANS & PRICING
  /// =============================================================

  Future<void> loadPlans({bool activeOnly = true}) async {
    await _execute(() async {
      final result = await _repository.getPlans(
        activeOnly: activeOnly,
      );

      _update((value) => value.copyWith(plans: result));
    });
  }

  Future<Map<String, dynamic>?> loadPlan(String planId) {
    return _execute(() => _repository.getPlanById(planId));
  }

  Future<Map<String, dynamic>?> loadPlanByCode(String code) {
    return _execute(() => _repository.getPlanByCode(code));
  }

  Future<void> loadPlanPrices(
    String planId, {
    String? currency,
    String? period,
  }) async {
    await _execute(() async {
      final result = await _repository.getPlanPrices(
        planId,
        currency: currency,
        period: period,
      );

      _update((value) => value.copyWith(planPrices: result));
    });
  }

  Future<void> loadPlanFeatures(String planId) async {
    await _execute(() async {
      final result = await _repository.getAllPlanFeatures(planId);

      _update((value) => value.copyWith(planFeatures: result));
    });
  }

  Future<void> loadPlanLimits(String planId) async {
    await _execute(() async {
      final result = await _repository.getPlanLimits(planId);

      _update((value) => value.copyWith(planLimits: result));
    });
  }

  /// =============================================================
  /// 3. BILLING ACCOUNT
  /// =============================================================

  Future<void> loadBillingAccount(String accountId) async {
    await _execute(() async {
      final result = await _repository.getBillingAccount(accountId);

      _update((value) => value.copyWith(
            billingAccount: result,
            clearBillingAccount: result == null,
          ));
    });
  }

  Future<void> loadBillingAccountByCompany(String companyId) async {
    await _execute(() async {
      final result =
          await _repository.getBillingAccountByCompany(companyId);

      _update((value) => value.copyWith(
            billingAccount: result,
            clearBillingAccount: result == null,
          ));
    });
  }

  Future<Map<String, dynamic>> createBillingAccount(
    Map<String, dynamic> data,
  ) {
    return _execute(() async {
      final result = await _repository.createBillingAccount(data);

      _update((value) => value.copyWith(billingAccount: result));

      return result;
    });
  }

  Future<Map<String, dynamic>> updateBillingAccount(
    String accountId,
    Map<String, dynamic> data,
  ) {
    return _execute(() async {
      final result = await _repository.updateBillingAccount(
        accountId,
        data,
      );

      _update((value) => value.copyWith(billingAccount: result));

      return result;
    });
  }

  /// =============================================================
  /// 4. SUBSCRIPTIONS
  /// =============================================================

  Future<void> loadCurrentSubscription() async {
    await _execute(() async {
      final result = await _repository.getCurrentSubscription();

      _update((value) => value.copyWith(
            subscription: result,
            clearSubscription: result == null,
          ));
    });
  }

  Future<void> loadSubscriptionHistory() async {
    await _execute(() async {
      final result = await _repository.getSubscriptionHistory();

      _update((value) => value.copyWith(
            subscriptionHistory: result,
          ));
    });
  }

  Future<void> loadSubscriptions({
    String? accountId,
    String? status,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getSubscriptions(
        accountId: accountId,
        status: status,
        limit: limit,
      );

      _update((value) => value.copyWith(subscriptions: result));
    });
  }

  Future<Map<String, dynamic>> createSubscription(
    Map<String, dynamic> data,
  ) {
    return _execute(() async {
      final result = await _repository.createSubscription(data);
      await _refreshSubscriptionAfterCommand();
      return result;
    });
  }

  Future<Map<String, dynamic>> changeSubscriptionPlan({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) {
    return _execute(() async {
      final result = await _repository.changeSubscriptionPlan(
        subscriptionId: subscriptionId,
        newPlanId: newPlanId,
        newPriceId: newPriceId,
      );

      await _refreshSubscriptionAfterCommand();
      return result;
    });
  }

  Future<Map<String, dynamic>> previewPlanChange({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) {
    return _execute(() => _repository.previewPlanChange(
          subscriptionId: subscriptionId,
          newPlanId: newPlanId,
          newPriceId: newPriceId,
        ));
  }

  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
    required String reason,
    bool immediately = false,
  }) {
    return _execute(() async {
      final result = await _repository.cancelSubscription(
        subscriptionId: subscriptionId,
        reason: reason,
        immediately: immediately,
      );

      await _refreshSubscriptionAfterCommand();
      return result;
    });
  }

  Future<Map<String, dynamic>> renewSubscription(
    String subscriptionId,
  ) {
    return _execute(() async {
      final result = await _repository.renewSubscription(subscriptionId);
      await _refreshSubscriptionAfterCommand();
      return result;
    });
  }

  Future<void> _refreshSubscriptionAfterCommand() async {
    final result = await _repository.getCurrentSubscription();

    _update((value) => value.copyWith(
          subscription: result,
          clearSubscription: result == null,
        ));
  }

  /// =============================================================
  /// 5. PAYMENTS
  /// =============================================================

  Future<void> loadPaymentAttempts({
    String? accountId,
    String? status,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getPaymentAttempts(
        accountId: accountId,
        status: status,
        limit: limit,
      );

      _update((value) => value.copyWith(paymentAttempts: result));
    });
  }

  Future<void> loadTransactions({
    String? accountId,
    String? status,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getTransactions(
        accountId: accountId,
        status: status,
        limit: limit,
      );

      _update((value) => value.copyWith(transactions: result));
    });
  }

  Future<void> loadPaymentMethods(String accountId) async {
    await _execute(() async {
      final result = await _repository.getPaymentMethods(accountId);

      _update((value) => value.copyWith(paymentMethods: result));
    });
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String subscriptionId,
    required String priceId,
    required String paymentChannel,
    required String currency,
    required int amount,
  }) {
    return _execute(() => _repository.initiatePayment(
          subscriptionId: subscriptionId,
          priceId: priceId,
          paymentChannel: paymentChannel,
          currency: currency,
          amount: amount,
        ));
  }

  Future<Map<String, dynamic>> verifyPayment(String paymentId) {
    return _execute(() async {
      final result = await _repository.verifyPayment(paymentId);

      await loadPaymentAttempts();
      return result;
    });
  }

  Future<Map<String, dynamic>> requestRefund({
    required String transactionId,
    required int amount,
    required String reason,
  }) {
    return _execute(() => _repository.requestRefund(
          transactionId: transactionId,
          amount: amount,
          reason: reason,
        ));
  }

  Future<void> loadRefunds({String? transactionId}) async {
    await _execute(() async {
      final result = await _repository.getRefunds(
        transactionId: transactionId,
      );

      _update((value) => value.copyWith(refunds: result));
    });
  }

  /// =============================================================
  /// 6. INVOICES
  /// =============================================================

  Future<void> loadInvoices({
    String? accountId,
    String? status,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getInvoices(
        accountId: accountId,
        status: status,
        limit: limit,
      );

      _update((value) => value.copyWith(invoices: result));
    });
  }

  Future<Map<String, dynamic>?> loadInvoice(String invoiceId) {
    return _execute(() => _repository.getInvoiceById(invoiceId));
  }

  Future<void> loadInvoicePayments(String invoiceId) async {
    await _execute(() async {
      final result = await _repository.getInvoicePayments(invoiceId);

      _update((value) => value.copyWith(invoicePayments: result));
    });
  }

  Future<Map<String, dynamic>> createInvoice(
    Map<String, dynamic> data,
  ) {
    return _execute(() => _repository.createInvoice(data));
  }

  Future<Map<String, dynamic>> issueInvoice(String invoiceId) {
    return _execute(() => _repository.issueInvoice(invoiceId));
  }

  Future<Map<String, dynamic>> voidInvoice({
    required String invoiceId,
    required String reason,
  }) {
    return _execute(() => _repository.voidInvoice(
          invoiceId: invoiceId,
          reason: reason,
        ));
  }

  Future<Map<String, dynamic>> previewInvoice(
    Map<String, dynamic> data,
  ) {
    return _execute(() => _repository.previewInvoice(data));
  }

  /// =============================================================
  /// 7. CREDITS
  /// =============================================================

  Future<void> loadCredits({
    required String accountId,
    String? status,
  }) async {
    await _execute(() async {
      final result = await _repository.getCredits(
        accountId: accountId,
        status: status,
      );

      _update((value) => value.copyWith(credits: result));
    });
  }

  Future<void> loadCreditLedger(String creditId) async {
    await _execute(() async {
      final result = await _repository.getCreditLedger(creditId);

      _update((value) => value.copyWith(creditLedger: result));
    });
  }

  Future<Map<String, dynamic>> applyCredit({
    required String creditId,
    required String invoiceId,
    required int amount,
  }) {
    return _execute(() => _repository.applyCredit(
          creditId: creditId,
          invoiceId: invoiceId,
          amount: amount,
        ));
  }

  Future<Map<String, dynamic>> previewCreditApplication({
    required String creditId,
    required int amount,
  }) {
    return _execute(() => _repository.previewCreditApplication(
          creditId: creditId,
          amount: amount,
        ));
  }

  /// =============================================================
  /// 8. USAGE & ENTITLEMENTS
  /// =============================================================

  Future<void> loadUsageEvents({
    required String accountId,
    String? featureCode,
    DateTime? from,
    DateTime? to,
    int limit = 100,
  }) async {
    await _execute(() async {
      final result = await _repository.getUsageEvents(
        accountId: accountId,
        featureCode: featureCode,
        from: from,
        to: to,
        limit: limit,
      );

      _update((value) => value.copyWith(usageEvents: result));
    });
  }

  Future<void> loadUsagePeriods(String accountId) async {
    await _execute(() async {
      final result = await _repository.getUsagePeriods(accountId);

      _update((value) => value.copyWith(usagePeriods: result));
    });
  }

  Future<void> loadEntitlements(String subscriptionId) async {
    await _execute(() async {
      final result =
          await _repository.getEntitlements(subscriptionId);

      _update((value) => value.copyWith(entitlements: result));
    });
  }

  Future<Map<String, dynamic>> checkEntitlement({
    required String accountId,
    required String featureCode,
  }) {
    return _execute(() => _repository.checkEntitlement(
          accountId: accountId,
          featureCode: featureCode,
        ));
  }

  Future<Map<String, dynamic>> recordUsage({
    required String accountId,
    required String featureCode,
    required int quantity,
    Map<String, dynamic> metadata = const {},
  }) {
    return _execute(() => _repository.recordUsage(
          accountId: accountId,
          featureCode: featureCode,
          quantity: quantity,
          metadata: metadata,
        ));
  }

  /// =============================================================
  /// 9. NOTIFICATIONS
  /// =============================================================

  Future<void> loadNotifications({
    required String accountId,
    bool? unreadOnly,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getNotifications(
        accountId: accountId,
        unreadOnly: unreadOnly,
        limit: limit,
      );

      _update((value) => value.copyWith(notifications: result));
    });
  }

  Future<Map<String, dynamic>> markNotificationAsRead(
    String notificationId,
  ) {
    return _execute(() => _repository.markNotificationAsRead(
          notificationId,
        ));
  }

  Future<Map<String, dynamic>> markAllNotificationsAsRead(
    String accountId,
  ) {
    return _execute(() => _repository.markAllNotificationsAsRead(
          accountId,
        ));
  }

  /// =============================================================
  /// 10. EVENTS & AUDIT
  /// =============================================================

  Future<void> loadSubscriptionEvents(String subscriptionId) async {
    await _execute(() async {
      final result =
          await _repository.getSubscriptionEvents(subscriptionId);

      _update((value) => value.copyWith(subscriptionEvents: result));
    });
  }

  Future<void> loadWebhookEvents({
    String? status,
    int limit = 50,
  }) async {
    await _execute(() async {
      final result = await _repository.getWebhookEvents(
        status: status,
        limit: limit,
      );

      // Les événements webhook sont conservés dans l'historique
      // générique de transactions pour consultation temporaire.
      _update((value) => value.copyWith(
            subscriptionEvents: result,
          ));
    });
  }

  /// =============================================================
  /// 11. PAGINATION
  /// =============================================================

  Future<BillingPageResult<Map<String, dynamic>>> loadInvoicePage({
    String? accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _execute(() => _repository.getInvoicePage(
          accountId: accountId,
          limit: limit,
          offset: offset,
        ));
  }

  Future<BillingPageResult<Map<String, dynamic>>> loadTransactionPage({
    String? accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _execute(() => _repository.getTransactionPage(
          accountId: accountId,
          limit: limit,
          offset: offset,
        ));
  }

  Future<BillingPageResult<Map<String, dynamic>>>
      loadNotificationPage({
    required String accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _execute(() => _repository.getNotificationPage(
          accountId: accountId,
          limit: limit,
          offset: offset,
        ));
  }

  /// =============================================================
  /// 12. PERMISSIONS
  /// =============================================================

  Future<void> loadBillingPermissions({
    required String companyId,
    required String userId,
  }) async {
    await _execute(() async {
      final result = await _repository.getBillingPermissions(
        companyId: companyId,
        userId: userId,
      );

      _update((value) => value.copyWith(permissions: result));
    });
  }

  Future<Map<String, dynamic>> checkBillingPermission({
    required String companyId,
    required String userId,
    required String permission,
  }) {
    return _execute(() => _repository.checkBillingPermission(
          companyId: companyId,
          userId: userId,
          permission: permission,
        ));
  }

  /// =============================================================
  /// 13. DASHBOARD & REPORTING
  /// =============================================================

  Future<void> loadBillingDashboard(String accountId) async {
    await _execute(() async {
      final result =
          await _repository.getBillingDashboard(accountId);

      _update((value) => value.copyWith(dashboard: result));
    });
  }

  Future<Map<String, dynamic>> loadRenewalPreview(
    String subscriptionId,
  ) {
    return _execute(() => _repository.getRenewalPreview(subscriptionId));
  }

  Future<Map<String, dynamic>> loadBillingSummary(
    String accountId,
  ) {
    return _execute(() => _repository.getBillingSummary(accountId));
  }
}

/// ===============================================================
/// MAIN PROVIDER
/// ===============================================================

final billingProvider =
    AsyncNotifierProvider<BillingNotifier, BillingState>(
  BillingNotifier.new,
);

/// Alias de compatibilité pour les pages Billing.
final billingNotifierProvider = billingProvider;

/// ===============================================================
/// SELECTORS
/// ===============================================================

final billingPlansProvider = Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) => value.valueOrNull?.plans ?? const [],
    ),
  );
});

final billingSubscriptionProvider = Provider<SubscriptionModel?>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) => value.valueOrNull?.subscription,
    ),
  );
});

final billingInvoicesProvider =
    Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) => value.valueOrNull?.invoices ?? const [],
    ),
  );
});

final billingNotificationsProvider =
    Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) => value.valueOrNull?.notifications ?? const [],
    ),
  );
});

final billingLoadingProvider = Provider<bool>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) =>
          value.isLoading || (value.valueOrNull?.isLoading ?? false),
    ),
  );
});

final billingErrorProvider = Provider<String?>((ref) {
  return ref.watch(
    billingProvider.select(
      (value) =>
          value.valueOrNull?.errorMessage ??
          (value.hasError ? value.error.toString() : null),
    ),
  );
});
