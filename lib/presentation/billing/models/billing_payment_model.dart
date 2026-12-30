
/// ============================================================
/// NYIKA IA — BILLING CORE
/// File: lib/presentation/billing/models/billing_payment_model.dart
/// Version: 1.0.0
///
/// Payment and transaction data models.
///
/// Includes:
/// - Payment attempts
/// - Payment transactions
/// - Payment method information
/// - Payment confirmation
/// - Refund records
/// - Payment status history
/// - Provider metadata
///
/// IMPORTANT:
/// This file only represents payment data.
/// It does not initiate or verify real payments.
/// Payment confirmation must come from a trusted backend.
/// ============================================================

import '../billing_core.dart';
import 'billing_models.dart';

// ============================================================
// 1. PAYMENT PURPOSE
// ============================================================

abstract final class BillingPaymentPurpose {
  static const String subscription = 'subscription';
  static const String renewal = 'renewal';
  static const String planChange = 'plan_change';
  static const String creditPurchase = 'credit_purchase';
  static const String invoice = 'invoice';
}

// ============================================================
// 2. PAYMENT CHANNEL
// ============================================================

abstract final class BillingPaymentChannel {
  static const String mobileMoney = 'mobile_money';
  static const String card = 'card';
}

// ============================================================
// 3. PAYMENT ATTEMPT MODEL
// ============================================================

class BillingPaymentAttemptModel {
  final String id;
  final String billingAccountId;
  final String? subscriptionId;
  final String? invoiceId;

  final String purpose;
  final String method;
  final String provider;
  final String status;

  final String currency;
  final int amountMinor;

  final String? providerReference;
  final String? externalReference;
  final String? idempotencyKey;

  final String? failureCode;
  final String? failureMessage;

  final String? checkoutUrl;
  final DateTime? expiresAt;

  final DateTime? initiatedAt;
  final DateTime? completedAt;

  final Map<String, dynamic> metadata;

  const BillingPaymentAttemptModel({
    required this.id,
    required this.billingAccountId,
    this.subscriptionId,
    this.invoiceId,
    required this.purpose,
    required this.method,
    required this.provider,
    required this.status,
    required this.currency,
    required this.amountMinor,
    this.providerReference,
    this.externalReference,
    this.idempotencyKey,
    this.failureCode,
    this.failureMessage,
    this.checkoutUrl,
    this.expiresAt,
    this.initiatedAt,
    this.completedAt,
    this.metadata = const {},
  });

  factory BillingPaymentAttemptModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingPaymentAttemptModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      subscriptionId: BillingModelParser.nullableString(
        json,
        'subscription_id',
      ),
      invoiceId: BillingModelParser.nullableString(
        json,
        'invoice_id',
      ),
      purpose: BillingModelParser.string(
        json,
        'purpose',
        defaultValue: BillingPaymentPurpose.subscription,
      ),
      method: BillingModelParser.string(json, 'method'),
      provider: BillingModelParser.string(json, 'provider'),
      status: BillingModelParser.string(
        json,
        'status',
        defaultValue: BillingPaymentStatus.pending,
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      providerReference: BillingModelParser.nullableString(
        json,
        'provider_reference',
      ),
      externalReference: BillingModelParser.nullableString(
        json,
        'external_reference',
      ),
      idempotencyKey: BillingModelParser.nullableString(
        json,
        'idempotency_key',
      ),
      failureCode: BillingModelParser.nullableString(
        json,
        'failure_code',
      ),
      failureMessage: BillingModelParser.nullableString(
        json,
        'failure_message',
      ),
      checkoutUrl: BillingModelParser.nullableString(
        json,
        'checkout_url',
      ),
      expiresAt: BillingModelParser.dateTime(json, 'expires_at'),
      initiatedAt: BillingModelParser.dateTime(json, 'initiated_at'),
      completedAt: BillingModelParser.dateTime(json, 'completed_at'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'subscription_id': subscriptionId,
      'invoice_id': invoiceId,
      'purpose': purpose,
      'method': method,
      'provider': provider,
      'status': status,
      'currency': currency,
      'amount_minor': amountMinor,
      'provider_reference': providerReference,
      'external_reference': externalReference,
      'idempotency_key': idempotencyKey,
      'failure_code': failureCode,
      'failure_message': failureMessage,
      'checkout_url': checkoutUrl,
      'expires_at': expiresAt?.toUtc().toIso8601String(),
      'initiated_at': initiatedAt?.toUtc().toIso8601String(),
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        billingAccountId.isNotEmpty &&
        BillingPaymentStatus.isValid(status) &&
        BillingCurrency.isSupported(currency) &&
        BillingPaymentMethod.all.contains(method) &&
        amountMinor >= 0;
  }

  bool get isPending => status == BillingPaymentStatus.pending;

  bool get isProcessing => status == BillingPaymentStatus.processing;

  bool get isSuccessful =>
      status == BillingPaymentStatus.succeeded;

  bool get isFailed => status == BillingPaymentStatus.failed;

  bool get isCancelled => status == BillingPaymentStatus.cancelled;

  bool get isExpired {
    if (expiresAt == null || isSuccessful) return false;

    return !DateTime.now().toUtc().isBefore(expiresAt!.toUtc());
  }

  bool get hasCheckoutUrl =>
      checkoutUrl != null && checkoutUrl!.isNotEmpty;

  BillingPaymentAttemptModel copyWith({
    String? status,
    String? providerReference,
    String? externalReference,
    String? failureCode,
    String? failureMessage,
    DateTime? completedAt,
    Map<String, dynamic>? metadata,
  }) {
    return BillingPaymentAttemptModel(
      id: id,
      billingAccountId: billingAccountId,
      subscriptionId: subscriptionId,
      invoiceId: invoiceId,
      purpose: purpose,
      method: method,
      provider: provider,
      status: status ?? this.status,
      currency: currency,
      amountMinor: amountMinor,
      providerReference: providerReference ?? this.providerReference,
      externalReference: externalReference ?? this.externalReference,
      idempotencyKey: idempotencyKey,
      failureCode: failureCode ?? this.failureCode,
      failureMessage: failureMessage ?? this.failureMessage,
      checkoutUrl: checkoutUrl,
      expiresAt: expiresAt,
      initiatedAt: initiatedAt,
      completedAt: completedAt ?? this.completedAt,
      metadata: metadata ?? this.metadata,
    );
  }
}

// ============================================================
// 4. BILLING TRANSACTION MODEL
// ============================================================

class BillingTransactionModel {
  final String id;
  final String billingAccountId;
  final String? subscriptionId;
  final String? paymentAttemptId;

  final String transactionType;
  final String status;

  final String currency;
  final int amountMinor;

  final String? reference;
  final String? description;

  final DateTime occurredAt;
  final DateTime? createdAt;

  final Map<String, dynamic> metadata;

  const BillingTransactionModel({
    required this.id,
    required this.billingAccountId,
    this.subscriptionId,
    this.paymentAttemptId,
    required this.transactionType,
    required this.status,
    required this.currency,
    required this.amountMinor,
    this.reference,
    this.description,
    required this.occurredAt,
    this.createdAt,
    this.metadata = const {},
  });

  factory BillingTransactionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final occurredAt = BillingModelParser.dateTime(
      json,
      'occurred_at',
    );

    return BillingTransactionModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      subscriptionId: BillingModelParser.nullableString(
        json,
        'subscription_id',
      ),
      paymentAttemptId: BillingModelParser.nullableString(
        json,
        'payment_attempt_id',
      ),
      transactionType: BillingModelParser.string(
        json,
        'transaction_type',
      ),
      status: BillingModelParser.string(
        json,
        'status',
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      reference: BillingModelParser.nullableString(
        json,
        'reference',
      ),
      description: BillingModelParser.nullableString(
        json,
        'description',
      ),
      occurredAt: occurredAt ?? DateTime.fromMillisecondsSinceEpoch(
        0,
        isUtc: true,
      ),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'subscription_id': subscriptionId,
      'payment_attempt_id': paymentAttemptId,
      'transaction_type': transactionType,
      'status': status,
      'currency': currency,
      'amount_minor': amountMinor,
      'reference': reference,
      'description': description,
      'occurred_at': occurredAt.toUtc().toIso8601String(),
      'created_at': createdAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        billingAccountId.isNotEmpty &&
        BillingCurrency.isSupported(currency) &&
        amountMinor >= 0;
  }
}

// ============================================================
// 5. PAYMENT METHOD MODEL
// ============================================================

class BillingPaymentMethodModel {
  final String id;
  final String billingAccountId;

  final String type;
  final String provider;

  final String? displayName;
  final String? maskedNumber;
  final String? phoneNumber;
  final String? countryCode;

  final String? cardBrand;
  final String? cardLastFour;
  final int? expiryMonth;
  final int? expiryYear;

  final bool isDefault;
  final bool isActive;

  final DateTime? createdAt;
  final Map<String, dynamic> metadata;

  const BillingPaymentMethodModel({
    required this.id,
    required this.billingAccountId,
    required this.type,
    required this.provider,
    this.displayName,
    this.maskedNumber,
    this.phoneNumber,
    this.countryCode,
    this.cardBrand,
    this.cardLastFour,
    this.expiryMonth,
    this.expiryYear,
    this.isDefault = false,
    this.isActive = true,
    this.createdAt,
    this.metadata = const {},
  });

  factory BillingPaymentMethodModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingPaymentMethodModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      type: BillingModelParser.string(json, 'type'),
      provider: BillingModelParser.string(json, 'provider'),
      displayName: BillingModelParser.nullableString(
        json,
        'display_name',
      ),
      maskedNumber: BillingModelParser.nullableString(
        json,
        'masked_number',
      ),
      phoneNumber: BillingModelParser.nullableString(
        json,
        'phone_number',
      ),
      countryCode: BillingModelParser.nullableString(
        json,
        'country_code',
      ),
      cardBrand: BillingModelParser.nullableString(
        json,
        'card_brand',
      ),
      cardLastFour: BillingModelParser.nullableString(
        json,
        'card_last_four',
      ),
      expiryMonth: json['expiry_month'] == null
          ? null
          : BillingModelParser.integer(json, 'expiry_month'),
      expiryYear: json['expiry_year'] == null
          ? null
          : BillingModelParser.integer(json, 'expiry_year'),
      isDefault: BillingModelParser.boolean(
        json,
        'is_default',
      ),
      isActive: BillingModelParser.boolean(
        json,
        'is_active',
        defaultValue: true,
      ),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'type': type,
      'provider': provider,
      'display_name': displayName,
      'masked_number': maskedNumber,
      'phone_number': phoneNumber,
      'country_code': countryCode,
      'card_brand': cardBrand,
      'card_last_four': cardLastFour,
      'expiry_month': expiryMonth,
      'expiry_year': expiryYear,
      'is_default': isDefault,
      'is_active': isActive,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        billingAccountId.isNotEmpty &&
        BillingPaymentMethod.all.contains(type);
  }

  bool get isCard => type == BillingPaymentMethod.card;

  bool get isMobileMoney =>
      type == BillingPaymentMethod.mobileMoney;

  bool get isExpired {
    if (!isCard || expiryMonth == null || expiryYear == null) {
      return false;
    }

    final now = DateTime.now().toUtc();

    return expiryYear! < now.year ||
        (expiryYear == now.year && expiryMonth! < now.month);
  }
}

// ============================================================
// 6. PAYMENT REFUND MODEL
// ============================================================

class BillingRefundModel {
  final String id;
  final String transactionId;
  final String billingAccountId;

  final String status;
  final String currency;
  final int amountMinor;

  final String? providerReference;
  final String? reason;

  final DateTime requestedAt;
  final DateTime? processedAt;

  final Map<String, dynamic> metadata;

  const BillingRefundModel({
    required this.id,
    required this.transactionId,
    required this.billingAccountId,
    required this.status,
    required this.currency,
    required this.amountMinor,
    this.providerReference,
    this.reason,
    required this.requestedAt,
    this.processedAt,
    this.metadata = const {},
  });

  factory BillingRefundModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingRefundModel(
      id: BillingModelParser.string(json, 'id'),
      transactionId: BillingModelParser.string(
        json,
        'transaction_id',
      ),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      status: BillingModelParser.string(
        json,
        'status',
        defaultValue: BillingPaymentStatus.pending,
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      providerReference: BillingModelParser.nullableString(
        json,
        'provider_reference',
      ),
      reason: BillingModelParser.nullableString(json, 'reason'),
      requestedAt: BillingModelParser.dateTime(
            json,
            'requested_at',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      processedAt: BillingModelParser.dateTime(
        json,
        'processed_at',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'transaction_id': transactionId,
      'billing_account_id': billingAccountId,
      'status': status,
      'currency': currency,
      'amount_minor': amountMinor,
      'provider_reference': providerReference,
      'reason': reason,
      'requested_at': requestedAt.toUtc().toIso8601String(),
      'processed_at': processedAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        transactionId.isNotEmpty &&
        billingAccountId.isNotEmpty &&
        BillingCurrency.isSupported(currency) &&
        amountMinor > 0;
  }

  bool get isCompleted => status == BillingPaymentStatus.refunded;
}

// ============================================================
// 7. PAYMENT STATUS HISTORY MODEL
// ============================================================

class BillingPaymentStatusHistoryModel {
  final String id;
  final String paymentAttemptId;

  final String previousStatus;
  final String newStatus;

  final String? reason;
  final DateTime changedAt;

  final Map<String, dynamic> metadata;

  const BillingPaymentStatusHistoryModel({
    required this.id,
    required this.paymentAttemptId,
    required this.previousStatus,
    required this.newStatus,
    this.reason,
    required this.changedAt,
    this.metadata = const {},
  });

  factory BillingPaymentStatusHistoryModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingPaymentStatusHistoryModel(
      id: BillingModelParser.string(json, 'id'),
      paymentAttemptId: BillingModelParser.string(
        json,
        'payment_attempt_id',
      ),
      previousStatus: BillingModelParser.string(
        json,
        'previous_status',
      ),
      newStatus: BillingModelParser.string(
        json,
        'new_status',
      ),
      reason: BillingModelParser.nullableString(json, 'reason'),
      changedAt: BillingModelParser.dateTime(json, 'changed_at') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'payment_attempt_id': paymentAttemptId,
      'previous_status': previousStatus,
      'new_status': newStatus,
      'reason': reason,
      'changed_at': changedAt.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        paymentAttemptId.isNotEmpty &&
        BillingPaymentStatus.isValid(previousStatus) &&
        BillingPaymentStatus.isValid(newStatus);
  }
}
