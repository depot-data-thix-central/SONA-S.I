// lib/presentation/thix_ia/go_to_market/finance/models/gtm_expense_category_model.dart
// SONA S.I — GTM · Expense Management
// Catégories et sous-catégories de dépenses (hiérarchie ≤ 2 niveaux).
//
// Mapping table attendu (migration lot 2) : public.gtm_expense_categories
//   id uuid pk, shop_id uuid, owner_id uuid,
//   name text, description text, parent_id uuid (self-ref),
//   icon text, color text,
//   monthly_budget numeric, annual_budget numeric,
//   is_system bool default false, is_active bool default true, sort_order int default 0,
//   created_at timestamptz, updated_at timestamptz.
// Contrainte prévue : unique (shop_id, coalesce(parent_id,'00000000-...'), lower(name)).

class GtmExpenseCategoryModel {
  const GtmExpenseCategoryModel({
    this.id,
    required this.shopId,
    this.ownerId,
    required this.name,
    this.description,
    this.parentId,
    this.icon = 'category',
    this.color = '#6C4CF1',
    this.monthlyBudget,
    this.annualBudget,
    this.isSystem = false,
    this.isActive = true,
    this.sortOrder = 0,
    this.createdAt,
    this.updatedAt,
  });

  // ── Identifiants ────────────────────────────────────────────
  final String? id;
  final String shopId;
  final String? ownerId;

  // ── Informations ────────────────────────────────────────────
  final String name;
  final String? description;

  // ── Hiérarchie ──────────────────────────────────────────────
  final String? parentId;

  // ── Présentation ────────────────────────────────────────────
  final String icon;
  final String color;

  // ── Budgets ─────────────────────────────────────────────────
  final double? monthlyBudget;
  final double? annualBudget;

  // ── Gestion ─────────────────────────────────────────────────
  final bool isSystem;
  final bool isActive;
  final int sortOrder;

  // ── Dates ───────────────────────────────────────────────────
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // ═══════════════════════════════════════════════════════════
  // CONSTANTS
  // ═══════════════════════════════════════════════════════════
  static const String defaultIcon = 'category';
  static const String defaultColor = '#6C4CF1';
  static const int maxDepth = 2; // racine + sous-catégorie

  // ═══════════════════════════════════════════════════════════
  // COMPUTED VALUES
  // ═══════════════════════════════════════════════════════════
  bool get isRoot => !isSubcategory;

  bool get isSubcategory => parentId != null && parentId!.trim().isNotEmpty;

  bool get hasMonthlyBudget => monthlyBudget != null && monthlyBudget! > 0;

  bool get hasAnnualBudget => annualBudget != null && annualBudget! > 0;

  bool get hasBudget => hasMonthlyBudget || hasAnnualBudget;

  // ── Guards (source unique de vérité UI / repo) ──────────────
  bool get canDelete => !isSystem;
  bool get canRename => !isSystem;
  bool get canReparent => !isSystem;

  // ═══════════════════════════════════════════════════════════
  // JSON HELPERS
  // ═══════════════════════════════════════════════════════════
  static String? _string(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  static double? _nullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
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

  static String _safeColor(dynamic value) {
    final s = value?.toString().trim() ?? '';
    return RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(s) ? s : defaultColor;
  }

  static String _safeIcon(dynamic value) {
    final s = value?.toString().trim() ?? '';
    return s.isEmpty ? defaultIcon : s;
  }

  // ═══════════════════════════════════════════════════════════
  // HIERARCHY HELPERS (anti-boucle / profondeur)
  // ═══════════════════════════════════════════════════════════
  static GtmExpenseCategoryModel? byId(
    List<GtmExpenseCategoryModel> tree,
    String? id,
  ) {
    if (id == null || id.isEmpty) return null;
    for (final c in tree) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Profondeur : racine = 0, sous-catégorie = 1, …
  static int depthOf(
    GtmExpenseCategoryModel cat,
    List<GtmExpenseCategoryModel> tree,
  ) {
    var depth = 0;
    var cur = cat;
    final seen = <String>{};
    while (cur.parentId != null && cur.parentId!.isNotEmpty) {
      if (cur.id != null && !seen.add(cur.id!)) return depth; // boucle
      final parent = byId(tree, cur.parentId);
      if (parent == null) break;
      cur = parent;
      depth++;
      if (depth > 16) break; // garde-fou
    }
    return depth;
  }

  /// true si rattacher [categoryId] sous [newParentId] créerait une boucle.
  static bool cycleWouldOccur(
    List<GtmExpenseCategoryModel> tree, {
    required String? categoryId,
    required String? newParentId,
  }) {
    if (newParentId == null || newParentId.isEmpty) return false;
    if (categoryId != null && categoryId == newParentId) return true;
    var cur = byId(tree, newParentId);
    final seen = <String>{};
    while (cur != null) {
      if (categoryId != null && cur.id == categoryId) return true;
      if (cur.id != null && !seen.add(cur.id!)) return true;
      cur = byId(tree, cur.parentId);
    }
    return false;
  }

  // ═══════════════════════════════════════════════════════════
  // FROM JSON
  // ═══════════════════════════════════════════════════════════
  factory GtmExpenseCategoryModel.fromJson(Map<String, dynamic> json) {
    return GtmExpenseCategoryModel(
      id: _string(json['id']),
      shopId: json['shop_id']?.toString() ?? '',
      ownerId: _string(json['owner_id']),
      name: json['name']?.toString() ?? '',
      description: _string(json['description']),
      parentId: _string(json['parent_id']),
      icon: _safeIcon(json['icon']),
      color: _safeColor(json['color']),
      monthlyBudget: _nullableDouble(json['monthly_budget']),
      annualBudget: _nullableDouble(json['annual_budget']),
      isSystem: _bool(json['is_system']),
      isActive: _bool(json['is_active'], fallback: true),
      sortOrder: _int(json['sort_order']).clamp(0, 1 << 31),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
    );
  }

  /// Factory pratique pour les formulaires de création.
  factory GtmExpenseCategoryModel.empty(String shopId) =>
      GtmExpenseCategoryModel(
        shopId: shopId,
        name: '',
        icon: defaultIcon,
        color: defaultColor,
      );

  // ═══════════════════════════════════════════════════════════
  // TO JSON (complet : lecture / cache / debug)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toJson() => {
        'id': id,
        'shop_id': shopId,
        'owner_id': ownerId,
        'name': name,
        'description': description,
        'parent_id': parentId,
        'icon': icon,
        'color': color,
        'monthly_budget': monthlyBudget,
        'annual_budget': annualBudget,
        'is_system': isSystem,
        'is_active': isActive,
        'sort_order': sortOrder,
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  // ═══════════════════════════════════════════════════════════
  // TO INSERT JSON (is_system omitted : défaut DB false)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toInsertJson() => {
        'shop_id': shopId,
        if (ownerId != null) 'owner_id': ownerId,
        'name': name.trim(),
        'description': description,
        'parent_id': parentId,
        'icon': icon,
        'color': color,
        'monthly_budget': monthlyBudget,
        'annual_budget': annualBudget,
        'is_active': isActive,
        'sort_order': sortOrder,
      };

  // ═══════════════════════════════════════════════════════════
  // TO UPDATE JSON (ne touche ni shop_id, owner_id, is_system)
  // ═══════════════════════════════════════════════════════════
  Map<String, dynamic> toUpdateJson() {
    final payload = toInsertJson()
      ..remove('shop_id')
      ..remove('owner_id');
    payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
    return payload;
  }

  // ═══════════════════════════════════════════════════════════
  // COPY WITH (sentinelles pour effacer les nullables)
  // ═══════════════════════════════════════════════════════════
  static const Object _unset = Object();

  static T? _override<T>(Object? value, T? current) =>
      identical(value, _unset) ? current : value as T?;

  GtmExpenseCategoryModel copyWith({
    Object? id = _unset,
    String? shopId,
    Object? ownerId = _unset,
    String? name,
    Object? description = _unset,
    Object? parentId = _unset,
    String? icon,
    String? color,
    Object? monthlyBudget = _unset,
    Object? annualBudget = _unset,
    bool? isSystem,
    bool? isActive,
    int? sortOrder,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
  }) {
    return GtmExpenseCategoryModel(
      id: _override<String>(id, this.id),
      shopId: shopId ?? this.shopId,
      ownerId: _override<String>(ownerId, this.ownerId),
      name: name ?? this.name,
      description: _override<String>(description, this.description),
      parentId: _override<String>(parentId, this.parentId),
      icon: icon ?? this.icon,
      color: color ?? this.color,
      monthlyBudget: _override<double>(monthlyBudget, this.monthlyBudget),
      annualBudget: _override<double>(annualBudget, this.annualBudget),
      isSystem: isSystem ?? this.isSystem,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: _override<DateTime>(createdAt, this.createdAt),
      updatedAt: _override<DateTime>(updatedAt, this.updatedAt),
    );
  }

  // ═══════════════════════════════════════════════════════════
  // VALIDATION
  // ═══════════════════════════════════════════════════════════
  /// [tree] : optionnel, l'ensemble des catégories de la boutique pour
  /// vérifier la hiérarchie (anti-boucle, profondeur, parent existant).
  String? validate({List<GtmExpenseCategoryModel>? tree}) {
    if (shopId.trim().isEmpty) return 'La boutique est obligatoire.';
    if (name.trim().isEmpty) return 'Le nom de la catégorie est obligatoire.';
    if (name.trim().length > 80) {
      return 'Le nom ne peut pas dépasser 80 caractères.';
    }
    if (monthlyBudget != null && monthlyBudget! < 0) {
      return 'Le budget mensuel ne peut pas être négatif.';
    }
    if (annualBudget != null && annualBudget! < 0) {
      return 'Le budget annuel ne peut pas être négatif.';
    }
    if (monthlyBudget != null &&
        annualBudget != null &&
        annualBudget! < monthlyBudget!) {
      return 'Le budget annuel doit être ≥ au budget mensuel.';
    }
    if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color)) {
      return 'Le format de couleur est invalide.';
    }
    if (sortOrder < 0) return 'L’ordre de tri ne peut pas être négatif.';

    if (parentId != null && parentId!.isNotEmpty) {
      if (id != null && parentId == id) {
        return 'Une catégorie ne peut pas être sa propre parente.';
      }
      if (tree != null) {
        final parent = byId(tree, parentId);
        if (parent == null) return 'Catégorie parente introuvable.';
        if (cycleWouldOccur(tree, categoryId: id, newParentId: parentId)) {
          return 'Boucle détectée dans la hiérarchie des catégories.';
        }
        if (depthOf(this, tree) > maxDepth - 1) {
          return 'Profondeur maximale : $maxDepth niveaux (catégorie + sous-catégorie).';
        }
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
      (other is GtmExpenseCategoryModel && other.id == id && id != null);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'GtmExpenseCategoryModel(id: $id, name: $name, parent: $parentId, '
      'system: $isSystem, active: $isActive)';
}
