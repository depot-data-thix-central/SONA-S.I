import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const gtmIris = Color(0xFF6C4CF1);
const gtmInk = Color(0xFF221B35);
const gtmSoft = Color(0xFF766F8A);
const gtmBg = Color(0xFFFBFAFF);
const gtmShopBase = 'https://depot-data-thix-central.github.io/SONA-S.I/#/shop/';

typedef Row_ = Map<String, dynamic>;

String gs(BuildContext c, String fr, String en, String sw) =>
    switch (Localizations.localeOf(c).languageCode) { 'fr' => fr, 'sw' => sw, _ => en };

String gtmMoney(Object? v, String currency) => '${((v as num?) ?? 0).toStringAsFixed(2)} $currency';

SupabaseClient get gtmDb => Supabase.instance.client;

final gtmShopProvider = FutureProvider.autoDispose<Row_?>((ref) async {
  final uid = gtmDb.auth.currentUser?.id;
  if (uid == null) throw StateError('auth');
  return gtmDb.from('gtm_shops').select().eq('owner_id', uid).maybeSingle();
});

final gtmOrdersProvider = FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) =>
    gtmDb.from('gtm_orders').select('*, gtm_customers(name, phone)').eq('shop_id', shop).order('created_at', ascending: false).limit(100));

final gtmProductsProvider = FutureProvider.autoDispose.family<List<Row_>, String>(
    (ref, shop) => gtmDb.from('gtm_products').select().eq('shop_id', shop).order('created_at', ascending: false));

final gtmCustomersProvider = FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) =>
    gtmDb.from('gtm_customers').select('*, gtm_orders(created_at, status)').eq('shop_id', shop).order('created_at', ascending: false).limit(200));

final gtmPostsProvider = FutureProvider.autoDispose.family<List<Row_>, String>(
    (ref, shop) => gtmDb.from('gtm_posts').select().eq('shop_id', shop).order('created_at', ascending: false).limit(50));

final gtmStatsProvider = FutureProvider.autoDispose.family<Row_, String>(
    (ref, shop) async => Map<String, dynamic>.from(await gtmDb.rpc('gtm_stats', params: {'p_shop': shop}) as Map));

class GtmField {
  const GtmField(this.key, this.label, {this.initial = '', this.type, this.lines = 1, this.required = true, this.options});
  final String key, label, initial;
  final TextInputType? type;
  final int lines;
  final bool required;
  final Map<String, String>? options;
}

Future<Map<String, String>?> gtmForm(BuildContext context, String title, List<GtmField> fields) =>
    showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _FormSheet(title, fields),
    );

class _FormSheet extends StatefulWidget {
  const _FormSheet(this.title, this.fields);
  final String title;
  final List<GtmField> fields;
  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  late final _values = {for (final f in widget.fields) f.key: f.initial};

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: gtmInk)),
              for (final f in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: f.options != null
                      ? DropdownButtonFormField<String>(
                          value: _values[f.key],
                          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder()),
                          items: [for (final o in f.options!.entries) DropdownMenuItem(value: o.key, child: Text(o.value))],
                          onChanged: (v) => _values[f.key] = v!,
                        )
                      : TextFormField(
                          initialValue: f.initial,
                          keyboardType: f.type,
                          maxLines: f.lines,
                          decoration: InputDecoration(labelText: f.label, border: const OutlineInputBorder()),
                          onChanged: (v) => _values[f.key] = v.trim(),
                          validator: (v) => f.required && (v ?? '').trim().isEmpty ? gs(context, 'Obligatoire', 'Required', 'Inahitajika') : null,
                        ),
                ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: gtmIris),
                onPressed: () {
                  if (_form.currentState!.validate()) Navigator.pop(context, _values);
                },
                child: Text(gs(context, 'Valider', 'Confirm', 'Thibitisha')),
              ),
            ]),
          ),
        ),
      );
}
