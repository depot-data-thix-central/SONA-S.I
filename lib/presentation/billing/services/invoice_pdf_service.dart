import 'dart:convert';
import 'dart:typed_data';

import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// PDF produits CÔTÉ SERVEUR (billing-invoice-pdf) à partir de données fiables.
/// Le client ne fait que décoder et afficher — jamais générer de montant.
class InvoicePdfService {
  InvoicePdfService({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient? _lazy;
  SupabaseClient get _client => _injected ?? (_lazy ??= Supabase.instance.client);

  Future<Uint8List> fetchPdf({
    required String invoiceId,
    bool receipt = false,
  }) async {
    final res = await _client.functions.invoke(
      'billing-invoice-pdf',
      body: {'invoice_id': invoiceId, 'type': receipt ? 'receipt' : 'invoice'},
    );
    final data = res.data;
    if (data is! Map || data['success'] != true || data['pdf_base64'] == null) {
      final msg = data is Map ? data['message']?.toString() : null;
      throw InvoicePdfException(msg ?? 'PDF indisponible.');
    }
    return base64Decode(data['pdf_base64'] as String);
  }

  Future<void> openPdf({
    required String invoiceId,
    required String filename,
    bool receipt = false,
  }) async {
    final bytes = await fetchPdf(invoiceId: invoiceId, receipt: receipt);
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: filename);
  }

  Future<void> sharePdf({
    required String invoiceId,
    required String filename,
    bool receipt = false,
  }) async {
    final bytes = await fetchPdf(invoiceId: invoiceId, receipt: receipt);
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}

class InvoicePdfException implements Exception {
  final String message;
  const InvoicePdfException(this.message);
  @override
  String toString() => message;
}
