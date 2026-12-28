import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gtm_expense_model.dart';

/// Repository pour la gestion des dépenses GTM.
/// 
/// Fournit un accès complet aux opérations CRUD, aux statistiques,
/// aux transitions de statut, et à la gestion des paiements.
class GtmExpenseRepository {
  final SupabaseClient _db;

  GtmExpenseRepository(this._db);

  static const String table = 'gtm_expenses';
  static const String paymentsTable = 'gtm_expense_payments';

  // ---------------------------------------------------------------------------
  // LIST & SEARCH
  // ---------------------------------------------------------------------------

  /// Récupère les dépenses avec filtres, pagination et tri.
  Future<List<GtmExpenseModel>> getExpenses({
    required String shopId,
    String? categoryId,
    String? accountId,
    String? supplierId,
    String? approvalStatus,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? dueBefore,
    DateTime? dueAfter,
    double? minAmount,
    double? maxAmount,
    String? query,
    String orderBy = 'expense_date',
    bool ascending = false,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      var queryBuilder = _db.from(table).select().eq('shop_id', shopId);

      if (categoryId != null && categoryId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('category_id', categoryId);
      }
      if (accountId != null && accountId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('account_id', accountId);
      }
      if (supplierId != null && supplierId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('supplier_id', supplierId);
      }
      if (approvalStatus != null && approvalStatus.isNotEmpty) {
        queryBuilder = queryBuilder.eq('approval_status', approvalStatus);
      }
      if (paymentStatus != null && paymentStatus.isNotEmpty) {
        queryBuilder = queryBuilder.eq('payment_status', paymentStatus);
      }
      if (startDate != null) {
        queryBuilder = queryBuilder.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        queryBuilder = queryBuilder.lte('expense_date', _dateOnly(endDate));
      }
      if (dueBefore != null) {
        queryBuilder = queryBuilder.lte('due_date', _dateOnly(dueBefore));
      }
      if (dueAfter != null) {
        queryBuilder = queryBuilder.gte('due_date', _dateOnly(dueAfter));
      }
      if (minAmount != null) {
        queryBuilder = queryBuilder.gte('total_amount', minAmount);
      }
      if (maxAmount != null) {
        queryBuilder = queryBuilder.lte('total_amount', maxAmount);
      }
      if (query != null && query.isNotEmpty) {
        final sanitized = query.trim().replaceAll(RegExp(r'[%_]'), r'\\$&');
        queryBuilder = queryBuilder.or(
          'title.ilike.%$sanitized%,'
          'description.ilike.%$sanitized%,'
          'reference.ilike.%$sanitized%,'
          'supplier_name.ilike.%$sanitized%',
        );
      }

      final rows = await queryBuilder
          .order(orderBy, ascending: ascending)
          .range(offset, offset + limit - 1);

      return rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les dépenses : $e');
    }
  }

  /// Récupère les dépenses paginées avec le total pour l'UI.
  Future<({List<GtmExpenseModel> expenses, int total})> getExpensesPaginated({
    required String shopId,
    String? categoryId,
    String? accountId,
    String? supplierId,
    String? approvalStatus,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? dueBefore,
    DateTime? dueAfter,
    double? minAmount,
    double? maxAmount,
    String? query,
    String orderBy = 'expense_date',
    bool ascending = false,
    int page = 1,
    int pageSize = 20,
  }) async {
    final offset = (page - 1) * pageSize;
    final expenses = await getExpenses(
      shopId: shopId,
      categoryId: categoryId,
      accountId: accountId,
      supplierId: supplierId,
      approvalStatus: approvalStatus,
      paymentStatus: paymentStatus,
      startDate: startDate,
      endDate: endDate,
      dueBefore: dueBefore,
      dueAfter: dueAfter,
      minAmount: minAmount,
      maxAmount: maxAmount,
      query: query,
      orderBy: orderBy,
      ascending: ascending,
      limit: pageSize,
      offset: offset,
    );

    final total = await countExpenses(
      shopId: shopId,
      categoryId: categoryId,
      accountId: accountId,
      supplierId: supplierId,
      approvalStatus: approvalStatus,
      paymentStatus: paymentStatus,
      startDate: startDate,
      endDate: endDate,
      dueBefore: dueBefore,
      dueAfter: dueAfter,
      minAmount: minAmount,
      maxAmount: maxAmount,
      query: query,
    );

    return (expenses: expenses, total: total);
  }

  /// Recherche rapide dans les dépenses.
  Future<List<GtmExpenseModel>> search({
    required String shopId,
    required String query,
    int limit = 20,
  }) async {
    return getExpenses(shopId: shopId, query: query, limit: limit);
  }

  // ---------------------------------------------------------------------------
  // GET ONE
  // ---------------------------------------------------------------------------

  /// Récupère une dépense par son ID.
  Future<GtmExpenseModel?> getExpenseById({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(table)
          .select()
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger cette dépense : $e');
    }
  }

  /// Récupère les dépenses en retard.
  Future<List<GtmExpenseModel>> getOverdueExpenses({
    required String shopId,
    int limit = 50,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return getExpenses(
      shopId: shopId,
      paymentStatus: GtmExpenseModel.paymentUnpaid,
      dueBefore: today,
      orderBy: 'due_date',
      ascending: true,
      limit: limit,
    );
  }

  /// Récupère les dépenses à échéance prochaine (dans les X jours).
  Future<List<GtmExpenseModel>> getUpcomingDueExpenses({
    required String shopId,
    int days = 7,
    int limit = 50,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final future = today.add(Duration(days: days));

    return getExpenses(
      shopId: shopId,
      paymentStatus: GtmExpenseModel.paymentUnpaid,
      dueAfter: today,
      dueBefore: future,
      orderBy: 'due_date',
      ascending: true,
      limit: limit,
    );
  }

  /// Récupère les dépenses par fournisseur.
  Future<List<GtmExpenseModel>> getBySupplier({
    required String shopId,
    required String supplierId,
    int limit = 50,
  }) async {
    return getExpenses(shopId: shopId, supplierId: supplierId, limit: limit);
  }

  /// Récupère les dépenses par catégorie.
  Future<List<GtmExpenseModel>> getByCategory({
    required String shopId,
    required String categoryId,
    int limit = 50,
  }) async {
    return getExpenses(shopId: shopId, categoryId: categoryId, limit: limit);
  }

  // ---------------------------------------------------------------------------
  // CREATE
  // ---------------------------------------------------------------------------

  /// Crée une nouvelle dépense.
  Future<GtmExpenseModel> createExpense(GtmExpenseModel expense) async {
    final errors = expense.validate();
    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    try {
      final payload = expense.toInsertJson();
      final row = await _db.from(table).insert(payload).select().single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer la dépense : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  /// Met à jour une dépense existante.
  Future<GtmExpenseModel> updateExpense(GtmExpenseModel expense) async {
    if (expense.id == null || expense.id!.isEmpty) {
      throw Exception('Identifiant de dépense manquant.');
    }

    final errors = expense.validate();
    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
    }

    // Vérifier que la dépense peut être éditée
    if (!expense.canEdit) {
      throw Exception(
        'Cette dépense ne peut pas être modifiée (statut : ${expense.approvalLabel}, paiement : ${expense.paymentLabel}).',
      );
    }

    try {
      final row = await _db
          .from(table)
          .update(expense.toUpdateJson())
          .eq('id', expense.id!)
          .eq('shop_id', expense.shopId)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de modifier la dépense : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // STATUS TRANSITIONS
  // ---------------------------------------------------------------------------

  /// Soumet une dépense brouillon pour approbation (draft → pending).
  Future<GtmExpenseModel> submitForApproval({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      // Vérifier que la dépense existe et est en brouillon
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.isDraft) {
        throw Exception('Seules les dépenses brouillon peuvent être soumises.');
      }

      final row = await _db
          .from(table)
          .update({'approval_status': GtmExpenseModel.approvalPending})
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .eq('approval_status', GtmExpenseModel.approvalDraft)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de soumettre la dépense : $e');
    }
  }

  /// Approuve une dépense en attente (pending → approved).
  Future<GtmExpenseModel> approveExpense({
    required String expenseId,
    required String shopId,
    required String approvedBy,
  }) async {
    if (approvedBy.trim().isEmpty) {
      throw Exception('Identifiant de l\'approbateur obligatoire.');
    }

    try {
      // Vérifier que la dépense existe et est en attente
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.isPending) {
        throw Exception('Seules les dépenses en attente peuvent être approuvées.');
      }

      final row = await _db
          .from(table)
          .update({
            'approval_status': GtmExpenseModel.approvalApproved,
            'approved_by': approvedBy,
            'approved_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .eq('approval_status', GtmExpenseModel.approvalPending)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'approuver la dépense : $e');
    }
  }

  /// Rejette une dépense en attente (pending → rejected).
  Future<GtmExpenseModel> rejectExpense({
    required String expenseId,
    required String shopId,
    required String reason,
    required String rejectedBy,
  }) async {
    if (reason.trim().isEmpty) {
      throw Exception('Le motif du rejet est obligatoire.');
    }
    if (rejectedBy.trim().isEmpty) {
      throw Exception('Identifiant du rejeteur obligatoire.');
    }

    try {
      // Vérifier que la dépense existe et est en attente
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.isPending) {
        throw Exception('Seules les dépenses en attente peuvent être rejetées.');
      }

      final row = await _db
          .from(table)
          .update({
            'approval_status': GtmExpenseModel.approvalRejected,
            'rejected_reason': reason.trim(),
            'rejected_at': DateTime.now().toUtc().toIso8601String(),
            'rejected_by': rejectedBy,
          })
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .eq('approval_status', GtmExpenseModel.approvalPending)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de rejeter la dépense : $e');
    }
  }

  /// Rouvre une dépense rejetée (rejected → draft).
  Future<GtmExpenseModel> reopenExpense({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      // Vérifier que la dépense existe et est rejetée
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.isRejected) {
        throw Exception('Seules les dépenses rejetées peuvent être rouvertes.');
      }

      final row = await _db
          .from(table)
          .update({
            'approval_status': GtmExpenseModel.approvalDraft,
            'rejected_reason': null,
            'rejected_at': null,
            'rejected_by': null,
          })
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .eq('approval_status', GtmExpenseModel.approvalRejected)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de rouvrir la dépense : $e');
    }
  }

  /// Annule une dépense (n'importe quel statut → cancelled).
  Future<GtmExpenseModel> cancelExpense({
    required String expenseId,
    required String shopId,
    required String reason,
    required String cancelledBy,
  }) async {
    if (reason.trim().isEmpty) {
      throw Exception('Le motif de l\'annulation est obligatoire.');
    }
    if (cancelledBy.trim().isEmpty) {
      throw Exception('Identifiant de l\'annuleur obligatoire.');
    }

    try {
      // Vérifier que la dépense existe et n'est pas déjà payée
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (expense.isPaid) {
        throw Exception('Une dépense payée ne peut pas être annulée.');
      }

      final row = await _db
          .from(table)
          .update({
            'payment_status': GtmExpenseModel.paymentCancelled,
            'cancelled_reason': reason.trim(),
            'cancelled_at': DateTime.now().toUtc().toIso8601String(),
            'cancelled_by': cancelledBy,
          })
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .neq('payment_status', GtmExpenseModel.paymentPaid)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'annuler la dépense : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // DELETE
  // ---------------------------------------------------------------------------

  /// Supprime une dépense brouillon non comptabilisée.
  Future<void> deleteDraftExpense({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      // Vérifier que la dépense existe et est en brouillon
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.canDelete) {
        throw Exception('Cette dépense ne peut pas être supprimée.');
      }

      await _db
          .from(table)
          .delete()
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .eq('approval_status', GtmExpenseModel.approvalDraft)
          .eq('payment_status', GtmExpenseModel.paymentUnpaid);
    } catch (e) {
      throw Exception('Impossible de supprimer la dépense : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // PAYMENTS
  // ---------------------------------------------------------------------------

  /// Enregistre un paiement pour une dépense approuvée.
  Future<GtmExpenseModel> recordPayment({
    required String expenseId,
    required String shopId,
    required double amount,
    required String paymentMethod,
    required String accountId,
    String? reference,
    String? notes,
    DateTime? paymentDate,
  }) async {
    if (amount <= 0) {
      throw Exception('Le montant du paiement doit être supérieur à zéro.');
    }

    try {
      // Vérifier que la dépense existe et est approuvée
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.isApproved) {
        throw Exception('Seules les dépenses approuvées peuvent être payées.');
      }
      if (expense.isPaid) {
        throw Exception('Cette dépense est déjà payée.');
      }
      if (amount > expense.balanceDue) {
        throw Exception(
          'Le montant dépasse le solde restant (${expense.balanceDue}).',
        );
      }

      final now = paymentDate ?? DateTime.now();
      final newAmountPaid = expense.amountPaid + amount;
      final isFullyPaid = newAmountPaid >= expense.effectiveTotal;

      // Insérer le paiement
      await _db.from(paymentsTable).insert({
        'expense_id': expenseId,
        'amount': amount,
        'payment_method': paymentMethod,
        'account_id': accountId,
        'reference': reference,
        'notes': notes,
        'payment_date': now.toUtc().toIso8601String(),
      });

      // Mettre à jour la dépense
      final row = await _db
          .from(table)
          .update({
            'amount_paid': newAmountPaid,
            'payment_status': isFullyPaid
                ? GtmExpenseModel.paymentPaid
                : GtmExpenseModel.paymentPartiallyPaid,
            'payment_date': isFullyPaid ? now.toUtc().toIso8601String() : null,
          })
          .eq('id', expenseId)
          .eq('shop_id', shopId)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'enregistrer le paiement : $e');
    }
  }

  /// Récupère l'historique des paiements d'une dépense.
  Future<List<Map<String, dynamic>>> getPaymentHistory({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      // Vérifier que la dépense existe
      final expense = await getExpenseById(expenseId: expenseId, shopId: shopId);
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }

      final rows = await _db
          .from(paymentsTable)
          .select()
          .eq('expense_id', expenseId)
          .order('payment_date', ascending: false);

      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (e) {
      throw Exception('Impossible de charger l\'historique des paiements : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // COUNTS
  // ---------------------------------------------------------------------------

  /// Compte les dépenses avec filtres.
  Future<int> countExpenses({
    required String shopId,
    String? categoryId,
    String? accountId,
    String? supplierId,
    String? approvalStatus,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? dueBefore,
    DateTime? dueAfter,
    double? minAmount,
    double? maxAmount,
    String? query,
  }) async {
    try {
      var queryBuilder = _db.from(table).select('id').eq('shop_id', shopId);

      if (categoryId != null && categoryId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('category_id', categoryId);
      }
      if (accountId != null && accountId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('account_id', accountId);
      }
      if (supplierId != null && supplierId.isNotEmpty) {
        queryBuilder = queryBuilder.eq('supplier_id', supplierId);
      }
      if (approvalStatus != null && approvalStatus.isNotEmpty) {
        queryBuilder = queryBuilder.eq('approval_status', approvalStatus);
      }
      if (paymentStatus != null && paymentStatus.isNotEmpty) {
        queryBuilder = queryBuilder.eq('payment_status', paymentStatus);
      }
      if (startDate != null) {
        queryBuilder = queryBuilder.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        queryBuilder = queryBuilder.lte('expense_date', _dateOnly(endDate));
      }
      if (dueBefore != null) {
        queryBuilder = queryBuilder.lte('due_date', _dateOnly(dueBefore));
      }
      if (dueAfter != null) {
        queryBuilder = queryBuilder.gte('due_date', _dateOnly(dueAfter));
      }
      if (minAmount != null) {
        queryBuilder = queryBuilder.gte('total_amount', minAmount);
      }
      if (maxAmount != null) {
        queryBuilder = queryBuilder.lte('total_amount', maxAmount);
      }
      if (query != null && query.isNotEmpty) {
        final sanitized = query.trim().replaceAll(RegExp(r'[%_]'), r'\\$&');
        queryBuilder = queryBuilder.or(
          'title.ilike.%$sanitized%,'
          'description.ilike.%$sanitized%,'
          'reference.ilike.%$sanitized%,'
          'supplier_name.ilike.%$sanitized%',
        );
      }

      final rows = await queryBuilder;
      return rows.length;
    } catch (e) {
      throw Exception('Impossible de compter les dépenses : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // STATISTICS
  // ---------------------------------------------------------------------------

  /// Statistiques globales des dépenses.
  Future<Map<String, dynamic>> getStats({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      var queryBuilder = _db.from(table).select().eq('shop_id', shopId);

      if (startDate != null) {
        queryBuilder = queryBuilder.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        queryBuilder = queryBuilder.lte('expense_date', _dateOnly(endDate));
      }

      final rows = await queryBuilder;
      final expenses = rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      final totalAmount = expenses.fold<double>(0, (sum, e) => sum + e.effectiveTotal);
      final totalPaid = expenses.fold<double>(0, (sum, e) => sum + e.amountPaid);
      final totalPending = expenses.fold<double>(0, (sum, e) => sum + e.balanceDue);

      return {
        'count': expenses.length,
        'total_amount': totalAmount,
        'total_paid': totalPaid,
        'total_pending': totalPending,
        'draft_count': expenses.where((e) => e.isDraft).length,
        'pending_count': expenses.where((e) => e.isPending).length,
        'approved_count': expenses.where((e) => e.isApproved).length,
        'rejected_count': expenses.where((e) => e.isRejected).length,
        'paid_count': expenses.where((e) => e.isPaid).length,
        'partially_paid_count': expenses.where((e) => e.isPartiallyPaid).length,
        'overdue_count': expenses.where((e) => e.isOverdue).length,
      };
    } catch (e) {
      throw Exception('Impossible de charger les statistiques : $e');
    }
  }

  /// Statistiques mensuelles des dépenses.
  Future<List<Map<String, dynamic>>> getMonthlyStats({
    required String shopId,
    int months = 12,
  }) async {
    try {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month - months, 1);

      final rows = await _db
          .from(table)
          .select()
          .eq('shop_id', shopId)
          .gte('expense_date', _dateOnly(startDate));

      final expenses = rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      // Grouper par mois
      final grouped = <String, List<GtmExpenseModel>>{};
      for (final expense in expenses) {
        final key = '${expense.expenseDate.year}-${expense.expenseDate.month.toString().padLeft(2, '0')}';
        grouped.putIfAbsent(key, () => []).add(expense);
      }

      // Calculer les stats par mois
      final stats = grouped.entries.map((entry) {
        final monthExpenses = entry.value;
        final totalAmount = monthExpenses.fold<double>(0, (sum, e) => sum + e.effectiveTotal);
        final count = monthExpenses.length;

        return {
          'month': entry.key,
          'count': count,
          'total_amount': totalAmount,
          'average_amount': count > 0 ? totalAmount / count : 0,
        };
      }).toList();

      // Trier par mois décroissant
      stats.sort((a, b) => (b['month'] as String).compareTo(a['month'] as String));

      return stats;
    } catch (e) {
      throw Exception('Impossible de charger les statistiques mensuelles : $e');
    }
  }

  /// Répartition des dépenses par catégorie.
  Future<List<Map<String, dynamic>>> getCategoryBreakdown({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      var queryBuilder = _db.from(table).select().eq('shop_id', shopId);

      if (startDate != null) {
        queryBuilder = queryBuilder.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        queryBuilder = queryBuilder.lte('expense_date', _dateOnly(endDate));
      }

      final rows = await queryBuilder;
      final expenses = rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      // Grouper par catégorie
      final grouped = <String?, List<GtmExpenseModel>>{};
      for (final expense in expenses) {
        grouped.putIfAbsent(expense.categoryId, () => []).add(expense);
      }

      // Calculer les stats par catégorie
      final stats = grouped.entries.map((entry) {
        final categoryExpenses = entry.value;
        final totalAmount = categoryExpenses.fold<double>(0, (sum, e) => sum + e.effectiveTotal);
        final count = categoryExpenses.length;

        return {
          'category_id': entry.key,
          'count': count,
          'total_amount': totalAmount,
        };
      }).toList();

      // Trier par montant décroissant
      stats.sort((a, b) => (b['total_amount'] as double).compareTo(a['total_amount'] as double));

      return stats;
    } catch (e) {
      throw Exception('Impossible de charger la répartition par catégorie : $e');
    }
  }

  /// Répartition des dépenses par méthode de paiement.
  Future<List<Map<String, dynamic>>> getPaymentMethodBreakdown({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      var queryBuilder = _db.from(table).select().eq('shop_id', shopId);

      if (startDate != null) {
        queryBuilder = queryBuilder.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        queryBuilder = queryBuilder.lte('expense_date', _dateOnly(endDate));
      }

      final rows = await queryBuilder;
      final expenses = rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      // Grouper par méthode de paiement
      final grouped = <String?, List<GtmExpenseModel>>{};
      for (final expense in expenses) {
        grouped.putIfAbsent(expense.paymentMethod, () => []).add(expense);
      }

      // Calculer les stats par méthode
      final stats = grouped.entries.map((entry) {
        final methodExpenses = entry.value;
        final totalAmount = methodExpenses.fold<double>(0, (sum, e) => sum + e.amountPaid);
        final count = methodExpenses.length;

        return {
          'payment_method': entry.key,
          'count': count,
          'total_amount': totalAmount,
        };
      }).toList();

      // Trier par montant décroissant
      stats.sort((a, b) => (b['total_amount'] as double).compareTo(a['total_amount'] as double));

      return stats;
    } catch (e) {
      throw Exception('Impossible de charger la répartition par méthode de paiement : $e');
    }
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  String _dateOnly(DateTime date) {
    final normalized = DateTime.utc(date.year, date.month, date.day);
    return normalized.toIso8601String().substring(0, 10);
  }
}
