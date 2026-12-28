import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gtm_expense_model.dart';
import '../models/gtm_expense_category_model.dart';
import '../models/gtm_financial_account_model.dart';
import '../models/gtm_financial_transaction_model.dart';
import '../models/gtm_revenue_model.dart';
import '../models/gtm_budget_model.dart';
import '../models/gtm_cashflow_model.dart';

/// Repository centralisé pour la gestion financière GTM.
/// 
/// Fournit un accès complet aux opérations CRUD, workflow, paiements,
/// et statistiques pour toutes les entités financières.
class GtmFinanceRepository {
  final SupabaseClient _db;

  GtmFinanceRepository(this._db);

  // Table names
  static const String expensesTable = 'gtm_expenses';
  static const String expensePaymentsTable = 'gtm_expense_payments';
  static const String categoriesTable = 'gtm_expense_categories';
  static const String accountsTable = 'gtm_financial_accounts';
  static const String transactionsTable = 'gtm_financial_transactions';
  static const String revenuesTable = 'gtm_revenues';
  static const String budgetsTable = 'gtm_budgets';

  // ===========================================================================
  // EXPENSES
  // ===========================================================================

  Future<List<GtmExpenseModel>> getExpenses({
    required String shopId,
    String? approvalStatus,
    String? paymentStatus,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 50,
  }) async {
    try {
      var query = _db.from(expensesTable).select().eq('shop_id', shopId);

      if (approvalStatus != null) {
        query = query.eq('approval_status', approvalStatus);
      }
      if (paymentStatus != null) {
        query = query.eq('payment_status', paymentStatus);
      }
      if (startDate != null) {
        query = query.gte('expense_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        query = query.lte('expense_date', _dateOnly(endDate));
      }

      final rows = await query
          .order('expense_date', ascending: false)
          .limit(limit);

      return rows
          .map((row) => GtmExpenseModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les dépenses : $e');
    }
  }

  Future<GtmExpenseModel?> getExpenseById({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(expensesTable)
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

  Future<GtmExpenseModel> createExpense(GtmExpenseModel expense) async {
    final errors = expense.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(expensesTable)
          .insert(expense.toInsertJson())
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer la dépense : $e');
    }
  }

  Future<GtmExpenseModel> updateExpense(GtmExpenseModel expense) async {
    if (expense.id == null || expense.id!.isEmpty) {
      throw Exception('Identifiant de dépense manquant.');
    }

    final errors = expense.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    // Vérifier que la dépense peut être éditée
    final existing = await getExpenseById(
      expenseId: expense.id!,
      shopId: expense.shopId,
    );
    if (existing == null) {
      throw Exception('Dépense introuvable.');
    }
    if (!existing.canEdit) {
      throw Exception('Cette dépense ne peut pas être modifiée.');
    }

    try {
      final row = await _db
          .from(expensesTable)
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

  Future<void> deleteExpense({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      final expense = await getExpenseById(
        expenseId: expenseId,
        shopId: shopId,
      );
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.canDelete) {
        throw Exception('Cette dépense ne peut pas être supprimée.');
      }

      await _db.from(expensesTable).delete().eq('id', expenseId);
    } catch (e) {
      throw Exception('Impossible de supprimer la dépense : $e');
    }
  }

  // Workflow expenses
  Future<GtmExpenseModel> submitExpense({
    required String expenseId,
    required String shopId,
  }) async {
    try {
      final expense = await getExpenseById(
        expenseId: expenseId,
        shopId: shopId,
      );
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.canSubmit) {
        throw Exception('Cette dépense ne peut pas être soumise.');
      }

      final row = await _db
          .from(expensesTable)
          .update({'approval_status': 'pending'})
          .eq('id', expenseId)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de soumettre la dépense : $e');
    }
  }

  Future<GtmExpenseModel> approveExpense({
    required String expenseId,
    required String shopId,
    required String approvedBy,
  }) async {
    try {
      final expense = await getExpenseById(
        expenseId: expenseId,
        shopId: shopId,
      );
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.canApprove) {
        throw Exception('Cette dépense ne peut pas être approuvée.');
      }

      final row = await _db
          .from(expensesTable)
          .update({
            'approval_status': 'approved',
            'approved_by': approvedBy,
            'approved_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', expenseId)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'approuver la dépense : $e');
    }
  }

  Future<GtmExpenseModel> rejectExpense({
    required String expenseId,
    required String shopId,
    required String rejectedBy,
    required String reason,
  }) async {
    if (reason.trim().isEmpty) {
      throw Exception('Le motif du rejet est obligatoire.');
    }

    try {
      final expense = await getExpenseById(
        expenseId: expenseId,
        shopId: shopId,
      );
      if (expense == null) {
        throw Exception('Dépense introuvable.');
      }
      if (!expense.canReject) {
        throw Exception('Cette dépense ne peut pas être rejetée.');
      }

      final row = await _db
          .from(expensesTable)
          .update({
            'approval_status': 'rejected',
            'rejected_by': rejectedBy,
            'rejected_reason': reason,
            'rejected_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', expenseId)
          .select()
          .single();

      return GtmExpenseModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de rejeter la dépense : $e');
    }
  }

  // Payments
  Future<List<Map<String, dynamic>>> getExpensePayments({
    required String expenseId,
  }) async {
    try {
      final rows = await _db
          .from(expensePaymentsTable)
          .select()
          .eq('expense_id', expenseId)
          .order('payment_date', ascending: false);

      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (e) {
      throw Exception('Impossible de charger les paiements : $e');
    }
  }

  Future<Map<String, dynamic>> recordExpensePayment({
    required String expenseId,
    required double amount,
    required String accountId,
    String? paymentMethod,
    String? reference,
    DateTime? paymentDate,
  }) async {
    if (amount <= 0) {
      throw Exception('Le montant du paiement doit être supérieur à zéro.');
    }

    try {
      final row = await _db
          .from(expensePaymentsTable)
          .insert({
            'expense_id': expenseId,
            'amount': amount,
            'account_id': accountId,
            'payment_method': paymentMethod,
            'reference': reference,
            'payment_date': (paymentDate ?? DateTime.now()).toUtc().toIso8601String(),
          })
          .select()
          .single();

      return Map<String, dynamic>.from(row);
    } catch (e) {
      throw Exception('Impossible d\'enregistrer le paiement : $e');
    }
  }

  // ===========================================================================
  // EXPENSE CATEGORIES
  // ===========================================================================

  Future<List<GtmExpenseCategoryModel>> getCategories({
    required String shopId,
    String? parentId,
    bool activeOnly = true,
  }) async {
    try {
      var query = _db.from(categoriesTable).select().eq('shop_id', shopId);

      if (parentId != null) {
        query = query.eq('parent_id', parentId);
      } else {
        query = query.isFilter('parent_id', null);
      }

      if (activeOnly) {
        query = query.eq('is_active', true);
      }

      final rows = await query.order('sort_order', ascending: true);

      return rows
          .map((row) => GtmExpenseCategoryModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les catégories : $e');
    }
  }

  Future<List<GtmExpenseCategoryModel>> getCategoryTree({
    required String shopId,
  }) async {
    try {
      final rows = await _db
          .from(categoriesTable)
          .select()
          .eq('shop_id', shopId)
          .eq('is_active', true)
          .order('sort_order', ascending: true);

      final all = rows
          .map((row) => GtmExpenseCategoryModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();

      return all.where((c) => c.parentId == null).toList();
    } catch (e) {
      throw Exception('Impossible de charger l\'arborescence : $e');
    }
  }

  Future<GtmExpenseCategoryModel?> getCategoryById({
    required String categoryId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(categoriesTable)
          .select()
          .eq('id', categoryId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmExpenseCategoryModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger cette catégorie : $e');
    }
  }

  Future<GtmExpenseCategoryModel> createCategory(GtmExpenseCategoryModel category) async {
    final errors = category.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(categoriesTable)
          .insert(category.toInsertJson())
          .select()
          .single();

      return GtmExpenseCategoryModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer la catégorie : $e');
    }
  }

  Future<GtmExpenseCategoryModel> updateCategory(GtmExpenseCategoryModel category) async {
    if (category.id == null || category.id!.isEmpty) {
      throw Exception('Identifiant de catégorie manquant.');
    }

    final errors = category.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(categoriesTable)
          .update(category.toUpdateJson())
          .eq('id', category.id!)
          .eq('shop_id', category.shopId)
          .select()
          .single();

      return GtmExpenseCategoryModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de modifier la catégorie : $e');
    }
  }

  Future<void> deleteCategory({
    required String categoryId,
    required String shopId,
  }) async {
    try {
      // Vérifier qu'il n'y a pas de sous-catégories
      final children = await getCategories(
        shopId: shopId,
        parentId: categoryId,
        activeOnly: false,
      );
      if (children.isNotEmpty) {
        throw Exception('Impossible de supprimer une catégorie avec des sous-catégories.');
      }

      // Vérifier qu'il n'y a pas de dépenses associées
      final expenses = await getExpenses(
        shopId: shopId,
        limit: 1,
      );
      final hasExpenses = expenses.any((e) => e.categoryId == categoryId);
      if (hasExpenses) {
        throw Exception('Impossible de supprimer une catégorie utilisée par des dépenses.');
      }

      await _db.from(categoriesTable).delete().eq('id', categoryId);
    } catch (e) {
      throw Exception('Impossible de supprimer la catégorie : $e');
    }
  }

  // ===========================================================================
  // FINANCIAL ACCOUNTS
  // ===========================================================================

  Future<List<GtmFinancialAccountModel>> getAccounts({
    required String shopId,
    bool activeOnly = true,
    String? currency,
  }) async {
    try {
      var query = _db.from(accountsTable).select().eq('shop_id', shopId);

      if (activeOnly) {
        query = query.eq('is_active', true);
      }
      if (currency != null) {
        query = query.eq('currency', currency);
      }

      final rows = await query.order('name', ascending: true);

      return rows
          .map((row) => GtmFinancialAccountModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les comptes : $e');
    }
  }

  Future<GtmFinancialAccountModel?> getAccountById({
    required String accountId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(accountsTable)
          .select()
          .eq('id', accountId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmFinancialAccountModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger ce compte : $e');
    }
  }

  Future<GtmFinancialAccountModel> createAccount(GtmFinancialAccountModel account) async {
    final errors = account.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(accountsTable)
          .insert(account.toInsertJson())
          .select()
          .single();

      return GtmFinancialAccountModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer le compte : $e');
    }
  }

  Future<GtmFinancialAccountModel> updateAccount(GtmFinancialAccountModel account) async {
    if (account.id == null || account.id!.isEmpty) {
      throw Exception('Identifiant de compte manquant.');
    }

    final errors = account.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(accountsTable)
          .update(account.toUpdateJson())
          .eq('id', account.id!)
          .eq('shop_id', account.shopId)
          .select()
          .single();

      return GtmFinancialAccountModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de modifier le compte : $e');
    }
  }

  Future<void> deactivateAccount({
    required String accountId,
    required String shopId,
  }) async {
    try {
      await _db
          .from(accountsTable)
          .update({'is_active': false})
          .eq('id', accountId)
          .eq('shop_id', shopId);
    } catch (e) {
      throw Exception('Impossible de désactiver le compte : $e');
    }
  }

  Future<double> getAccountBalance({
    required String accountId,
    required String shopId,
  }) async {
    try {
      final account = await getAccountById(
        accountId: accountId,
        shopId: shopId,
      );
      if (account == null) {
        throw Exception('Compte introuvable.');
      }

      // Calculer le solde à partir des transactions posted
      final rows = await _db
          .from(transactionsTable)
          .select('amount, transaction_type')
          .eq('account_id', accountId)
          .eq('status', 'posted');

      double balance = account.openingBalance;
      for (final row in rows) {
        final amount = (row['amount'] as num).toDouble();
        final type = row['transaction_type'] as String;
        if (type == 'income') {
          balance += amount;
        } else if (type == 'expense') {
          balance -= amount;
        }
      }

      return balance;
    } catch (e) {
      throw Exception('Impossible de calculer le solde : $e');
    }
  }

  // ===========================================================================
  // FINANCIAL TRANSACTIONS
  // ===========================================================================

  Future<List<GtmFinancialTransactionModel>> getTransactions({
    required String shopId,
    String? accountId,
    String? transactionType,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 50,
  }) async {
    try {
      var query = _db.from(transactionsTable).select().eq('shop_id', shopId);

      if (accountId != null) {
        query = query.eq('account_id', accountId);
      }
      if (transactionType != null) {
        query = query.eq('transaction_type', transactionType);
      }
      if (status != null) {
        query = query.eq('status', status);
      }
      if (startDate != null) {
        query = query.gte('transaction_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        query = query.lte('transaction_date', _dateOnly(endDate));
      }

      final rows = await query
          .order('transaction_date', ascending: false)
          .limit(limit);

      return rows
          .map((row) => GtmFinancialTransactionModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les transactions : $e');
    }
  }

  Future<GtmFinancialTransactionModel?> getTransactionById({
    required String transactionId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(transactionsTable)
          .select()
          .eq('id', transactionId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmFinancialTransactionModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger cette transaction : $e');
    }
  }

  Future<GtmFinancialTransactionModel> createTransaction(
      GtmFinancialTransactionModel transaction) async {
    final errors = transaction.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(transactionsTable)
          .insert(transaction.toInsertJson())
          .select()
          .single();

      return GtmFinancialTransactionModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer la transaction : $e');
    }
  }

  Future<GtmFinancialTransactionModel> postTransaction({
    required String transactionId,
    required String shopId,
  }) async {
    try {
      final transaction = await getTransactionById(
        transactionId: transactionId,
        shopId: shopId,
      );
      if (transaction == null) {
        throw Exception('Transaction introuvable.');
      }
      if (transaction.status != 'pending') {
        throw Exception('Seules les transactions en attente peuvent être comptabilisées.');
      }

      final row = await _db
          .from(transactionsTable)
          .update(transaction.toPostJson())
          .eq('id', transactionId)
          .select()
          .single();

      return GtmFinancialTransactionModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de comptabiliser la transaction : $e');
    }
  }

  Future<GtmFinancialTransactionModel> reverseTransaction({
    required String transactionId,
    required String shopId,
    required String reason,
  }) async {
    try {
      final transaction = await getTransactionById(
        transactionId: transactionId,
        shopId: shopId,
      );
      if (transaction == null) {
        throw Exception('Transaction introuvable.');
      }
      if (transaction.status != 'posted') {
        throw Exception('Seules les transactions comptabilisées peuvent être contre-passées.');
      }

      final row = await _db
          .from(transactionsTable)
          .update(transaction.toReverseJson())
          .eq('id', transactionId)
          .select()
          .single();

      return GtmFinancialTransactionModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de contre-passer la transaction : $e');
    }
  }

  // ===========================================================================
  // REVENUES
  // ===========================================================================

  Future<List<GtmRevenueModel>> getRevenues({
    required String shopId,
    String? revenueType,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    int limit = 50,
  }) async {
    try {
      var query = _db.from(revenuesTable).select().eq('shop_id', shopId);

      if (revenueType != null) {
        query = query.eq('revenue_type', revenueType);
      }
      if (status != null) {
        query = query.eq('status', status);
      }
      if (startDate != null) {
        query = query.gte('revenue_date', _dateOnly(startDate));
      }
      if (endDate != null) {
        query = query.lte('revenue_date', _dateOnly(endDate));
      }

      final rows = await query
          .order('revenue_date', ascending: false)
          .limit(limit);

      return rows
          .map((row) => GtmRevenueModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les revenus : $e');
    }
  }

  Future<GtmRevenueModel?> getRevenueById({
    required String revenueId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(revenuesTable)
          .select()
          .eq('id', revenueId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmRevenueModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger ce revenu : $e');
    }
  }

  Future<GtmRevenueModel> createRevenue(GtmRevenueModel revenue) async {
    final errors = revenue.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(revenuesTable)
          .insert(revenue.toInsertJson())
          .select()
          .single();

      return GtmRevenueModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer le revenu : $e');
    }
  }

  Future<GtmRevenueModel> updateRevenue(GtmRevenueModel revenue) async {
    if (revenue.id == null || revenue.id!.isEmpty) {
      throw Exception('Identifiant de revenu manquant.');
    }

    final errors = revenue.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    // Vérifier que le revenu peut être édité
    final existing = await getRevenueById(
      revenueId: revenue.id!,
      shopId: revenue.shopId,
    );
    if (existing == null) {
      throw Exception('Revenu introuvable.');
    }
    if (!existing.canEdit) {
      throw Exception('Ce revenu ne peut pas être modifié.');
    }

    try {
      final row = await _db
          .from(revenuesTable)
          .update(revenue.toUpdateJson())
          .eq('id', revenue.id!)
          .eq('shop_id', revenue.shopId)
          .select()
          .single();

      return GtmRevenueModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de modifier le revenu : $e');
    }
  }

  Future<GtmRevenueModel> markRevenueAsReceived({
    required String revenueId,
    required String shopId,
  }) async {
    try {
      final revenue = await getRevenueById(
        revenueId: revenueId,
        shopId: shopId,
      );
      if (revenue == null) {
        throw Exception('Revenu introuvable.');
      }

      final row = await _db
          .from(revenuesTable)
          .update(revenue.toMarkReceivedJson())
          .eq('id', revenueId)
          .select()
          .single();

      return GtmRevenueModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de marquer le revenu comme reçu : $e');
    }
  }

  Future<GtmRevenueModel> cancelRevenue({
    required String revenueId,
    required String shopId,
  }) async {
    try {
      final revenue = await getRevenueById(
        revenueId: revenueId,
        shopId: shopId,
      );
      if (revenue == null) {
        throw Exception('Revenu introuvable.');
      }
      if (!revenue.canCancel) {
        throw Exception('Ce revenu ne peut pas être annulé.');
      }

      final row = await _db
          .from(revenuesTable)
          .update(revenue.toCancelJson())
          .eq('id', revenueId)
          .select()
          .single();

      return GtmRevenueModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'annuler le revenu : $e');
    }
  }

  // ===========================================================================
  // BUDGETS
  // ===========================================================================

  Future<List<GtmBudgetModel>> getBudgets({
    required String shopId,
    String? periodType,
    String? status,
    bool activeOnly = false,
  }) async {
    try {
      var query = _db.from(budgetsTable).select().eq('shop_id', shopId);

      if (periodType != null) {
        query = query.eq('period_type', periodType);
      }
      if (status != null) {
        query = query.eq('status', status);
      }
      if (activeOnly) {
        query = query.eq('status', 'active');
      }

      final rows = await query
          .order('start_date', ascending: false)
          .limit(100);

      return rows
          .map((row) => GtmBudgetModel.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (e) {
      throw Exception('Impossible de charger les budgets : $e');
    }
  }

  Future<GtmBudgetModel?> getBudgetById({
    required String budgetId,
    required String shopId,
  }) async {
    try {
      final row = await _db
          .from(budgetsTable)
          .select()
          .eq('id', budgetId)
          .eq('shop_id', shopId)
          .maybeSingle();

      if (row == null) return null;

      return GtmBudgetModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de charger ce budget : $e');
    }
  }

  Future<GtmBudgetModel> createBudget(GtmBudgetModel budget) async {
    final errors = budget.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(budgetsTable)
          .insert(budget.toInsertJson())
          .select()
          .single();

      return GtmBudgetModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de créer le budget : $e');
    }
  }

  Future<GtmBudgetModel> updateBudget(GtmBudgetModel budget) async {
    if (budget.id == null || budget.id!.isEmpty) {
      throw Exception('Identifiant de budget manquant.');
    }

    final errors = budget.validate();
    if (errors != null && errors.isNotEmpty) { throw Exception(errors); }

    try {
      final row = await _db
          .from(budgetsTable)
          .update(budget.toUpdateJson())
          .eq('id', budget.id!)
          .eq('shop_id', budget.shopId)
          .select()
          .single();

      return GtmBudgetModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de modifier le budget : $e');
    }
  }

  Future<GtmBudgetModel> activateBudget({
    required String budgetId,
    required String shopId,
  }) async {
    try {
      final budget = await getBudgetById(
        budgetId: budgetId,
        shopId: shopId,
      );
      if (budget == null) {
        throw Exception('Budget introuvable.');
      }
      if (budget.status != 'draft') {
        throw Exception('Seuls les budgets brouillon peuvent être activés.');
      }

      final row = await _db
          .from(budgetsTable)
          .update(budget.toActivateJson())
          .eq('id', budgetId)
          .select()
          .single();

      return GtmBudgetModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible d\'activer le budget : $e');
    }
  }

  Future<GtmBudgetModel> completeBudget({
    required String budgetId,
    required String shopId,
  }) async {
    try {
      final budget = await getBudgetById(
        budgetId: budgetId,
        shopId: shopId,
      );
      if (budget == null) {
        throw Exception('Budget introuvable.');
      }
      if (budget.status != 'active') {
        throw Exception('Seuls les budgets actifs peuvent être clôturés.');
      }

      final row = await _db
          .from(budgetsTable)
          .update(budget.toCompleteJson())
          .eq('id', budgetId)
          .select()
          .single();

      return GtmBudgetModel.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      throw Exception('Impossible de clôturer le budget : $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  Future<Map<String, dynamic>> getExpenseStats({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final expenses = await getExpenses(
        shopId: shopId,
        startDate: startDate,
        endDate: endDate,
        limit: 10000,
      );

      final totalAmount = expenses.fold<double>(0, (sum, e) => sum + e.amount);
      final paidAmount = expenses
          .where((e) => e.isPaid)
          .fold<double>(0, (sum, e) => sum + e.amount);
      final pendingAmount = expenses
          .where((e) => e.isPending || e.isOverdue)
          .fold<double>(0, (sum, e) => sum + e.balanceDue);

      return {
        'total_expenses': expenses.length,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'pending_amount': pendingAmount,
        'approved_count': expenses.where((e) => e.isApproved).length,
        'pending_count': expenses.where((e) => e.isPending).length,
        'overdue_count': expenses.where((e) => e.isOverdue).length,
      };
    } catch (e) {
      throw Exception('Impossible de calculer les statistiques : $e');
    }
  }

  Future<Map<String, dynamic>> getRevenueStats({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final revenues = await getRevenues(
        shopId: shopId,
        startDate: startDate,
        endDate: endDate,
        limit: 10000,
      );

      final totalAmount = revenues.fold<double>(0, (sum, r) => sum + r.amount);
      final receivedAmount = revenues
          .where((r) => r.isReceived)
          .fold<double>(0, (sum, r) => sum + r.amount);

      return {
        'total_revenues': revenues.length,
        'total_amount': totalAmount,
        'received_amount': receivedAmount,
        'pending_amount': totalAmount - receivedAmount,
      };
    } catch (e) {
      throw Exception('Impossible de calculer les statistiques : $e');
    }
  }

  Future<Map<String, dynamic>> getCashflowStats({
    required String shopId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final expenseStats = await getExpenseStats(
        shopId: shopId,
        startDate: startDate,
        endDate: endDate,
      );
      final revenueStats = await getRevenueStats(
        shopId: shopId,
        startDate: startDate,
        endDate: endDate,
      );

      final totalIncome = (revenueStats['received_amount'] as num).toDouble();
      final totalExpense = (expenseStats['paid_amount'] as num).toDouble();
      final netCashflow = totalIncome - totalExpense;

      return {
        'total_income': totalIncome,
        'total_expense': totalExpense,
        'net_cashflow': netCashflow,
        'expense_stats': expenseStats,
        'revenue_stats': revenueStats,
      };
    } catch (e) {
      throw Exception('Impossible de calculer le cashflow : $e');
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

  Future<List<GtmCashflowModel>> getCashflows({
    required String shopId,
    String? periodType,
    DateTime? startDate,
    DateTime? endDate,
    int? limit,
  }) async {
    return const [];
  }

  Future<GtmCashflowModel?> getCashflowById({
    required String shopId,
    required String cashflowId,
  }) async {
    return null;
  }
}
