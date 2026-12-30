import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Client Flutter -> Edge Functions CinetPay (contrat déployé).
/// Aucun secret marchand ici. Le serveur recalcule toujours le montant.
enum PaymentMethodType { mobileMoney, bankCard }

enum PaymentStatus {
  initialized,
  pending,
  processing,
  succeeded,
  failed,
  cancelled,
  expired,
  refunded,
  unknown,
}

class CheckoutSession {
  final String paymentId;
  final String merchantReference;
  final String? paymentUrl;
  final String? invoiceId;
  final int amountMinor;
  final String currency;
  final DateTime? expiresAt;
  final PaymentStatus status;

  const CheckoutSession({
    required this.paymentId,
    required this.merchantReference,
    this.paymentUrl,
    this.invoiceId,
    required this.amountMinor,
    required this.currency,
    this.expiresAt,
    required this.status,
  });

  bool get mustRedirect =>
      status == PaymentStatus.initialized || status == PaymentStatus.pending;
}

class PaymentResult {
  final String? paymentId;
  final String? transactionReference;
  final PaymentStatus status;
  final String message;
  final String? checkoutUrl;
  final DateTime? expiresAt;
  final Map<String, dynamic> metadata;

  const PaymentResult({
    this.paymentId,
    this.transactionReference,
    required this.status,
    required this.message,
    this.checkoutUrl,
    this.expiresAt,
    this.metadata = const {},
  });

  bool get isSuccessful => status == PaymentStatus.succeeded;
  bool get isPending =>
      status == PaymentStatus.pending ||
      status == PaymentStatus.processing ||
      status == PaymentStatus.initialized;
  bool get isFailed => status == PaymentStatus.failed;
}

class PaymentService {
  PaymentService({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient? _lazy;
  SupabaseClient get _client => _injected ?? (_lazy ??= Supabase.instance.client);

  static const String initiateFunction = 'cinetpay-initiate';
  static const String verifyFunction = 'cinetpay-verify';
  static const String cancelFunction = 'cinetpay-cancel';
  static const String refundFunction = 'cinetpay-refund';

  static String newIdempotencyKey() => const Uuid().v4();

  // ----------------------------------------------------------
  // INITIALISATION (plan / prix / facture)
  // ----------------------------------------------------------
  Future<CheckoutSession> initiate({
    String? planId,
    String? planCode,
    String? priceId,
    String? invoiceId,
    String? subscriptionId,
    String? billingAccountId,
    String billingPeriod = 'monthly',
    PaymentMethodType method = PaymentMethodType.mobileMoney,
    String? phoneNumber,
    String? customerEmail,
    String? customerName,
    String? providerCode,
    String? idempotencyKey,
  }) async {
    _requireAuthenticatedUser();
    if (invoiceId == null && planId == null && planCode == null && priceId == null) {
      throw const PaymentServiceException('Plan ou facture obligatoire.');
    }
    if (method == PaymentMethodType.mobileMoney &&
        (phoneNumber == null || phoneNumber.trim().isEmpty)) {
      throw const PaymentServiceException('Numéro Mobile Money obligatoire.');
    }
    final key = idempotencyKey ?? newIdempotencyKey();

    final body = <String, dynamic>{
      'billing_period': billingPeriod == 'yearly' ? 'yearly' : 'monthly',
      'payment_method': method == PaymentMethodType.bankCard ? 'card' : 'mobile_money',
      'idempotency_key': key,
      if (billingAccountId != null) 'billing_account_id': billingAccountId,
      if (planId != null) 'plan_id': planId,
      if (planCode != null) 'plan_code': planCode,
      if (priceId != null) 'price_id': priceId,
      if (invoiceId != null) 'invoice_id': invoiceId,
      if (subscriptionId != null && subscriptionId.isNotEmpty)
        'subscription_id': subscriptionId,
      if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
        'phone_number': phoneNumber.trim(),
      if (customerEmail != null) 'customer_email': customerEmail,
      if (customerName != null) 'customer_name': customerName,
      if (providerCode != null && providerCode.isNotEmpty)
        'provider_code': providerCode,
    };

    final json = await _invoke(initiateFunction, body, idem: key);
    return CheckoutSession(
      paymentId: json['payment_id'].toString(),
      merchantReference: json['transaction_reference']?.toString() ?? '',
      paymentUrl: json['payment_url']?.toString(),
      invoiceId: json['invoice_id']?.toString(),
      amountMinor: _int(json['amount_minor']),
      currency: json['currency']?.toString() ?? '',
      expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? ''),
      status: _parseStatus(json['status']?.toString()),
    );
  }

  // ----------------------------------------------------------
  // VÉRIFICATION (source de vérité = backend -> CinetPay GET)
  // ----------------------------------------------------------
  Future<PaymentResult> verifyPayment({required String paymentId}) async {
    _requireAuthenticatedUser();
    final json = await _invoke(verifyFunction, {'payment_id': paymentId.trim()});
    return _result(json);
  }

  Future<PaymentResult> cancelPayment({
    required String paymentId,
    String? reason,
  }) async {
    _requireAuthenticatedUser();
    final json = await _invoke(cancelFunction, {
      'payment_id': paymentId.trim(),
      if (reason != null) 'reason': reason,
    });
    return _result(json);
  }

  Future<PaymentResult> requestRefund({
    required String paymentId,
    required int amountMinor,
    required String reason,
  }) async {
    _requireAuthenticatedUser();
    if (amountMinor <= 0) {
      throw const PaymentServiceException('Montant de remboursement invalide.');
    }
    if (reason.trim().isEmpty) {
      throw const PaymentServiceException('Motif de remboursement obligatoire.');
    }
    final json = await _invoke(refundFunction, {
      'payment_id': paymentId.trim(),
      'amount_minor': amountMinor,
      'reason': reason.trim(),
    });
    return _result(json);
  }

  // ----------------------------------------------------------
  // INTERNALS
  // ----------------------------------------------------------
  Future<Map<String, dynamic>> _invoke(
    String function,
    Map<String, dynamic> body, {
    String? idem,
  }) async {
    try {
      final res = await _client.functions.invoke(
        function,
        body: body,
        headers: {if (idem != null) 'Idempotency-Key': idem},
      );
      final data = res.data;
      if (data is! Map) {
        throw const PaymentServiceException('Réponse serveur invalide.');
      }
      final json = Map<String, dynamic>.from(data);
      if (json['success'] != true) {
        throw PaymentServiceException(
          json['message']?.toString() ?? 'Le serveur a refusé la demande.',
        );
      }
      return json;
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map ? details['message']?.toString() : null;
      throw PaymentServiceException(
        msg ?? 'Erreur backend paiement (${e.status}).',
        statusCode: e.status,
        cause: e.details,
      );
    } on PaymentServiceException {
      rethrow;
    } catch (e) {
      throw PaymentServiceException(
        'Impossible de contacter le service de paiement.',
        cause: e,
      );
    }
  }

  PaymentResult _result(Map<String, dynamic> json) => PaymentResult(
        paymentId: json['payment_id']?.toString(),
        transactionReference: json['transaction_reference']?.toString(),
        status: _parseStatus(json['status']?.toString()),
        message: json['message']?.toString() ?? 'Demande traitée.',
        checkoutUrl: json['payment_url']?.toString(),
        expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? ''),
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );

  static int _int(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  PaymentStatus _parseStatus(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'initialized':
        return PaymentStatus.initialized;
      case 'pending':
        return PaymentStatus.pending;
      case 'processing':
        return PaymentStatus.processing;
      case 'success':
      case 'successful':
      case 'succeeded':
        return PaymentStatus.succeeded;
      case 'failed':
        return PaymentStatus.failed;
      case 'cancelled':
      case 'canceled':
        return PaymentStatus.cancelled;
      case 'expired':
        return PaymentStatus.expired;
      case 'refunded':
        return PaymentStatus.refunded;
      default:
        return PaymentStatus.unknown;
    }
  }

  void _requireAuthenticatedUser() {
    if (_client.auth.currentUser == null) {
      throw const PaymentServiceException(
        'Vous devez être connecté pour effectuer cette opération.',
      );
    }
  }
}

class PaymentServiceException implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;
  const PaymentServiceException(this.message, {this.statusCode, this.cause});
  @override
  String toString() => cause == null ? message : '$message Cause: $cause';
}
