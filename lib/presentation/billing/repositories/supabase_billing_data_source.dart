import 'package:supabase_flutter/supabase_flutter.dart';

import 'billing_repository.dart';

/// Implémentation Supabase du contrat [BillingDataSource].
/// - Lectures : PostgREST sous RLS (propriété vérifiée en base).
/// - Commandes sensibles : Edge Functions CinetPay.
/// - Commandes métier : RPC SECURITY DEFINER (préfixe p_).
/// - Écritures directes : bloquées sauf compte/moyens de paiement.
class SupabaseBillingDataSource implements BillingDataSource {
  SupabaseBillingDataSource({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient? _lazy;
  SupabaseClient get _client => _injected ?? (_lazy ??= Supabase.instance.client);

  static const Map<String, String> edgeOperations = {
    'initiate_subscription_payment': 'cinetpay-initiate',
    'verify_payment': 'cinetpay-verify',
    'cancel_payment': 'cinetpay-cancel',
    'request_refund': 'cinetpay-refund',
  };

  static const Set<String> rpcOperations = {
    'create_subscription',
    'cancel_subscription',
    'renew_subscription',
    'preview_subscription_renewal',
    'preview_plan_change',
    'change_subscription_plan',
    'issue_invoice',
    'void_invoice',
    'get_invoice_full',
    'apply_billing_credit',
    'preview_credit_application',
    'record_usage',
    'check_entitlement',
    'mark_billing_notification_read',
    'mark_all_billing_notifications_read',
    'check_billing_permission',
    'get_billing_dashboard',
    'get_billing_summary',
  };

  static String? edgeFor(String op) => edgeOperations[op];
  static bool isRpc(String op) => rpcOperations.contains(op);

  @override
  Future<List<Map<String, dynamic>>> readMany({
    required String collection,
    Map<String, dynamic> filters = const {},
    int? limit,
    int? offset,
    String? orderBy,
    bool descending = false,
  }) async {
    var q = _client.from(collection).select();
    filters.forEach((k, v) {
      if (v == null) return;
      if (k == 'from') {
        q = q.gte('occurred_at', v);
      } else if (k == 'to') {
        q = q.lte('occurred_at', v);
      } else {
        q = q.eq(k, v);
      }
    });
    final ordered = orderBy == null ? q : q.order(orderBy, ascending: !descending);
    final rows = limit == null
        ? await ordered
        : await ordered.range(offset ?? 0, (offset ?? 0) + limit - 1);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  @override
  Future<Map<String, dynamic>?> readOne({
    required String collection,
    required String id,
  }) async {
    if (collection == 'billing_invoices') {
      final r = await _client.rpc('get_invoice_full', params: {'p_invoice_id': id});
      return r == null ? null : Map<String, dynamic>.from(r as Map);
    }
    final row = await _client.from(collection).select().eq('id', id).maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<Map<String, dynamic>> create({
    required String collection,
    required Map<String, dynamic> data,
  }) async {
    if (collection != 'billing_accounts' && collection != 'billing_payment_methods') {
      throw const BillingRepositoryException(
        'Écriture réservée au backend (Edge Functions / RPC).',
        code: 'WRITE_RESERVED_BACKEND',
      );
    }
    final row = await _client.from(collection).insert(data).select().single();
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<Map<String, dynamic>> update({
    required String collection,
    required String id,
    required Map<String, dynamic> data,
  }) async {
    throw const BillingRepositoryException(
      'Mise à jour financière réservée au backend.',
      code: 'WRITE_RESERVED_BACKEND',
    );
  }

  @override
  Future<void> delete({required String collection, required String id}) async {
    throw const BillingRepositoryException(
      'Suppression réservée au backend.',
      code: 'WRITE_RESERVED_BACKEND',
    );
  }

  @override
  Future<Map<String, dynamic>> execute({
    required String operation,
    Map<String, dynamic> parameters = const {},
  }) async {
    final edge = edgeFor(operation);
    if (edge != null) {
      final body = Map<String, dynamic>.from(parameters);
      // Le montant client n'est JAMAIS transmis : le serveur recalcule.
      body.remove('amount');
      body.remove('amount_minor');
      if (body.containsKey('payment_channel')) {
        body['payment_method'] = body.remove('payment_channel');
      }
      body.putIfAbsent('billing_period', () => 'monthly');
      final idem = body['idempotency_key']?.toString();
      final res = await _client.functions.invoke(
        edge,
        body: body,
        headers: {if (idem != null && idem.isNotEmpty) 'Idempotency-Key': idem},
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        return Map<String, dynamic>.from(data);
      }
      throw BillingRepositoryException(
        (data is Map ? data['message']?.toString() : null) ??
            'Le backend a refusé l’opération.',
        code: 'EDGE_ERROR',
      );
    }
    if (isRpc(operation)) {
      final params = parameters.map((k, v) => MapEntry('p_$k', v));
      final r = await _client.rpc(operation, params: params);
      if (r is Map) return Map<String, dynamic>.from(r);
      return {'result': r};
    }
    throw BillingRepositoryException(
      'Opération inconnue : $operation',
      code: 'UNKNOWN_OPERATION',
    );
  }
}
