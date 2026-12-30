// lib/presentation/thix_ia/go_to_market/gtm_home_page.dart
// NYIKA IA — Go to Market · Hub de services boutique

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'finance/pages/gtm_finance_home_page.dart';
import 'finance/pages/gtm_expenses_page.dart';
import 'finance/pages/gtm_expense_form_page.dart';
import 'finance/pages/gtm_expense_detail_page.dart';
import 'finance/pages/gtm_expense_categories_page.dart';
import 'finance/pages/gtm_revenues_page.dart';
import 'finance/pages/gtm_financial_accounts_page.dart';
import 'finance/pages/gtm_financial_transactions_page.dart';
import 'finance/pages/gtm_cashflow_page.dart';
import 'finance/pages/gtm_budgets_page.dart';
import 'finance/pages/gtm_budget_form_page.dart';
import 'finance/pages/gtm_budget_detail_page.dart';
import 'finance/pages/gtm_profit_loss_page.dart';
import 'finance/pages/gtm_financial_reports_page.dart';
import 'finance/pages/gtm_financial_report_form_page.dart';
import 'finance/pages/gtm_financial_report_detail_page.dart';
import 'finance/models/gtm_expense_model.dart';
import 'finance/models/gtm_revenue_model.dart';
import 'finance/models/gtm_budget_model.dart';
import 'finance/models/gtm_financial_report_model.dart';
import 'gtm_core.dart';
import 'invoicing/gtm_invoice_page.dart';
import 'invoicing/gtm_invoice_providers.dart';
import 'invoicing/gtm_invoice_settings_page.dart';
import 'invoicing/gtm_invoice_tax_settings_page.dart';

const Color _violet = Color(0xFF6C4CF1);
const Color _violetSoft = Color(0xFFF3F1FD);
const Color _violetLine = Color(0xFFE2DDFB);
const Color _page = Color(0xFFFAF9FF);

String _cut(Object? value, int length) {
  final text = '${value ?? ''}';
  return text.length <= length ? text : text.substring(0, length);
}

BoxDecoration _panel({double radius = 20}) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _violetLine),
    );

class GtmHomePage extends ConsumerStatefulWidget {
  const GtmHomePage({super.key});

  @override
  ConsumerState<GtmHomePage> createState() => _GtmState();
}

class _GtmState extends ConsumerState<GtmHomePage>
    with SingleTickerProviderStateMixin {
  bool _busy = false;
  String? _selectedShopId;
  String _query = '';
  int _lastIndex = 0;

  late final TabController _tab;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 6, vsync: this);
    _tab.addListener(() {
      if (!mounted) return;
      if (_tab.index != _lastIndex) {
        _lastIndex = _tab.index;
        _query = '';
        _search.clear();
        FocusScope.of(context).unfocus();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    _search.dispose();
    super.dispose();
  }

  bool get _onInvoicingTab => _tab.index == 4;
  bool get _onFinanceTab => _tab.index == 5;

  void _say(String message, {bool error = false}) =>
      gtmToast(context, message, error: error);

  // ---------------------------------------------------------------------------
  // DONNÉES
  // ---------------------------------------------------------------------------
  Future<void> _reload({String? shopId}) async {
    ref.invalidate(gtmShopsProvider);
    ref.invalidate(gtmShopProvider);
    if (shopId == null || shopId.isEmpty) return;

    ref.invalidate(gtmOrdersProvider(shopId));
    ref.invalidate(gtmProductsProvider(shopId));
    ref.invalidate(gtmCustomersProvider(shopId));
    ref.invalidate(gtmPostsProvider(shopId));
    ref.invalidate(gtmStatsProvider(shopId));
    ref.invalidate(gtmLowStockProvider(shopId));
    ref.invalidate(gtmAbandonedCartsProvider(shopId));
    ref.invalidate(gtmRevenueSeriesProvider((shopId, 30)));
    ref.invalidate(gtmDocumentsProvider(shopId));
    ref.invalidate(gtmInvoicesProvider(shopId));
    ref.invalidate(gtmQuotesProvider(shopId));
    ref.invalidate(gtmReceiptsProvider(shopId));

    try {
      await Future.wait<Object?>([
        ref.read(gtmOrdersProvider(shopId).future),
        ref.read(gtmProductsProvider(shopId).future),
        ref.read(gtmCustomersProvider(shopId).future),
        ref.read(gtmPostsProvider(shopId).future),
        ref.read(gtmStatsProvider(shopId).future),
      ]);
    } catch (_) {
      // Chaque section affiche son propre état d'erreur.
    }
  }

  Future<void> _run(Future<void> Function() action, {String? shopId}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) await _reload(shopId: shopId);
    } catch (e) {
      if (mounted) _say(gtmError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------------------
  // PARTAGE
  // ---------------------------------------------------------------------------
  Future<void> _wa(String phone, String message) async {
    final number = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (number.isEmpty) {
      _say(
        gs(context, 'Numéro indisponible.', 'Phone unavailable.',
            'Nambari haipatikani.'),
        error: true,
      );
      return;
    }
    final opened = await launchUrl(
      gtmWhatsAppSimple(number, message),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      _say(
        gs(context, 'Impossible d\'ouvrir WhatsApp.', 'Could not open WhatsApp.',
            'Imeshindwa kufungua WhatsApp.'),
        error: true,
      );
    }
  }

  Future<void> _shareShop(String slug, String source) async {
    final url = gtmShopShareUrl(slug, src: source);
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    _say(gs(context, 'Lien copié', 'Link copied', 'Kiungo kimenakiliwa'));
    await Share.share(url);
  }

  // ---------------------------------------------------------------------------
  // BOUTIQUE
  // ---------------------------------------------------------------------------
  Future<void> _shop(Row_? shop) async {
    final v = await gtmForm(
      context,
      shop == null
          ? gs(context, 'Nouvelle boutique', 'New shop', 'Duka jipya')
          : gs(context, 'Modifier la boutique', 'Edit shop', 'Hariri duka'),
      [
        GtmField('name', gs(context, 'Nom', 'Name', 'Jina'),
            initial: '${shop?['name'] ?? ''}'),
        GtmField(
          'slug',
          gs(context, 'Adresse (a-z, 0-9, -)', 'Address (a-z, 0-9, -)',
              'Anwani (a-z, 0-9, -)'),
          initial: '${shop?['slug'] ?? ''}',
          fieldType: GtmFieldType.url,
        ),
        GtmField(
          'whatsapp',
          'WhatsApp (+243…)',
          initial: '${shop?['whatsapp'] ?? ''}',
          fieldType: GtmFieldType.phone,
          required: false,
        ),
        GtmField(
          'currency',
          gs(context, 'Devise', 'Currency', 'Sarafu'),
          initial: '${shop?['currency'] ?? 'USD'}',
          options: const {'USD': 'USD', 'CDF': 'CDF'},
        ),
      ],
    );
    if (v == null || !mounted) return;

    final slug =
        (v['slug'] ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(slug)) {
      _say(
        gs(context, 'Adresse invalide (a-z, 0-9 et -).', 'Invalid address.',
            'Anwani si sahihi.'),
        error: true,
      );
      return;
    }

    final data = {
      'name': v['name']!.trim(),
      'slug': slug,
      'whatsapp': v['whatsapp']!.trim(),
      'currency': v['currency'],
    };

    await _run(() async {
      if (shop == null) {
        final inserted =
            await gtmDb.from('gtm_shops').insert(data).select('id').single();
        final newId = inserted['id']?.toString();
        if (newId != null && mounted) setState(() => _selectedShopId = newId);
      } else {
        await gtmDb.from('gtm_shops').update(data).eq('id', shop['id']);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // PRODUITS
  // ---------------------------------------------------------------------------
  Future<void> _product(String shop, Row_? product) async {
    List<Row_> categories = [];
    try {
      categories = await ref.read(gtmProductCategoriesProvider(shop).future);
    } catch (_) {}
    if (!mounted) return;

    final categoryOptions = <String, String>{'': '—'};
    for (final c in categories) {
      categoryOptions['${c['id']}'] = '${c['name']}';
    }

    final v = await gtmForm(
      context,
      product == null
          ? gs(context, 'Nouveau produit', 'New product', 'Bidhaa mpya')
          : gs(context, 'Modifier le produit', 'Edit product', 'Hariri bidhaa'),
      [
        GtmField('name', gs(context, 'Nom', 'Name', 'Jina'),
            initial: '${product?['name'] ?? ''}'),
        GtmField('description', 'Description',
            initial: '${product?['description'] ?? ''}',
            lines: 3,
            required: false),
        GtmField(
          'image_url',
          gs(context, 'Photo', 'Photo', 'Picha'),
          initial: '${product?['image_url'] ?? ''}',
          fieldType: GtmFieldType.image,
          uploadBucket: 'gtm-media',
          uploadFolder: 'products',
          required: false,
        ),
        GtmField(
          'price',
          gs(context, 'Prix', 'Price', 'Bei'),
          initial: '${product?['price'] ?? ''}',
          fieldType: GtmFieldType.number,
        ),
        GtmField(
          'stock',
          gs(context, 'Stock (vide = illimité)', 'Stock (empty = unlimited)',
              'Hisa (tupu = bila kikomo)'),
          initial: '${product?['stock'] ?? ''}',
          fieldType: GtmFieldType.number,
          required: false,
        ),
        if (categories.isNotEmpty)
          GtmField(
            'category_id',
            gs(context, 'Catégorie', 'Category', 'Aina'),
            initial: '${product?['category_id'] ?? ''}',
            options: categoryOptions,
            required: false,
          ),
        GtmField(
          'active',
          gs(context, 'Visible', 'Visible', 'Inaonekana'),
          initial: '${product?['active'] ?? true}',
          options: {
            'true': gs(context, 'Oui', 'Yes', 'Ndiyo'),
            'false': gs(context, 'Non', 'No', 'Hapana'),
          },
        ),
      ],
    );
    if (v == null || !mounted) return;

    final price = double.tryParse(v['price']!.replaceAll(',', '.').trim());
    final stockText = v['stock']!.trim();
    final stock = stockText.isEmpty ? null : int.tryParse(stockText);

    if (price == null ||
        !price.isFinite ||
        price <= 0 ||
        (stockText.isNotEmpty && (stock == null || stock < 0))) {
      _say(
        gs(context, 'Prix ou stock invalide.', 'Invalid price or stock.',
            'Bei au hisa si sahihi.'),
        error: true,
      );
      return;
    }

    final data = <String, dynamic>{
      'shop_id': shop,
      'name': v['name']!.trim(),
      'description': v['description']!.trim(),
      'price': price,
      'stock': stock,
      'active': v['active'] == 'true',
    };
    if (v['image_url']!.trim().isNotEmpty) {
      data['image_url'] = v['image_url']!.trim();
    }
    if (categories.isNotEmpty && (v['category_id'] ?? '').isNotEmpty) {
      data['category_id'] = v['category_id'];
    }

    await _run(() async {
      if (product == null) {
        await gtmDb.from('gtm_products').insert(data);
      } else {
        await gtmDb.from('gtm_products').update(data).eq('id', product['id']);
      }
    }, shopId: shop);
  }

  // ---------------------------------------------------------------------------
  // CLIENTS
  // ---------------------------------------------------------------------------
  Future<void> _customer(String shop, Row_? customer) async {
    final v = await gtmForm(
      context,
      customer == null
          ? gs(context, 'Nouveau client', 'New customer', 'Mteja mpya')
          : gs(context, 'Modifier le client', 'Edit customer', 'Hariri mteja'),
      [
        GtmField('name', gs(context, 'Nom', 'Name', 'Jina'),
            initial: '${customer?['name'] ?? ''}'),
        GtmField(
          'phone',
          gs(context, 'Téléphone avec indicatif', 'Phone with country code',
              'Simu na msimbo wa nchi'),
          initial: '${customer?['phone'] ?? ''}',
          fieldType: GtmFieldType.phone,
        ),
        GtmField('notes', 'Notes',
            initial: '${customer?['notes'] ?? ''}',
            lines: 3,
            required: false),
        GtmField(
          'marketing_consent',
          gs(context, 'Accepte les offres', 'Accepts offers', 'Anakubali ofa'),
          initial: '${customer?['marketing_consent'] ?? false}',
          options: {
            'false': gs(context, 'Non', 'No', 'Hapana'),
            'true': gs(context, 'Oui', 'Yes', 'Ndiyo'),
          },
        ),
      ],
    );
    if (v == null || !mounted) return;

    final phone = v['phone']!.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) {
      _say(
        gs(context, 'Numéro invalide.', 'Invalid phone.', 'Nambari si sahihi.'),
        error: true,
      );
      return;
    }

    final data = {
      'shop_id': shop,
      'name': v['name']!.trim(),
      'phone': phone,
      'notes': v['notes']!.trim(),
      'marketing_consent': v['marketing_consent'] == 'true',
    };

    await _run(() async {
      if (customer == null) {
        await gtmCreateOrGetCustomer(
          shopId: shop,
          name: v['name']!.trim(),
          phone: phone,
          notes: v['notes']!.trim(),
          marketingConsent: v['marketing_consent'] == 'true',
        );
      } else {
        final duplicate = await gtmDb
            .from('gtm_customers')
            .select('id')
            .eq('shop_id', shop)
            .eq('phone', phone)
            .neq('id', customer['id'])
            .maybeSingle();

        if (duplicate != null) {
          throw Exception(
            gs(
              context,
              'Ce numéro appartient déjà à un autre client.',
              'This phone number already belongs to another customer.',
              'Nambari hii tayari inatumiwa na mteja mwingine.',
            ),
          );
        }

        await gtmDb
            .from('gtm_customers')
            .update(data)
            .eq('shop_id', shop)
            .eq('id', customer['id']);
      }
    }, shopId: shop);
  }

  void _customerDetail(String shop, Row_ customer) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) =>
          _CustomerDetailSheet(shop: shop, customerId: '${customer['id']}'),
    );
  }

  // ---------------------------------------------------------------------------
  // CONTENUS NYIKA IA
  // ---------------------------------------------------------------------------
  Future<void> _generate(String shop) async {
    final v = await gtmForm(context, 'NYIKA IA', [
      GtmField(
        'kind',
        'Type',
        initial: 'post',
        options: {
          'post': 'Post',
          'plan':
              gs(context, 'Plan 30 jours', '30-day plan', 'Mpango wa siku 30'),
        },
      ),
      GtmField(
        'platform',
        gs(context, 'Réseau', 'Network', 'Mtandao'),
        initial: 'WhatsApp',
        options: const {
          'WhatsApp': 'WhatsApp',
          'Facebook': 'Facebook',
          'Instagram': 'Instagram',
          'TikTok': 'TikTok',
        },
      ),
      GtmField(
        'lang',
        gs(context, 'Langue', 'Language', 'Lugha'),
        initial: 'français',
        options: const {
          'français': 'Français',
          'English': 'English',
          'Kiswahili': 'Kiswahili',
        },
      ),
      GtmField(
          'topic',
          gs(context, 'Sujet ou objectif', 'Topic or goal', 'Mada au lengo'),
          lines: 3),
      GtmField(
        'scheduled_at',
        gs(context, 'Programmer pour (optionnel)', 'Schedule for (optional)',
            'Panga (hiari)'),
        initial: '',
        fieldType: GtmFieldType.date,
        required: false,
      ),
    ]);
    if (v == null || !mounted) return;

    await _run(() async {
      await gtmDb.functions.invoke(
        'gtm-generate',
        body: {...v, 'shop_id': shop},
      );
    }, shopId: shop);
  }

  Future<void> _deletePost(String shop, Row_ post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(gs(context, 'Supprimer ce contenu ?',
            'Delete this content?', 'Futa maudhui haya?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(gs(context, 'Retour', 'Back', 'Rudi')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(gs(context, 'Supprimer', 'Delete', 'Futa')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _run(() async {
      await gtmDb.from('gtm_posts').delete().eq('id', post['id']);
    }, shopId: shop);
  }

  // ---------------------------------------------------------------------------
  // PARAMÈTRES
  // ---------------------------------------------------------------------------
  Future<void> _openSettings(String shopId, Widget page) async {
    if (_busy) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _reload(shopId: shopId);
  }

  // ---------------------------------------------------------------------------
  // LISTE GÉNÉRIQUE
  // ---------------------------------------------------------------------------
  Widget _list(
    String shopId,
    AsyncValue<List<Row_>> data,
    Widget Function(Row_) item,
  ) {
    return data.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: _violet)),
      error: (e, _) => Center(
        child: TextButton.icon(
          onPressed: () => _reload(shopId: shopId),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(gtmError(context, e)),
        ),
      ),
      data: (rows) {
        final q = _query.trim().toLowerCase();
        final visible = q.isEmpty
            ? rows
            : rows
                .where((r) => r.values.join(' ').toLowerCase().contains(q))
                .toList();

        return RefreshIndicator(
          color: _violet,
          onRefresh: () => _reload(shopId: shopId),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      const Icon(Icons.inbox_outlined,
                          size: 34, color: gtmSoft),
                      const SizedBox(height: 8),
                      Text(
                        gs(context, 'Rien pour le moment', 'Nothing yet',
                            'Hakuna bado'),
                        style: const TextStyle(color: gtmSoft),
                      ),
                    ],
                  ),
                ),
              for (final row in visible) item(row),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: _panel(radius: 18),
        child: Material(
          type: MaterialType.transparency,
          child: child,
        ),
      );

  Widget _round(IconData icon) => CircleAvatar(
        radius: 22,
        backgroundColor: _violetSoft,
        child: Icon(icon, color: _violet, size: 21),
      );

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
              fontSize: 10, color: color, fontWeight: FontWeight.w800),
        ),
      );

  // ---------------------------------------------------------------------------
  // COMMANDE
  // ---------------------------------------------------------------------------
  Widget _order(Row_ order) {
    final data = order['gtm_customers'];
    final Map? customer = data is Map ? data : null;
    final status = '${order['status'] ?? 'received'}';
    final paid = order['paid'] == true;

    final labels = {
      'received': gs(context, 'Reçue', 'Received', 'Imepokelewa'),
      'confirmed': gs(context, 'Confirmée', 'Confirmed', 'Imethibitishwa'),
      'prepared': gs(context, 'Préparée', 'Prepared', 'Imeandaliwa'),
      'delivered': gs(context, 'Livrée', 'Delivered', 'Imewasilishwa'),
      'cancelled': gs(context, 'Annulée', 'Cancelled', 'Imeghairiwa'),
    };

    final actions = <String, String>{
      if (status == 'received')
        'confirmed': gs(context, 'Confirmer', 'Confirm', 'Thibitisha'),
      if (status == 'confirmed')
        'prepared': gs(
            context, 'Marquer préparée', 'Mark prepared', 'Weka limeandaliwa'),
      if (status == 'prepared')
        'delivered': gs(
            context, 'Marquer livrée', 'Mark delivered', 'Weka limewasilishwa'),
      if (!paid && status != 'cancelled')
        'paid': gs(context, 'Marquer payée', 'Mark paid', 'Weka imelipwa'),
      if (!paid && (status == 'received' || status == 'confirmed'))
        'cancelled': gs(context, 'Annuler', 'Cancel', 'Ghairi'),
    };

    final raw = order['items'];
    final List items = raw is List ? raw : const [];
    final summary = items
        .whereType<Map>()
        .map((i) => '${i['qty'] ?? 1} × ${i['name'] ?? '—'}')
        .join(', ');

    final note = '${order['note'] ?? ''}';
    final source = '${order['source'] ?? ''}';
    final track = '${order['track_code'] ?? ''}';
    final shortId = _cut(order['id'], 8).toUpperCase();
    final phone = '${customer?['phone'] ?? ''}';

    return _tile(
      Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _round(Icons.shopping_bag_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${customer?['name'] ?? '—'}',
                          style: const TextStyle(
                              color: gtmInk, fontWeight: FontWeight.w800)),
                      Text(
                        gtmMoney(
                            order['total'], '${order['currency'] ?? 'USD'}'),
                        style: const TextStyle(
                            color: _violet,
                            fontSize: 17,
                            fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
                if (phone.isNotEmpty)
                  IconButton(
                    tooltip: 'WhatsApp',
                    icon: const Icon(Icons.chat_outlined, color: _violet),
                    onPressed: () => _wa(
                      phone,
                      '${gs(context, 'Bonjour, à propos de votre commande', 'Hello, about your order', 'Habari, kuhusu agizo lako')} $shortId',
                    ),
                  ),
                if (actions.isNotEmpty)
                  PopupMenuButton<String>(
                    enabled: !_busy,
                    onSelected: (value) => _run(() async {
                      if (value == 'paid') {
                        await gtmDb.rpc('gtm_mark_paid',
                            params: {'p_order': order['id']});
                      } else {
                        await gtmDb.rpc('gtm_set_status', params: {
                          'p_order': order['id'],
                          'p_status': value,
                        });
                      }
                    }, shopId: '${order['shop_id'] ?? ''}'),
                    itemBuilder: (_) => [
                      for (final a in actions.entries)
                        PopupMenuItem(value: a.key, child: Text(a.value)),
                    ],
                  ),
              ],
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(summary, style: const TextStyle(color: gtmInk)),
            ],
            if (note.isNotEmpty || source.isNotEmpty)
              Text(
                [if (note.isNotEmpty) note, if (source.isNotEmpty) source]
                    .join(' · '),
                style: const TextStyle(color: gtmSoft, fontSize: 12),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _chip(labels[status] ?? status,
                    status == 'cancelled' ? gtmCoral : _violet),
                _chip(
                  paid
                      ? gs(context, 'Payée', 'Paid', 'Imelipwa')
                      : gs(context, 'Non payée', 'Unpaid', 'Haijalipwa'),
                  paid ? gtmMint : gtmAmber,
                ),
                if (track.isNotEmpty)
                  ActionChip(
                    avatar: const Icon(Icons.copy_rounded, size: 14),
                    label: Text(track),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: track));
                      _say(gs(context, 'Code copié', 'Code copied',
                          'Msimbo umenakiliwa'));
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PRODUIT / CLIENT / CONTENU
  // ---------------------------------------------------------------------------
  Widget _productTile(String shop, Row_ product, String currency) {
    final image = '${product['image_url'] ?? ''}'.trim();
    final stock = product['stock'];

    return _tile(
      ListTile(
        contentPadding: const EdgeInsets.all(10),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 56,
            height: 56,
            child: image.isEmpty
                ? _round(Icons.inventory_2_outlined)
                : Image.network(
                    image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _round(Icons.image_not_supported_outlined),
                  ),
          ),
        ),
        title: Text('${product['name'] ?? '—'}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(gtmMoney(product['price'], currency)),
            if (stock == 0)
              _chip(gs(context, 'Rupture', 'Out', 'Imeisha'), gtmCoral)
            else
              _chip(
                'Stock ${stock ?? '∞'}',
                stock is int && stock < 5 ? gtmAmber : _violet,
              ),
            if (product['active'] != true)
              _chip(gs(context, 'Masqué', 'Hidden', 'Imefichwa'), gtmSoft),
          ],
        ),
        trailing: const Icon(Icons.edit_outlined, color: gtmSoft),
        onTap: _busy ? null : () => _product(shop, product),
      ),
    );
  }

  Widget _customerTile(String shop, Row_ customer) {
    final raw = customer['gtm_orders'];
    final orders = (raw is List ? raw : const [])
        .where((o) => o is Map && o['status'] != 'cancelled')
        .toList();

    final dates = orders
        .map((o) => DateTime.tryParse('${(o as Map)['created_at']}'))
        .whereType<DateTime>()
        .toList()
      ..sort();

    final inactive =
        dates.isNotEmpty && DateTime.now().difference(dates.last).inDays > 60;
    final loyal = !inactive && orders.length >= 3;
    final segment = inactive
        ? gs(context, 'Inactif', 'Inactive', 'Hafanyi kazi')
        : loyal
            ? gs(context, 'Fidèle', 'Loyal', 'Mwaminifu')
            : gs(context, 'Nouveau', 'New', 'Mpya');
    final phone = '${customer['phone'] ?? ''}';

    return _tile(
      ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        leading: _round(Icons.person_outline_rounded),
        title: Text('${customer['name'] ?? '—'}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(phone),
            _chip(segment,
                inactive ? gtmSoft : (loyal ? gtmMint : _violet)),
            Text(
                '${orders.length} ${gs(context, 'cmd', 'ord', 'agz')}'),
          ],
        ),
        onTap: () => _customerDetail(shop, customer),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (customer['marketing_consent'] == true && phone.isNotEmpty)
              IconButton(
                tooltip: 'WhatsApp',
                icon: const Icon(Icons.chat_outlined, color: _violet),
                onPressed: () => _wa(phone, ''),
              ),
            IconButton(
              tooltip: gs(context, 'Modifier', 'Edit', 'Hariri'),
              icon: const Icon(Icons.edit_outlined, color: gtmSoft),
              onPressed: _busy ? null : () => _customer(shop, customer),
            ),
          ],
        ),
      ),
    );
  }

  Widget _postTile(String shop, String slug, Row_ post) {
    return _tile(
      Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                _chip(
                    '${post['platform'] ?? '—'} · ${post['kind'] ?? '—'}',
                    _violet),
                if (post['scheduled_at'] != null)
                  _chip(_cut(post['scheduled_at'], 16), gtmAmber),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText('${post['content'] ?? ''}',
                style: const TextStyle(height: 1.45)),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: gs(context, 'Partager', 'Share', 'Shiriki'),
                  icon: const Icon(Icons.share_outlined, color: _violet),
                  onPressed: () => Share.share(
                      '${post['content'] ?? ''}\n\n${gtmShopShareUrl(slug)}'),
                ),
                IconButton(
                  tooltip: gs(context, 'Supprimer', 'Delete', 'Futa'),
                  icon: const Icon(Icons.delete_outline, color: gtmCoral),
                  onPressed: _busy ? null : () => _deletePost(shop, post),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GRILLE DE SERVICES
  // ---------------------------------------------------------------------------
  Widget _services(int lowStock, int pending) {
    final services = [
      (Icons.shopping_bag_outlined,
          gs(context, 'Commandes', 'Orders', 'Maagizo'), pending),
      (Icons.inventory_2_outlined,
          gs(context, 'Produits', 'Products', 'Bidhaa'), lowStock),
      (Icons.people_outline_rounded,
          gs(context, 'Clients', 'Customers', 'Wateja'), 0),
      (Icons.campaign_outlined,
          gs(context, 'Contenus', 'Content', 'Maudhui'), 0),
      (Icons.receipt_long_outlined,
          gs(context, 'Factures', 'Invoices', 'Ankara'), 0),
      (Icons.payments_outlined,
          gs(context, 'Finance', 'Finance', 'Fedha'), 0),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: _panel(radius: 24),
      child: LayoutBuilder(
        builder: (_, box) {
          final columns = box.maxWidth > 700 ? 6 : 3;
          return Wrap(
            runSpacing: 14,
            children: [
              for (var i = 0; i < services.length; i++)
                SizedBox(
                  width: box.maxWidth / columns,
                  child: Semantics(
                    button: true,
                    selected: _tab.index == i,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _tab.animateTo(i),
                      child: Column(
                        children: [
                          Badge(
                            isLabelVisible: services[i].$3 > 0,
                            label: Text('${services[i].$3}'),
                            backgroundColor: gtmCoral,
                            child: CircleAvatar(
                              radius: 29,
                              backgroundColor: _tab.index == i
                                  ? _violet
                                  : _violetSoft,
                              child: Icon(
                                services[i].$1,
                                size: 26,
                                color: _tab.index == i
                                    ? Colors.white
                                    : _violet,
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            services[i].$2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _tab.index == i ? _violet : gtmInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _kpi(String value, String label) => Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: _violet)),
            ),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: gtmSoft)),
          ],
        ),
      );

  Widget _revenueCard(List<(DateTime, double)> data, String currency) {
    final total = data.fold<double>(0, (s, e) => s + e.$2);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _panel(),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            height: 34,
            child: CustomPaint(
              painter: _SparkPainter(data.map((e) => e.$2).toList(), _violet),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              gs(context, 'CA · 30 jours', 'Revenue · 30 days',
                  'Mapato · siku 30'),
              style: const TextStyle(color: gtmSoft, fontSize: 12),
            ),
          ),
          Text(gtmMoney(total, currency),
              style: const TextStyle(
                  color: gtmInk, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _state(Widget child) => Scaffold(
        backgroundColor: _page,
        appBar: AppBar(
          title: const Text('Go to Market'),
          backgroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      );

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return ref.watch(gtmShopsProvider).when(
          loading: () =>
              _state(const CircularProgressIndicator(color: _violet)),
          error: (error, _) => _state(
            TextButton.icon(
              onPressed: () => _reload(),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(gtmError(context, error)),
            ),
          ),
          data: (shops) {
            if (shops.isEmpty) {
              return _state(
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _violet),
                  onPressed: _busy ? null : () => _shop(null),
                  icon: const Icon(Icons.add_business_outlined),
                  label: Text(gs(context, 'Créer ma boutique',
                      'Create my shop', 'Unda duka langu')),
                ),
              );
            }
            return _hub(shops);
          },
        );
  }

  Widget _hub(List<Row_> shops) {
    final shop = shops.firstWhere(
      (s) => s['id']?.toString() == _selectedShopId,
      orElse: () => shops.first,
    );
    final id = '${shop['id']}';
    final currency = '${shop['currency'] ?? 'USD'}';
    final slug = '${shop['slug'] ?? ''}';

    if (_selectedShopId != id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedShopId = id);
      });
    }

    final statsAsync = ref.watch(gtmStatsProvider(id));
    final stats = statsAsync.valueOrNull ?? <String, dynamic>{};
    final rawSources = stats['sources'];
    final sources = rawSources is Map ? rawSources : const {};
    final revenue =
        ref.watch(gtmRevenueSeriesProvider((id, 30))).valueOrNull ??
            const <(DateTime, double)>[];
    final lowStock =
        ref.watch(gtmLowStockProvider(id)).valueOrNull?.length ?? 0;
    final abandoned =
        ref.watch(gtmAbandonedCartsProvider(id)).valueOrNull?.length ?? 0;
    final pending = int.tryParse('${stats['pending'] ?? 0}') ?? 0;

    final header = <Widget>[
      if (!_onInvoicingTab && !_onFinanceTab) ...[
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: _panel(),
          child: Row(
            children: [
              _kpi(gtmMoney(stats['revenue'], currency),
                  gs(context, 'Encaissé', 'Collected', 'Mapato')),
              _kpi('${stats['orders'] ?? 0}',
                  gs(context, 'Commandes', 'Orders', 'Maagizo')),
              _kpi('$pending',
                  gs(context, 'À traiter', 'Pending', 'Zinasubiri')),
              _kpi('${stats['customers'] ?? 0}',
                  gs(context, 'Clients', 'Customers', 'Wateja')),
            ],
          ),
        ),
        if (statsAsync.hasError)
          Text(
            gs(context, 'Statistiques indisponibles.',
                'Statistics unavailable.', 'Takwimu hazipatikani.'),
            style: const TextStyle(fontSize: 12, color: gtmCoral),
          ),
      ],
      _services(lowStock, pending),
      if (!_onInvoicingTab && !_onFinanceTab) ...[
        if (lowStock > 0)
          _AlertRow(
            color: gtmCoral,
            icon: Icons.warning_amber_rounded,
            text:
                '$lowStock ${gs(context, 'produit(s) en stock faible', 'product(s) low stock', 'bidhaa hisa ndogo')}',
            onTap: () => _tab.animateTo(1),
          ),
        if (abandoned > 0)
          _AlertRow(
            color: gtmAmber,
            icon: Icons.shopping_cart_outlined,
            text:
                '$abandoned ${gs(context, 'panier(s) abandonné(s)', 'abandoned cart(s)', 'kikapu(s) kilichoachwa')}',
          ),
        if (revenue.length > 1) _revenueCard(revenue, currency),
        if (sources.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              sources.entries
                  .map((e) => '${e.key} : ${gtmMoney(e.value, currency)}')
                  .join('  ·  '),
              style: const TextStyle(fontSize: 11.5, color: gtmSoft),
            ),
          ),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: gs(context, 'Rechercher...', 'Search...', 'Tafuta...'),
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: _violetLine),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: _violet, width: 1.5),
            ),
          ),
        ),
      ],
    ];

    final addLabel = switch (_tab.index) {
      1 => gs(context, 'Ajouter un produit', 'Add product', 'Ongeza bidhaa'),
      2 => gs(context, 'Ajouter un client', 'Add customer', 'Ongeza mteja'),
      3 => gs(context, 'Générer avec NYIKA IA', 'Generate with NYIKA IA',
          'Tengeneza na NYIKA IA'),
      _ => null,
    };

    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 68,
        title: PopupMenuButton<String>(
          tooltip: gs(
              context, 'Changer de boutique', 'Switch shop', 'Badilisha duka'),
          onSelected: (value) {
            if (value == '__new__') {
              _shop(null);
            } else {
              setState(() {
                _selectedShopId = value;
                _query = '';
                _search.clear();
              });
            }
          },
          itemBuilder: (_) => [
            for (final s in shops)
              CheckedPopupMenuItem(
                value: '${s['id']}',
                checked: '${s['id']}' == id,
                child: Text('${s['name'] ?? '—'}'),
              ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: '__new__',
              child: Text(gs(
                  context, 'Nouvelle boutique', 'New shop', 'Duka jipya')),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'NYIKA IA · Go to Market',
                style: TextStyle(
                    fontSize: 11,
                    color: _violet,
                    fontWeight: FontWeight.w800),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      '${shop['name'] ?? '—'}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 18,
                          color: gtmInk,
                          fontWeight: FontWeight.w900),
                    ),
                  ),
                  const Icon(Icons.unfold_more_rounded,
                      size: 18, color: gtmSoft),
                ],
              ),
            ],
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: gs(
                context, 'Partager la boutique', 'Share shop', 'Shiriki duka'),
            icon: const Icon(Icons.share_outlined, color: _violet),
            onSelected: (source) => _shareShop(slug, source),
            itemBuilder: (_) => [
              for (final source in const [
                'direct',
                'whatsapp',
                'facebook',
                'instagram',
                'tiktok'
              ])
                PopupMenuItem(value: source, child: Text(source)),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: gs(context, 'Paramètres', 'Settings', 'Mipangilio'),
            icon: const Icon(Icons.settings_outlined, color: _violet),
            onSelected: (value) {
              if (value == 'shop') {
                _shop(shop);
              } else if (value == 'documents') {
                _openSettings(id, GtmInvoiceSettingsPage(shopId: id));
              } else {
                _openSettings(id, GtmInvoiceTaxSettingsPage(shopId: id));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'shop',
                child: Text(gs(context, 'Modifier la boutique', 'Edit shop',
                    'Hariri duka')),
              ),
              PopupMenuItem(
                value: 'documents',
                child: Text(gs(context, 'Paramètres des documents',
                    'Document settings', 'Mipangilio ya nyaraka')),
              ),
              PopupMenuItem(
                value: 'tax',
                child: Text(gs(context, 'Configuration fiscale',
                    'Tax settings', 'Mipangilio ya kodi')),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: _busy || statsAsync.isLoading
              ? const LinearProgressIndicator(minHeight: 2, color: _violet)
              : const SizedBox(height: 2),
        ),
      ),
      floatingActionButton: addLabel == null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: _violet,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(addLabel),
              onPressed: _busy
                  ? null
                  : () {
                      if (_tab.index == 1) {
                        _product(id, null);
                      } else if (_tab.index == 2) {
                        _customer(id, null);
                      } else {
                        _generate(id);
                      }
                    },
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                sliver: SliverList.separated(
                  itemCount: header.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => header[i],
                ),
              ),
            ],
            body: TabBarView(
              controller: _tab,
              children: [
                _list(id, ref.watch(gtmOrdersProvider(id)), _order),
                _list(id, ref.watch(gtmProductsProvider(id)),
                    (p) => _productTile(id, p, currency)),
                _list(id, ref.watch(gtmCustomersProvider(id)),
                    (c) => _customerTile(id, c)),
                _list(id, ref.watch(gtmPostsProvider(id)),
                    (p) => _postTile(id, slug, p)),
                GtmInvoicePage(shopId: id, currency: currency),
                // ✅ Module Finance connecté
                _FinanceHub(shopId: id, currency: currency),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FINANCE HUB — Navigation interne vers toutes les pages Finance
// =============================================================================

class _FinanceHub extends StatelessWidget {
  const _FinanceHub({required this.shopId, required this.currency});

  final String shopId;
  final String currency;

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GtmFinanceHomePage(
      onOpenExpenses: () => _push(
        context,
        GtmExpensesPage(
          onCreateExpense: () => _push(context, const GtmExpenseFormPage()),
          onOpenExpense: (expense) => _push(
            context,
            GtmExpenseDetailPage(
              expenseId: expense.id!,
              onEdit: () => _push(
                context,
                GtmExpenseFormPage(expense: expense),
              ),
            ),
          ),
        ),
      ),
      onOpenAccounts: () => _push(
        context,
        GtmFinancialAccountsPage(
          onOpenTransactions: (accountId) => _push(
            context,
            GtmFinancialTransactionsPage(initialAccountId: accountId),
          ),
        ),
      ),
      onOpenTransactions: () => _push(
        context,
        const GtmFinancialTransactionsPage(),
      ),
      onOpenRevenues: () => _push(
        context,
        GtmRevenuesPage(
          onCreateRevenue: () {
            // TODO: ouvrir formulaire revenu quand disponible
          },
          onOpenRevenue: (revenue) {
            // TODO: ouvrir détail revenu quand disponible
          },
        ),
      ),
      onOpenCashflow: () => _push(
        context,
        const GtmCashflowPage(),
      ),
      onOpenBudgets: () => _push(
        context,
        const GtmBudgetsPage(),
        ),
      onOpenReports: () => _push(
        context,
        const GtmFinancialReportsPage(),
      ),
      onOpenProfitLoss: () => _push(
        context,
        const GtmProfitLossPage(),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// WIDGETS
// -----------------------------------------------------------------------------
class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.color,
    required this.icon,
    required this.text,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(icon, color: color),
        title: Text(text,
            style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        trailing: onTap == null
            ? null
            : Icon(Icons.chevron_right_rounded, color: color),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final range = max - min;
    final step = size.width / (values.length - 1);
    double y(double v) => range == 0
        ? size.height / 2
        : size.height - ((v - min) / range) * size.height;

    final path = Path()..moveTo(0, y(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(i * step, y(values[i]));
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
        Offset(size.width, y(values.last)), 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values || old.color != color;
}

class _CustomerDetailSheet extends ConsumerWidget {
  const _CustomerDetailSheet({required this.shop, required this.customerId});

  final String shop;
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gtmCustomerDetailProvider((shop, customerId)));

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      minChildSize: 0.5,
      expand: false,
      builder: (_, controller) => async.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: _violet)),
        error: (e, _) => Center(child: Text(gtmError(context, e))),
        data: (customer) {
          if (customer == null) {
            return Center(
              child: Text(gs(context, 'Client introuvable',
                  'Customer not found', 'Mteja hapatikani')),
            );
          }
          final orders = (customer['gtm_orders'] as List? ?? const [])
              .whereType<Map>()
              .toList();

          return ListView(
            controller: controller,
            padding: const EdgeInsets.all(18),
            children: [
              Text('${customer['name'] ?? '—'}',
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: gtmInk)),
              Text('${customer['phone'] ?? ''}',
                  style: const TextStyle(color: gtmSoft)),
              if ('${customer['notes'] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('${customer['notes']}'),
              ],
              const SizedBox(height: 18),
              Text(
                gs(context, 'Historique (${orders.length})',
                    'History (${orders.length})', 'Historia (${orders.length})'),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              if (orders.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(gs(context, 'Aucune commande', 'No orders',
                      'Hakuna maagizo')),
                ),
              for (final o in orders)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.shopping_bag_outlined,
                      color: _violet),
                  title: Text(
                      gtmMoney(o['total'], '${o['currency'] ?? 'USD'}')),
                  subtitle: Text(
                      '${o['status'] ?? '—'} · ${_cut(o['created_at'], 10)}'),
                ),
            ],
          );
        },
      ),
    );
  }
}
