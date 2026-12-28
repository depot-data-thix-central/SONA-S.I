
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

  final String? categoryId;
  final String? accountId;
  final String? departmentId;

  final bool includePending;
  final bool includeCancelled;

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
    this.description,
    this.createdBy,
    this.categoryIds = const [],
    this.accountIds = const [],
    this.departmentIds = const [],
    this.fileSize,
  });

  static const List<String> reportTypes = [
    'summary',
    'financial_summary',
    'income_statement',
    'cashflow',
    'expense_summary',
    'revenue_summary',
    'budget_vs_actual',
    'custom',
  ];

  static const List<String> periodTypes = [
    'daily',
    'weekly',
    'monthly',
    'quarterly',
    'yearly',
    'custom',
  ];

  static const List<String> exportFormats = [
    'pdf',
    'xlsx',
    'csv',
    'json',
  ];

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
    return receivedRevenue / totalRevenue * 100;
  }

  double get expensePaymentRate {
    if (totalExpenses <= 0) return 0;
    return paidExpenses / totalExpenses * 100;
  }

  double get calculatedProfitMargin {
    if (totalRevenue <= 0) return 0;
    return netProfit / totalRevenue * 100;
  }

  double get budgetUsagePercentage {
    if (budgetAmount <= 0) return 0;
    return budgetSpent / budgetAmount * 100;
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
  // JSON HELPERS
  // ---------------------------------------------------------------------------

  static double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static String? _nullableString(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  static List<String> _toStringList(dynamic value) {
    if (value is! List) return const [];

    return value
        .where((item) => item != null)
        .map((item) => item.toString())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  static Map<String, dynamic> _toMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  static String _dateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  // ---------------------------------------------------------------------------
  // JSON PARSING
  // ---------------------------------------------------------------------------

  factory GtmFinancialReportModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final data = _toMap(json['report_data']);

    dynamic value(String key) =>
        data.containsKey(key) ? data[key] : json[key];

    final startDate = _parseDate(json['start_date']) ??
        _parseDate(json['created_at']) ??
        DateTime(2000, 1, 1);

    final endDate = _parseDate(json['end_date']) ?? startDate;

    return GtmFinancialReportModel(
      id: _nullableString(json['id']),
      shopId: json['shop_id']?.toString() ?? '',
      ownerId: json['owner_id']?.toString() ?? '',
      title: json['name']?.toString() ??
          json['title']?.toString() ??
          '',
      reportType: json['report_type']?.toString() ?? 'summary',
      periodType: value('period_type')?.toString() ?? 'monthly',
      periodStart: startDate,
      periodEnd: endDate,
      currency: json['currency']?.toString() ?? 'USD',
      status: json['status']?.toString() ?? 'draft',
      exportFormat: json['file_format']?.toString() ??
          value('export_format')?.toString() ??
          'pdf',
      categoryId: _nullableString(value('category_id')),
      accountId: _nullableString(json['account_id']),
      departmentId: _nullableString(value('department_id')),
      includePending: value('include_pending') == true,
      includeCancelled: value('include_cancelled') == true,
      totalRevenue: _toDouble(value('total_revenue')),
      receivedRevenue: _toDouble(value('received_revenue')),
      outstandingRevenue: _toDouble(value('outstanding_revenue')),
      totalExpenses: _toDouble(value('total_expenses')),
      paidExpenses: _toDouble(value('paid_expenses')),
      unpaidExpenses: _toDouble(value('unpaid_expenses')),
      costOfGoodsSold: _toDouble(value('cost_of_goods_sold')),
      grossProfit: _toDouble(value('gross_profit')),
      operatingProfit: _toDouble(value('operating_profit')),
      netProfit: _toDouble(value('net_profit')),
      profitMargin: _toDouble(value('profit_margin')),
      openingBalance: _toDouble(value('opening_balance')),
      closingBalance: _toDouble(value('closing_balance')),
      totalInflows: _toDouble(value('total_inflows')),
      totalOutflows: _toDouble(value('total_outflows')),
      netCashflow: _toDouble(value('net_cashflow')),
      budgetAmount: _toDouble(value('budget_amount')),
      budgetSpent: _toDouble(value('budget_spent')),
      budgetVariance: _toDouble(value('budget_variance')),
      transactionCount: _toInt(value('transaction_count')),
      fileUrl: _nullableString(json['file_url']),
      storagePath: _nullableString(value('storage_path')),
      notes: _nullableString(value('notes')),
      generatedBy: _nullableString(value('generated_by')),
      generatedAt: _parseDate(json['generated_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      description: _nullableString(json['description']),
      createdBy: _nullableString(json['created_by']),
      categoryIds: _toStringList(value('category_ids')),
      accountIds: _toStringList(value('account_ids')),
      departmentIds: _toStringList(value('department_ids')),
      fileSize: value('file_size') == null
          ? null
          : _toInt(value('file_size')),
    );
  }

  // ---------------------------------------------------------------------------
  // REPORT DATA
  // Les champs non normalisés sont stockés dans report_data (JSONB).
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _reportDataJson() {
    return {
      'period_type': periodType,
      'category_id': categoryId,
      'department_id': departmentId,
      'include_pending': includePending,
      'include_cancelled': includeCancelled,
      'total_revenue': totalRevenue,
      'received_revenue': receivedRevenue,
      'outstanding_revenue': outstandingRevenue,
      'total_expenses': totalExpenses,
      'paid_expenses': paidExpenses,
      'unpaid_expenses': unpaidExpenses,
      'cost_of_goods_sold': costOfGoodsSold,
      'gross_profit': grossProfit,
      'operating_profit': operatingProfit,
      'net_profit': netProfit,
      'profit_margin': profitMargin,
      'opening_balance': openingBalance,
      'closing_balance': closingBalance,
      'total_inflows': totalInflows,
      'total_outflows': totalOutflows,
      'net_cashflow': netCashflow,
      'budget_amount': budgetAmount,
      'budget_spent': budgetSpent,
      'budget_variance': budgetVariance,
      'transaction_count': transactionCount,
      'storage_path': storagePath,
      'notes': notes,
      'generated_by': generatedBy,
      'file_size': fileSize,
      'category_ids': categoryIds,
      'account_ids': accountIds,
      'department_ids': departmentIds,
    };
  }

  // ---------------------------------------------------------------------------
  // INSERT
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toInsertJson() {
    return {
      'shop_id': shopId,
      'owner_id': ownerId,
      'name': title.trim(),
      'description': description,
      'report_type': reportType,
      'status': 'draft',
      'start_date': _dateOnly(periodStart),
      'end_date': _dateOnly(periodEnd),
      'currency': currency.toUpperCase(),
      'file_format': exportFormat,
      'report_data': _reportDataJson(),
      'account_id': accountId,
      if (createdBy != null) 'created_by': createdBy,
    };
  }

  // ---------------------------------------------------------------------------
  // UPDATE
  // ---------------------------------------------------------------------------

  Map<String, dynamic> toUpdateJson() {
    return {
      'name': title.trim(),
      'description': description,
      'report_type': reportType,
      'start_date': _dateOnly(periodStart),
      'end_date': _dateOnly(periodEnd),
      'currency': currency.toUpperCase(),
      'file_format': exportFormat,
      'report_data': _reportDataJson(),
      'account_id': accountId,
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
    int? fileSize,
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
    String? description,
    String? createdBy,
    List<String>? categoryIds,
    List<String>? accountIds,
    List<String>? departmentIds,
  }) {
    return GtmFinancialReportModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      fileSize: fileSize ?? this.fileSize,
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
      description: description ?? this.description,
      createdBy: createdBy ?? this.createdBy,
      categoryIds: categoryIds ?? this.categoryIds,
      accountIds: accountIds ?? this.accountIds,
      departmentIds: departmentIds ?? this.departmentIds,
    );
  }

  // ---------------------------------------------------------------------------
  // UI HELPERS
  // ---------------------------------------------------------------------------

  bool get canGenerate => isDraft;
  bool get canArchive => isGenerated;
  bool get canRestore => isArchived;
  bool get canDelete => isDraft;
  bool get canDownload => hasFile;
  bool get canDuplicate => true;
  bool get isOverdue => false;

  String get periodLabel => periodType;

  String typeLabel(dynamic context) => reportType;

  dynamic get typeColor => null;
  dynamic get statusColor => null;
  dynamic get typeIcon => null;
}
