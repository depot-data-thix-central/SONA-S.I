

// lib/presentation/thix_ia/go_to_market/finance/models/gtm_financial_report_model.dart

class GtmFinancialReportModel {
  final String? id;
  final String shopId;
  final String ownerId;
  final int? fileSize;

  final String title;
  final String reportType;
  final String periodType;

  final DateTime periodStart;
  final DateTime periodEnd;

  final String currency;
  final String status;
  final String exportFormat;

  // Filtres du rapport
  final String? categoryId;
  final String? accountId;
  final String? departmentId;

  final bool includePending;
  final bool includeCancelled;

  // Résultats consolidés : valeurs calculées côté serveur
  final double totalRevenue;
  final double receivedRevenue;
  final double outstandingRevenue;

  final double totalExpenses;
  final double paidExpenses;
  final double unpaidExpenses;

  final double costOfGoodsSold;
  final double grossProfit;
  final double operatingProfit;
  final double netProfit;
  final double profitMargin;

  final double openingBalance;
  final double closingBalance;

  final double totalInflows;
  final double totalOutflows;
  final double netCashflow;

  final double budgetAmount;
  final double budgetSpent;
  final double budgetVariance;

  final int transactionCount;

  // Métadonnées de génération
  final String? fileUrl;
  final String? storagePath;
  final String? notes;
  final String? generatedBy;

  final DateTime? generatedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  final String? description;
  final String? createdBy;
  final List<String> categoryIds;
  final List<String> accountIds;
  final List<String> departmentIds;

  const GtmFinancialReportModel({
    this.fileSize,
    this.description,
    this.createdBy,
    this.categoryIds = const [],
    this.accountIds = const [],
    this.departmentIds = const [],
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.title,
    required this.reportType,
    required this.periodType,
    required this.periodStart,
    required this.periodEnd,
    required this.currency,
    this.status = 'draft',
    this.exportFormat = 'pdf',
    this.categoryId,
    this.accountId,
    this.departmentId,
    this.includePending = false,
    this.includeCancelled = false,
    this.totalRevenue = 0,
    this.receivedRevenue = 0,
    this.outstandingRevenue = 0,
    this.totalExpenses = 0,
    this.paidExpenses = 0,
    this.unpaidExpenses = 0,
    this.costOfGoodsSold = 0,
    this.grossProfit = 0,
    this.operatingProfit = 0,
    this.netProfit = 0,
    this.profitMargin = 0,
    this.openingBalance = 0,
    this.closingBalance = 0,
    this.totalInflows = 0,
    this.totalOutflows = 0,
    this.netCashflow = 0,
    this.budgetAmount = 0,
    this.budgetSpent = 0,
    this.budgetVariance = 0,
    this.transactionCount = 0,
    this.fileUrl,
    this.storagePath,
    this.notes,
    this.generatedBy,
    this.generatedAt,
    this.createdAt,
    this.updatedAt,
  });

  // Types de rapports
  static const List<String> reportTypes = [
    'financial_summary',
    'income_statement',
    'cashflow',
    'expense_summary',
    'revenue_summary',
    'budget_vs_actual',
    'custom',
  ];

  // Périodes
  static const List<String> periodTypes = [
    'daily',
    'weekly',
    'monthly',
    'quarterly',
    'yearly',
    'custom',
  ];

  // Formats d'export
  static const List<String> exportFormats = [
    'pdf',
    'xlsx',
    'csv',
    'json',
  ];

  // Statuts
  static const List<String> statuses = [
    'draft',
    'generated',
    'archived',
  ];

  // ---------------------------------------------------------------------------
  // COMPUTED VALUES
  // ---------------------------------------------------------------------------

  double get calculatedGrossProfit =>
      totalRevenue - costOfGoodsSold;

  double get calculatedOperatingProfit =>
      calculatedGrossProfit - totalExpenses;

  double get calculatedNetCashflow =>
      totalInflows - totalOutflows;

  double get calculatedBudgetVariance =>
      budgetAmount - budgetSpent;

  double get revenueCollectionRate {
    if (totalRevenue <= 0) return 0;
    return (receivedRevenue / totalRevenue) * 100;
  }

  double get expensePaymentRate {
    if (totalExpenses <= 0) return 0;
    return (paidExpenses / totalExpenses) * 100;
  }

  double get calculatedProfitMargin {
    if (totalRevenue <= 0) return 0;
    return (netProfit / totalRevenue) * 100;
  }

  double get budgetUsagePercentage {
    if (budgetAmount <= 0) return 0;
    return (budgetSpent / budgetAmount) * 100;
  }

  bool get isDraft => status == 'draft';
  bool get isGenerated => status == 'generated';
  bool get isArchived => status == 'archived';

  bool get hasFile =>
      (fileUrl != null && fileUrl!.isNotEmpty) ||
      (storagePath != null && storagePath!.isNotEmpty);

  bool get isOverBudget => budgetSpent > budgetAmount;

  bool get isProfitable => netProfit > 0;

  bool get hasLoss => netProfit < 0;

  bool get hasOutstandingRevenue => outstandingRevenue > 0;

  Duration get periodDuration =>
      periodEnd.difference(periodStart);

  // ---------------------------------------------------------------------------
  // JSON PARSING
  // ---------------------------------------------------------------------------

  factory GtmFinancialReportModel.fromJson(
    Map<String, dynamic> json,
  ) {
    double toDouble(dynamic value) {
      if (value == null) return 0;
      if (value is num) return value.toDouble();
      return double.tryParse(value.toString()) ?? 0;
    }

    int toInt(dynamic value) {
      if (value == null) return 0;
      if (value is num) return value.toInt();
      return int.tryParse(value.toString()) ?? 0;
    }

    DateTime parseDate(dynamic value) {
      if (value == null) {
        throw const FormatException(
          'Date obligatoire absente du rapport.',
        );
      }

      return DateTime.parse(value.toString());
    }

    DateTime? parseNullableDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    String? nullableString(dynamic value) {
      if (value == null) return null;
      final result = value.toString().trim();
      return result.isEmpty ? null : result;
    }

    return GtmFinancialReportModel(
      id: nullableString(json['id']),
      shopId: json['shop_id']?.toString() ?? '',
      ownerId: json['owner_id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      reportType: json['report_type']?.toString() ??
          'financial_summary',
      periodType: json['period_type']?.toString() ?? 'monthly',
      periodStart: parseDate(json['period_start']),
      periodEnd: parseDate(json['period_end']),
      currency: json['currency']?.toString() ?? 'USD',
      status: json['status']?.toString() ?? 'draft',
      exportFormat: json['export_format']?.toString() ?? 'pdf',
      categoryId: nullableString(json['category_id']),
      accountId: nullableString(json['account_id']),
      departmentId: nullableString(json['department_id']),
      includePending: json['include_pending'] == true,
      includeCancelled: json['include_cancelled'] == true,
      totalRevenue: toDouble(json['total_revenue']),
      receivedRevenue: toDouble(json['received_revenue']),
      outstandingRevenue: toDouble(json['outstanding_revenue']),
      totalExpenses: toDouble(json['total_expenses']),
      paidExpenses: toDouble(json['paid_expenses']),
      unpaidExpenses: toDouble(json['unpaid_expenses']),
      costOfGoodsSold: toDouble(json['cost_of_goods_sold']),
      grossProfit: toDouble(json['gross_profit']),
      operatingProfit: toDouble(json['operating_profit']),
      netProfit: toDouble(json['net_profit']),
      profitMargin: toDouble(json['profit_margin']),
      openingBalance: toDouble(json['opening_balance']),
      closingBalance: toDouble(json['closing_balance']),
      totalInflows: toDouble(json['total_inflows']),
      totalOutflows: toDouble(json['total_outflows']),
      netCashflow: toDouble(json['net_cashflow']),
      budgetAmount: toDouble(json['budget_amount']),
      budgetSpent: toDouble(json['budget_spent']),
      budgetVariance: toDouble(json['budget_variance']),
      transactionCount: toInt(json['transaction_count']),
      fileUrl: nullableString(json['file_url']),
      storagePath: nullableString(json['storage_path']),
      notes: nullableString(json['notes']),
      generatedBy: nullableString(json['generated_by']),
      generatedAt: parseNullableDate(json['generated_at']),
      createdAt: parseNullableDate(json['created_at']),
      updatedAt: parseNullableDate(json['updated_at']),
    );
  }

  // ---------------------------------------------------------------------------
  // INSERT
  // Seules les métadonnées de génération sont envoyées.
  // Les indicateurs financiers sont calculés côté serveur.
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toInsertJson() {
    return {
      'shop_id': shopId,
      'owner_id': ownerId,
      'title': title.trim(),
      'report_type': reportType,
      'period_type': periodType,
      'period_start': periodStart.toIso8601String(),
      'period_end': periodEnd.toIso8601String(),
      'currency': currency.toUpperCase(),
      'status': 'draft',
      'export_format': exportFormat,
      'category_id': categoryId,
      'account_id': accountId,
      'department_id': departmentId,
      'include_pending': includePending,
      'include_cancelled': includeCancelled,
      'notes': notes,
    };
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // Les résultats financiers et les fichiers générés
  // ne sont pas modifiables directement depuis Flutter.
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toUpdateJson() {
    return {
      'title': title.trim(),
      'report_type': reportType,
      'period_type': periodType,
      'period_start': periodStart.toIso8601String(),
      'period_end': periodEnd.toIso8601String(),
      'currency': currency.toUpperCase(),
      'export_format': exportFormat,
      'category_id': categoryId,
      'account_id': accountId,
      'department_id': departmentId,
      'include_pending': includePending,
      'include_cancelled': includeCancelled,
      'notes': notes,
    };
  }

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------

  List<String> validate() {
    final errors = <String>[];

    if (shopId.trim().isEmpty) {
      errors.add('La boutique est obligatoire.');
    }

    if (ownerId.trim().isEmpty) {
      errors.add('Le propriétaire est obligatoire.');
    }

    if (title.trim().isEmpty) {
      errors.add('Le titre du rapport est obligatoire.');
    }

    if (!reportTypes.contains(reportType)) {
      errors.add('Type de rapport invalide.');
    }

    if (!periodTypes.contains(periodType)) {
      errors.add('Période du rapport invalide.');
    }

    if (!exportFormats.contains(exportFormat)) {
      errors.add('Format d’export invalide.');
    }

    if (!statuses.contains(status)) {
      errors.add('Statut du rapport invalide.');
    }

    if (periodEnd.isBefore(periodStart)) {
      errors.add(
        'La date de fin doit être postérieure à la date de début.',
      );
    }

    if (currency.trim().isEmpty) {
      errors.add('La devise est obligatoire.');
    }

    if (transactionCount < 0) {
      errors.add('Le nombre de transactions est invalide.');
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH
  // ---------------------------------------------------------------------------

  GtmFinancialReportModel copyWith({
    String? id,
    String? shopId,
    String? ownerId,
    String? title,
    String? reportType,
    String? periodType,
    DateTime? periodStart,
    DateTime? periodEnd,
    String? currency,
    String? status,
    String? exportFormat,
    String? categoryId,
    String? accountId,
    String? departmentId,
    bool? includePending,
    bool? includeCancelled,
    double? totalRevenue,
    double? receivedRevenue,
    double? outstandingRevenue,
    double? totalExpenses,
    double? paidExpenses,
    double? unpaidExpenses,
    double? costOfGoodsSold,
    double? grossProfit,
    double? operatingProfit,
    double? netProfit,
    double? profitMargin,
    double? openingBalance,
    double? closingBalance,
    double? totalInflows,
    double? totalOutflows,
    double? netCashflow,
    double? budgetAmount,
    double? budgetSpent,
    double? budgetVariance,
    int? transactionCount,
    String? fileUrl,
    String? storagePath,
    String? notes,
    String? generatedBy,
    DateTime? generatedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return GtmFinancialReportModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      title: title ?? this.title,
      reportType: reportType ?? this.reportType,
      periodType: periodType ?? this.periodType,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      currency: currency ?? this.currency,
      status: status ?? this.status,
      exportFormat: exportFormat ?? this.exportFormat,
      categoryId: categoryId ?? this.categoryId,
      accountId: accountId ?? this.accountId,
      departmentId: departmentId ?? this.departmentId,
      includePending: includePending ?? this.includePending,
      includeCancelled: includeCancelled ?? this.includeCancelled,
      totalRevenue: totalRevenue ?? this.totalRevenue,
      receivedRevenue: receivedRevenue ?? this.receivedRevenue,
      outstandingRevenue:
          outstandingRevenue ?? this.outstandingRevenue,
      totalExpenses: totalExpenses ?? this.totalExpenses,
      paidExpenses: paidExpenses ?? this.paidExpenses,
      unpaidExpenses: unpaidExpenses ?? this.unpaidExpenses,
      costOfGoodsSold: costOfGoodsSold ?? this.costOfGoodsSold,
      grossProfit: grossProfit ?? this.grossProfit,
      operatingProfit: operatingProfit ?? this.operatingProfit,
      netProfit: netProfit ?? this.netProfit,
      profitMargin: profitMargin ?? this.profitMargin,
      openingBalance: openingBalance ?? this.openingBalance,
      closingBalance: closingBalance ?? this.closingBalance,
      totalInflows: totalInflows ?? this.totalInflows,
      totalOutflows: totalOutflows ?? this.totalOutflows,
      netCashflow: netCashflow ?? this.netCashflow,
      budgetAmount: budgetAmount ?? this.budgetAmount,
      budgetSpent: budgetSpent ?? this.budgetSpent,
      budgetVariance: budgetVariance ?? this.budgetVariance,
      transactionCount: transactionCount ?? this.transactionCount,
      fileUrl: fileUrl ?? this.fileUrl,
      storagePath: storagePath ?? this.storagePath,
      notes: notes ?? this.notes,
      generatedBy: generatedBy ?? this.generatedBy,
      generatedAt: generatedAt ?? this.generatedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get canGenerate => true;
  bool get canArchive => true;
  bool get canRestore => true;
  bool get canDelete => true;
  bool get canDownload => fileUrl != null && fileUrl!.isNotEmpty;
  bool get canDuplicate => true;
  bool get isOverdue => false;
  String get periodLabel => '';
  String typeLabel(dynamic context) => reportType;
  dynamic get typeColor => null;
  dynamic get statusColor => null;
  dynamic get typeIcon => null;
}
