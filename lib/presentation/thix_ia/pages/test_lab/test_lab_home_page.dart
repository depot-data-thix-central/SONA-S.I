import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'test_lab_campaign_page.dart';
import 'test_lab_core.dart';
import 'test_lab_create_page.dart' hide TlCampaign, TlUi, tlCard, tlCategories, tlStatuses;
import 'test_lab_repository.dart';

class TestLabHomePage extends ConsumerWidget {
  const TestLabHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(tlHomeProvider);
    final repo = ref.read(tlRepoProvider);

    Future<void> open(Widget page) async {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
      ref.invalidate(tlHomeProvider);
    }

    Widget list(List<TlCampaign> items, String empty, [List<Widget> header = const []]) => RefreshIndicator(
          onRefresh: () => ref.refresh(tlHomeProvider.future),
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 90), children: [
            ...header,
            if (items.isEmpty) tlCard(Text(empty, style: const TextStyle(color: TlUi.soft))),
            for (final c in items)
              tlCard(ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.science_outlined, size: 20, color: TlUi.iris),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${tlCategories[c.category]} · ${c.text('city')} · ${tlStatuses[c.status]}'),
                trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                onTap: () => open(TestLabCampaignPage(id: c.id)),
              )),
          ]),
        );

    final admin = data.valueOrNull?.admin ?? false;
    return DefaultTabController(
      key: ValueKey(admin),
      length: admin ? 4 : 3,
      child: Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(
          backgroundColor: TlUi.bg,
          title: const Text('SONA TEST LAB', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          bottom: TabBar(
            isScrollable: true,
            labelColor: TlUi.iris,
            indicatorColor: TlUi.iris,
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
          onPressed: () => open(TestLabCreatePage()),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('Campagne'),
        ),
        body: data.when(
          loading: () => const Center(child: CircularProgressIndicator(color: TlUi.iris)),
          error: (e, _) => Center(child: TextButton(onPressed: () => ref.invalidate(tlHomeProvider), child: Text('$e\nRéessayer'))),
          data: (d) => TabBarView(children: [
            list(d.campaigns.where((c) => c.status == 'recruiting' && c.ownerId != repo.uid).toList(), 'Aucune campagne ouverte.'),
            list(d.campaigns.where((c) => c.ownerId == repo.uid).toList(), 'Créez votre première campagne.'),
            list(d.campaigns.where((c) => d.mine.containsKey(c.id)).toList(), 'Aucune participation.'),
            if (d.admin)
              FutureBuilder(
                future: repo.reports(),
                builder: (context, snap) => list(
                  d.campaigns.where((c) => c.status == 'pending_review').toList(),
                  'Aucune campagne à valider.',
                  [
                    for (final r in snap.data ?? const <Map<String, dynamic>>[])
                      tlCard(ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.flag_outlined, color: TlUi.coral),
                        title: Text('${r['reason']}'),
                        onTap: () => open(TestLabCampaignPage(id: r['campaign_id'] as String)),
                        trailing: IconButton(
                          tooltip: 'Traité',
                          icon: const Icon(Icons.check_rounded),
                          onPressed: () async {
                            await repo.resolve(r['id'] as String);
                            ref.invalidate(tlHomeProvider);
                          },
                        ),
                      )),
                  ],
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
