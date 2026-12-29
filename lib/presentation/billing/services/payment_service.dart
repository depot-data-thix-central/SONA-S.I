
import 'package:supabase_flutter/supabase_flutter.dart';

/// =============================================================
/// SONA S.I — CINETPAY PAYMENT SERVICE
///
/// Client Flutter vers Supabase Edge Functions.
/// Les identifiants et secrets CinetPay restent exclusivement
/// dans le backend.
/// =============================================================

enum PaymentMethodType {
  mobileMoney,
  bankCard,
}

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

enum PaymentProvider {
  airtelMoney,
  mPesa,
  orangeMoney,
  tigoPesa,
  mixxByYas,
  visa,
  mastercard,
  unknown,
}

class PaymentRequest {
  final String accountId;
  final String planId;
  final String currency;
  final String countryCode;
  final String billingPeriod;
  final PaymentMethodType method;
  final PaymentProvider provider;
  final String? phoneNumber;
  final String? customerEmail;
  final Map<String, dynamic> metadata;

  const PaymentRequest({
    required this.accountId,
    required this.planId,
    required this.currency,
    required this.countryCode,
    required this.billingPeriod,
    required this.method,
    required this.provider,
    this.phoneNumber,
    this.customerEmail,
    this.metadata = const {},
  });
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
  final SupabaseClient _client;

  /// Noms des Edge Functions à créer ultérieurement.
  static const String initiateFunction = 'cinetpay-initiate';
  static const String verifyFunction = 'cinetpay-verify';
  static const String cancelFunction = 'cinetpay-cancel';
  static const String refundFunction = 'cinetpay-refund';

  PaymentService({
    SupabaseClient? client,
  }) : _client = client ?? Supabase.instance.client;

  // ===========================================================
  // INITIALISATION DU PAIEMENT
  // ===========================================================

  Future<PaymentResult> initiatePayment(
    PaymentRequest request,
  ) async {
    _validateRequest(request);
    _requireAuthenticatedUser();

    try {
      final response = await _client.functions.invoke(
        initiateFunction,
        body: {
          'billing_account_id': request.accountId,
          'plan_id': request.planId,
          'currency': request.currency.toUpperCase(),
          'country_code': request.countryCode.toUpperCase(),
          'billing_period': request.billingPeriod,
          'payment_method': _methodToApi(request.method),
          'provider': _providerToApi(request.provider),
          'phone_number': request.phoneNumber,
          'customer_email': request.customerEmail,
          'metadata': request.metadata,
        },
      );

      return _parseResponse(response.data);
    } on FunctionException catch (e) {
      throw PaymentServiceException(
        'Erreur backend lors de l’initialisation du paiement.',
        statusCode: e.status,
        cause: e.details,
      );
    } catch (e) {
      if (e is PaymentServiceException) rethrow;

      throw PaymentServiceException(
        'Impossible de contacter le service de paiement.',
        cause: e,
      );
    }
  }

  // ===========================================================
  // VÉRIFICATION DU PAIEMENT
  // ===========================================================

  Future<PaymentResult> verifyPayment({
    required String paymentId,
  }) async {
    _validateRequired(paymentId, 'Identifiant de paiement');
    _requireAuthenticatedUser();

    try {
      final response = await _client.functions.invoke(
        verifyFunction,
        body: {
          'payment_id': paymentId.trim(),
        },
      );

      return _parseResponse(response.data);
    } on FunctionException catch (e) {
      throw PaymentServiceException(
        'La vérification du paiement a échoué côté serveur.',
        statusCode: e.status,
        cause: e.details,
      );
    } catch (e) {
      if (e is PaymentServiceException) rethrow;

      throw PaymentServiceException(
        'Impossible de vérifier cette transaction.',
        cause: e,
      );
    }
  }

  // ===========================================================
  // ANNULATION D'UNE TENTATIVE
  // ===========================================================

  Future<PaymentResult> cancelPayment({
    required String paymentId,
    String? reason,
  }) async {
    _validateRequired(paymentId, 'Identifiant de paiement');
    _requireAuthenticatedUser();

    try {
      final response = await _client.functions.invoke(
        cancelFunction,
        body: {
          'payment_id': paymentId.trim(),
          'reason': reason?.trim(),
        },
      );

      return _parseResponse(response.data);
    } on FunctionException catch (e) {
      throw PaymentServiceException(
        'Impossible d’annuler cette tentative de paiement.',
        statusCode: e.status,
        cause: e.details,
      );
    } catch (e) {
      if (e is PaymentServiceException) rethrow;

      throw PaymentServiceException(
        'Erreur lors de l’annulation du paiement.',
        cause: e,
      );
    }
  }

  // ===========================================================
  // DEMANDE DE REMBOURSEMENT
  // ===========================================================

  Future<PaymentResult> requestRefund({
    required String paymentId,
    required int amountMinor,
    required String reason,
  }) async {
    _validateRequired(paymentId, 'Identifiant de paiement');
    _validateRequired(reason, 'Motif du remboursement');

    if (amountMinor <= 0) {
      throw const PaymentServiceException(
        'Le montant du remboursement doit être positif.',
      );
    }

    _requireAuthenticatedUser();

    try {
      final response = await _client.functions.invoke(
        refundFunction,
        body: {
          'payment_id': paymentId.trim(),
          'amount_minor': amountMinor,
          'reason': reason.trim(),
        },
      );

      return _parseResponse(response.data);
    } on FunctionException catch (e) {
      throw PaymentServiceException(
        'La demande de remboursement a été refusée par le backend.',
        statusCode: e.status,
        cause: e.details,
      );
    } catch (e) {
      if (e is PaymentServiceException) rethrow;

      throw PaymentServiceException(
        'Impossible de demander ce remboursement.',
        cause: e,
      );
    }
  }

  // ===========================================================
  // PRESTATAIRES PROPOSÉS
  // La disponibilité réelle sera contrôlée par le backend.
  // ===========================================================

  List<PaymentProvider> getSupportedProviders(
    String countryCode,
  ) {
    switch (countryCode.trim().toUpperCase()) {
      case 'CD':
        return const [
          PaymentProvider.airtelMoney,
          PaymentProvider.orangeMoney,
        ];

      case 'CI':
      case 'SN':
      case 'BJ':
      case 'TG':
      case 'BF':
      case 'ML':
        return const [
          PaymentProvider.orangeMoney,
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];

      case 'CM':
        return const [
          PaymentProvider.orangeMoney,
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];

      case 'KE':
        return const [
          PaymentProvider.mPesa,
          PaymentProvider.airtelMoney,
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];

      case 'TZ':
        return const [
          PaymentProvider.mPesa,
          PaymentProvider.tigoPesa,
          PaymentProvider.airtelMoney,
          PaymentProvider.mixxByYas,
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];

      case 'RW':
      case 'UG':
        return const [
          PaymentProvider.mPesa,
          PaymentProvider.airtelMoney,
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];

      default:
        return const [
          PaymentProvider.visa,
          PaymentProvider.mastercard,
        ];
    }
  }

  // ===========================================================
  // CONVERSION DES TYPES
  // ===========================================================

  String _methodToApi(PaymentMethodType method) {
    switch (method) {
      case PaymentMethodType.mobileMoney:
        return 'MOBILE_MONEY';

      case PaymentMethodType.bankCard:
        return 'CARD';
    }
  }

  String _providerToApi(PaymentProvider provider) {
    switch (provider) {
      case PaymentProvider.airtelMoney:
        return 'AIRTEL_MONEY';

      case PaymentProvider.mPesa:
        return 'MPESA';

      case PaymentProvider.orangeMoney:
        return 'ORANGE_MONEY';

      case PaymentProvider.tigoPesa:
        return 'TIGO_PESA';

      case PaymentProvider.mixxByYas:
        return 'MIXX_BY_YAS';

      case PaymentProvider.visa:
        return 'VISA';

      case PaymentProvider.mastercard:
        return 'MASTERCARD';

      case PaymentProvider.unknown:
        return 'UNKNOWN';
    }
  }

  // ===========================================================
  // PARSING DE LA RÉPONSE BACKEND
  // ===========================================================

  PaymentResult _parseResponse(dynamic data) {
    if (data is! Map) {
      throw const PaymentServiceException(
        'Réponse invalide du serveur de paiement.',
      );
    }

    final json = Map<String, dynamic>.from(data);

    final success = json['success'] == true;

    if (!success) {
      throw PaymentServiceException(
        json['message']?.toString() ??
            'Le serveur n’a pas accepté la demande.',
      );
    }

    final rawStatus = json['status']?.toString().toLowerCase();

    final expiresAtRaw = json['expires_at'];

    return PaymentResult(
      paymentId: json['payment_id']?.toString(),
      transactionReference:
          json['transaction_reference']?.toString(),
      status: _parseStatus(rawStatus),
      message: json['message']?.toString() ?? 'Demande traitée.',
      checkoutUrl: json['payment_url']?.toString(),
      expiresAt: expiresAtRaw == null
          ? null
          : DateTime.tryParse(expiresAtRaw.toString()),
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const {},
    );
  }

  PaymentStatus _parseStatus(String? status) {
    switch (status) {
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

  // ===========================================================
  // VALIDATIONS
  // ===========================================================

  void _validateRequest(PaymentRequest request) {
    _validateRequired(request.accountId, 'Compte de facturation');
    _validateRequired(request.planId, 'Plan');
    _validateRequired(request.currency, 'Devise');
    _validateRequired(request.countryCode, 'Pays');

    if (!const ['monthly', 'yearly'].contains(request.billingPeriod)) {
      throw const PaymentServiceException(
        'Périodicité invalide.',
      );
    }

    if (request.method == PaymentMethodType.mobileMoney) {
      _validateRequired(
        request.phoneNumber ?? '',
        'Numéro Mobile Money',
      );
    }

    if (request.provider == PaymentProvider.unknown) {
      throw const PaymentServiceException(
        'Prestataire de paiement invalide.',
      );
    }

    if (request.method == PaymentMethodType.bankCard &&
        request.provider != PaymentProvider.visa &&
        request.provider != PaymentProvider.mastercard) {
      throw const PaymentServiceException(
        'Le prestataire sélectionné ne correspond pas à une carte.',
      );
    }
  }

  void _validateRequired(String value, String field) {
    if (value.trim().isEmpty) {
      throw PaymentServiceException(
        '$field obligatoire.',
      );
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

/// =============================================================
/// EXCEPTION PAYMENT
/// =============================================================

class PaymentServiceException implements Exception {
  final String message;
  final int? statusCode;
  final Object? cause;

  const PaymentServiceException(
    this.message, {
    this.statusCode,
    this.cause,
  });

  @override
  String toString() {
    return cause == null
        ? message
        : '$message Cause: $cause';
  }
}
