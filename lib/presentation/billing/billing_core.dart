
/// SONA S.I — Subscription & Billing Core
///
/// Point central du système de facturation SaaS.
///
/// Responsabilités :
/// - Identifiants des plans.
/// - Périodes de facturation.
/// - États des abonnements.
/// - États des paiements.
/// - Règles de renouvellement.
/// - Gestion des devises.
/// - Permissions de facturation.
/// - Configuration générale.
///
/// IMPORTANT :
/// Ces constantes définissent le contrat côté client.
/// Les règles financières et les autorisations définitives
/// devront être validées côté serveur.

library sona_billing_core;

// ============================================================
// 1. BILLING CONFIGURATION
// ============================================================

abstract final class BillingConfig {
  static const String moduleName = 'SONA S.I Billing Core';

  static const String moduleVersion = '1.0.0';

  static const String defaultPlan = BillingPlan.free;

  static const String defaultCurrency = 'USD';

  static const String defaultInterval = BillingInterval.monthly;

  static const int gracePeriodDays = 7;

  static const bool manualRenewal = true;

  static const bool automaticRenewal = false;

  static const bool allowImmediatePlanChange = true;

  static const bool enableProration = true;

  static const bool enableAnnualDiscount = true;

  static const bool enableMultiCurrency = true;

  static const bool enableMobileMoney = true;

  static const bool enableCardPayments = true;

  static const bool useSimulatedPayments = true;

  static const int renewalReminderDaysFirst = 7;

  static const int renewalReminderDaysSecond = 3;

  static const int renewalReminderDaysLast = 1;

  static const int maximumPaymentAttempts = 3;

  static const int paymentTimeoutSeconds = 120;

  static const int maximumInvoiceItems = 500;

  static const int defaultPageSize = 20;
}

// ============================================================
// 2. SUBSCRIPTION PLANS
// ============================================================

abstract final class BillingPlan {
  static const String free = 'FREE';

  static const String starter = 'STARTER';

  static const String pro = 'PRO';

  static const String enterprise = 'ENTERPRISE';

  static const List<String> all = [
    free,
    starter,
    pro,
    enterprise,
  ];

  static const Map<String, double> referenceMonthlyPrices = {
    free: 0,
    starter: 5,
    pro: 11,
  };

  static bool isValid(String plan) => all.contains(plan.toUpperCase());

  static int rank(String plan) {
    switch (plan.toUpperCase()) {
      case free:
        return 0;
      case starter:
        return 1;
      case pro:
        return 2;
      case enterprise:
        return 3;
      default:
        return -1;
    }
  }
}

// ============================================================
// 3. BILLING INTERVALS
// ============================================================

abstract final class BillingInterval {
  static const String monthly = 'monthly';

  static const String yearly = 'yearly';

  static const List<String> all = [
    monthly,
    yearly,
  ];

  static bool isValid(String interval) => all.contains(interval);
}

// ============================================================
// 4. SUBSCRIPTION STATUS
// ============================================================

abstract final class SubscriptionStatus {
  static const String trialing = 'trialing';

  static const String active = 'active';

  static const String pending = 'pending';

  static const String pastDue = 'past_due';

  static const String gracePeriod = 'grace_period';

  static const String suspended = 'suspended';

  static const String cancelled = 'cancelled';

  static const String expired = 'expired';

  static const String incomplete = 'incomplete';

  static const String unpaid = 'unpaid';

  static const List<String> all = [
    trialing,
    active,
    pending,
    pastDue,
    gracePeriod,
    suspended,
    cancelled,
    expired,
    incomplete,
    unpaid,
  ];

  static bool isValid(String status) => all.contains(status);

  static bool hasPaidAccess(String status) {
    return status == active ||
        status == trialing ||
        status == pastDue ||
        status == gracePeriod;
  }

  static bool isTerminal(String status) {
    return status == cancelled ||
        status == expired ||
        status == suspended;
  }
}

// ============================================================
// 5. PAYMENT STATUS
// ============================================================

abstract final class BillingPaymentStatus {
  static const String pending = 'pending';

  static const String processing = 'processing';

  static const String succeeded = 'succeeded';

  static const String failed = 'failed';

  static const String cancelled = 'cancelled';

  static const String refunded = 'refunded';

  static const String partiallyRefunded = 'partially_refunded';

  static const String requiresAction = 'requires_action';

  static const List<String> all = [
    pending,
    processing,
    succeeded,
    failed,
    cancelled,
    refunded,
    partiallyRefunded,
    requiresAction,
  ];

  static bool isValid(String status) => all.contains(status);

  static bool isSuccessful(String status) {
    return status == succeeded;
  }
}

// ============================================================
// 6. PAYMENT METHODS
// ============================================================

abstract final class BillingPaymentMethod {
  static const String mobileMoney = 'mobile_money';

  static const String card = 'card';

  static const List<String> all = [
    mobileMoney,
    card,
  ];
}

// ============================================================
// 7. PAYMENT PROVIDERS
// ============================================================

abstract final class BillingPaymentProvider {
  static const String serdipay = 'serdipay';

  static const String mobileMoney = 'mobile_money';

  static const String cardGateway = 'card_gateway';
}

// ============================================================
// 8. CURRENCIES
// ============================================================

abstract final class BillingCurrency {
  static const String usd = 'USD';

  static const String eur = 'EUR';

  static const String cdf = 'CDF';

  static const String tzs = 'TZS';

  static const String kes = 'KES';

  static const String ugx = 'UGX';

  static const String rwf = 'RWF';

  static const String zmw = 'ZMW';

  static const List<String> supported = [
    usd,
    eur,
    cdf,
    tzs,
    kes,
    ugx,
    rwf,
    zmw,
  ];

  static bool isSupported(String currency) {
    return supported.contains(currency.toUpperCase());
  }
}

// ============================================================
// 9. BILLING PERMISSIONS
// ============================================================

abstract final class BillingPermission {
  static const String view = 'billing.view';

  static const String manage = 'billing.manage';

  static const String changePlan = 'billing.change_plan';

  static const String renew = 'billing.renew';

  static const String viewInvoices = 'billing.view_invoices';

  static const String viewTransactions = 'billing.view_transactions';

  static const String managePaymentMethods =
      'billing.manage_payment_methods';

  static const String cancelSubscription =
      'billing.cancel_subscription';

  static const List<String> all = [
    view,
    manage,
    changePlan,
    renew,
    viewInvoices,
    viewTransactions,
    managePaymentMethods,
    cancelSubscription,
  ];
}

// ============================================================
// 10. BILLING ACCOUNT TYPES
// ============================================================

abstract final class BillingAccountType {
  static const String company = 'company';

  static const String enterprise = 'enterprise';

  static const List<String> all = [
    company,
    enterprise,
  ];
}

// ============================================================
// 11. BILLING EVENTS
// ============================================================

abstract final class BillingEventType {
  static const String subscriptionCreated = 'subscription_created';

  static const String subscriptionActivated = 'subscription_activated';

  static const String subscriptionRenewed = 'subscription_renewed';

  static const String subscriptionCancelled = 'subscription_cancelled';

  static const String subscriptionExpired = 'subscription_expired';

  static const String planChanged = 'plan_changed';

  static const String paymentInitiated = 'payment_initiated';

  static const String paymentSucceeded = 'payment_succeeded';

  static const String paymentFailed = 'payment_failed';

  static const String gracePeriodStarted = 'grace_period_started';

  static const String subscriptionSuspended = 'subscription_suspended';

  static const String quotaExceeded = 'quota_exceeded';
}

// ============================================================
// 12. BILLING FEATURE KEYS
// ============================================================

abstract final class BillingFeature {
  static const String activeProjects = 'active_projects';

  static const String teamMembers = 'team_members';

  static const String establishments = 'establishments';

  static const String invoices = 'invoices';

  static const String customers = 'customers';

  static const String products = 'products';

  static const String storage = 'storage';

  static const String aiCredits = 'ai_credits';

  static const String crm = 'crm';

  static const String financialReports = 'financial_reports';

  static const String inventory = 'inventory';

  static const String marketing = 'marketing';

  static const String automations = 'automations';

  static const String analytics = 'analytics';
}

// ============================================================
// 13. BILLING EXCEPTIONS
// ============================================================

class BillingException implements Exception {
  final String code;

  final String message;

  final Object? originalError;

  const BillingException({
    required this.code,
    required this.message,
    this.originalError,
  });

  @override
  String toString() {
    return 'BillingException($code): $message';
  }
}

// ============================================================
// 14. COMMON BILLING VALIDATORS
// ============================================================

abstract final class BillingValidators {
  static bool isValidPlan(String value) {
    return BillingPlan.isValid(value);
  }

  static bool isValidInterval(String value) {
    return BillingInterval.isValid(value);
  }

  static bool isValidCurrency(String value) {
    return BillingCurrency.isSupported(value);
  }

  static bool isValidSubscriptionStatus(String value) {
    return SubscriptionStatus.isValid(value);
  }

  static bool isValidPaymentStatus(String value) {
    return BillingPaymentStatus.isValid(value);
  }

  static bool isValidPaymentMethod(String value) {
    return BillingPaymentMethod.all.contains(value);
  }

  static bool isValidAmount(int amount) {
    return amount >= 0;
  }

  static bool isValidGracePeriod(int days) {
    return days >= 0 && days <= 30;
  }
}
