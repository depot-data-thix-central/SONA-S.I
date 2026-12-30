/// NYIKA IA — Subscription & Billing Core (contrat client).
/// Le backend reste l'unique autorité : prix, droits, confirmations.
library sona_billing_core;

// ============================================================
// 1. CONFIGURATION
// ============================================================
abstract final class BillingConfig {
  static const String moduleName = 'NYIKA IA Billing Core';
  static const String moduleVersion = '1.2.0';

  static const String defaultPlan = BillingPlan.free;
  static const String defaultCurrency = BillingCurrency.cdf;
  static const String defaultInterval = BillingInterval.monthly;

  static const int gracePeriodDays = 7;
  static const bool manualRenewal = true;
  static const bool automaticRenewal = false;
  static const bool allowImmediatePlanChange = true;
  static const bool enableProration = true;
  static const bool enableAnnualDiscount = true;
  static const bool enableMultiCurrency = false; // 1 compte marchand = 1 devise
  static const bool enableMobileMoney = true;
  static const bool enableCardPayments = true;
  static const bool useSimulatedPayments = false;
  static const String preferredPaymentProvider = BillingPaymentProvider.cinetpay;

  static const int renewalReminderDaysFirst = 7;
  static const int renewalReminderDaysSecond = 3;
  static const int renewalReminderDaysLast = 1;

  static const int maximumPaymentAttempts = 3;
  static const int paymentTimeoutSeconds = 120;
  static const int maximumInvoiceItems = 500;
  static const int defaultPageSize = 20;

  static const bool requirePaymentIdempotencyKey = true;
  static const bool storePaymentSecretsOnClient = false;
}

// ============================================================
// 2. PLANS
// ============================================================
abstract final class BillingPlan {
  static const String free = 'FREE';
  static const String starter = 'STARTER';
  static const String pro = 'PRO';
  static const String enterprise = 'ENTERPRISE';

  static const List<String> all = [free, starter, pro, enterprise];

  /// Prix indicatifs UI uniquement — jamais utilisés pour payer.
  static const Map<String, double> referenceMonthlyPrices = {
    free: 0,
    starter: 5,
    pro: 11,
  };

  static bool isValid(String plan) => all.contains(plan.trim().toUpperCase());

  static int rank(String plan) {
    switch (plan.trim().toUpperCase()) {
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

  static bool isHigherPlan(String current, String target) {
    final c = rank(current), t = rank(target);
    return c >= 0 && t >= 0 && t > c;
  }

  static bool isLowerPlan(String current, String target) {
    final c = rank(current), t = rank(target);
    return c >= 0 && t >= 0 && t < c;
  }
}

// ============================================================
// 3. INTERVALLES
// ============================================================
abstract final class BillingInterval {
  static const String monthly = 'monthly';
  static const String yearly = 'yearly';
  static const List<String> all = [monthly, yearly];
  static bool isValid(String v) => all.contains(v.trim().toLowerCase());
}

// ============================================================
// 4. STATUTS ABONNEMENT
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
  static const String incompleteExpired = 'incomplete_expired';
  static const String unpaid = 'unpaid';
  static const String paused = 'paused';

  static const List<String> all = [
    trialing, active, pending, pastDue, gracePeriod, suspended,
    cancelled, expired, incomplete, incompleteExpired, unpaid, paused,
  ];

  static bool isValid(String s) => all.contains(s.trim().toLowerCase());

  static bool hasPaidAccess(String s) {
    final n = s.trim().toLowerCase();
    return n == active || n == trialing || n == gracePeriod;
  }

  static bool isTerminal(String s) {
    final n = s.trim().toLowerCase();
    return n == expired || n == incompleteExpired;
  }

  static bool requiresAttention(String s) {
    final n = s.trim().toLowerCase();
    return n == pending || n == pastDue || n == suspended || n == unpaid || n == incomplete;
  }
}

// ============================================================
// 5. STATUTS PAIEMENT (vocabulaire client)
// ============================================================
abstract final class BillingPaymentStatus {
  static const String pending = 'pending';
  static const String processing = 'processing';
  static const String succeeded = 'succeeded';
  static const String failed = 'failed';
  static const String cancelled = 'cancelled';
  static const String expired = 'expired';
  static const String refunded = 'refunded';
  static const String partiallyRefunded = 'partially_refunded';
  static const String requiresAction = 'requires_action';
  static const String reversed = 'reversed';

  static const List<String> all = [
    pending, processing, succeeded, failed, cancelled, expired,
    refunded, partiallyRefunded, requiresAction, reversed,
  ];

  static bool isValid(String s) => all.contains(s.trim().toLowerCase());
  static bool isSuccessful(String s) => s.trim().toLowerCase() == succeeded;

  static bool isPending(String s) {
    final n = s.trim().toLowerCase();
    return n == pending || n == processing || n == requiresAction;
  }

  static bool isFailed(String s) {
    final n = s.trim().toLowerCase();
    return n == failed || n == cancelled || n == expired || n == reversed;
  }
}

// ============================================================
// 5bis. STATUTS TRANSACTION (vocabulaire canonique backend)
// ============================================================
abstract final class BillingTransactionStatus {
  static const String created = 'CREATED';
  static const String initiated = 'INITIATED';
  static const String pending = 'PENDING';
  static const String success = 'SUCCESS';
  static const String failed = 'FAILED';
  static const String expired = 'EXPIRED';
  static const String cancelled = 'CANCELLED';
  static const String refunded = 'REFUNDED';

  static const List<String> all = [
    created, initiated, pending, success, failed, expired, cancelled, refunded,
  ];

  static bool isValid(String s) => all.contains(s.trim().toUpperCase());
  static bool isFinal(String s) {
    final n = s.trim().toUpperCase();
    return n == success || n == failed || n == expired || n == cancelled || n == refunded;
  }

  /// Canonique -> client (affichage uniquement).
  static String toClientStatus(String canonical) {
    switch (canonical.trim().toUpperCase()) {
      case success:
        return BillingPaymentStatus.succeeded;
      case failed:
        return BillingPaymentStatus.failed;
      case expired:
        return BillingPaymentStatus.expired;
      case cancelled:
        return BillingPaymentStatus.cancelled;
      case refunded:
        return BillingPaymentStatus.refunded;
      case created:
      case initiated:
        return BillingPaymentStatus.pending;
      default:
        return BillingPaymentStatus.processing;
    }
  }
}

// ============================================================
// 6. MOYENS DE PAIEMENT
// ============================================================
abstract final class BillingPaymentMethod {
  static const String mobileMoney = 'mobile_money';
  static const String card = 'card';
  static const List<String> all = [mobileMoney, card];
  static bool isValid(String m) => all.contains(m.trim().toLowerCase());
}

// ============================================================
// 7. FOURNISSEURS
// ============================================================
abstract final class BillingPaymentProvider {
  static const String cinetpay = 'cinetpay';
  static const String serdipay = 'serdipay'; // historique uniquement
  static const String mobileMoney = 'mobile_money';
  static const String cardGateway = 'card_gateway';
  static const List<String> all = [cinetpay, serdipay, mobileMoney, cardGateway];
  static bool isValid(String p) => all.contains(p.trim().toLowerCase());
}

// ============================================================
// 8. CANAUX
// ============================================================
abstract final class BillingPaymentChannel {
  static const String mobileMoney = 'MOBILE_MONEY';
  static const String card = 'CARD';
  static const String orangeMoney = 'ORANGE_MONEY';
  static const String mtnMoney = 'MTN_MONEY';
  static const String airtelMoney = 'AIRTEL_MONEY';
  static const String mpesa = 'MPESA';
  static const String tigoPesa = 'TIGO_PESA';
  static const String vodacomMpesa = 'VODACOM_MPESA';
  static const String bankCard = 'BANK_CARD';
  static const List<String> all = [
    mobileMoney, card, orangeMoney, mtnMoney, airtelMoney,
    mpesa, tigoPesa, vodacomMpesa, bankCard,
  ];
}

// ============================================================
// 9. DEVISES
// ============================================================
abstract final class BillingCurrency {
  static const String usd = 'USD';
  static const String eur = 'EUR';
  static const String cdf = 'CDF';
  static const String gnf = 'GNF';
  static const String tzs = 'TZS';
  static const String kes = 'KES';
  static const String ugx = 'UGX';
  static const String rwf = 'RWF';
  static const String zmw = 'ZMW';
  static const String xof = 'XOF';
  static const String xaf = 'XAF';

  static const List<String> supported = [
    usd, eur, cdf, gnf, tzs, kes, ugx, rwf, zmw, xof, xaf,
  ];

  /// Exposants alignés sur le backend : montants CinetPay ENTIERS
  /// pour CDF/XOF/XAF/GNF (exposant 0). USD/EUR = référence commerciale.
  static const Map<String, int> minorUnitDigits = {
    usd: 2, eur: 2, cdf: 0, gnf: 0, tzs: 2, kes: 2,
    ugx: 0, rwf: 0, zmw: 2, xof: 0, xaf: 0,
  };

  static bool isSupported(String c) => supported.contains(c.trim().toUpperCase());
  static int decimalDigits(String c) => minorUnitDigits[c.trim().toUpperCase()] ?? -1;
  static bool hasKnownDecimalDigits(String c) =>
      minorUnitDigits.containsKey(c.trim().toUpperCase());
}

// ============================================================
// 10. PERMISSIONS
// ============================================================
abstract final class BillingPermission {
  static const String view = 'billing.view';
  static const String manage = 'billing.manage';
  static const String changePlan = 'billing.change_plan';
  static const String renew = 'billing.renew';
  static const String viewInvoices = 'billing.view_invoices';
  static const String viewTransactions = 'billing.view_transactions';
  static const String managePaymentMethods = 'billing.manage_payment_methods';
  static const String cancelSubscription = 'billing.cancel_subscription';
  static const String requestRefund = 'billing.request_refund';
  static const String downloadInvoices = 'billing.download_invoices';
  static const List<String> all = [
    view, manage, changePlan, renew, viewInvoices, viewTransactions,
    managePaymentMethods, cancelSubscription, requestRefund, downloadInvoices,
  ];
}

// ============================================================
// 11. TYPES DE COMPTE
// ============================================================
abstract final class BillingAccountType {
  static const String company = 'company';
  static const String enterprise = 'enterprise';
  static const List<String> all = [company, enterprise];
  static bool isValid(String t) => all.contains(t.trim().toLowerCase());
}

// ============================================================
// 12. ÉVÉNEMENTS
// ============================================================
abstract final class BillingEventType {
  static const String subscriptionCreated = 'subscription_created';
  static const String subscriptionActivated = 'subscription_activated';
  static const String subscriptionRenewed = 'subscription_renewed';
  static const String subscriptionCancelled = 'subscription_cancelled';
  static const String subscriptionExpired = 'subscription_expired';
  static const String subscriptionSuspended = 'subscription_suspended';
  static const String subscriptionReactivated = 'subscription_reactivated';
  static const String planChanged = 'plan_changed';
  static const String paymentInitiated = 'payment_initiated';
  static const String paymentProcessing = 'payment_processing';
  static const String paymentSucceeded = 'payment_succeeded';
  static const String paymentFailed = 'payment_failed';
  static const String paymentRefunded = 'payment_refunded';
  static const String gracePeriodStarted = 'grace_period_started';
  static const String gracePeriodEnded = 'grace_period_ended';
  static const String invoiceCreated = 'invoice_created';
  static const String invoicePaid = 'invoice_paid';
  static const String invoiceOverdue = 'invoice_overdue';
  static const String quotaExceeded = 'quota_exceeded';
  static const String entitlementUpdated = 'entitlement_updated';
}

// ============================================================
// 13. FEATURES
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
  static const List<String> all = [
    activeProjects, teamMembers, establishments, invoices, customers,
    products, storage, aiCredits, crm, financialReports, inventory,
    marketing, automations, analytics,
  ];
}

// ============================================================
// 14. REMBOURSEMENTS
// ============================================================
abstract final class BillingRefundStatus {
  static const String requested = 'requested';
  static const String pending = 'pending';
  static const String processing = 'processing';
  static const String succeeded = 'succeeded';
  static const String rejected = 'rejected';
  static const String failed = 'failed';
  static const String cancelled = 'cancelled';
  static const List<String> all = [
    requested, pending, processing, succeeded, rejected, failed, cancelled,
  ];
  static bool isValid(String s) => all.contains(s.trim().toLowerCase());
}

// ============================================================
// 15. FACTURES
// ============================================================
abstract final class BillingInvoiceStatus {
  static const String draft = 'draft';
  static const String issued = 'issued';
  static const String pending = 'pending';
  static const String paid = 'paid';
  static const String overdue = 'overdue';
  static const String partiallyPaid = 'partially_paid';
  static const String voided = 'voided';
  static const String uncollectible = 'uncollectible';
  static const String cancelled = 'cancelled';

  static const List<String> all = [
    draft, issued, pending, paid, overdue, partiallyPaid,
    voided, uncollectible, cancelled,
  ];

  static bool isValid(String s) => all.contains(s.trim().toLowerCase());

  static bool getIsPayable(String s) {
    final n = s.trim().toLowerCase();
    return n == issued || n == pending || n == overdue || n == partiallyPaid;
  }

  static bool isPayable(String s) => getIsPayable(s);
}

// ============================================================
// 16. EXCEPTIONS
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
  String toString() => 'BillingException($code): $message';
}

// ============================================================
// 17. VALIDATEURS
// ============================================================
abstract final class BillingValidators {
  static bool isValidPlan(String v) => BillingPlan.isValid(v);
  static bool isValidInterval(String v) => BillingInterval.isValid(v);
  static bool isValidCurrency(String v) => BillingCurrency.isSupported(v);
  static bool isValidSubscriptionStatus(String v) => SubscriptionStatus.isValid(v);
  static bool isValidPaymentStatus(String v) => BillingPaymentStatus.isValid(v);
  static bool isValidPaymentMethod(String v) => BillingPaymentMethod.isValid(v);
  static bool isValidPaymentProvider(String v) => BillingPaymentProvider.isValid(v);
  static bool isValidRefundStatus(String v) => BillingRefundStatus.isValid(v);
  static bool isValidInvoiceStatus(String v) => BillingInvoiceStatus.isValid(v);
  static bool isValidAmount(int a) => a >= 0;
  static bool isPositiveAmount(int a) => a > 0;
  static bool isValidGracePeriod(int d) => d >= 0 && d <= 30;
  static bool isValidPageSize(int p) => p > 0 && p <= 100;
  static bool isValidPaymentAttemptCount(int a) =>
      a >= 0 && a <= BillingConfig.maximumPaymentAttempts;
  static bool isValidIdempotencyKey(String k) {
    final n = k.trim();
    return n.length >= 16 && n.length <= 128;
  }
  static bool isValidReference(String r) {
    final n = r.trim();
    return n.isNotEmpty && n.length <= 150;
  }
  static bool isValidCountryCode(String c) =>
      RegExp(r'^[A-Z]{2}$').hasMatch(c.trim().toUpperCase());
}
