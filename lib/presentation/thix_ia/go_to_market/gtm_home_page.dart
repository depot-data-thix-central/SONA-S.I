import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gtm_core.dart';

class GtmHomePage extends ConsumerStatefulWidget {
  const GtmHomePage({super.key});
  @override
  ConsumerState<GtmHomePage> createState() => _GtmState();
}

class _GtmState extends ConsumerState<GtmHomePage> {
  bool _busy = false;

  void _say(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }

  void _reload() {
    ref.invalidate(gtmShopProvider);
    ref.invalidate(gtmOrdersProvider);
    ref.invalidate(gtmProductsProvider);
    ref.invalidate(gtmCustomersProvider);
    ref.invalidate(gtmPostsProvider);
    ref.invalidate(gtmStatsProvider);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final failed = gs(context, 'Action impossible', 'Action failed', 'Imeshindikana');
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) _reload();
    } catch (e) {
      _say('$failed : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _wa(String phone, String text) => launchUrl(
      Uri.parse('https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication);

  Future<void> _shop(Row_? shop) async {
    final v = await gtmForm(context, gs(context, 'Ma boutique', 'My shop', 'Duka langu'), [
      GtmField('name', gs(context, 'Nom', 'Name', 'Jina'), initial: shop?['name'] ?? ''),
      GtmField('slug', gs(context, 'Adresse (a-z, 0-9, -)', 'Address (a-z, 0-9, -)', 'Anwani (a-z, 0-9, -)'), initial: shop?['slug'] ?? ''),
      GtmField('whatsapp', 'WhatsApp (+243…)', initial: shop?['whatsapp'] ?? '', type: TextInputType.phone, required: false),
      GtmField('currency', gs(context, 'Devise', 'Currency', 'Sarafu'), initial: shop?['currency'] ?? 'USD', options: const {'USD': 'USD', 'CDF': 'CDF'}),
    ]);
    if (v == null) return;
    final data = {...v, 'slug': v['slug']!.toLowerCase()};
    await _run(() => shop == null ? gtmDb.from('gtm_shops').insert(data) : gtmDb.from('gtm_shops').update(data).eq('id', shop['id']));
  }

  Future<void> _product(String shop, Row_? p) async {
    final v = await gtmForm(context, gs(context, 'Produit', 'Product', 'Bidhaa'), [
      GtmField('name', gs(context, 'Nom', 'Name', 'Jina'), initial: p?['name'] ?? ''),
      GtmField('description', 'Description', initial: p?['description'] ?? '', lines: 3, required: false),
      GtmField('price', gs(context, 'Prix', 'Price', 'Bei'), initial: '${p?['price'] ?? ''}', type: TextInputType.number),
      GtmField('stock', gs(context, 'Stock (vide = illimité)', 'Stock (empty = unlimited)', 'Hisa (tupu = bila kikomo)'), initial: '${p?['stock'] ?? ''}', type: TextInputType.number, required: false),
      GtmField('active', gs(context, 'Visible', 'Visible', 'Inaonekana'), initial: '${p?['active'] ?? true}',
          options: {'true': gs(context, 'Oui', 'Yes', 'Ndiyo'), 'false': gs(context, 'Non', 'No', 'Hapana')}),
    ]);
    if (v == null || !mounted) return;
    final price = double.tryParse(v['price']!.replaceAll(',', '.'));
    final stock = v['stock']!.isEmpty ? null : int.tryParse(v['stock']!);
    if (price == null || price <= 0 || (v['stock']!.isNotEmpty && (stock == null || stock < 0))) {
      _say(gs(context, 'Prix ou stock invalide', 'Invalid price or stock', 'Bei au hisa si sahihi'));
      return;
    }
    final data = {'shop_id': shop, 'name': v['name'], 'description': v['description'], 'price': price, 'stock': stock, 'active': v['active'] == 'true'};
    await _run(() => p == null ? gtmDb.from('gtm_products').insert(data) : gtmDb.from('gtm_products').update(data).eq('id', p['id']));
  }

  Future<void> _customer(String shop, Row_? c) async {
    final v = await gtmForm(context, gs(context, 'Client', 'Customer', 'Mteja'), [
      GtmField('name', gs(context, 'Nom', 'Name', 'Jina'), initial: c?['name'] ?? ''),
      GtmField('phone', gs(context, 'Téléphone avec indicatif', 'Phone with country code', 'Simu na msimbo wa nchi'), initial: c?['phone'] ?? '', type: TextInputType.phone),
      GtmField('notes', 'Notes', initial: c?['notes'] ?? '', lines: 3, required: false),
      GtmField('marketing_consent', gs(context, 'Accepte les offres', 'Accepts offers', 'Anakubali ofa'), initial: '${c?['marketing_consent'] ?? false}',
          options: {'false': gs(context, 'Non', 'No', 'Hapana'), 'true': gs(context, 'Oui', 'Yes', 'Ndiyo')}),
    ]);
    if (v == null) return;
    final data = {
      'shop_id': shop,
      'name': v['name'],
      'phone': v['phone']!.replaceAll(RegExp(r'[^0-9]'), ''),
      'notes': v['notes'],
      'marketing_consent': v['marketing_consent'] == 'true',
    };
    await _run(() => c == null ? gtmDb.from('gtm_customers').insert(data) : gtmDb.from('gtm_customers').update(data).eq('id', c['id']));
  }

  Future<void> _generate(String shop) async {
    final v = await gtmForm(context, 'SONA IA', [
      GtmField('kind', 'Type', initial: 'post', options: {'post': 'Post', 'plan': gs(context, 'Plan 30 jours', '30-day plan', 'Mpango wa siku 30')}),
      GtmField('platform', gs(context, 'Réseau', 'Network', 'Mtandao'), initial: 'WhatsApp',
          options: const {'WhatsApp': 'WhatsApp', 'Facebook': 'Facebook', 'Instagram': 'Instagram', 'TikTok': 'TikTok'}),
      GtmField('lang', gs(context, 'Langue', 'Language', 'Lugha'), initial: 'français',
          options: const {'français': 'Français', 'English': 'English', 'Kiswahili': 'Kiswahili'}),
      GtmField('topic', gs(context, 'Sujet ou objectif', 'Topic or goal', 'Mada au lengo'), lines: 3),
    ]);
    if (v == null) return;
    await _run(() => gtmDb.functions.invoke('gtm-generate', body: {...v, 'shop_id': shop}));
  }

  Widget _card(Widget child) => Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFEDEAF6))),
        child: child,
      );

  Widget _list(AsyncValue<List<Row_>> data, Widget Function(Row_) item, {String? add, VoidCallback? onAdd}) => data.when(
        loading: () => const Center(child: CircularProgressIndicator(color: gtmIris)),
        error: (e, _) => Center(child: TextButton(onPressed: _reload, child: Text('$e'))),
        data: (rows) => RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(padding: const EdgeInsets.all(12), children: [
            if (add != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: gtmIris),
                  onPressed: _busy ? null : onAdd,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(add),
                ),
              ),
            if (rows.isEmpty)
              Padding(padding: const EdgeInsets.all(32), child: Text(gs(context, 'Rien pour le moment', 'Nothing yet', 'Hakuna bado'), textAlign: TextAlign.center)),
            for (final r in rows) item(r),
          ]),
        ),
      );

  Widget _order(Row_ o) {
    final customer = o['gtm_customers'] as Map?;
    final status = o['status'] as String;
    final labels = {
      'received': gs(context, 'Reçue', 'Received', 'Imepokelewa'),
      'confirmed': gs(context, 'Confirmée', 'Confirmed', 'Imethibitishwa'),
      'delivered': gs(context, 'Livrée', 'Delivered', 'Imewasilishwa'),
      'cancelled': gs(context, 'Annulée', 'Cancelled', 'Imeghairiwa'),
    };
    final paid = o['paid'] == true;
    final actions = <String, String>{
      if (status == 'received') 'confirmed': gs(context, 'Confirmer', 'Confirm', 'Thibitisha'),
      if (status == 'confirmed') 'delivered': gs(context, 'Marquer livrée', 'Mark delivered', 'Weka imewasilishwa'),
      if (!paid && status != 'cancelled') 'paid': gs(context, 'Marquer payée', 'Mark paid', 'Weka imelipwa'),
      if (!paid && (status == 'received' || status == 'confirmed')) 'cancelled': gs(context, 'Annuler', 'Cancel', 'Ghairi'),
    };
    final items = (o['items'] as List).map((i) => '${i['qty']} × ${i['name']}').join(', ');
    return _card(ListTile(
      title: Text('${customer?['name'] ?? '—'} · ${gtmMoney(o['total'], o['currency'])}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      subtitle: Text('$items\n${labels[status]}${paid ? ' · ${gs(context, 'Payée', 'Paid', 'Imelipwa')}' : ''} · ${o['source']}${(o['note'] as String).isEmpty ? '' : '\n${o['note']}'}'),
      leading: customer == null
          ? null
          : IconButton(
              tooltip: 'WhatsApp',
              icon: const Icon(Icons.chat_outlined, size: 20, color: gtmIris),
              onPressed: () => _wa('${customer['phone']}', '${gs(context, 'Bonjour, à propos de votre commande', 'Hello, about your order', 'Habari, kuhusu agizo lako')} ${'${o['id']}'.substring(0, 8).toUpperCase()}'),
            ),
      trailing: actions.isEmpty
          ? null
          : PopupMenuButton<String>(
              enabled: !_busy,
              onSelected: (v) => _run(() => v == 'paid'
                  ? gtmDb.rpc('gtm_mark_paid', params: {'p_order': o['id']})
                  : gtmDb.rpc('gtm_set_status', params: {'p_order': o['id'], 'p_status': v})),
              itemBuilder: (_) => [for (final a in actions.entries) PopupMenuItem(value: a.key, child: Text(a.value))],
            ),
    ));
  }

  Widget _customerTile(String shop, Row_ c) {
    final orders = (c['gtm_orders'] as List).where((o) => o['status'] != 'cancelled').toList();
    final dates = orders.map((o) => DateTime.parse(o['created_at'] as String)).toList()..sort();
    final segment = dates.isNotEmpty && DateTime.now().difference(dates.last).inDays > 60
        ? gs(context, 'Inactif', 'Inactive', 'Hafanyi kazi')
        : orders.length >= 3
            ? gs(context, 'Fidèle', 'Loyal', 'Mwaminifu')
            : gs(context, 'Nouveau', 'New', 'Mpya');
    return _card(ListTile(
      title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${c['phone']} · $segment · ${orders.length} ${gs(context, 'commande(s)', 'order(s)', 'maagizo')}'),
      onTap: () => _customer(shop, c),
      trailing: c['marketing_consent'] == true
          ? IconButton(tooltip: 'WhatsApp', icon: const Icon(Icons.chat_outlined, color: gtmIris), onPressed: () => _wa('${c['phone']}', ''))
          : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(gtmShopProvider);
    return shopAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator(color: gtmIris))),
      error: (e, _) => Scaffold(appBar: AppBar(), body: Center(child: TextButton(onPressed: _reload, child: Text(gs(context, 'Connectez-vous puis réessayez', 'Sign in and retry', 'Ingia kisha ujaribu tena'))))),
      data: (shop) {
        if (shop == null) {
          return Scaffold(
            backgroundColor: gtmBg,
            appBar: AppBar(title: const Text('Go to Market'), backgroundColor: gtmBg),
            body: Center(
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gtmIris),
                onPressed: () => _shop(null),
                child: Text(gs(context, 'Créer ma boutique', 'Create my shop', 'Unda duka langu')),
              ),
            ),
          );
        }
        final id = shop['id'] as String;
        final currency = shop['currency'] as String;
        final link = '$gtmShopBase${shop['slug']}';
        final stats = ref.watch(gtmStatsProvider(id)).valueOrNull;
        final sources = Map<String, dynamic>.from((stats?['sources'] as Map?) ?? {});
        Widget kpi(String v, String label) => Expanded(
              child: Column(children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: gtmIris))),
                Text(label, style: const TextStyle(fontSize: 10.5, color: gtmSoft)),
              ]),
            );
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            backgroundColor: gtmBg,
            appBar: AppBar(
              backgroundColor: Colors.white,
              title: Text('${shop['name']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              actions: [
                PopupMenuButton<String>(
                  tooltip: gs(context, 'Partager la boutique', 'Share shop', 'Shiriki duka'),
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onSelected: (src) {
                    final url = src == 'direct' ? link : '$link?src=$src';
                    Clipboard.setData(ClipboardData(text: url));
                    _say(gs(context, 'Lien copié', 'Link copied', 'Kiungo kimenakiliwa'));
                    Share.share(url);
                  },
                  itemBuilder: (_) => [
                    for (final s in ['direct', 'whatsapp', 'facebook', 'instagram', 'tiktok']) PopupMenuItem(value: s, child: Text(s)),
                  ],
                ),
                IconButton(icon: const Icon(Icons.settings_outlined, size: 20), onPressed: () => _shop(shop)),
              ],
              bottom: TabBar(isScrollable: true, labelColor: gtmIris, indicatorColor: gtmIris, tabs: [
                Tab(text: gs(context, 'Commandes', 'Orders', 'Maagizo')),
                Tab(text: gs(context, 'Produits', 'Products', 'Bidhaa')),
                Tab(text: gs(context, 'Clients', 'Customers', 'Wateja')),
                Tab(text: gs(context, 'Contenus', 'Content', 'Maudhui')),
              ]),
            ),
            body: Column(children: [
              if (_busy) const LinearProgressIndicator(minHeight: 2, color: gtmIris),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Row(children: [
                  kpi(gtmMoney(stats?['revenue'], currency), gs(context, 'Encaissé', 'Collected', 'Mapato')),
                  kpi('${stats?['orders'] ?? 0}', gs(context, 'Commandes', 'Orders', 'Maagizo')),
                  kpi('${stats?['pending'] ?? 0}', gs(context, 'À traiter', 'Pending', 'Zinasubiri')),
                  kpi('${stats?['customers'] ?? 0}', gs(context, 'Clients', 'Customers', 'Wateja')),
                ]),
              ),
              if (sources.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(sources.entries.map((e) => '${e.key} : ${gtmMoney(e.value, currency)}').join('  ·  '), style: const TextStyle(fontSize: 11, color: gtmSoft)),
                ),
              Expanded(
                child: TabBarView(children: [
                  _list(ref.watch(gtmOrdersProvider(id)), _order),
                  _list(
                    ref.watch(gtmProductsProvider(id)),
                    (p) => _card(ListTile(
                      title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${gtmMoney(p['price'], currency)} · ${p['stock'] == null ? '∞' : p['stock']} ${p['active'] == true ? '' : '· ${gs(context, 'Masqué', 'Hidden', 'Imefichwa')}'}'),
                      trailing: const Icon(Icons.edit_outlined, size: 18),
                      onTap: () => _product(id, p),
                    )),
                    add: gs(context, 'Ajouter un produit', 'Add product', 'Ongeza bidhaa'),
                    onAdd: () => _product(id, null),
                  ),
                  _list(ref.watch(gtmCustomersProvider(id)), (c) => _customerTile(id, c),
                      add: gs(context, 'Ajouter un client', 'Add customer', 'Ongeza mteja'), onAdd: () => _customer(id, null)),
                  _list(
                    ref.watch(gtmPostsProvider(id)),
                    (p) => _card(Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${p['platform']} · ${p['kind']}', style: const TextStyle(fontSize: 11, color: gtmIris, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        SelectableText('${p['content']}', style: const TextStyle(fontSize: 13, height: 1.45)),
                        Row(children: [
                          IconButton(icon: const Icon(Icons.share_outlined, size: 18), onPressed: () => Share.share('${p['content']}\n\n$link')),
                          IconButton(icon: const Icon(Icons.delete_outline, size: 18), onPressed: () => _run(() => gtmDb.from('gtm_posts').delete().eq('id', p['id']))),
                        ]),
                      ]),
                    )),
                    add: gs(context, 'Générer avec SONA IA', 'Generate with SONA AI', 'Tengeneza na SONA AI'),
                    onAdd: () => _generate(id),
                  ),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}
