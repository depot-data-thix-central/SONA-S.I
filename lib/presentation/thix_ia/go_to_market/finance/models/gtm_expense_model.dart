// lib/presentation/thix_ia/go_to_market/expenses/gtm_expense_model.dart
// SONA S.I — GTM · Expense Management
// Contrat de données entre Flutter, Supabase (public.gtm_expenses) et Finance.
//
// Les statuts de validation (approval) et de paiement (payment) sont SÉPARÉS :
// une dépense peut être approuvée sans être encore payée.
//
// Mapping table attendu (migration lot 2) :
//   id uuid pk, shop_id uuid, owner_id uuid,
//   title text, description text,
//   amount numeric, tax_amount numeric, total_amount numeric, amount_paid numeric,
//   currency text,
//   expense_date timestamptz, due_date timestamptz, payment_date timestamptz,
//   category_id uuid, account_id uuid, supplier_id uuid, supplier_name text,
//   reference text, payment_method text, payment_status text,
//   approval_status text, approved_by uuid, approved_at timestamptz, rejected_reason text,
//   is_recurring bool, recurring_expense_id uuid,
//   attachment_url text, notes text,
//   created_at timestamptz, updated_at timestamptz.

class GtmExpenseModel {

  static const String paymentUnpaid = 'unpaid';
  static const String paymentPartiallyPaid = 'partially_paid';
  static const String paymentPaid = 'paid';
  static const String paymentCancelled = 'cancelled';

  static const String paymentOverdue = 'overdue';
  static const String methodCash = 'cash';
  static const String methodBankTransfer = 'bank_transfer';
  static const String methodMobileMoney = 'mobile_money';
  static const String methodCard = 'card';
  static const String methodCheque = 'cheque';
  static const String methodOther = 'other';


  static const String approvalDraft = 'draft';
  static const String approvalPending = 'pending';
  static const String approvalApproved = 'approved';
  static const String approvalRejected = 'rejected';

  const GtmExpenseModel({
    this.id,
    required this.shopId,
    this.ownerId,
    required this.title,
    this.description,
    required this.amount,
    this.taxAmount = 0,
    this.totalAmount,
    this.amountPaid = 0,
    required this.currency,
    required this.expenseDate,
    this.dueDate,
    this.paymentDate,
    this.categoryId,
    this.accountId,
    this.supplierId,
    this.supplierName,
    this.reference,
    this.paymentMethod,
    this.approvalStatus = 'pending',
    this.paymentStatus = 'unpaid',
    this.isRecurring = false,
    this.recurringExpenseId,
    this.attachmentUrl,
    this.notes,
    this.approvedBy,
    this.approvedAt,
    this.rejectedReason,
    this.createdAt,
    this.updatedAt,
  });

  // ── Identifiants ────────────────────────────────────────────
  final String? id;
  final String shopId;
  final String? ownerId;

  // ── Informations principales ────────────────────────────────
  final String title;
  final String? description;

  // ── Montants ────────────────────────────────────────────────
  final double amount;
  final double taxAmount;
  final double? totalAmount;
  final double amountPaid;
  final String currency;

  // ── Dates ───────────────────────────────────────────────────
  final DateTime expenseDate;
  final DateTime? dueDate;
  final DateTime? paymentDate;

  // ── Relations GTM ───────────────────────────────────────────
  final String? categoryId;
  final String? accountId;
  final String? supplierId;
  final String? supplierName;

  // ── Paiement ────────────────────────────────────────────────
  final String? reference;
  final String? paymentMethod;
  final String paymentStatus;

  // ── Validation ──────────────────────────────────────────────
  final String approvalStatus;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectedReason;

  // ── Récurrence ──────────────────────────────────────────────
  final bool isRecurring;
  final String? recurringExpenseId;

  // ── Justificatifs / notes ───────────────────────────────────
  final String? attachmentUrl;
  final String? notes;

  // ── Métadonnées ─────────────────────────────────────────────
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // ═══════════════════════════════════════════════════════════
  // CONSTANTS
  // ═══════════════════════════════════════════════════════════
  static const List<String> approvalStatuses = [
    'draft',
    'pending',
    'approved',
    'rejected',
  ];

  static const List<String> paymentStatuses = [
    'unpaid',
    'partially_paid',
    'paid',
    'overdue',
    'cancelled',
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

  // ═══════════════════════════════════════════════════════════
  // COMPUTED VALUES
  // ═══════════════════════════════════════════════════════════
  double get calculatedTotal => _round2(amount + taxAmount);

  double get effectiveTotal => totalAmount ?? calculatedTotal;

  double get balanceDue =>
      _round2((effectiveTotal - amountPaid).clamp(0, double.infinity));

  bool get isPaid => paymentStatus == 'paid';
  bool get isUnpaid => paymentStatus == 'unpaid';
  bool get isCancelled => paymentStatus == 'cancelled';
  bool get isPartiallyPaid =>
      paymentStatus == 'partially_paid' ||
      (amountPaid > 0 && balanceDue > 0);

  bool get isApproved => approvalStatus == 'approved';
  bool get isPending => approvalStatus == 'pending';
  bool get isRejected => approvalStatus == 'rejected';
  bool get isDraft => approvalStatus == 'draft';
  bool get canSubmit => isDraft;
  bool get canReopen => isRejected || isCancelled;

  /// ✅ Retard par JOUR calendaire (échéance aujourd'hui ≠ en retard).
  bool get isOverdue {
    if (dueDate == null || isPaid || isCancelled) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }

  int get daysOverdue {
    if (!isOverdue) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return today.difference(due).inDays;
  }

  // ── Workflow (source unique de vérité pour l'UI / guards) ───
  bool get canEdit => isDraft || isPending || isRejected;
  bool get canDelete => isDraft;
  bool get canApprove => isPending;
  bool get canReject => isPending;
  bool get canPay => isApproved && !isPaid && !isCancelled;
  bool get canCancel => !isPaid;

  // ── Libellés FR (UI) ────────────────────────────────────────
  String get approvalLabel => switch (approvalStatus) {
        'draft' => 'Brouillon',
        'pending' => 'En attente',
        'approved' => 'Approuvée',
        'rejected' => 'Rejetée',
        _ => approvalStatus,
      };

  String get paymentLabel => switch (paymentStatus) {
        'unpaid' => 'Non payée',
        'partially_paid' => 'Partiellement payée',
        'paid' => 'Payée',
        'overdue' => 'En retard',
        'cancelled' => 'Annulée',
        _ => paymentStatus,
      };

  // ═══════════════════════════════════════════════════════════
  // JSON HELPERS
  // ═══════════════════════════════════════════════════════════
  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  static String? _string(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double _double(dynamic value, {double fallback = 0}) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static DateTime _requiredDate(dynamic value) =>
      _date(value) ?? DateTime.now();

  static bool _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    return value?.toString().toLowerCase() == 'true';
  }

  static String _status(dynamic value, List<String> allowed, String fallback) {
    final s = value?.toString() ?? '';
    return allowed.contains(s) ? s : fallback;
  }

  // ═══════════════════════════════════════════════════════════
  // FROM JSON
  // ═══════════════════════════════════════════════════════════
  factory GtmExpenseModel.fromJson(Map<String, dynamic> json) {
    return GtmExpenseModel(
      id: _string(json['id']),
      shopId: json['shop_id']?.toString() ?? '',
      ownerId: _string(json['owner_id']),
      title: json['title']?.toString() ?? '',
      description: _string(json['description']),
      amount: _double(json['amount']),
      taxAmount: _double(json['tax_amount']),
      totalAmount:
          json['total_amount'] == null ? null : _double(json['total_amount']),
      amountPaid: _double(json['amount_paid']),
      currency: json['currency']?.toString() ?? defaultCurrency,
      expenseDate: _requiredDate(json['expense_date']),
      dueDate: _date(json['due_date']),
      paymentDate: _date(json['payment_date']),
      categoryId: _string(json['category_id']),
      accountId: _string(json['account_id']),
      supplierId: _string(json['supplier_id']),
      supplierName: _string(json['supplier_name']),
      reference: _string(json['reference']),
      paymentMethod: _string(json['payment_method']),
      paymentStatus:
          _status(json['payment_status'], paymentStatuses, 'unpaid'),
      approvalStatus:
          _status(json['approval_status'], approvalStatuses, 'pending'),
      approvedBy: _string(json['approved_by']),
      approvedAt: _date(json['approved_at']),
      rejectedReason: _string(json['rejected_reason']),
      isRecurring: _bool(json['is_recurring']),
      recurringExpenseId: _string(json['recurring_expense_id']),
      attachmentUrl: _string(json['attachment_url']),
      notes: _string(json['notes']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
    );
  }

  /// Factory pratique pour les formulaires de création.
  factory GtmExpenseModel.empty(String shopId) => GtmExpenseModel(
        shopId: shopId,
        title: '',
        amount: 0,
        currency: defaultCurrency,
        expenseDate: DateTime.now(),
        approvalStatus: 'draft',
        paymentStatus: 'unpaid',
      );

  // ═══════════════════════════════════════════════════════════
  // TO JSON (complet : lecture / cache / debug)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'title': title,
        'description': description,
        'amount': amount,
        'tax_amount': taxAmount,
        'total_amount': effectiveTotal,
        'amount_paid': amountPaid,
        'currency': currency,
        'expense_date': expenseDate.toIso8601String(),
        'due_date': dueDate?.toIso8601String(),
        'payment_date': paymentDate?.toIso8601String(),
        'category_id': categoryId,
        'account_id': accountId,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'reference': reference,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
        'approval_status': approvalStatus,
        'approved_by': approvedBy,
        'approved_at': approvedAt?.toIso8601String(),
        'rejected_reason': rejectedReason,
        'is_recurring': isRecurring,
        'recurring_expense_id': recurringExpenseId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  // ═══════════════════════════════════════════════════════════
  // TO INSERT JSON
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toInsertJson() => {
        'shop_id': shopId,
        if (ownerId != null) 'owner_id': ownerId,
        'title': title.trim(),
        'description': description,
        'amount': amount,
        'tax_amount': taxAmount,
        'total_amount': effectiveTotal,
        'amount_paid': amountPaid,
        'currency': currency,
        'expense_date': expenseDate.toIso8601String(),
        'due_date': dueDate?.toIso8601String(),
        'payment_date': paymentDate?.toIso8601String(),
        'category_id': categoryId,
        'account_id': accountId,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'reference': reference,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
        'approval_status': approvalStatus,
        'is_recurring': isRecurring,
        'recurring_expense_id': recurringExpenseId,
        'attachment_url': attachmentUrl,
        'notes': notes,
        'approved_by': approvedBy,
        'approved_at': approvedAt?.toIso8601String(),
        'rejected_reason': rejectedReason,
      };

  // ═══════════════════════════════════════════════════════════
  // TO UPDATE JSON (ne touche ni shop_id ni owner_id)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toUpdateJson() {
    final payload = toInsertJson()
      ..remove('shop_id')
      ..remove('owner_id');
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ═══════════════════════════════════════════════════════════
  // COPY WITH (sentinelles pour effacer les nullables)
  // ═══════════════════════════════════════════════════════════
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmExpenseModel copyWith({
    Object? id = _unset,
    String? shopId,
    Object? ownerId = _unset,
    String? title,
    Object? description = _unset,
    double? amount,
    double? taxAmount,
    Object? totalAmount = _unset,
    double? amountPaid,
    String? currency,
    DateTime? expenseDate,
    Object? dueDate = _unset,
    Object? paymentDate = _unset,
    Object? categoryId = _unset,
    Object? accountId = _unset,
    Object? supplierId = _unset,
    Object? supplierName = _unset,
    Object? reference = _unset,
    Object? paymentMethod = _unset,
    String? approvalStatus,
    String? paymentStatus,
    bool? isRecurring,
    Object? recurringExpenseId = _unset,
    Object? attachmentUrl = _unset,
    Object? notes = _unset,
    Object? approvedBy = _unset,
    Object? approvedAt = _unset,
    Object? rejectedReason = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
  }) {
    return GtmExpenseModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: _override<String>(ownerId, this.ownerId),
      title: title ?? this.title,
      description: _override<String>(description, this.description),
      amount: amount ?? this.amount,
      taxAmount: taxAmount ?? this.taxAmount,
      totalAmount: _override<double>(totalAmount, this.totalAmount),
      amountPaid: amountPaid ?? this.amountPaid,
      currency: currency ?? this.currency,
      expenseDate: expenseDate ?? this.expenseDate,
      dueDate: _override<DateTime>(dueDate, this.dueDate),
      paymentDate: _override<DateTime>(paymentDate, this.paymentDate),
      categoryId: _override<String>(categoryId, this.categoryId),
      accountId: _override<String>(accountId, this.accountId),
      supplierId: _override<String>(supplierId, this.supplierId),
      supplierName: _override<String>(supplierName, this.supplierName),
      reference: _override<String>(reference, this.reference),
      paymentMethod: _override<String>(paymentMethod, this.paymentMethod),
      approvalStatus: approvalStatus ?? this.approvalStatus,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      isRecurring: isRecurring ?? this.isRecurring,
      recurringExpenseId:
          _override<String>(recurringExpenseId, this.recurringExpenseId),
      attachmentUrl: _override<String>(attachmentUrl, this.attachmentUrl),
      notes: _override<String>(notes, this.notes),
      approvedBy: _override<String>(approvedBy, this.approvedBy),
      approvedAt: _override<DateTime>(approvedAt, this.approvedAt),
      rejectedReason: _override<String>(rejectedReason, this.rejectedReason),
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // VALIDATION
  // ═══════════════════════════════════════════════════════════
  String? validate() {
    if (shopId.trim().isEmpty) return 'La boutique est obligatoire.';
    if (title.trim().isEmpty) return 'Le titre de la dépense est obligatoire.';
    if (amount <= 0) return 'Le montant doit être supérieur à zéro.';
    if (taxAmount < 0) return 'Le montant de la taxe ne peut pas être négatif.';
    if (amountPaid < 0) return 'Le montant payé ne peut pas être négatif.';
    if (amountPaid > effectiveTotal) {
      return 'Le montant payé dépasse le total de la dépense.';
    }
    if (currency.trim().isEmpty) return 'La devise est obligatoire.';

    if (dueDate != null &&
        dueDate!.isBefore(
            DateTime(expenseDate.year, expenseDate.month, expenseDate.day))) {
      return "La date d'échéance doit être postérieure à la date de dépense.";
    }

    if (!approvalStatuses.contains(approvalStatus)) {
      return 'Statut de validation invalide.';
    }
    if (!paymentStatuses.contains(paymentStatus)) {
      return 'Statut de paiement invalide.';
    }
    if (paymentMethod != null && !paymentMethods.contains(paymentMethod)) {
      return 'Méthode de paiement invalide.';
    }

    // Cohérence paiement / montants.
    if (isPaid && balanceDue > 0) {
      return 'Statut « payée » mais un solde reste dû.';
    }
    if (paymentStatus == 'partially_paid' &&
        (amountPaid <= 0 || balanceDue <= 0)) {
      return 'Statut « partiellement payée » incohérent avec les montants.';
    }
    if (isRejected && (rejectedReason == null || rejectedReason!.trim().isEmpty)) {
      return 'Un motif de rejet est obligatoire.';
    }

    return null;
  }

  // ═══════════════════════════════════════════════════════════
  // IDENTITÉ (entité = id)
  // ═══════════════════════════════════════════════════════════
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GtmExpenseModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmExpenseModel(id: $id, title: $title, total: $effectiveTotal $currency, '
      'approval: $approvalStatus, payment: $paymentStatus)';
}
