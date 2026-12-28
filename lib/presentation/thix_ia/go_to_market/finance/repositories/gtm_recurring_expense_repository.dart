
// lib/presentation/thix_ia/go_to_market/finance/repositories/gtm_recurring_expense_repository.dart
//
// SONA S.I — Go to Market · Recurring Expense Repository
// Accès aux données des dépenses récurrentes via Supabase.
// Les occurrences et les compteurs sont contrôlés côté serveur.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gtm_recurring_expense_model.dart';

class GtmRecurringExpenseRepository {
  final SupabaseClient _client;

  static const String table = 'gtm_recurring_expenses';

  GtmRecurringExpenseRepository(this._client);

  // ---------------------------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------------------------

  Future<GtmRecurringExpenseModel> createRecurringExpense({
    required GtmRecurringExpenseModel expense,
  }) async {
    final errors = expense.validate();

    if (errors.isNotEmpty) {
      throw ArgumentError(errors.join('\n'));
    }

    final payload = expense.toInsertJson();

    final response = await _client
        .from(table)
        .insert(payload)
        .select()
        .single();

    return GtmRecurringExpenseModel.fromJson(response);
  }

  // ---------------------------------------------------------------------------
  // READ
  // ---------------------------------------------------------------------------

  Future<List<GtmRecurringExpenseModel>> getRecurringExpenses({
    required String shopId,
    String? status,
    String? frequency,
    int limit = 100,
    int offset = 0,
  }) async {
    if (shopId.trim().isEmpty) {
      throw ArgumentError('shopId est obligatoire.');
    }

    if (limit < 1 || offset < 0) {
      throw ArgumentError('Pagination invalide.');
    }

    var query = _client
        .from(table)
        .select()
        .eq('shop_id', shopId);

    if (status != null && status.isNotEmpty) {
      query = query.eq('status', status);
    }

    if (frequency != null && frequency.isNotEmpty) {
      query = query.eq('frequency', frequency);
    }

    final response = await query
        .order('next_due_date', ascending: true)
        .range(offset, offset + limit - 1);

    return response
        .map(
          (row) => GtmRecurringExpenseModel.fromJson(
            Map<String, dynamic>.from(row),
          ),
        )
        .toList();
  }

  Future<GtmRecurringExpenseModel?> getRecurringExpenseById({
    required String shopId,
    required String recurringExpenseId,
  }) async {
    if (shopId.trim().isEmpty || recurringExpenseId.trim().isEmpty) {
      throw ArgumentError('shopId et recurringExpenseId sont obligatoires.');
    }

    final response = await _client
        .from(table)
        .select()
        .eq('shop_id', shopId)
        .eq('id', recurringExpenseId)
        .maybeSingle();

    if (response == null) return null;

    return GtmRecurringExpenseModel.fromJson(response);
  }

  Future<List<GtmRecurringExpenseModel>> getDueRecurringExpenses({
    required String shopId,
    DateTime? asOf,
    int limit = 100,
  }) async {
    if (shopId.trim().isEmpty) {
      throw ArgumentError('shopId est obligatoire.');
    }

    final date = (asOf ?? DateTime.now()).toUtc().toIso8601String();

    final response = await _client
        .from(table)
        .select()
        .eq('shop_id', shopId)
        .eq('status', GtmRecurringExpenseModel.statusActive)
        .lte('next_due_date', date)
        .order('next_due_date', ascending: true)
        .limit(limit);

    return response
        .map(
          (row) => GtmRecurringExpenseModel.fromJson(
            Map<String, dynamic>.from(row),
          ),
        )
        .toList();
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  Future<GtmRecurringExpenseModel> updateRecurringExpense({
    required GtmRecurringExpenseModel expense,
  }) async {
    final id = expense.id;

    if (id == null || id.trim().isEmpty) {
      throw ArgumentError(
        'Une dépense récurrente doit avoir un identifiant pour être modifiée.',
      );
    }

    final errors = expense.validate();

    if (errors.isNotEmpty) {
      throw ArgumentError(errors.join('\n'));
    }

    final response = await _client
        .from(table)
        .update(expense.toUpdateJson())
        .eq('id', id)
        .eq('shop_id', expense.shopId)
        .select()
        .single();

    return GtmRecurringExpenseModel.fromJson(response);
  }

  Future<GtmRecurringExpenseModel> changeStatus({
    required String shopId,
    required String recurringExpenseId,
    required String status,
  }) async {
    if (!GtmRecurringExpenseModel.statuses.contains(status)) {
      throw ArgumentError('Statut invalide : $status');
    }

    final response = await _client
        .from(table)
        .update({
          'status': status,
          if (status == GtmRecurringExpenseModel.statusCancelled)
            'auto_generate': false,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('shop_id', shopId)
        .eq('id', recurringExpenseId)
        .select()
        .single();

    return GtmRecurringExpenseModel.fromJson(response);
  }

  Future<GtmRecurringExpenseModel> pause({
    required String shopId,
    required String recurringExpenseId,
  }) {
    return changeStatus(
      shopId: shopId,
      recurringExpenseId: recurringExpenseId,
      status: GtmRecurringExpenseModel.statusPaused,
    );
  }

  Future<GtmRecurringExpenseModel> resume({
    required String shopId,
    required String recurringExpenseId,
  }) {
    return changeStatus(
      shopId: shopId,
      recurringExpenseId: recurringExpenseId,
      status: GtmRecurringExpenseModel.statusActive,
    );
  }

  Future<GtmRecurringExpenseModel> cancel({
    required String shopId,
    required String recurringExpenseId,
  }) {
    return changeStatus(
      shopId: shopId,
      recurringExpenseId: recurringExpenseId,
      status: GtmRecurringExpenseModel.statusCancelled,
    );
  }

  // ---------------------------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------------------------

  /// Suppression réservée aux brouillons.
  ///
  /// Le statut draft doit être présent dans le schéma et autorisé
  /// par la politique métier avant utilisation de cette méthode.
  Future<void> deleteDraft({
    required String shopId,
    required String recurringExpenseId,
  }) async {
    await _client
        .from(table)
        .delete()
        .eq('shop_id', shopId)
        .eq('id', recurringExpenseId)
        .eq('status', 'draft');
  }

  // ---------------------------------------------------------------------------
  // COUNTS
  // ---------------------------------------------------------------------------

  Future<int> countRecurringExpenses({
    required String shopId,
    String? status,
  }) async {
    var query = _client
        .from(table)
        .select('id')
        .eq('shop_id', shopId);

    if (status != null && status.isNotEmpty) {
      query = query.eq('status', status);
    }

    final response = await query.count(CountOption.exact);

    return response.count;
  }

  Future<Map<String, int>> getStatusCounts({
    required String shopId,
  }) async {
    final results = await Future.wait([
      countRecurringExpenses(
        shopId: shopId,
        status: GtmRecurringExpenseModel.statusActive,
      ),
      countRecurringExpenses(
        shopId: shopId,
        status: GtmRecurringExpenseModel.statusPaused,
      ),
      countRecurringExpenses(
        shopId: shopId,
        status: GtmRecurringExpenseModel.statusCompleted,
      ),
      countRecurringExpenses(
        shopId: shopId,
        status: GtmRecurringExpenseModel.statusCancelled,
      ),
    ]);

    return {
      GtmRecurringExpenseModel.statusActive: results[0],
      GtmRecurringExpenseModel.statusPaused: results[1],
      GtmRecurringExpenseModel.statusCompleted: results[2],
      GtmRecurringExpenseModel.statusCancelled: results[3],
    };
  }
}
