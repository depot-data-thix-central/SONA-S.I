// lib/presentation/thix_ia/go_to_market/gtm_home_page.dart
// SONA S.I — Go to Market · Dashboard boutique (multi-boutiques, images, alertes, facturation)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gtm_core.dart';
import 'invoicing/gtm_invoice_page.dart';
import 'invoicing/gtm_invoice_providers.dart';
import 'invoicing/gtm_invoice_settings_page.dart';
import 'invoicing/gtm_invoice_tax_settings_page.dart';

class GtmHomePage extends ConsumerStatefulWidget {
  const GtmHomePage({super.key});

  @override
  ConsumerState<GtmHomePage> createState() => _GtmState();
}

class _GtmState extends ConsumerState<GtmHomePage> {
  bool _busy = false;
  String? _selectedShopId;

  void _say(String message, {bool error = false}) =>
      gtmToast(context, message, error: error);

  // ---------------------------------------------------------------------------
  // REFRESH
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

    // Optionnels (ne plantent pas si les colonnes n'existent pas encore)
    ref.invalidate(gtmLowStockProvider(shopId));
    ref.invalidate(gtmAbandonedCartsProvider(shopId));
    ref.invalidate(gtmRevenueSeriesProvider((shopId, 30)));

    // Facturation
    ref.invalidate(gtmDocumentsProvider(shopId));
    ref.invalidate(gtmInvoicesProvider(shopId));
    ref.invalidate(gtmQuotesProvider(shopId));
    ref.invalidate(gtmReceiptsProvider(shopId));

    await Future.wait([
      ref.refresh(gtmOrdersProvider(shopId).future),
      ref.refresh(gtmProductsProvider(shopId).future),
      ref.refresh(gtmCustomersProvider(shopId).future),
      ref.refresh(gtmPostsProvider(shopId).future),
      ref.refresh(gtmStatsProvider(shopId).future),
    ]);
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
  // WHATSAPP / SHARING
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
    final uri = gtmWhatsAppSimple(number, message);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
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
  // SHOP (multi-boutiques)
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
    if (v == null) return;

    final slug =
        (v['slug'] ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
    if (slug.isEmpty || !RegExp(r'^[a-z0-9-]+$').hasMatch(slug)) {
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
        final inserted = await gtmDb
            .from('gtm_shops')
            .insert(data)
            .select('id')
            .single();
        final newId = inserted['id']?.toString();
        if (newId != null && mounted) setState(() => _selectedShopId = newId);
      } else {
        await gtmDb.from('gtm_shops').update(data).eq('id', shop['id']);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // PRODUCTS (avec image + catégorie)
  // ---------------------------------------------------------------------------
  Future<void> _product(String shop, Row_? product) async {
    List<Row_> categories = [];
    try {
      categories = await ref.read(gtmProductCategoriesProvider(shop).future);
    } catch (_) {}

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
    if (categories.isNotEmpty && v['category_id']!.isNotEmpty) {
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
  // CUSTOMERS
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
          gs(context, 'Accepte les offres', 'Accepts offers',
              'Anakubali ofa'),
          initial: '${customer?['marketing_consent'] ?? false}',
          options: {
            'false': gs(context, 'Non', 'No', 'Hapana'),
            'true': gs(context, 'Oui', 'Yes', 'Ndiyo'),
          },
        ),
      ],
    );
    if (v == null) return;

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
        await gtmDb.from('gtm_customers').insert(data);
      } else {
        await gtmDb
            .from('gtm_customers')
            .update(data)
            .eq('id', customer['id']);
      }
    }, shopId: shop);
  }

  /// Fiche client complète (historique commandes)
  Future<void> _customerDetail(String shop, Row_ customer) async {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) =>
          _CustomerDetailSheet(shop: shop, customerId: '${customer['id']}'),
    );
  }

  // ---------------------------------------------------------------------------
  // SONA IA CONTENT
  // ---------------------------------------------------------------------------
  Future<void> _generate(String shop) async {
    final v = await gtmForm(context, 'SONA IA', [
      GtmField(
        'kind',
        'Type',
        initial: 'post',
        options: {
          'post': 'Post',
          'plan': gs(context, 'Plan 30 jours', '30-day plan',
              'Mpango wa siku 30'),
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
      GtmField('topic', gs(context, 'Sujet ou objectif', 'Topic or goal',
          'Mada au lengo'),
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
    if (v == null) return;

    await _run(() async {
      await gtmDb.functions.invoke(
        'gtm-generate',
        body: {...v, 'shop_id': shop},
      );
    }, shopId: shop);
  }

  // ---------------------------------------------------------------------------
  // FACTURATION — NAVIGATION
  // ---------------------------------------------------------------------------
  Future<void> _openInvoiceSettings() async {
    final shopId = _selectedShopId;
    if (shopId == null || shopId.isEmpty) return;
    if (_busy) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GtmInvoiceSettingsPage(shopId: shopId),
      ),
    );
    if (mounted) _reload(shopId: shopId);
  }

  Future<void> _openTaxSettings() async {
    final shopId = _selectedShopId;
    if (shopId == null || shopId.isEmpty) return;
    if (_busy) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GtmInvoiceTaxSettingsPage(shopId: shopId),
      ),
    );
    if (mounted) _reload(shopId: shopId);
  }

  // ---------------------------------------------------------------------------
  // UI COMPONENTS
  // ---------------------------------------------------------------------------
  Widget _card(Widget child) => Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: gtmLine),
        ),
        child: child,
      );

  Widget _list(
    AsyncValue<List<Row_>> data,
    Widget Function(Row_) item, {
    String? add,
    VoidCallback? onAdd,
    Future<void> Function()? onRefresh,
  }) {
    return data.when(
      loading: () =>
          const Center(child: CircularProgressIndicator(color: gtmIris)),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 32, color: gtmSoft),
              const SizedBox(height: 8),
              Text(gtmError(context, e),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: gtmSoft)),
              TextButton(
                onPressed: () => _reload(),
                child: Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
              ),
            ],
          ),
        ),
      ),
      data: (rows) => RefreshIndicator(
        color: gtmIris,
        onRefresh: onRefresh ?? () => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          children: [
            if (add != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: gtmIris,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _busy ? null : onAdd,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(add),
                ),
              ),
            if (rows.isEmpty)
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
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: gtmSoft),
                    ),
                  ],
                ),
              ),
            for (final row in rows) item(row),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ORDER CARD
  // ---------------------------------------------------------------------------
  Widget _order(Row_ order) {
    final customerData = order['gtm_customers'];
    final Map? customer = customerData is Map ? customerData : null;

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
        'prepared':
            gs(context, 'Marquer préparée', 'Mark prepared', 'Weka limeandaliwa'),
      if (status == 'prepared')
        'delivered':
            gs(context, 'Marquer livrée', 'Mark delivered', 'Weka limewasilishwa'),
      if (!paid && status != 'cancelled')
        'paid': gs(context, 'Marquer payée', 'Mark paid', 'Weka imelipwa'),
      if (!paid && (status == 'received' || status == 'confirmed'))
        'cancelled': gs(context, 'Annuler', 'Cancel', 'Ghairi'),
    };

    final rawItems = order['items'];
    final List items = rawItems is List ? rawItems : [];

    final itemSummary = items
        .map((item) {
          if (item is! Map) return '';
          final quantity = item['qty'] ?? 1;
          final name = item['name'] ?? '—';
          return '$quantity × $name';
        })
        .where((v) => v.isNotEmpty)
        .join(', ');

    final note = '${order['note'] ?? ''}';
    final source = '${order['source'] ?? '—'}';
    final orderId = '${order['id'] ?? ''}';
    final trackCode = '${order['track_code'] ?? ''}';

    final shortId = orderId.length >= 8
        ? orderId.substring(0, 8).toUpperCase()
        : orderId.toUpperCase();
    final customerPhone = '${customer?['phone'] ?? ''}';

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            title: Text(
              '${customer?['name'] ?? '—'} · ${gtmMoney(order['total'], '${order['currency'] ?? 'USD'}')}',
              style:
                  const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                [
                  if (itemSummary.isNotEmpty) itemSummary,
                  labels[status] ?? status,
                  if (paid)
                    gs(context, 'Payée', 'Paid', 'Imelipwa')
                  else
                    gs(context, 'Non payée', 'Unpaid', 'Haijalipwa'),
                  if (source != '—') 'src: $source',
                  if (note.isNotEmpty) note,
                ].join('\n'),
                style: const TextStyle(height: 1.45),
              ),
            ),
            leading: customerPhone.isEmpty
                ? null
                : IconButton(
                    tooltip: 'WhatsApp',
                    icon: const Icon(Icons.chat_outlined,
                        size: 20, color: gtmIris),
                    onPressed: () => _wa(
                      customerPhone,
                      '${gs(context, 'Bonjour, à propos de votre commande', 'Hello, about your order', 'Habari, kuhusu agizo lako')} $shortId',
                    ),
                  ),
            trailing: actions.isEmpty
                ? null
                : PopupMenuButton<String>(
                    enabled: !_busy,
                    onSelected: (value) {
                      _run(() async {
                        if (value == 'paid') {
                          await gtmDb.rpc('gtm_mark_paid',
                              params: {'p_order': order['id']});
                        } else {
                          await gtmDb.rpc('gtm_set_status', params: {
                            'p_order': order['id'],
                            'p_status': value,
                          });
                        }
                      }, shopId: '${order['shop_id'] ?? ''}');
                    },
                    itemBuilder: (_) => [
                      for (final action in actions.entries)
                        PopupMenuItem(
                            value: action.key, child: Text(action.value)),
                    ],
                  ),
          ),
          if (trackCode.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                children: [
                  const Icon(Icons.confirmation_number_outlined,
                      size: 14, color: gtmSoft),
                  const SizedBox(width: 6),
                  Text(
                    'Code : $trackCode',
                    style: const TextStyle(
                        fontSize: 11,
                        color: gtmSoft,
                        fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: trackCode));
                      _say(gs(context, 'Code copié', 'Code copied',
                          'Msimbo umenakiliwa'));
                    },
                    child: Text(
                      gs(context, 'Copier', 'Copy', 'Nakili'),
                      style: const TextStyle(
                          fontSize: 11,
                          color: gtmIris,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PRODUCT TILE
  // ---------------------------------------------------------------------------
  Widget _productTile(String shop, Row_ product, String currency) {
    final imageUrl = '${product['image_url'] ?? ''}'.trim();
    final stock = product['stock'];
    final active = product['active'] == true;
    final lowStock = stock is int && stock < 5 && stock > 0;
    final outOfStock = stock == 0;

    return _card(
      ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 52,
            height: 52,
            color: gtmLine,
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.image_not_supported_outlined,
                        color: gtmSoft),
                  )
                : const Icon(Icons.inventory_2_outlined,
                    color: gtmSoft, size: 20),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${product['name'] ?? '—'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (outOfStock)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: gtmCoral.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(gs(context, 'Rupture', 'Out', 'Imeisha'),
                    style: const TextStyle(
                        fontSize: 9,
                        color: gtmCoral,
                        fontWeight: FontWeight.w800)),
              )
            else if (lowStock)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: gtmAmber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6)),
                child: Text('Stock ${product['stock']}',
                    style: const TextStyle(
                        fontSize: 9,
                        color: gtmAmber,
                        fontWeight: FontWeight.w800)),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            '${gtmMoney(product['price'], currency)} · ${stock == null ? '∞' : '$stock'}'
            '${!active ? ' · ${gs(context, 'Masqué', 'Hidden', 'Imefichwa')}' : ''}',
            style: const TextStyle(fontSize: 12, color: gtmSoft),
          ),
        ),
        trailing: const Icon(Icons.edit_outlined, size: 18),
        onTap: _busy ? null : () => _product(shop, product),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CUSTOMER TILE
  // ---------------------------------------------------------------------------
  Widget _customerTile(String shop, Row_ customer) {
    final rawOrders = customer['gtm_orders'];
    final List orders = rawOrders is List ? rawOrders : [];
    final validOrders =
        orders.where((o) => o is Map && o['status'] != 'cancelled').toList();

    final dates = <DateTime>[];
    for (final order in validOrders) {
      final value = order['created_at'];
      if (value == null) continue;
      final date = DateTime.tryParse('$value');
      if (date != null) dates.add(date);
    }
    dates.sort();

    final segment = dates.isNotEmpty &&
            DateTime.now().difference(dates.last).inDays > 60
        ? gs(context, 'Inactif', 'Inactive', 'Hafanyi kazi')
        : validOrders.length >= 3
            ? gs(context, 'Fidèle', 'Loyal', 'Mwaminifu')
            : gs(context, 'Nouveau', 'New', 'Mpya');

    final phone = '${customer['phone'] ?? ''}';
    final segmentColor = segment.contains('Fidèle') ||
            segment.contains('Loyal')
        ? gtmMint
        : segment.contains('Inactif') || segment.contains('Inactive')
            ? gtmSoft
            : gtmIris;

    return _card(
      ListTile(
        title: Text('${customer['name'] ?? '—'}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Row(
          children: [
            Text('$phone',
                style: const TextStyle(fontSize: 12, color: gtmSoft)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                  color: segmentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6)),
              child: Text(segment,
                  style: TextStyle(
                      fontSize: 9,
                      color: segmentColor,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 6),
            Text('· ${validOrders.length} ${gs(context, 'cmd', 'ord', 'agz')}',
                style: const TextStyle(fontSize: 11, color: gtmSoft)),
          ],
        ),
        onTap: () => _customerDetail(shop, customer),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (customer['marketing_consent'] == true && phone.isNotEmpty)
              IconButton(
                tooltip: 'WhatsApp',
                icon: const Icon(Icons.chat_outlined,
                    color: gtmIris, size: 20),
                onPressed: () => _wa(phone, ''),
              ),
            const Icon(Icons.edit_outlined, size: 18, color: gtmSoft),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KPI
  // ---------------------------------------------------------------------------
  Widget _kpi(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: gtmIris)),
          ),
          Text(label,
              style: const TextStyle(fontSize: 10.5, color: gtmSoft)),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SPARKLINE (mini graphique CA 30 jours)
  // ---------------------------------------------------------------------------
  Widget _sparkline(List<(DateTime, double)> data, String currency) {
    if (data.length < 2) return const SizedBox.shrink();
    final total = data.fold<double>(0, (s, e) => s + e.$2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: _card(
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 70,
                height: 32,
                child: CustomPaint(
                    painter: _SparkPainter(
                        data.map((e) => e.$2).toList(), gtmIris)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gs(context, 'CA · 30 jours', 'Revenue · 30 days',
                          'Mapato · siku 30'),
                      style: const TextStyle(
                          fontSize: 11,
                          color: gtmSoft,
                          fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      gtmMoney(total, currency),
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: gtmInk),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ALERTES (stock faible + paniers abandonnés)
  // ---------------------------------------------------------------------------
  Widget _alertsBanner(String shopId) {
    final lowStock =
        ref.watch(gtmLowStockProvider(shopId)).valueOrNull ?? const <Row_>[];
    final abandoned =
        ref.watch(gtmAbandonedCartsProvider(shopId)).valueOrNull ??
            const <Row_>[];

    if (lowStock.isEmpty && abandoned.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        children: [
          if (lowStock.isNotEmpty)
            _AlertRow(
              color: gtmCoral,
              icon: Icons.warning_amber_rounded,
              text:
                  '${lowStock.length} ${gs(context, 'produit(s) en stock faible', 'product(s) low stock', 'bidhaa hisa ndogo')}',
            ),
          if (abandoned.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _AlertRow(
                color: gtmAmber,
                icon: Icons.shopping_cart_outlined,
                text:
                    '${abandoned.length} ${gs(context, 'panier(s) abandonné(s)', 'abandoned cart(s)', 'kikapu(s) kilichoachwa')}',
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(gtmShopsProvider);

    return shopsAsync.when(
      loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator(color: gtmIris))),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 40, color: gtmSoft),
                const SizedBox(height: 12),
                Text(gtmError(context, error),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: gtmSoft)),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: gtmIris),
                  onPressed: () => _reload(),
                  child:
                      Text(gs(context, 'Réessayer', 'Retry', 'Jaribu tena')),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (shops) {
        if (shops.isEmpty) {
          return Scaffold(
            backgroundColor: gtmBg,
            appBar:
                AppBar(title: const Text('Go to Market'), backgroundColor: gtmBg),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.storefront_outlined,
                        size: 52, color: gtmIris),
                    const SizedBox(height: 14),
                    Text(
                      gs(context, 'Créez votre boutique en ligne',
                          'Create your online shop',
                          'Unda duka lako la mtandaoni'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: gtmInk),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      gs(
                          context,
                          'Vendez via WhatsApp, partagez votre catalogue, suivez vos commandes.',
                          'Sell via WhatsApp, share your catalogue, track your orders.',
                          'Uza kupitia WhatsApp, shiriki orodha yako, fuatilia maagizo.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: gtmSoft),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: gtmIris,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 14)),
                      onPressed: _busy ? null : () => _shop(null),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(gs(context, 'Créer ma boutique',
                          'Create my shop', 'Unda duka langu')),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Sélection de la boutique active
        final shop = _selectedShopId != null
            ? shops.firstWhere(
                (s) => s['id']?.toString() == _selectedShopId,
                orElse: () => shops.first,
              )
            : shops.first;

        final id = '${shop['id']}';
        final currency = '${shop['currency'] ?? 'USD'}';
        final slug = '${shop['slug'] ?? ''}';

        // Synchronise _selectedShopId avec la boutique affichée
        if (_selectedShopId != id && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _selectedShopId = id);
          });
        }

        final statsAsync = ref.watch(gtmStatsProvider(id));
        final stats = statsAsync.valueOrNull ?? <String, dynamic>{};
        final rawSources = stats['sources'];
        final sources = rawSources is Map
            ? Map<String, dynamic>.from(rawSources)
            : <String, dynamic>{};

        final revenue = ref
                .watch(gtmRevenueSeriesProvider((id, 30)))
                .valueOrNull ??
            const <(DateTime, double)>[];

        return DefaultTabController(
          length: 5,
          child: Scaffold(
            backgroundColor: gtmBg,
            appBar: AppBar(
              backgroundColor: Colors.white,
              title: shops.length > 1
                  ? PopupMenuButton<String>(
                      tooltip: gs(context, 'Changer de boutique',
                          'Switch shop', 'Badilisha duka'),
                      onSelected: (value) {
                        if (value == '__new__') {
                          _shop(null);
                        } else {
                          setState(() => _selectedShopId = value);
                        }
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              '${shop['name'] ?? 'Go to Market'}',
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down_rounded, size: 20),
                        ],
                      ),
                      itemBuilder: (_) => [
                        for (final s in shops)
                          PopupMenuItem(
                            value: '${s['id']}',
                            child: Row(
                              children: [
                                Expanded(child: Text('${s['name'] ?? '—'}')),
                                if ('${s['id']}' == id)
                                  const Icon(Icons.check_rounded,
                                      size: 16, color: gtmIris),
                              ],
                            ),
                          ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: '__new__',
                          child: Row(
                            children: [
                              const Icon(Icons.add_rounded,
                                  size: 16, color: gtmIris),
                              const SizedBox(width: 8),
                              Text(
                                  gs(context, 'Nouvelle boutique', 'New shop',
                                      'Duka jipya'),
                                  style: const TextStyle(
                                      color: gtmIris,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Text('${shop['name'] ?? 'Go to Market'}',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
              actions: [
                PopupMenuButton<String>(
                  tooltip: gs(context, 'Partager la boutique', 'Share shop',
                      'Shiriki duka'),
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onSelected: (source) => _shareShop(slug, source),
                  itemBuilder: (_) => [
                    for (final source in [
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
                  tooltip:
                      gs(context, 'Paramètres', 'Settings', 'Mipangilio'),
                  icon: const Icon(Icons.settings_outlined, size: 20),
                  onSelected: (value) async {
                    if (value == 'shop') {
                      await _shop(shop);
                    } else if (value == 'documents') {
                      await _openInvoiceSettings();
                    } else if (value == 'tax') {
                      await _openTaxSettings();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'shop',
                      child: Row(
                        children: [
                          const Icon(Icons.storefront_outlined,
                              size: 18, color: gtmIris),
                          const SizedBox(width: 8),
                          Text(gs(context, 'Modifier la boutique', 'Edit shop',
                              'Hariri duka')),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'documents',
                      child: Row(
                        children: [
                          const Icon(Icons.receipt_long_outlined,
                              size: 18, color: gtmIris),
                          const SizedBox(width: 8),
                          Text(gs(
                              context,
                              'Paramètres des documents',
                              'Document settings',
                              'Mipangilio ya nyaraka')),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'tax',
                      child: Row(
                        children: [
                          const Icon(Icons.account_balance_outlined,
                              size: 18, color: gtmIris),
                          const SizedBox(width: 8),
                          Text(gs(context, 'Configuration fiscale',
                              'Tax settings', 'Mipangilio ya kodi')),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              bottom: TabBar(
                isScrollable: true,
                labelColor: gtmIris,
                unselectedLabelColor: gtmSoft,
                indicatorColor: gtmIris,
                tabs: [
                  Tab(text: gs(context, 'Commandes', 'Orders', 'Maagizo')),
                  Tab(text: gs(context, 'Produits', 'Products', 'Bidhaa')),
                  Tab(text: gs(context, 'Clients', 'Customers', 'Wateja')),
                  Tab(text: gs(context, 'Contenus', 'Content', 'Maudhui')),
                  Tab(text: gs(context, 'Factures', 'Invoices', 'Ankara')),
                ],
              ),
            ),
            body: Column(
              children: [
                if (_busy)
                  const LinearProgressIndicator(
                      minHeight: 2, color: gtmIris),

                // KPI + alertes
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: _card(
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 6),
                      child: Row(
                        children: [
                          _kpi(
                              gtmMoney(stats['revenue'], currency),
                              gs(context, 'Encaissé', 'Collected',
                                  'Mapato')),
                          _kpi(
                              '${stats['orders'] ?? 0}',
                              gs(context, 'Commandes', 'Orders',
                                  'Maagizo')),
                          _kpi(
                              '${stats['pending'] ?? 0}',
                              gs(context, 'À traiter', 'Pending',
                                  'Zinasubiri')),
                          _kpi(
                              '${stats['customers'] ?? 0}',
                              gs(context, 'Clients', 'Customers',
                                  'Wateja')),
                        ],
                      ),
                    ),
                  ),
                ),

                if (statsAsync.isLoading)
                  const LinearProgressIndicator(
                      minHeight: 2, color: gtmIris),
                if (statsAsync.hasError)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      gs(context, 'Statistiques indisponibles.',
                          'Statistics unavailable.',
                          'Takwimu hazipatikani.'),
                      style: const TextStyle(fontSize: 11, color: gtmSoft),
                    ),
                  ),

                if (sources.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        sources.entries
                            .map((e) =>
                                '${e.key} : ${gtmMoney(e.value, currency)}')
                            .join('  ·  '),
                        style:
                            const TextStyle(fontSize: 11, color: gtmSoft),
                      ),
                    ),
                  ),

                // Alertes stock + paniers abandonnés
                _alertsBanner(id),

                // Sparkline CA 30 jours
                _sparkline(revenue, currency),

                // Onglets
                Expanded(
                  child: TabBarView(
                    children: [
                      _list(
                        ref.watch(gtmOrdersProvider(id)),
                        _order,
                        onRefresh: () => _reload(shopId: id),
                      ),
                      _list(
                        ref.watch(gtmProductsProvider(id)),
                        (p) => _productTile(id, p, currency),
                        add: gs(context, 'Ajouter un produit', 'Add product',
                            'Ongeza bidhaa'),
                        onAdd: () => _product(id, null),
                        onRefresh: () => _reload(shopId: id),
                      ),
                      _list(
                        ref.watch(gtmCustomersProvider(id)),
                        (c) => _customerTile(id, c),
                        add: gs(context, 'Ajouter un client', 'Add customer',
                            'Ongeza mteja'),
                        onAdd: () => _customer(id, null),
                        onRefresh: () => _reload(shopId: id),
                      ),
                      _list(
                        ref.watch(gtmPostsProvider(id)),
                        (post) => _card(
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${post['platform'] ?? '—'} · ${post['kind'] ?? '—'}',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: gtmIris,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    if (post['scheduled_at'] != null) ...[
                                      const SizedBox(width: 8),
                                      const Icon(Icons.schedule_rounded,
                                          size: 12, color: gtmSoft),
                                      Text(
                                          ' ${post['scheduled_at'].toString().substring(0, 16)}',
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: gtmSoft)),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SelectableText('${post['content'] ?? ''}',
                                    style: const TextStyle(
                                        fontSize: 13, height: 1.45)),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: gs(context, 'Partager',
                                          'Share', 'Shiriki'),
                                      icon: const Icon(Icons.share_outlined,
                                          size: 18),
                                      onPressed: () => Share.share(
                                          '${post['content'] ?? ''}\n\n${gtmShopShareUrl(slug)}'),
                                    ),
                                    IconButton(
                                      tooltip: gs(context, 'Supprimer',
                                          'Delete', 'Futa'),
                                      icon: const Icon(Icons.delete_outline,
                                          size: 18),
                                      onPressed: _busy
                                          ? null
                                          : () => _run(() async {
                                                await gtmDb
                                                    .from('gtm_posts')
                                                    .delete()
                                                    .eq('id', post['id']);
                                              }, shopId: id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        add: gs(context, 'Générer avec SONA IA',
                            'Generate with SONA AI', 'Tengeneza na SONA AI'),
                        onAdd: () => _generate(id),
                        onRefresh: () => _reload(shopId: id),
                      ),
                      // ── NOUVEAU : onglet Facturation
                      GtmInvoicePage(shopId: id, currency: currency),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// WIDGETS HELPER
// ═══════════════════════════════════════════════════════════════

class _AlertRow extends StatelessWidget {
  const _AlertRow(
      {required this.color, required this.icon, required this.text});
  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _SparkPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final range = (maxV - minV).abs();
    final stepX =
        values.length > 1 ? size.width / (values.length - 1) : size.width;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final y = range == 0
          ? size.height / 2
          : size.height - ((values[i] - minV) / range) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);

    final lastX = (values.length - 1) * stepX;
    final lastY = range == 0
        ? size.height / 2
        : size.height - ((values.last - minV) / range) * size.height;
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(lastX, lastY), 2.5, dot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Bottom sheet détail client avec historique des commandes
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
      builder: (_, scrollCtrl) => async.when(
        loading: () =>
            const Center(child: CircularProgressIndicator(color: gtmIris)),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text(gtmError(context, e))),
        ),
        data: (customer) {
          if (customer == null) {
            return Center(
              child: Text(gs(context, 'Client introuvable',
                  'Customer not found', 'Mteja hapatikani')),
            );
          }
          final orders = List<Map<String, dynamic>>.from(
            (customer['gtm_orders'] as List? ?? const [])
                .map((e) => Map<String, dynamic>.from(e as Map)),
          );

          return ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(18),
            children: [
              Center(
                child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: gtmLine,
                        borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 14),
              Text('${customer['name'] ?? '—'}',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: gtmInk)),
              const SizedBox(height: 4),
              Text('${customer['phone'] ?? ''}',
                  style: const TextStyle(fontSize: 13, color: gtmSoft)),
              if ((customer['notes'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('${customer['notes']}',
                    style: const TextStyle(fontSize: 12.5, height: 1.5)),
              ],
              const SizedBox(height: 18),
              Text(
                gs(context, 'Historique (${orders.length})',
                    'History (${orders.length})', 'Historia (${orders.length})'),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: gtmInk),
              ),
              const SizedBox(height: 8),
              if (orders.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    gs(context, 'Aucune commande', 'No orders',
                        'Hakuna maagizo'),
                    style: const TextStyle(color: gtmSoft),
                  ),
                )
              else
                for (final o in orders)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.shopping_bag_outlined,
                        size: 18, color: gtmIris),
                    title: Text(
                      gtmMoney(o['total'], '${o['currency'] ?? 'USD'}'),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${o['status'] ?? '—'} · ${(o['created_at']?.toString() ?? '').substring(0, 10)}',
                      style: const TextStyle(fontSize: 11, color: gtmSoft),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
