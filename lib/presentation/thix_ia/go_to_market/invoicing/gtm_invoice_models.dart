enum GtmInvoiceStatus {
  draft,
  sent,
  partial,
  paid,
  overdue,
  cancelled,
}

enum GtmDocumentType {
  quote,
  invoice,
  receipt,
}

class GtmInvoiceItem {
  const GtmInvoiceItem({
    required this.description,
    this.productId,
    this.quantity = 1,
    this.unitPrice = 0,
    this.discountPercent = 0,
    this.taxPercent = 0,
  });

  final String description;
  final String? productId;
  final double quantity;
  final double unitPrice;
  final double discountPercent;
  final double taxPercent;

  double get subtotal => quantity * unitPrice;

  double get discount =>
      subtotal * (discountPercent.clamp(0, 100) / 100);

  double get taxableAmount => subtotal - discount;

  double get tax =>
      taxableAmount * (taxPercent.clamp(0, 100) / 100);

  double get total => taxableAmount + tax;

  Map<String, dynamic> toJson() => {
        'description': description,
        'product_id': productId,
        'quantity': quantity,
        'unit_price': unitPrice,
        'discount_percent': discountPercent,
        'tax_percent': taxPercent,
      };

  factory GtmInvoiceItem.fromJson(Map<String, dynamic> json) {
    return GtmInvoiceItem(
      description: json['description']?.toString() ?? '',
      productId: json['product_id']?.toString(),
      quantity: _number(json['quantity'], 1),
      unitPrice: _number(json['unit_price']),
      discountPercent: _number(json['discount_percent']),
      taxPercent: _number(json['tax_percent']),
    );
  }
}

class GtmInvoice {
  const GtmInvoice({
    required this.id,
    required this.shopId,
    required this.number,
    required this.type,
    required this.status,
    required this.items,
    required this.currency,
    this.customerId,
    this.customerName = '',
    this.customerPhone = '',
    this.customerEmail = '',
    this.issueDate,
    this.dueDate,
    this.notes,
    this.terms,
    this.discountAmount = 0,
    this.taxAmount = 0,
    this.subtotal = 0,
    this.total = 0,
    this.amountPaid = 0,
    this.createdAt,
    this.quoteOutcome,
    this.convertedFromId,
    this.linkedInvoiceId,
    this.linkedPaymentId,
  });

  final String id;
  final String shopId;
  final String number;
  final GtmDocumentType type;
  final GtmInvoiceStatus status;
  final List<GtmInvoiceItem> items;
  final String currency;

  final String? customerId;
  final String customerName;
  final String customerPhone;
  final String customerEmail;

  final DateTime? issueDate;
  final DateTime? dueDate;
  final String? notes;
  final String? terms;

  final double discountAmount;
  final double taxAmount;
  final double subtotal;
  final double total;
  final double amountPaid;

  final DateTime? createdAt;

  /// Décision sur un devis : accepted | refused | converted (null sinon).
  final String? quoteOutcome;

  /// Pour une facture issue d'un devis : id du devis source.
  final String? convertedFromId;

  /// Pour un reçu : id de la facture payée.
  final String? linkedInvoiceId;

  /// Pour un reçu : id du paiement à l'origine du reçu.
  final String? linkedPaymentId;

  double get balanceDue => (total - amountPaid).clamp(0, double.infinity);

  bool get isFullyPaid => balanceDue <= 0;

  bool get isPartiallyPaid => amountPaid > 0 && balanceDue > 0;

  /// ✅ Retard : factures uniquement, par jour calendaire.
  bool get isOverdue {
    if (type != GtmDocumentType.invoice) return false;
    if (dueDate == null || isFullyPaid || status == GtmInvoiceStatus.cancelled) {
      return false;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return due.isBefore(today);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'number': number,
        'type': type.name,
        'status': status.name,
        'items': items.map((item) => item.toJson()).toList(),
        'currency': currency,
        'customer_id': customerId,
        'customer_name': customerName,
        'customer_phone': customerPhone,
        'customer_email': customerEmail,
        'issue_date': issueDate?.toIso8601String(),
        'due_date': dueDate?.toIso8601String(),
        'notes': notes,
        'terms': terms,
        'discount_amount': discountAmount,
        'tax_amount': taxAmount,
        'subtotal': subtotal,
        'total': total,
        'amount_paid': amountPaid,
        'created_at': createdAt?.toIso8601String(),
        'quote_outcome': quoteOutcome,
        'converted_from_id': convertedFromId,
        'linked_invoice_id': linkedInvoiceId,
        'linked_payment_id': linkedPaymentId,
      };

  factory GtmInvoice.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];

    return GtmInvoice(
      id: json['id']?.toString() ?? '',
      shopId: json['shop_id']?.toString() ?? '',
      number: json['number']?.toString() ?? '',
      type: _enumValue(
        GtmDocumentType.values,
        json['type'],
        GtmDocumentType.invoice,
      ),
      status: _enumValue(
        GtmInvoiceStatus.values,
        json['status'],
        GtmInvoiceStatus.draft,
      ),
      items: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((item) => GtmInvoiceItem.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
      currency: json['currency']?.toString() ?? 'USD',
      customerId: json['customer_id']?.toString(),
      customerName: json['customer_name']?.toString() ?? '',
      customerPhone: json['customer_phone']?.toString() ?? '',
      customerEmail: json['customer_email']?.toString() ?? '',
      issueDate: _date(json['issue_date']),
      dueDate: _date(json['due_date']),
      notes: json['notes']?.toString(),
      terms: json['terms']?.toString(),
      discountAmount: _number(json['discount_amount']),
      taxAmount: _number(json['tax_amount']),
      subtotal: _number(json['subtotal']),
      total: _number(json['total']),
      amountPaid: _number(json['amount_paid']),
      createdAt: _date(json['created_at']),
      quoteOutcome: _strOrNull(json['quote_outcome']),
      convertedFromId: _strOrNull(json['converted_from_id']),
      linkedInvoiceId: _strOrNull(json['linked_invoice_id']),
      linkedPaymentId: _strOrNull(json['linked_payment_id']),
    );
  }
}

class GtmInvoicePayment {
  const GtmInvoicePayment({
    required this.id,
    required this.invoiceId,
    required this.amount,
    required this.currency,
    required this.method,
    this.reference,
    this.notes,
    this.paidAt,
  });

  final String id;
  final String invoiceId;
  final double amount;
  final String currency;
  final String method;
  final String? reference;
  final String? notes;
  final DateTime? paidAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoice_id': invoiceId,
        'amount': amount,
        'currency': currency,
        'method': method,
        'reference': reference,
        'notes': notes,
        'paid_at': paidAt?.toIso8601String(),
      };

  factory GtmInvoicePayment.fromJson(Map<String, dynamic> json) {
    return GtmInvoicePayment(
      id: json['id']?.toString() ?? '',
      invoiceId: json['invoice_id']?.toString() ?? '',
      amount: _number(json['amount']),
      currency: json['currency']?.toString() ?? 'USD',
      method: json['method']?.toString() ?? 'cash',
      reference: json['reference']?.toString(),
      notes: json['notes']?.toString(),
      paidAt: _date(json['paid_at']),
    );
  }
}

double _number(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

DateTime? _date(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

String? _strOrNull(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

T _enumValue<T extends Enum>(
  List<T> values,
  dynamic value,
  T fallback,
) {
  return values.firstWhere(
    (entry) => entry.name == value?.toString(),
    orElse: () => fallback,
  );
}
