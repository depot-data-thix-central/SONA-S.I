

/// SONA S.I — Subscription & Billing Core
///
/// Contrat central du système de facturation SaaS.
///
/// Responsabilités :
/// - Configuration générale du Billing.
/// - Identifiants des plans et périodes.
/// - États des abonnements et paiements.
/// - Fournisseurs de paiement, dont CinetPay.
/// - Devises et décimales monétaires.
/// - Permissions de facturation.
/// - Événements et fonctionnalités.
/// - Validateurs communs.
///
/// SÉCURITÉ :
/// Ces constantes sont destinées au client Flutter.
/// Le backend reste l'unique autorité pour :
/// - Les prix et les montants définitifs.
/// - Les autorisations et l'appartenance à l'entreprise.
/// - La création et la confirmation des paiements.
/// - Les remboursements et les changements d'abonnement.
/// - L'activation des fonctionnalités et des quotas.
///
/// Aucun secret CinetPay ne doit être stocké dans cette application.

library sona_billing_core;

// ============================================================
// 1. BILLING CONFIGURATION
// ============================================================

abstract final class BillingConfig {
  static const String moduleName = 'SONA S.I Billing Core';
  static const String moduleVersion = '1.1.0';

  static const String defaultPlan = BillingPlan.free;
  static const String defaultCurrency = BillingCurrency.usd;
  static const String defaultInterval = BillingInterval.monthly;

  /// Paramètres indicatifs d'interface.
  /// Le backend doit appliquer ses propres règles.
  static const int gracePeriodDays = 7;

  static const bool manualRenewal = true;
  static const bool automaticRenewal = false;

  static const bool allowImmediatePlanChange = true;
  static const bool enableProration = true;

  /// Les réductions et leurs montants sont déterminés par le backend.
  static const bool enableAnnualDiscount = true;

  static const bool enableMultiCurrency = true;
  static const bool enableMobileMoney = true;
  static const bool enableCardPayments = true;

  /// Aucune transaction simulée ne doit être considérée comme réelle.
  static const bool useSimulatedPayments = false;

  /// Fournisseur de paiement prévu pour l'intégration.
  /// Le choix effectif du canal reste contrôlé par le backend.
  static const String preferredPaymentProvider =
      BillingPaymentProvider.cinetpay;

  static const int renewalReminderDaysFirst = 7;
  static const int renewalReminderDaysSecond = 3;
  static const int renewalReminderDaysLast = 1;

  /// Limites indicatives pour l'interface.
  /// Elles ne constituent pas des protections serveur.
  static const int maximumPaymentAttempts = 3;
  static const int paymentTimeoutSeconds = 120;
  static const int maximumInvoiceItems = 500;
  static const int defaultPageSize = 20;

  /// Protection contre les doubles soumissions côté interface.
  /// Le backend doit également imposer une véritable idempotence.
  static const bool requirePaymentIdempotencyKey = true;

  /// Les clés privées et identifiants sensibles sont exclusivement
  /// conservés dans les secrets de l'environnement backend.
  static const bool storePaymentSecretsOnClient = false;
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

  /// Prix mensuels indicatifs en USD.
  ///
  /// Ces valeurs ne doivent jamais servir à calculer ou valider
  /// un paiement réel. Utiliser les prix renvoyés par le backend.
  static const Map<String, double> referenceMonthlyPrices = {
    free: 0,
    starter: 5,
    pro: 11,
  };

  static bool isValid(String plan) {
    return all.contains(plan.trim().toUpperCase());
  }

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
    final currentRank = rank(current);
    final targetRank = rank(target);

    return currentRank >= 0 &&
        targetRank >= 0 &&
        targetRank > currentRank;
  }

  static bool isLowerPlan(String current, String target) {
    final currentRank = rank(current);
    final targetRank = rank(target);

    return currentRank >= 0 &&
        targetRank >= 0 &&
        targetRank < currentRank;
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

  static bool isValid(String interval) {
    return all.contains(interval.trim().toLowerCase());
  }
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
  static const String incompleteExpired = 'incomplete_expired';
  static const String unpaid = 'unpaid';
  static const String paused = 'paused';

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
    incompleteExpired,
    unpaid,
    paused,
  ];

  static bool isValid(String status) {
    return all.contains(status.trim().toLowerCase());
  }

  /// Indication destinée à l'affichage client uniquement.
  ///
  /// Le backend doit vérifier les droits réels avant chaque opération.
  static bool hasPaidAccess(String status) {
    final normalized = status.trim().toLowerCase();

    return normalized == active ||
        normalized == trialing ||
        normalized == gracePeriod;
  }

  static bool isTerminal(String status) {
    final normalized = status.trim().toLowerCase();

    return normalized == expired ||
        normalized == incompleteExpired;
  }

  static bool requiresAttention(String status) {
    final normalized = status.trim().toLowerCase();

    return normalized == pending ||
        normalized == pastDue ||
        normalized == suspended ||
        normalized == unpaid ||
        normalized == incomplete;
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
  static const String expired = 'expired';
  static const String refunded = 'refunded';
  static const String partiallyRefunded = 'partially_refunded';
  static const String requiresAction = 'requires_action';
  static const String reversed = 'reversed';

  static const List<String> all = [
    pending,
    processing,
    succeeded,
    failed,
    cancelled,
    expired,
    refunded,
    partiallyRefunded,
    requiresAction,
    reversed,
  ];

  static bool isValid(String status) {
    return all.contains(status.trim().toLowerCase());
  }

  static bool isSuccessful(String status) {
    return status.trim().toLowerCase() == succeeded;
  }

  static bool isPending(String status) {
    final normalized = status.trim().toLowerCase();

    return normalized == pending ||
        normalized == processing ||
        normalized == requiresAction;
  }

  static bool isFailed(String status) {
    final normalized = status.trim().toLowerCase();

    return normalized == failed ||
        normalized == cancelled ||
        normalized == expired ||
        normalized == reversed;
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

  static bool isValid(String method) {
    return all.contains(method.trim().toLowerCase());
  }
}

// ============================================================
// 7. PAYMENT PROVIDERS
// ============================================================

abstract final class BillingPaymentProvider {
  static const String cinetpay = 'cinetpay';
  static const String serdipay = 'serdipay';

  /// Valeurs génériques pour les architectures multi-fournisseurs.
  static const String mobileMoney = 'mobile_money';
  static const String cardGateway = 'card_gateway';

  static const List<String> all = [
    cinetpay,
    serdipay,
    mobileMoney,
    cardGateway,
  ];

  static bool isValid(String provider) {
    return all.contains(provider.trim().toLowerCase());
  }
}

// ============================================================
// 8. PAYMENT CHANNELS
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

  /// Les canaux réellement disponibles dépendent du pays,
  /// du compte marchand et de la configuration CinetPay.
  static const List<String> all = [
    mobileMoney,
    card,
    orangeMoney,
    mtnMoney,
    airtelMoney,
    mpesa,
    tigoPesa,
    vodacomMpesa,
    bankCard,
  ];
}

// ============================================================
// 9. CURRENCIES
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

  static const String xof = 'XOF';
  static const String xaf = 'XAF';

  static const List<String> supported = [
    usd,
    eur,
    cdf,
    tzs,
    kes,
    ugx,
    rwf,
    zmw,
    xof,
    xaf,
  ];

  /// Nombre de décimales des unités monétaires.
  ///
  /// Référence ISO 4217 pour les devises listées.
  /// Le backend doit rester la source de validation finale.
  static const Map<String, int> minorUnitDigits = {
    usd: 2,
    eur: 2,
    cdf: 2,
    tzs: 2,
    kes: 2,
    ugx: 0,
    rwf: 0,
    zmw: 2,
    xof: 0,
    xaf: 0,
  };

  static bool isSupported(String currency) {
    return supported.contains(currency.trim().toUpperCase());
  }

  static int decimalDigits(String currency) {
    return minorUnitDigits[currency.trim().toUpperCase()] ?? -1;
  }

  static bool hasKnownDecimalDigits(String currency) {
    return minorUnitDigits.containsKey(currency.trim().toUpperCase());
  }
}

// ============================================================
// 10. BILLING PERMISSIONS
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

  static const String requestRefund = 'billing.request_refund';
  static const String downloadInvoices = 'billing.download_invoices';

  static const List<String> all = [
    view,
    manage,
    changePlan,
    renew,
    viewInvoices,
    viewTransactions,
    managePaymentMethods,
    cancelSubscription,
    requestRefund,
    downloadInvoices,
  ];
}

// ============================================================
// 11. BILLING ACCOUNT TYPES
// ============================================================

abstract final class BillingAccountType {
  static const String company = 'company';
  static const String enterprise = 'enterprise';

  static const List<String> all = [
    company,
    enterprise,
  ];

  static bool isValid(String type) {
    return all.contains(type.trim().toLowerCase());
  }
}

// ============================================================
// 12. BILLING EVENTS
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
// 13. BILLING FEATURE KEYS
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
    activeProjects,
    teamMembers,
    establishments,
    invoices,
    customers,
    products,
    storage,
    aiCredits,
    crm,
    financialReports,
    inventory,
    marketing,
    automations,
    analytics,
  ];
}

// ============================================================
// 14. BILLING REFUND STATUS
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
    requested,
    pending,
    processing,
    succeeded,
    rejected,
    failed,
    cancelled,
  ];

  static bool isValid(String status) {
    return all.contains(status.trim().toLowerCase());
  }
}

// ============================================================
// 15. BILLING INVOICE STATUS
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

  static const List<String> all = [
    draft,
    issued,
    pending,
    paid,
    overdue,
    partiallyPaid,
    voided,
    uncollectible,
  ];

  static bool isValid(String status) {
    return all.contains(status.trim().toLowerCase());
  }
}

// ============================================================
// 16. BILLING EXCEPTIONS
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
// 17. COMMON BILLING VALIDATORS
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
    return BillingPaymentMethod.isValid(value);
  }

  static bool isValidPaymentProvider(String value) {
    return BillingPaymentProvider.isValid(value);
  }

  static bool isValidRefundStatus(String value) {
    return BillingRefundStatus.isValid(value);
  }

  static bool isValidInvoiceStatus(String value) {
    return BillingInvoiceStatus.isValid(value);
  }

  /// Montant exprimé en unité mineure (centimes, francs sans décimales,
  /// etc.). Cette validation ne confirme pas qu'un prix est dû.
  static bool isValidAmount(int amount) {
    return amount >= 0;
  }

  static bool isPositiveAmount(int amount) {
    return amount > 0;
  }

  static bool isValidGracePeriod(int days) {
    return days >= 0 && days <= 30;
  }

  static bool isValidPageSize(int pageSize) {
    return pageSize > 0 && pageSize <= 100;
  }

  static bool isValidPaymentAttemptCount(int attempts) {
    return attempts >= 0 &&
        attempts <= BillingConfig.maximumPaymentAttempts;
  }

  static bool isValidIdempotencyKey(String key) {
    final normalized = key.trim();

    return normalized.length >= 16 &&
        normalized.length <= 128;
  }

  static bool isValidReference(String reference) {
    final normalized = reference.trim();

    return normalized.isNotEmpty &&
        normalized.length <= 150;
  }

  static bool isValidCountryCode(String countryCode) {
    return RegExp(r'^[A-Z]{2}$')
        .hasMatch(countryCode.trim().toUpperCase());
  }
}
