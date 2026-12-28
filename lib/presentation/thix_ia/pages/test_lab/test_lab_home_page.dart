// ============================================================================
// SONA TEST LAB — Accueil · Édition Ultra Avancée
// Fichier : test_lab_home_page.dart  (remplacement direct de l’ancienne page)
//
// Nouveautés : hero dégradé avec compteurs animés, recherche débouncée,
// carrousel « À la une », filtres catégorie + statut + tri, likes optimistes
// avec animation, badges deadline (J-x), squelettes shimmer, états vides/erreur
// brandés, modération repensée (signalements + validation), légende des statuts,
// scrollbars stylisées, animations d’entrée des cartes.
// ============================================================================

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_lab_campaign_page.dart';
import 'test_lab_core.dart';
import 'test_lab_create_page.dart' show TestLabCreatePage;
import 'test_lab_repository.dart';

// ─────────────────────────────── Providers ──────────────────────────────────

final tlLikesProvider =
    FutureProvider.autoDispose<Map<String, ({int count, bool mine})>>((ref) async {
  final rows = await Supabase.instance.client.rpc('tl_like_stats') as List;
  return {
    for (final r in rows)
      r['campaign_id'] as String: (
        count: ((r['likes'] as num?) ?? 0).toInt(),
        mine: r['mine'] == true,
      ),
  };
});

final tlCoverProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, id) async {
  final media = await ref.watch(tlRepoProvider).media('$id/product');
  const videoExt = {'.mp4', '.mov', '.webm', '.m4v', '.avi', '.mkv'};
  for (final m in media) {
    final n = m.name.toLowerCase();
    if (!videoExt.any(n.endsWith)) return m.url;
  }
  return null;
});

// ─────────────────────────────── Palette ────────────────────────────────────

class _C {
  static const navy = Color(0xFF173B69);
  static const navyDeep = Color(0xFF15365F);
  static const steel = Color(0xFF315E8C);
  static const blue = Color(0xFF2E6FB7);
  static const teal = Color(0xFF0E8A7B);
  static const violet = Color(0xFF6C5CE7);
  static const amber = Color(0xFFB97F1F);
  static const gold = Color(0xFFE8D39A);
  static const goldDeep = Color(0xFFC9A24B);
  static const field = Color(0xFFF8F9FC);
  static const tile = Color(0xFFF2F5F9);
  static const shimmerHi = Color(0xFFE9EEF5);
  static const amberBg = Color(0xFFFFF8EA);
  static const amberLine = Color(0xFFF0DFB9);
}

// ─────────────────────────────── Métadonnées ────────────────────────────────

const Map<String, ({Color color, IconData icon, String desc})> _statusMeta = {
  'recruiting': (
    color: _C.teal,
    icon: Icons.person_search_rounded,
    desc: 'Recrute des testeurs — participez maintenant.'
  ),
  'testing': (
    color: _C.blue,
    icon: Icons.science_outlined,
    desc: 'Test en cours — les participants donnent leurs retours.'
  ),
  'pending_review': (
    color: _C.amber,
    icon: Icons.hourglass_top_rounded,
    desc: 'En attente de validation par l’équipe SONA.'
  ),
  'draft': (
    color: _C.steel,
    icon: Icons.edit_note_outlined,
    desc: 'Brouillon — visible uniquement par vous.'
  ),
  'completed': (
    color: _C.navy,
    icon: Icons.verified_rounded,
    desc: 'Test terminé — résultats disponibles.'
  ),
  'closed': (
    color: _C.steel,
    icon: Icons.lock_outline_rounded,
    desc: 'Campagne clôturée.'
  ),
  'suspended': (
    color: TlUi.coral,
    icon: Icons.gpp_bad_outlined,
    desc: 'Suspendue par la modération SONA.'
  ),
  'rejected': (
    color: TlUi.coral,
    icon: Icons.block_rounded,
    desc: 'Non conforme aux règles SONA.'
  ),
};

({Color color, IconData icon, String desc}) _meta(String status) =>
    _statusMeta[status] ??
    (color: TlUi.soft, icon: Icons.help_outline_rounded, desc: 'Statut inconnu.');

const Map<String, IconData> _catIcons = {
  'food': Icons.restaurant_outlined,
  'drink': Icons.local_drink_outlined,
  'beauty': Icons.spa_outlined,
  'cosmetics': Icons.spa_outlined,
  'tech': Icons.devices_other_outlined,
  'app': Icons.phone_android_rounded,
  'fashion': Icons.checkroom_outlined,
  'health': Icons.medical_services_outlined,
  'agriculture': Icons.agriculture_outlined,
  'education': Icons.school_outlined,
  'finance': Icons.payments_outlined,
  'service': Icons.home_repair_service_outlined,
  'craft': Icons.handyman_outlined,
};

const Map<String, IconData> _typeIcons = {
  'remote': Icons.wifi_tethering_rounded,
  'physical': Icons.location_city_rounded,
  'at_home': Icons.home_work_outlined,
  'tasting': Icons.restaurant_rounded,
  'b2b': Icons.business_center_outlined,
  'concept_price': Icons.request_quote_outlined,
};

const List<String> _tabTitles = [
  'Testez. Apprenez. Lancez.',
  'Vos campagnes, vos décisions.',
  'Vos missions de test.',
  'Qualité & confiance.',
];

const List<String> _tabSubs = [
  'Découvrez des produits africains à tester près de chez vous.',
  'Pilotez vos campagnes et transformez les retours en décisions.',
  'Retrouvez vos candidatures et donnez vos avis.',
  'Examinez les signalements et validez les campagnes.',
];

// ─────────────────────────────── Page ───────────────────────────────────────

class TestLabHomePage extends ConsumerStatefulWidget {
  const TestLabHomePage({super.key});
  @override
  ConsumerState<TestLabHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<TestLabHomePage> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _search = '', _category = 'all', _statusFilter = 'all', _sort = 'recent';

  final _liking = <String>{};
  final _resolving = <String>{};
  final Map<String, ({int count, bool mine})> _likeOverride = {};

  final List<ScrollController> _tabScrolls =
      List.generate(4, (_) => ScrollController());

  Future<List<Map<String, dynamic>>>? _reportsFuture;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    for (final s in _tabScrolls) {
      s.dispose();
    }
    super.dispose();
  }

  TlRepository get _repo => ref.read(tlRepoProvider);

  // ─────────────────────────── Actions ──────────────────────────────────────

  void _message(String m, {Color? color, IconData? icon}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 9),
            ],
            Expanded(child: Text(m, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color ?? _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(tlCoverProvider);
    ref.invalidate(tlLikesProvider);
    ref.invalidate(tlHomeProvider);
    setState(() => _reportsFuture = null);
    try {
      await ref.read(tlHomeProvider.future);
    } catch (_) {
      _message('Actualisation impossible. Vérifiez votre connexion.',
          color: TlUi.coral, icon: Icons.wifi_off_rounded);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      ref.invalidate(tlCoverProvider);
      ref.invalidate(tlLikesProvider);
      ref.invalidate(tlHomeProvider);
    }
  }

  ({int count, bool mine}) _effectiveLike(String id) =>
      _likeOverride[id] ??
      ref.watch(tlLikesProvider).valueOrNull?[id] ??
      (count: 0, mine: false);

  Future<void> _like(String id, bool liked) async {
    final uid = _repo.uid;
    if (uid == null) {
      _message('Connectez-vous pour aimer une campagne.',
          icon: Icons.lock_outline_rounded);
      return;
    }
    if (!_liking.add(id)) return;

    final cur = _likeOverride[id] ??
        ref.read(tlLikesProvider).valueOrNull?[id] ??
        (count: 0, mine: false);

    setState(() {
      _likeOverride[id] = (
        count: liked ? max(0, cur.count - 1) : cur.count + 1,
        mine: !liked,
      );
    });
    HapticFeedback.lightImpact();

    try {
      final table = Supabase.instance.client.from('test_lab_likes');
      if (liked) {
        await table.delete().eq('campaign_id', id).eq('user_id', uid);
      } else {
        await table.insert({'campaign_id': id});
      }
      if (!mounted) return;
      ref.invalidate(tlLikesProvider);
      await ref.read(tlLikesProvider.future);
      if (mounted) setState(() => _likeOverride.remove(id));
    } catch (_) {
      if (mounted) {
        setState(() => _likeOverride.remove(id));
        _message('Impossible d’enregistrer votre like.', color: TlUi.coral);
      }
    } finally {
      _liking.remove(id);
    }
  }

  Future<void> _resolve(String reportId) async {
    if (!_resolving.add(reportId)) return;
    setState(() {});
    try {
      await _repo.resolve(reportId);
      if (mounted) {
        setState(() => _reportsFuture = _repo.reports());
        _message('Signalement traité.', icon: Icons.task_alt_rounded);
      }
    } catch (_) {
      _message('Action impossible.', color: TlUi.coral);
    } finally {
      _resolving.remove(reportId);
      if (mounted) setState(() {});
    }
  }

  ({String label, Color color, IconData icon}) _action(
      TlCampaign c, bool owner, String? application) {
    if (owner) {
      return (label: 'Gérer', color: _C.navy, icon: Icons.settings_outlined);
    }
    if (application == 'accepted') {
      return c.status == 'testing'
          ? (label: 'Donner mon avis', color: _C.teal, icon: Icons.rate_review_outlined)
          : (label: 'Retenu', color: _C.teal, icon: Icons.verified_rounded);
    }
    if (application == 'pending') {
      return (label: 'En attente', color: _C.amber, icon: Icons.hourglass_top_rounded);
    }
    if (application == null && c.status == 'recruiting') {
      return (label: 'Participer', color: _C.navy, icon: Icons.rocket_launch_rounded);
    }
    return (label: 'Voir', color: _C.steel, icon: Icons.visibility_outlined);
  }

  ({String label, Color color})? _deadline(TlCampaign c) {
    if (c.status != 'recruiting' && c.status != 'testing') return null;
    final end = DateTime.tryParse(c.text('ends_on'));
    if (end == null) return null;
    final now = DateTime.now();
    final days = DateTime(end.year, end.month, end.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    if (days < 0) return (label: 'Terminé', color: TlUi.coral);
    if (days == 0) return (label: 'Dernier jour', color: _C.amber);
    if (days <= 3) return (label: 'J-$days', color: _C.amber);
    return (label: 'J-$days', color: _C.navy);
  }

  // ─────────────────────────── Build ────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(tlHomeProvider);
    final d = data.valueOrNull;

    if (d == null && data.hasError) return _errorScaffold();
    if (d == null) return _loadingScaffold();

    final discover = d.campaigns
        .where((c) => c.status == 'recruiting' || c.status == 'testing')
        .toList();
    final owned = d.campaigns.where((c) => c.ownerId == _repo.uid).toList();
    final tests = d.campaigns.where((c) => d.mine.containsKey(c.id)).toList();
    final review =
        d.campaigns.where((c) => c.status == 'pending_review').toList();

    if (d.admin) _reportsFuture ??= _repo.reports();

    return DefaultTabController(
      key: ValueKey(d.admin),
      length: d.admin ? 4 : 3,
      child: Builder(builder: (context) {
        final tc = DefaultTabController.of(context);
        return Scaffold(
          backgroundColor: TlUi.bg,
          appBar: _appBar(),
          floatingActionButton: _fab(),
          body: Column(
            children: [
              _hero(tc, discover.length, tests.length),
              _tabChips(tc, owned.length, tests.length, review.length, d.admin),
              Expanded(
                child: TabBarView(
                  children: [
                    _discoverTab(discover),
                    _ownedTab(owned),
                    _testsTab(tests, d.mine),
                    if (d.admin) _moderationTab(review, d.campaigns),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: 56,
      title: Row(
        children: [
          Container(
            width: 30, height: 30,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_C.navyDeep, _C.steel]),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.biotech_outlined, color: _C.gold, size: 17),
          ),
          const SizedBox(width: 9),
          const Text('SONA TEST LAB',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: TlUi.ink,
                  letterSpacing: 0.6)),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Actualiser',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded, size: 21, color: _C.steel),
        ),
        IconButton(
          tooltip: 'Légende des statuts',
          onPressed: _legendSheet,
          icon: const Icon(Icons.info_outline_rounded, size: 21, color: _C.steel),
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: TlUi.line),
      ),
    );
  }

  Widget _fab() {
    return FloatingActionButton.extended(
      backgroundColor: _C.navy,
      foregroundColor: Colors.white,
      elevation: 5,
      extendedPadding: const EdgeInsets.symmetric(horizontal: 17),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      onPressed: () => _open(const TestLabCreatePage()),
      icon: const Icon(Icons.add_rounded, size: 20, color: _C.gold),
      label: const Text('Créer un test',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
    );
  }

  // ─────────────────────────── Hero ─────────────────────────────────────────

  Widget _hero(TabController tc, int activeCount, int myTests) {
    final likes = ref.watch(tlLikesProvider).valueOrNull ?? const {};
    final totalLikes = likes.values.fold<int>(0, (a, b) => a + b.count);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_C.navyDeep, Color(0xFF28618D)],
        ),
        boxShadow: [
          BoxShadow(
            color: _C.navy.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28, top: -36,
            child: Container(
              width: 120, height: 120,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: Colors.white.withOpacity(0.05)),
            ),
          ),
          Positioned(
            left: -18, bottom: -44,
            child: Container(
              width: 90, height: 90,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: _C.gold.withOpacity(0.09)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedBuilder(
                animation: Listenable.merge([tc, tc.animation!]),
                builder: (_, __) {
                  final i = tc.index.clamp(0, _tabTitles.length - 1);
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: Column(
                      key: ValueKey(i),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tabTitles[i],
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                height: 1.2)),
                        const SizedBox(height: 4),
                        Text(_tabSubs[i],
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.72),
                                fontSize: 11,
                                height: 1.4)),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _searchField(tc),
              const SizedBox(height: 11),
              Wrap(
                spacing: 7, runSpacing: 7,
                children: [
                  _heroStat(Icons.bolt_rounded, activeCount, 'actives'),
                  _heroStat(Icons.science_outlined, myTests, 'mes tests'),
                  _heroStat(Icons.favorite_rounded, totalLikes, 'likes'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(IconData icon, int value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _C.gold),
          const SizedBox(width: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('${v.round()}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.65),
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _searchField(TabController tc) {
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) {
        if (tc.index != 0) tc.animateTo(0);
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 220), () {
          if (mounted) setState(() => _search = v.trim().toLowerCase());
        });
        setState(() {});
      },
      style: const TextStyle(fontSize: 13, color: TlUi.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        hintText: 'Rechercher un produit, une campagne, une ville…',
        hintStyle: const TextStyle(fontSize: 12, color: TlUi.soft),
        prefixIcon: const Icon(Icons.search_rounded, size: 19, color: _C.steel),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _search = '');
                },
                icon: const Icon(Icons.close_rounded, size: 17, color: TlUi.soft),
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Colors.transparent)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: _C.gold, width: 1.6)),
      ),
    );
  }

  // ─────────────────────────── Onglets ──────────────────────────────────────

  Widget _tabChips(TabController tc, int ownedCount, int testsCount,
      int reviewCount, bool admin) {
    final labels = ['Découvrir', 'Mes campagnes', 'Mes tests', if (admin) 'Modération'];
    final icons = [
      Icons.travel_explore_rounded,
      Icons.campaign_outlined,
      Icons.science_outlined,
      if (admin) Icons.shield_outlined,
    ];
    final counts = [null, ownedCount, testsCount, if (admin) reviewCount];

    return SizedBox(
      height: 54,
      child: AnimatedBuilder(
        animation: Listenable.merge([tc, tc.animation!]),
        builder: (_, __) => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          itemCount: labels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 7),
          itemBuilder: (_, i) {
            final selected = tc.index == i;
            final count = counts[i];
            return InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                tc.animateTo(i);
              },
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? _C.navy : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: selected ? _C.navy : TlUi.line,
                      width: selected ? 1.4 : 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icons[i],
                        size: 15, color: selected ? _C.gold : _C.steel),
                    const SizedBox(width: 6),
                    Text(labels[i],
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : TlUi.ink)),
                    if (count != null && count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withOpacity(0.18)
                              : _C.tile,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('$count',
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: selected ? Colors.white : _C.steel)),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ─────────────────────────── Onglet Découvrir ─────────────────────────────

  Widget _discoverTab(List<TlCampaign> discover) {
    final likes = ref.watch(tlLikesProvider).valueOrNull ?? const {};

    var shown = discover.where((c) {
      final text =
          '${c.name} ${c.text('product')} ${c.text('city')} ${c.text('country')}'
              .toLowerCase();
      final okSearch = text.contains(_search);
      final okCat = _category == 'all' || c.category == _category;
      final okStatus = _statusFilter == 'all' || c.status == _statusFilter;
      return okSearch && okCat && okStatus;
    }).toList();

    switch (_sort) {
      case 'popular':
        shown.sort((a, b) =>
            (likes[b.id]?.count ?? 0).compareTo(likes[a.id]?.count ?? 0));
        break;
      case 'ending':
        int cmp(TlCampaign c) {
          final e = DateTime.tryParse(c.text('ends_on'));
          return e?.millisecondsSinceEpoch ?? 9999999999999;
        }
        shown.sort((a, b) => cmp(a).compareTo(cmp(b)));
        break;
    }

    final featured = discover.where((c) => c.status == 'recruiting').toList()
      ..sort((a, b) =>
          (likes[b.id]?.count ?? 0).compareTo(likes[a.id]?.count ?? 0));
    final showFeatured = _search.isEmpty &&
        _category == 'all' &&
        _statusFilter == 'all' &&
        featured.isNotEmpty;

    final catCounts = <String, int>{};
    for (final c in discover) {
      catCounts[c.category] = (catCounts[c.category] ?? 0) + 1;
    }

    return _list(0, [
      _statusFilters(),
      const SizedBox(height: 8),
      _categoryFilters(catCounts),
      const SizedBox(height: 12),
      if (showFeatured) ...[
        _sectionHeader(Icons.workspace_premium_outlined, _C.goldDeep,
            'À la une', null),
        SizedBox(
          height: 208,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: min(5, featured.length),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _featuredCard(featured[i]),
          ),
        ),
        const SizedBox(height: 14),
      ],
      _sectionHeader(Icons.grid_view_rounded, _C.navy, 'Campagnes', shown.length,
          trailing: _sortMenu()),
      const SizedBox(height: 8),
      if (shown.isEmpty)
        _emptyState(
          Icons.search_off_rounded,
          'Aucune campagne trouvée.',
          'Essayez d’autres mots-clés ou réinitialisez les filtres.',
          actionLabel: 'Réinitialiser les filtres',
          onAction: () {
            _searchCtrl.clear();
            setState(() {
              _search = '';
              _category = 'all';
              _statusFilter = 'all';
              _sort = 'recent';
            });
          },
        )
      else
        for (var i = 0; i < shown.length; i++)
          _reveal(i, _card(shown[i], shown[i].ownerId == _repo.uid, null)),
    ]);
  }

  Widget _statusFilters() {
    const items = {
      'all': ('Toutes', Icons.apps_rounded),
      'recruiting': ('Recrutement', Icons.person_search_rounded),
      'testing': ('En test', Icons.science_outlined),
    };
    return Row(
      children: items.entries.map((e) {
        final selected = _statusFilter == e.key;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: e.key == 'testing' ? 0 : 7),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _statusFilter = e.key);
              },
              borderRadius: BorderRadius.circular(12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? _C.teal : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: selected ? _C.teal : TlUi.line,
                      width: selected ? 1.4 : 1),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(e.value.$2,
                        size: 14, color: selected ? Colors.white : _C.steel),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(e.value.$1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: selected ? Colors.white : TlUi.ink)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _categoryFilters(Map<String, int> counts) {
    final cats = <String>{'all', ...counts.keys};
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final v in cats)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _category = v);
                },
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: _category == v ? _C.navy : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: _category == v ? _C.navy : TlUi.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                          v == 'all'
                              ? Icons.category_outlined
                              : _catIcons[v] ?? Icons.category_outlined,
                          size: 13,
                          color: _category == v ? _C.gold : _C.steel),
                      const SizedBox(width: 5),
                      Text(
                          v == 'all'
                              ? 'Toutes'
                              : tlCategories[v] ?? v,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color:
                                  _category == v ? Colors.white : TlUi.ink)),
                      if (v != 'all') ...[
                        const SizedBox(width: 4),
                        Text('${counts[v] ?? 0}',
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: _category == v
                                    ? Colors.white70
                                    : TlUi.soft)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sortMenu() {
    const labels = {
      'recent': ('Récentes', Icons.schedule_rounded),
      'popular': ('Populaires', Icons.local_fire_department_outlined),
      'ending': ('Fin proche', Icons.timer_outlined),
    };
    return PopupMenuButton<String>(
      onSelected: (v) => setState(() => _sort = v),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (_) => labels.entries
          .map((e) => PopupMenuItem(
                value: e.key,
                child: Row(
                  children: [
                    Icon(e.value.$2, size: 16, color: _C.steel),
                    const SizedBox(width: 9),
                    Text(e.value.$1,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600)),
                    if (_sort == e.key) ...[
                      const SizedBox(width: 8),
                      const Icon(Icons.check_rounded, size: 15, color: _C.teal),
                    ],
                  ],
                ),
              ))
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TlUi.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort_rounded, size: 14, color: _C.steel),
            const SizedBox(width: 5),
            Text(labels[_sort]!.$1,
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: _C.steel)),
            const Icon(Icons.arrow_drop_down_rounded, size: 17, color: TlUi.soft),
          ],
        ),
      ),
    );
  }

  Widget _featuredCard(TlCampaign c) {
    final like = _effectiveLike(c.id);
    return SizedBox(
      width: 292,
      child: Material(
        color: _C.navyDeep,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        child: InkWell(
          onTap: () => _open(TestLabCampaignPage(id: c.id)),
          child: Stack(fit: StackFit.expand, children: [
            _cover(c.id),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                  stops: [0.35, 1],
                ),
              ),
            ),
            Positioned(
              left: 10, top: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _C.goldDeep,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.workspace_premium_outlined,
                        size: 11, color: Colors.white),
                    SizedBox(width: 4),
                    Text('À la une',
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12, right: 12, bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 12, color: Colors.white70),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(c.text('city'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 10.5, color: Colors.white70)),
                      ),
                      Icon(
                          like.mine
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 13,
                          color: like.mine ? TlUi.coral : Colors.white70),
                      const SizedBox(width: 3),
                      Text('${like.count}',
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 32,
                    child: FilledButton.icon(
                      onPressed: () => _open(TestLabCampaignPage(id: c.id)),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _C.navy,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9)),
                      ),
                      icon: const Icon(Icons.rocket_launch_rounded, size: 13),
                      label: const Text('Participer',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ─────────────────────────── Onglet Mes campagnes ─────────────────────────

  Widget _ownedTab(List<TlCampaign> owned) {
    if (owned.isEmpty) {
      return _list(1, [
        _emptyState(
          Icons.campaign_outlined,
          'Aucune campagne pour le moment.',
          'Créez votre première campagne et laissez le monde réel tester votre produit.',
          actionLabel: 'Créer ma première campagne',
          onAction: () => _open(const TestLabCreatePage()),
        ),
      ]);
    }

    int countStatus(Set<String> s) =>
        owned.where((c) => s.contains(c.status)).length;
    const order = {
      'recruiting': 0, 'testing': 1, 'pending_review': 2, 'draft': 3,
    };
    final sorted = [...owned]..sort((a, b) =>
        (order[a.status] ?? 4).compareTo(order[b.status] ?? 4));

    return _list(1, [
      Wrap(
        spacing: 7, runSpacing: 7,
        children: [
          _infoPill(Icons.bolt_rounded, _C.teal,
              '${countStatus({'recruiting', 'testing'})} active(s)'),
          _infoPill(Icons.edit_note_outlined, _C.steel,
              '${countStatus({'draft'})} brouillon(s)'),
          _infoPill(Icons.hourglass_top_rounded, _C.amber,
              '${countStatus({'pending_review'})} en revue'),
        ],
      ),
      const SizedBox(height: 12),
      _sectionHeader(Icons.campaign_outlined, _C.navy, 'Vos campagnes',
          sorted.length),
      const SizedBox(height: 8),
      for (var i = 0; i < sorted.length; i++)
        _reveal(i, _card(sorted[i], true, null)),
    ]);
  }

  // ─────────────────────────── Onglet Mes tests ─────────────────────────────

  Widget _testsTab(List<TlCampaign> tests, Map<String, dynamic> mine) {
    if (tests.isEmpty) {
      return _list(2, [
        _emptyState(
          Icons.science_outlined,
          'Vous ne participez à aucun test.',
          'Explorez les campagnes en recrutement et candidatez pour devenir testeur.',
          actionLabel: 'Explorer les campagnes',
          onAction: () => DefaultTabController.of(context).animateTo(0),
        ),
      ]);
    }

    final accepted =
        tests.where((c) => mine[c.id] == 'accepted').toList();
    final pending = tests.where((c) => mine[c.id] == 'pending').toList();
    final other = tests
        .where((c) => mine[c.id] != 'accepted' && mine[c.id] != 'pending')
        .toList();

    Widget section(String title, IconData icon, Color color,
        List<TlCampaign> items) {
      if (items.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeader(icon, color, title, items.length),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++)
            _reveal(i,
                _card(items[i], items[i].ownerId == _repo.uid, mine[c(items[i])])),
          const SizedBox(height: 14),
        ],
      );
    }

    String? c(TlCampaign x) => mine[x.id] as String?;

    return _list(2, [
      section('Acceptées — à vous de jouer', Icons.verified_rounded, _C.teal,
          accepted),
      section('Candidatures en attente', Icons.hourglass_top_rounded, _C.amber,
          pending),
      section('Autres candidatures', Icons.history_rounded, _C.steel, other),
    ]);
  }

  // ─────────────────────────── Onglet Modération ────────────────────────────

  Widget _moderationTab(
      List<TlCampaign> review, List<TlCampaign> allCampaigns) {
    final names = {for (final c in allCampaigns) c.id: c.name};

    return _list(3, [
      _sectionHeader(Icons.flag_outlined, TlUi.coral, 'Signalements', null),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _reportsFuture,
        builder: (context, snap) {
          if (snap.hasError) {
            return _emptyState(
              Icons.cloud_off_rounded,
              'Signalements indisponibles.',
              'Vérifiez votre connexion puis réessayez.',
              actionLabel: 'Réessayer',
              onAction: () =>
                  setState(() => _reportsFuture = _repo.reports()),
            );
          }
          if (!snap.hasData) {
            return Column(children: [
              _shimmerLine(height: 64),
              const SizedBox(height: 8),
              _shimmerLine(height: 64),
            ]);
          }
          final reports = snap.data!;
          if (reports.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TlUi.mint.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: TlUi.mint.withOpacity(0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_rounded, color: _C.teal, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('Aucun signalement en attente. Tout est calme.',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _C.teal)),
                  ),
                ],
              ),
            );
          }
          return Column(
            children: [
              for (final r in reports)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: TlUi.line),
                    ),
                    child: InkWell(
                      onTap: () => _open(TestLabCampaignPage(
                          id: r['campaign_id'] as String)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 36, height: 36,
                              decoration: BoxDecoration(
                                color: TlUi.coral.withOpacity(0.09),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.flag_rounded,
                                  color: TlUi.coral, size: 18),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text('${r['reason']}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: TlUi.ink)),
                                  const SizedBox(height: 2),
                                  Text(
                                      names[r['campaign_id']] ??
                                          'Campagne ${r['campaign_id']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 10.5,
                                          color: TlUi.soft)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            _resolving.contains(r['id'])
                                ? const SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: _C.teal),
                                  )
                                : IconButton(
                                    tooltip: 'Marquer comme traité',
                                    onPressed: () =>
                                        _resolve(r['id'] as String),
                                    icon: const Icon(
                                        Icons.task_alt_rounded,
                                        color: _C.teal,
                                        size: 22),
                                  ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 14),
      _sectionHeader(Icons.fact_check_outlined, _C.amber, 'Campagnes à valider',
          review.length),
      const SizedBox(height: 8),
      if (review.isEmpty)
        _emptyState(Icons.verified_outlined, 'Aucune campagne à valider.',
            'Les nouvelles campagnes soumises apparaîtront ici.')
      else
        for (var i = 0; i < review.length; i++)
          _reveal(i, _card(review[i], review[i].ownerId == _repo.uid, null)),
    ]);
  }

  // ─────────────────────────── Carte campagne ───────────────────────────────

  Widget _card(TlCampaign c, bool owner, String? application) {
    final like = _effectiveLike(c.id);
    final action = _action(c, owner, application);
    final meta = _meta(c.status);
    final deadline = _deadline(c);
    final type = c.text('test_type');
    final seats = c.text('seats');
    final hasAb =
        c.text('variant_a').isNotEmpty && c.text('variant_b').isNotEmpty;
    final hasReward = c.text('reward').isNotEmpty;
    void open() => _open(TestLabCampaignPage(id: c.id));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: TlUi.line),
        ),
        child: InkWell(
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(fit: StackFit.expand, children: [
                  _cover(c.id),
                  Positioned(
                    left: 10, top: 10,
                    child: _badge(
                      icon: meta.icon,
                      label: tlStatuses[c.status] ?? c.status,
                      color: meta.color,
                    ),
                  ),
                  Positioned(
                    right: 10, top: 10,
                    child: _badge(
                      icon: _catIcons[c.category] ?? Icons.category_outlined,
                      label: tlCategories[c.category] ?? c.category,
                      color: _C.steel,
                    ),
                  ),
                  if (deadline != null)
                    Positioned(
                      left: 10, bottom: 10,
                      child: _badge(
                        icon: Icons.timer_outlined,
                        label: deadline.label,
                        color: deadline.color,
                      ),
                    ),
                  if (owner)
                    Positioned(
                      right: 10, bottom: 10,
                      child: _badge(
                        icon: Icons.star_rounded,
                        label: 'Votre campagne',
                        color: _C.goldDeep,
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 11, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(c.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: TlUi.ink,
                                  height: 1.25)),
                        ),
                        if (application == 'accepted')
                          _miniTag('Retenu', TlUi.mint, Icons.check_rounded)
                        else if (application == 'pending')
                          _miniTag('Envoyée', _C.amber,
                              Icons.hourglass_top_rounded),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 13, color: TlUi.soft),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                              '${c.text('product')} · ${c.text('city')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5, color: TlUi.soft)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6, runSpacing: 6,
                      children: [
                        if (type.isNotEmpty)
                          _metaChip(
                              _typeIcons[type] ?? Icons.science_outlined,
                              tlTypes[type] ?? type,
                              _C.teal),
                        if (seats.isNotEmpty)
                          _metaChip(Icons.groups_outlined, '$seats places',
                              _C.steel),
                        if (hasReward)
                          _metaChip(Icons.card_giftcard_outlined,
                              'Récompense', _C.goldDeep),
                        if (hasAb)
                          _metaChip(Icons.compare_arrows_rounded, 'A/B',
                              _C.violet),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _likeButton(c.id, like),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: open,
                          style: FilledButton.styleFrom(
                            backgroundColor: action.color,
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 9),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: Icon(action.icon, size: 14),
                          label: Text(action.label,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ],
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

  Widget _likeButton(String id, ({int count, bool mine}) like) {
    return InkWell(
      onTap: () => _like(id, like.mine),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: like.mine ? 1.15 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  like.mine
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey(like.mine),
                  size: 20,
                  color: like.mine ? TlUi.coral : TlUi.soft,
                ),
              ),
            ),
            const SizedBox(width: 5),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                          begin: const Offset(0, 0.5), end: Offset.zero)
                      .animate(anim),
                  child: child,
                ),
              ),
              child: Text('${like.count}',
                  key: ValueKey(like.count),
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: like.mine ? TlUi.coral : TlUi.soft)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(
      {required IconData icon, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 9.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _miniTag(String label, Color color, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(left: 7),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(label,
              style: TextStyle(
                  fontSize: 9, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 9.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  Widget _cover(String id) {
    final async = ref.watch(tlCoverProvider(id));
    final fallback = _coverFallback(id);
    if (async.isLoading) return const _ShimmerBox();
    final url = async.valueOrNull;
    if (url == null) return fallback;
    return ColoredBox(
      color: Colors.white,
      child: Image.network(
        url,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : const _ShimmerBox(),
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }

  Widget _coverFallback(String id) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_C.tile, Color(0xFFE7EDF5)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.biotech_outlined, color: _C.steel, size: 34),
      ),
    );
  }

  // ─────────────────────────── Structure & états ────────────────────────────

  Widget _list(int tab, List<Widget> children) => RefreshIndicator(
        color: _C.navy,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: Scrollbar(
          controller: _tabScrolls[tab],
          thickness: 6,
          radius: const Radius.circular(8),
          thumbColor: _C.navy.withOpacity(0.3),
          child: ListView(
            controller: _tabScrolls[tab],
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _sectionHeader(IconData icon, Color color, String title, int? count,
      {Widget? trailing}) {
    return Row(
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: TlUi.ink)),
        ),
        if (count != null)
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _C.tile,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text('$count',
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: _C.steel)),
          ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _infoPill(IconData icon, Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String text,
      {String? actionLabel, VoidCallback? onAction}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TlUi.line),
      ),
      child: Column(
        children: [
          Container(
            width: 62, height: 62,
            decoration: const BoxDecoration(
                color: _C.tile, shape: BoxShape.circle),
            child: Icon(icon, size: 30, color: _C.steel),
          ),
          const SizedBox(height: 13),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: TlUi.ink)),
          const SizedBox(height: 5),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11.5, height: 1.5, color: TlUi.soft)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: _C.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 15),
              label: Text(actionLabel,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reveal(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + min(i, 6) * 55),
      curve: Curves.easeOutCubic,
      builder: (_, v, ch) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: ch),
      ),
      child: child,
    );
  }

  Widget _shimmerLine({required double height}) =>
      _ShimmerBox(height: height, radius: 14);

  Widget _skeletonCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TlUi.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AspectRatio(aspectRatio: 16 / 9, child: _ShimmerBox(radius: 0)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmerLine(height: 15),
                  const SizedBox(height: 8),
                  FractionallySizedBox(
                      widthFactor: 0.6, child: _shimmerLine(height: 11)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _ShimmerBox(width: 60, height: 22, radius: 11),
                      const Spacer(),
                      _ShimmerBox(width: 96, height: 32, radius: 10),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingScaffold() {
    return DefaultTabController(
      length: 3,
      child: Builder(builder: (context) {
        final tc = DefaultTabController.of(context);
        return Scaffold(
          backgroundColor: TlUi.bg,
          appBar: _appBar(),
          body: Column(
            children: [
              _hero(tc, 0, 0),
              _tabChips(tc, 0, 0, 0, false),
              Expanded(
                child: TabBarView(
                  children: [
                    for (var t = 0; t < 3; t++)
                      ListView(
                        controller: _tabScrolls[t],
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
                        children: [
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: Column(children: [
                                _skeletonCard(),
                                _skeletonCard(),
                                _skeletonCard(),
                              ]),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _errorScaffold() {
    return Scaffold(
      backgroundColor: TlUi.bg,
      appBar: _appBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: _emptyState(
              Icons.wifi_off_rounded,
              'Chargement impossible.',
              'Vérifiez votre connexion internet puis réessayez.',
              actionLabel: 'Réessayer',
              onAction: () => ref.invalidate(tlHomeProvider),
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── Légende ──────────────────────────────────────

  void _legendSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42, height: 4,
                  decoration: BoxDecoration(
                      color: TlUi.line,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Comprendre les statuts',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: TlUi.ink)),
              const SizedBox(height: 14),
              for (final e in _statusMeta.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32, height: 32,
                        decoration: BoxDecoration(
                          color: e.value.color.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(e.value.icon,
                            size: 16, color: e.value.color),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tlStatuses[e.key] ?? e.key,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: e.value.color)),
                            const SizedBox(height: 2),
                            Text(e.value.desc,
                                style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.4,
                                    color: TlUi.soft)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.navy,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Text('Compris',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────── Shimmer (squelettes) ───────────────────────────

class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox({
    this.width,
    this.height,
    this.radius = 0,
  });
  final double? width;
  final double? height;
  final double radius;

  @override
  State<_ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<_ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * t, -0.3),
              end: Alignment(-0.6 + 3.2 * t, 0.3),
              colors: const [_C.tile, _C.shimmerHi, _C.tile],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}
