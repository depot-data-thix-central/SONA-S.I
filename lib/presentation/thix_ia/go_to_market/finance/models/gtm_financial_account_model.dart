// lib/presentation/thix_ia/go_to_market/finance/models/gtm_financial_account_model.dart
//
// SONA S.I — GTM · Expense Management / Finance
// Comptes financiers : caisse, banque, mobile money, carte, autre.
//
// Important : le solde initial (opening) est distinct du solde courant (current).
// À la création, current = opening (aucun mouvement). Ensuite, SEUL le module
// Transactions fait évoluer current_balance ( jamais via toUpdateJson ).
//
// Mapping table attendu (migration lot 2) : public.gtm_financial_accounts
//   id uuid pk, shop_id uuid, owner_id uuid,
//   name text, account_type text, currency text,
//   account_number text, institution_name text, provider_name text, holder_name text,
//   opening_balance numeric default 0, current_balance numeric default 0,
//   description text, color text, icon text,
//   is_default bool default false, is_active bool default true, include_in_cashflow bool default true,
//   last_reconciled_at timestamptz, created_at timestamptz, updated_at timestamptz.
// Contrainte prévue : unique partiel (shop_id, currency) WHERE is_default.

class GtmFinancialAccountModel {
  const GtmFinancialAccountModel({
    this.id,
    required this.shopId,
    this.ownerId,
    required this.name,
    required this.accountType,
    required this.currency,
    this.accountNumber,
    this.institutionName,
    this.providerName,
    this.holderName,
    this.openingBalance = 0,
    this.currentBalance = 0,
    this.description,
    this.color = '#6C4CF1',
    this.icon = 'account_balance_wallet',
    this.isDefault = false,
    this.isActive = true,
    this.includeInCashflow = true,
    this.lastReconciledAt,
    this.createdAt,
    this.updatedAt,
  });

  // ── Identifiants ────────────────────────────────────────────
  final String? id;
  final String shopId;
  final String? ownerId;

  // ── Informations du compte ──────────────────────────────────
  final String name;
  final String accountType;
  final String currency;

  // ── Informations bancaires / opérateur ──────────────────────
  final String? accountNumber;
  final String? institutionName;
  final String? providerName;
  final String? holderName;

  // ── Soldes ──────────────────────────────────────────────────
  final double openingBalance;
  final double currentBalance;

  // ── Présentation ────────────────────────────────────────────
  final String? description;
  final String color;
  final String icon;

  // ── Configuration ───────────────────────────────────────────
  final bool isDefault;
  final bool isActive;
  final bool includeInCashflow;

  // ── Rapprochement ───────────────────────────────────────────
  final DateTime? lastReconciledAt;

  // ── Métadonnées ─────────────────────────────────────────────
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // ═══════════════════════════════════════════════════════════
  // ACCOUNT TYPES
  // ═══════════════════════════════════════════════════════════
  static const String cash = 'cash';
  static const String bank = 'bank';
  static const String mobileMoney = 'mobile_money';
  static const String card = 'card';
  static const String other = 'other';

  static const List<String> accountTypes = [
    cash,
    bank,
    mobileMoney,
    card,
    other,
  ];

  static const List<String> supportedProviders = [
    'mpesa',
    'airtel_money',
    'tigopesa',
    'halopesa',
    'orange_money',
    'afrimoney',
    'mtn_momo',
    'wave',
    'other',
  ];

  static const String defaultCurrency = 'USD';
  static const String defaultColor = '#6C4CF1';
  static const String defaultIcon = 'account_balance_wallet';

  // ═══════════════════════════════════════════════════════════
  // COMPUTED VALUES
  // ═══════════════════════════════════════════════════════════
  bool get isCash => accountType == cash;
  bool get isBank => accountType == bank;
  bool get isMobileMoney => accountType == mobileMoney;
  bool get isCard => accountType == card;
  bool get isOther => accountType == other;

  bool get hasNegativeBalance => currentBalance < 0;

  bool get isReconciled => lastReconciledAt != null;

  bool get isArchived => !isActive;
  bool get canArchive => isActive;
  bool get canRestore => !isActive;

  /// Un compte n'entre dans le cashflow que s'il est actif ET inclus.
  bool get countsInCashflow => isActive && includeInCashflow;

  bool get hasAccountNumber =>
      accountNumber != null && accountNumber!.trim().isNotEmpty;

  double get balanceChange => _round2(currentBalance - openingBalance);

  /// Numéro masqué pour l'UI (•••• + 4 derniers chiffres).
  String? get maskedAccountNumber {
    final n = accountNumber?.trim() ?? '';
    if (n.isEmpty) return null;
    if (n.length <= 4) return '••••';
    return '•••• ${n.substring(n.length - 4)}';
  }

  int? get daysSinceReconciliation {
    if (lastReconciledAt == null) return null;
    return DateTime.now().difference(lastReconciledAt!).inDays;
  }

  bool needsReconciliation({int thresholdDays = 30}) {
    if (!isActive) return false;
    if (lastReconciledAt == null) return true;
    return (daysSinceReconciliation ?? 0) >= thresholdDays;
  }

  // ── Libellés UI ─────────────────────────────────────────────
  String get typeLabel => switch (accountType) {
        cash => 'Caisse',
        bank => 'Banque',
        mobileMoney => 'Mobile Money',
        card => 'Carte',
        _ => 'Autre',
      };

  String get providerLabel => switch (providerName) {
        'mpesa' => 'M-Pesa',
        'airtel_money' => 'Airtel Money',
        'tigopesa' => 'Tigo Pesa',
        'halopesa' => 'HaloPesa',
        'orange_money' => 'Orange Money',
        'afrimoney' => 'AfriMoney',
        'mtn_momo' => 'MTN MoMo',
        'wave' => 'Wave',
        'other' => 'Autre',
        _ => providerName ?? '—',
      };

  String get displayLabel => '$name · $typeLabel · $currency';

  // ═══════════════════════════════════════════════════════════
  // STATIC HELPERS
  // ═══════════════════════════════════════════════════════════
  static double _round2(double v) {
    if (!v.isFinite) return 0;
    return (v * 100).roundToDouble() / 100;
  }

  static String defaultIconFor(String type) => switch (type) {
        cash => 'payments',
        bank => 'account_balance',
        mobileMoney => 'phone_android',
        card => 'credit_card',
        _ => defaultIcon,
      };

  /// Compte par défaut actif pour une devise (sinon premier compte actif).
  static GtmFinancialAccountModel? resolveDefault(
    List<GtmFinancialAccountModel> accounts, {
    String? currency,
  }) {
    bool matches(GtmFinancialAccountModel a) =>
        a.isActive && (currency == null || a.currency == currency);
    for (final a in accounts) {
      if (a.isDefault && matches(a)) return a;
    }
    for (final a in accounts) {
      if (matches(a)) return a;
    }
    return null;
  }

  // ═══════════════════════════════════════════════════════════
  // JSON HELPERS
  // ═══════════════════════════════════════════════════════════
  static String? _string(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double _double(dynamic value, {double fallback = 0}) {
    if (value is num) return _round2(value.toDouble());
    return _round2(double.tryParse(value?.toString() ?? '') ?? fallback);
  }

  static bool _bool(dynamic value, {bool fallback = false}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value == 1;
    return value.toString().toLowerCase() == 'true';
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static String _safeType(dynamic value) {
    final s = value?.toString() ?? '';
    return accountTypes.contains(s) ? s : other;
  }

  static String _safeColor(dynamic value) {
    final s = value?.toString().trim() ?? '';
    return RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(s) ? s : defaultColor;
  }

  static String _safeIcon(dynamic value) {
    final s = value?.toString().trim() ?? '';
    return s.isEmpty ? defaultIcon : s;
  }

  static String _currency(dynamic value) {
    final s = value?.toString().trim().toUpperCase() ?? '';
    return RegExp(r'^[A-Z]{3}$').hasMatch(s) ? s : defaultCurrency;
  }

  // ═══════════════════════════════════════════════════════════
  // FROM JSON
  // ═══════════════════════════════════════════════════════════
  factory GtmFinancialAccountModel.fromJson(Map<String, dynamic> json) {
    return GtmFinancialAccountModel(
      id: _string(json['id']),
      shopId: json['shop_id']?.toString() ?? '',
      ownerId: _string(json['owner_id']),
      name: json['name']?.toString() ?? '',
      accountType: _safeType(json['account_type']),
      currency: _currency(json['currency']),
      accountNumber: _string(json['account_number']),
      institutionName: _string(json['institution_name']),
      providerName: _string(json['provider_name']),
      holderName: _string(json['holder_name']),
      openingBalance: _double(json['opening_balance']),
      currentBalance: _double(json['current_balance']),
      description: _string(json['description']),
      color: _safeColor(json['color']),
      icon: _safeIcon(json['icon']),
      isDefault: _bool(json['is_default']),
      isActive: _bool(json['is_active'], fallback: true),
      includeInCashflow: _bool(json['include_in_cashflow'], fallback: true),
      lastReconciledAt: _date(json['last_reconciled_at']),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
    );
  }

  /// Factory pratique pour les formulaires de création.
  factory GtmFinancialAccountModel.empty(
    String shopId, {
    String accountType = cash,
    String currency = defaultCurrency,
  }) =>
      GtmFinancialAccountModel(
        shopId: shopId,
        name: '',
        accountType: accountType,
        currency: currency,
        icon: defaultIconFor(accountType),
      );

  // ═══════════════════════════════════════════════════════════
  // TO JSON (complet : lecture / cache / debug)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'name': name,
        'account_type': accountType,
        'currency': currency,
        'account_number': accountNumber,
        'institution_name': institutionName,
        'provider_name': providerName,
        'holder_name': holderName,
        'opening_balance': openingBalance,
        'current_balance': currentBalance,
        'description': description,
        'color': color,
        'icon': icon,
        'is_default': isDefault,
        'is_active': isActive,
        'include_in_cashflow': includeInCashflow,
        'last_reconciled_at': lastReconciledAt?.toIso8601String(),
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  // ═══════════════════════════════════════════════════════════
  // TO INSERT JSON
  // À la création aucun mouvement : current_balance = opening_balance.
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toInsertJson() => {
        'shop_id': shopId,
        if (ownerId != null) 'owner_id': ownerId,
        'name': name.trim(),
        'account_type': accountType,
        'currency': currency,
        'account_number': accountNumber,
        'institution_name': institutionName,
        'provider_name': providerName,
        'holder_name': holderName,
        'opening_balance': _round2(openingBalance),
        'current_balance': _round2(openingBalance),
        'description': description,
        'color': color,
        'icon': icon,
        'is_default': isDefault,
        'is_active': isActive,
        'include_in_cashflow': includeInCashflow,
      };

  // ═══════════════════════════════════════════════════════════
  // TO UPDATE JSON
  // Ne touche JAMAIS aux soldes (module Transactions) ni shop/owner.
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toUpdateJson() {
    final payload = toInsertJson()
      ..remove('shop_id')
      ..remove('owner_id')
      ..remove('opening_balance')
      ..remove('current_balance');
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ═══════════════════════════════════════════════════════════
  // COPY WITH (sentinelles pour effacer les nullables)
  // ═══════════════════════════════════════════════════════════
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmFinancialAccountModel copyWith({
    Object? id = _unset,
    String? shopId,
    Object? ownerId = _unset,
    String? name,
    String? accountType,
    String? currency,
    Object? accountNumber = _unset,
    Object? institutionName = _unset,
    Object? providerName = _unset,
    Object? holderName = _unset,
    double? openingBalance,
    double? currentBalance,
    Object? description = _unset,
    String? color,
    String? icon,
    bool? isDefault,
    bool? isActive,
    bool? includeInCashflow,
    Object? lastReconciledAt = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
  }) {
    return GtmFinancialAccountModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: _override<String>(ownerId, this.ownerId),
      name: name ?? this.name,
      accountType: accountType ?? this.accountType,
      currency: currency ?? this.currency,
      accountNumber: _override<String>(accountNumber, this.accountNumber),
      institutionName:
          _override<String>(institutionName, this.institutionName),
      providerName: _override<String>(providerName, this.providerName),
      holderName: _override<String>(holderName, this.holderName),
      openingBalance: openingBalance ?? this.openingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      description: _override<String>(description, this.description),
      color: color ?? this.color,
      icon: icon ?? this.icon,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      includeInCashflow: includeInCashflow ?? this.includeInCashflow,
      lastReconciledAt:
          _override<DateTime>(lastReconciledAt, this.lastReconciledAt),
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // VALIDATION
  // ═══════════════════════════════════════════════════════════
  String? validate() {
    if (shopId.trim().isEmpty) return 'La boutique est obligatoire.';
    if (name.trim().isEmpty) return 'Le nom du compte est obligatoire.';
    if (name.trim().length > 80) {
      return 'Le nom ne peut pas dépasser 80 caractères.';
    }
    if (!accountTypes.contains(accountType)) return 'Type de compte invalide.';
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      return 'Devise invalide (3 lettres, ex. USD, CDF).';
    }
    if (openingBalance < 0) {
      return 'Le solde initial ne peut pas être négatif.';
    }
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color)) {
      return 'La couleur du compte est invalide.';
    }
    if (accountNumber != null && accountNumber!.length > 64) {
      return 'Le numéro de compte est trop long.';
    }
    if (accountType == mobileMoney) {
      if (providerName == null || providerName!.trim().isEmpty) {
        return 'Veuillez sélectionner un opérateur Mobile Money.';
      }
      if (!supportedProviders.contains(providerName)) {
        return 'Opérateur Mobile Money invalide.';
      }
    }
    return null;
  }

  // ═══════════════════════════════════════════════════════════
  // IDENTITÉ (entité = id)
  // ═══════════════════════════════════════════════════════════
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GtmFinancialAccountModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmFinancialAccountModel(id: $id, name: $name, type: $accountType, '
      'currency: $currency, current: $currentBalance, default: $isDefault)';
}
