// lib/presentation/billing/repositories/billing_repository.dart

import '../models/billing_models.dart';
import '../models/subscription_model.dart';

class BillingRepository {
  BillingRepository();

  /// Récupère les plans disponibles.
  Future<List<Map<String, dynamic>>> getPlans() async {
    // La source de données sera connectée ultérieurement.
    return const [];
  }

  /// Récupère l'abonnement actuel de l'entreprise.
  Future<SubscriptionModel?> getCurrentSubscription() async {
    // La source de données sera connectée ultérieurement.
    return null;
  }

  /// Récupère l'historique des abonnements.
  Future<List<SubscriptionModel>> getSubscriptionHistory() async {
    return const [];
  }

  /// Récupère les informations d'un plan.
  Future<Map<String, dynamic>?> getPlanById(String planId) async {
    if (planId.trim().isEmpty) {
      throw ArgumentError('planId ne peut pas être vide.');
    }

    return null;
  }

  /// Vérifie si un abonnement existe.
  Future<bool> hasActiveSubscription() async {
    final subscription = await getCurrentSubscription();
    return subscription != null;
  }

  /// Réinitialise les données locales du repository.
  void clearLocalCache() {
    // Réservé à la future gestion du cache.
  }
}
