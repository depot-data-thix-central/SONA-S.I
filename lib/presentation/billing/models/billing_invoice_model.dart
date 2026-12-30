
/// ============================================================
/// NYIKA IA — BILLING CORE
/// File: lib/presentation/billing/models/billing_invoice_model.dart
/// Version: 1.0.0
///
/// Invoice and billing document models.
///
/// Includes:
/// - Invoice
/// - Invoice line items
/// - Taxes
/// - Discounts
/// - Partial payments
/// - Remaining balance
/// - Invoice status
/// - Billing addresses
///
/// IMPORTANT:
/// Invoice calculations on the client are previews.
/// Final totals, numbering, taxes and issuance must be
/// calculated and validated by the backend.
/// ============================================================

import '../billing_core.dart';
import 'billing_models.dart';

// ============================================================
// 1. INVOICE STATUS
// ============================================================

abstract final class BillingInvoiceStatus {
  static const String draft = 'draft';
  static const String pending = 'pending';
  static const String open = 'open';
  static const String partiallyPaid = 'partially_paid';
  static const String paid = 'paid';
  static const String overdue = 'overdue';
  static const String cancelled = 'cancelled';
  static const String refunded = 'refunded';
  static const String uncollectible = 'uncollectible';

  static const List<String> all = [
    draft,
    pending,
    open,
    partiallyPaid,
    paid,
    overdue,
    cancelled,
    refunded,
    uncollectible,
  ];

  static bool isValid(String value) => all.contains(value);

  static bool getIsPayable(String status) {
    return status == open ||
        status == partiallyPaid ||
        status == overdue;
  }

  static bool isFinal(String status) {
    return status == paid ||
        status == cancelled ||
        status == refunded ||
        status == uncollectible;
  }
}

// ============================================================
// 2. INVOICE LINE ITEM MODEL
// ============================================================

class BillingInvoiceLineModel {
  final String id;
  final String? productId;
  final String description;
  final String? featureKey;

  final int quantity;
  final int unitAmountMinor;
  final int discountAmountMinor;
  final int taxRateBasisPoints;

  final Map<String, dynamic> metadata;

  const BillingInvoiceLineModel({
    required this.id,
    required this.description,
    this.productId,
    this.featureKey,
    required this.quantity,
    required this.unitAmountMinor,
    this.discountAmountMinor = 0,
    this.taxRateBasisPoints = 0,
    this.metadata = const {},
  });

  factory BillingInvoiceLineModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingInvoiceLineModel(
      id: BillingModelParser.string(json, 'id'),
      productId: BillingModelParser.nullableString(
        json,
        'product_id',
      ),
      description: BillingModelParser.string(
        json,
        'description',
      ),
      featureKey: BillingModelParser.nullableString(
        json,
        'feature_key',
      ),
      quantity: BillingModelParser.integer(
        json,
        'quantity',
        defaultValue: 1,
      ),
      unitAmountMinor: BillingModelParser.integer(
        json,
        'unit_amount_minor',
      ),
      discountAmountMinor: BillingModelParser.integer(
        json,
        'discount_amount_minor',
      ),
      taxRateBasisPoints: BillingModelParser.integer(
        json,
        'tax_rate_basis_points',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'product_id': productId,
      'description': description,
      'feature_key': featureKey,
      'quantity': quantity,
      'unit_amount_minor': unitAmountMinor,
      'discount_amount_minor': discountAmountMinor,
      'tax_rate_basis_points': taxRateBasisPoints,
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        description.trim().isNotEmpty &&
        quantity > 0 &&
        unitAmountMinor >= 0 &&
        discountAmountMinor >= 0 &&
        taxRateBasisPoints >= 0 &&
        taxRateBasisPoints <= 10000 &&
        discountAmountMinor <= grossAmountMinor;
  }

  int get grossAmountMinor => quantity * unitAmountMinor;

  int get subtotalMinor =>
      grossAmountMinor - discountAmountMinor;

  int get taxAmountMinor =>
      (subtotalMinor * taxRateBasisPoints / 10000).round();

  int get totalAmountMinor => subtotalMinor + taxAmountMinor;
}

// ============================================================
// 3. INVOICE TAX MODEL
// ============================================================

class BillingInvoiceTaxModel {
  final String id;
  final String name;
  final String? taxCode;
  final int rateBasisPoints;
  final int amountMinor;
  final bool isIncludedInPrice;

  const BillingInvoiceTaxModel({
    required this.id,
    required this.name,
    this.taxCode,
    required this.rateBasisPoints,
    required this.amountMinor,
    this.isIncludedInPrice = false,
  });

  factory BillingInvoiceTaxModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingInvoiceTaxModel(
      id: BillingModelParser.string(json, 'id'),
      name: BillingModelParser.string(json, 'name'),
      taxCode: BillingModelParser.nullableString(
        json,
        'tax_code',
      ),
      rateBasisPoints: BillingModelParser.integer(
        json,
        'rate_basis_points',
      ),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      isIncludedInPrice: BillingModelParser.boolean(
        json,
        'is_included_in_price',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'tax_code': taxCode,
      'rate_basis_points': rateBasisPoints,
      'amount_minor': amountMinor,
      'is_included_in_price': isIncludedInPrice,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        name.trim().isNotEmpty &&
        rateBasisPoints >= 0 &&
        rateBasisPoints <= 10000 &&
        amountMinor >= 0;
  }

  double get percentage => rateBasisPoints / 100;
}

// ============================================================
// 4. INVOICE DISCOUNT MODEL
// ============================================================

class BillingInvoiceDiscountModel {
  final String id;
  final String name;
  final String? couponCode;
  final String discountType;
  final int value;
  final int amountMinor;

  const BillingInvoiceDiscountModel({
    required this.id,
    required this.name,
    required this.discountType,
    required this.value,
    required this.amountMinor,
    this.couponCode,
  });

  factory BillingInvoiceDiscountModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingInvoiceDiscountModel(
      id: BillingModelParser.string(json, 'id'),
      name: BillingModelParser.string(json, 'name'),
      couponCode: BillingModelParser.nullableString(
        json,
        'coupon_code',
      ),
      discountType: BillingModelParser.string(
        json,
        'discount_type',
      ),
      value: BillingModelParser.integer(json, 'value'),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'coupon_code': couponCode,
      'discount_type': discountType,
      'value': value,
      'amount_minor': amountMinor,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        name.trim().isNotEmpty &&
        ['percentage', 'fixed'].contains(discountType) &&
        value >= 0 &&
        amountMinor >= 0;
  }
}

// ============================================================
// 5. BILLING ADDRESS MODEL
// ============================================================

class BillingAddressModel {
  final String? legalName;
  final String? taxIdentificationNumber;
  final String? email;
  final String? phone;
  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? state;
  final String? postalCode;
  final String? countryCode;

  const BillingAddressModel({
    this.legalName,
    this.taxIdentificationNumber,
    this.email,
    this.phone,
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.state,
    this.postalCode,
    this.countryCode,
  });

  factory BillingAddressModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingAddressModel(
      legalName: BillingModelParser.nullableString(
        json,
        'legal_name',
      ),
      taxIdentificationNumber: BillingModelParser.nullableString(
        json,
        'tax_identification_number',
      ),
      email: BillingModelParser.nullableString(json, 'email'),
      phone: BillingModelParser.nullableString(json, 'phone'),
      addressLine1: BillingModelParser.nullableString(
        json,
        'address_line_1',
      ),
      addressLine2: BillingModelParser.nullableString(
        json,
        'address_line_2',
      ),
      city: BillingModelParser.nullableString(json, 'city'),
      state: BillingModelParser.nullableString(json, 'state'),
      postalCode: BillingModelParser.nullableString(
        json,
        'postal_code',
      ),
      countryCode: BillingModelParser.nullableString(
        json,
        'country_code',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'legal_name': legalName,
      'tax_identification_number': taxIdentificationNumber,
      'email': email,
      'phone': phone,
      'address_line_1': addressLine1,
      'address_line_2': addressLine2,
      'city': city,
      'state': state,
      'postal_code': postalCode,
      'country_code': countryCode,
    };
  }

  bool get isEmpty {
    return [
      legalName,
      taxIdentificationNumber,
      email,
      phone,
      addressLine1,
      city,
      state,
      postalCode,
      countryCode,
    ].every((value) => value == null || value.trim().isEmpty);
  }
}

// ============================================================
// 6. INVOICE MODEL
// ============================================================

class BillingInvoiceModel {
  final String id;
  final String billingAccountId;
  final String? subscriptionId;
  final String? paymentAttemptId;

  final String invoiceNumber;
  final String status;
  final String currency;

  final int subtotalMinor;
  final int discountAmountMinor;
  final int taxAmountMinor;
  final int totalAmountMinor;
  final int paidAmountMinor;

  final DateTime issuedAt;
  final DateTime dueAt;
  final DateTime? paidAt;
  final DateTime? voidedAt;

  final String? description;
  final String? footer;
  final String? pdfUrl;

  final BillingAddressModel? billingAddress;
  final List<BillingInvoiceLineModel> lines;
  final List<BillingInvoiceTaxModel> taxes;
  final List<BillingInvoiceDiscountModel> discounts;

  final Map<String, dynamic> metadata;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BillingInvoiceModel({
    required this.id,
    required this.billingAccountId,
    this.subscriptionId,
    this.paymentAttemptId,
    required this.invoiceNumber,
    required this.status,
    required this.currency,
    required this.subtotalMinor,
    this.discountAmountMinor = 0,
    this.taxAmountMinor = 0,
    required this.totalAmountMinor,
    this.paidAmountMinor = 0,
    required this.issuedAt,
    required this.dueAt,
    this.paidAt,
    this.voidedAt,
    this.description,
    this.footer,
    this.pdfUrl,
    this.billingAddress,
    this.lines = const [],
    this.taxes = const [],
    this.discounts = const [],
    this.metadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  factory BillingInvoiceModel.fromJson(
    Map<String, dynamic> json,
  ) {
    List<T> parseList<T>(
      String key,
      T Function(Map<String, dynamic>) parser,
    ) {
      final raw = json[key];

      if (raw is! List) return [];

      return raw.whereType<Map>().map((item) {
        return parser(Map<String, dynamic>.from(item));
      }).toList();
    }

    final issuedAt = BillingModelParser.dateTime(
      json,
      'issued_at',
    );

    final dueAt = BillingModelParser.dateTime(
      json,
      'due_at',
    );

    if (issuedAt == null || dueAt == null) {
      throw const BillingException(
        code: 'INVALID_INVOICE_DATES',
        message: 'Invoice issue and due dates are required.',
      );
    }

    final addressJson = json['billing_address'];

    return BillingInvoiceModel(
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
      invoiceNumber: BillingModelParser.string(
        json,
        'invoice_number',
      ),
      status: BillingModelParser.string(
        json,
        'status',
        defaultValue: BillingInvoiceStatus.draft,
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      subtotalMinor: BillingModelParser.integer(
        json,
        'subtotal_minor',
      ),
      discountAmountMinor: BillingModelParser.integer(
        json,
        'discount_amount_minor',
      ),
      taxAmountMinor: BillingModelParser.integer(
        json,
        'tax_amount_minor',
      ),
      totalAmountMinor: BillingModelParser.integer(
        json,
        'total_amount_minor',
      ),
      paidAmountMinor: BillingModelParser.integer(
        json,
        'paid_amount_minor',
      ),
      issuedAt: issuedAt,
      dueAt: dueAt,
      paidAt: BillingModelParser.dateTime(json, 'paid_at'),
      voidedAt: BillingModelParser.dateTime(json, 'voided_at'),
      description: BillingModelParser.nullableString(
        json,
        'description',
      ),
      footer: BillingModelParser.nullableString(json, 'footer'),
      pdfUrl: BillingModelParser.nullableString(json, 'pdf_url'),
      billingAddress: addressJson is Map
          ? BillingAddressModel.fromJson(
              Map<String, dynamic>.from(addressJson),
            )
          : null,
      lines: parseList(
        'lines',
        BillingInvoiceLineModel.fromJson,
      ),
      taxes: parseList(
        'taxes',
        BillingInvoiceTaxModel.fromJson,
      ),
      discounts: parseList(
        'discounts',
        BillingInvoiceDiscountModel.fromJson,
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'subscription_id': subscriptionId,
      'payment_attempt_id': paymentAttemptId,
      'invoice_number': invoiceNumber,
      'status': status,
      'currency': currency,
      'subtotal_minor': subtotalMinor,
      'discount_amount_minor': discountAmountMinor,
      'tax_amount_minor': taxAmountMinor,
      'total_amount_minor': totalAmountMinor,
      'paid_amount_minor': paidAmountMinor,
      'issued_at': issuedAt.toUtc().toIso8601String(),
      'due_at': dueAt.toUtc().toIso8601String(),
      'paid_at': paidAt?.toUtc().toIso8601String(),
      'voided_at': voidedAt?.toUtc().toIso8601String(),
      'description': description,
      'footer': footer,
      'pdf_url': pdfUrl,
      'billing_address': billingAddress?.toJson(),
      'lines': lines.map((item) => item.toJson()).toList(),
      'taxes': taxes.map((item) => item.toJson()).toList(),
      'discounts': discounts.map((item) => item.toJson()).toList(),
      'metadata': metadata,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        billingAccountId.isNotEmpty &&
        invoiceNumber.isNotEmpty &&
        BillingInvoiceStatus.isValid(status) &&
        BillingCurrency.isSupported(currency) &&
        subtotalMinor >= 0 &&
        discountAmountMinor >= 0 &&
        taxAmountMinor >= 0 &&
        totalAmountMinor >= 0 &&
        paidAmountMinor >= 0 &&
        paidAmountMinor <= totalAmountMinor &&
        !dueAt.isBefore(issuedAt);
  }

  int get remainingAmountMinor {
    return (totalAmountMinor - paidAmountMinor).clamp(
      0,
      totalAmountMinor,
    );
  }

  bool get isPaid => paidAmountMinor >= totalAmountMinor;

  bool get isPartiallyPaid =>
      paidAmountMinor > 0 && paidAmountMinor < totalAmountMinor;

  bool get isPayable => BillingInvoiceStatus.getIsPayable(status);

  bool get isOverdue {
    return isPayable &&
        remainingAmountMinor > 0 &&
        DateTime.now().toUtc().isAfter(dueAt.toUtc());
  }

  bool get isCancelled => status == BillingInvoiceStatus.cancelled;

  bool get isDraft => status == BillingInvoiceStatus.draft;

  bool get hasPdf => pdfUrl != null && pdfUrl!.isNotEmpty;
}

// ============================================================
// 7. INVOICE PAYMENT RECORD
// ============================================================

class BillingInvoicePaymentModel {
  final String id;
  final String invoiceId;
  final String transactionId;

  final String currency;
  final int amountMinor;
  final String status;

  final DateTime paidAt;
  final String? reference;

  const BillingInvoicePaymentModel({
    required this.id,
    required this.invoiceId,
    required this.transactionId,
    required this.currency,
    required this.amountMinor,
    required this.status,
    required this.paidAt,
    this.reference,
  });

  factory BillingInvoicePaymentModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingInvoicePaymentModel(
      id: BillingModelParser.string(json, 'id'),
      invoiceId: BillingModelParser.string(json, 'invoice_id'),
      transactionId: BillingModelParser.string(
        json,
        'transaction_id',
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
      status: BillingModelParser.string(
        json,
        'status',
      ),
      paidAt: BillingModelParser.dateTime(json, 'paid_at') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      reference: BillingModelParser.nullableString(
        json,
        'reference',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invoice_id': invoiceId,
      'transaction_id': transactionId,
      'currency': currency,
      'amount_minor': amountMinor,
      'status': status,
      'paid_at': paidAt.toUtc().toIso8601String(),
      'reference': reference,
    };
  }

  bool get isValid {
    return id.isNotEmpty &&
        invoiceId.isNotEmpty &&
        transactionId.isNotEmpty &&
        BillingCurrency.isSupported(currency) &&
        amountMinor > 0;
  }
}

// ============================================================
// 8. INVOICE TOTALS PREVIEW
// ============================================================

class BillingInvoiceTotalsPreview {
  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;

  const BillingInvoiceTotalsPreview({
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
  });

  factory BillingInvoiceTotalsPreview.calculate({
    required List<BillingInvoiceLineModel> lines,
    int additionalDiscountMinor = 0,
  }) {
    if (additionalDiscountMinor < 0) {
      throw const BillingException(
        code: 'INVALID_INVOICE_DISCOUNT',
        message: 'Invoice discount cannot be negative.',
      );
    }

    if (lines.any((line) => !line.isValid)) {
      throw const BillingException(
        code: 'INVALID_INVOICE_LINE',
        message: 'One or more invoice lines are invalid.',
      );
    }

    final subtotal = lines.fold<int>(
      0,
      (sum, line) => sum + line.grossAmountMinor,
    );

    final lineDiscounts = lines.fold<int>(
      0,
      (sum, line) => sum + line.discountAmountMinor,
    );

    final discount = lineDiscounts + additionalDiscountMinor;

    if (discount > subtotal) {
      throw const BillingException(
        code: 'INVOICE_DISCOUNT_EXCEEDS_SUBTOTAL',
        message: 'Total discount cannot exceed invoice subtotal.',
      );
    }

    final tax = lines.fold<int>(
      0,
      (sum, line) => sum + line.taxAmountMinor,
    );

    final total = subtotal - discount + tax;

    return BillingInvoiceTotalsPreview(
      subtotalMinor: subtotal,
      discountMinor: discount,
      taxMinor: tax,
      totalMinor: total,
    );
  }
}
