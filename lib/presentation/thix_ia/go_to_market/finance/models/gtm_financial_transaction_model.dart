// lib/presentation/thix_ia/go_to_market/finance/models/gtm_financial_transaction_model.dart
//
// NYIKA IA — GTM · Finance / Transactions (grand livre)
// income | expense | transfer | adjustment  ×  inflow | outflow | internal
// status : pending | posted | reversed | cancelled
//
// Règle d'or : SEULE une transaction « posted » fait bouger les soldes.
// Un transfert = deux jambes liées (source -amount, destination +amount),
// impact cashflow net = 0. Une contre-passation = createReversal().
//
// Mapping table attendu (migration lot 2) : public.gtm_financial_transactions
//   id uuid pk, shop_id uuid, owner_id uuid,
//   transaction_type text, flow text, account_id uuid, related_account_id uuid,
//   amount numeric, currency text, transaction_date timestamptz,
//   description text, reference text, external_reference text,
//   category_id uuid, expense_id uuid, revenue_id uuid, invoice_id uuid,
//   order_id uuid, supplier_id uuid, customer_id uuid,
//   payment_method text, status text, source_type text, source_id uuid,
//   attachment_url text, notes text, created_by uuid,
//   created_at timestamptz, updated_at timestamptz,
//   posted_at timestamptz, reversed_at timestamptz, reversal_of_id uuid (self-ref).

class GtmFinancialTransactionModel {
  final String? id;
  final String shopId;
  final String ownerId;

  /// income | expense | transfer | adjustment
  final String transactionType;

  /// inflow | outflow | internal
  final String flow;

  /// Compte débité ou crédité selon le type et le flux.
  final String accountId;

  /// Obligatoire pour un transfert interne.
  final String? relatedAccountId;

  final double amount;
  final String currency;
  final DateTime transactionDate;

  final String? description;
  final String? reference;
  final String? externalReference;

  final String? categoryId;
  final String? expenseId;
  final String? revenueId;
  final String? invoiceId;
  final String? orderId;
  final String? supplierId;
  final String? customerId;

  /// cash | bank_transfer | mobile_money | card | cheque | other
  final String? paymentMethod;

  /// pending | posted | reversed | cancelled
  final String status;

  /// Origine : expense, invoice, order, manual, reversal...
  final String? sourceType;
  final String? sourceId;

  final String? attachmentUrl;
  final String? notes;

  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final DateTime? postedAt;
  final DateTime? reversedAt;

  /// Transaction originale en cas de contre-écriture.
  final String? reversalOfId;

  const GtmFinancialTransactionModel({
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.transactionType,
    required this.flow,
    required this.accountId,
    this.relatedAccountId,
    required this.amount,
    required this.currency,
    required this.transactionDate,
    this.description,
    this.reference,
    this.externalReference,
    this.categoryId,
    this.expenseId,
    this.revenueId,
    this.invoiceId,
    this.orderId,
    this.supplierId,
    this.customerId,
    this.paymentMethod,
    this.status = pending,
    this.sourceType,
    this.sourceId,
    this.attachmentUrl,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.postedAt,
    this.reversedAt,
    this.reversalOfId,
  });

  // ---------------------------------------------------------------------------
  // CONSTANTS
  // ---------------------------------------------------------------------------
  static const String income = 'income';
  static const String expense = 'expense';
  static const String transfer = 'transfer';
  static const String adjustment = 'adjustment';

  static const String inflow = 'inflow';
  static const String outflow = 'outflow';
  static const String internal = 'internal';

  static const String pending = 'pending';
  static const String posted = 'posted';
  static const String reversed = 'reversed';
  static const String cancelled = 'cancelled';

  static const List<String> transactionTypes = [
    income,
    expense,
    transfer,
    adjustment,
  ];

  static const List<String> flows = [inflow, outflow, internal];

  static const List<String> statuses = [pending, posted, reversed, cancelled];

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

  static String _string(Map<String, dynamic> json, String key,
      {String fallback = ''}) {
    final value = json[key];
    if (value == null) return fallback;
    return value.toString();
  }

  static String? _nullableString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double _double(Map<String, dynamic> json, String key,
      {double fallback = 0}) {
    final value = json[key];
    if (value is num) return _round2(value.toDouble());
    return _round2(double.tryParse(value?.toString() ?? '') ?? fallback);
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
  factory GtmFinancialTransactionModel.fromJson(Map<String, dynamic> json) {
    return GtmFinancialTransactionModel(
      id: _nullableString(json, 'id'),
      shopId: _string(json, 'shop_id'),
      ownerId: _string(json, 'owner_id'),
      transactionType:
          _safeEnum(json['transaction_type'], transactionTypes, adjustment),
      flow: _safeEnum(json['flow'], flows, inflow),
      accountId: _string(json, 'account_id'),
      relatedAccountId: _nullableString(json, 'related_account_id'),
      amount: _double(json, 'amount'),
      currency: _currency(json['currency']),
      transactionDate: _date(json, 'transaction_date') ?? DateTime.now(),
      description: _nullableString(json, 'description'),
      reference: _nullableString(json, 'reference'),
      externalReference: _nullableString(json, 'external_reference'),
      categoryId: _nullableString(json, 'category_id'),
      expenseId: _nullableString(json, 'expense_id'),
      revenueId: _nullableString(json, 'revenue_id'),
      invoiceId: _nullableString(json, 'invoice_id'),
      orderId: _nullableString(json, 'order_id'),
      supplierId: _nullableString(json, 'supplier_id'),
      customerId: _nullableString(json, 'customer_id'),
      paymentMethod: _nullableString(json, 'payment_method'),
      status: _safeEnum(json['status'], statuses, pending),
      sourceType: _nullableString(json, 'source_type'),
      sourceId: _nullableString(json, 'source_id'),
      attachmentUrl: _nullableString(json, 'attachment_url'),
      notes: _nullableString(json, 'notes'),
      createdBy: _nullableString(json, 'created_by'),
      createdAt: _date(json, 'created_at'),
      updatedAt: _date(json, 'updated_at'),
      postedAt: _date(json, 'posted_at'),
      reversedAt: _date(json, 'reversed_at'),
      reversalOfId: _nullableString(json, 'reversal_of_id'),
    );
  }

  /// Factory pratique pour une saisie manuelle.
  factory GtmFinancialTransactionModel.empty(
    String shopId,
    String ownerId, {
    String accountId = '',
    String currency = defaultCurrency,
    String transactionType = expense,
    String flow = outflow,
  }) =>
      GtmFinancialTransactionModel(
        shopId: shopId,
        ownerId: ownerId,
        transactionType: transactionType,
        flow: flow,
        accountId: accountId,
        amount: 0,
        currency: currency,
        transactionDate: DateTime.now(),
        status: pending,
        sourceType: 'manual',
      );

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'transaction_type': transactionType,
        'flow': flow,
        'account_id': accountId,
        'related_account_id': relatedAccountId,
        'amount': amount,
        'currency': currency,
        'transaction_date': _dateToJson(transactionDate),
        'description': description,
        'reference': reference,
        'external_reference': externalReference,
        'category_id': categoryId,
        'expense_id': expenseId,
        'revenue_id': revenueId,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'supplier_id': supplierId,
        'customer_id': customerId,
        'payment_method': paymentMethod,
        'status': status,
        'source_type': sourceType,
        'source_id': sourceId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'created_by': createdBy,
        'created_at': _dateToJson(createdAt),
        'updated_at': _dateToJson(updatedAt),
        'posted_at': _dateToJson(postedAt),
        'reversed_at': _dateToJson(reversedAt),
        'reversal_of_id': reversalOfId,
      };

  Map<String, dynamic> toInsertJson() => {
        'shop_id': shopId,
        'owner_id': ownerId,
        'transaction_type': transactionType,
        'flow': flow,
        'account_id': accountId,
        'related_account_id': relatedAccountId,
        'amount': _round2(amount),
        'currency': currency,
        'transaction_date': _dateToJson(transactionDate),
        'description': description,
        'reference': reference,
        'external_reference': externalReference,
        'category_id': categoryId,
        'expense_id': expenseId,
        'revenue_id': revenueId,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'supplier_id': supplierId,
        'customer_id': customerId,
        'payment_method': paymentMethod,
        'status': status,
        'source_type': sourceType,
        'source_id': sourceId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'created_by': createdBy,
        'posted_at': _dateToJson(postedAt),
        'reversed_at': _dateToJson(reversedAt),
        'reversal_of_id': reversalOfId,
      };

  /// Une transaction postée/contre-passée/annulée ne peut plus voir ses
  /// montants/comptes modifiés : seuls les champs descriptifs restent éditables.
  Map<String, dynamic> toUpdateJson() {
    final payload = <String, dynamic>{
      'description': description,
      'reference': reference,
      'external_reference': externalReference,
      'attachment_url': attachmentUrl,
      'notes': notes,
    };
    if (canEditFinancials) {
      payload.addAll({
        'transaction_type': transactionType,
        'flow': flow,
        'account_id': accountId,
        'related_account_id': relatedAccountId,
        'amount': _round2(amount),
        'currency': currency,
        'transaction_date': _dateToJson(transactionDate),
        'category_id': categoryId,
        'expense_id': expenseId,
        'revenue_id': revenueId,
        'invoice_id': invoiceId,
        'order_id': orderId,
        'supplier_id': supplierId,
        'customer_id': customerId,
        'payment_method': paymentMethod,
        'source_type': sourceType,
        'source_id': sourceId,
      });
    }
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ── Payloads de transition (repo / RPC) ─────────────────────
  Map<String, dynamic> toPostJson({DateTime? at}) => {
        'status': posted,
        'posted_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  Map<String, dynamic> toCancelJson({DateTime? at}) => {
        'status': cancelled,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  Map<String, dynamic> toReverseJson({DateTime? at}) => {
        'status': reversed,
        'reversed_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  // ---------------------------------------------------------------------------
  // BUSINESS RULES
  // ---------------------------------------------------------------------------
  bool get isIncome => transactionType == income;
  bool get isExpense => transactionType == expense;
  bool get isTransfer => transactionType == transfer;
  bool get isAdjustment => transactionType == adjustment;

  bool get isInflow => flow == inflow;
  bool get isOutflow => flow == outflow;
  bool get isInternal => flow == internal;

  bool get isPending => status == pending;
  bool get isPosted => status == posted;
  bool get isReversed => status == reversed;
  bool get isCancelled => status == cancelled;

  bool get isReversal => reversalOfId != null && reversalOfId!.isNotEmpty;

  bool get affectsCashBalance => isPosted;

  /// Un transfert ne constitue jamais un revenu.
  bool get countsAsRevenue => isIncome && isPosted;

  /// Un transfert ne constitue jamais une dépense.
  bool get countsAsExpense => isExpense && isPosted;

  bool get isValidTransfer =>
      isTransfer &&
      isInternal &&
      relatedAccountId != null &&
      relatedAccountId != accountId;

  // ── Guards de transition / édition ──────────────────────────
  bool get canPost => isPending;
  bool get canCancel => isPending;
  bool get canReverse => isPosted;
  bool get canEditFinancials => isPending;
  bool get canEditMetadata => !isCancelled;

  /// Montant signé pour le compte principal (transfert = 0 net).
  double get signedAmount {
    if (flow == inflow) return _round2(amount);
    if (flow == outflow) return _round2(-amount);
    return 0;
  }

  /// Impact cashflow net (un transfert interne ne change pas le cash global).
  double get netCashImpact => !isPosted ? 0 : (isInternal ? 0 : signedAmount);

  /// Montant signé vu d'un compte donné (gère les 2 jambes d'un transfert).
  double amountForAccount(String acc) {
    if (isTransfer) {
      if (acc == accountId) return _round2(-amount);
      if (acc == relatedAccountId) return _round2(amount);
      return 0;
    }
    if (acc != accountId) return 0;
    return signedAmount;
  }

  // ── Regroupement temporel (analytique) ──────────────────────
  String get monthKey =>
      '${transactionDate.year.toString().padLeft(4, '0')}-'
      '${transactionDate.month.toString().padLeft(2, '0')}';

  String get dayKey =>
      '${transactionDate.year.toString().padLeft(4, '0')}-'
      '${transactionDate.month.toString().padLeft(2, '0')}-'
      '${transactionDate.day.toString().padLeft(2, '0')}';

  // ── Libellés UI ─────────────────────────────────────────────
  String get typeLabel => switch (transactionType) {
        income => 'Revenu',
        expense => 'Dépense',
        transfer => 'Transfert',
        _ => 'Ajustement',
      };

  String get flowLabel => switch (flow) {
        inflow => 'Entrée',
        outflow => 'Sortie',
        _ => 'Interne',
      };

  String get statusLabel => switch (status) {
        pending => 'En attente',
        posted => 'Comptabilisée',
        reversed => 'Contre-passée',
        _ => 'Annulée',
      };

  // ---------------------------------------------------------------------------
  // CONTRE-PASSATION (contre-écriture comptable)
  // ---------------------------------------------------------------------------
  /// Produit la transaction inverse (pending) liée à celle-ci via reversalOfId.
  /// Pour un transfert, les comptes source/destination sont permutés.
  GtmFinancialTransactionModel createReversal({DateTime? at, String? by}) {
    final now = at ?? DateTime.now();
    final invertedFlow = flow == inflow
        ? outflow
        : (flow == outflow ? inflow : internal);
    final swap = isTransfer;
    return copyWith(
      id: null,
      flow: invertedFlow,
      accountId: swap ? relatedAccountId : accountId,
      relatedAccountId: swap ? accountId : relatedAccountId,
      transactionDate: now,
      description: 'Contre-passation de ${reference ?? id ?? ''}'.trim(),
      status: pending,
      sourceType: 'reversal',
      sourceId: id,
      reversalOfId: id,
      postedAt: null,
      reversedAt: null,
      createdAt: null,
      updatedAt: null,
      createdBy: by,
    );
  }

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------
  List<String> validate() {
    final errors = <String>[];

    if (shopId.trim().isEmpty) errors.add('Le shop est obligatoire.');
    if (ownerId.trim().isEmpty) errors.add('Le propriétaire est obligatoire.');
    if (!transactionTypes.contains(transactionType)) {
      errors.add('Type de transaction invalide.');
    }
    if (!flows.contains(flow)) errors.add('Flux financier invalide.');
    if (accountId.trim().isEmpty) {
      errors.add('Le compte financier est obligatoire.');
    }
    if (amount <= 0 || !amount.isFinite) {
      errors.add('Le montant doit être supérieur à zéro.');
    }
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      errors.add('Devise invalide (3 lettres, ex. USD, CDF).');
    }
    if (!statuses.contains(status)) errors.add('Statut de transaction invalide.');
    if (paymentMethod != null && !paymentMethods.contains(paymentMethod)) {
      errors.add('Méthode de paiement invalide.');
    }

    if (transactionType == income && flow != inflow) {
      errors.add('Un revenu doit être une entrée de fonds.');
    }
    if (transactionType == expense && flow != outflow) {
      errors.add('Une dépense doit être une sortie de fonds.');
    }

    if (transactionType == transfer) {
      if (flow != internal) {
        errors.add('Un transfert doit utiliser le flux internal.');
      }
      if (relatedAccountId == null || relatedAccountId!.trim().isEmpty) {
        errors.add('Le compte destinataire est obligatoire.');
      } else if (relatedAccountId == accountId) {
        errors.add('Les comptes source et destination doivent différer.');
      }
    } else if (flow == internal) {
      errors.add('Le flux internal est réservé aux transferts.');
    }

    if (transactionType == adjustment &&
        flow != inflow &&
        flow != outflow) {
      errors.add('Un ajustement doit être une entrée ou une sortie.');
    }

    if (isPosted && postedAt == null) {
      errors.add('La date de comptabilisation est obligatoire.');
    }
    if (status == reversed && reversedAt == null) {
      errors.add('La date de contre-passation est obligatoire.');
    }
    if (reversalOfId != null && reversalOfId == id) {
      errors.add('Une transaction ne peut pas s’annuler elle-même.');
    }
    if ((sourceType == null) != (sourceId == null)) {
      errors.add('sourceType et sourceId doivent être fournis ensemble.');
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH (sentinelles pour effacer les nullables)
  // ---------------------------------------------------------------------------
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmFinancialTransactionModel copyWith({
    Object? id = _unset,
    String? shopId,
    String? ownerId,
    String? transactionType,
    String? flow,
    String? accountId,
    Object? relatedAccountId = _unset,
    double? amount,
    String? currency,
    DateTime? transactionDate,
    Object? description = _unset,
    Object? reference = _unset,
    Object? externalReference = _unset,
    Object? categoryId = _unset,
    Object? expenseId = _unset,
    Object? revenueId = _unset,
    Object? invoiceId = _unset,
    Object? orderId = _unset,
    Object? supplierId = _unset,
    Object? customerId = _unset,
    Object? paymentMethod = _unset,
    String? status,
    Object? sourceType = _unset,
    Object? sourceId = _unset,
    Object? attachmentUrl = _unset,
    Object? notes = _unset,
    Object? createdBy = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
    Object? postedAt = _unset,
    Object? reversedAt = _unset,
    Object? reversalOfId = _unset,
  }) {
    return GtmFinancialTransactionModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      transactionType: transactionType ?? this.transactionType,
      flow: flow ?? this.flow,
      accountId: accountId ?? this.accountId,
      relatedAccountId:
          _override<String>(relatedAccountId, this.relatedAccountId),
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      transactionDate: transactionDate ?? this.transactionDate,
      description: _override<String>(description, this.description),
      reference: _override<String>(reference, this.reference),
      externalReference:
          _override<String>(externalReference, this.externalReference),
      categoryId: _override<String>(categoryId, this.categoryId),
      expenseId: _override<String>(expenseId, this.expenseId),
      revenueId: _override<String>(revenueId, this.revenueId),
      invoiceId: _override<String>(invoiceId, this.invoiceId),
      orderId: _override<String>(orderId, this.orderId),
      supplierId: _override<String>(supplierId, this.supplierId),
      customerId: _override<String>(customerId, this.customerId),
      paymentMethod: _override<String>(paymentMethod, this.paymentMethod),
      status: status ?? this.status,
      sourceType: _override<String>(sourceType, this.sourceType),
      sourceId: _override<String>(sourceId, this.sourceId),
      attachmentUrl: _override<String>(attachmentUrl, this.attachmentUrl),
      notes: _override<String>(notes, this.notes),
      createdBy: _override<String>(createdBy, this.createdBy),
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
      postedAt: _override<DateTime>(postedAt, this.postedAt),
      reversedAt: _override<DateTime>(reversedAt, this.reversedAt),
      reversalOfId: _override<String>(reversalOfId, this.reversalOfId),
    );
  }

  // ---------------------------------------------------------------------------
  // IDENTITÉ (entité = id)
  // ---------------------------------------------------------------------------
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GtmFinancialTransactionModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmFinancialTransactionModel(id: $id, type: $transactionType, '
      'flow: $flow, amount: $amount $currency, status: $status)';
}
