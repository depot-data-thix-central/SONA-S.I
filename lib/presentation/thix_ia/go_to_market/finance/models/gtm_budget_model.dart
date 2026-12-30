// lib/presentation/thix_ia/go_to_market/finance/models/gtm_budget_model.dart
//
// NYIKA IA — GTM · Finance / Budgets
// Contrôle budgétaire : budgets globaux, par catégorie, par département.
//
// Périodes : monthly | quarterly | yearly | custom
// Statuts : draft | active | completed | archived
//
// Le champ spent_amount est maintenu côté serveur (trigger sur gtm_expenses
// approuvées). Le champ committed_amount est maintenu côté serveur (trigger
// sur gtm_expenses en attente).
//
// Mapping table attendu (migration lot 2) : public.gtm_budgets
//   id uuid pk, shop_id uuid, owner_id uuid,
//   name text, description text, period_type text, status text,
//   start_date timestamptz, end_date timestamptz,
//   budget_amount numeric, currency text,
//   category_id uuid, department_id uuid, department_name text,
//   spent_amount numeric default 0, committed_amount numeric default 0,
//   alert_enabled bool default true, alert_threshold numeric default 80,
//   notes text, created_by uuid,
//   created_at timestamptz, updated_at timestamptz, completed_at timestamptz, archived_at timestamptz.

class GtmBudgetModel {
  final String? id;
  final String shopId;
  final String ownerId;

  final String name;
  final String? description;

  /// monthly | quarterly | yearly | custom
  final String periodType;

  /// draft | active | completed | archived
  final String status;

  final DateTime startDate;
  final DateTime endDate;

  /// Montant total autorisé pour cette période.
  final double budgetAmount;

  /// Devise du budget.
  final String currency;

  /// Budget global ou budget associé à une catégorie.
  final String? categoryId;

  /// Département ou équipe concernée.
  final String? departmentId;
  final String? departmentName;

  /// Montant dépensé calculé à partir des dépenses validées.
  /// Cette valeur doit être maintenue côté serveur.
  final double spentAmount;

  /// Montant réservé pour les dépenses en attente.
  final double committedAmount;

  final bool alertEnabled;
  final double alertThreshold;

  final String? notes;
  final String? createdBy;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;
  final DateTime? archivedAt;

  const GtmBudgetModel({
    this.id,
    required this.shopId,
    required this.ownerId,
    required this.name,
    this.description,
    this.periodType = monthly,
    this.status = draft,
    required this.startDate,
    required this.endDate,
    required this.budgetAmount,
    this.currency = defaultCurrency,
    this.categoryId,
    this.departmentId,
    this.departmentName,
    this.spentAmount = 0,
    this.committedAmount = 0,
    this.alertEnabled = true,
    this.alertThreshold = 80,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
    this.archivedAt,
  });

  // ---------------------------------------------------------------------------
  // CONSTANTS
  // ---------------------------------------------------------------------------
  static const String monthly = 'monthly';
  static const String quarterly = 'quarterly';
  static const String yearly = 'yearly';
  static const String custom = 'custom';

  static const String draft = 'draft';
  static const String active = 'active';
  static const String completed = 'completed';
  static const String archived = 'archived';

  static const List<String> periodTypes = [
    monthly,
    quarterly,
    yearly,
    custom,
  ];

  static const List<String> statuses = [
    draft,
    active,
    completed,
    archived,
  ];

  static const List<double> alertThresholds = [50, 70, 80, 90, 100];

  static const String defaultCurrency = 'USD';

  // Niveaux d'alerte (pour priorisation UI).
  static const String alertNone = 'none';
  static const String alertInfo = 'info';
  static const String alertWarning = 'warning';
  static const String alertDanger = 'danger';

  // ---------------------------------------------------------------------------
  // PARSING HELPERS
  // ---------------------------------------------------------------------------
  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  static String _string(
    Map<String, dynamic> json,
    String key, {
    String fallback = '',
  }) {
    return json[key]?.toString() ?? fallback;
  }

  static String? _nullableString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;

    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double _double(
    Map<String, dynamic> json,
    String key, {
    double fallback = 0,
  }) {
    final value = json[key];

    if (value is num) return _round2(value.toDouble());

    return _round2(double.tryParse(value?.toString() ?? '') ?? fallback);
  }

  static bool _bool(
    Map<String, dynamic> json,
    String key, {
    bool fallback = false,
  }) {
    final value = json[key];

    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) return value.toLowerCase() == 'true';

    return fallback;
  }

  static DateTime? _date(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static String? _dateToJson(DateTime? value) =>
      value?.toUtc().toIso8601String();

  static String _safeEnum(
    dynamic value,
    List<String> allowed,
    String fallback,
  ) {
    final s = value?.toString() ?? '';
    return allowed.contains(s) ? s : fallback;
  }

  static String _currency(dynamic value) {
    final s = value?.toString().trim().toUpperCase() ?? '';
    return RegExp(r'^[A-Z]{3}$').hasMatch(s) ? s : defaultCurrency;
  }

  // ---------------------------------------------------------------------------
  // FACTORY
  // ---------------------------------------------------------------------------
  factory GtmBudgetModel.fromJson(Map<String, dynamic> json) {
    return GtmBudgetModel(
      id: _nullableString(json, 'id'),
      shopId: _string(json, 'shop_id'),
      ownerId: _string(json, 'owner_id'),
      name: _string(json, 'name'),
      description: _nullableString(json, 'description'),
      periodType: _safeEnum(json['period_type'], periodTypes, monthly),
      status: _safeEnum(json['status'], statuses, draft),
      startDate: _date(json, 'start_date') ?? DateTime.now(),
      endDate: _date(json, 'end_date') ?? DateTime.now(),
      budgetAmount: _double(json, 'budget_amount'),
      currency: _currency(json['currency']),
      categoryId: _nullableString(json, 'category_id'),
      departmentId: _nullableString(json, 'department_id'),
      departmentName: _nullableString(json, 'department_name'),
      spentAmount: _double(json, 'spent_amount'),
      committedAmount: _double(json, 'committed_amount'),
      alertEnabled: _bool(json, 'alert_enabled', fallback: true),
      alertThreshold: _double(json, 'alert_threshold', fallback: 80),
      notes: _nullableString(json, 'notes'),
      createdBy: _nullableString(json, 'created_by'),
      createdAt: _date(json, 'created_at'),
      updatedAt: _date(json, 'updated_at'),
      completedAt: _date(json, 'completed_at'),
      archivedAt: _date(json, 'archived_at'),
    );
  }

  /// Factory pratique pour les formulaires de création.
  factory GtmBudgetModel.empty(
    String shopId,
    String ownerId, {
    String currency = defaultCurrency,
    String periodType = monthly,
  }) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);
    return GtmBudgetModel(
      shopId: shopId,
      ownerId: ownerId,
      name: '',
      currency: currency,
      periodType: periodType,
      startDate: start,
      endDate: end,
      budgetAmount: 0,
    );
  }

  /// Factory pour un budget mensuel (mois en cours).
  factory GtmBudgetModel.forMonth(
    String shopId,
    String ownerId, {
    DateTime? month,
    String currency = defaultCurrency,
  }) {
    final m = month ?? DateTime.now();
    final start = DateTime(m.year, m.month, 1);
    final end = DateTime(m.year, m.month + 1, 0, 23, 59, 59);
    return GtmBudgetModel(
      shopId: shopId,
      ownerId: ownerId,
      name: '${_monthName(m.month)} ${m.year}',
      periodType: monthly,
      startDate: start,
      endDate: end,
      budgetAmount: 0,
      currency: currency,
    );
  }

  /// Factory pour un budget trimestriel.
  factory GtmBudgetModel.forQuarter(
    String shopId,
    String ownerId, {
    DateTime? quarterDate,
    String currency = defaultCurrency,
  }) {
    final d = quarterDate ?? DateTime.now();
    final q = ((d.month - 1) ~/ 3) + 1;
    final startMonth = (q - 1) * 3 + 1;
    final start = DateTime(d.year, startMonth, 1);
    final end = DateTime(d.year, startMonth + 3, 0, 23, 59, 59);
    return GtmBudgetModel(
      shopId: shopId,
      ownerId: ownerId,
      name: 'Q$q ${d.year}',
      periodType: quarterly,
      startDate: start,
      endDate: end,
      budgetAmount: 0,
      currency: currency,
    );
  }

  /// Factory pour un budget annuel.
  factory GtmBudgetModel.forYear(
    String shopId,
    String ownerId, {
    int? year,
    String currency = defaultCurrency,
  }) {
    final y = year ?? DateTime.now().year;
    final start = DateTime(y, 1, 1);
    final end = DateTime(y, 12, 31, 23, 59, 59);
    return GtmBudgetModel(
      shopId: shopId,
      ownerId: ownerId,
      name: 'Budget $y',
      periodType: yearly,
      startDate: start,
      endDate: end,
      budgetAmount: 0,
      currency: currency,
    );
  }

  static String _monthName(int month) => const [
        'Janvier',
        'Février',
        'Mars',
        'Avril',
        'Mai',
        'Juin',
        'Juillet',
        'Août',
        'Septembre',
        'Octobre',
        'Novembre',
        'Décembre',
      ][month - 1];

  // ---------------------------------------------------------------------------
  // COMPUTED VALUES
  // ---------------------------------------------------------------------------
  /// Total déjà consommé et engagé.
  double get totalAllocatedUsage => _round2(spentAmount + committedAmount);

  double get remainingAmount => _round2(budgetAmount - spentAmount);

  double get availableAmount => _round2(budgetAmount - totalAllocatedUsage);

  double get spentPercentage {
    if (budgetAmount <= 0) return 0;
    return _round2(
        (spentAmount / budgetAmount * 100).clamp(0, double.infinity));
  }

  double get committedPercentage {
    if (budgetAmount <= 0) return 0;
    return _round2(
        (committedAmount / budgetAmount * 100).clamp(0, double.infinity));
  }

  double get totalUsagePercentage {
    if (budgetAmount <= 0) return 0;
    return _round2(
        (totalAllocatedUsage / budgetAmount * 100).clamp(0, double.infinity));
  }

  /// Progression temporelle : combien de % de la période est écoulé.
  double get timeProgressPercentage {
    final total = endDate.difference(startDate).inSeconds;
    if (total <= 0) return 100;
    final elapsed = DateTime.now().difference(startDate).inSeconds;
    if (elapsed < 0) return 0;
    if (elapsed >= total) return 100;
    return _round2(elapsed / total * 100);
  }

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    final diff = end.difference(today).inDays + 1;
    return diff > 0 ? diff : 0;
  }

  bool get isOverBudget => spentAmount > budgetAmount;

  bool get isProjectedOverBudget => totalAllocatedUsage > budgetAmount;

  bool get isNearLimit =>
      alertEnabled &&
      totalUsagePercentage >= alertThreshold &&
      !isOverBudget;

  bool get hasExceededAlertThreshold =>
      alertEnabled && totalUsagePercentage >= alertThreshold;

  bool get isActive => status == active;
  bool get isDraft => status == draft;
  bool get isCompleted => status == completed;
  bool get isArchived => status == archived;

  bool get isGlobalBudget => categoryId == null && departmentId == null;
  bool get isCategoryBudget => categoryId != null;
  bool get isDepartmentBudget => departmentId != null;

  bool get isCurrentlyValid {
    final now = DateTime.now();
    return !now.isBefore(startDate) && !now.isAfter(endDate);
  }

  bool get hasExpired => DateTime.now().isAfter(endDate);

  bool get hasStarted => !DateTime.now().isBefore(startDate);

  /// Clôture automatique : période écoulée + statut actif.
  bool get shouldAutoComplete => isActive && hasExpired;

  // ── Guards de transition / édition ──────────────────────────
  bool get canActivate => isDraft && hasStarted;
  bool get canComplete => isActive;
  bool get canArchive => isActive || isCompleted;
  bool get canReopen => isArchived;
  bool get canEditFinancials => isDraft;
  bool get canEditMetadata => !isArchived;

  // ── Niveau d'alerte (priorisation UI) ───────────────────────
  String get alertLevel {
    if (!alertEnabled || !isActive) return alertNone;
    if (isOverBudget) return alertDanger;
    if (totalUsagePercentage >= 90) return alertDanger;
    if (totalUsagePercentage >= alertThreshold) return alertWarning;
    if (totalUsagePercentage >= 50) return alertInfo;
    return alertNone;
  }

  bool get shouldAlert => alertLevel != alertNone;

  // ── Regroupement temporel (analytique) ──────────────────────
  String get monthKey =>
      '${startDate.year.toString().padLeft(4, '0')}-'
      '${startDate.month.toString().padLeft(2, '0')}';

  String get quarterKey {
    final q = ((startDate.month - 1) ~/ 3) + 1;
    return '${startDate.year}-Q$q';
  }

  String get yearKey => '${startDate.year}';

  // ── Libellés UI ─────────────────────────────────────────────
  String get periodLabel => switch (periodType) {
        monthly => 'Mensuel',
        quarterly => 'Trimestriel',
        yearly => 'Annuel',
        _ => 'Personnalisé',
      };

  String get statusLabel => switch (status) {
        draft => 'Brouillon',
        active => 'Actif',
        completed => 'Clôturé',
        _ => 'Archivé',
      };

  String get typeLabel {
    if (isGlobalBudget) return 'Budget global';
    if (isCategoryBudget) return 'Budget catégorie';
    if (isDepartmentBudget) return 'Budget département';
    return 'Budget';
  }

  // ---------------------------------------------------------------------------
  // SERIALIZATION
  // ---------------------------------------------------------------------------
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'name': name,
        'description': description,
        'period_type': periodType,
        'status': status,
        'start_date': _dateToJson(startDate),
        'end_date': _dateToJson(endDate),
        'budget_amount': _round2(budgetAmount),
        'currency': currency,
        'category_id': categoryId,
        'department_id': departmentId,
        'department_name': departmentName,
        'spent_amount': _round2(spentAmount),
        'committed_amount': _round2(committedAmount),
        'alert_enabled': alertEnabled,
        'alert_threshold': _round2(alertThreshold),
        'notes': notes,
        'created_by': createdBy,
        'created_at': _dateToJson(createdAt),
        'updated_at': _dateToJson(updatedAt),
        'completed_at': _dateToJson(completedAt),
        'archived_at': _dateToJson(archivedAt),
      };

  Map<String, dynamic> toInsertJson() {
    return {
      'shop_id': shopId,
      'owner_id': ownerId,
      'name': name,
      'description': description,
      'period_type': periodType,
      'status': status,
      'start_date': startDate.toUtc().toIso8601String(),
      'end_date': endDate.toUtc().toIso8601String(),
      'budget_amount': _round2(budgetAmount),
      'currency': currency,
      'category_id': categoryId,
      'department_id': departmentId,
      'department_name': departmentName,
      'alert_enabled': alertEnabled,
      'alert_threshold': _round2(alertThreshold),
      'notes': notes,
      'created_by': createdBy,
    };
  }

  /// Un budget actif/clôturé/archivé ne peut plus voir ses montants modifiés :
  /// seuls les champs descriptifs restent éditables.
  Map<String, dynamic> toUpdateJson() {
    final payload = <String, dynamic>{
      'name': name,
      'description': description,
      'notes': notes,
    };
    if (canEditFinancials) {
      payload.addAll({
        'period_type': periodType,
        'start_date': startDate.toUtc().toIso8601String(),
        'end_date': endDate.toUtc().toIso8601String(),
        'budget_amount': _round2(budgetAmount),
        'currency': currency,
        'category_id': categoryId,
        'department_id': departmentId,
        'department_name': departmentName,
        'alert_enabled': alertEnabled,
        'alert_threshold': _round2(alertThreshold),
      });
    }
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ── Payloads de transition (repo / RPC) ─────────────────────
  Map<String, dynamic> toActivateJson({DateTime? at}) => {
        'status': active,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  Map<String, dynamic> toCompleteJson({DateTime? at}) => {
        'status': completed,
        'completed_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  Map<String, dynamic> toArchiveJson({DateTime? at}) => {
        'status': archived,
        'archived_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  Map<String, dynamic> toReopenJson({DateTime? at}) => {
        'status': active,
        'archived_at': null,
        'updated_at': (at ?? DateTime.now()).toUtc().toIso8601String(),
      };

  // ---------------------------------------------------------------------------
  // VALIDATION
  // ---------------------------------------------------------------------------
  List<String> validate() {
    final errors = <String>[];

    if (shopId.trim().isEmpty) {
      errors.add('Le shop est obligatoire.');
    }

    if (ownerId.trim().isEmpty) {
      errors.add('Le propriétaire est obligatoire.');
    }

    if (name.trim().isEmpty) {
      errors.add('Le nom du budget est obligatoire.');
    }

    if (name.trim().length > 80) {
      errors.add('Le nom ne peut pas dépasser 80 caractères.');
    }

    if (!periodTypes.contains(periodType)) {
      errors.add('La période du budget est invalide.');
    }

    if (!statuses.contains(status)) {
      errors.add('Le statut du budget est invalide.');
    }

    if (budgetAmount <= 0 || !budgetAmount.isFinite) {
      errors.add('Le montant du budget doit être supérieur à zéro.');
    }

    if (spentAmount < 0 || !spentAmount.isFinite) {
      errors.add('Le montant dépensé est invalide.');
    }

    if (committedAmount < 0 || !committedAmount.isFinite) {
      errors.add('Le montant engagé est invalide.');
    }

    if (alertThreshold <= 0 ||
        alertThreshold > 100 ||
        !alertThreshold.isFinite) {
      errors.add('Le seuil d’alerte doit être compris entre 1 et 100.');
    }

    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      errors.add('Devise invalide (3 lettres, ex. USD, CDF).');
    }

    if (!endDate.isAfter(startDate)) {
      errors.add('La date de fin doit être après la date de début.');
    }

    if (periodType == monthly &&
        (startDate.year != endDate.year ||
            startDate.month != endDate.month)) {
      errors.add('Un budget mensuel doit rester dans le même mois.');
    }

    if (periodType == quarterly) {
      final startQuarter = ((startDate.month - 1) ~/ 3);
      final endQuarter = ((endDate.month - 1) ~/ 3);

      if (startDate.year != endDate.year || startQuarter != endQuarter) {
        errors.add('Un budget trimestriel doit rester dans le même trimestre.');
      }
    }

    if (periodType == yearly && startDate.year != endDate.year) {
      errors.add('Un budget annuel doit rester dans la même année.');
    }

    if (status == completed && !hasExpired) {
      errors.add('Un budget clôturé doit avoir une période écoulée.');
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // COPY WITH (sentinelles pour effacer les nullables)
  // ---------------------------------------------------------------------------
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmBudgetModel copyWith({
    Object? id = _unset,
    String? shopId,
    String? ownerId,
    String? name,
    Object? description = _unset,
    String? periodType,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    double? budgetAmount,
    String? currency,
    Object? categoryId = _unset,
    Object? departmentId = _unset,
    Object? departmentName = _unset,
    double? spentAmount,
    double? committedAmount,
    bool? alertEnabled,
    double? alertThreshold,
    Object? notes = _unset,
    Object? createdBy = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
    Object? completedAt = _unset,
    Object? archivedAt = _unset,
  }) {
    return GtmBudgetModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: ownerId ?? this.ownerId,
      name: name ?? this.name,
      description: _override<String>(description, this.description),
      periodType: periodType ?? this.periodType,
      status: status ?? this.status,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      budgetAmount: budgetAmount ?? this.budgetAmount,
      currency: currency ?? this.currency,
      categoryId: _override<String>(categoryId, this.categoryId),
      departmentId: _override<String>(departmentId, this.departmentId),
      departmentName: _override<String>(departmentName, this.departmentName),
      spentAmount: spentAmount ?? this.spentAmount,
      committedAmount: committedAmount ?? this.committedAmount,
      alertEnabled: alertEnabled ?? this.alertEnabled,
      alertThreshold: alertThreshold ?? this.alertThreshold,
      notes: _override<String>(notes, this.notes),
      createdBy: _override<String>(createdBy, this.createdBy),
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
      completedAt: _override<DateTime>(completedAt, this.completedAt),
      archivedAt: _override<DateTime>(archivedAt, this.archivedAt),
    );
  }

  // ---------------------------------------------------------------------------
  // IDENTITÉ (entité = id)
  // ---------------------------------------------------------------------------
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GtmBudgetModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmBudgetModel(id: $id, name: $name, period: $periodType, '
      'status: $status, budget: $budgetAmount $currency, spent: $spentAmount)';

  bool get canDelete => isDraft;
}
