// THIX PORTFOLIO BUSINESS — « Mes sites », design Iris (FR / EN / SW).
// Fichier : lib/presentation/thix_portfolio/pages/my_businesses_page.dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../data/business_repository.dart';
import '../models/business_bundle.dart';

const _bg = Color(0xFFFBFAFF);
const _ink = Color(0xFF221B35);
const _soft = Color(0xFF766F8A);
const _line = Color(0xFFEDEAF6);
const _iris = Color(0xFF6C4CF1);
const _danger = Color(0xFFD64545);

// Routes inchangées : le Studio en dépend.
const _routeCreate = '/business/create';
String _publicRoute(String thixId) => '/b/$thixId';
String _studioRoute(String id) => '/business/edit/$id';

String _s(BuildContext c, String fr, String en, String sw) =>
    switch (Localizations.localeOf(c).languageCode) { 'fr' => fr, 'sw' => sw, _ => en };

String _clean(String? v, [int max = 40]) {
  final s = (v ?? '').replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '').trim();
  return s.length > max ? s.substring(0, max) : s;
}

TextStyle _ts(double size, {Color c = _ink, FontWeight w = FontWeight.w400}) =>
    TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.35);

enum _Filter { all, published, draft, suspended }

enum _Sort { newest, oldest, alpha }

class MyBusinessesPage extends ConsumerStatefulWidget {
  const MyBusinessesPage({super.key});
  @override
  ConsumerState<MyBusinessesPage> createState() => _MyBusinessesPageState();
}

class _MyBusinessesPageState extends ConsumerState<MyBusinessesPage> {
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.newest;
  final _busy = <String>{};

  Future<void> _refresh() async {
    ref.invalidate(myBusinessesProvider);
    await ref.read(myBusinessesProvider.future);
  }

  Future<void> _go(String route) async {
    HapticFeedback.selectionClick();
    await context.push(route);
    if (mounted) ref.invalidate(myBusinessesProvider);
  }

  List<Business> _apply(List<Business> list) {
    final out = list
        .where((b) => switch (_filter) {
              _Filter.all => true,
              _Filter.published => b.status == BusinessStatus.published,
              _Filter.draft => b.status == BusinessStatus.draft,
              _Filter.suspended => b.status == BusinessStatus.suspended,
            })
        .toList();
    out.sort((a, b) => switch (_sort) {
          _Sort.newest => b.createdAt.compareTo(a.createdAt),
          _Sort.oldest => a.createdAt.compareTo(b.createdAt),
          _Sort.alpha => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        });
    return out;
  }

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: error ? _danger : _iris,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _act(Business b, Future<void> Function() action, String success) async {
    if (!_busy.add(b.id)) return;
    try {
      await action();
      if (!mounted) return;
      ref.invalidate(myBusinessesProvider);
      _message(success);
    } catch (_) {
      if (mounted) _message(_s(context, 'Action impossible. Réessayez.', 'Action failed. Try again.', 'Imeshindikana. Jaribu tena.'), error: true);
    } finally {
      _busy.remove(b.id);
    }
  }

  Future<bool> _confirm(String title, String body, String ok) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(title, style: _ts(16, w: FontWeight.w700)),
        content: Text(body, style: _ts(13, c: _soft)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(_s(dialog, 'Annuler', 'Cancel', 'Ghairi'))),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: FilledButton.styleFrom(backgroundColor: _iris),
            child: Text(ok),
          ),
        ],
      ),
    );
    return result == true && mounted;
  }

  Future<void> _togglePublish(Business b) async {
    final repo = ref.read(businessRepositoryProvider);
    final name = _clean(b.name);

    if (b.isPublished) {
      await _act(b, () async => repo.unpublish(b.id), _s(context, '« $name » est dépublié', '"$name" unpublished', '"$name" imeondolewa'));
      return;
    }

    final missing = [
      if (b.name.trim().isEmpty) _s(context, 'Nom', 'Name', 'Jina'),
      if ((b.description ?? '').trim().isEmpty) _s(context, 'Description', 'Description', 'Maelezo'),
      if ((b.logoUrl ?? '').isEmpty) 'Logo',
      if ((b.coverUrl ?? '').isEmpty) _s(context, 'Image de couverture', 'Cover image', 'Picha ya jalada'),
    ];
    if (missing.isNotEmpty) {
      final open = await _confirm(
        _s(context, 'Presque prêt', 'Almost ready', 'Karibu tayari'),
        '${_s(context, 'Il manque', 'Missing', 'Inakosekana')} : ${missing.join(', ')}',
        _s(context, 'Ouvrir le Studio', 'Open Studio', 'Fungua Studio'),
      );
      if (open) await _go(_studioRoute(b.id));
      return;
    }
    await _act(b, () async => repo.publish(b.id), _s(context, '« $name » est publié', '"$name" is published', '"$name" imechapishwa'));
  }

  Future<void> _delete(Business b) async {
    final name = _clean(b.name);
    final ok = await _confirm(
      _s(context, 'Supprimer ce site ?', 'Delete this site?', 'Futa tovuti hii?'),
      _s(context, '« $name » sera supprimé.', '"$name" will be deleted.', '"$name" itafutwa.'),
      _s(context, 'Supprimer', 'Delete', 'Futa'),
    );
    if (!ok) return;
    await _act(
      b,
      () async => ref.read(businessRepositoryProvider).updateBusiness(businessId: b.id, business: b.copyWith(status: BusinessStatus.deleted)),
      _s(context, 'Site supprimé', 'Site deleted', 'Tovuti imefutwa'),
    );
  }

  void _qr(Business b) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(_clean(b.name), style: _ts(15, w: FontWeight.w700)),
        content: SizedBox(
          width: 220,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            QrImageView(data: b.thixId, size: 190, backgroundColor: Colors.white),
            SelectableText(b.thixId, style: _ts(12.5, c: _iris, w: FontWeight.w700)),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(_s(dialog, 'Fermer', 'Close', 'Funga')))],
      ),
    );
  }

  void _share(Business b) {
    final name = _clean(b.name);
    final url = 'https://thixid.com/b/${b.thixId}';
    Share.share('${_s(context, 'Découvrez', 'Discover', 'Gundua')} $name\n$url\nID : ${b.thixId}', subject: name);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myBusinessesProvider);
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('SONA PORTFOLIO', style: _ts(9.5, c: _iris, w: FontWeight.w800)),
          Text(_s(context, 'Mes sites', 'My sites', 'Tovuti zangu'), style: _ts(15, w: FontWeight.w700)),
        ]),
        actions: [IconButton(tooltip: _s(context, 'Actualiser', 'Refresh', 'Onyesha upya'), onPressed: _refresh, icon: const Icon(Icons.refresh_rounded, size: 20))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _iris,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onPressed: () => _go(_routeCreate),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(_s(context, 'Nouveau site', 'New site', 'Tovuti mpya')),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _iris)),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(myBusinessesProvider),
            child: Text(_s(context, 'Chargement impossible. Réessayer', 'Loading failed. Retry', 'Imeshindikana. Jaribu tena')),
          ),
        ),
        data: (list) {
          final shown = _apply(list);
          return RefreshIndicator(
            color: _iris,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _filters(),
                      const SizedBox(height: 10),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(children: [
                            const Icon(Icons.storefront_outlined, size: 36, color: _iris),
                            const SizedBox(height: 10),
                            Text(
                              list.isEmpty
                                  ? _s(context, 'Créez votre premier site.', 'Create your first site.', 'Unda tovuti yako ya kwanza.')
                                  : _s(context, 'Aucun résultat.', 'No results.', 'Hakuna matokeo.'),
                              style: _ts(13, c: _soft),
                            ),
                          ]),
                        ),
                      for (final b in shown) _card(b),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filters() {
    final labels = {
      _Filter.all: _s(context, 'Tous', 'All', 'Zote'),
      _Filter.published: _s(context, 'Publiés', 'Published', 'Zilizochapishwa'),
      _Filter.draft: _s(context, 'Brouillons', 'Drafts', 'Rasimu'),
      _Filter.suspended: _s(context, 'Suspendus', 'Suspended', 'Zilizosimamishwa'),
    };
    return Row(children: [
      Expanded(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final e in labels.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(e.value, style: _ts(11.5, w: FontWeight.w600)),
                  selected: _filter == e.key,
                  showCheckmark: false,
                  selectedColor: _iris.withValues(alpha: 0.14),
                  onSelected: (_) => setState(() => _filter = e.key),
                ),
              ),
          ]),
        ),
      ),
      PopupMenuButton<_Sort>(
        tooltip: _s(context, 'Trier', 'Sort', 'Panga'),
        icon: const Icon(Icons.sort_rounded, size: 20, color: _iris),
        initialValue: _sort,
        onSelected: (v) => setState(() => _sort = v),
        itemBuilder: (_) => [
          PopupMenuItem(value: _Sort.newest, child: Text(_s(context, 'Récents', 'Newest', 'Mpya'))),
          PopupMenuItem(value: _Sort.oldest, child: Text(_s(context, 'Anciens', 'Oldest', 'Za zamani'))),
          const PopupMenuItem(value: _Sort.alpha, child: Text('A–Z')),
        ],
      ),
    ]);
  }

  Widget _card(Business b) {
    final name = _clean(b.name);
    final meta = [_clean(b.sector, 30), _clean(b.city, 30)].where((s) => s.isNotEmpty).join(' · ');
    final cover = b.coverUrl ?? '';
    final logo = b.logoUrl ?? '';
    final date = DateFormat('dd/MM/yyyy').format(b.createdAt);
    final status = switch (b.status) {
      BusinessStatus.published => _s(context, 'Publié', 'Published', 'Imechapishwa'),
      BusinessStatus.draft => _s(context, 'Brouillon', 'Draft', 'Rasimu'),
      BusinessStatus.suspended => _s(context, 'Suspendu', 'Suspended', 'Imesimamishwa'),
      BusinessStatus.deleted => _s(context, 'Supprimé', 'Deleted', 'Imefutwa'),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 64,
          child: cover.isEmpty
              ? const ColoredBox(color: Color(0xFFF1EDFD))
              : CachedNetworkImage(imageUrl: cover, fit: BoxFit.cover, errorWidget: (_, __, ___) => const ColoredBox(color: Color(0xFFF1EDFD))),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Row(children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: _line,
              foregroundImage: logo.isEmpty ? null : CachedNetworkImageProvider(logo),
              child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: _ts(14, c: _iris, w: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(14, w: FontWeight.w700))),
                  if (b.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 14, color: _iris)),
                ]),
                if (meta.isNotEmpty) Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11.5, c: _soft)),
              ]),
            ),
            Text(status, style: _ts(10.5, c: b.status == BusinessStatus.suspended ? _danger : _iris, w: FontWeight.w700)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text('${b.thixId}  ·  $date', maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, c: _soft)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _round(Icons.open_in_new_rounded, _s(context, 'Voir', 'View', 'Tazama'), () => _go(_publicRoute(b.thixId))),
            _round(Icons.edit_outlined, 'Studio', () => _go(_studioRoute(b.id))),
            _round(Icons.qr_code_2_rounded, 'QR', () => _qr(b)),
            _round(Icons.share_outlined, _s(context, 'Partager', 'Share', 'Shiriki'), () => _share(b)),
            _round(
              b.isPublished ? Icons.visibility_off_outlined : Icons.publish_rounded,
              b.isPublished ? _s(context, 'Dépublier', 'Unpublish', 'Ondoa') : _s(context, 'Publier', 'Publish', 'Chapisha'),
              () => _togglePublish(b),
            ),
            _round(Icons.delete_outline_rounded, _s(context, 'Supprimer', 'Delete', 'Futa'), () => _delete(b), color: _danger),
          ]),
        ),
      ]),
    );
  }

  Widget _round(IconData icon, String label, VoidCallback onTap, {Color color = _iris}) => Expanded(
        child: InkResponse(
          radius: 30,
          onTap: onTap,
          child: Column(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: _ts(10, w: FontWeight.w600))),
          ]),
        ),
      );
}
