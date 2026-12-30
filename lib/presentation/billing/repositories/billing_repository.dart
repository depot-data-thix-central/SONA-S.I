
// lib/presentation/billing/repositories/billing_repository.dart

import '../models/subscription_model.dart';

/// ===============================================================
/// NYIKA IA — BILLING DATA SOURCE
/// ===============================================================
/// Contrat entre le repository Flutter et la future infrastructure.
/// L'implémentation Supabase sera ajoutée ultérieurement.
/// ===============================================================

abstract class BillingDataSource {
  Future<List<Map<String, dynamic>>> readMany({
    required String collection,
    Map<String, dynamic> filters = const {},
    int? limit,
    int? offset,
    String? orderBy,
    bool descending = false,
  });

  Future<Map<String, dynamic>?> readOne({
    required String collection,
    required String id,
  });

  Future<Map<String, dynamic>> create({
    required String collection,
    required Map<String, dynamic> data,
  });

  Future<Map<String, dynamic>> update({
    required String collection,
    required String id,
    required Map<String, dynamic> data,
  });

  Future<void> delete({
    required String collection,
    required String id,
  });

  Future<Map<String, dynamic>> execute({
    required String operation,
    Map<String, dynamic> parameters = const {},
  });
}

/// Source temporaire sans backend.
/// Les lectures sont vides et les écritures sont bloquées.
class UnavailableBillingDataSource implements BillingDataSource {
  const UnavailableBillingDataSource();

  @override
  Future<List<Map<String, dynamic>>> readMany({
    required String collection,
    Map<String, dynamic> filters = const {},
    int? limit,
    int? offset,
    String? orderBy,
    bool descending = false,
  }) async => [];

  @override
  Future<Map<String, dynamic>?> readOne({
    required String collection,
    required String id,
  }) async => null;

  @override
  Future<Map<String, dynamic>> create({
    required String collection,
    required Map<String, dynamic> data,
  }) {
    throw const BillingRepositoryException(
      'Backend Billing non connecté.',
    );
  }

  @override
  Future<Map<String, dynamic>> update({
    required String collection,
    required String id,
    required Map<String, dynamic> data,
  }) {
    throw const BillingRepositoryException(
      'Backend Billing non connecté.',
    );
  }

  @override
  Future<void> delete({
    required String collection,
    required String id,
  }) {
    throw const BillingRepositoryException(
      'Backend Billing non connecté.',
    );
  }

  @override
  Future<Map<String, dynamic>> execute({
    required String operation,
    Map<String, dynamic> parameters = const {},
  }) {
    throw const BillingRepositoryException(
      'Backend Billing non connecté.',
    );
  }
}

/// ===============================================================
/// EXCEPTIONS
/// ===============================================================

class BillingRepositoryException implements Exception {
  final String message;
  final String? code;

  const BillingRepositoryException(
    this.message, {
    this.code,
  });

  @override
  String toString() => 'BillingRepositoryException: $message';
}

/// ===============================================================
/// PAGINATION
/// ===============================================================

class BillingPageResult<T> {
  final List<T> items;
  final int limit;
  final int offset;
  final bool hasMore;

  const BillingPageResult({
    required this.items,
    required this.limit,
    required this.offset,
    required this.hasMore,
  });
}

/// ===============================================================
/// NYIKA IA BILLING REPOSITORY
/// ===============================================================

class BillingRepository {
  final BillingDataSource _source;

  BillingRepository({
    BillingDataSource? dataSource,
  }) : _source = dataSource ?? const UnavailableBillingDataSource();

  static const String plans = 'subscription_plans';
  static const String prices = 'plan_prices';
  static const String accounts = 'billing_accounts';
  static const String subscriptions = 'subscriptions';
  static const String payments = 'billing_payment_attempts';
  static const String transactions = 'billing_transactions';
  static const String invoices = 'billing_invoices';
  static const String invoicePayments = 'billing_invoice_payments';
  static const String credits = 'billing_credits';
  static const String creditLedger = 'billing_credit_ledger';
  static const String usageEvents = 'usage_events';
  static const String usagePeriods = 'usage_periods';
  static const String entitlements = 'subscription_entitlements';
  static const String notifications = 'billing_notifications';
  static const String events = 'subscription_events';
  static const String refunds = 'billing_refunds';
  static const String paymentMethods = 'billing_payment_methods';
  static const String webhookEvents = 'billing_webhook_events';

  final Map<String, List<Map<String, dynamic>>> _cache = {};

  /// =============================================================
  /// INTERNAL HELPERS
  /// =============================================================

  void clearLocalCache() => _cache.clear();

  void clearCacheFor(String collection) {
    _cache.remove(collection);
  }

  Map<String, dynamic> _copy(Map<String, dynamic> data) {
    return Map<String, dynamic>.from(data);
  }

  List<Map<String, dynamic>> _copyList(
    List<Map<String, dynamic>> data,
  ) {
    return data.map(_copy).toList(growable: false);
  }

  void _validateId(String id, String field) {
    if (id.trim().isEmpty) {
      throw ArgumentError('$field ne peut pas être vide.');
    }
  }

  void _validateAmount(int amount) {
    if (amount < 0) {
      throw ArgumentError('Le montant ne peut pas être négatif.');
    }
  }

  Future<List<Map<String, dynamic>>> _read({
    required String collection,
    Map<String, dynamic> filters = const {},
    int? limit,
    int? offset,
    String? orderBy,
    bool descending = false,
    bool useCache = false,
  }) async {
    if (limit != null && limit <= 0) {
      throw ArgumentError('limit doit être supérieur à zéro.');
    }

    if (offset != null && offset < 0) {
      throw ArgumentError('offset ne peut pas être négatif.');
    }

    if (useCache &&
        filters.isEmpty &&
        limit == null &&
        offset == null &&
        orderBy == null &&
        _cache.containsKey(collection)) {
      return _copyList(_cache[collection]!);
    }

    final result = await _source.readMany(
      collection: collection,
      filters: filters,
      limit: limit,
      offset: offset,
      orderBy: orderBy,
      descending: descending,
    );

    final copied = _copyList(result);

    if (useCache && filters.isEmpty && limit == null && offset == null) {
      _cache[collection] = copied;
    }

    return copied;
  }

  Future<Map<String, dynamic>?> _readOne({
    required String collection,
    required String id,
  }) async {
    _validateId(id, 'id');

    final result = await _source.readOne(
      collection: collection,
      id: id,
    );

    return result == null ? null : _copy(result);
  }

  Future<Map<String, dynamic>> _create({
    required String collection,
    required Map<String, dynamic> data,
  }) async {
    final result = await _source.create(
      collection: collection,
      data: _copy(data),
    );

    clearCacheFor(collection);
    return _copy(result);
  }

  Future<Map<String, dynamic>> _update({
    required String collection,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    _validateId(id, 'id');

    final result = await _source.update(
      collection: collection,
      id: id,
      data: _copy(data),
    );

    clearCacheFor(collection);
    return _copy(result);
  }

  Future<void> _delete({
    required String collection,
    required String id,
  }) async {
    _validateId(id, 'id');

    await _source.delete(
      collection: collection,
      id: id,
    );

    clearCacheFor(collection);
  }

  Future<Map<String, dynamic>> _command(
    String operation, {
    Map<String, dynamic> parameters = const {},
  }) async {
    final result = await _source.execute(
      operation: operation,
      parameters: _copy(parameters),
    );

    clearLocalCache();
    return _copy(result);
  }

  Future<BillingPageResult<Map<String, dynamic>>> _page({
    required String collection,
    Map<String, dynamic> filters = const {},
    int limit = 20,
    int offset = 0,
    String? orderBy,
    bool descending = true,
  }) async {
    if (limit <= 0 || limit > 100) {
      throw ArgumentError('limit doit être compris entre 1 et 100.');
    }

    if (offset < 0) {
      throw ArgumentError('offset ne peut pas être négatif.');
    }

    final result = await _read(
      collection: collection,
      filters: filters,
      limit: limit + 1,
      offset: offset,
      orderBy: orderBy,
      descending: descending,
    );

    final hasMore = result.length > limit;

    return BillingPageResult(
      items: result.take(limit).toList(),
      limit: limit,
      offset: offset,
      hasMore: hasMore,
    );
  }

  /// =============================================================
  /// 1. PLANS & PRICING
  /// =============================================================

  Future<List<Map<String, dynamic>>> getPlans({
    bool activeOnly = true,
  }) {
    return _read(
      collection: plans,
      filters: activeOnly ? {'status': 'active'} : const {},
      orderBy: 'display_order',
    );
  }

  Future<Map<String, dynamic>?> getPlanById(String planId) {
    return _readOne(collection: plans, id: planId);
  }

  Future<Map<String, dynamic>?> getPlanByCode(String code) async {
    final result = await _read(
      collection: plans,
      filters: {'code': code.toLowerCase()},
    );

    return result.isEmpty ? null : result.first;
  }

  Future<List<Map<String, dynamic>>> getPlanPrices(
    String planId, {
    String? currency,
    String? period,
  }) {
    _validateId(planId, 'planId');

    return _read(
      collection: prices,
      filters: {
        'plan_id': planId,
        if (currency != null) 'currency': currency,
        if (period != null) 'period': period,
      },
    );
  }

  Future<Map<String, dynamic>?> getPlanPrice({
    required String planId,
    required String currency,
    required String period,
  }) async {
    final results = await getPlanPrices(
      planId,
      currency: currency,
      period: period,
    );

    return results.isEmpty ? null : results.first;
  }

  Future<List<Map<String, dynamic>>> getAllPlanFeatures(
    String planId,
  ) {
    return _read(
      collection: 'subscription_features',
      filters: {'plan_id': planId},
    );
  }

  Future<List<Map<String, dynamic>>> getPlanLimits(
    String planId,
  ) {
    return _read(
      collection: 'plan_feature_limits',
      filters: {'plan_id': planId},
    );
  }

  /// =============================================================
  /// 2. BILLING ACCOUNTS
  /// =============================================================

  Future<Map<String, dynamic>?> getBillingAccount(
    String accountId,
  ) {
    return _readOne(collection: accounts, id: accountId);
  }

  Future<Map<String, dynamic>?> getBillingAccountByCompany(
    String companyId,
  ) async {
    _validateId(companyId, 'companyId');

    final result = await _read(
      collection: accounts,
      filters: {'company_id': companyId},
    );

    return result.isEmpty ? null : result.first;
  }

  Future<Map<String, dynamic>> createBillingAccount(
    Map<String, dynamic> data,
  ) {
    return _create(collection: accounts, data: data);
  }

  Future<Map<String, dynamic>> updateBillingAccount(
    String accountId,
    Map<String, dynamic> data,
  ) {
    return _update(
      collection: accounts,
      id: accountId,
      data: data,
    );
  }

  /// =============================================================
  /// 3. SUBSCRIPTIONS
  /// =============================================================

  Future<SubscriptionModel?> getCurrentSubscription() async {
    final result = await _read(
      collection: subscriptions,
      filters: {
        'is_current': true,
      },
      limit: 1,
      orderBy: 'created_at',
      descending: true,
    );

    if (result.isEmpty) return null;

    return SubscriptionModel.fromJson(result.first);
  }

  Future<SubscriptionModel?> getSubscriptionById(
    String subscriptionId,
  ) async {
    final result = await _readOne(
      collection: subscriptions,
      id: subscriptionId,
    );

    return result == null
        ? null
        : SubscriptionModel.fromJson(result);
  }

  Future<List<SubscriptionModel>> getSubscriptionHistory() async {
    final result = await _read(
      collection: subscriptions,
      orderBy: 'created_at',
      descending: true,
    );

    return result
        .map(SubscriptionModel.fromJson)
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> getSubscriptions({
    String? accountId,
    String? status,
    int limit = 50,
  }) {
    return _read(
      collection: subscriptions,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
        if (status != null) 'status': status,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<bool> hasActiveSubscription() async {
    final subscription = await getCurrentSubscription();
    return subscription != null;
  }

  Future<Map<String, dynamic>> createSubscription(
    Map<String, dynamic> data,
  ) {
    return _command(
      'create_subscription',
      parameters: data,
    );
  }

  Future<Map<String, dynamic>> changeSubscriptionPlan({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) {
    return _command(
      'change_subscription_plan',
      parameters: {
        'subscription_id': subscriptionId,
        'new_plan_id': newPlanId,
        'new_price_id': newPriceId,
        'proration': true,
        'effective_mode': 'immediate',
      },
    );
  }

  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
    required String reason,
    bool immediately = false,
  }) {
    return _command(
      'cancel_subscription',
      parameters: {
        'subscription_id': subscriptionId,
        'reason': reason,
        'immediately': immediately,
      },
    );
  }

  Future<Map<String, dynamic>> renewSubscription(
    String subscriptionId,
  ) {
    return _command(
      'renew_subscription',
      parameters: {'subscription_id': subscriptionId},
    );
  }

  Future<Map<String, dynamic>> previewPlanChange({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) {
    return _command(
      'preview_plan_change',
      parameters: {
        'subscription_id': subscriptionId,
        'new_plan_id': newPlanId,
        'new_price_id': newPriceId,
      },
    );
  }

  /// =============================================================
  /// 4. PAYMENTS
  /// =============================================================

  Future<List<Map<String, dynamic>>> getPaymentAttempts({
    String? accountId,
    String? status,
    int limit = 50,
  }) {
    return _read(
      collection: payments,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
        if (status != null) 'status': status,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<Map<String, dynamic>?> getPaymentAttempt(
    String paymentId,
  ) {
    return _readOne(collection: payments, id: paymentId);
  }

  Future<List<Map<String, dynamic>>> getTransactions({
    String? accountId,
    String? status,
    int limit = 50,
  }) {
    return _read(
      collection: transactions,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
        if (status != null) 'status': status,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String subscriptionId,
    required String priceId,
    required String paymentChannel,
    required String currency,
    required int amount,
  }) {
    _validateAmount(amount);

    return _command(
      'initiate_subscription_payment',
      parameters: {
        'subscription_id': subscriptionId,
        'price_id': priceId,
        'payment_channel': paymentChannel,
        'currency': currency,
        'amount': amount,
      },
    );
  }

  Future<Map<String, dynamic>> verifyPayment(
    String paymentId,
  ) {
    return _command(
      'verify_payment',
      parameters: {'payment_id': paymentId},
    );
  }

  Future<Map<String, dynamic>> requestRefund({
    required String transactionId,
    required int amount,
    required String reason,
  }) {
    _validateAmount(amount);

    return _command(
      'request_refund',
      parameters: {
        'transaction_id': transactionId,
        'amount': amount,
        'reason': reason,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getRefunds({
    String? transactionId,
  }) {
    return _read(
      collection: refunds,
      filters: {
        if (transactionId != null) 'transaction_id': transactionId,
      },
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<List<Map<String, dynamic>>> getPaymentMethods(
    String accountId,
  ) {
    return _read(
      collection: paymentMethods,
      filters: {'billing_account_id': accountId},
    );
  }

  /// =============================================================
  /// 5. INVOICES
  /// =============================================================

  Future<List<Map<String, dynamic>>> getInvoices({
    String? accountId,
    String? status,
    int limit = 50,
  }) {
    return _read(
      collection: invoices,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
        if (status != null) 'status': status,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<Map<String, dynamic>?> getInvoiceById(
    String invoiceId,
  ) {
    return _readOne(collection: invoices, id: invoiceId);
  }

  Future<List<Map<String, dynamic>>> getInvoicePayments(
    String invoiceId,
  ) {
    return _read(
      collection: invoicePayments,
      filters: {'invoice_id': invoiceId},
    );
  }

  Future<Map<String, dynamic>> createInvoice(
    Map<String, dynamic> data,
  ) {
    return _command(
      'create_invoice',
      parameters: data,
    );
  }

  Future<Map<String, dynamic>> issueInvoice(
    String invoiceId,
  ) {
    return _command(
      'issue_invoice',
      parameters: {'invoice_id': invoiceId},
    );
  }

  Future<Map<String, dynamic>> voidInvoice({
    required String invoiceId,
    required String reason,
  }) {
    return _command(
      'void_invoice',
      parameters: {
        'invoice_id': invoiceId,
        'reason': reason,
      },
    );
  }

  Future<Map<String, dynamic>> previewInvoice(
    Map<String, dynamic> data,
  ) {
    return _command(
      'preview_invoice',
      parameters: data,
    );
  }

  /// =============================================================
  /// 6. CREDITS & ACCOUNT BALANCE
  /// =============================================================

  Future<List<Map<String, dynamic>>> getCredits({
    required String accountId,
    String? status,
  }) {
    return _read(
      collection: credits,
      filters: {
        'billing_account_id': accountId,
        if (status != null) 'status': status,
      },
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<List<Map<String, dynamic>>> getCreditLedger(
    String creditId,
  ) {
    return _read(
      collection: creditLedger,
      filters: {'credit_id': creditId},
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<Map<String, dynamic>> applyCredit({
    required String creditId,
    required String invoiceId,
    required int amount,
  }) {
    _validateAmount(amount);

    return _command(
      'apply_billing_credit',
      parameters: {
        'credit_id': creditId,
        'invoice_id': invoiceId,
        'amount': amount,
      },
    );
  }

  Future<Map<String, dynamic>> previewCreditApplication({
    required String creditId,
    required int amount,
  }) {
    _validateAmount(amount);

    return _command(
      'preview_credit_application',
      parameters: {
        'credit_id': creditId,
        'amount': amount,
      },
    );
  }

  /// =============================================================
  /// 7. USAGE & ENTITLEMENTS
  /// =============================================================

  Future<List<Map<String, dynamic>>> getUsageEvents({
    required String accountId,
    String? featureCode,
    DateTime? from,
    DateTime? to,
    int limit = 100,
  }) {
    return _read(
      collection: usageEvents,
      filters: {
        'billing_account_id': accountId,
        if (featureCode != null) 'feature_code': featureCode,
        if (from != null) 'from': from.toIso8601String(),
        if (to != null) 'to': to.toIso8601String(),
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<List<Map<String, dynamic>>> getUsagePeriods(
    String accountId,
  ) {
    return _read(
      collection: usagePeriods,
      filters: {'billing_account_id': accountId},
      orderBy: 'period_start',
      descending: true,
    );
  }

  Future<List<Map<String, dynamic>>> getEntitlements(
    String subscriptionId,
  ) {
    return _read(
      collection: entitlements,
      filters: {'subscription_id': subscriptionId},
    );
  }

  Future<Map<String, dynamic>> checkEntitlement({
    required String accountId,
    required String featureCode,
  }) {
    return _command(
      'check_entitlement',
      parameters: {
        'billing_account_id': accountId,
        'feature_code': featureCode,
      },
    );
  }

  Future<Map<String, dynamic>> recordUsage({
    required String accountId,
    required String featureCode,
    required int quantity,
    Map<String, dynamic> metadata = const {},
  }) {
    if (quantity <= 0) {
      throw ArgumentError('quantity doit être supérieur à zéro.');
    }

    return _command(
      'record_usage',
      parameters: {
        'billing_account_id': accountId,
        'feature_code': featureCode,
        'quantity': quantity,
        'metadata': metadata,
      },
    );
  }

  /// =============================================================
  /// 8. NOTIFICATIONS
  /// =============================================================

  Future<List<Map<String, dynamic>>> getNotifications({
    required String accountId,
    bool? unreadOnly,
    int limit = 50,
  }) {
    return _read(
      collection: notifications,
      filters: {
        'billing_account_id': accountId,
        if (unreadOnly == true) 'is_read': false,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<Map<String, dynamic>> markNotificationAsRead(
    String notificationId,
  ) {
    return _command(
      'mark_billing_notification_read',
      parameters: {'notification_id': notificationId},
    );
  }

  Future<Map<String, dynamic>> markAllNotificationsAsRead(
    String accountId,
  ) {
    return _command(
      'mark_all_billing_notifications_read',
      parameters: {'billing_account_id': accountId},
    );
  }

  /// =============================================================
  /// 9. SUBSCRIPTION EVENTS & AUDIT
  /// =============================================================

  Future<List<Map<String, dynamic>>> getSubscriptionEvents(
    String subscriptionId,
  ) {
    return _read(
      collection: events,
      filters: {'subscription_id': subscriptionId},
      orderBy: 'created_at',
      descending: true,
    );
  }

  Future<List<Map<String, dynamic>>> getWebhookEvents({
    String? status,
    int limit = 50,
  }) {
    return _read(
      collection: webhookEvents,
      filters: {
        if (status != null) 'status': status,
      },
      limit: limit,
      orderBy: 'created_at',
      descending: true,
    );
  }

  /// =============================================================
  /// 10. PAGINATION
  /// =============================================================

  Future<BillingPageResult<Map<String, dynamic>>> getInvoicePage({
    String? accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _page(
      collection: invoices,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
      },
      limit: limit,
      offset: offset,
    );
  }

  Future<BillingPageResult<Map<String, dynamic>>> getTransactionPage({
    String? accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _page(
      collection: transactions,
      filters: {
        if (accountId != null) 'billing_account_id': accountId,
      },
      limit: limit,
      offset: offset,
    );
  }

  Future<BillingPageResult<Map<String, dynamic>>> getNotificationPage({
    required String accountId,
    int limit = 20,
    int offset = 0,
  }) {
    return _page(
      collection: notifications,
      filters: {'billing_account_id': accountId},
      limit: limit,
      offset: offset,
    );
  }

  /// =============================================================
  /// 11. PERMISSIONS
  /// =============================================================

  Future<List<Map<String, dynamic>>> getBillingPermissions({
    required String companyId,
    required String userId,
  }) {
    return _read(
      collection: 'thix_enterprise_memberships',
      filters: {
        'company_id': companyId,
        'user_id': userId,
      },
    );
  }

  Future<Map<String, dynamic>> checkBillingPermission({
    required String companyId,
    required String userId,
    required String permission,
  }) {
    return _command(
      'check_billing_permission',
      parameters: {
        'company_id': companyId,
        'user_id': userId,
        'permission': permission,
      },
    );
  }

  /// =============================================================
  /// 12. BUSINESS OPERATIONS
  /// =============================================================

  Future<Map<String, dynamic>> getBillingDashboard(
    String accountId,
  ) {
    return _command(
      'get_billing_dashboard',
      parameters: {'billing_account_id': accountId},
    );
  }

  Future<Map<String, dynamic>> getRenewalPreview(
    String subscriptionId,
  ) {
    return _command(
      'preview_subscription_renewal',
      parameters: {'subscription_id': subscriptionId},
    );
  }

  Future<Map<String, dynamic>> getBillingSummary(
    String accountId,
  ) {
    return _command(
      'get_billing_summary',
      parameters: {'billing_account_id': accountId},
    );
  }

  /// =============================================================
  /// 13. GENERIC READ ACCESS
  /// =============================================================

  Future<List<Map<String, dynamic>>> getCollection({
    required String collection,
    Map<String, dynamic> filters = const {},
    int? limit,
    int? offset,
    String? orderBy,
    bool descending = false,
  }) {
    return _read(
      collection: collection,
      filters: filters,
      limit: limit,
      offset: offset,
      orderBy: orderBy,
      descending: descending,
    );
  }
}
