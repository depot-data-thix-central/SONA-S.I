import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'gtm_core.dart';

class GtmPublicShopPage extends StatefulWidget {
  const GtmPublicShopPage({super.key, required this.slug, this.source = 'direct'});
  final String slug, source;
  @override
  State<GtmPublicShopPage> createState() => _ShopState();
}

class _ShopState extends State<GtmPublicShopPage> {
  late Future<dynamic> _catalog = gtmDb.rpc('gtm_catalog', params: {'p_slug': widget.slug}).then((v) => v);
  final _qty = <String, int>{};
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _consent = false, _busy = false;
  String? _reference;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  void _say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _send() async {
    if (_name.text.trim().length < 2 || _phone.text.replaceAll(RegExp(r'[^0-9]'), '').length < 9 || _qty.isEmpty) {
      _say(gs(context, 'Choisissez un produit et saisissez nom et téléphone', 'Pick a product and enter name and phone', 'Chagua bidhaa na uandike jina na simu'));
      return;
    }
    final failed = gs(context, 'Commande impossible. Réessayez.', 'Order failed. Try again.', 'Agizo limeshindikana. Jaribu tena.');
    setState(() => _busy = true);
    try {
      final ref = await gtmDb.rpc('gtm_order', params: {
        'p_slug': widget.slug,
        'p_name': _name.text.trim(),
        'p_phone': _phone.text,
        'p_items': [for (final e in _qty.entries) {'id': e.key, 'qty': e.value}],
        'p_consent': _consent,
        'p_source': widget.source,
        'p_note': _note.text,
      });
      if (mounted) setState(() => _reference = '$ref');
    } catch (_) {
      if (mounted) _say(failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _dec(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder(), filled: true, fillColor: Colors.white);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _catalog,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Scaffold(body: Center(child: CircularProgressIndicator(color: gtmIris)));
          }
          if (snap.data == null) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => setState(() => _catalog = gtmDb.rpc('gtm_catalog', params: {'p_slug': widget.slug}).then((v) => v)),
                  child: Text(gs(context, 'Boutique indisponible. Réessayer', 'Shop unavailable. Retry', 'Duka halipatikani. Jaribu tena')),
                ),
              ),
            );
          }
          final shop = Map<String, dynamic>.from(snap.data as Map);
          final currency = shop['currency'] as String;
          final products = shop['products'] as List;
          final total = products.fold<double>(0, (s, p) => s + (p['price'] as num) * (_qty[p['id']] ?? 0));
          final whatsapp = '${shop['whatsapp']}'.replaceAll(RegExp(r'[^0-9]'), '');
          return Scaffold(
            backgroundColor: gtmBg,
            appBar: AppBar(title: Text('${shop['name']}'), backgroundColor: Colors.white),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _reference != null
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.check_circle_outline, size: 48, color: gtmIris),
                        Text('${gs(context, 'Commande reçue', 'Order received', 'Agizo limepokelewa')} : $_reference'),
                        if (whatsapp.isNotEmpty)
                          TextButton(
                            onPressed: () => launchUrl(Uri.parse('https://wa.me/$whatsapp?text=${Uri.encodeComponent('${gs(context, 'Commande', 'Order', 'Agizo')} $_reference')}'), mode: LaunchMode.externalApplication),
                            child: const Text('WhatsApp'),
                          ),
                      ])
                    : ListView(padding: const EdgeInsets.all(14), children: [
                        for (final p in products)
                          Card(
                            elevation: 0,
                            color: Colors.white,
                            child: ListTile(
                              title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text('${gtmMoney(p['price'], currency)}\n${p['description']}'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () => setState(() {
                                    final n = (_qty[p['id']] ?? 0) - 1;
                                    n <= 0 ? _qty.remove(p['id']) : _qty[p['id']] = n;
                                  }),
                                ),
                                Text('${_qty[p['id']] ?? 0}'),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline, color: gtmIris),
                                  onPressed: () => setState(() => _qty[p['id']] = ((_qty[p['id']] ?? 0) + 1).clamp(1, 99).toInt()),
                                ),
                              ]),
                            ),
                          ),
                        const SizedBox(height: 10),
                        TextField(controller: _name, decoration: _dec(gs(context, 'Votre nom', 'Your name', 'Jina lako'))),
                        const SizedBox(height: 8),
                        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: _dec(gs(context, 'Téléphone (+243…)', 'Phone (+243…)', 'Simu (+243…)'))),
                        const SizedBox(height: 8),
                        TextField(controller: _note, maxLength: 300, decoration: _dec(gs(context, 'Adresse ou note', 'Address or note', 'Anwani au maelezo'))),
                        CheckboxListTile(
                          value: _consent,
                          onChanged: (v) => setState(() => _consent = v ?? false),
                          title: Text(gs(context, 'J’accepte de recevoir des offres', 'I agree to receive offers', 'Nakubali kupokea ofa'), style: const TextStyle(fontSize: 12.5)),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: gtmIris),
                          onPressed: _busy ? null : _send,
                          child: Text('${gs(context, 'Commander', 'Order', 'Agiza')} · ${gtmMoney(total, currency)}'),
                        ),
                        Text(gs(context, 'Vos coordonnées sont transmises au vendeur pour traiter la commande.', 'Your details are sent to the seller to process the order.', 'Taarifa zako hutumwa kwa muuzaji kushughulikia agizo.'), style: const TextStyle(fontSize: 11, color: gtmSoft)),
                      ]),
              ),
            ),
          );
        },
      );
}
