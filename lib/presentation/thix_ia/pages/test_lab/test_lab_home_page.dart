import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_lab_campaign_page.dart';
import 'test_lab_core.dart';
import 'test_lab_create_page.dart' show TestLabCreatePage;
import 'test_lab_repository.dart';

final tlLikesProvider = FutureProvider.autoDispose<Map<String, ({int count, bool mine})>>((ref) async {
  final rows = await Supabase.instance.client.rpc('tl_like_stats') as List;
  return {
    for (final r in rows) r['campaign_id'] as String: (count: (r['likes'] as num).toInt(), mine: r['mine'] == true),
  };
});

final tlCoverProvider = FutureProvider.autoDispose.family<String?, String>((ref, id) async {
  final media = await ref.watch(tlRepoProvider).media('$id/product');
  for (final m in media) {
    final n = m.name.toLowerCase();
    if (!n.endsWith('.mp4') && !n.endsWith('.mov')) return m.url;
  }
  return null;
});

class TestLabHomePage extends ConsumerStatefulWidget {
  const TestLabHomePage({super.key});
  @override
  ConsumerState<TestLabHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<TestLabHomePage> {
  String _search = '', _category = 'all';
  final _liking = <String>{};

  void _message(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
  }

  Future<void> _refresh() async {
    ref.invalidate(tlCoverProvider);
    ref.invalidate(tlLikesProvider);
    ref.invalidate(tlHomeProvider);
    await ref.read(tlHomeProvider.future);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      ref.invalidate(tlCoverProvider);
      ref.invalidate(tlHomeProvider);
    }
  }

  Future<void> _like(String id, bool liked) async {
    if (!_liking.add(id)) return;
    try {
      final table = Supabase.instance.client.from('test_lab_likes');
      if (liked) {
        await table.delete().eq('campaign_id', id).eq('user_id', ref.read(tlRepoProvider).uid!);
      } else {
        await table.insert({'campaign_id': id});
      }
      if (mounted) ref.invalidate(tlLikesProvider);
    } catch (_) {
      _message('Impossible d’enregistrer votre like.');
    } finally {
      _liking.remove(id);
    }
  }

  String _action(TlCampaign c, bool owner, String? application) {
    if (owner) return 'Gérer';
    if (application == 'accepted') return c.status == 'testing' ? 'Donner mon avis' : 'Retenu';
    if (application == 'pending') return 'Candidature envoyée';
    if (application == null && c.status == 'recruiting') return 'Participer';
    return 'Voir';
  }

  Widget _cover(String id) {
    final url = ref.watch(tlCoverProvider(id)).valueOrNull;
    const empty = ColoredBox(color: Color(0xFFF3F0FD), child: Icon(Icons.science_outlined, color: TlUi.iris, size: 30));
    return url == null
        ? empty
        : ColoredBox(color: Colors.white, child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => empty));
  }

  Widget _card(TlCampaign c, String? uid, String? application) {
    final like = ref.watch(tlLikesProvider).valueOrNull?[c.id];
    final liked = like?.mine ?? false;
    void open() => _open(TestLabCampaignPage(id: c.id));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: TlUi.line)),
        child: InkWell(
          onTap: open,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                _cover(c.id),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: TlUi.line)),
                    child: Text(tlStatuses[c.status] ?? c.status, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: TlUi.iris)),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TlUi.ink)),
                const SizedBox(height: 3),
                Text('${c.text('product')} · ${tlCategories[c.category] ?? c.category} · ${c.text('city')}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: TlUi.soft)),
                const SizedBox(height: 6),
                Row(children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: liked ? 'Retirer mon like' : 'J’aime',
                    onPressed: () => _like(c.id, liked),
                    icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 19, color: liked ? TlUi.coral : TlUi.soft),
                  ),
                  Text('${like?.count ?? 0}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TlUi.soft)),
                  const Spacer(),
                  FilledButton(
                    onPressed: open,
                    style: FilledButton.styleFrom(
                      backgroundColor: TlUi.iris,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_action(c, c.ownerId == uid, application), style: const TextStyle(fontSize: 12)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _list(List<Widget> children) => RefreshIndicator(
        color: TlUi.iris,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ],
        ),
      );

  Widget _empty(String text) => tlCard(Text(text, textAlign: TextAlign.center, style: const TextStyle(color: TlUi.soft, fontSize: 12.5)));

  List<Widget> _filters(List<TlCampaign> items) => [
        TextField(
          onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            hintText: 'Rechercher un produit ou une ville',
            hintStyle: const TextStyle(fontSize: 12.5, color: TlUi.soft),
            prefixIcon: const Icon(Icons.search_rounded, size: 19, color: TlUi.soft),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TlUi.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: TlUi.iris)),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final v in <String>{'all', ...items.map((c) => c.category)})
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                  label: Text(v == 'all' ? 'Toutes' : tlCategories[v] ?? v, style: const TextStyle(fontSize: 11.5)),
                  selected: _category == v,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _category = v),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
      ];

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(tlHomeProvider);
    final repo = ref.read(tlRepoProvider);
    final d = data.valueOrNull;

    if (d == null) {
      return Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(backgroundColor: TlUi.bg),
        body: Center(
          child: data.hasError
              ? TextButton(onPressed: () => ref.invalidate(tlHomeProvider), child: const Text('Chargement impossible. Réessayer'))
              : const CircularProgressIndicator(color: TlUi.iris),
        ),
      );
    }

    final discover = d.campaigns.where((c) => c.status == 'recruiting' || c.status == 'testing').toList();
    final shown = discover.where((c) {
      final text = '${c.name} ${c.text('product')} ${c.text('city')}'.toLowerCase();
      return text.contains(_search) && (_category == 'all' || c.category == _category);
    }).toList();
    final owned = d.campaigns.where((c) => c.ownerId == repo.uid).toList();
    final tests = d.campaigns.where((c) => d.mine.containsKey(c.id)).toList();
    List<Widget> cards(List<TlCampaign> items, String empty) =>
        items.isEmpty ? [_empty(empty)] : [for (final c in items) _card(c, repo.uid, d.mine[c.id])];

    return DefaultTabController(
      key: ValueKey(d.admin),
      length: d.admin ? 4 : 3,
      child: Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: const Text('SONA TEST LAB', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TlUi.ink)),
          actions: [IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh_rounded, size: 20), onPressed: _refresh)],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: TlUi.iris,
            unselectedLabelColor: TlUi.soft,
            indicatorColor: TlUi.iris,
            dividerColor: TlUi.line,
            tabs: [
              const Tab(text: 'Découvrir'),
              const Tab(text: 'Mes campagnes'),
              const Tab(text: 'Mes tests'),
              if (d.admin) const Tab(text: 'Modération'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: TlUi.iris,
          foregroundColor: Colors.white,
          extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          onPressed: () => _open(const TestLabCreatePage()),
          icon: const Icon(Icons.add_rounded, size: 19),
          label: const Text('Créer un test', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: TabBarView(children: [
          _list([..._filters(discover), ...cards(shown, 'Aucune campagne trouvée.')]),
          _list(cards(owned, 'Créez votre première campagne.')),
          _list(cards(tests, 'Ouvrez « Découvrir » puis touchez « Participer ».')),
          if (d.admin)
            FutureBuilder(
              future: repo.reports(),
              builder: (context, snap) => _list([
                if (snap.hasError) _empty('Signalements indisponibles.'),
                for (final r in snap.data ?? const <Map<String, dynamic>>[])
                  tlCard(ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.flag_outlined, color: TlUi.coral),
                    title: Text('${r['reason']}'),
                    onTap: () => _open(TestLabCampaignPage(id: r['campaign_id'] as String)),
                    trailing: IconButton(
                      tooltip: 'Traité',
                      icon: const Icon(Icons.check_rounded),
                      onPressed: () async {
                        try {
                          await repo.resolve(r['id'] as String);
                          if (mounted) setState(() {});
                        } catch (_) {
                          _message('Action impossible.');
                        }
                      },
                    ),
                  )),
                ...cards(d.campaigns.where((c) => c.status == 'pending_review').toList(), 'Aucune campagne à valider.'),
              ]),
            ),
        ]),
      ),
    );
  }
}
