
/// ============================================================
/// NYIKA IA — BILLING CORE
/// File: lib/presentation/billing/models/billing_models.dart
/// Version: 1.0.0
///
/// Central data models for the subscription and billing system.
///
/// Includes:
/// - Billing accounts
/// - Subscription plans
/// - Plan prices
/// - Currency configuration
/// - Plan feature limits
/// - Entitlements
/// - Usage records
/// - Member billing permissions
///
/// Designed for:
/// - Flutter
/// - Riverpod
/// - Supabase integration
/// - JSON serialization
///
/// Financial amounts are stored in minor currency units.
/// The currency exponent must be read from currency configuration.
/// ============================================================

import '../billing_core.dart';

// ============================================================
// 1. MODEL PARSING UTILITIES
// ============================================================

abstract final class BillingModelParser {
  static String string(
    Map<String, dynamic> json,
    String key, {
    String defaultValue = '',
  }) {
    final value = json[key];

    if (value == null) return defaultValue;

    return value.toString();
  }

  static String? nullableString(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];

    if (value == null) return null;

    final result = value.toString().trim();

    return result.isEmpty ? null : result;
  }

  static int integer(
    Map<String, dynamic> json,
    String key, {
    int defaultValue = 0,
  }) {
    final value = json[key];

    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? defaultValue;
  }

  static double decimal(
    Map<String, dynamic> json,
    String key, {
    double defaultValue = 0,
  }) {
    final value = json[key];

    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? defaultValue;
  }

  static bool boolean(
    Map<String, dynamic> json,
    String key, {
    bool defaultValue = false,
  }) {
    final value = json[key];

    if (value is bool) return value;

    if (value is num) return value != 0;

    if (value is String) {
      switch (value.toLowerCase()) {
        case 'true':
        case '1':
        case 'yes':
          return true;
        case 'false':
        case '0':
        case 'no':
          return false;
      }
    }

    return defaultValue;
  }

  static DateTime? dateTime(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];

    if (value == null) return null;

    if (value is DateTime) return value.toUtc();

    return DateTime.tryParse(value.toString())?.toUtc();
  }

  static List<String> stringList(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];

    if (value is! List) return const [];

    return value
        .where((item) => item != null)
        .map((item) => item.toString())
        .toList(growable: false);
  }

  static Map<String, dynamic> object(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];

    if (value is Map<String, dynamic>) {
      return Map<String, dynamic>.from(value);
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return const {};
  }
}

// ============================================================
// 2. BILLING ACCOUNT MODEL
// ============================================================

class BillingAccountModel {
  final String id;
  final String companyId;
  final String accountName;
  final String accountType;
  final String currency;
  final String? billingEmail;
  final String? countryCode;
  final String? timezone;
  final bool isActive;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BillingAccountModel({
    required this.id,
    required this.companyId,
    required this.accountName,
    this.accountType = BillingAccountType.company,
    this.currency = BillingCurrency.usd,
    this.billingEmail,
    this.countryCode,
    this.timezone,
    this.isActive = true,
    this.metadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  factory BillingAccountModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingAccountModel(
      id: BillingModelParser.string(json, 'id'),
      companyId: BillingModelParser.string(json, 'company_id'),
      accountName: BillingModelParser.string(json, 'account_name'),
      accountType: BillingModelParser.string(
        json,
        'account_type',
        defaultValue: BillingAccountType.company,
      ),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      billingEmail: BillingModelParser.nullableString(
        json,
        'billing_email',
      ),
      countryCode: BillingModelParser.nullableString(
        json,
        'country_code',
      ),
      timezone: BillingModelParser.nullableString(
        json,
        'timezone',
      ),
      isActive: BillingModelParser.boolean(
        json,
        'is_active',
        defaultValue: true,
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'account_name': accountName,
      'account_type': accountType,
      'currency': currency,
      'billing_email': billingEmail,
      'country_code': countryCode,
      'timezone': timezone,
      'is_active': isActive,
      'metadata': metadata,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  BillingAccountModel copyWith({
    String? id,
    String? companyId,
    String? accountName,
    String? accountType,
    String? currency,
    String? billingEmail,
    String? countryCode,
    String? timezone,
    bool? isActive,
    Map<String, dynamic>? metadata,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BillingAccountModel(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      accountName: accountName ?? this.accountName,
      accountType: accountType ?? this.accountType,
      currency: currency ?? this.currency,
      billingEmail: billingEmail ?? this.billingEmail,
      countryCode: countryCode ?? this.countryCode,
      timezone: timezone ?? this.timezone,
      isActive: isActive ?? this.isActive,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isValid {
    return id.trim().isNotEmpty &&
        companyId.trim().isNotEmpty &&
        accountName.trim().isNotEmpty &&
        BillingCurrency.isSupported(currency);
  }
}

// ============================================================
// 3. SUBSCRIPTION PLAN MODEL
// ============================================================

class SubscriptionPlanModel {
  final String id;
  final String code;
  final String name;
  final String? description;
  final String? subtitle;
  final String? icon;
  final bool isActive;
  final bool isPublic;
  final bool isFeatured;
  final int sortOrder;
  final List<String> featureKeys;
  final Map<String, dynamic> metadata;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SubscriptionPlanModel({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.subtitle,
    this.icon,
    this.isActive = true,
    this.isPublic = true,
    this.isFeatured = false,
    this.sortOrder = 0,
    this.featureKeys = const [],
    this.metadata = const {},
    this.createdAt,
    this.updatedAt,
  });

  factory SubscriptionPlanModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SubscriptionPlanModel(
      id: BillingModelParser.string(json, 'id'),
      code: BillingModelParser.string(
        json,
        'code',
      ).toUpperCase(),
      name: BillingModelParser.string(json, 'name'),
      description: BillingModelParser.nullableString(
        json,
        'description',
      ),
      subtitle: BillingModelParser.nullableString(
        json,
        'subtitle',
      ),
      icon: BillingModelParser.nullableString(json, 'icon'),
      isActive: BillingModelParser.boolean(
        json,
        'is_active',
        defaultValue: true,
      ),
      isPublic: BillingModelParser.boolean(
        json,
        'is_public',
        defaultValue: true,
      ),
      isFeatured: BillingModelParser.boolean(
        json,
        'is_featured',
      ),
      sortOrder: BillingModelParser.integer(json, 'sort_order'),
      featureKeys: BillingModelParser.stringList(
        json,
        'feature_keys',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'description': description,
      'subtitle': subtitle,
      'icon': icon,
      'is_active': isActive,
      'is_public': isPublic,
      'is_featured': isFeatured,
      'sort_order': sortOrder,
      'feature_keys': featureKeys,
      'metadata': metadata,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  SubscriptionPlanModel copyWith({
    String? id,
    String? code,
    String? name,
    String? description,
    String? subtitle,
    String? icon,
    bool? isActive,
    bool? isPublic,
    bool? isFeatured,
    int? sortOrder,
    List<String>? featureKeys,
    Map<String, dynamic>? metadata,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SubscriptionPlanModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      description: description ?? this.description,
      subtitle: subtitle ?? this.subtitle,
      icon: icon ?? this.icon,
      isActive: isActive ?? this.isActive,
      isPublic: isPublic ?? this.isPublic,
      isFeatured: isFeatured ?? this.isFeatured,
      sortOrder: sortOrder ?? this.sortOrder,
      featureKeys: featureKeys ?? this.featureKeys,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isValid {
    return id.trim().isNotEmpty &&
        BillingPlan.isValid(code) &&
        name.trim().isNotEmpty;
  }

  bool get isFree => code == BillingPlan.free;

  bool get isEnterprise => code == BillingPlan.enterprise;
}

// ============================================================
// 4. PLAN PRICE MODEL
// ============================================================

class PlanPriceModel {
  final String id;
  final String planId;
  final String currency;
  final int amountMinor;
  final String interval;
  final double annualDiscountPercent;
  final String? countryCode;
  final bool isActive;
  final DateTime? effectiveFrom;
  final DateTime? effectiveUntil;
  final Map<String, dynamic> metadata;

  const PlanPriceModel({
    required this.id,
    required this.planId,
    required this.currency,
    required this.amountMinor,
    required this.interval,
    this.annualDiscountPercent = 0,
    this.countryCode,
    this.isActive = true,
    this.effectiveFrom,
    this.effectiveUntil,
    this.metadata = const {},
  });

  factory PlanPriceModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return PlanPriceModel(
      id: BillingModelParser.string(json, 'id'),
      planId: BillingModelParser.string(json, 'plan_id'),
      currency: BillingModelParser.string(
        json,
        'currency',
        defaultValue: BillingCurrency.usd,
      ).toUpperCase(),
      amountMinor: BillingModelParser.integer(
        json,
        'amount_minor',
      ),
      interval: BillingModelParser.string(
        json,
        'interval',
        defaultValue: BillingInterval.monthly,
      ),
      annualDiscountPercent: BillingModelParser.decimal(
        json,
        'annual_discount_percent',
      ),
      countryCode: BillingModelParser.nullableString(
        json,
        'country_code',
      ),
      isActive: BillingModelParser.boolean(
        json,
        'is_active',
        defaultValue: true,
      ),
      effectiveFrom: BillingModelParser.dateTime(
        json,
        'effective_from',
      ),
      effectiveUntil: BillingModelParser.dateTime(
        json,
        'effective_until',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'plan_id': planId,
      'currency': currency,
      'amount_minor': amountMinor,
      'interval': interval,
      'annual_discount_percent': annualDiscountPercent,
      'country_code': countryCode,
      'is_active': isActive,
      'effective_from': effectiveFrom?.toUtc().toIso8601String(),
      'effective_until': effectiveUntil?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.trim().isNotEmpty &&
        planId.trim().isNotEmpty &&
        BillingCurrency.isSupported(currency) &&
        amountMinor >= 0 &&
        BillingInterval.isValid(interval) &&
        annualDiscountPercent >= 0 &&
        annualDiscountPercent <= 100;
  }

  bool get isMonthly => interval == BillingInterval.monthly;

  bool get isYearly => interval == BillingInterval.yearly;

  bool isEffectiveAt(DateTime date) {
    if (!isActive) return false;

    final utcDate = date.toUtc();

    if (effectiveFrom != null &&
        utcDate.isBefore(effectiveFrom!.toUtc())) {
      return false;
    }

    if (effectiveUntil != null &&
        utcDate.isAfter(effectiveUntil!.toUtc())) {
      return false;
    }

    return true;
  }
}

// ============================================================
// 5. CURRENCY CONFIGURATION MODEL
// ============================================================

class BillingCurrencyModel {
  final String code;
  final String name;
  final String symbol;
  final int minorUnitExponent;
  final bool isEnabled;
  final List<String> countryCodes;
  final Map<String, dynamic> metadata;

  const BillingCurrencyModel({
    required this.code,
    required this.name,
    required this.symbol,
    required this.minorUnitExponent,
    this.isEnabled = true,
    this.countryCodes = const [],
    this.metadata = const {},
  });

  factory BillingCurrencyModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingCurrencyModel(
      code: BillingModelParser.string(
        json,
        'code',
      ).toUpperCase(),
      name: BillingModelParser.string(json, 'name'),
      symbol: BillingModelParser.string(json, 'symbol'),
      minorUnitExponent: BillingModelParser.integer(
        json,
        'minor_unit_exponent',
        defaultValue: 2,
      ),
      isEnabled: BillingModelParser.boolean(
        json,
        'is_enabled',
        defaultValue: true,
      ),
      countryCodes: BillingModelParser.stringList(
        json,
        'country_codes',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'name': name,
      'symbol': symbol,
      'minor_unit_exponent': minorUnitExponent,
      'is_enabled': isEnabled,
      'country_codes': countryCodes,
      'metadata': metadata,
    };
  }

  bool get isValid {
    return BillingCurrency.isSupported(code) &&
        name.trim().isNotEmpty &&
        minorUnitExponent >= 0 &&
        minorUnitExponent <= 6;
  }

  /// Converts a minor-unit amount into a major-unit amount.
  ///
  /// Example:
  /// USD with exponent 2:
  /// 500 -> 5.00
  ///
  /// This is for display/calculation preparation only.
  /// Never use a floating-point value as the authoritative
  /// amount sent to a payment provider.
  double toMajorUnits(int amountMinor) {
    return amountMinor / _divisor;
  }

  int get _divisor {
    var result = 1;

    for (var i = 0; i < minorUnitExponent; i++) {
      result *= 10;
    }

    return result;
  }

  int toMinorUnits(double amountMajor) {
    return (amountMajor * _divisor).round();
  }
}

// ============================================================
// 6. PLAN FEATURE LIMIT MODEL
// ============================================================

class PlanFeatureLimitModel {
  final String id;
  final String planId;
  final String featureKey;
  final int? limitValue;
  final String? unit;
  final bool isEnabled;
  final bool isUnlimited;
  final Map<String, dynamic> metadata;

  const PlanFeatureLimitModel({
    required this.id,
    required this.planId,
    required this.featureKey,
    this.limitValue,
    this.unit,
    this.isEnabled = true,
    this.isUnlimited = false,
    this.metadata = const {},
  });

  factory PlanFeatureLimitModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return PlanFeatureLimitModel(
      id: BillingModelParser.string(json, 'id'),
      planId: BillingModelParser.string(json, 'plan_id'),
      featureKey: BillingModelParser.string(json, 'feature_key'),
      limitValue: json['limit_value'] == null
          ? null
          : BillingModelParser.integer(json, 'limit_value'),
      unit: BillingModelParser.nullableString(json, 'unit'),
      isEnabled: BillingModelParser.boolean(
        json,
        'is_enabled',
        defaultValue: true,
      ),
      isUnlimited: BillingModelParser.boolean(
        json,
        'is_unlimited',
      ),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'plan_id': planId,
      'feature_key': featureKey,
      'limit_value': limitValue,
      'unit': unit,
      'is_enabled': isEnabled,
      'is_unlimited': isUnlimited,
      'metadata': metadata,
    };
  }

  bool get isValid {
    return id.trim().isNotEmpty &&
        planId.trim().isNotEmpty &&
        featureKey.trim().isNotEmpty &&
        (limitValue == null || limitValue! >= 0);
  }

  bool allows(int currentUsage) {
    if (!isEnabled) return false;

    if (isUnlimited) return true;

    if (limitValue == null) return false;

    return currentUsage < limitValue!;
  }
}

// ============================================================
// 7. ENTITLEMENT MODEL
// ============================================================

class BillingEntitlementModel {
  final String id;
  final String billingAccountId;
  final String featureKey;
  final bool isEnabled;
  final bool isUnlimited;
  final int? limitValue;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final Map<String, dynamic> metadata;

  const BillingEntitlementModel({
    required this.id,
    required this.billingAccountId,
    required this.featureKey,
    this.isEnabled = true,
    this.isUnlimited = false,
    this.limitValue,
    this.validFrom,
    this.validUntil,
    this.metadata = const {},
  });

  factory BillingEntitlementModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingEntitlementModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      featureKey: BillingModelParser.string(json, 'feature_key'),
      isEnabled: BillingModelParser.boolean(
        json,
        'is_enabled',
        defaultValue: true,
      ),
      isUnlimited: BillingModelParser.boolean(
        json,
        'is_unlimited',
      ),
      limitValue: json['limit_value'] == null
          ? null
          : BillingModelParser.integer(json, 'limit_value'),
      validFrom: BillingModelParser.dateTime(json, 'valid_from'),
      validUntil: BillingModelParser.dateTime(json, 'valid_until'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'feature_key': featureKey,
      'is_enabled': isEnabled,
      'is_unlimited': isUnlimited,
      'limit_value': limitValue,
      'valid_from': validFrom?.toUtc().toIso8601String(),
      'valid_until': validUntil?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool isActiveAt(DateTime date) {
    if (!isEnabled) return false;

    final utcDate = date.toUtc();

    if (validFrom != null &&
        utcDate.isBefore(validFrom!.toUtc())) {
      return false;
    }

    if (validUntil != null &&
        utcDate.isAfter(validUntil!.toUtc())) {
      return false;
    }

    return true;
  }

  bool allows(int currentUsage) {
    if (!isEnabled) return false;

    if (isUnlimited) return true;

    if (limitValue == null) return false;

    return currentUsage < limitValue!;
  }
}

// ============================================================
// 8. USAGE MODEL
// ============================================================

class BillingUsageModel {
  final String id;
  final String billingAccountId;
  final String featureKey;
  final int usedQuantity;
  final int? limitQuantity;
  final String? period;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? updatedAt;
  final Map<String, dynamic> metadata;

  const BillingUsageModel({
    required this.id,
    required this.billingAccountId,
    required this.featureKey,
    this.usedQuantity = 0,
    this.limitQuantity,
    this.period,
    this.periodStart,
    this.periodEnd,
    this.updatedAt,
    this.metadata = const {},
  });

  factory BillingUsageModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingUsageModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      featureKey: BillingModelParser.string(json, 'feature_key'),
      usedQuantity: BillingModelParser.integer(
        json,
        'used_quantity',
      ),
      limitQuantity: json['limit_quantity'] == null
          ? null
          : BillingModelParser.integer(json, 'limit_quantity'),
      period: BillingModelParser.nullableString(json, 'period'),
      periodStart: BillingModelParser.dateTime(
        json,
        'period_start',
      ),
      periodEnd: BillingModelParser.dateTime(
        json,
        'period_end',
      ),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'feature_key': featureKey,
      'used_quantity': usedQuantity,
      'limit_quantity': limitQuantity,
      'period': period,
      'period_start': periodStart?.toUtc().toIso8601String(),
      'period_end': periodEnd?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  int get remaining {
    if (limitQuantity == null) return 0;

    return (limitQuantity! - usedQuantity).clamp(
      0,
      limitQuantity!,
    );
  }

  bool get isUnlimited => limitQuantity == null;

  bool get isExceeded {
    if (limitQuantity == null) return false;

    return usedQuantity >= limitQuantity!;
  }

  double get usagePercentage {
    if (limitQuantity == null || limitQuantity == 0) {
      return 0;
    }

    return (usedQuantity / limitQuantity!).clamp(0.0, 1.0);
  }
}

// ============================================================
// 9. MEMBER BILLING PERMISSION MODEL
// ============================================================

class BillingMemberPermissionModel {
  final String id;
  final String billingAccountId;
  final String userId;
  final List<String> permissions;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Map<String, dynamic> metadata;

  const BillingMemberPermissionModel({
    required this.id,
    required this.billingAccountId,
    required this.userId,
    this.permissions = const [],
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
    this.metadata = const {},
  });

  factory BillingMemberPermissionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return BillingMemberPermissionModel(
      id: BillingModelParser.string(json, 'id'),
      billingAccountId: BillingModelParser.string(
        json,
        'billing_account_id',
      ),
      userId: BillingModelParser.string(json, 'user_id'),
      permissions: BillingModelParser.stringList(
        json,
        'permissions',
      ),
      isActive: BillingModelParser.boolean(
        json,
        'is_active',
        defaultValue: true,
      ),
      createdAt: BillingModelParser.dateTime(json, 'created_at'),
      updatedAt: BillingModelParser.dateTime(json, 'updated_at'),
      metadata: BillingModelParser.object(json, 'metadata'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billing_account_id': billingAccountId,
      'user_id': userId,
      'permissions': permissions,
      'is_active': isActive,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
      'metadata': metadata,
    };
  }

  bool hasPermission(String permission) {
    if (!isActive) return false;

    return permissions.contains(permission) ||
        permissions.contains(BillingPermission.manage);
  }

  bool get canView => hasPermission(BillingPermission.view);

  bool get canManage => hasPermission(BillingPermission.manage);

  bool get canRenew => hasPermission(BillingPermission.renew);

  bool get canChangePlan =>
      hasPermission(BillingPermission.changePlan);

  bool get canViewInvoices =>
      hasPermission(BillingPermission.viewInvoices);

  bool get canViewTransactions =>
      hasPermission(BillingPermission.viewTransactions);
}
