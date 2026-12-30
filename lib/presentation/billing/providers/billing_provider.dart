import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../billing_core.dart';
import '../models/billing_models.dart';
import '../models/billing_payment_model.dart';
import '../models/subscription_model.dart';
import '../repositories/billing_repository.dart';
import '../repositories/supabase_billing_data_source.dart';

final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return BillingRepository(dataSource: SupabaseBillingDataSource());
});

final billingDataSourceProvider = Provider<SupabaseBillingDataSource>((ref) {
  return SupabaseBillingDataSource();
});

// ============================================================
// STATE
// ============================================================
class BillingState {
  final bool isLoading;
  final String? errorMessage;
  final DateTime? lastUpdated;

  final BillingAccountModel? account;
  final List<SubscriptionPlanModel> plans;
  final List<PlanPriceModel> prices;
  final List<PlanFeatureLimitModel> limits;
  final Map<String, String> featureLabels;

  final SubscriptionModel? subscription;
  final List<SubscriptionModel> subscriptionHistory;

  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> paymentAttempts;
  final List<Map<String, dynamic>> refunds;
  final List<BillingPaymentMethodModel> paymentMethods;

  final List<Map<String, dynamic>> credits;
  final List<Map<String, dynamic>> usage;
  final List<BillingEntitlementModel> entitlements;
  final List<Map<String, dynamic>> notifications;
  final List<Map<String, dynamic>> events;
  final Map<String, dynamic> dashboard;

  const BillingState({
    this.isLoading = false,
    this.errorMessage,
    this.lastUpdated,
    this.account,
    this.plans = const [],
    this.prices = const [],
    this.limits = const [],
    this.featureLabels = const {},
    this.subscription,
    this.subscriptionHistory = const [],
    this.invoices = const [],
    this.transactions = const [],
    this.paymentAttempts = const [],
    this.refunds = const [],
    this.paymentMethods = const [],
    this.credits = const [],
    this.usage = const [],
    this.entitlements = const [],
    this.notifications = const [],
    this.events = const [],
    this.dashboard = const {},
  });

  BillingState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastUpdated,
    BillingAccountModel? account,
    bool clearAccount = false,
    List<SubscriptionPlanModel>? plans,
    List<PlanPriceModel>? prices,
    List<PlanFeatureLimitModel>? limits,
    Map<String, String>? featureLabels,
    SubscriptionModel? subscription,
    bool clearSubscription = false,
    List<SubscriptionModel>? subscriptionHistory,
    List<Map<String, dynamic>>? invoices,
    List<Map<String, dynamic>>? transactions,
    List<Map<String, dynamic>>? paymentAttempts,
    List<Map<String, dynamic>>? refunds,
    List<BillingPaymentMethodModel>? paymentMethods,
    List<Map<String, dynamic>>? credits,
    List<Map<String, dynamic>>? usage,
    List<BillingEntitlementModel>? entitlements,
    List<Map<String, dynamic>>? notifications,
    List<Map<String, dynamic>>? events,
    Map<String, dynamic>? dashboard,
  }) {
    return BillingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      account: clearAccount ? null : account ?? this.account,
      plans: plans ?? this.plans,
      prices: prices ?? this.prices,
      limits: limits ?? this.limits,
      featureLabels: featureLabels ?? this.featureLabels,
      subscription: clearSubscription ? null : subscription ?? this.subscription,
      subscriptionHistory: subscriptionHistory ?? this.subscriptionHistory,
      invoices: invoices ?? this.invoices,
      transactions: transactions ?? this.transactions,
      paymentAttempts: paymentAttempts ?? this.paymentAttempts,
      refunds: refunds ?? this.refunds,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      credits: credits ?? this.credits,
      usage: usage ?? this.usage,
      entitlements: entitlements ?? this.entitlements,
      notifications: notifications ?? this.notifications,
      events: events ?? this.events,
      dashboard: dashboard ?? this.dashboard,
    );
  }

  String get currency =>
      account?.currency ?? subscription?.currency ?? BillingConfig.defaultCurrency;

  bool get hasSubscription => subscription != null;
  bool get hasPaidAccess =>
      subscription != null && SubscriptionStatus.hasPaidAccess(subscription!.status);

  int get unreadNotificationsCount =>
      notifications.where((n) => n['is_read'] != true).length;

  int get pendingPaymentsCount => paymentAttempts
      .where((a) => BillingPaymentStatus.isPending(a['status']?.toString() ?? ''))
      .length;

  int get unpaidInvoicesCount => invoices
      .where((i) => BillingInvoiceStatus.getIsPayable(i['status']?.toString() ?? ''))
      .length;

  PlanPriceModel? priceFor(String planId, String interval) {
    for (final p in prices) {
      if (p.planId == planId &&
          p.interval == interval &&
          p.currency == currency &&
          p.isEffectiveAt(DateTime.now().toUtc())) return p;
    }
    return null;
  }

  List<PlanFeatureLimitModel> limitsFor(String planId) =>
      limits.where((l) => l.planId == planId).toList(growable: false);
}

// ============================================================
// NOTIFIER
// ============================================================
class BillingNotifier extends AsyncNotifier<BillingState> {
  late BillingRepository _repository;
  late SupabaseBillingDataSource _ds;

  BillingState get currentState => state.valueOrNull ?? const BillingState();

  @override
  Future<BillingState> build() async {
    _repository = ref.watch(billingRepositoryProvider);
    _ds = ref.watch(billingDataSourceProvider);
    return const BillingState();
  }

  Future<T> _execute<T>(Future<T> Function() operation) async {
    state = AsyncData(currentState.copyWith(isLoading: true, clearError: true));
    try {
      final result = await operation();
      state = AsyncData(currentState.copyWith(
        isLoading: false,
        lastUpdated: DateTime.now(),
        clearError: true,
      ));
      return result;
    } catch (error, stackTrace) {
      state = AsyncData(currentState.copyWith(
        isLoading: false,
        errorMessage: _humanError(error),
      ));
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  String _humanError(Object e) {
    if (e is BillingRepositoryException) return e.message;
    if (e is BillingException) return e.message;
    if (e is PostgrestException) {
      if (e.code == '42501') return 'Accès refusé par la politique de sécurité.';
      return 'Erreur serveur : ${e.message}';
    }
    return 'Une erreur est survenue. Vérifiez votre connexion puis réessayez.';
  }

  void _update(BillingState Function(BillingState) transform) {
    state = AsyncData(transform(currentState));
  }

  void clearError() => _update((s) => s.copyWith(clearError: true));

  void resetState() {
    _repository.clearLocalCache();
    state = const AsyncData(BillingState());
  }

  // ----------------------------------------------------------
  // CHARGEMENT GLOBAL
  // ----------------------------------------------------------
  Future<void> loadBilling() => refreshAll();

  Future<void> refreshAll() async {
    await _execute(() async {
      final results = await Future.wait<dynamic>([
        _repository.getPlans().catchError((_) => <Map<String, dynamic>>[]),
        _repository
            .getCollection(collection: 'billing_accounts', limit: 1)
            .catchError((_) => <Map<String, dynamic>>[]),
        _repository.getCurrentSubscription().catchError((_) => null),
      ]);

      final planRows = results[0] as List<Map<String, dynamic>>;
      final accountRows = results[1] as List<Map<String, dynamic>>;
      final sub = results[2] as SubscriptionModel?;

      final account = accountRows.isEmpty
          ? null
          : BillingAccountModel.fromJson(accountRows.first);
      final currency =
          account?.currency ?? sub?.currency ?? BillingConfig.defaultCurrency;

      final priceRows = await _repository
          .getCollection(
            collection: 'plan_prices',
            filters: {'currency': currency, 'is_active': true},
          )
          .catchError((_) => <Map<String, dynamic>>[]);
      final limitRows = await _repository
          .getCollection(collection: 'plan_feature_limits')
          .catchError((_) => <Map<String, dynamic>>[]);
      final featureRows = await _repository
          .getCollection(collection: 'subscription_features')
          .catchError((_) => <Map<String, dynamic>>[]);

      final invoices = await _repository
          .getInvoices(accountId: account?.id, limit: 50)
          .catchError((_) => <Map<String, dynamic>>[]);
      final transactions = await _repository
          .getTransactions(accountId: account?.id, limit: 50)
          .catchError((_) => <Map<String, dynamic>>[]);
      final attempts = await _repository
          .getPaymentAttempts(accountId: account?.id, limit: 50)
          .catchError((_) => <Map<String, dynamic>>[]);
      final methodRows = await _repository
          .getCollection(collection: 'billing_payment_methods')
          .catchError((_) => <Map<String, dynamic>>[]);
      final creditRows = account == null
          ? <Map<String, dynamic>>[]
          : await _repository
              .getCredits(accountId: account.id)
              .catchError((_) => <Map<String, dynamic>>[]);
      final usageRows = account == null
          ? <Map<String, dynamic>>[]
          : await _repository
              .getCollection(
                collection: 'usage_periods',
                filters: {'billing_account_id': account.id},
                orderBy: 'period_start',
                descending: true,
              )
              .catchError((_) => <Map<String, dynamic>>[]);
      final notifRows = account == null
          ? <Map<String, dynamic>>[]
          : await _repository
              .getNotifications(accountId: account.id)
              .catchError((_) => <Map<String, dynamic>>[]);
      final eventRows = sub == null
          ? <Map<String, dynamic>>[]
          : await _repository
              .getSubscriptionEvents(sub.id)
              .catchError((_) => <Map<String, dynamic>>[]);
      final entitlementRows = sub == null
          ? <Map<String, dynamic>>[]
          : await _repository
              .getEntitlements(sub.id)
              .catchError((_) => <Map<String, dynamic>>[]);
      final history = await _repository
          .getSubscriptionHistory()
          .catchError((_) => <SubscriptionModel>[]);

      Map<String, dynamic> dashboard = {};
      try {
        dashboard = await _ds.execute(
          operation: 'get_billing_dashboard',
          parameters: {'billing_account_id': account?.id},
        );
      } catch (_) {
        dashboard = {};
      }

      _update((s) => s.copyWith(
            plans: planRows.map(SubscriptionPlanModel.fromJson).toList(),
            account: account,
            clearAccount: account == null,
            subscription: sub,
            clearSubscription: sub == null,
            prices: priceRows.map(PlanPriceModel.fromJson).toList(),
            limits: limitRows.map(PlanFeatureLimitModel.fromJson).toList(),
            featureLabels: {
              for (final f in featureRows)
                f['feature_key'].toString():
                    (f['label'] ?? f['feature_key']).toString(),
            },
            invoices: invoices,
            transactions: transactions,
            paymentAttempts: attempts,
            paymentMethods:
                methodRows.map(BillingPaymentMethodModel.fromJson).toList(),
            credits: creditRows,
            usage: usageRows,
            notifications: notifRows,
            events: eventRows,
            entitlements:
                entitlementRows.map(BillingEntitlementModel.fromJson).toList(),
            subscriptionHistory: history,
            dashboard: dashboard,
          ));
    });
  }

  Future<void> refreshPayments() async {
    final account = currentState.account;
    final transactions =
        await _repository.getTransactions(accountId: account?.id, limit: 50);
    final attempts =
        await _repository.getPaymentAttempts(accountId: account?.id, limit: 50);
    final invoices = await _repository.getInvoices(accountId: account?.id, limit: 50);
    _update((s) => s.copyWith(
          transactions: transactions,
          paymentAttempts: attempts,
          invoices: invoices,
        ));
  }

  // ----------------------------------------------------------
  // ABONNEMENT
  // ----------------------------------------------------------
  Future<Map<String, dynamic>> subscribeFree() async {
    return _execute(() async {
      final r = await _ds.execute(
        operation: 'create_subscription',
        parameters: {'plan_code': 'free'},
      );
      await refreshAll();
      return r;
    });
  }

  Future<Map<String, dynamic>> renewSubscription(String subscriptionId) async {
    return _execute(() async {
      final r = await _ds.execute(
        operation: 'renew_subscription',
        parameters: {'subscription_id': subscriptionId},
      );
      await refreshAll();
      return r;
    });
  }

  Future<Map<String, dynamic>> previewPlanChange({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) {
    return _execute(() => _ds.execute(
          operation: 'preview_plan_change',
          parameters: {
            'subscription_id': subscriptionId,
            'new_plan_id': newPlanId,
            'new_price_id': newPriceId,
          },
        ));
  }

  Future<Map<String, dynamic>> changePlan({
    required String subscriptionId,
    required String newPlanId,
    required String newPriceId,
  }) async {
    return _execute(() async {
      final r = await _ds.execute(
        operation: 'change_subscription_plan',
        parameters: {
          'subscription_id': subscriptionId,
          'new_plan_id': newPlanId,
          'new_price_id': newPriceId,
          'proration': true,
          'effective_mode': 'immediate',
        },
      );
      await refreshAll();
      return r;
    });
  }

  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
    required String reason,
    bool immediately = false,
  }) async {
    return _execute(() async {
      final r = await _ds.execute(
        operation: 'cancel_subscription',
        parameters: {
          'subscription_id': subscriptionId,
          'reason': reason,
          'immediately': immediately,
        },
      );
      await refreshAll();
      return r;
    });
  }

  // ----------------------------------------------------------
  // FACTURES / CRÉDITS / NOTIFICATIONS / MOYENS
  // ----------------------------------------------------------
  Future<Map<String, dynamic>?> loadInvoice(String invoiceId) {
    return _execute(() => _repository.getInvoiceById(invoiceId));
  }

  Future<Map<String, dynamic>> voidInvoice({
    required String invoiceId,
    required String reason,
  }) {
    return _execute(() => _ds.execute(
          operation: 'void_invoice',
          parameters: {'invoice_id': invoiceId, 'reason': reason},
        ));
  }

  Future<Map<String, dynamic>> applyCredit({
    required String creditId,
    required String invoiceId,
    required int amountMinor,
  }) async {
    return _execute(() async {
      final r = await _ds.execute(
        operation: 'apply_billing_credit',
        parameters: {
          'credit_id': creditId,
          'invoice_id': invoiceId,
          'amount': amountMinor,
        },
      );
      await refreshAll();
      return r;
    });
  }

  Future<void> markNotificationRead(String id) async {
    await _ds.execute(
      operation: 'mark_billing_notification_read',
      parameters: {'notification_id': id},
    );
    _update((s) => s.copyWith(
          notifications: s.notifications
              .map((n) => n['id'] == id ? {...n, 'is_read': true} : n)
              .toList(),
        ));
  }

  Future<void> markAllNotificationsRead() async {
    final account = currentState.account;
    if (account == null) return;
    await _ds.execute(
      operation: 'mark_all_billing_notifications_read',
      parameters: {'billing_account_id': account.id},
    );
    _update((s) => s.copyWith(
          notifications:
              s.notifications.map((n) => {...n, 'is_read': true}).toList(),
        ));
  }

  Future<Map<String, dynamic>> addPaymentMethod({
    required String type,
    required String displayName,
    String? phoneNumber,
    String? countryCode,
  }) async {
    final account = currentState.account;
    if (account == null) {
      throw const BillingException(
        code: 'NO_ACCOUNT',
        message: 'Compte de facturation introuvable.',
      );
    }
    final row = await _ds.create(collection: 'billing_payment_methods', data: {
      'billing_account_id': account.id,
      'type': type,
      'provider': 'cinetpay',
      'display_name': displayName,
      'phone_number': phoneNumber,
      'country_code': countryCode ?? account.countryCode,
      'is_default': currentState.paymentMethods.isEmpty,
    });
    _update((s) => s.copyWith(
          paymentMethods: [
            ...s.paymentMethods,
            BillingPaymentMethodModel.fromJson(row),
          ],
        ));
    return row;
  }

  Future<Map<String, dynamic>> checkEntitlement(String featureKey) async {
    final account = currentState.account;
    if (account == null) return {'allowed': false, 'reason': 'NO_ACCOUNT'};
    return _ds.execute(
      operation: 'check_entitlement',
      parameters: {
        'billing_account_id': account.id,
        'feature_code': featureKey,
      },
    );
  }
}

final billingProvider =
    AsyncNotifierProvider<BillingNotifier, BillingState>(BillingNotifier.new);

final billingNotifierProvider = billingProvider;

// ============================================================
// SELECTORS
// ============================================================
final billingPlansProvider = Provider<List<SubscriptionPlanModel>>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.plans ?? const []));
});

final billingSubscriptionProvider = Provider<SubscriptionModel?>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.subscription));
});

final billingAccountProvider = Provider<BillingAccountModel?>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.account));
});

final billingInvoicesProvider = Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.invoices ?? const []));
});

final billingTransactionsProvider = Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.transactions ?? const []));
});

final billingNotificationsProvider = Provider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(billingProvider.select((v) => v.valueOrNull?.notifications ?? const []));
});

final billingLoadingProvider = Provider<bool>((ref) {
  return ref.watch(billingProvider.select(
    (v) => v.isLoading || (v.valueOrNull?.isLoading ?? false),
  ));
});

final billingErrorProvider = Provider<String?>((ref) {
  return ref.watch(billingProvider.select(
    (v) => v.valueOrNull?.errorMessage ?? (v.hasError ? v.error.toString() : null),
  ));
});
