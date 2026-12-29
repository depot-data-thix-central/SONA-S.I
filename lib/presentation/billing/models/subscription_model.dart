
/// ============================================================
/// SONA S.I — BILLING CORE
/// File: lib/presentation/billing/models/subscription_model.dart
/// Version: 1.0.0
///
/// Subscription lifecycle and billing period models.
///
/// Responsibilities:
/// - Subscription lifecycle.
/// - Monthly and yearly billing.
/// - Manual renewal.
/// - Grace period.
/// - Cancellation.
/// - Plan changes.
/// - Proration preview.
/// - Subscription state validation.
///
/// IMPORTANT:
/// Client-side calculations are previews only.
/// Final subscription transitions and financial calculations
/// must be validated by the backend.
/// ============================================================

import 'billing_core.dart';
import 'models/billing_models.dart';

// ============================================================
// 1. SUBSCRIPTION CHANGE TYPE
// ============================================================

abstract final class SubscriptionChangeType {
  static const String upgrade = 'upgrade';
  static const String downgrade = 'downgrade';
  static const String sameLevel = 'same_level';
  static const String newSubscription = 'new_subscription';
  static const String renewal = 'renewal';
}

// ============================================================
// 2. CANCELLATION TYPE
// ============================================================

abstract final class SubscriptionCancellationType {
  static const String immediate = 'immediate';
  static const String atPeriodEnd = 'at_period_end';
}

// ============================================================
// 3. SUBSCRIPTION MODEL
// ============================================================

class SubscriptionModel {
  final String id;
  final String billingAccountId;
  final String planId;
  final String planCode;
  final String status;
  final String currency;
  final String billingInterval;

  final int amountMinor;
  final int? discountAmountMinor;

  final DateTime? startedAt;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? nextBillingDate;
  final DateTime? trialEndsAt;
  final DateTime? gracePeriodEndsAt;
  final DateTime? cancelledAt;
  final DateTime? endedAt;

  final bool cancelAtPeriodEnd;
  final bool manualRenewal;
  final bool isTrial;

  final String? previousSubscriptionId;
  final String? cancellationReason;

  final Map<String, dynamic> metadata;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SubscriptionModel({
    required this.id,
    required this.billingAccountId,
    required this.planId,
    required this.planCode,
    required this.status,
    required this.currency,
    required this.billingInterval,
    required this.amountMinor,
    this.discountAmountMinor,
    this.startedAt,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.nextBillingDate,
    this.trialEndsAt,
    this.gracePeriodEndsAt,
    this.cancelledAt,
    this.endedAt,
    this.cancelAtPeriodEnd = false,
    this.manualRenewal = true,
    this.isTrial = false,
    this.previousSubscriptionId,
    this.cancellationReason,
    this.metadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  // ----------------------------------------------------------
  // JSON DESERIALIZATION
  // ----------------------------------------------------------

  factory SubscriptionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SubscriptionModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      planId: BillingModelParser.string(json, 'plan_id'),
      planCode: BillingModelParser.string(
        json,
        'plan_code',
      ).toUpperCase(),
      status: BillingModelParser.string(
        json,
        'status',
        defaultValue: SubscriptionStatus.pending,
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      billingInterval: BillingModelParser.string(
        json,
        'billing_interval',
        defaultValue: BillingInterval.monthly,
      ),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      discountAmountMinor: json['discount_amount_minor'] == null
          ? null
          : BillingModelParser.integer(
              json,
              'discount_amount_minor',
            ),
      startedAt: BillingModelParser.dateTime(json, 'started_at'),
      currentPeriodStart: BillingModelParser.dateTime(
        json,
        'current_period_start',
      ),
      currentPeriodEnd: BillingModelParser.dateTime(
        json,
        'current_period_end',
      ),
      nextBillingDate: BillingModelParser.dateTime(
        json,
        'next_billing_date',
      ),
      trialEndsAt: BillingModelParser.dateTime(
        json,
        'trial_ends_at',
      ),
      gracePeriodEndsAt: BillingModelParser.dateTime(
        json,
        'grace_period_ends_at',
      ),
      cancelledAt: BillingModelParser.dateTime(
        json,
        'cancelled_at',
      ),
      endedAt: BillingModelParser.dateTime(json, 'ended_at'),
      cancelAtPeriodEnd: BillingModelParser.boolean(
        json,
        'cancel_at_period_end',
      ),
      manualRenewal: BillingModelParser.boolean(
        json,
        'manual_renewal',
        defaultValue: true,
      ),
      isTrial: BillingModelParser.boolean(json, 'is_trial'),
      previousSubscriptionId: BillingModelParser.nullableString(
        json,
        'previous_subscription_id',
      ),
      cancellationReason: BillingModelParser.nullableString(
        json,
        'cancellation_reason',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
    );
  }

  // ----------------------------------------------------------
  // JSON SERIALIZATION
  // ----------------------------------------------------------

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'plan_id': planId,
      'plan_code': planCode,
      'status': status,
      'currency': currency,
      'billing_interval': billingInterval,
      'amount_minor': amountMinor,
      'discount_amount_minor': discountAmountMinor,
      'started_at': startedAt?.toUtc().toIso8601String(),
      'current_period_start':
          currentPeriodStart?.toUtc().toIso8601String(),
      'current_period_end':
          currentPeriodEnd?.toUtc().toIso8601String(),
      'next_billing_date':
          nextBillingDate?.toUtc().toIso8601String(),
      'trial_ends_at': trialEndsAt?.toUtc().toIso8601String(),
      'grace_period_ends_at':
          gracePeriodEndsAt?.toUtc().toIso8601String(),
      'cancelled_at': cancelledAt?.toUtc().toIso8601String(),
      'ended_at': endedAt?.toUtc().toIso8601String(),
      'cancel_at_period_end': cancelAtPeriodEnd,
      'manual_renewal': manualRenewal,
      'is_trial': isTrial,
      'previous_subscription_id': previousSubscriptionId,
      'cancellation_reason': cancellationReason,
      'metadata': metadata,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  // ----------------------------------------------------------
  // COPY WITH
  // ----------------------------------------------------------

  SubscriptionModel copyWith({
    String? id,
    String? billingAccountId,
    String? planId,
    String? planCode,
    String? status,
    String? currency,
    String? billingInterval,
    int? amountMinor,
    int? discountAmountMinor,
    DateTime? startedAt,
    DateTime? currentPeriodStart,
    DateTime? currentPeriodEnd,
    DateTime? nextBillingDate,
    DateTime? trialEndsAt,
    DateTime? gracePeriodEndsAt,
    DateTime? cancelledAt,
    DateTime? endedAt,
    bool? cancelAtPeriodEnd,
    bool? manualRenewal,
    bool? isTrial,
    String? previousSubscriptionId,
    String? cancellationReason,
    Map<String, dynamic>? metadata,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SubscriptionModel(
      id: id ?? this.id,
      billingAccountId: billingAccountId ?? this.billingAccountId,
      planId: planId ?? this.planId,
      planCode: planCode ?? this.planCode,
      status: status ?? this.status,
      currency: currency ?? this.currency,
      billingInterval: billingInterval ?? this.billingInterval,
      amountMinor: amountMinor ?? this.amountMinor,
      discountAmountMinor:
          discountAmountMinor ?? this.discountAmountMinor,
      startedAt: startedAt ?? this.startedAt,
      currentPeriodStart:
          currentPeriodStart ?? this.currentPeriodStart,
      currentPeriodEnd: currentPeriodEnd ?? this.currentPeriodEnd,
      nextBillingDate: nextBillingDate ?? this.nextBillingDate,
      trialEndsAt: trialEndsAt ?? this.trialEndsAt,
      gracePeriodEndsAt:
          gracePeriodEndsAt ?? this.gracePeriodEndsAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      endedAt: endedAt ?? this.endedAt,
      cancelAtPeriodEnd:
          cancelAtPeriodEnd ?? this.cancelAtPeriodEnd,
      manualRenewal: manualRenewal ?? this.manualRenewal,
      isTrial: isTrial ?? this.isTrial,
      previousSubscriptionId:
          previousSubscriptionId ?? this.previousSubscriptionId,
      cancellationReason:
          cancellationReason ?? this.cancellationReason,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ----------------------------------------------------------
  // VALIDATION
  // ----------------------------------------------------------

  bool get isValid {
    return id.trim().isNotEmpty &&
        billingAccountId.trim().isNotEmpty &&
        planId.trim().isNotEmpty &&
        BillingPlan.isValid(planCode) &&
        SubscriptionStatus.isValid(status) &&
        BillingCurrency.isSupported(currency) &&
        BillingInterval.isValid(billingInterval) &&
        amountMinor >= 0 &&
        (discountAmountMinor == null ||
            discountAmountMinor! >= 0);
  }

  // ----------------------------------------------------------
  // STATUS HELPERS
  // ----------------------------------------------------------

  bool get isActive => status == SubscriptionStatus.active;

  bool get isPending => status == SubscriptionStatus.pending;

  bool get isTrialing => status == SubscriptionStatus.trialing;

  bool get isPastDue => status == SubscriptionStatus.pastDue;

  bool get isInGracePeriod =>
      status == SubscriptionStatus.gracePeriod;

  bool get isSuspended => status == SubscriptionStatus.suspended;

  bool get isCancelled => status == SubscriptionStatus.cancelled;

  bool get isExpired => status == SubscriptionStatus.expired;

  bool get isUnpaid => status == SubscriptionStatus.unpaid;

  bool get hasPaidAccess => SubscriptionStatus.hasPaidAccess(status);

  bool get isFreePlan => planCode == BillingPlan.free;

  bool get isEnterprisePlan => planCode == BillingPlan.enterprise;

  bool get requiresManualRenewal => manualRenewal;

  // ----------------------------------------------------------
  // DATE HELPERS
  // ----------------------------------------------------------

  bool isPeriodActiveAt(DateTime date) {
    if (currentPeriodStart == null || currentPeriodEnd == null) {
      return false;
    }

    final utcDate = date.toUtc();

    return !utcDate.isBefore(currentPeriodStart!.toUtc()) &&
        utcDate.isBefore(currentPeriodEnd!.toUtc());
  }

  bool isGracePeriodActiveAt(DateTime date) {
    if (gracePeriodEndsAt == null) return false;

    if (!hasPaidAccess) return false;

    return date.toUtc().isBefore(gracePeriodEndsAt!.toUtc());
  }

  bool get renewalIsDue {
    if (nextBillingDate == null) return false;

    return !DateTime.now().toUtc().isBefore(
      nextBillingDate!.toUtc(),
    );
  }

  Duration? get remainingPeriod {
    if (currentPeriodEnd == null) return null;

    final remaining = currentPeriodEnd!.toUtc().difference(
      DateTime.now().toUtc(),
    );

    return remaining.isNegative ? Duration.zero : remaining;
  }

  int get remainingDays {
    return remainingPeriod?.inDays ?? 0;
  }

  bool get canRenew {
    return manualRenewal &&
        (isActive ||
            isPastDue ||
            isInGracePeriod ||
            isExpired);
  }

  bool get canCancel {
    return isActive ||
        isTrialing ||
        isPastDue ||
        isInGracePeriod;
  }
}

// ============================================================
// 4. SUBSCRIPTION PERIOD MODEL
// ============================================================

class SubscriptionPeriodModel {
  final DateTime start;
  final DateTime end;
  final String interval;

  const SubscriptionPeriodModel({
    required this.start,
    required this.end,
    required this.interval,
  });

  factory SubscriptionPeriodModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final start = BillingModelParser.dateTime(json, 'start');
    final end = BillingModelParser.dateTime(json, 'end');

    if (start == null || end == null) {
      throw const BillingException(
        code: 'INVALID_SUBSCRIPTION_PERIOD',
        message: 'Subscription period dates are required.',
      );
    }

    return SubscriptionPeriodModel(
      start: start,
      end: end,
      interval: BillingModelParser.string(
        json,
        'interval',
        defaultValue: BillingInterval.monthly,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'start': start.toUtc().toIso8601String(),
      'end': end.toUtc().toIso8601String(),
      'interval': interval,
    };
  }

  Duration get duration => end.difference(start);

  bool get isValid {
    return BillingInterval.isValid(interval) &&
        end.isAfter(start);
  }

  bool contains(DateTime date) {
    final value = date.toUtc();

    return !value.isBefore(start.toUtc()) &&
        value.isBefore(end.toUtc());
  }

  int remainingDaysAt(DateTime date) {
    final difference = end.toUtc().difference(date.toUtc());

    return difference.isNegative ? 0 : difference.inDays;
  }
}

// ============================================================
// 5. SUBSCRIPTION RENEWAL PREVIEW
// ============================================================

class SubscriptionRenewalPreview {
  final String subscriptionId;
  final String planCode;
  final String currency;
  final int amountMinor;
  final DateTime currentPeriodEnd;
  final DateTime proposedPeriodEnd;
  final bool requiresPayment;
  final bool manualRenewal;

  const SubscriptionRenewalPreview({
    required this.subscriptionId,
    required this.planCode,
    required this.currency,
    required this.amountMinor,
    required this.currentPeriodEnd,
    required this.proposedPeriodEnd,
    this.requiresPayment = true,
    this.manualRenewal = true,
  });

  Map<String, dynamic> toJson() {
    return {
      'subscription_id': subscriptionId,
      'plan_code': planCode,
      'currency': currency,
      'amount_minor': amountMinor,
      'current_period_end':
          currentPeriodEnd.toUtc().toIso8601String(),
      'proposed_period_end':
          proposedPeriodEnd.toUtc().toIso8601String(),
      'requires_payment': requiresPayment,
      'manual_renewal': manualRenewal,
    };
  }

  bool get isValid {
    return subscriptionId.isNotEmpty &&
        BillingPlan.isValid(planCode) &&
        BillingCurrency.isSupported(currency) &&
        amountMinor >= 0 &&
        proposedPeriodEnd.isAfter(currentPeriodEnd);
  }
}

// ============================================================
// 6. SUBSCRIPTION CANCELLATION REQUEST
// ============================================================

class SubscriptionCancellationRequest {
  final String subscriptionId;
  final String cancellationType;
  final String? reason;
  final String? feedback;
  final DateTime requestedAt;

  const SubscriptionCancellationRequest({
    required this.subscriptionId,
    required this.cancellationType,
    this.reason,
    this.feedback,
    required this.requestedAt,
  });

  bool get isValid {
    return subscriptionId.trim().isNotEmpty &&
        [
          SubscriptionCancellationType.immediate,
          SubscriptionCancellationType.atPeriodEnd,
        ].contains(cancellationType);
  }

  Map<String, dynamic> toJson() {
    return {
      'subscription_id': subscriptionId,
      'cancellation_type': cancellationType,
      'reason': reason,
      'feedback': feedback,
      'requested_at': requestedAt.toUtc().toIso8601String(),
    };
  }
}

// ============================================================
// 7. SUBSCRIPTION CHANGE REQUEST
// ============================================================

class SubscriptionChangeRequest {
  final String subscriptionId;
  final String targetPlanId;
  final String targetPlanCode;
  final String targetCurrency;
  final String targetInterval;
  final String changeType;
  final DateTime requestedAt;

  const SubscriptionChangeRequest({
    required this.subscriptionId,
    required this.targetPlanId,
    required this.targetPlanCode,
    required this.targetCurrency,
    required this.targetInterval,
    required this.changeType,
    required this.requestedAt,
  });

  bool get isValid {
    return subscriptionId.trim().isNotEmpty &&
        targetPlanId.trim().isNotEmpty &&
        BillingPlan.isValid(targetPlanCode) &&
        BillingCurrency.isSupported(targetCurrency) &&
        BillingInterval.isValid(targetInterval) &&
        [
          SubscriptionChangeType.upgrade,
          SubscriptionChangeType.downgrade,
          SubscriptionChangeType.sameLevel,
          SubscriptionChangeType.renewal,
          SubscriptionChangeType.newSubscription,
        ].contains(changeType);
  }

  Map<String, dynamic> toJson() {
    return {
      'subscription_id': subscriptionId,
      'target_plan_id': targetPlanId,
      'target_plan_code': targetPlanCode,
      'target_currency': targetCurrency,
      'target_interval': targetInterval,
      'change_type': changeType,
      'requested_at': requestedAt.toUtc().toIso8601String(),
    };
  }
}

// ============================================================
// 8. SUBSCRIPTION PRORATION PREVIEW
// ============================================================

class SubscriptionProrationPreview {
  final String currency;
  final int unusedCreditMinor;
  final int newPlanCostMinor;
  final int amountDueMinor;
  final int creditBalanceMinor;
  final int remainingDays;
  final int totalPeriodDays;
  final DateTime calculatedAt;

  const SubscriptionProrationPreview({
    required this.currency,
    required this.unusedCreditMinor,
    required this.newPlanCostMinor,
    required this.amountDueMinor,
    required this.creditBalanceMinor,
    required this.remainingDays,
    required this.totalPeriodDays,
    required this.calculatedAt,
  });

  factory SubscriptionProrationPreview.calculate({
    required int currentPlanAmountMinor,
    required int newPlanAmountMinor,
    required int remainingDays,
    required int totalPeriodDays,
    required String currency,
    int existingCreditMinor = 0,
  }) {
    if (currentPlanAmountMinor < 0 ||
        newPlanAmountMinor < 0 ||
        existingCreditMinor < 0 ||
        totalPeriodDays <= 0 ||
        remainingDays < 0 ||
        remainingDays > totalPeriodDays ||
        !BillingCurrency.isSupported(currency)) {
      throw const BillingException(
        code: 'INVALID_PRORATION_INPUT',
        message: 'Invalid values for proration calculation.',
      );
    }

    final unusedCredit = (
      currentPlanAmountMinor *
      remainingDays /
      totalPeriodDays
    ).round();

    final newPlanCost = (
      newPlanAmountMinor *
      remainingDays /
      totalPeriodDays
    ).round();

    final totalCredit = unusedCredit + existingCreditMinor;

    final due = (newPlanCost - totalCredit).clamp(
      0,
      newPlanCost,
    );

    final remainingCredit = (totalCredit - newPlanCost).clamp(
      0,
      totalCredit,
    );

    return SubscriptionProrationPreview(
      currency: currency.toUpperCase(),
      unusedCreditMinor: unusedCredit,
      newPlanCostMinor: newPlanCost,
      amountDueMinor: due,
      creditBalanceMinor: remainingCredit,
      remainingDays: remainingDays,
      totalPeriodDays: totalPeriodDays,
      calculatedAt: DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'currency': currency,
      'unused_credit_minor': unusedCreditMinor,
      'new_plan_cost_minor': newPlanCostMinor,
      'amount_due_minor': amountDueMinor,
      'credit_balance_minor': creditBalanceMinor,
      'remaining_days': remainingDays,
      'total_period_days': totalPeriodDays,
      'calculated_at': calculatedAt.toUtc().toIso8601String(),
    };
  }

  bool get requiresPayment => amountDueMinor > 0;

  bool get generatesCredit => creditBalanceMinor > 0;

  bool get isValid {
    return BillingCurrency.isSupported(currency) &&
        unusedCreditMinor >= 0 &&
        newPlanCostMinor >= 0 &&
        amountDueMinor >= 0 &&
        creditBalanceMinor >= 0 &&
        remainingDays >= 0 &&
        totalPeriodDays > 0;
  }
}

// ============================================================
// 9. SUBSCRIPTION STATE TRANSITION
// ============================================================

class SubscriptionStateTransition {
  final String fromStatus;
  final String toStatus;
  final String reason;
  final DateTime occurredAt;
  final Map<String, dynamic> metadata;

  const SubscriptionStateTransition({
    required this.fromStatus,
    required this.toStatus,
    required this.reason,
    required this.occurredAt,
    this.metadata = const {},
  });

  bool get isValid {
    return SubscriptionStatus.isValid(fromStatus) &&
        SubscriptionStatus.isValid(toStatus) &&
        fromStatus != toStatus &&
        reason.trim().isNotEmpty;
  }

  Map<String, dynamic> toJson() {
    return {
      'from_status': fromStatus,
      'to_status': toStatus,
      'reason': reason,
      'occurred_at': occurredAt.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }
}

// ============================================================
// 10. SUBSCRIPTION LIFECYCLE POLICY
// ============================================================

abstract final class SubscriptionLifecyclePolicy {
  static const int gracePeriodDays = BillingConfig.gracePeriodDays;

  static DateTime calculateGracePeriodEnd(DateTime dueDate) {
    return dueDate.toUtc().add(
      const Duration(days: gracePeriodDays),
    );
  }

  static String evaluateStatus({
    required String currentStatus,
    required DateTime now,
    DateTime? periodEnd,
    DateTime? gracePeriodEnd,
    bool paymentConfirmed = false,
  }) {
    if (!SubscriptionStatus.isValid(currentStatus)) {
      throw const BillingException(
        code: 'INVALID_SUBSCRIPTION_STATUS',
        message: 'Unknown subscription status.',
      );
    }

    if (paymentConfirmed) {
      return SubscriptionStatus.active;
    }

    final utcNow = now.toUtc();

    if (currentStatus == SubscriptionStatus.cancelled ||
        currentStatus == SubscriptionStatus.expired ||
        currentStatus == SubscriptionStatus.suspended) {
      return currentStatus;
    }

    if (gracePeriodEnd != null &&
        !utcNow.isBefore(gracePeriodEnd.toUtc())) {
      return SubscriptionStatus.suspended;
    }

    if (gracePeriodEnd != null &&
        utcNow.isBefore(gracePeriodEnd.toUtc())) {
      return SubscriptionStatus.gracePeriod;
    }

    if (periodEnd != null &&
        !utcNow.isBefore(periodEnd.toUtc())) {
      return SubscriptionStatus.pastDue;
    }

    return currentStatus;
  }
}
