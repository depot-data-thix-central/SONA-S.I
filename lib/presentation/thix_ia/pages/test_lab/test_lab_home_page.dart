
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'test_lab_campaign_page.dart';
import 'test_lab_core.dart';
import 'test_lab_create_page.dart' show TestLabCreatePage;
import 'test_lab_repository.dart';

class TestLabHomePage extends ConsumerStatefulWidget {
  const TestLabHomePage({super.key});

  @override
  ConsumerState<TestLabHomePage> createState() => _TestLabHomePageState();
}

class _TestLabHomePageState extends ConsumerState<TestLabHomePage> {
  final TextEditingController _searchController = TextEditingController();

  String _search = '';
  String _category = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );

    if (mounted) {
      ref.invalidate(tlHomeProvider);
    }
  }

  Future<void> _refresh() async {
    await ref.refresh(tlHomeProvider.future);
  }

  bool _matches(TlCampaign campaign) {
    final query = _search.trim().toLowerCase();

    final name = campaign.name.toLowerCase();
    final city = campaign.text('city').toLowerCase();
    final category = (tlCategories[campaign.category] ?? campaign.category)
        .toLowerCase();

    final matchesSearch = query.isEmpty ||
        name.contains(query) ||
        city.contains(query) ||
        category.contains(query);

    final matchesCategory =
        _category == 'all' || campaign.category == _category;

    return matchesSearch && matchesCategory;
  }

  List<TlCampaign> _filter(List<TlCampaign> campaigns) {
    return campaigns.where(_matches).toList();
  }

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: TlUi.ink,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: TlUi.soft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _searchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TlUi.line),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _search = value);
        },
        decoration: InputDecoration(
          hintText: 'Rechercher un produit, une campagne...',
          hintStyle: const TextStyle(
            fontSize: 12,
            color: TlUi.soft,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: TlUi.soft,
            size: 20,
          ),
          suffixIcon: _search.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _search = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _categoryFilters(List<TlCampaign> campaigns) {
    final categories = <String>{
      'all',
      ...campaigns.map((c) => c.category),
    }.toList();

    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final value = categories[index];
          final selected = value == _category;

          final label = value == 'all'
              ? 'Toutes'
              : (tlCategories[value] ?? value);

          return ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) {
              setState(() => _category = value);
            },
            selectedColor: TlUi.iris.withValues(alpha: 0.12),
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? TlUi.iris : TlUi.soft,
            ),
            side: BorderSide(
              color: selected ? TlUi.iris : TlUi.line,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          );
        },
      ),
    );
  }

  Widget _intro(bool admin) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: TlUi.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: TlUi.iris.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.science_outlined,
                  color: TlUi.iris,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SONA TEST LAB',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: TlUi.ink,
                        letterSpacing: 0.4,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Le laboratoire de validation du marché',
                      style: TextStyle(
                        fontSize: 11,
                        color: TlUi.soft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          const Text(
            'Testez vos idées. Écoutez vos utilisateurs. '
            'Améliorez vos produits.',
            style: TextStyle(
              fontSize: 19,
              height: 1.35,
              fontWeight: FontWeight.w800,
              color: TlUi.ink,
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'Découvrez des expérimentations, participez à des tests '
            'réels et obtenez des retours pour mieux comprendre '
            'les attentes du marché.',
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: TlUi.soft,
            ),
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _introAction(
                  icon: Icons.explore_outlined,
                  label: 'Découvrir',
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _introAction(
                  icon: Icons.add_circle_outline_rounded,
                  label: 'Créer un test',
                  filled: true,
                  onTap: () => _open(const TestLabCreatePage()),
                ),
              ),
            ],
          ),
          if (admin) ...[
            const SizedBox(height: 12),
            Row(
              children: const [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 15,
                  color: TlUi.iris,
                ),
                SizedBox(width: 6),
                Text(
                  'Accès administrateur',
                  style: TextStyle(
                    color: TlUi.iris,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _introAction({
    required IconData icon,
    required String label,
    bool filled = false,
    VoidCallback? onTap,
  }) {
    return Material(
      color: filled ? TlUi.iris : TlUi.bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 12,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: filled ? Colors.white : TlUi.iris,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: filled ? Colors.white : TlUi.iris,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _campaignCard(TlCampaign campaign) {
    final category =
        tlCategories[campaign.category] ?? campaign.category;

    final status = tlStatuses[campaign.status] ?? campaign.status;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: () => _open(
            TestLabCampaignPage(id: campaign.id),
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: TlUi.line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: TlUi.iris.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.science_outlined,
                    color: TlUi.iris,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        campaign.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: TlUi.ink,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _tag(category),
                          _tag(campaign.text('city')),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: TlUi.iris,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              status,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: TlUi.soft,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: TlUi.soft,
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
      ),
    );
  }

  Widget _tag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: TlUi.bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text.isEmpty ? 'Non précisé' : text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: TlUi.soft,
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 32,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TlUi.line),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 35,
            color: TlUi.iris.withValues(alpha: 0.75),
          ),
          const SizedBox(height: 13),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: TlUi.ink,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: TlUi.soft,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 17),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(actionLabel),
              style: OutlinedButton.styleFrom(
                foregroundColor: TlUi.iris,
                side: const BorderSide(color: TlUi.iris),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _campaignList(
    List<TlCampaign> campaigns, {
    required String emptyTitle,
    required String emptyMessage,
    bool searchable = false,
    bool allowCreate = false,
  }) {
    final items = _filter(campaigns);

    return RefreshIndicator(
      color: TlUi.iris,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
        children: [
          if (searchable) ...[
            _searchField(),
            const SizedBox(height: 12),
            _categoryFilters(campaigns),
            const SizedBox(height: 17),
          ],
          if (items.isEmpty)
            _emptyState(
              icon: searchable ? Icons.search_off_rounded : Icons.science_outlined,
              title: _search.isNotEmpty
                  ? 'Aucun résultat'
                  : emptyTitle,
              message: _search.isNotEmpty
                  ? 'Essayez un autre mot-clé ou une autre catégorie.'
                  : emptyMessage,
              actionLabel: allowCreate ? 'Créer une campagne' : null,
              onAction: allowCreate
                  ? () => _open(const TestLabCreatePage())
                  : null,
            )
          else ...[
            _sectionTitle(
              searchable ? 'Campagnes disponibles' : 'Vos activités',
              subtitle: '${items.length} résultat(s)',
            ),
            for (final campaign in items)
              _campaignCard(campaign),
          ],
        ],
      ),
    );
  }

  Widget _moderationTab(
    List<TlCampaign> campaigns,
    dynamic repo,
  ) {
    return RefreshIndicator(
      color: TlUi.iris,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
        children: [
          _sectionTitle(
            'Modération',
            subtitle: 'Contrôle des campagnes signalées ou en attente.',
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: repo.reports(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: TlUi.iris,
                    ),
                  ),
                );
              }

              if (snapshot.hasError) {
                return _emptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'Impossible de charger les signalements',
                  message: 'Veuillez réessayer.',
                  actionLabel: 'Réessayer',
                  onAction: () {
                    setState(() {});
                  },
                );
              }

              final reports =
                  snapshot.data ?? const <Map<String, dynamic>>[];

              final pending = campaigns
                  .where((c) => c.status == 'pending_review')
                  .toList();

              if (reports.isEmpty && pending.isEmpty) {
                return _emptyState(
                  icon: Icons.verified_outlined,
                  title: 'Tout est à jour',
                  message: 'Aucune campagne en attente de validation.',
                );
              }

              return Column(
                children: [
                  if (pending.isNotEmpty) ...[
                    _sectionTitle('Campagnes à valider'),
                    for (final campaign in pending)
                      _campaignCard(campaign),
                  ],
                  if (reports.isNotEmpty) ...[
                    _sectionTitle('Signalements'),
                    for (final report in reports)
                      _reportCard(report, repo),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _reportCard(
    Map<String, dynamic> report,
    dynamic repo,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TlUi.line),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.flag_outlined,
            color: TlUi.coral,
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${report['reason'] ?? 'Signalement'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: TlUi.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Signalement à examiner',
                  style: TextStyle(
                    fontSize: 10,
                    color: TlUi.soft,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ouvrir la campagne',
            onPressed: () {
              final id = report['campaign_id'];
              if (id is String && id.isNotEmpty) {
                _open(TestLabCampaignPage(id: id));
              }
            },
            icon: const Icon(
              Icons.open_in_new_rounded,
              size: 19,
              color: TlUi.iris,
            ),
          ),
          IconButton(
            tooltip: 'Marquer comme traité',
            onPressed: () async {
              final id = report['id'];
              if (id is! String || id.isEmpty) return;

              try {
                await repo.resolve(id);

                if (mounted) {
                  ref.invalidate(tlHomeProvider);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Signalement traité.'),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Impossible de traiter ce signalement.'),
                    ),
                  );
                }
              }
            },
            icon: const Icon(
              Icons.check_circle_outline_rounded,
              size: 20,
              color: TlUi.iris,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(tlHomeProvider);
    final repo = ref.read(tlRepoProvider);

    return data.when(
      loading: () => const Scaffold(
        backgroundColor: TlUi.bg,
        body: Center(
          child: CircularProgressIndicator(color: TlUi.iris),
        ),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: TlUi.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 42,
                  color: TlUi.soft,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Connexion impossible',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: TlUi.ink,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Nous ne pouvons pas charger SONA TEST LAB. '
                  'Vérifiez votre connexion puis réessayez.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: TlUi.soft,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(tlHomeProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Réessayer'),
                  style: FilledButton.styleFrom(
                    backgroundColor: TlUi.iris,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (d) {
        final admin = d.admin;

        final discover = d.campaigns
            .where(
              (c) =>
                  c.status == 'recruiting' &&
                  c.ownerId != repo.uid,
            )
            .toList();

        final myCampaigns = d.campaigns
            .where((c) => c.ownerId == repo.uid)
            .toList();

        final myTests = d.campaigns
            .where((c) => d.mine.containsKey(c.id))
            .toList();

        return DefaultTabController(
          key: ValueKey(admin),
          length: admin ? 4 : 3,
          child: Scaffold(
            backgroundColor: TlUi.bg,
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              titleSpacing: 16,
              title: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SONA TEST LAB',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: TlUi.ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Tester. Comprendre. Améliorer.',
                    style: TextStyle(
                      fontSize: 10,
                      color: TlUi.soft,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Actualiser',
                  onPressed: () => ref.invalidate(tlHomeProvider),
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: TlUi.ink,
                  ),
                ),
                const SizedBox(width: 5),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: TlUi.iris,
                unselectedLabelColor: TlUi.soft,
                indicatorColor: TlUi.iris,
                indicatorWeight: 3,
                labelStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
                tabs: [
                  const Tab(text: 'Découvrir'),
                  const Tab(text: 'Mes campagnes'),
                  const Tab(text: 'Mes tests'),
                  if (admin) const Tab(text: 'Modération'),
                ],
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              backgroundColor: TlUi.iris,
              foregroundColor: Colors.white,
              elevation: 3,
              onPressed: () => _open(const TestLabCreatePage()),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text(
                'Créer un test',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  child: _intro(admin),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: [
                      _campaignList(
                        discover,
                        emptyTitle: 'Aucune campagne disponible',
                        emptyMessage:
                            'De nouvelles expérimentations seront '
                            'publiées prochainement.',
                        searchable: true,
                      ),
                      _campaignList(
                        myCampaigns,
                        emptyTitle: 'Vous n’avez pas encore de campagne',
                        emptyMessage:
                            'Présentez votre produit ou service et '
                            'commencez à recueillir des retours.',
                        allowCreate: true,
                      ),
                      _campaignList(
                        myTests,
                        emptyTitle: 'Aucune participation pour le moment',
                        emptyMessage:
                            'Découvrez les campagnes et postulez '
                            'pour participer à des tests.',
                      ),
                      if (admin)
                        _moderationTab(d.campaigns, repo),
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
