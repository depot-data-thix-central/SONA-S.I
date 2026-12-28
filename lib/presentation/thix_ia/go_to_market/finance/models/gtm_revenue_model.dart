// lib/presentation/thix_ia/go_to_market/finance/models/gtm_revenue_model.dart
//
// SONA S.I — GTM · Finance / Revenues
// income side of the ledger, symétrique de GtmExpenseModel.
//
// Règle d'or : SEULE une transaction income « posted » fait bouger
// received_amount. L'update direct de received_amount est interdit.
//
// Mapping table attendu (migration lot 2) : public.gtm_revenues
//   id uuid pk, shop_id uuid, owner_id uuid,
//   title text, description text, revenue_type text,
//   amount numeric, tax_amount numeric, total_amount numeric, received_amount numeric,
//   currency text, revenue_date timestamptz, due_date timestamptz, received_date timestamptz,
//   category_id uuid, account_id uuid, customer_id uuid, customer_name text,
//   invoice_id uuid, order_id uuid, reference text, external_reference text,
//   payment_method text, status text, source_type text, source_id uuid,
//   is_recurring bool, recurring_revenue_id uuid,
//   attachment_url text, notes text, created_by uuid,
//   created_at timestamptz, updated_at timestamptz.

class GtmRevenueModel {
  final String? id;
  final String shopId;
  final String ownerId;

  final String title;
  final String? description;

  /// sale | service | other | investment | refund
  final String revenueType;

  /// Montant hors taxes.
  final double amount;
  final double taxAmount;

  /// Montant total TTC.
  final double totalAmount;

  /// Montant déjà encaissé.
  final double receivedAmount;

  final String currency;

  final DateTime revenueDate;
  final DateTime? dueDate;
  final DateTime? receivedDate;

  final String? categoryId;
  final String? accountId;

  final String? customerId;
  final String? customerName;

  final String? invoiceId;
  final String? orderId;

  final String? reference;
  final String? externalReference;

  /// cash | bank_transfer | mobile_money | card | cheque | other
  final String? paymentMethod;

  /// pending | partially_received | received | overdue | cancelled
  final String status;

  /// Origine : invoice, order, manual, investment...
  final String? sourceType;
  final String? sourceId;

  final bool isRecurring;
  final String? recurringRevenueId;

  final String? attachmentUrl;
  final String? notes;

  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const GtmRevenueModel({
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.title,
    this.description,
    this.revenueType = other,
    required this.amount,
    this.taxAmount = 0,
    double? totalAmount,
    this.receivedAmount = 0,
    this.currency = defaultCurrency,
    required this.revenueDate,
    this.dueDate,
    this.receivedDate,
    this.categoryId,
    this.accountId,
    this.customerId,
    this.customerName,
    this.invoiceId,
    this.orderId,
    this.reference,
    this.externalReference,
    this.paymentMethod,
    this.status = pending,
    this.sourceType,
    this.sourceId,
    this.isRecurring = false,
    this.recurringRevenueId,
    this.attachmentUrl,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  }) : totalAmount = totalAmount ?? (amount + taxAmount);

  // ---------------------------------------------------------------------------
  // CONSTANTS
  // ---------------------------------------------------------------------------
  static const String sale = 'sale';
  static const String service = 'service';
  static const String other = 'other';
  static const String investment = 'investment';
  static const String refund = 'refund';

  static const String pending = 'pending';
  static const String partiallyReceived = 'partially_received';
  static const String received = 'received';
  static const String overdue = 'overdue';
  static const String cancelled = 'cancelled';

  static const List<String> revenueTypes = [
    sale,
    service,
    other,
    investment,
    refund,
  ];

  static const List<String> statuses = [
    pending,
    partiallyReceived,
    received,
    overdue,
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

  static const String defaultCurrency = 'USD';

  // ---------------------------------------------------------------------------
  // PARSING HELPERS
  // ---------------------------------------------------------------------------
  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  static String _string(
    Map<String, dynamic> json,
    String key, {
    String fallback = '',
  }) {
    final value = json[key];
    return value?.toString() ?? fallback;
  }

  static String? _nullableString(Map<String, dynamic> json, String key) {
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
    if (value is num) return _round2(value.toDouble());
    return _round2(double.tryParse(value?.toString() ?? '') ?? fallback);
  }

  static bool _bool(
    Map<String, dynamic> json,
    String key, {
    bool fallback = false,
  }) {
    final value = json[key];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';
    return fallback;
  }

  static DateTime? _date(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static String? _dateToJson(DateTime? value) =>
      value?.toUtc().toIso8601String();

  static String _safeEnum(
      dynamic value, List<String> allowed, String fallback) {
    final s = value?.toString() ?? '';
    return allowed.contains(s) ? s : fallback;
  }

  static String _currency(dynamic value) {
    final s = value?.toString().trim().toUpperCase() ?? '';
    return RegExp(r'^[A-Z]{3}$').hasMatch(s) ? s : defaultCurrency;
  }

  // ---------------------------------------------------------------------------
  // FACTORY
  // ---------------------------------------------------------------------------
  factory GtmRevenueModel.fromJson(Map<String, dynamic> json) {
    return GtmRevenueModel(
      id: _nullableString(json, 'id'),
      shopId: _string(json, 'shop_id'),
      ownerId: _string(json, 'owner_id'),
      title: _string(json, 'title'),
      description: _nullableString(json, 'description'),
      revenueType: _safeEnum(json['revenue_type'], revenueTypes, other),
      amount: _double(json, 'amount'),
      taxAmount: _double(json, 'tax_amount'),
      totalAmount:
          json['total_amount'] == null ? null : _double(json, 'total_amount'),
      receivedAmount: _double(json, 'received_amount'),
      currency: _currency(json['currency']),
      revenueDate: _date(json, 'revenue_date') ?? DateTime.now(),
      dueDate: _date(json, 'due_date'),
      receivedDate: _date(json, 'received_date'),
      categoryId: _nullableString(json, 'category_id'),
      accountId: _nullableString(json, 'account_id'),
      customerId: _nullableString(json, 'customer_id'),
      customerName: _nullableString(json, 'customer_name'),
      invoiceId: _nullableString(json, 'invoice_id'),
      orderId: _nullableString(json, 'order_id'),
      reference: _nullableString(json, 'reference'),
      externalReference: _nullableString(json, 'external_reference'),
      paymentMethod: _nullableString(json, 'payment_method'),
      status: _safeEnum(json['status'], statuses, pending),
      sourceType: _nullableString(json, 'source_type'),
      sourceId: _nullableString(json, 'source_id'),
      isRecurring: _bool(json, 'is_recurring'),
      recurringRevenueId: _nullableString(json, 'recurring_revenue_id'),
      attachmentUrl: _nullableString(json, 'attachment_url'),
      notes: _nullableString(json, 'notes'),
      createdBy: _nullableString(json, 'created_by'),
      createdAt: _date(json, 'created_at'),
      updatedAt: _date(json, 'updated_at'),
    );
  }

  /// Factory pratique pour une saisie manuelle.
  factory GtmRevenueModel.empty(
    String shopId,
    String ownerId, {
    String currency = defaultCurrency,
    String revenueType = sale,
  }) =>
      GtmRevenueModel(
        shopId: shopId,
        ownerId: ownerId,
        title: '',
        amount: 0,
        currency: currency,
        revenueDate: DateTime.now(),
        revenueType: revenueType,
        status: pending,
        sourceType: 'manual',
      );

  // ---------------------------------------------------------------------------
  // COMPUTED VALUES
  // ---------------------------------------------------------------------------
  double get calculatedTotal => _round2(amount + taxAmount);

  double get effectiveTotal =>
      totalAmount > 0 ? totalAmount : calculatedTotal;

  double get outstandingAmount {
    final remaining = _round2(effectiveTotal - receivedAmount);
    return remaining > 0 ? remaining : 0;
  }

  double get collectionPercentage {
    if (effectiveTotal <= 0) return 0;
    final percentage = receivedAmount / effectiveTotal * 100;
    return percentage.clamp(0, 100).toDouble();
  }

  bool get isFullyReceived =>
      receivedAmount >= effectiveTotal && effectiveTotal > 0;

  bool get isPartiallyReceived =>
      receivedAmount > 0 && receivedAmount < effectiveTotal;

  bool get isUnpaid => receivedAmount == 0;

  bool get isPending => status == pending;
  bool get isReceived => status == received;
  bool get isOverdue => status == overdue;
  bool get isCancelled => status == cancelled;

  bool get isRecurringRevenue => isRecurring;

  bool get hasOutstandingBalance => outstandingAmount > 0;

  bool get isSale => revenueType == sale;
  bool get isService => revenueType == service;
  bool get isInvestment => revenueType == investment;
  bool get isRefund => revenueType == refund;

  /// Distinction parent d'échéancier vs occurrence générée.
  bool get isRecurringParent =>
      isRecurring &&
      (recurringRevenueId == null || recurringRevenueId!.isEmpty);
  bool get isRecurringInstance =>
      isRecurring &&
      recurringRevenueId != null &&
      recurringRevenueId!.isNotEmpty;

  /// Seul le montant effectivement encaissé est une entrée de trésorerie.
  bool get hasReceivedMoney => receivedAmount > 0;

  /// Retard par JOUR calendaire : échéance < aujourd'hui (non reçu, non annulé).
  bool get isLatePayment {
    if (dueDate == null || isFullyReceived || isCancelled) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }

  int get daysOverdue {
    if (!isLatePayment || dueDate == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return today.difference(due).inDays;
  }

  bool shouldAlertOverdue({int thresholdDays = 7}) =>
      isLatePayment && daysOverdue >= thresholdDays;

  // ── Guards de transition / édition ──────────────────────────
  bool get canMarkReceived => !isCancelled && !isFullyReceived;
  bool get canCancel => status != received && status != cancelled;
  bool get canMarkOverdue => isLatePayment && !isCancelled && !isFullyReceived;
  bool get canReopen => isCancelled;
  bool get canEditFinancials => isPending;
  bool get canEditMetadata => !isCancelled;
  bool get canEdit => canEditFinancials || canEditMetadata;

  // ── Regroupement temporel (analytique) ──────────────────────
  String get monthKey =>
      '${revenueDate.year.toString().padLeft(4, '0')}-'
      '${revenueDate.month.toString().padLeft(2, '0')}';

  String get dayKey =>
      '${revenueDate.year.toString().padLeft(4, '0')}-'
      '${revenueDate.month.toString().padLeft(2, '0')}-'
      '${revenueDate.day.toString().padLeft(2, '0')}';

  String get quarterKey {
    final q = ((revenueDate.month - 1) ~/ 3) + 1;
    return '${revenueDate.year}-Q$q';
  }

  // ── Libellés UI ─────────────────────────────────────────────
  String get typeLabel => switch (revenueType) {
        sale => 'Vente',
        service => 'Service',
        investment => 'Investissement',
        refund => 'Remboursement',
        _ => 'Autre',
      };

  String get statusLabel => switch (status) {
        pending => 'En attente',
        partiallyReceived => 'Partiellement encaissé',
        received => 'Encaissé',
        overdue => 'En retard',
        _ => 'Annulé',
      };

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'title': title,
        'description': description,
        'revenue_type': revenueType,
        'amount': amount,
        'tax_amount': taxAmount,
        'total_amount': effectiveTotal,
        'received_amount': receivedAmount,
        'currency': currency,
        'revenue_date': _dateToJson(revenueDate),
        'due_date': _dateToJson(dueDate),
        'received_date': _dateToJson(receivedDate),
        'category_id': categoryId,
        'account_id': accountId,
        'customer_id': customerId,
        'customer_name': customerName,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'reference': reference,
        'external_reference': externalReference,
        'payment_method': paymentMethod,
        'status': status,
        'source_type': sourceType,
        'source_id': sourceId,
        'is_recurring': isRecurring,
        'recurring_revenue_id': recurringRevenueId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'created_by': createdBy,
        'created_at': _dateToJson(createdAt),
        'updated_at': _dateToJson(updatedAt),
      };

  Map<String, dynamic> toInsertJson() => {
        'shop_id': shopId,
        'owner_id': ownerId,
        'title': title,
        'description': description,
        'revenue_type': revenueType,
        'amount': _round2(amount),
        'tax_amount': _round2(taxAmount),
        'total_amount': _round2(effectiveTotal),
        'received_amount': _round2(receivedAmount),
        'currency': currency,
        'revenue_date': _dateToJson(revenueDate),
        'due_date': _dateToJson(dueDate),
        'received_date': _dateToJson(receivedDate),
        'category_id': categoryId,
        'account_id': accountId,
        'customer_id': customerId,
        'customer_name': customerName,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'reference': reference,
        'external_reference': externalReference,
        'payment_method': paymentMethod,
        'status': status,
        'source_type': sourceType,
        'source_id': sourceId,
        'is_recurring': isRecurring,
        'recurring_revenue_id': recurringRevenueId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'created_by': createdBy,
      };

  /// Un revenu partiellement ou intégralement encaissé ne peut plus voir ses
  /// montants modifiés : seuls les champs descriptifs restent éditables.
  Map<String, dynamic> toUpdateJson() {
    final payload = <String, dynamic>{
      'title': title,
      'description': description,
      'customer_name': customerName,
      'reference': reference,
      'external_reference': externalReference,
      'attachment_url': attachmentUrl,
      'notes': notes,
    };
    if (canEditFinancials) {
      payload.addAll({
        'revenue_type': revenueType,
        'amount': _round2(amount),
        'tax_amount': _round2(taxAmount),
        'total_amount': _round2(effectiveTotal),
        'currency': currency,
        'revenue_date': _dateToJson(revenueDate),
        'due_date': _dateToJson(dueDate),
        'category_id': categoryId,
        'account_id': accountId,
        'customer_id': customerId,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'payment_method': paymentMethod,
        'source_type': sourceType,
        'source_id': sourceId,
        'is_recurring': isRecurring,
        'recurring_revenue_id': recurringRevenueId,
      });
    }
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ── Payloads de transition (repo / RPC) ─────────────────────
  Map<String, dynamic> toMarkReceivedJson({DateTime? at}) => {
        'status': received,
        'received_date': (at ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  Map<String, dynamic> toCancelJson({DateTime? at}) => {
        'status': cancelled,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  Map<String, dynamic> toMarkOverdueJson({DateTime? at}) => {
        'status': overdue,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  Map<String, dynamic> toReopenJson({DateTime? at}) => {
        'status': pending,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------
  List<String> validate() {
    final errors = <String>[];

    if (shopId.trim().isEmpty) errors.add('Le shop est obligatoire.');
    if (ownerId.trim().isEmpty) errors.add('Le propriétaire est obligatoire.');
    if (title.trim().isEmpty) {
      errors.add('Le titre du revenu est obligatoire.');
    }
    if (!revenueTypes.contains(revenueType)) {
      errors.add('Type de revenu invalide.');
    }
    if (!statuses.contains(status)) errors.add('Statut du revenu invalide.');
    if (amount < 0 || !amount.isFinite) {
      errors.add('Le montant doit être positif ou égal à zéro.');
    }
    if (taxAmount < 0 || !taxAmount.isFinite) {
      errors.add('Le montant des taxes est invalide.');
    }
    if (totalAmount < 0 || !totalAmount.isFinite) {
      errors.add('Le montant total est invalide.');
    }
    if (receivedAmount < 0 || !receivedAmount.isFinite) {
      errors.add('Le montant encaissé est invalide.');
    }
    if (receivedAmount > effectiveTotal + 0.01) {
      errors.add('Le montant encaissé dépasse le montant total.');
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      errors.add('Devise invalide (3 lettres, ex. USD, CDF).');
    }
    if (paymentMethod != null && !paymentMethods.contains(paymentMethod)) {
      errors.add('Méthode de paiement invalide.');
    }
    if (status == received && receivedAmount < effectiveTotal - 0.01) {
      errors.add('Un revenu reçu doit être encaissé intégralement.');
    }
    if (status == partiallyReceived &&
        (receivedAmount <= 0 || receivedAmount >= effectiveTotal)) {
      errors.add('Le statut partiellement reçu est incohérent.');
    }
    if (status == pending && receivedAmount > 0) {
      errors.add(
        'Un revenu avec encaissement doit être partiellement reçu ou reçu.',
      );
    }
    if (status == overdue && receivedAmount >= effectiveTotal) {
      errors.add('Un revenu intégralement reçu ne peut être en retard.');
    }
    if (dueDate != null &&
        dueDate!.isBefore(
            DateTime(revenueDate.year, revenueDate.month, revenueDate.day))) {
      errors.add("La date d'échéance doit être postérieure à la date du revenu.");
    }
    if (revenueDate.isAfter(DateTime.now().add(const Duration(days: 1)))) {
      errors.add('La date du revenu ne peut pas être dans le futur.');
    }
    if ((sourceType == null) != (sourceId == null)) {
      errors.add('sourceType et sourceId doivent être fournis ensemble.');
    }
    // Un revenu manuel ne devrait pas être lié à une facture/commande.
    if (sourceType == 'manual' && (invoiceId != null || orderId != null)) {
      errors.add(
        'Un revenu manuel ne peut pas être lié à une facture ou commande.',
      );
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH (sentinelles pour effacer les nullables)
  // ---------------------------------------------------------------------------
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmRevenueModel copyWith({
    Object? id = _unset,
    String? shopId,
    String? ownerId,
    String? title,
    Object? description = _unset,
    String? revenueType,
    double? amount,
    double? taxAmount,
    double? totalAmount,
    double? receivedAmount,
    String? currency,
    DateTime? revenueDate,
    Object? dueDate = _unset,
    Object? receivedDate = _unset,
    Object? categoryId = _unset,
    Object? accountId = _unset,
    Object? customerId = _unset,
    Object? customerName = _unset,
    Object? invoiceId = _unset,
    Object? orderId = _unset,
    Object? reference = _unset,
    Object? externalReference = _unset,
    Object? paymentMethod = _unset,
    String? status,
    Object? sourceType = _unset,
    Object? sourceId = _unset,
    bool? isRecurring,
    Object? recurringRevenueId = _unset,
    Object? attachmentUrl = _unset,
    Object? notes = _unset,
    Object? createdBy = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
  }) {
    return GtmRevenueModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      title: title ?? this.title,
      description: _override<String>(description, this.description),
      revenueType: revenueType ?? this.revenueType,
      amount: amount ?? this.amount,
      taxAmount: taxAmount ?? this.taxAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      receivedAmount: receivedAmount ?? this.receivedAmount,
      currency: currency ?? this.currency,
      revenueDate: revenueDate ?? this.revenueDate,
      dueDate: _override<DateTime>(dueDate, this.dueDate),
      receivedDate: _override<DateTime>(receivedDate, this.receivedDate),
      categoryId: _override<String>(categoryId, this.categoryId),
      accountId: _override<String>(accountId, this.accountId),
      customerId: _override<String>(customerId, this.customerId),
      customerName: _override<String>(customerName, this.customerName),
      invoiceId: _override<String>(invoiceId, this.invoiceId),
      orderId: _override<String>(orderId, this.orderId),
      reference: _override<String>(reference, this.reference),
      externalReference:
          _override<String>(externalReference, this.externalReference),
      paymentMethod: _override<String>(paymentMethod, this.paymentMethod),
      status: status ?? this.status,
      sourceType: _override<String>(sourceType, this.sourceType),
      sourceId: _override<String>(sourceId, this.sourceId),
      isRecurring: isRecurring ?? this.isRecurring,
      recurringRevenueId:
          _override<String>(recurringRevenueId, this.recurringRevenueId),
      attachmentUrl: _override<String>(attachmentUrl, this.attachmentUrl),
      notes: _override<String>(notes, this.notes),
      createdBy: _override<String>(createdBy, this.createdBy),
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
    );
  }

  // ---------------------------------------------------------------------------
  // IDENTITÉ (entité = id)
  // ---------------------------------------------------------------------------
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GtmRevenueModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmRevenueModel(id: $id, title: $title, type: $revenueType, '
      'total: $effectiveTotal $currency, received: $receivedAmount, status: $status)';
}
