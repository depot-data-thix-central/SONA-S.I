// lib/presentation/billing/models/billing_credit_model.dart

import '../billing_core.dart';
import 'billing_models.dart';

/// Statuts d'un crédit de facturation.
enum BillingCreditStatus {
  pending,
  available,
  partiallyUsed,
  exhausted,
  expired,
  cancelled;

  bool get isUsable =>
      this == available || this == partiallyUsed;

  bool get isFinal =>
      this == exhausted || this == expired || this == cancelled;
}

/// Origine du crédit.
class BillingCreditSource {
  static const String paymentAdjustment = 'payment_adjustment';
  static const String invoiceRefund = 'invoice_refund';
  static const String subscriptionProration = 'subscription_proration';
  static const String promotional = 'promotional';
  static const String manualAdjustment = 'manual_adjustment';
  static const String compensation = 'compensation';
}

/// Destination autorisée d'un crédit.
class BillingCreditRestriction {
  static const String any = 'any';
  static const String subscription = 'subscription';
  static const String invoice = 'invoice';
  static const String specificPlan = 'specific_plan';
}

/// Crédit disponible sur un compte de facturation.
class BillingCreditModel {
  final String id;
  final String billingAccountId;
  final String? companyId;

  final String reference;
  final String source;
  final String? description;

  final BillingCurrency currency;

  /// Montant initial en unité monétaire mineure.
  final int originalAmount;

  /// Montant déjà consommé.
  final int usedAmount;

  /// Montant annulé ou expiré.
  final int cancelledAmount;

  final BillingCreditStatus status;

  final String restriction;
  final String? restrictedPlanId;
  final String? restrictedInvoiceId;

  final DateTime? expiresAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  final String? createdBy;
  final Map<String, dynamic> metadata;

  const BillingCreditModel({
    required this.id,
    required this.billingAccountId,
    this.companyId,
    required this.reference,
    required this.source,
    this.description,
    required this.currency,
    required this.originalAmount,
    this.usedAmount = 0,
    this.cancelledAmount = 0,
    required this.status,
    this.restriction = BillingCreditRestriction.any,
    this.restrictedPlanId,
    this.restrictedInvoiceId,
    this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
    this.metadata = const {},
  });

  int get remainingAmount {
    final remaining = originalAmount - usedAmount - cancelledAmount;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isExpired {
    if (expiresAt == null) return false;
    return !expiresAt!.isAfter(DateTime.now());
  }

  bool get isAvailable {
    return status.isUsable &&
        remainingAmount > 0 &&
        !isExpired;
  }

  bool canApplyTo({
    required String targetType,
    String? planId,
    String? invoiceId,
  }) {
    if (!isAvailable) return false;

    switch (restriction) {
      case BillingCreditRestriction.any:
        return true;

      case BillingCreditRestriction.subscription:
        return targetType == BillingCreditRestriction.subscription;

      case BillingCreditRestriction.invoice:
        return targetType == BillingCreditRestriction.invoice;

      case BillingCreditRestriction.specificPlan:
        return targetType == BillingCreditRestriction.subscription &&
            restrictedPlanId != null &&
            restrictedPlanId == planId;

      default:
        return false;
    }
  }

  factory BillingCreditModel.fromJson(Map<String, dynamic> json) {
    return BillingCreditModel(
      id: BillingModelParser.string(json['id']),
      billingAccountId:
          BillingModelParser.string(json['billing_account_id']),
      companyId: BillingModelParser.nullableString(json['company_id']),
      reference: BillingModelParser.string(json['reference']),
      source: BillingModelParser.string(json['source']),
      description: BillingModelParser.nullableString(json['description']),
      currency: BillingCurrency.values.firstWhere(
        (value) => value.name == json['currency'],
        orElse: () => BillingCurrency.usd,
      ),
      originalAmount:
          BillingModelParser.integer(json['original_amount']),
      usedAmount: BillingModelParser.integer(json['used_amount']),
      cancelledAmount:
          BillingModelParser.integer(json['cancelled_amount']),
      status: BillingCreditStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => BillingCreditStatus.pending,
      ),
      restriction: BillingModelParser.string(
        json['restriction'],
        fallback: BillingCreditRestriction.any,
      ),
      restrictedPlanId:
          BillingModelParser.nullableString(json['restricted_plan_id']),
      restrictedInvoiceId:
          BillingModelParser.nullableString(json['restricted_invoice_id']),
      expiresAt: BillingModelParser.dateTime(json['expires_at']),
      createdAt: BillingModelParser.dateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: BillingModelParser.dateTime(json['updated_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      createdBy: BillingModelParser.nullableString(json['created_by']),
      metadata: BillingModelParser.object(json['metadata']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'company_id': companyId,
      'reference': reference,
      'source': source,
      'description': description,
      'currency': currency.name,
      'original_amount': originalAmount,
      'used_amount': usedAmount,
      'cancelled_amount': cancelledAmount,
      'status': status.name,
      'restriction': restriction,
      'restricted_plan_id': restrictedPlanId,
      'restricted_invoice_id': restrictedInvoiceId,
      'expires_at': expiresAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'created_by': createdBy,
      'metadata': metadata,
    };
  }
}

/// Écriture individuelle dans le registre des crédits.
class BillingCreditLedgerEntryModel {
  final String id;
  final String billingAccountId;
  final String creditId;

  /// credit_added, credit_used, credit_cancelled, credit_expired.
  final String operation;

  /// Montant en unité monétaire mineure.
  final int amount;

  final BillingCurrency currency;

  final String? referenceType;
  final String? referenceId;
  final String? description;

  /// Solde du crédit après cette écriture.
  final int balanceAfter;

  final DateTime createdAt;
  final String? createdBy;

  final Map<String, dynamic> metadata;

  const BillingCreditLedgerEntryModel({
    required this.id,
    required this.billingAccountId,
    required this.creditId,
    required this.operation,
    required this.amount,
    required this.currency,
    required this.balanceAfter,
    this.referenceType,
    this.referenceId,
    this.description,
    required this.createdAt,
    this.createdBy,
    this.metadata = const {},
  });

  factory BillingCreditLedgerEntryModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingCreditLedgerEntryModel(
      id: BillingModelParser.string(json['id']),
      billingAccountId:
          BillingModelParser.string(json['billing_account_id']),
      creditId: BillingModelParser.string(json['credit_id']),
      operation: BillingModelParser.string(json['operation']),
      amount: BillingModelParser.integer(json['amount']),
      currency: BillingCurrency.values.firstWhere(
        (value) => value.name == json['currency'],
        orElse: () => BillingCurrency.usd,
      ),
      referenceType:
          BillingModelParser.nullableString(json['reference_type']),
      referenceId:
          BillingModelParser.nullableString(json['reference_id']),
      description: BillingModelParser.nullableString(json['description']),
      balanceAfter: BillingModelParser.integer(json['balance_after']),
      createdAt: BillingModelParser.dateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      createdBy: BillingModelParser.nullableString(json['created_by']),
      metadata: BillingModelParser.object(json['metadata']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'credit_id': creditId,
      'operation': operation,
      'amount': amount,
      'currency': currency.name,
      'reference_type': referenceType,
      'reference_id': referenceId,
      'description': description,
      'balance_after': balanceAfter,
      'created_at': createdAt.toIso8601String(),
      'created_by': createdBy,
      'metadata': metadata,
    };
  }
}

/// Aperçu du solde de crédits d'un compte.
class BillingCreditBalanceModel {
  final String billingAccountId;
  final BillingCurrency currency;

  final int totalAvailable;
  final int totalPending;
  final int totalUsed;
  final int totalExpired;

  final int numberOfCredits;
  final DateTime calculatedAt;

  const BillingCreditBalanceModel({
    required this.billingAccountId,
    required this.currency,
    required this.totalAvailable,
    required this.totalPending,
    required this.totalUsed,
    required this.totalExpired,
    required this.numberOfCredits,
    required this.calculatedAt,
  });

  factory BillingCreditBalanceModel.calculate({
    required String billingAccountId,
    required BillingCurrency currency,
    required List<BillingCreditModel> credits,
  }) {
    var available = 0;
    var pending = 0;
    var used = 0;
    var expired = 0;

    final matchingCredits = credits.where(
      (credit) => credit.billingAccountId == billingAccountId &&
          credit.currency == currency,
    );

    for (final credit in matchingCredits) {
      if (credit.isExpired || credit.status == BillingCreditStatus.expired) {
        expired += credit.remainingAmount;
        continue;
      }

      switch (credit.status) {
        case BillingCreditStatus.available:
        case BillingCreditStatus.partiallyUsed:
          available += credit.remainingAmount;
          used += credit.usedAmount;
          break;

        case BillingCreditStatus.pending:
          pending += credit.remainingAmount;
          break;

        case BillingCreditStatus.exhausted:
          used += credit.usedAmount;
          break;

        case BillingCreditStatus.expired:
          expired += credit.remainingAmount;
          break;

        case BillingCreditStatus.cancelled:
          break;
      }
    }

    return BillingCreditBalanceModel(
      billingAccountId: billingAccountId,
      currency: currency,
      totalAvailable: available,
      totalPending: pending,
      totalUsed: used,
      totalExpired: expired,
      numberOfCredits: matchingCredits.length,
      calculatedAt: DateTime.now(),
    );
  }
}

/// Résultat indicatif d'une application de crédit.
class BillingCreditApplicationPreview {
  final int requestedAmount;
  final int applicableAmount;
  final int remainingToPay;
  final int remainingCredit;

  final BillingCurrency currency;
  final bool isFullyCovered;

  const BillingCreditApplicationPreview({
    required this.requestedAmount,
    required this.applicableAmount,
    required this.remainingToPay,
    required this.remainingCredit,
    required this.currency,
  }) : isFullyCovered = remainingToPay == 0;

  factory BillingCreditApplicationPreview.calculate({
    required int amountDue,
    required BillingCreditModel credit,
    required BillingCurrency currency,
  }) {
    if (amountDue < 0) {
      throw ArgumentError.value(amountDue, 'amountDue');
    }

    if (currency != credit.currency) {
      throw ArgumentError('La devise du crédit ne correspond pas.');
    }

    if (!credit.isAvailable) {
      return BillingCreditApplicationPreview(
        requestedAmount: amountDue,
        applicableAmount: 0,
        remainingToPay: amountDue,
        remainingCredit: credit.remainingAmount,
        currency: currency,
      );
    }

    final applicable = amountDue < credit.remainingAmount
        ? amountDue
        : credit.remainingAmount;

    return BillingCreditApplicationPreview(
      requestedAmount: amountDue,
      applicableAmount: applicable,
      remainingToPay: amountDue - applicable,
      remainingCredit: credit.remainingAmount - applicable,
      currency: currency,
    );
  }
}
