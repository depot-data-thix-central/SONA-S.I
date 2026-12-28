
// lib/presentation/thix_ia/go_to_market/finance/repositories/gtm_budget_repository.dart

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gtm_budget_model.dart';

class GtmBudgetRepository {
  final SupabaseClient _db;

  GtmBudgetRepository(this._db);

  static const String table = 'gtm_budgets';

  // ===========================================================================
  // GET BUDGETS
  // ===========================================================================

  Future<List<GtmBudgetModel>> getBudgets({
    required String shopId,
    String? status,
    String? periodType,
    String? categoryId,
    String? departmentId,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      var query = _db
          .from(table)
          .select()
          .eq('shop_id', shopId);

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }

      if (periodType != null && periodType.isNotEmpty) {
        query = query.eq('period_type', periodType);
      }

      if (categoryId != null && categoryId.isNotEmpty) {
        query = query.eq('category_id', categoryId);
      }

      if (departmentId != null && departmentId.isNotEmpty) {
        query = query.eq('department_id', departmentId);
      }

      if (startDate != null) {
        query = query.gte(
          'end_date',
          _dateOnly(startDate),
        );
      }

      if (endDate != null) {
        query = query.lte(
          'start_date',
          _dateOnly(endDate),
        );
      }

      final rows = await query
          .order('start_date', ascending: false)
          .range(offset, offset + limit - 1);

      return rows
          .map(
            (row) => GtmBudgetModel.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les budgets : $e');
    }
  }

  // ===========================================================================
  // GET ONE BUDGET
  // ===========================================================================

  Future<GtmBudgetModel?> getBudgetById({
    required String shopId,
    required String budgetId,
  }) async {
    try {
      final row = await _db
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .eq('id', budgetId)
          .maybeSingle();

      if (row == null) return null;

      return GtmBudgetModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de charger ce budget : $e');
    }
  }

  // ===========================================================================
  // CREATE BUDGET
  // ===========================================================================

  Future<GtmBudgetModel> createBudget(
    GtmBudgetModel budget,
  ) async {
    final errors = budget.validate();

    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    try {
      final row = await _db
          .from(table)
          .insert(budget.toInsertJson())
          .select()
          .single();

      return GtmBudgetModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de créer le budget : $e');
    }
  }

  // ===========================================================================
  // UPDATE BUDGET
  // ===========================================================================

  Future<GtmBudgetModel> updateBudget(
    GtmBudgetModel budget,
  ) async {
    if (budget.id == null || budget.id!.isEmpty) {
      throw Exception('Identifiant du budget manquant.');
    }

    final errors = budget.validate();

    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    try {
      final row = await _db
          .from(table)
          .update(budget.toUpdateJson())
          .eq('id', budget.id!)
          .eq('shop_id', budget.shopId)
          .select()
          .single();

      return GtmBudgetModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de modifier le budget : $e');
    }
  }

  // ===========================================================================
  // CHANGE STATUS
  // ===========================================================================

  Future<GtmBudgetModel> changeBudgetStatus({
    required String shopId,
    required String budgetId,
    required String status,
  }) async {
    if (!GtmBudgetModel.statuses.contains(status)) {
      throw Exception('Statut de budget invalide.');
    }

    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final Map<String, dynamic> payload;

      switch (status) {
        case 'active':
          payload = {
            'status': 'active',
            'archived_at': null,
            'updated_at': now,
          };
          break;
        case 'completed':
          payload = {
            'status': 'completed',
            'completed_at': now,
            'updated_at': now,
          };
          break;
        case 'archived':
          payload = {
            'status': 'archived',
            'archived_at': now,
            'updated_at': now,
          };
          break;
        default:
          throw ArgumentError(
            'Transition de statut non prise en charge : $status',
          );
      }

      final row = await _db
          .from(table)
          .update(payload)
          .eq('shop_id', shopId)
          .eq('id', budgetId)
          .select()
          .single();

      return GtmBudgetModel.fromJson(
        Map<String, dynamic>.from(row),
      );
    } catch (e) {
      throw Exception('Impossible de changer le statut du budget : $e');
    }
  }

  // ===========================================================================
  // ACTIVE BUDGETS
  // ===========================================================================

  Future<List<GtmBudgetModel>> getActiveBudgets({
    required String shopId,
  }) async {
    try {
      final rows = await _db
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .eq('status', 'active')
          .order('start_date', ascending: true);

      return rows
          .map(
            (row) => GtmBudgetModel.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les budgets actifs : $e');
    }
  }

  // ===========================================================================
  // BUDGETS OVER LIMIT
  // ===========================================================================

  Future<List<GtmBudgetModel>> getOverBudget({
    required String shopId,
  }) async {
    final budgets = await getActiveBudgets(shopId: shopId);

    return budgets.where((budget) => budget.isOverBudget).toList();
  }

  // ===========================================================================
  // BUDGET SUMMARY
  // ===========================================================================

  Future<Map<String, dynamic>> getBudgetSummary({
    required String shopId,
  }) async {
    try {
      final budgets = await getActiveBudgets(shopId: shopId);

      double totalBudget = 0;
      double totalSpent = 0;
      double totalCommitted = 0;
      int overBudgetCount = 0;
      int nearLimitCount = 0;

      for (final budget in budgets) {
        totalBudget += budget.budgetAmount;
        totalSpent += budget.spentAmount;
        totalCommitted += budget.committedAmount;

        if (budget.isOverBudget) {
          overBudgetCount++;
        }

        if (budget.isNearLimit) {
          nearLimitCount++;
        }
      }

      return {
        'budget_count': budgets.length,
        'total_budget': totalBudget,
        'total_spent': totalSpent,
        'total_committed': totalCommitted,
        'total_remaining': totalBudget - totalSpent,
        'total_available': totalBudget -
            totalSpent -
            totalCommitted,
        'over_budget_count': overBudgetCount,
        'near_limit_count': nearLimitCount,
      };
    } catch (e) {
      throw Exception('Impossible de calculer le résumé des budgets : $e');
    }
  }

  // ===========================================================================
  // DELETE BUDGET
  // ===========================================================================

  Future<void> deleteBudget({
    required String shopId,
    required String budgetId,
  }) async {
    try {
      await _db
          .from(table)
          .delete()
          .eq('shop_id', shopId)
          .eq('id', budgetId)
          .eq('status', 'draft');
    } catch (e) {
      throw Exception('Impossible de supprimer le budget : $e');
    }
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  String _dateOnly(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
