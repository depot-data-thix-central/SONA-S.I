// lib/presentation/billing/models/billing_currency_model.dart

import '../billing_core.dart';
import 'billing_models.dart';

/// Configuration d'une devise prise en charge par SONA S.I.
class BillingCurrencyModel {
  final BillingCurrency code;
  final String name;
  final String symbol;
  final String countryCode;

  /// Nombre de décimales selon la norme monétaire.
  final int minorUnitDigits;

  final bool isActive;
  final bool isPrimary;

  const BillingCurrencyModel({
    required this.code,
    required this.name,
    required this.symbol,
    required this.countryCode,
    required this.minorUnitDigits,
    this.isActive = true,
    this.isPrimary = false,
  });

  factory BillingCurrencyModel.fromJson(Map<String, dynamic> json) {
    return BillingCurrencyModel(
      code: BillingCurrency.values.firstWhere(
        (value) => value.name == json['code'],
        orElse: () => BillingCurrency.usd,
      ),
      name: BillingModelParser.string(json['name']),
      symbol: BillingModelParser.string(json['symbol']),
      countryCode: BillingModelParser.string(json['country_code']),
      minorUnitDigits: BillingModelParser.integer(
        json['minor_unit_digits'],
        fallback: 2,
      ),
      isActive: BillingModelParser.boolean(
        json['is_active'],
        fallback: true,
      ),
      isPrimary: BillingModelParser.boolean(
        json['is_primary'],
        fallback: false,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code.name,
      'name': name,
      'symbol': symbol,
      'country_code': countryCode,
      'minor_unit_digits': minorUnitDigits,
      'is_active': isActive,
      'is_primary': isPrimary,
    };
  }

  int get minorUnitFactor {
    return _powerOfTen(minorUnitDigits);
  }

  int _powerOfTen(int exponent) {
    var result = 1;
    for (var i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }

  double toMajorUnits(int amountInMinorUnits) {
    return amountInMinorUnits / minorUnitFactor;
  }

  int toMinorUnits(double amountInMajorUnits) {
    return (amountInMajorUnits * minorUnitFactor).round();
  }

  String formatAmount(
    int amountInMinorUnits, {
    bool showCode = true,
  }) {
    final value = toMajorUnits(amountInMinorUnits);
    final formatted = value.toStringAsFixed(minorUnitDigits);
    return showCode ? '$symbol $formatted ${code.name.toUpperCase()}' : '$symbol $formatted';
  }
}

/// Informations de devise pour un tarif commercial.
class BillingCurrencyPriceModel {
  final BillingCurrency currency;
  final int amount;
  final String billingPeriod;
  final String? countryCode;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final bool isActive;

  const BillingCurrencyPriceModel({
    required this.currency,
    required this.amount,
    required this.billingPeriod,
    this.countryCode,
    this.validFrom,
    this.validUntil,
    this.isActive = true,
  });

  bool isValidAt(DateTime date) {
    if (!isActive) return false;

    if (validFrom != null && date.isBefore(validFrom!)) {
      return false;
    }

    if (validUntil != null && date.isAfter(validUntil!)) {
      return false;
    }

    return true;
  }

  factory BillingCurrencyPriceModel.fromJson(Map<String, dynamic> json) {
    return BillingCurrencyPriceModel(
      currency: BillingCurrency.values.firstWhere(
        (value) => value.name == json['currency'],
        orElse: () => BillingCurrency.usd,
      ),
      amount: BillingModelParser.integer(json['amount']),
      billingPeriod: BillingModelParser.string(
        json['billing_period'],
        fallback: 'monthly',
      ),
      countryCode: BillingModelParser.nullableString(json['country_code']),
      validFrom: BillingModelParser.dateTime(json['valid_from']),
      validUntil: BillingModelParser.dateTime(json['valid_until']),
      isActive: BillingModelParser.boolean(
        json['is_active'],
        fallback: true,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'currency': currency.name,
      'amount': amount,
      'billing_period': billingPeriod,
      'country_code': countryCode,
      'valid_from': validFrom?.toIso8601String(),
      'valid_until': validUntil?.toIso8601String(),
      'is_active': isActive,
    };
  }
}

/// Aperçu d'un montant dans une devise.
class BillingMoneyModel {
  final int amount;
  final BillingCurrency currency;

  const BillingMoneyModel({
    required this.amount,
    required this.currency,
  });

  BillingMoneyModel add(BillingMoneyModel other) {
    _ensureSameCurrency(other);
    return BillingMoneyModel(
      amount: amount + other.amount,
      currency: currency,
    );
  }

  BillingMoneyModel subtract(BillingMoneyModel other) {
    _ensureSameCurrency(other);
    return BillingMoneyModel(
      amount: amount - other.amount,
      currency: currency,
    );
  }

  BillingMoneyModel multiply(double factor) {
    return BillingMoneyModel(
      amount: (amount * factor).round(),
      currency: currency,
    );
  }

  void _ensureSameCurrency(BillingMoneyModel other) {
    if (currency != other.currency) {
      throw ArgumentError('Impossible de calculer avec deux devises différentes.');
    }
  }

  bool get isPositive => amount > 0;
  bool get isNegative => amount < 0;
  bool get isZero => amount == 0;
}
