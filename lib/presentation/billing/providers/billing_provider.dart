// lib/presentation/billing/providers/billing_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/billing_models.dart';
import '../models/subscription_model.dart';
import '../repositories/billing_repository.dart';

/// Accès au repository Billing.
final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return BillingRepository();
});

/// État global du module Billing.
class BillingState {
  final bool isLoading;
  final String? errorMessage;

  final List<Map<String, dynamic>> plans;
  final SubscriptionModel? subscription;

  const BillingState({
    this.isLoading = false,
    this.errorMessage,
    this.plans = const [],
    this.subscription,
  });

  BillingState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<Map<String, dynamic>>? plans,
    SubscriptionModel? subscription,
    bool clearSubscription = false,
  }) {
    return BillingState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      plans: plans ?? this.plans,
      subscription: clearSubscription
          ? null
          : subscription ?? this.subscription,
    );
  }
}

/// Contrôleur de l'état Billing.
class BillingNotifier extends AsyncNotifier<BillingState> {
  late BillingRepository _repository;

  @override
  Future<BillingState> build() async {
    _repository = ref.watch(billingRepositoryProvider);

    return const BillingState();
  }

  /// Charge les informations de facturation.
  Future<void> loadBilling() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final plans = await _repository.getPlans();
      final subscription = await _repository.getCurrentSubscription();

      return BillingState(
        plans: plans,
        subscription: subscription,
      );
    });
  }

  /// Actualise uniquement les plans.
  Future<void> refreshPlans() async {
    final current = state.valueOrNull ?? const BillingState();

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final plans = await _repository.getPlans();

      return current.copyWith(
        plans: plans,
        isLoading: false,
      );
    });
  }

  /// Actualise l'abonnement actif.
  Future<void> refreshSubscription() async {
    final current = state.valueOrNull ?? const BillingState();

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      final subscription = await _repository.getCurrentSubscription();

      return current.copyWith(
        subscription: subscription,
        clearSubscription: subscription == null,
        isLoading: false,
      );
    });
  }
}

/// Provider principal du module.
final billingProvider =
    AsyncNotifierProvider<BillingNotifier, BillingState>(
  BillingNotifier.new,
);
