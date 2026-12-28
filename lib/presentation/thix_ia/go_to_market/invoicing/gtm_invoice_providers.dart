//lib/presentation/thix_ia/go_to_market/invoicing/gtm_invoice_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'gtm_invoice_models.dart';
import 'gtm_invoice_pdf.dart';
import 'gtm_invoice_repository.dart';
import 'gtm_invoice_settings.dart';
import 'gtm_invoice_settings_repository.dart';

// ══════════════════════════════════════════════════════════════
// REPOSITORY
// ══════════════════════════════════════════════════════════════
final gtmInvoiceRepositoryProvider = Provider<GtmInvoiceRepository>(
  (ref) => GtmInvoiceRepository(),
);

/// ✅ Réactive le repository paramètres existant (source unique entreprise).
final gtmInvoiceSettingsRepositoryProvider =
    Provider<GtmInvoiceSettingsRepository>(
  (ref) => GtmInvoiceSettingsRepository(),
);

// ══════════════════════════════════════════════════════════════
// PROVIDERS · LECTURE
// ══════════════════════════════════════════════════════════════

/// Tous les documents (factures, devis, reçus)
final gtmDocumentsProvider =
    FutureProvider.autoDispose.family<List<GtmInvoice>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getDocuments(shopId: shopId),
);

/// Factures uniquement
final gtmInvoicesProvider =
    FutureProvider.autoDispose.family<List<GtmInvoice>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getDocuments(
        shopId: shopId,
        type: GtmDocumentType.invoice,
      ),
);

/// Devis uniquement
final gtmQuotesProvider =
    FutureProvider.autoDispose.family<List<GtmInvoice>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getDocuments(
        shopId: shopId,
        type: GtmDocumentType.quote,
      ),
);

/// Reçus uniquement
final gtmReceiptsProvider =
    FutureProvider.autoDispose.family<List<GtmInvoice>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getDocuments(
        shopId: shopId,
        type: GtmDocumentType.receipt,
      ),
);

/// Détail d'un document
final gtmDocumentDetailProvider =
    FutureProvider.autoDispose.family<GtmInvoice?, String>(
  (ref, documentId) => ref.watch(gtmInvoiceRepositoryProvider).getDocument(documentId),
);

/// Paiements d'une facture
final gtmInvoicePaymentsProvider =
    FutureProvider.autoDispose.family<List<GtmInvoicePayment>, String>(
  (ref, invoiceId) => ref.watch(gtmInvoiceRepositoryProvider).getPayments(invoiceId),
);

/// Recherche
final gtmDocumentSearchProvider = FutureProvider.autoDispose.family<
    List<GtmInvoice>, ({String shopId, String search})>(
  (ref, params) => ref.watch(gtmInvoiceRepositoryProvider).searchDocuments(
        shopId: params.shopId,
        search: params.search,
      ),
);

/// Factures en retard
final gtmOverdueInvoicesProvider =
    FutureProvider.autoDispose.family<List<GtmInvoice>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getOverdue(shopId),
);

/// Documents d'un client (pour la fiche client)
final gtmCustomerDocumentsProvider = FutureProvider.autoDispose.family<
    List<GtmInvoice>, ({String shopId, String customerId})>(
  (ref, p) => ref.watch(gtmInvoiceRepositoryProvider).getDocuments(shopId: p.shopId).then((docs) => docs.where((d) => d.customerId == p.customerId).toList()),
);

/// Statistiques facturation
final gtmInvoiceStatsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>(
  (ref, shopId) => ref.watch(gtmInvoiceRepositoryProvider).getStats(shopId),
);

// ══════════════════════════════════════════════════════════════
// ✅ DONNÉES PDF · entreprise + logo + paiements
// ══════════════════════════════════════════════════════════════
/// Non-autoDispose : invalidé explicitement avant chaque génération PDF
/// pour garantir des paramètres/logo/paiements frais.
final gtmInvoicePdfDataProvider = FutureProvider.family<
    GtmInvoicePdfData, ({String shopId, String invoiceId})>((ref, p) async {
  final settings =
      await ref.watch(gtmInvoiceSettingsRepositoryProvider).getSettings(p.shopId);
  final payments =
      await ref.watch(gtmInvoicePaymentsProvider(p.invoiceId).future);

  Uint8List? logoBytes;
  final logoUrl = settings.logoUrl;
  if (logoUrl != null && logoUrl.isNotEmpty) {
    try {
      final res = await http.get(Uri.parse(logoUrl));
      if (res.statusCode == 200) logoBytes = res.bodyBytes;
    } catch (_) {
      // Logo indisponible : le PDF reste généré sans logo.
    }
  }

  return GtmInvoicePdfData(
    businessName: settings.businessName,
    address: settings.address,
    phone: settings.phone,
    email: settings.email,
    taxNumber: settings.taxNumber,
    website: settings.website,
    footer: settings.footer,
    logoBytes: logoBytes,
    payments: payments,
  );
});

// ══════════════════════════════════════════════════════════════
// CONTROLLER · ACTIONS
// ══════════════════════════════════════════════════════════════

final gtmInvoiceActionsProvider =
    AsyncNotifierProvider<GtmInvoiceActions, void>(GtmInvoiceActions.new);

class GtmInvoiceActions extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  GtmInvoiceRepository get _repo => ref.read(gtmInvoiceRepositoryProvider);

  // ── Invalidation ciblée après mutation ─────────────────────
  void _invalidateShop(String shopId) {
    ref.invalidate(gtmDocumentsProvider(shopId));
    ref.invalidate(gtmInvoicesProvider(shopId));
    ref.invalidate(gtmQuotesProvider(shopId));
    ref.invalidate(gtmReceiptsProvider(shopId));
    ref.invalidate(gtmOverdueInvoicesProvider(shopId));
    ref.invalidate(gtmInvoiceStatsProvider(shopId));
  }

  void _invalidateDetail(String documentId) {
    ref.invalidate(gtmDocumentDetailProvider(documentId));
  }

  // ── CRUD ───────────────────────────────────────────────────
  Future<GtmInvoice> create(GtmInvoice invoice) async {
    final created = await _execute(() => _repo.createDocument(invoice));
    _invalidateShop(created.shopId);
    return created;
  }

  Future<GtmInvoice> updateInvoice(GtmInvoice invoice) async {
    final updated = await _execute(() => _repo.updateDocument(invoice));
    _invalidateShop(updated.shopId);
    _invalidateDetail(updated.id);
    return updated;
  }

  Future<void> deleteDraft({
    required String invoiceId,
    required String shopId,
  }) async {
    await _execute(() => _repo.deleteDraft(invoiceId: invoiceId, shopId: shopId));
    _invalidateShop(shopId);
    _invalidateDetail(invoiceId);
  }

  // ── Statuts ────────────────────────────────────────────────
  Future<GtmInvoice> markSent({
    required String invoiceId,
    required String shopId,
  }) async {
    final updated = await _execute(
      () => _repo.updateStatus(
        invoiceId: invoiceId,
        shopId: shopId,
        status: GtmInvoiceStatus.sent,
      ),
    );
    _invalidateShop(shopId);
    _invalidateDetail(invoiceId);
    return updated;
  }

  Future<GtmInvoice> cancel({
    required String invoiceId,
    required String shopId,
  }) async {
    await _execute(() => _repo.cancel(invoiceId, shopId));
    _invalidateShop(shopId);
    _invalidateDetail(invoiceId);
    return (await _repo.getDocument(invoiceId))!;
  }

  Future<GtmInvoice> updateStatus({
    required String invoiceId,
    required String shopId,
    required GtmInvoiceStatus status,
  }) async {
    final updated = await _execute(
      () => _repo.updateStatus(invoiceId: invoiceId, shopId: shopId, status: status),
    );
    _invalidateShop(shopId);
    _invalidateDetail(invoiceId);
    return updated;
  }

  // ── Paiements ──────────────────────────────────────────────
  Future<GtmInvoicePayment> addPayment({
    required String invoiceId,
    required double amount,
    required String currency,
    required String method,
    String? reference,
    String? notes,
  }) async {
    final payment = await _execute(
      () => _repo.addPayment(
        invoiceId: invoiceId,
        amount: amount,
        currency: currency,
        method: method,
        reference: reference,
        notes: notes,
      ),
    );

    ref.invalidate(gtmInvoicePaymentsProvider(invoiceId));
    _invalidateDetail(invoiceId);

    try {
      final inv = await _repo.getDocument(invoiceId);
      if (inv != null) _invalidateShop(inv.shopId);
    } catch (_) {}

    return payment;
  }

  // ── Wrapper uniforme ───────────────────────────────────────
  Future<T> _execute<T>(Future<T> Function() action) async {
    state = const AsyncLoading();
    try {
      final result = await action();
      state = const AsyncData(null);
      return result;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }
}
