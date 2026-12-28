
///presentation/thix_ia/go_to_market/invoicing/gtm_invoice_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';

import 'gtm_invoice_models.dart';

class GtmInvoiceRepository {
  GtmInvoiceRepository({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  static const String invoicesTable = 'gtm_invoices';
  static const String paymentsTable = 'gtm_invoice_payments';

  static const allowedPaymentMethods = {
    'cash', 'mobile_money', 'card', 'bank', 'bank_transfer', 'other',
  };

  // ── DOCUMENTS ────────────────────────────────────────────────

  Future<List<GtmInvoice>> getDocuments({
    required String shopId,
    GtmDocumentType? type,
    GtmInvoiceStatus? status,
    int limit = 200,
    int offset = 0,
  }) async {
    var query = _db.from(invoicesTable).select().eq('shop_id', shopId);
    if (type != null) query = query.eq('type', type.name);
    if (status != null) query = query.eq('status', status.name);
    final rows = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    return rows
        .map<GtmInvoice>((r) => GtmInvoice.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<GtmInvoice?> getDocument(String id) async {
    final row =
        await _db.from(invoicesTable).select().eq('id', id).maybeSingle();
    if (row == null) return null;
    return GtmInvoice.fromJson(Map<String, dynamic>.from(row));
  }

  Future<GtmInvoice> createDocument(GtmInvoice invoice) async {
    if (invoice.shopId.isEmpty) throw ArgumentError('shopId obligatoire.');
    if (invoice.items.isEmpty) throw ArgumentError('Ajoutez au moins une ligne.');
    if (invoice.dueDate != null &&
        invoice.issueDate != null &&
        invoice.dueDate!.isBefore(invoice.issueDate!)) {
      throw ArgumentError("Date d'échéance doit être après la date d'émission.");
    }

    final number = invoice.number.isNotEmpty
        ? invoice.number
        : await nextNumber(invoice.shopId, invoice.type);

    final payload = _documentPayload(invoice)
      ..remove('id')
      ..remove('created_at')
      ..['number'] = number
      ..['status'] = GtmInvoiceStatus.draft.name;

    final row =
        await _db.from(invoicesTable).insert(payload).select().single();
    return GtmInvoice.fromJson(Map<String, dynamic>.from(row));
  }

  Future<GtmInvoice> updateDocument(GtmInvoice invoice) async {
    if (invoice.id.isEmpty) throw ArgumentError('Identifiant manquant.');
    if (invoice.dueDate != null &&
        invoice.issueDate != null &&
        invoice.dueDate!.isBefore(invoice.issueDate!)) {
      throw ArgumentError("Date d'échéance doit être après la date d'émission.");
    }

    final existing = await getDocument(invoice.id);
    if (existing == null) throw StateError('Document introuvable.');
    if (existing.status == GtmInvoiceStatus.paid ||
        existing.status == GtmInvoiceStatus.cancelled) {
      throw StateError('Un document payé ou annulé ne peut plus être modifié.');
    }
    if (invoice.total < existing.amountPaid) {
      throw ArgumentError('Le total ne peut pas être inférieur au montant déjà payé.');
    }

    final payload = _documentPayload(invoice)
      ..remove('id')
      ..remove('shop_id')
      ..remove('created_at')
      ..remove('status')
      ..remove('number');

    final row = await _db
        .from(invoicesTable)
        .update(payload)
        .eq('id', invoice.id)
        .eq('shop_id', invoice.shopId)
        .select()
        .single();
    return GtmInvoice.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteDraft({
    required String invoiceId,
    required String shopId,
  }) async {
    final inv = await getDocument(invoiceId);
    if (inv == null) throw StateError('Facture introuvable.');
    if (inv.status != GtmInvoiceStatus.draft) {
      throw StateError('Seuls les brouillons peuvent être supprimés.');
    }
    await _db
        .from(invoicesTable)
        .delete()
        .eq('id', invoiceId)
        .eq('shop_id', shopId)
        .eq('status', GtmInvoiceStatus.draft.name);
  }

  Future<GtmInvoice> updateStatus({
    required String invoiceId,
    required String shopId,
    required GtmInvoiceStatus status,
  }) async {
    final row = await _db
        .from(invoicesTable)
        .update({'status': status.name})
        .eq('id', invoiceId)
        .eq('shop_id', shopId)
        .select()
        .single();
    return GtmInvoice.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> markSent(String invoiceId, String shopId) => updateStatus(
      invoiceId: invoiceId, shopId: shopId, status: GtmInvoiceStatus.sent);

  Future<void> cancel(String invoiceId, String shopId) async {
    final inv = await getDocument(invoiceId);
    if (inv == null) throw StateError('Facture introuvable.');
    if (inv.status == GtmInvoiceStatus.paid) {
      throw StateError("Impossible d'annuler une facture payée.");
    }
    await updateStatus(
        invoiceId: invoiceId, shopId: shopId, status: GtmInvoiceStatus.cancelled);
  }

  Map<String, dynamic> _documentPayload(GtmInvoice invoice) => {
        'shop_id': invoice.shopId,
        'number': invoice.number,
        'type': invoice.type.name,
        'status': invoice.status.name,
        'items': invoice.items.map((e) => e.toJson()).toList(),
        'currency': invoice.currency,
        'customer_id': invoice.customerId,
        'customer_name': invoice.customerName,
        'customer_phone': invoice.customerPhone,
        'customer_email': invoice.customerEmail,
        'issue_date': invoice.issueDate?.toIso8601String(),
        'due_date': invoice.dueDate?.toIso8601String(),
        'notes': invoice.notes,
        'terms': invoice.terms,
        'discount_amount': invoice.discountAmount,
        'tax_amount': invoice.taxAmount,
        'subtotal': invoice.subtotal,
        'total': invoice.total,
      };

  /// Numérotation séquentielle via RPC (verrou consultatif + unicité SQL).
  /// [prefix] : préfixe personnalisé des paramètres boutique (facultatif).
  /// Fallback client uniquement si la RPC n'existe pas encore (PGRST202).
  Future<String> nextNumber(String shopId, GtmDocumentType type,
      {String? prefix}) async {
    try {
      final r = await _db.rpc('gtm_next_document_number', params: {
        'p_shop_id': shopId,
        'p_type': type.name,
        'p_prefix': prefix,
      });
      return r.toString();
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
    }
    final effectivePrefix = (prefix ?? '').trim().isNotEmpty
        ? prefix!.trim().toUpperCase()
        : switch (type) {
            GtmDocumentType.invoice => 'FAC',
            GtmDocumentType.quote => 'DEV',
            GtmDocumentType.receipt => 'REC',
          };
    final now = DateTime.now();
    final yymm =
        '${now.year % 100}${now.month.toString().padLeft(2, '0')}';
    final r = await _db
        .from(invoicesTable)
        .select('number')
        .eq('shop_id', shopId)
        .eq('type', type.name)
        .like('number', '$effectivePrefix-$yymm-%')
        .order('number', ascending: false)
        .limit(1);
    if (r.isEmpty) return '$effectivePrefix-$yymm-0001';
    final last = r.first['number'].toString().split('-').last;
    final seq = int.tryParse(last) ?? 0;
    return '$effectivePrefix-$yymm-${(seq + 1).toString().padLeft(4, '0')}';
  }

  // ── PAIEMENTS ────────────────────────────────────────────────

  Future<List<GtmInvoicePayment>> getPayments(String invoiceId) async {
    final rows = await _db
        .from(paymentsTable)
        .select()
        .eq('invoice_id', invoiceId)
        .order('paid_at', ascending: false);
    return rows
        .map<GtmInvoicePayment>(
            (r) => GtmInvoicePayment.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<GtmInvoicePayment> addPayment({
    required String invoiceId,
    required double amount,
    required String currency,
    required String method,
    String? reference,
    String? notes,
  }) async {
    if (amount <= 0) throw ArgumentError('Montant > 0 requis.');
    if (!allowedPaymentMethods.contains(method)) {
      throw ArgumentError('Méthode de paiement invalide : $method');
    }
    final invoice = await getDocument(invoiceId);
    if (invoice == null) throw StateError('Facture introuvable.');
    if (invoice.type != GtmDocumentType.invoice) {
      throw StateError('Paiement uniquement sur facture.');
    }
    if (invoice.status == GtmInvoiceStatus.cancelled) {
      throw StateError('Facture annulée.');
    }
    if (currency != invoice.currency) {
      throw ArgumentError('Devise doit correspondre à celle de la facture.');
    }
    if (amount > invoice.balanceDue) {
      throw ArgumentError('Dépasse le solde restant (${invoice.balanceDue}).');
    }

    try {
      final row = await _db.rpc('gtm_add_invoice_payment', params: {
        'p_invoice_id': invoiceId,
        'p_amount': amount,
        'p_method': method,
        'p_reference': reference,
        'p_notes': notes,
      });
      return GtmInvoicePayment.fromJson(Map<String, dynamic>.from(row as Map));
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      final row = await _db.from(paymentsTable).insert({
        'invoice_id': invoiceId,
        'amount': amount,
        'currency': currency,
        'method': method,
        'reference': reference,
        'notes': notes,
        'paid_at': DateTime.now().toIso8601String(),
      }).select().single();
      return GtmInvoicePayment.fromJson(Map<String, dynamic>.from(row));
    }
  }

  // ── RECHERCHE / FILTRES / STATS (factures uniquement) ────────

  Future<List<GtmInvoice>> searchDocuments({
    required String shopId,
    required String search,
    GtmDocumentType? type,
  }) async {
    var query = _db.from(invoicesTable).select().eq('shop_id', shopId);
    if (type != null) query = query.eq('type', type.name);
    final normalized = search.trim().replaceAll(RegExp(r'[,()%*]'), ' ').trim();
    if (normalized.isNotEmpty) {
      query = query.or(
        'number.ilike.%$normalized%,'
        'customer_name.ilike.%$normalized%',
      );
    }
    final rows = await query.order('created_at', ascending: false);
    return rows
        .map<GtmInvoice>((r) => GtmInvoice.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<List<GtmInvoice>> getOverdue(String shopId) async {
    final now = DateTime.now().toIso8601String();
    final rows = await _db
        .from(invoicesTable)
        .select()
        .eq('shop_id', shopId)
        .eq('type', GtmDocumentType.invoice.name)
        .not('status', 'in', '("paid","cancelled","draft")')
        .lt('due_date', now)
        .order('due_date', ascending: true);
    return rows
        .map<GtmInvoice>((r) => GtmInvoice.fromJson(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<Map<String, dynamic>> getStats(String shopId) async {
    final rows = await _db
        .from(invoicesTable)
        .select('status, total, amount_paid, due_date')
        .eq('shop_id', shopId)
        .eq('type', GtmDocumentType.invoice.name)
        .neq('status', 'cancelled');

    double total = 0, paid = 0, pending = 0;
    int count = 0, overdue = 0;
    final now = DateTime.now();
    for (final row in rows) {
      count++;
      final t = (row['total'] as num?)?.toDouble() ?? 0;
      final p = (row['amount_paid'] as num?)?.toDouble() ?? 0;
      total += t;
      paid += p;
      pending += (t - p);
      final due = row['due_date'] != null
          ? DateTime.tryParse(row['due_date'].toString())
          : null;
      if (due != null && due.isBefore(now) && row['status'] != 'paid') overdue++;
    }
    return {
      'count': count,
      'total': total,
      'paid': paid,
      'pending': pending,
      'overdue_count': overdue,
    };
  }
}
