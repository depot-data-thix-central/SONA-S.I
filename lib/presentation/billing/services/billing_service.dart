
// lib/presentation/billing/services/billing_service.dart

import 'dart:async';

import '../models/billing_models.dart';
import '../models/subscription_model.dart';
import '../models/billing_payment_model.dart';
import '../models/billing_invoice_model.dart';
import '../repositories/billing_repository.dart';

/// ---------------------------------------------------------------------------
/// SONA S.I — BILLING SERVICE
///
/// Couche métier centrale du système Subscription & Billing.
///
/// Responsabilités :
/// - Consultation des plans et tarifs.
/// - Consultation des abonnements.
/// - Gestion des renouvellements manuels.
/// - Préparation des changements de plan.
/// - Consultation des paiements et transactions.
/// - Consultation des factures et crédits.
/// - Suivi des quotas et consommations.
/// - Consultation des permissions.
/// - Préparation des appels backend.
///
/// Sécurité :
/// - Aucun secret CinetPay dans Flutter.
/// - Aucun montant final calculé uniquement côté client.
/// - Aucune confirmation de paiement décidée côté client.
/// - Les Edge Functions restent responsables des opérations sensibles.
/// ---------------------------------------------------------------------------

class BillingService {
  BillingService({
    required BillingRepository repository,
  }) : _repository = repository;

  final BillingRepository _repository;

  // -------------------------------------------------------------------------
  // CONFIGURATION
  // -------------------------------------------------------------------------

  static const Duration defaultTimeout = Duration(seconds: 30);

  static const List<String> supportedCurrencies = [
    'USD',
    'CDF',
    'TZS',
    'KES',
    'RWF',
    'UGX',
    'XOF',
    'XAF',
    'EUR',
  ];

  static const List<String> supportedPeriods = [
    'monthly',
    'yearly',
  ];

  static const List<String> supportedPaymentMethods = [
    'mobile_money',
    'card',
  ];

  static const String permissionView = 'billing.view';
  static const String permissionManage = 'billing.manage';

  // -------------------------------------------------------------------------
  // EXECUTION WRAPPER
  // -------------------------------------------------------------------------

  Future<T> _execute<T>(
    Future<T> Function() operation, {
    String? operationName,
  }) async {
    try {
      return await operation().timeout(defaultTimeout);
    } on TimeoutException {
      throw BillingServiceException(
        operationName == null
            ? 'Le service de facturation met trop de temps à répondre.'
            : '$operationName : délai de réponse dépassé.',
      );
    } on BillingRepositoryException catch (error) {
      throw BillingServiceException(error.message);
    } catch (error) {
      throw BillingServiceException(
        operationName == null
            ? 'Une erreur est survenue pendant la facturation.'
            : '$operationName : une erreur est survenue.',
        cause: error,
      );
    }
  }

  // -------------------------------------------------------------------------
  // NORMALIZATION
  // -------------------------------------------------------------------------

  String normalizeCurrency(String currency) {
    final value = currency.trim().toUpperCase();

    if (!supportedCurrencies.contains(value)) {
      throw BillingServiceException(
        'Devise non prise en charge : $value',
      );
    }

    return value;
  }

  String normalizePeriod(String period) {
    final value = period.trim().toLowerCase();

    if (!supportedPeriods.contains(value)) {
      throw BillingServiceException(
        'Périodicité non prise en charge : $value',
      );
    }

    return value;
  }

  String normalizePaymentMethod(String method) {
    final value = method.trim().toLowerCase();

    if (!supportedPaymentMethods.contains(value)) {
      throw BillingServiceException(
        'Moyen de paiement non pris en charge : $value',
      );
    }

    return value;
  }

  void _validateId(String value, String fieldName) {
    if (value.trim().isEmpty) {
      throw BillingServiceException(
        '$fieldName est obligatoire.',
      );
    }
  }

  void _validatePositiveAmount(num value) {
    if (!value.isFinite || value <= 0) {
      throw BillingServiceException(
        'Le montant doit être supérieur à zéro.',
      );
    }
  }

  // -------------------------------------------------------------------------
  // PLANS
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getPlans({
    bool activeOnly = true,
  }) {
    return _execute(
      () => _repository.getPlans(activeOnly: activeOnly),
      operationName: 'Chargement des plans',
    );
  }

  Future<Map<String, dynamic>?> getPlanById(String planId) {
    _validateId(planId, 'Identifiant du plan');

    return _execute(
      () => _repository.getPlanById(planId),
      operationName: 'Chargement du plan',
    );
  }

  Future<Map<String, dynamic>?> getPlanByCode(String code) {
    _validateId(code, 'Code du plan');

    return _execute(
      () => _repository.getPlanByCode(code.trim().toUpperCase()),
      operationName: 'Recherche du plan',
    );
  }

  Future<List<Map<String, dynamic>>> getPlanPrices(
    String planId, {
    String? currency,
    String? period,
  }) {
    _validateId(planId, 'Identifiant du plan');

    final normalizedCurrency = currency == null
        ? null
        : normalizeCurrency(currency);

    final normalizedPeriod = period == null
        ? null
        : normalizePeriod(period);

    return _execute(
      () => _repository.getPlanPrices(
        planId,
        currency: normalizedCurrency,
        period: normalizedPeriod,
      ),
      operationName: 'Chargement des tarifs',
    );
  }

  Future<Map<String, dynamic>?> getPlanPrice({
    required String planId,
    required String currency,
    required String period,
  }) {
    _validateId(planId, 'Identifiant du plan');

    return _execute(
      () => _repository.getPlanPrice(
        planId,
        currency: normalizeCurrency(currency),
        period: normalizePeriod(period),
      ),
      operationName: 'Consultation du tarif',
    );
  }

  Future<List<Map<String, dynamic>>> getPlanFeatures() {
    return _execute(
      () => _repository.getAllPlanFeatures(),
      operationName: 'Chargement des fonctionnalités',
    );
  }

  Future<Map<String, dynamic>> getPlanLimits(String planId) {
    _validateId(planId, 'Identifiant du plan');

    return _execute(
      () => _repository.getPlanLimits(planId),
      operationName: 'Chargement des limites',
    );
  }

  // -------------------------------------------------------------------------
  // BILLING ACCOUNT
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>?> getBillingAccount(
    String billingAccountId,
  ) {
    _validateId(billingAccountId, 'Compte de facturation');

    return _execute(
      () => _repository.getBillingAccount(billingAccountId),
      operationName: 'Chargement du compte de facturation',
    );
  }

  Future<Map<String, dynamic>?> getBillingAccountByCompany(
    String companyId,
  ) {
    _validateId(companyId, 'Entreprise');

    return _execute(
      () => _repository.getBillingAccountByCompany(companyId),
      operationName: 'Recherche du compte entreprise',
    );
  }

  Future<Map<String, dynamic>> updateBillingAccount({
    required String billingAccountId,
    required Map<String, dynamic> changes,
  }) {
    _validateId(billingAccountId, 'Compte de facturation');

    if (changes.isEmpty) {
      throw BillingServiceException(
        'Aucune modification à enregistrer.',
      );
    }

    return _execute(
      () => _repository.updateBillingAccount(
        billingAccountId,
        changes,
      ),
      operationName: 'Mise à jour du compte de facturation',
    );
  }

  // -------------------------------------------------------------------------
  // SUBSCRIPTIONS
  // -------------------------------------------------------------------------

  Future<SubscriptionModel?> getCurrentSubscription({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getCurrentSubscription(),
      operationName: 'Chargement de l’abonnement actuel',
    );
  }

  Future<Map<String, dynamic>?> getSubscriptionById(
    String subscriptionId,
  ) {
    _validateId(subscriptionId, 'Abonnement');

    return _execute(
      () => _repository.getSubscriptionById(subscriptionId),
      operationName: 'Chargement de l’abonnement',
    );
  }

  Future<List<Map<String, dynamic>>> getSubscriptionHistory({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getSubscriptionHistory(),
      operationName: 'Chargement de l’historique des abonnements',
    );
  }

  Future<bool> hasActiveSubscription() {
    return _execute(
      () => _repository.hasActiveSubscription(),
      operationName: 'Vérification de l’abonnement',
    );
  }

  Future<Map<String, dynamic>> previewPlanChange({
    required String subscriptionId,
    required String newPlanId,
    required String currency,
    required String period,
  }) {
    _validateId(subscriptionId, 'Abonnement');
    _validateId(newPlanId, 'Nouveau plan');

    return _execute(
      () => _repository.previewPlanChange(
        subscriptionId: subscriptionId,
        newPlanId: newPlanId,
        currency: normalizeCurrency(currency),
        period: normalizePeriod(period),
      ),
      operationName: 'Simulation du changement de plan',
    );
  }

  /// Le changement effectif doit être exécuté par le backend.
  ///
  /// Cette méthode utilise le contrat repository existant.
  /// Le repository doit être relié à une Edge Function avant production.
  Future<Map<String, dynamic>> changeSubscriptionPlan({
    required String subscriptionId,
    required String newPlanId,
    required String currency,
    required String period,
    required bool acceptProration,
  }) {
    _validateId(subscriptionId, 'Abonnement');
    _validateId(newPlanId, 'Nouveau plan');

    if (!acceptProration) {
      throw BillingServiceException(
        'Le calcul du prorata doit être accepté avant le changement.',
      );
    }

    return _execute(
      () => _repository.changeSubscriptionPlan(
        subscriptionId: subscriptionId,
        newPlanId: newPlanId,
        currency: normalizeCurrency(currency),
        period: normalizePeriod(period),
        acceptProration: true,
      ),
      operationName: 'Changement de plan',
    );
  }

  Future<Map<String, dynamic>> cancelSubscription({
    required String subscriptionId,
    required String reason,
    bool immediate = false,
  }) {
    _validateId(subscriptionId, 'Abonnement');

    if (reason.trim().isEmpty) {
      throw BillingServiceException(
        'Le motif d’annulation est obligatoire.',
      );
    }

    return _execute(
      () => _repository.cancelSubscription(
        subscriptionId: subscriptionId,
        reason: reason.trim(),
        immediate: immediate,
      ),
      operationName: 'Annulation de l’abonnement',
    );
  }

  Future<Map<String, dynamic>> renewSubscription({
    required String subscriptionId,
    required String currency,
    required String period,
  }) {
    _validateId(subscriptionId, 'Abonnement');

    return _execute(
      () => _repository.renewSubscription(
        subscriptionId: subscriptionId,
        currency: normalizeCurrency(currency),
        period: normalizePeriod(period),
      ),
      operationName: 'Préparation du renouvellement',
    );
  }

  // -------------------------------------------------------------------------
  // PAYMENT
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getPaymentAttempts({
    String? subscriptionId,
  }) {
    return _execute(
      () => _repository.getPaymentAttempts(
        subscriptionId: subscriptionId,
      ),
      operationName: 'Chargement des tentatives de paiement',
    );
  }

  Future<Map<String, dynamic>?> getPaymentAttempt(
    String paymentAttemptId,
  ) {
    _validateId(paymentAttemptId, 'Tentative de paiement');

    return _execute(
      () => _repository.getPaymentAttempt(paymentAttemptId),
      operationName: 'Consultation du paiement',
    );
  }

  Future<List<Map<String, dynamic>>> getTransactions({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getTransactions(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement des transactions',
    );
  }

  /// Prépare une demande de paiement.
  ///
  /// IMPORTANT :
  /// Le repository doit transmettre cette commande à une Edge Function.
  /// La réponse du prestataire ne constitue pas une preuve de paiement.
  Future<Map<String, dynamic>> initiatePayment({
    required String billingAccountId,
    required String paymentMethod,
    required String currency,
    required num amount,
    String? subscriptionId,
    String? invoiceId,
    String? phoneNumber,
    String? countryCode,
    String? returnUrl,
    String? idempotencyKey,
  }) {
    _validateId(billingAccountId, 'Compte de facturation');

    _validatePositiveAmount(amount);

    final method = normalizePaymentMethod(paymentMethod);
    final normalizedCurrency = normalizeCurrency(currency);

    if (method == 'mobile_money' &&
        (phoneNumber == null || phoneNumber.trim().isEmpty)) {
      throw BillingServiceException(
        'Le numéro Mobile Money est obligatoire.',
      );
    }

    return _execute(
      () => _repository.initiatePayment(
        billingAccountId: billingAccountId,
        paymentMethod: method,
        currency: normalizedCurrency,
        amount: amount,
        subscriptionId: subscriptionId,
        invoiceId: invoiceId,
        phoneNumber: phoneNumber,
        countryCode: countryCode,
        returnUrl: returnUrl,
        idempotencyKey: idempotencyKey,
      ),
      operationName: 'Initialisation du paiement',
    );
  }

  /// Vérifie un paiement auprès du backend.
  ///
  /// Ne jamais activer un abonnement à partir d'une simple réponse
  /// de redirection du navigateur ou d'un statut fourni par Flutter.
  Future<Map<String, dynamic>> verifyPayment({
    required String paymentAttemptId,
  }) {
    _validateId(paymentAttemptId, 'Tentative de paiement');

    return _execute(
      () => _repository.verifyPayment(
        paymentAttemptId: paymentAttemptId,
      ),
      operationName: 'Vérification du paiement',
    );
  }

  Future<Map<String, dynamic>> requestRefund({
    required String transactionId,
    required num amount,
    required String reason,
  }) {
    _validateId(transactionId, 'Transaction');
    _validatePositiveAmount(amount);

    if (reason.trim().isEmpty) {
      throw BillingServiceException(
        'Le motif du remboursement est obligatoire.',
      );
    }

    return _execute(
      () => _repository.requestRefund(
        transactionId: transactionId,
        amount: amount,
        reason: reason.trim(),
      ),
      operationName: 'Demande de remboursement',
    );
  }

  Future<List<Map<String, dynamic>>> getRefunds({
    String? transactionId,
  }) {
    return _execute(
      () => _repository.getRefunds(
        transactionId: transactionId,
      ),
      operationName: 'Chargement des remboursements',
    );
  }

  Future<List<Map<String, dynamic>>> getPaymentMethods() {
    return _execute(
      () => _repository.getPaymentMethods(),
      operationName: 'Chargement des moyens de paiement',
    );
  }

  // -------------------------------------------------------------------------
  // INVOICES
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getInvoices({
    String? billingAccountId,
    String? status,
  }) {
    return _execute(
      () => _repository.getInvoices(
        billingAccountId: billingAccountId,
        status: status,
      ),
      operationName: 'Chargement des factures',
    );
  }

  Future<Map<String, dynamic>?> getInvoiceById(
    String invoiceId,
  ) {
    _validateId(invoiceId, 'Facture');

    return _execute(
      () => _repository.getInvoiceById(invoiceId),
      operationName: 'Consultation de facture',
    );
  }

  Future<List<Map<String, dynamic>>> getInvoicePayments(
    String invoiceId,
  ) {
    _validateId(invoiceId, 'Facture');

    return _execute(
      () => _repository.getInvoicePayments(invoiceId),
      operationName: 'Chargement des paiements de facture',
    );
  }

  Future<Map<String, dynamic>> previewInvoice({
    required String billingAccountId,
    required List<Map<String, dynamic>> items,
    required String currency,
  }) {
    _validateId(billingAccountId, 'Compte de facturation');

    if (items.isEmpty) {
      throw BillingServiceException(
        'Une facture doit contenir au moins une ligne.',
      );
    }

    return _execute(
      () => _repository.previewInvoice(
        billingAccountId: billingAccountId,
        items: items,
        currency: normalizeCurrency(currency),
      ),
      operationName: 'Simulation de facture',
    );
  }

  Future<Map<String, dynamic>> createInvoice({
    required String billingAccountId,
    required List<Map<String, dynamic>> items,
    required String currency,
    String? customerId,
    String? description,
    DateTime? dueDate,
  }) {
    _validateId(billingAccountId, 'Compte de facturation');

    if (items.isEmpty) {
      throw BillingServiceException(
        'Impossible de créer une facture vide.',
      );
    }

    return _execute(
      () => _repository.createInvoice(
        billingAccountId: billingAccountId,
        items: items,
        currency: normalizeCurrency(currency),
        customerId: customerId,
        description: description,
        dueDate: dueDate,
      ),
      operationName: 'Création de facture',
    );
  }

  Future<Map<String, dynamic>> issueInvoice(
    String invoiceId,
  ) {
    _validateId(invoiceId, 'Facture');

    return _execute(
      () => _repository.issueInvoice(invoiceId),
      operationName: 'Émission de facture',
    );
  }

  Future<Map<String, dynamic>> voidInvoice({
    required String invoiceId,
    required String reason,
  }) {
    _validateId(invoiceId, 'Facture');

    if (reason.trim().isEmpty) {
      throw BillingServiceException(
        'Le motif d’annulation est obligatoire.',
      );
    }

    return _execute(
      () => _repository.voidInvoice(
        invoiceId: invoiceId,
        reason: reason.trim(),
      ),
      operationName: 'Annulation de facture',
    );
  }

  // -------------------------------------------------------------------------
  // CREDITS
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getCredits({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getCredits(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement des crédits',
    );
  }

  Future<List<Map<String, dynamic>>> getCreditLedger({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getCreditLedger(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement du journal des crédits',
    );
  }

  Future<Map<String, dynamic>> previewCreditApplication({
    required String billingAccountId,
    required String invoiceId,
    required num amount,
    required String currency,
  }) {
    _validateId(billingAccountId, 'Compte de facturation');
    _validateId(invoiceId, 'Facture');
    _validatePositiveAmount(amount);

    return _execute(
      () => _repository.previewCreditApplication(
        billingAccountId: billingAccountId,
        invoiceId: invoiceId,
        amount: amount,
        currency: normalizeCurrency(currency),
      ),
      operationName: 'Simulation d’utilisation de crédit',
    );
  }

  // -------------------------------------------------------------------------
  // USAGE
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getUsageEvents({
    String? billingAccountId,
    String? featureCode,
    DateTime? from,
    DateTime? to,
  }) {
    if (from != null && to != null && from.isAfter(to)) {
      throw BillingServiceException(
        'La date de début doit précéder la date de fin.',
      );
    }

    return _execute(
      () => _repository.getUsageEvents(
        billingAccountId: billingAccountId,
        featureCode: featureCode,
        from: from,
        to: to,
      ),
      operationName: 'Chargement de la consommation',
    );
  }

  Future<List<Map<String, dynamic>>> getUsagePeriods({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getUsagePeriods(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement des périodes de consommation',
    );
  }

  Future<List<Map<String, dynamic>>> getEntitlements({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getEntitlements(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement des droits',
    );
  }

  Future<bool> checkEntitlement({
    required String featureCode,
    String? billingAccountId,
  }) {
    _validateId(featureCode, 'Fonctionnalité');

    return _execute(
      () => _repository.checkEntitlement(
        featureCode: featureCode,
        billingAccountId: billingAccountId,
      ),
      operationName: 'Vérification des droits',
    );
  }

  // -------------------------------------------------------------------------
  // NOTIFICATIONS
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getNotifications({
    String? billingAccountId,
    bool unreadOnly = false,
  }) {
    return _execute(
      () => _repository.getNotifications(
        billingAccountId: billingAccountId,
        unreadOnly: unreadOnly,
      ),
      operationName: 'Chargement des notifications',
    );
  }

  Future<void> markNotificationAsRead(String notificationId) {
    _validateId(notificationId, 'Notification');

    return _execute(
      () => _repository.markNotificationAsRead(notificationId),
      operationName: 'Lecture de notification',
    );
  }

  Future<void> markAllNotificationsAsRead({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.markAllNotificationsAsRead(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Lecture des notifications',
    );
  }

  // -------------------------------------------------------------------------
  // PERMISSIONS
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> getBillingPermissions({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getBillingPermissions(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement des permissions',
    );
  }

  Future<bool> canViewBilling({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.checkBillingPermission(
        permission: permissionView,
        billingAccountId: billingAccountId,
      ),
      operationName: 'Vérification de consultation',
    );
  }

  Future<bool> canManageBilling({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.checkBillingPermission(
        permission: permissionManage,
        billingAccountId: billingAccountId,
      ),
      operationName: 'Vérification de gestion',
    );
  }

  // -------------------------------------------------------------------------
  // DASHBOARD
  // -------------------------------------------------------------------------

  Future<Map<String, dynamic>> getBillingDashboard({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getBillingDashboard(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement du tableau de bord',
    );
  }

  Future<Map<String, dynamic>> getBillingSummary({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getBillingSummary(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Chargement du résumé de facturation',
    );
  }

  Future<Map<String, dynamic>> getRenewalPreview({
    String? billingAccountId,
  }) {
    return _execute(
      () => _repository.getRenewalPreview(
        billingAccountId: billingAccountId,
      ),
      operationName: 'Préparation du renouvellement',
    );
  }

  // -------------------------------------------------------------------------
  // HISTORY
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getSubscriptionEvents({
    String? subscriptionId,
  }) {
    return _execute(
      () => _repository.getSubscriptionEvents(
        subscriptionId: subscriptionId,
      ),
      operationName: 'Chargement des événements',
    );
  }

  Future<List<Map<String, dynamic>>> getWebhookEvents({
    String? paymentAttemptId,
  }) {
    return _execute(
      () => _repository.getWebhookEvents(
        paymentAttemptId: paymentAttemptId,
      ),
      operationName: 'Consultation des événements de paiement',
    );
  }

  // -------------------------------------------------------------------------
  // CACHE
  // -------------------------------------------------------------------------

  void clearLocalCache() {
    _repository.clearLocalCache();
  }

  void clearCacheFor(String collection) {
    _repository.clearCacheFor(collection);
  }
}

/// ---------------------------------------------------------------------------
/// BILLING SERVICE EXCEPTION
/// ---------------------------------------------------------------------------

class BillingServiceException implements Exception {
  const BillingServiceException(
    this.message, {
    this.cause,
  });

  final String message;
  final Object? cause;

  @override
  String toString() => 'BillingServiceException: $message';
}
