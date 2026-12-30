// lib/presentation/thix_ia/go_to_market/gtm_core.dart
// NYIKA IA — Go to Market · Core (providers, helpers, forms, cart)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ═══════════════════════════════════════════════════════════════
// CONSTANTS
// ═══════════════════════════════════════════════════════════════
const gtmIris  = Color(0xFF6C4CF1);
const gtmInk   = Color(0xFF221B35);
const gtmSoft  = Color(0xFF766F8A);
const gtmBg    = Color(0xFFFBFAFF);
const gtmLine  = Color(0xFFEDEAF6);
const gtmMint  = Color(0xFF0FAF8F);
const gtmCoral = Color(0xFFFF6B6B);
const gtmAmber = Color(0xFFE8833A);

const gtmShopBase = 'https://depot-data-thix-central.github.io/SONA-S.I/#/shop/';

typedef Row_ = Map<String, dynamic>;

// ═══════════════════════════════════════════════════════════════
// HELPERS
// ═══════════════════════════════════════════════════════════════
String gs(BuildContext c, String fr, String en, String sw) {
  return switch (Localizations.localeOf(c).languageCode) {
    'fr' => fr,
    'sw' => sw,
    _ => en,
  };
}

String gtmMoney(Object? value, String currency) {
  final amount = value is num ? value : 0;
  return '${amount.toStringAsFixed(2)} $currency';
}

SupabaseClient get gtmDb => Supabase.instance.client;

/// Crée un client ou retourne le client existant
/// pour éviter les doublons (shop_id + phone).
Future<Row_> gtmCreateOrGetCustomer({
  required String shopId,
  required String name,
  required String phone,
  String? email,
  String? notes,
  bool marketingConsent = false,
}) async {
  final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');

  if (cleanPhone.isEmpty) {
    throw ArgumentError('Numéro de téléphone invalide.');
  }

  Future<Row_?> findExisting() async {
    final result = await gtmDb
        .from('gtm_customers')
        .select()
        .eq('shop_id', shopId)
        .eq('phone', cleanPhone)
        .maybeSingle();

    return result == null
        ? null
        : Map<String, dynamic>.from(result);
  }

  final existing = await findExisting();
  if (existing != null) return existing;

  final data = <String, dynamic>{
    'shop_id': shopId,
    'name': name.trim(),
    'phone': cleanPhone,
    'marketing_consent': marketingConsent,
  };

  if (email != null && email.trim().isNotEmpty) {
    data['email'] = email.trim();
  }

  if (notes != null) {
    data['notes'] = notes.trim();
  }

  try {
    final inserted = await gtmDb
        .from('gtm_customers')
        .insert(data)
        .select()
        .single();

    return Map<String, dynamic>.from(inserted);
  } on PostgrestException catch (e) {
    if (e.code == '23505') {
      final concurrent = await findExisting();
      if (concurrent != null) return concurrent;
    }
    rethrow;
  }
}


/// Toast unifié Go to Market (SnackBar flottant)
void gtmToast(BuildContext c, String msg, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white)),
      backgroundColor: error ? gtmCoral : gtmIris,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(14),
    ));
}

/// Message d'erreur lisible à partir d'une exception Supabase / Dart
String gtmError(BuildContext c, Object e) {
  if (e is PostgrestException) {
    return switch (e.code) {
      '23505' => gs(c, 'Cet élément existe déjà.', 'This item already exists.', 'Kipengele hiki tayari kipo.'),
      '23503' => gs(c, 'Référence introuvable.', 'Reference not found.', 'Kumbukumbu haipatikani.'),
      '42501' => gs(c, 'Accès refusé.', 'Access denied.', 'Ufikiaji umekataliwa.'),
      '42P01' => gs(c, 'Table introuvable (migration manquante).', 'Table missing (missing migration).', 'Jedwali halipatikani.'),
      _ => e.message,
    };
  }
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
  return e.toString();
}

/// Construit une URL WhatsApp pour envoyer un panier à la boutique
Uri gtmWhatsAppOrderUrl({
  required String phone,
  required String shopName,
  required Map<String, int> cart,
  required List<Row_> products,
  String? currency,
}) {
  final lines = <String>[];
  double total = 0;
  for (final e in cart.entries) {
    final product = products.firstWhere(
      (p) => p['id'] == e.key,
      orElse: () => const {},
    );
    final name = product['name']?.toString() ?? e.key;
    final price = (product['price'] as num?)?.toDouble() ?? 0;
    total += price * e.value;
    lines.add('• $name × ${e.value}');
  }
  final curr = currency ?? 'USD';
  final message =
      'Bonjour $shopName,\n\nJe souhaite commander :\n${lines.join('\n')}\n\nTotal : ${total.toStringAsFixed(2)} $curr';
  final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
  return Uri.parse('https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}');
}

/// WhatsApp simple : envoyer un message à un numéro
Uri gtmWhatsAppSimple(String phone, String message) {
  final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
  return Uri.parse('https://wa.me/$clean?text=${Uri.encodeComponent(message)}');
}

/// Lien de partage d'une boutique publique
String gtmShopShareUrl(String slug, {String? src}) {
  final s = (src ?? 'direct');
  return '$gtmShopBase$slug?src=$s';
}

// ═══════════════════════════════════════════════════════════════
// IMAGE UPLOAD (Supabase Storage)
// ═══════════════════════════════════════════════════════════════
Future<String?> gtmPickAndUploadImage({
  required String bucket,
  required String folder,
  ImageSource source = ImageSource.gallery,
  int maxWidth = 1200,
  int quality = 85,
}) async {
  final picker = ImagePicker();
  final file = await picker.pickImage(
    source: source,
    imageQuality: quality,
    maxWidth: maxWidth.toDouble(),
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final ext = file.name.split('.').last.toLowerCase();
  final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await gtmDb.storage.from(bucket).uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: 'image/$ext', upsert: true),
      );
  return gtmDb.storage.from(bucket).getPublicUrl(path);
}

// ═══════════════════════════════════════════════════════════════
// FIELD TYPES + FORM MODEL
// ═══════════════════════════════════════════════════════════════
enum GtmFieldType { text, email, phone, url, date, number, image }

class GtmField {
  const GtmField(
    this.key,
    this.label, {
    this.initial = '',
    this.type,               // TextInputType (clavier)
    this.fieldType = GtmFieldType.text,
    this.lines = 1,
    this.required = true,
    this.options,            // dropdown si non null
    this.uploadBucket,       // pour fieldType == image
    this.uploadFolder,
  });

  final String key;
  final String label;
  final String initial;
  final TextInputType? type;
  final GtmFieldType fieldType;
  final int lines;
  final bool required;
  final Map<String, String>? options;
  final String? uploadBucket;
  final String? uploadFolder;
}

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · BOUTIQUES
// ═══════════════════════════════════════════════════════════════

/// Multi-boutiques : liste des boutiques du propriétaire connecté.
final gtmShopsProvider = FutureProvider.autoDispose<List<Row_>>((ref) async {
  final uid = gtmDb.auth.currentUser?.id;
  if (uid == null) throw StateError('auth');

  final result = await gtmDb
      .from('gtm_shops')
      .select()
      .eq('owner_id', uid)
      .order('created_at', ascending: false);

  return List<Row_>.from(result);
});

/// Boutique unique (compat) — première boutique du propriétaire.
final gtmShopProvider = FutureProvider.autoDispose<Row_?>((ref) async {
  final uid = gtmDb.auth.currentUser?.id;
  if (uid == null) throw StateError('auth');

  final result = await gtmDb
      .from('gtm_shops')
      .select()
      .eq('owner_id', uid)
      .maybeSingle();

  return result == null ? null : Map<String, dynamic>.from(result);
});

/// Boutique publique par slug (sans auth).
final gtmPublicShopProvider =
    FutureProvider.autoDispose.family<Row_?, String>((ref, slug) async {
  final result = await gtmDb
      .from('gtm_shops')
      .select()
      .eq('slug', slug)
      .maybeSingle();
  return result == null ? null : Map<String, dynamic>.from(result);
});

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · PRODUITS
// ═══════════════════════════════════════════════════════════════

final gtmProductsProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_products')
      .select()
      .eq('shop_id', shop)
      .order('created_at', ascending: false);
  return List<Row_>.from(result);
});

/// Produits publics (actifs uniquement) — sans auth
final gtmPublicProductsProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shopId) async {
  final result = await gtmDb
      .from('gtm_products')
      .select()
      .eq('shop_id', shopId)
      .eq('active', true)
      .order('created_at', ascending: false);
  return List<Row_>.from(result);
});

/// Catégories de produits
final gtmProductCategoriesProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_product_categories')
      .select()
      .eq('shop_id', shop)
      .order('name');
  return List<Row_>.from(result);
});

/// Produits en rupture / stock faible (< 5)
final gtmLowStockProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_products')
      .select()
      .eq('shop_id', shop)
      .eq('active', true)
      .lt('stock', 5)
      .order('stock');
  return List<Row_>.from(result);
});

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · COMMANDES
// ═══════════════════════════════════════════════════════════════

final gtmOrdersProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_orders')
      .select('*, gtm_customers(name, phone)')
      .eq('shop_id', shop)
      .order('created_at', ascending: false)
      .limit(100);
  return List<Row_>.from(result);
});

/// Suivi public d'une commande par code
final gtmOrderTrackProvider =
    FutureProvider.autoDispose.family<Row_?, (String shopId, String code)>((ref, args) async {
  final (shopId, code) = args;
  final result = await gtmDb
      .from('gtm_orders')
      .select('*, gtm_customers(name, phone)')
      .eq('shop_id', shopId)
      .eq('track_code', code)
      .maybeSingle();
  return result == null ? null : Map<String, dynamic>.from(result);
});

/// Panier abandonné : commandes pending depuis > 2h
final gtmAbandonedCartsProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final limit = DateTime.now().subtract(const Duration(hours: 2)).toIso8601String();
  final result = await gtmDb
      .from('gtm_orders')
      .select('*, gtm_customers(name, phone)')
      .eq('shop_id', shop)
      .eq('status', 'pending')
      .lt('created_at', limit)
      .order('created_at', ascending: false);
  return List<Row_>.from(result);
});

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · CLIENTS
// ═══════════════════════════════════════════════════════════════

final gtmCustomersProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_customers')
      .select('*, gtm_orders(created_at, status)')
      .eq('shop_id', shop)
      .order('created_at', ascending: false)
      .limit(200);
  return List<Row_>.from(result);
});

/// Détail complet d'un client + toutes ses commandes
final gtmCustomerDetailProvider =
    FutureProvider.autoDispose.family<Row_?, (String shop, String id)>((ref, args) async {
  final (shop, id) = args;
  final result = await gtmDb
      .from('gtm_customers')
      .select('*, gtm_orders(*)')
      .eq('shop_id', shop)
      .eq('id', id)
      .maybeSingle();
  return result == null ? null : Map<String, dynamic>.from(result);
});

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · MARKETING
// ═══════════════════════════════════════════════════════════════

final gtmPostsProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final result = await gtmDb
      .from('gtm_posts')
      .select()
      .eq('shop_id', shop)
      .order('created_at', ascending: false)
      .limit(50);
  return List<Row_>.from(result);
});

/// Posts programmés dans le futur
final gtmPostsUpcomingProvider =
    FutureProvider.autoDispose.family<List<Row_>, String>((ref, shop) async {
  final now = DateTime.now().toIso8601String();
  final result = await gtmDb
      .from('gtm_posts')
      .select()
      .eq('shop_id', shop)
      .gte('scheduled_at', now)
      .order('scheduled_at');
  return List<Row_>.from(result);
});

// ═══════════════════════════════════════════════════════════════
// PROVIDERS · STATISTIQUES
// ═══════════════════════════════════════════════════════════════

final gtmStatsProvider =
    FutureProvider.autoDispose.family<Row_, String>((ref, shop) async {
  final result = await gtmDb.rpc('gtm_stats', params: {'p_shop': shop});
  if (result is Map) return Map<String, dynamic>.from(result);
  throw const FormatException(
    'La fonction gtm_stats doit retourner un objet JSON.',
  );
});

/// Série de chiffre d'affaires jour par jour (30 derniers jours par défaut)
final gtmRevenueSeriesProvider =
    FutureProvider.autoDispose.family<List<(DateTime, double)>, (String shop, int days)>(
        (ref, args) async {
  final (shop, days) = args;
  final since = DateTime.now()
      .subtract(Duration(days: days))
      .toIso8601String();

  final result = await gtmDb
      .from('gtm_orders')
      .select('created_at, total, status')
      .eq('shop_id', shop)
      .inFilter('status', ['paid', 'shipped', 'delivered'])
      .gte('created_at', since)
      .order('created_at');

  final rows = List<Map<String, dynamic>>.from(result);
  final byDay = <String, double>{};
  for (final r in rows) {
    final day = (r['created_at'] as String).substring(0, 10);
    byDay[day] = (byDay[day] ?? 0) + ((r['total'] as num?)?.toDouble() ?? 0);
  }
  return byDay.entries
      .map((e) => (DateTime.parse(e.key), e.value))
      .toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
});

// ═══════════════════════════════════════════════════════════════
// PANIER (local, non persisté)
// ═══════════════════════════════════════════════════════════════

class GtmCartNotifier extends StateNotifier<Map<String, int>> {
  GtmCartNotifier() : super({});

  void add(String productId, [int qty = 1]) {
    state = {...state, productId: (state[productId] ?? 0) + qty};
  }

  void remove(String productId) {
    final next = Map<String, int>.from(state)..remove(productId);
    state = next;
  }

  void setQty(String productId, int qty) {
    if (qty <= 0) return remove(productId);
    state = {...state, productId: qty};
  }

  void clear() => state = {};

  int get count => state.values.fold(0, (s, v) => s + v);
}

final gtmCartProvider =
    StateNotifierProvider<GtmCartNotifier, Map<String, int>>(
  (_) => GtmCartNotifier(),
);

/// Nombre total d'articles dans le panier (pour badge)
final gtmCartCountProvider = Provider<int>((ref) {
  final cart = ref.watch(gtmCartProvider);
  return cart.values.fold(0, (s, v) => s + v);
});

/// Total du panier à partir de la liste des produits
double gtmCartTotal(Map<String, int> cart, List<Row_> products) {
  double total = 0;
  for (final e in cart.entries) {
    final product = products.firstWhere(
      (p) => p['id'] == e.key,
      orElse: () => const {},
    );
    final price = (product['price'] as num?)?.toDouble() ?? 0;
    total += price * e.value;
  }
  return total;
}

// ═══════════════════════════════════════════════════════════════
// FORMULAIRE · BOTTOM SHEET
// ═══════════════════════════════════════════════════════════════
Future<Map<String, String>?> gtmForm(
  BuildContext context,
  String title,
  List<GtmField> fields, {
  String confirmLabel = 'Valider',
}) {
  return showModalBottomSheet<Map<String, String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _FormSheet(title, fields, confirmLabel: confirmLabel),
  );
}

class _FormSheet extends StatefulWidget {
  const _FormSheet(this.title, this.fields, {this.confirmLabel = 'Valider'});
  final String title;
  final List<GtmField> fields;
  final String confirmLabel;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  bool _uploading = false;

  late final Map<String, String> _values = {
    for (final f in widget.fields) f.key: f.initial,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: gtmLine,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: gtmInk,
                ),
              ),
              const SizedBox(height: 8),
              for (final field in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _buildField(field),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: gtmIris,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _uploading ? null : _submit,
                child: _uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        gs(context, widget.confirmLabel, 'Confirm', 'Thibitisha'),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(GtmField field) {
    if (field.fieldType == GtmFieldType.image) {
      return _buildImageField(field);
    }
    if (field.fieldType == GtmFieldType.date) {
      return _buildDateField(field);
    }
    if (field.options != null) {
      return _buildDropdownField(field);
    }
    return _buildTextField(field);
  }

  Widget _buildDropdownField(GtmField field) {
    final options = field.options!;
    final selectedValue =
        options.containsKey(_values[field.key]) ? _values[field.key] : null;

    return DropdownButtonFormField<String>(
      value: selectedValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: field.label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      items: [
        for (final option in options.entries)
          DropdownMenuItem<String>(
            value: option.key,
            child: Text(option.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      validator: (value) {
        if (field.required && (value == null || value.isEmpty)) {
          return gs(context, 'Veuillez sélectionner une option.',
              'Please select an option.', 'Tafadhali chagua chaguo.');
        }
        return null;
      },
      onChanged: (value) {
        if (value == null) return;
        setState(() => _values[field.key] = value);
      },
    );
  }

  Widget _buildTextField(GtmField field) {
    return TextFormField(
      initialValue: field.initial,
      keyboardType: field.type ?? _keyboardFor(field.fieldType),
      maxLines: field.lines < 1 ? 1 : field.lines,
      textCapitalization: field.fieldType == GtmFieldType.email ||
              field.fieldType == GtmFieldType.url
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      inputFormatters: field.fieldType == GtmFieldType.phone
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s\-()]'))]
          : null,
      decoration: InputDecoration(
        labelText: field.required ? '${field.label} *' : field.label,
        border: const OutlineInputBorder(),
        alignLabelWithHint: field.lines > 1,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      onChanged: (value) => _values[field.key] = value.trim(),
      validator: (value) {
        final v = (value ?? '').trim();
        if (field.required && v.isEmpty) {
          return gs(context, 'Ce champ est obligatoire.',
              'This field is required.', 'Sehemu hii inahitajika.');
        }
        if (v.isEmpty) return null;
        switch (field.fieldType) {
          case GtmFieldType.email:
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
              return gs(context, 'Email invalide.', 'Invalid email.', 'Barua pepe si sahihi.');
            }
            break;
          case GtmFieldType.url:
            if (!RegExp(r'^https?://').hasMatch(v)) {
              return gs(context, 'URL invalide (http/https).', 'Invalid URL.', 'URL si sahihi.');
            }
            break;
          case GtmFieldType.phone:
            if (!RegExp(r'^[+0-9\s\-()]{6,}$').hasMatch(v)) {
              return gs(context, 'Téléphone invalide.', 'Invalid phone.', 'Simu si sahihi.');
            }
            break;
          case GtmFieldType.number:
            if (double.tryParse(v) == null) {
              return gs(context, 'Nombre invalide.', 'Invalid number.', 'Nambari si sahihi.');
            }
            break;
          default:
            break;
        }
        return null;
      },
    );
  }

  TextInputType _keyboardFor(GtmFieldType t) {
    return switch (t) {
      GtmFieldType.email => TextInputType.emailAddress,
      GtmFieldType.phone => TextInputType.phone,
      GtmFieldType.url => TextInputType.url,
      GtmFieldType.number => const TextInputType.numberWithOptions(decimal: true),
      _ => TextInputType.text,
    };
  }

  Widget _buildDateField(GtmField field) {
    final raw = _values[field.key];
    final rawSafe = raw ?? ''; final date = rawSafe.isEmpty ? null : DateTime.tryParse(rawSafe);

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(() => _values[field.key] = picked.toIso8601String());
        }
      },
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: field.required ? '${field.label} *' : field.label,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
        ),
        child: Text(
          date == null
              ? gs(context, 'Sélectionner une date', 'Select a date', 'Chagua tarehe')
              : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
          style: TextStyle(
            color: date == null ? gtmSoft : gtmInk,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildImageField(GtmField field) {
    final url = _values[field.key] ?? '';
    final has = url.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          field.required ? '${field.label} *' : field.label,
          style: const TextStyle(fontSize: 12, color: gtmSoft, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        if (has)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              url,
              height: 120,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 80,
                color: gtmLine,
                alignment: Alignment.center,
                child: const Icon(Icons.broken_image_outlined, color: gtmSoft),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _uploading
                    ? null
                    : () async {
                        if (field.uploadBucket == null || field.uploadFolder == null) {
                          gtmToast(context, 'Configuration upload manquante', error: true);
                          return;
                        }
                        setState(() => _uploading = true);
                        try {
                          final u = await gtmPickAndUploadImage(
                            bucket: field.uploadBucket!,
                            folder: field.uploadFolder!,
                          );
                          if (u != null) setState(() => _values[field.key] = u);
                        } catch (e) {
                          if (mounted) {
                            gtmToast(context, gtmError(context, e), error: true);
                          }
                        } finally {
                          if (mounted) setState(() => _uploading = false);
                        }
                      },
                icon: const Icon(Icons.upload_rounded, size: 16),
                label: Text(has
                    ? gs(context, 'Remplacer', 'Replace', 'Badilisha')
                    : gs(context, 'Choisir une image', 'Choose an image', 'Chagua picha')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: gtmIris,
                  side: const BorderSide(color: gtmIris),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (has) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: gs(context, 'Supprimer', 'Remove', 'Ondoa'),
                icon: const Icon(Icons.delete_outline_rounded, color: gtmCoral),
                onPressed: () => setState(() => _values[field.key] = ''),
              ),
            ],
          ],
        ),
        if (field.required && !has)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              gs(context, 'Image obligatoire.', 'Image required.', 'Picha inahitajika.'),
              style: const TextStyle(color: gtmCoral, fontSize: 12),
            ),
          ),
      ],
    );
  }

  void _submit() {
    final form = _form.currentState;
    if (form == null || !form.validate()) return;
    // Validation manuelle des champs image (pas gérés par Form)
    for (final f in widget.fields) {
      if (f.fieldType == GtmFieldType.image &&
          f.required &&
          (_values[f.key] ?? '').isEmpty) {
        return;
      }
    }
    Navigator.of(context).pop(Map<String, String>.from(_values));
  }
}
