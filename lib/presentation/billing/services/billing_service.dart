
// lib/presentation/billing/services/billing_service.dart

import '../billing_core.dart';
import '../models/billing_models.dart';
import '../models/subscription_model.dart';
import '../repositories/billing_repository.dart';

/// =============================================================
/// SONA S.I — BILLING SERVICE
/// Couche métier centrale du système de facturation.
/// =============================================================

class BillingService {
  final BillingRepository _repository;

  BillingService({
    required BillingRepository repository,
  }) : _repository = repository;

  // -------------------------------------------------------------
  // PLANS & TARIFICATION
  // -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getAvailablePlans() async {
    try {
      return await _repository.getPlans(activeOnly: true);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les plans disponibles.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getPlan(String planId) async {
    _validateId(planId, 'planId');

    try {
      return await _repository.getPlanById(planId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de récupérer ce plan.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getPlanByCode(String code) async {
    final normalized = code.trim().toUpperCase();

    if (normalized.isEmpty) {
      throw BillingServiceException('Le code du plan est obligatoire.');
    }

    try {
      return await _repository.getPlanByCode(normalized);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de récupérer le plan.',
        cause: e,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getPlanPricing(
    String planId,
  ) async {
    _validateId(planId, 'planId');

    try {
      return await _repository.getPlanPrices(planId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les tarifs.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getPlanFeatures(
    String planId,
  ) async {
    _validateId(planId, 'planId');

    try {
      final features = await _repository.getAllPlanFeatures();
      final limits = await _repository.getPlanLimits(planId);

      return {
        'features': features,
        'limits': limits,
      };
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les fonctionnalités du plan.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // COMPTE DE FACTURATION
  // -------------------------------------------------------------

  Future<Map<String, dynamic>?> getBillingAccount(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getBillingAccount(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger le compte de facturation.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getCompanyBillingAccount(
    String companyId,
  ) async {
    _validateId(companyId, 'companyId');

    try {
      return await _repository.getBillingAccountByCompany(companyId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de récupérer la facturation de cette entreprise.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> createBillingAccount({
    required String companyId,
    required String currency,
    required String countryCode,
  }) async {
    _validateId(companyId, 'companyId');

    if (currency.trim().isEmpty || countryCode.trim().isEmpty) {
      throw BillingServiceException(
        'La devise et le pays sont obligatoires.',
      );
    }

    try {
      return await _repository.createBillingAccount({
        'company_id': companyId,
        'currency': currency.trim().toUpperCase(),
        'country_code': countryCode.trim().toUpperCase(),
      });
    } catch (e) {
      throw BillingServiceException(
        'Impossible de créer le compte de facturation.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // ABONNEMENTS
  // -------------------------------------------------------------

  Future<Map<String, dynamic>?> getCurrentSubscription(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getCurrentSubscription();
    } catch (e) {
      throw BillingServiceException(
        'Impossible de récupérer l’abonnement actuel.',
        cause: e,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getSubscriptionHistory(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getSubscriptionHistory(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger l’historique des abonnements.',
        cause: e,
      );
    }
  }

  Future<bool> hasActiveSubscription(String accountId) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.hasActiveSubscription(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de vérifier le statut de l’abonnement.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> previewPlanChange({
    required String subscriptionId,
    required String newPlanId,
    required String billingPeriod,
    required String currency,
  }) async {
    _validateId(subscriptionId, 'subscriptionId');
    _validateId(newPlanId, 'newPlanId');

    if (!const ['monthly', 'yearly'].contains(billingPeriod)) {
      throw BillingServiceException(
        'Périodicité invalide. Utilisez monthly ou yearly.',
      );
    }

    if (currency.trim().isEmpty) {
      throw BillingServiceException('La devise est obligatoire.');
    }

    try {
      return await _repository.previewPlanChange(
        subscriptionId: subscriptionId,
        newPlanId: newPlanId,
        billingPeriod: billingPeriod,
        currency: currency.toUpperCase(),
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de calculer le changement de plan.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> changeSubscriptionPlan({
    required String subscriptionId,
    required String newPlanId,
    required String billingPeriod,
    required String currency,
  }) async {
    _validateId(subscriptionId, 'subscriptionId');
    _validateId(newPlanId, 'newPlanId');

    try {
      return await _repository.changeSubscriptionPlan(
        subscriptionId: subscriptionId,
        newPlanId: newPlanId,
        billingPeriod: billingPeriod,
        currency: currency.toUpperCase(),
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de changer le plan.',
        cause: e,
      );
    }
  }

  Future<void> cancelSubscription({
    required String subscriptionId,
    required String reason,
    bool immediately = false,
  }) async {
    _validateId(subscriptionId, 'subscriptionId');

    if (reason.trim().isEmpty) {
      throw BillingServiceException(
        'Une raison d’annulation est obligatoire.',
      );
    }

    try {
      await _repository.cancelSubscription(
        subscriptionId: subscriptionId,
        reason: reason.trim(),
        immediately: immediately,
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible d’annuler l’abonnement.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // FACTURES
  // -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getInvoices(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getInvoices(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les factures.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getInvoice(String invoiceId) async {
    _validateId(invoiceId, 'invoiceId');

    try {
      return await _repository.getInvoiceById(invoiceId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de récupérer cette facture.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> previewInvoice({
    required String accountId,
    required String planId,
    required String currency,
    required String billingPeriod,
  }) async {
    _validateId(accountId, 'accountId');
    _validateId(planId, 'planId');

    try {
      return await _repository.previewInvoice(
        accountId: accountId,
        planId: planId,
        currency: currency.toUpperCase(),
        billingPeriod: billingPeriod,
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de préparer l’aperçu de la facture.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // UTILISATION & QUOTAS
  // -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getUsagePeriods(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getUsagePeriods(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les périodes d’utilisation.',
        cause: e,
      );
    }
  }

  Future<List<Map<String, dynamic>>> getEntitlements(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getEntitlements(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les droits du compte.',
        cause: e,
      );
    }
  }

  Future<bool> canUseFeature({
    required String accountId,
    required String featureCode,
  }) async {
    _validateId(accountId, 'accountId');

    if (featureCode.trim().isEmpty) {
      throw BillingServiceException(
        'Le code de fonctionnalité est obligatoire.',
      );
    }

    try {
      return await _repository.checkEntitlement(
        accountId: accountId,
        featureCode: featureCode.trim(),
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de vérifier cette fonctionnalité.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // CRÉDITS DE FACTURATION
  // -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getCredits(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getCredits(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les crédits.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // NOTIFICATIONS
  // -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getNotifications(
    String accountId, {
    bool unreadOnly = false,
  }) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getNotifications(
        accountId,
        unreadOnly: unreadOnly,
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger les notifications.',
        cause: e,
      );
    }
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    _validateId(notificationId, 'notificationId');

    try {
      await _repository.markNotificationAsRead(notificationId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de marquer la notification comme lue.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // PERMISSIONS
  // -------------------------------------------------------------

  Future<bool> canManageBilling({
    required String companyId,
    required String userId,
  }) async {
    _validateId(companyId, 'companyId');
    _validateId(userId, 'userId');

    try {
      return await _repository.checkBillingPermission(
        companyId: companyId,
        userId: userId,
        permission: 'billing.manage',
      );
    } catch (e) {
      throw BillingServiceException(
        'Impossible de vérifier les permissions de facturation.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // TABLEAU DE BORD
  // -------------------------------------------------------------

  Future<Map<String, dynamic>> getDashboard(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getBillingDashboard(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de charger le tableau de bord de facturation.',
        cause: e,
      );
    }
  }

  Future<Map<String, dynamic>?> getBillingSummary(
    String accountId,
  ) async {
    _validateId(accountId, 'accountId');

    try {
      return await _repository.getBillingSummary(accountId);
    } catch (e) {
      throw BillingServiceException(
        'Impossible de générer le résumé de facturation.',
        cause: e,
      );
    }
  }

  // -------------------------------------------------------------
  // VALIDATION
  // -------------------------------------------------------------

  void _validateId(String value, String field) {
    if (value.trim().isEmpty) {
      throw BillingServiceException(
        'Le champ $field est obligatoire.',
      );
    }
  }
}

/// Erreur métier du service Billing.
class BillingServiceException implements Exception {
  final String message;
  final Object? cause;

  const BillingServiceException(
    this.message, {
    this.cause,
  });

  @override
  String toString() {
    if (cause == null) return message;
    return '$message Cause: $cause';
  }
}
