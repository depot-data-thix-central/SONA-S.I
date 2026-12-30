
// lib/presentation/thix_ia/go_to_market/finance/pages/gtm_expense_categories_page.dart
//
// NYIKA IA — Go to Market · Expenses & Finance
// Expense Categories : catégories, sous-catégories et budgets.
// Les opérations utilisent gtmDb et la table gtm_expense_categories.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gtm_core.dart';
import '../models/gtm_expense_category_model.dart';

class GtmExpenseCategoriesPage extends ConsumerWidget {
  const GtmExpenseCategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopAsync = ref.watch(gtmShopProvider);

    return Scaffold(
      backgroundColor: gtmBg,
      appBar: AppBar(
        backgroundColor: gtmBg,
        foregroundColor: gtmInk,
        elevation: 0,
        title: Text(
          gs(context, 'Catégories de dépenses', 'Expense categories', 'Makundi ya gharama'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: gtmIris,
        foregroundColor: Colors.white,
        onPressed: () => shopAsync.whenData((shop) {
          final shopId = shop?['id']?.toString();
          if (shopId == null || shopId.isEmpty) {
            gtmToast(context, gs(context, 'Boutique introuvable.', 'Shop not found.', 'Duka halikupatikana.'));
            return;
          }
          _openCategoryForm(context, ref, shopId);
        }),
        icon: const Icon(Icons.add),
        label: Text(gs(context, 'Nouvelle catégorie', 'New category', 'Kundi jipya')),
      ),
      body: shopAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
        error: (error, stack) => _MessageView(
          icon: Icons.error_outline,
          message: error.toString(),
        ),
        data: (shop) {
          final shopId = shop?['id']?.toString();
          if (shopId == null || shopId.isEmpty) {
            return _MessageView(
              icon: Icons.store_outlined,
              message: gs(context, 'Aucune boutique active.', 'No active shop.', 'Hakuna duka linalotumika.'),
            );
          }

          return _CategoryList(shopId: shopId);
        },
      ),
    );
  }

  Future<void> _openCategoryForm(
    BuildContext context,
    WidgetRef ref,
    String shopId, {
    GtmExpenseCategoryModel? category,
    List<GtmExpenseCategoryModel> categories = const [],
  }) async {
    final result = await showModalBottomSheet<GtmExpenseCategoryModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryFormSheet(
        shopId: shopId,
        categories: categories,
        category: category,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      if (category?.id != null) {
        await gtmDb
            .from('gtm_expense_categories')
            .update(result.toUpdateJson())
            .eq('id', category!.id!)
            .eq('shop_id', shopId);
      } else {
        await gtmDb.from('gtm_expense_categories').insert(result.toInsertJson());
      }

      if (!context.mounted) return;
      gtmToast(
        context,
        gs(context, 'Catégorie enregistrée.', 'Category saved.', 'Kundi limehifadhiwa.'),
      );
    } catch (error) {
      if (!context.mounted) return;
      gtmError(context, error);
    }
  }
}

class _CategoryList extends ConsumerStatefulWidget {
  const _CategoryList({required this.shopId});

  final String shopId;

  @override
  ConsumerState<_CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends ConsumerState<_CategoryList> {
  late Future<List<GtmExpenseCategoryModel>> _future;
  String _search = '';
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<GtmExpenseCategoryModel>> _load() async {
    final rows = await gtmDb
        .from('gtm_expense_categories')
        .select()
        .eq('shop_id', widget.shopId)
        .order('sort_order')
        .order('name');

    return (rows as List)
        .map((row) => GtmExpenseCategoryModel.fromJson(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList();
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<GtmExpenseCategoryModel>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: gtmIris));
        }

        if (snapshot.hasError) {
          return _MessageView(
            icon: Icons.cloud_off_outlined,
            message: snapshot.error.toString(),
            action: () => _refresh(),
          );
        }

        final categories = snapshot.data ?? [];
        final visible = categories.where((category) {
          if (!_showInactive && !category.isActive) return false;

          final query = _search.trim().toLowerCase();
          if (query.isEmpty) return true;

          return category.name.toLowerCase().contains(query) ||
              (category.description ?? '').toLowerCase().contains(query);
        }).toList();

        final parents = visible.where((item) => !item.isSubcategory).toList();

        return RefreshIndicator(
          onRefresh: _refresh,
          color: gtmIris,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
            children: [
              _OverviewCard(categories: categories),
              const SizedBox(height: 18),
              TextField(
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: gs(context, 'Rechercher une catégorie...', 'Search categories...', 'Tafuta kundi...'),
                  prefixIcon: const Icon(Icons.search, color: gtmSoft),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  gs(context, 'Afficher les catégories désactivées', 'Show inactive categories', 'Onyesha makundi yasiyotumika'),
                  style: const TextStyle(fontSize: 12, color: gtmInk, fontWeight: FontWeight.w600),
                ),
                value: _showInactive,
                activeColor: gtmIris,
                onChanged: (value) => setState(() => _showInactive = value),
              ),
              const SizedBox(height: 10),
              if (visible.isEmpty)
                _EmptyCategories(
                  onCreate: () => _createCategory(categories),
                )
              else
                ...parents.map((parent) {
                  final children = visible
                      .where((item) => item.parentId == parent.id)
                      .toList();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ParentCategoryCard(
                      category: parent,
                      children: children,
                      onEdit: () => _editCategory(parent, categories),
                      onAddChild: () => _createCategory(
                        categories,
                        parentId: parent.id,
                      ),
                      onToggle: () => _toggleCategory(parent),
                      onEditChild: (child) => _editCategory(child, categories),
                      onToggleChild: (child) => _toggleCategory(child),
                    ),
                  );
                }),
              if (visible.any((item) => item.isSubcategory &&
                  !parents.any((parent) => parent.id == item.parentId)))
                _OrphanCategories(
                  categories: visible.where((item) =>
                      item.isSubcategory &&
                      !parents.any((parent) => parent.id == item.parentId)).toList(),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _createCategory(
    List<GtmExpenseCategoryModel> categories, {
    String? parentId,
  }) async {
    await _showForm(categories, parentId: parentId);
  }

  Future<void> _editCategory(
    GtmExpenseCategoryModel category,
    List<GtmExpenseCategoryModel> categories,
  ) async {
    await _showForm(categories, category: category);
  }

  Future<void> _showForm(
    List<GtmExpenseCategoryModel> categories, {
    GtmExpenseCategoryModel? category,
    String? parentId,
  }) async {
    final result = await showModalBottomSheet<GtmExpenseCategoryModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryFormSheet(
        shopId: widget.shopId,
        categories: categories,
        category: category,
        initialParentId: parentId,
      ),
    );

    if (result == null) return;

    try {
      if (category?.id != null) {
        await gtmDb
            .from('gtm_expense_categories')
            .update(result.toUpdateJson())
            .eq('id', category!.id!)
            .eq('shop_id', widget.shopId);
      } else {
        await gtmDb.from('gtm_expense_categories').insert(result.toInsertJson());
      }

      if (!mounted) return;
      gtmToast(context, gs(context, 'Catégorie enregistrée.', 'Category saved.', 'Kundi limehifadhiwa.'));
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      gtmError(context, error);
    }
  }

  Future<void> _toggleCategory(GtmExpenseCategoryModel category) async {
    final next = !category.isActive;

    try {
      await gtmDb
          .from('gtm_expense_categories')
          .update({
            'is_active': next,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', category.id!)
          .eq('shop_id', widget.shopId);

      if (!mounted) return;
      gtmToast(
        context,
        next
            ? gs(context, 'Catégorie activée.', 'Category activated.', 'Kundi limewashwa.')
            : gs(context, 'Catégorie désactivée.', 'Category deactivated.', 'Kundi limezimwa.'),
      );
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      gtmError(context, error);
    }
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.categories});

  final List<GtmExpenseCategoryModel> categories;

  @override
  Widget build(BuildContext context) {
    final active = categories.where((item) => item.isActive).length;
    final parents = categories.where((item) => !item.isSubcategory).length;
    final children = categories.where((item) => item.isSubcategory).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [gtmInk, gtmIris],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gs(context, 'Organisation des dépenses', 'Expense organisation', 'Mpangilio wa gharama'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            '$active',
            style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
          ),
          Text(
            gs(context, 'catégories actives', 'active categories', 'makundi yanayotumika'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _OverviewMetric(
                label: gs(context, 'Principales', 'Main', 'Makuu'),
                value: '$parents',
              ),
              const SizedBox(width: 22),
              _OverviewMetric(
                label: gs(context, 'Sous-catégories', 'Subcategories', 'Vikundi vidogo'),
                value: '$children',
              ),
              const SizedBox(width: 22),
              _OverviewMetric(
                label: gs(context, 'Total', 'Total', 'Jumla'),
                value: '${categories.length}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ],
      ),
    );
  }
}

class _ParentCategoryCard extends StatelessWidget {
  const _ParentCategoryCard({
    required this.category,
    required this.children,
    required this.onEdit,
    required this.onAddChild,
    required this.onToggle,
    required this.onEditChild,
    required this.onToggleChild,
  });

  final GtmExpenseCategoryModel category;
  final List<GtmExpenseCategoryModel> children;
  final VoidCallback onEdit;
  final VoidCallback onAddChild;
  final VoidCallback onToggle;
  final ValueChanged<GtmExpenseCategoryModel> onEditChild;
  final ValueChanged<GtmExpenseCategoryModel> onToggleChild;

  Color _color() {
    final hex = category.color.replaceFirst('#', '');
    final value = int.tryParse(hex, radix: 16);
    return value == null ? gtmIris : Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    final color = _color();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gtmLine),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(Icons.category_outlined, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(category.name, style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                        category.isActive
                            ? gs(context, 'Catégorie active', 'Active category', 'Kundi linatumika')
                            : gs(context, 'Désactivée', 'Inactive', 'Halitumiki'),
                        style: const TextStyle(color: gtmSoft, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'child') onAddChild();
                    if (value == 'toggle') onToggle();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(gs(context, 'Modifier', 'Edit', 'Hariri'))),
                    PopupMenuItem(value: 'child', child: Text(gs(context, 'Ajouter une sous-catégorie', 'Add subcategory', 'Ongeza kundi dogo'))),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(category.isActive
                          ? gs(context, 'Désactiver', 'Deactivate', 'Zima')
                          : gs(context, 'Activer', 'Activate', 'Washa')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (category.monthlyBudget != null || category.annualBudget != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (category.monthlyBudget != null)
                    _BudgetTag(
                      label: '${gs(context, 'Mensuel', 'Monthly', 'Kila mwezi')} : ${gtmMoney(category.monthlyBudget, '')}',
                    ),
                  if (category.annualBudget != null)
                    _BudgetTag(
                      label: '${gs(context, 'Annuel', 'Annual', 'Kila mwaka')} : ${gtmMoney(category.annualBudget, '')}',
                    ),
                ],
              ),
            ),
          if (children.isNotEmpty) const Divider(height: 1, color: gtmLine),
          ...children.map((child) => _ChildCategoryRow(
                category: child,
                onEdit: () => onEditChild(child),
                onToggle: () => onToggleChild(child),
              )),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onAddChild,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(gs(context, 'Ajouter une sous-catégorie', 'Add subcategory', 'Ongeza kundi dogo')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChildCategoryRow extends StatelessWidget {
  const _ChildCategoryRow({
    required this.category,
    required this.onEdit,
    required this.onToggle,
  });

  final GtmExpenseCategoryModel category;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
      child: Row(
        children: [
          const Icon(Icons.subdirectory_arrow_right, color: gtmSoft, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              category.name,
              style: TextStyle(
                color: category.isActive ? gtmInk : gtmSoft,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 17),
            color: gtmIris,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onToggle,
            icon: Icon(category.isActive ? Icons.toggle_on : Icons.toggle_off, size: 21),
            color: category.isActive ? gtmMint : gtmSoft,
          ),
        ],
      ),
    );
  }
}

class _BudgetTag extends StatelessWidget {
  const _BudgetTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: gtmBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: const TextStyle(color: gtmInk, fontSize: 10, fontWeight: FontWeight.w700)),
    );
  }
}

class _CategoryFormSheet extends StatefulWidget {
  const _CategoryFormSheet({
    required this.shopId,
    required this.categories,
    this.category,
    this.initialParentId,
  });

  final String shopId;
  final List<GtmExpenseCategoryModel> categories;
  final GtmExpenseCategoryModel? category;
  final String? initialParentId;

  @override
  State<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends State<_CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _monthlyBudget;
  late final TextEditingController _annualBudget;

  String? _parentId;
  String _color = '#6C4CF1';
  bool _active = true;
  bool _saving = false;

  static const _colors = [
    '#6C4CF1',
    '#238A70',
    '#E28B36',
    '#D45C70',
    '#3478C8',
    '#6F7D8C',
    '#9B59B6',
    '#2B9A9A',
  ];

  @override
  void initState() {
    super.initState();
    final item = widget.category;
    _name = TextEditingController(text: item?.name ?? '');
    _description = TextEditingController(text: item?.description ?? '');
    _monthlyBudget = TextEditingController(text: item?.monthlyBudget?.toString() ?? '');
    _annualBudget = TextEditingController(text: item?.annualBudget?.toString() ?? '');
    _parentId = item?.parentId ?? widget.initialParentId;
    _color = item?.color ?? '#6C4CF1';
    _active = item?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _monthlyBudget.dispose();
    _annualBudget.dispose();
    super.dispose();
  }

  double? _parseBudget(String value) {
    if (value.trim().isEmpty) return null;
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final monthly = _parseBudget(_monthlyBudget.text);
    final annual = _parseBudget(_annualBudget.text);

    if ((monthly != null && monthly < 0) || (annual != null && annual < 0)) {
      gtmToast(context, gs(context, 'Les budgets doivent être positifs.', 'Budgets must be positive.', 'Bajeti lazima ziwe chanya.'));
      return;
    }

    setState(() => _saving = true);

    final item = widget.category;
    final result = GtmExpenseCategoryModel(
      id: item?.id,
      shopId: widget.shopId,
      ownerId: item?.ownerId ?? gtmDb.auth.currentUser?.id,
      name: _name.text.trim(),
      description: _description.text.trim().isEmpty ? null : _description.text.trim(),
      parentId: _parentId,
      icon: item?.icon ?? 'category',
      color: _color,
      monthlyBudget: monthly,
      annualBudget: annual,
      isSystem: item?.isSystem ?? false,
      isActive: _active,
      sortOrder: item?.sortOrder ?? 0,
      createdAt: item?.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );

    if (!mounted) return;
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final parentOptions = widget.categories
        .where((item) => !item.isSubcategory && item.isActive && item.id != widget.category?.id)
        .toList();

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: gtmLine, borderRadius: BorderRadius.circular(5)),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.category == null
                    ? gs(context, 'Créer une catégorie', 'Create category', 'Tengeneza kundi')
                    : gs(context, 'Modifier la catégorie', 'Edit category', 'Hariri kundi'),
                style: const TextStyle(color: gtmInk, fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 18),
              _field(
                controller: _name,
                label: gs(context, 'Nom de la catégorie *', 'Category name *', 'Jina la kundi *'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return gs(context, 'Le nom est obligatoire.', 'Name is required.', 'Jina linahitajika.');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _field(
                controller: _description,
                label: gs(context, 'Description', 'Description', 'Maelezo'),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                value: _parentId,
                decoration: InputDecoration(
                  labelText: gs(context, 'Catégorie parente (optionnel)', 'Parent category (optional)', 'Kundi kuu (si lazima)'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(gs(context, 'Aucune — catégorie principale', 'None — main category', 'Hakuna — kundi kuu')),
                  ),
                  ...parentOptions.map((parent) => DropdownMenuItem<String?>(
                        value: parent.id,
                        child: Text(parent.name),
                      )),
                ],
                onChanged: (value) => setState(() => _parentId = value),
              ),
              const SizedBox(height: 16),
              Text(
                gs(context, 'Couleur', 'Color', 'Rangi'),
                style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                children: _colors.map((hex) {
                  final value = int.parse(hex.substring(1), radix: 16);
                  final selected = _color == hex;
                  return GestureDetector(
                    onTap: () => setState(() => _color = hex),
                    child: Container(
                      width: 31,
                      height: 31,
                      decoration: BoxDecoration(
                        color: Color(0xFF000000 | value),
                        shape: BoxShape.circle,
                        border: selected ? Border.all(color: gtmInk, width: 3) : null,
                      ),
                      child: selected ? const Icon(Icons.check, color: Colors.white, size: 17) : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              _field(
                controller: _monthlyBudget,
                label: gs(context, 'Budget mensuel', 'Monthly budget', 'Bajeti ya mwezi'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              _field(
                controller: _annualBudget,
                label: gs(context, 'Budget annuel', 'Annual budget', 'Bajeti ya mwaka'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: gtmIris,
                title: Text(gs(context, 'Catégorie active', 'Active category', 'Kundi linatumika')),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(gs(context, 'Enregistrer', 'Save category', 'Hifadhi kundi')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );
  }
}

class _EmptyCategories extends StatelessWidget {
  const _EmptyCategories({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 35),
      child: Column(
        children: [
          const Icon(Icons.category_outlined, color: gtmSoft, size: 45),
          const SizedBox(height: 12),
          Text(
            gs(context, 'Aucune catégorie trouvée.', 'No categories found.', 'Hakuna makundi yaliyopatikana.'),
            style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: Text(gs(context, 'Créer une catégorie', 'Create category', 'Tengeneza kundi')),
          ),
        ],
      ),
    );
  }
}

class _OrphanCategories extends StatelessWidget {
  const _OrphanCategories({required this.categories});

  final List<GtmExpenseCategoryModel> categories;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gs(context, 'Sous-catégories sans parent visible', 'Subcategories without visible parent', 'Vikundi vidogo visivyo na kundi kuu'),
          style: const TextStyle(color: gtmSoft, fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ...categories.map((item) => ListTile(
              leading: const Icon(Icons.subdirectory_arrow_right, color: gtmSoft),
              title: Text(item.name),
              dense: true,
            )),
      ],
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: gtmSoft, size: 44),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: gtmInk, fontWeight: FontWeight.w600),
            ),
            if (action != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: action,
                icon: const Icon(Icons.refresh),
                label: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
