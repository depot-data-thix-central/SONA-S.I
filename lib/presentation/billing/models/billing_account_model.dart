// lib/presentation/billing/models/billing_account_model.dart

import '../billing_core.dart';
import 'billing_models.dart';

enum BillingAccountStatus {
  active,
  suspended,
  closed,
}

class BillingAccountModel {
  final String id;
  final String companyId;
  final String ownerUserId;

  final String? name;
  final String? email;
  final String? phone;

  final BillingCurrency defaultCurrency;
  final BillingAccountStatus status;

  final String countryCode;
  final String? taxNumber;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? closedAt;

  final Map<String, dynamic> metadata;

  const BillingAccountModel({
    required this.id,
    required this.companyId,
    required this.ownerUserId,
    this.name,
    this.email,
    this.phone,
    required this.defaultCurrency,
    this.status = BillingAccountStatus.active,
    required this.countryCode,
    this.taxNumber,
    required this.createdAt,
    required this.updatedAt,
    this.closedAt,
    this.metadata = const {},
  });

  bool get isActive => status == BillingAccountStatus.active;

  bool get isSuspended => status == BillingAccountStatus.suspended;

  bool get isClosed => status == BillingAccountStatus.closed;

  factory BillingAccountModel.fromJson(Map<String, dynamic> json) {
    return BillingAccountModel(
      id: BillingModelParser.string(json['id']),
      companyId: BillingModelParser.string(json['company_id']),
      ownerUserId: BillingModelParser.string(json['owner_user_id']),
      name: BillingModelParser.nullableString(json['name']),
      email: BillingModelParser.nullableString(json['email']),
      phone: BillingModelParser.nullableString(json['phone']),
      defaultCurrency: BillingCurrency.values.firstWhere(
        (value) => value.name == json['default_currency'],
        orElse: () => BillingCurrency.usd,
      ),
      status: BillingAccountStatus.values.firstWhere(
        (value) => value.name == json['status'],
        orElse: () => BillingAccountStatus.active,
      ),
      countryCode: BillingModelParser.string(
        json['country_code'],
        fallback: 'CD',
      ),
      taxNumber: BillingModelParser.nullableString(json['tax_number']),
      createdAt: BillingModelParser.dateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: BillingModelParser.dateTime(json['updated_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      closedAt: BillingModelParser.dateTime(json['closed_at']),
      metadata: BillingModelParser.object(json['metadata']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_id': companyId,
      'owner_user_id': ownerUserId,
      'name': name,
      'email': email,
      'phone': phone,
      'default_currency': defaultCurrency.name,
      'status': status.name,
      'country_code': countryCode,
      'tax_number': taxNumber,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'closed_at': closedAt?.toIso8601String(),
      'metadata': metadata,
    };
  }

  BillingAccountModel copyWith({
    String? name,
    String? email,
    String? phone,
    BillingCurrency? defaultCurrency,
    BillingAccountStatus? status,
    String? countryCode,
    String? taxNumber,
    DateTime? updatedAt,
    DateTime? closedAt,
    Map<String, dynamic>? metadata,
  }) {
    return BillingAccountModel(
      id: id,
      companyId: companyId,
      ownerUserId: ownerUserId,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      status: status ?? this.status,
      countryCode: countryCode ?? this.countryCode,
      taxNumber: taxNumber ?? this.taxNumber,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      closedAt: closedAt ?? this.closedAt,
      metadata: metadata ?? this.metadata,
    );
  }
}
