
// lib/presentation/thix_ia/go_to_market/finance/models/gtm_cashflow_model.dart

class GtmCashflowModel {
  final String? id;
  final String shopId;
  final String ownerId;

  /// daily | weekly | monthly | quarterly | yearly | custom
  final String periodType;

  final DateTime periodStart;
  final DateTime periodEnd;

  /// Devise utilisée pour tous les montants de cette période.
  final String currency;

  /// Soldes réels ou estimés.
  final double openingBalance;
  final double closingBalance;

  /// Entrées et sorties réellement comptabilisées.
  final double actualInflows;
  final double actualOutflows;

  /// Entrées et sorties prévisionnelles.
  final double projectedInflows;
  final double projectedOutflows;

  /// Transferts internes exclus du calcul des revenus et dépenses.
  final double internalTransfersIn;
  final double internalTransfersOut;

  /// Nombre de transactions utilisées pour le calcul.
  final int transactionCount;

  /// actual | forecast | mixed
  final String calculationType;

  /// healthy | warning | critical
  final String cashStatus;

  final String? notes;

  final DateTime? calculatedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const GtmCashflowModel({
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.periodType,
    required this.periodStart,
    required this.periodEnd,
    this.currency = 'USD',
    this.openingBalance = 0,
    this.closingBalance = 0,
    this.actualInflows = 0,
    this.actualOutflows = 0,
    this.projectedInflows = 0,
    this.projectedOutflows = 0,
    this.internalTransfersIn = 0,
    this.internalTransfersOut = 0,
    this.transactionCount = 0,
    this.calculationType = actual,
    this.cashStatus = healthy,
    this.notes,
    this.calculatedAt,
    this.createdAt,
    this.updatedAt,
  });

  // ---------------------------------------------------------------------------
  // CONSTANTS
  // ---------------------------------------------------------------------------

  static const String daily = 'daily';
  static const String weekly = 'weekly';
  static const String monthly = 'monthly';
  static const String quarterly = 'quarterly';
  static const String yearly = 'yearly';
  static const String custom = 'custom';

  static const String actual = 'actual';
  static const String forecast = 'forecast';
  static const String mixed = 'mixed';

  static const String healthy = 'healthy';
  static const String warning = 'warning';
  static const String critical = 'critical';

  static const List<String> periodTypes = [
    daily,
    weekly,
    monthly,
    quarterly,
    yearly,
    custom,
  ];

  static const List<String> calculationTypes = [
    actual,
    forecast,
    mixed,
  ];

  static const List<String> cashStatuses = [
    healthy,
    warning,
    critical,
  ];

  // ---------------------------------------------------------------------------
  // PARSING HELPERS
  // ---------------------------------------------------------------------------

  static String _string(
    Map<String, dynamic> json,
    String key, {
    String fallback = '',
  }) {
    return json[key]?.toString() ?? fallback;
  }

  static String? _nullableString(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value == null) return null;

    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double _double(
    Map<String, dynamic> json,
    String key, {
    double fallback = 0,
  }) {
    final value = json[key];

    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static int _int(
    Map<String, dynamic> json,
    String key, {
    int fallback = 0,
  }) {
    final value = json[key];

    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _date(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value == null) return null;

    if (value is DateTime) return value;

    return DateTime.tryParse(value.toString());
  }

  // ---------------------------------------------------------------------------
  // FACTORY
  // ---------------------------------------------------------------------------

  factory GtmCashflowModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return GtmCashflowModel(
      id: _nullableString(json, 'id'),
      shopId: _string(json, 'shop_id'),
      ownerId: _string(json, 'owner_id'),
      periodType: _string(
        json,
        'period_type',
        fallback: monthly,
      ),
      periodStart: _date(json, 'period_start') ?? DateTime.now(),
      periodEnd: _date(json, 'period_end') ?? DateTime.now(),
      currency: _string(json, 'currency', fallback: 'USD'),
      openingBalance: _double(json, 'opening_balance'),
      closingBalance: _double(json, 'closing_balance'),
      actualInflows: _double(json, 'actual_inflows'),
      actualOutflows: _double(json, 'actual_outflows'),
      projectedInflows: _double(json, 'projected_inflows'),
      projectedOutflows: _double(json, 'projected_outflows'),
      internalTransfersIn: _double(json, 'internal_transfers_in'),
      internalTransfersOut: _double(json, 'internal_transfers_out'),
      transactionCount: _int(json, 'transaction_count'),
      calculationType: _string(
        json,
        'calculation_type',
        fallback: actual,
      ),
      cashStatus: _string(
        json,
        'cash_status',
        fallback: healthy,
      ),
      notes: _nullableString(json, 'notes'),
      calculatedAt: _date(json, 'calculated_at'),
      createdAt: _date(json, 'created_at'),
      updatedAt: _date(json, 'updated_at'),
    );
  }

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toInsertJson() {
    return {
      'shop_id': shopId,
      'owner_id': ownerId,
      'period_type': periodType,
      'period_start': periodStart.toUtc().toIso8601String(),
      'period_end': periodEnd.toUtc().toIso8601String(),
      'currency': currency,
      'notes': notes,
    };
  }

  /// Les valeurs financières calculées ne sont volontairement pas envoyées.
  /// Le serveur les calcule à partir du grand livre financier.
  Map<String, dynamic> toUpdateJson() {
    return {
      'period_type': periodType,
      'period_start': periodStart.toUtc().toIso8601String(),
      'period_end': periodEnd.toUtc().toIso8601String(),
      'currency': currency,
      'notes': notes,
    };
  }

  // ---------------------------------------------------------------------------
  // COMPUTED VALUES
  // ---------------------------------------------------------------------------

  double get netActualCashflow =>
      actualInflows - actualOutflows;

  double get netProjectedCashflow =>
      projectedInflows - projectedOutflows;

  double get totalExpectedInflows =>
      actualInflows + projectedInflows;

  double get totalExpectedOutflows =>
      actualOutflows + projectedOutflows;

  double get projectedClosingBalance =>
      openingBalance +
      actualInflows -
      actualOutflows +
      projectedInflows -
      projectedOutflows;

  double get totalTransfers {
    return (internalTransfersIn + internalTransfersOut) / 2;
  }

  double get netInternalTransfers =>
      internalTransfersIn - internalTransfersOut;

  bool get hasNegativeClosingBalance => closingBalance < 0;

  bool get hasProjectedCashShortage =>
      projectedClosingBalance < 0;

  bool get hasCashShortage =>
      hasNegativeClosingBalance || hasProjectedCashShortage;

  bool get hasNoInflows =>
      actualInflows == 0 && projectedInflows == 0;

  bool get hasNoOutflows =>
      actualOutflows == 0 && projectedOutflows == 0;

  bool get isActual => calculationType == actual;

  bool get isForecast => calculationType == forecast;

  bool get isMixed => calculationType == mixed;

  bool get isHealthy => cashStatus == healthy;

  bool get isWarning => cashStatus == warning;

  bool get isCritical => cashStatus == critical;

  bool get isDaily => periodType == daily;

  bool get isWeekly => periodType == weekly;

  bool get isMonthly => periodType == monthly;

  int get periodDurationInDays =>
      periodEnd.difference(periodStart).inDays + 1;

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------

  List<String> validate() {
    final errors = <String>[];

    if (shopId.trim().isEmpty) {
      errors.add('Le shop est obligatoire.');
    }

    if (ownerId.trim().isEmpty) {
      errors.add('Le propriétaire est obligatoire.');
    }

    if (!periodTypes.contains(periodType)) {
      errors.add('La période est invalide.');
    }

    if (!calculationTypes.contains(calculationType)) {
      errors.add('Le type de calcul est invalide.');
    }

    if (!cashStatuses.contains(cashStatus)) {
      errors.add('Le statut de trésorerie est invalide.');
    }

    if (currency.trim().isEmpty) {
      errors.add('La devise est obligatoire.');
    }

    if (!periodEnd.isAfter(periodStart) &&
        periodEnd != periodStart) {
      errors.add('La fin de période doit être après le début.');
    }

    final amounts = [
      actualInflows,
      actualOutflows,
      projectedInflows,
      projectedOutflows,
      internalTransfersIn,
      internalTransfersOut,
    ];

    if (amounts.any((value) => value < 0 || !value.isFinite)) {
      errors.add('Les montants de flux doivent être positifs ou nuls.');
    }

    if (transactionCount < 0) {
      errors.add('Le nombre de transactions est invalide.');
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH
  // ---------------------------------------------------------------------------

  GtmCashflowModel copyWith({
    String? id,
    String? shopId,
    String? ownerId,
    String? periodType,
    DateTime? periodStart,
    DateTime? periodEnd,
    String? currency,
    double? openingBalance,
    double? closingBalance,
    double? actualInflows,
    double? actualOutflows,
    double? projectedInflows,
    double? projectedOutflows,
    double? internalTransfersIn,
    double? internalTransfersOut,
    int? transactionCount,
    String? calculationType,
    String? cashStatus,
    String? notes,
    DateTime? calculatedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GtmCashflowModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      periodType: periodType ?? this.periodType,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      currency: currency ?? this.currency,
      openingBalance: openingBalance ?? this.openingBalance,
      closingBalance: closingBalance ?? this.closingBalance,
      actualInflows: actualInflows ?? this.actualInflows,
      actualOutflows: actualOutflows ?? this.actualOutflows,
      projectedInflows: projectedInflows ?? this.projectedInflows,
      projectedOutflows: projectedOutflows ?? this.projectedOutflows,
      internalTransfersIn:
          internalTransfersIn ?? this.internalTransfersIn,
      internalTransfersOut:
          internalTransfersOut ?? this.internalTransfersOut,
      transactionCount: transactionCount ?? this.transactionCount,
      calculationType: calculationType ?? this.calculationType,
      cashStatus: cashStatus ?? this.cashStatus,
      notes: notes ?? this.notes,
      calculatedAt: calculatedAt ?? this.calculatedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  double get netCashflow => 0.0;
}
