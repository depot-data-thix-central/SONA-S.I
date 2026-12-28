
// lib/presentation/thix_ia/go_to_market/finance/models/gtm_recurring_expense_model.dart

class GtmRecurringExpenseModel {
  final String? id;
  final String shopId;
  final String ownerId;

  final String title;
  final String? description;

  final double amount;
  final double taxAmount;
  final String currency;

  final String? categoryId;
  final String? accountId;
  final String? supplierId;
  final String? supplierName;

  /// daily | weekly | monthly | quarterly | yearly | custom
  final String frequency;

  /// Intervalle entre deux occurrences.
  /// Exemple : frequency=monthly, interval=2 signifie tous les deux mois.
  final int interval;

  /// Jour du mois (1 à 31), pour les fréquences mensuelles.
  final int? dayOfMonth;

  /// Jour de la semaine (1=lundi, 7=dimanche).
  final int? dayOfWeek;

  final DateTime startDate;
  final DateTime? endDate;
  final DateTime nextDueDate;
  final DateTime? lastGeneratedAt;

  /// Nombre maximal d'occurrences.
  final int? occurrenceLimit;

  /// Nombre d'occurrences déjà générées.
  /// Cette valeur est maintenue côté serveur.
  final int generatedCount;

  /// active | paused | completed | cancelled
  final String status;

  final bool autoGenerate;
  final bool requiresApproval;

  /// cash | bank_transfer | mobile_money | card | cheque | other
  final String? paymentMethod;

  final String? reference;
  final String? notes;
  final String? createdBy;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const GtmRecurringExpenseModel({
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.title,
    this.description,
    required this.amount,
    this.taxAmount = 0,
    this.currency = 'USD',
    this.categoryId,
    this.accountId,
    this.supplierId,
    this.supplierName,
    this.frequency = monthly,
    this.interval = 1,
    this.dayOfMonth,
    this.dayOfWeek,
    required this.startDate,
    this.endDate,
    required this.nextDueDate,
    this.lastGeneratedAt,
    this.occurrenceLimit,
    this.generatedCount = 0,
    this.status = active,
    this.autoGenerate = true,
    this.requiresApproval = true,
    this.paymentMethod,
    this.reference,
    this.notes,
    this.createdBy,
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

  static const String active = 'active';
  static const String paused = 'paused';
  static const String completed = 'completed';
  static const String cancelled = 'cancelled';

  static const List<String> frequencies = [
    daily,
    weekly,
    monthly,
    quarterly,
    yearly,
    custom,
  ];

  static const List<String> statuses = [
    active,
    paused,
    completed,
    cancelled,
  ];

  static const List<String> paymentMethods = [
    'cash',
    'bank_transfer',
    'mobile_money',
    'card',
    'cheque',
    'other',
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

  static int? _nullableInt(
    Map<String, dynamic> json,
    String key,
  ) {
    final value = json[key];
    if (value == null) return null;

    if (value is num) return value.toInt();

    return int.tryParse(value.toString());
  }

  static bool _bool(
    Map<String, dynamic> json,
    String key, {
    bool fallback = false,
  }) {
    final value = json[key];

    if (value is bool) return value;
    if (value is num) return value != 0;

    if (value is String) {
      return value.toLowerCase() == 'true';
    }

    return fallback;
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

  static String _dateToJson(DateTime? value) {
    return value?.toUtc().toIso8601String() ?? '';
  }

  // ---------------------------------------------------------------------------
  // FACTORY
  // ---------------------------------------------------------------------------

  factory GtmRecurringExpenseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return GtmRecurringExpenseModel(
      id: _nullableString(json, 'id'),
      shopId: _string(json, 'shop_id'),
      ownerId: _string(json, 'owner_id'),
      title: _string(json, 'title'),
      description: _nullableString(json, 'description'),
      amount: _double(json, 'amount'),
      taxAmount: _double(json, 'tax_amount'),
      currency: _string(json, 'currency', fallback: 'USD'),
      categoryId: _nullableString(json, 'category_id'),
      accountId: _nullableString(json, 'account_id'),
      supplierId: _nullableString(json, 'supplier_id'),
      supplierName: _nullableString(json, 'supplier_name'),
      frequency: _string(
        json,
        'frequency',
        fallback: monthly,
      ),
      interval: _int(json, 'interval', fallback: 1),
      dayOfMonth: _nullableInt(json, 'day_of_month'),
      dayOfWeek: _nullableInt(json, 'day_of_week'),
      startDate: _date(json, 'start_date') ?? DateTime.now(),
      endDate: _date(json, 'end_date'),
      nextDueDate: _date(json, 'next_due_date') ?? DateTime.now(),
      lastGeneratedAt: _date(json, 'last_generated_at'),
      occurrenceLimit: _nullableInt(json, 'occurrence_limit'),
      generatedCount: _int(json, 'generated_count'),
      status: _string(
        json,
        'status',
        fallback: active,
      ),
      autoGenerate: _bool(
        json,
        'auto_generate',
        fallback: true,
      ),
      requiresApproval: _bool(
        json,
        'requires_approval',
        fallback: true,
      ),
      paymentMethod: _nullableString(json, 'payment_method'),
      reference: _nullableString(json, 'reference'),
      notes: _nullableString(json, 'notes'),
      createdBy: _nullableString(json, 'created_by'),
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
      'title': title,
      'description': description,
      'amount': amount,
      'tax_amount': taxAmount,
      'currency': currency,
      'category_id': categoryId,
      'account_id': accountId,
      'supplier_id': supplierId,
      'supplier_name': supplierName,
      'frequency': frequency,
      'interval': interval,
      'day_of_month': dayOfMonth,
      'day_of_week': dayOfWeek,
      'start_date': _dateToJson(startDate),
      'end_date': endDate?.toUtc().toIso8601String(),
      'next_due_date': _dateToJson(nextDueDate),
      'occurrence_limit': occurrenceLimit,
      'status': status,
      'auto_generate': autoGenerate,
      'requires_approval': requiresApproval,
      'payment_method': paymentMethod,
      'reference': reference,
      'notes': notes,
      'created_by': createdBy,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'title': title,
      'description': description,
      'amount': amount,
      'tax_amount': taxAmount,
      'currency': currency,
      'category_id': categoryId,
      'account_id': accountId,
      'supplier_id': supplierId,
      'supplier_name': supplierName,
      'frequency': frequency,
      'interval': interval,
      'day_of_month': dayOfMonth,
      'day_of_week': dayOfWeek,
      'start_date': _dateToJson(startDate),
      'end_date': endDate?.toUtc().toIso8601String(),
      'occurrence_limit': occurrenceLimit,
      'auto_generate': autoGenerate,
      'requires_approval': requiresApproval,
      'payment_method': paymentMethod,
      'reference': reference,
      'notes': notes,
    };
  }

  // ---------------------------------------------------------------------------
  // COMPUTED VALUES
  // ---------------------------------------------------------------------------

  double get totalAmount => amount + taxAmount;

  bool get isActive => status == active;

  bool get isPaused => status == paused;

  bool get isCompleted => status == completed;

  bool get isCancelled => status == cancelled;

  bool get hasEndDate => endDate != null;

  bool get hasOccurrenceLimit => occurrenceLimit != null;

  bool get hasReachedOccurrenceLimit =>
      occurrenceLimit != null &&
      generatedCount >= occurrenceLimit!;

  bool get isExpired =>
      endDate != null &&
      DateTime.now().isAfter(endDate!);

  bool get isDue =>
      isActive &&
      !hasReachedOccurrenceLimit &&
      !isExpired &&
      !DateTime.now().isBefore(nextDueDate);

  bool get canGenerate =>
      isActive &&
      autoGenerate &&
      !hasReachedOccurrenceLimit &&
      !isExpired;

  int get remainingOccurrences {
    if (occurrenceLimit == null) return -1;

    final remaining = occurrenceLimit! - generatedCount;
    return remaining > 0 ? remaining : 0;
  }

  bool get isMonthly => frequency == monthly;

  bool get isWeekly => frequency == weekly;

  bool get isYearly => frequency == yearly;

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

    if (title.trim().isEmpty) {
      errors.add('Le titre de la dépense est obligatoire.');
    }

    if (amount <= 0 || !amount.isFinite) {
      errors.add('Le montant doit être supérieur à zéro.');
    }

    if (taxAmount < 0 || !taxAmount.isFinite) {
      errors.add('Le montant des taxes est invalide.');
    }

    if (currency.trim().isEmpty) {
      errors.add('La devise est obligatoire.');
    }

    if (!frequencies.contains(frequency)) {
      errors.add('La fréquence est invalide.');
    }

    if (!statuses.contains(status)) {
      errors.add('Le statut est invalide.');
    }

    if (interval < 1) {
      errors.add('L’intervalle doit être au minimum de 1.');
    }

    if (dayOfMonth != null &&
        (dayOfMonth! < 1 || dayOfMonth! > 31)) {
      errors.add('Le jour du mois doit être compris entre 1 et 31.');
    }

    if (dayOfWeek != null &&
        (dayOfWeek! < 1 || dayOfWeek! > 7)) {
      errors.add('Le jour de la semaine doit être compris entre 1 et 7.');
    }

    if (frequency == weekly && dayOfWeek == null) {
      errors.add('Le jour de la semaine est obligatoire.');
    }

    if (frequency == monthly && dayOfMonth == null) {
      errors.add('Le jour du mois est obligatoire.');
    }

    if (endDate != null && !endDate!.isAfter(startDate)) {
      errors.add('La date de fin doit être après la date de début.');
    }

    if (nextDueDate.isBefore(startDate)) {
      errors.add('La prochaine échéance ne peut précéder le début.');
    }

    if (occurrenceLimit != null && occurrenceLimit! < 1) {
      errors.add('Le nombre d’occurrences doit être supérieur à zéro.');
    }

    if (generatedCount < 0) {
      errors.add('Le nombre d’occurrences générées est invalide.');
    }

    if (occurrenceLimit != null &&
        generatedCount > occurrenceLimit!) {
      errors.add('Le nombre généré dépasse la limite prévue.');
    }

    if (paymentMethod != null &&
        !paymentMethods.contains(paymentMethod)) {
      errors.add('La méthode de paiement est invalide.');
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH
  // ---------------------------------------------------------------------------

  GtmRecurringExpenseModel copyWith({
    String? id,
    String? shopId,
    String? ownerId,
    String? title,
    String? description,
    double? amount,
    double? taxAmount,
    String? currency,
    String? categoryId,
    String? accountId,
    String? supplierId,
    String? supplierName,
    String? frequency,
    int? interval,
    int? dayOfMonth,
    int? dayOfWeek,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? nextDueDate,
    DateTime? lastGeneratedAt,
    int? occurrenceLimit,
    int? generatedCount,
    String? status,
    bool? autoGenerate,
    bool? requiresApproval,
    String? paymentMethod,
    String? reference,
    String? notes,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GtmRecurringExpenseModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      title: title ?? this.title,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      taxAmount: taxAmount ?? this.taxAmount,
      currency: currency ?? this.currency,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      supplierId: supplierId ?? this.supplierId,
      supplierName: supplierName ?? this.supplierName,
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      lastGeneratedAt: lastGeneratedAt ?? this.lastGeneratedAt,
      occurrenceLimit: occurrenceLimit ?? this.occurrenceLimit,
      generatedCount: generatedCount ?? this.generatedCount,
      status: status ?? this.status,
      autoGenerate: autoGenerate ?? this.autoGenerate,
      requiresApproval: requiresApproval ?? this.requiresApproval,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      reference: reference ?? this.reference,
      notes: notes ?? this.notes,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
