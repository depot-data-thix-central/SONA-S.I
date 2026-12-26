import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';
import 'test_lab_widgets.dart';

class TestLabCampaignPage extends ConsumerStatefulWidget {
  const TestLabCampaignPage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<TestLabCampaignPage> createState() => _CampaignState();
}

class _CampaignState extends ConsumerState<TestLabCampaignPage> {
  final _text = <String, TextEditingController>{};
  final _notes = <String, int>{};
  bool _consent = false, _busy = false;
  bool? _problem;

  TextEditingController _c(String k) => _text.putIfAbsent(k, TextEditingController.new);
  String _v(String k) => _c(k).text.trim();
  TlRepository get _repo => ref.read(tlRepoProvider);

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) ref.invalidate(tlDetailProvider(widget.id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Action impossible : $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(String label, VoidCallback? onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: FilledButton(
          onPressed: _busy ? null : onTap,
          style: FilledButton.styleFrom(backgroundColor: TlUi.iris),
          child: Text(label),
        ),
      );

  Widget _field(String key, String label, {int lines = 2}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: _c(key),
          maxLines: lines,
          maxLength: 800,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label, counterText: '', border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(tlDetailProvider(widget.id));
    return Scaffold(
      backgroundColor: TlUi.bg,
      appBar: AppBar(title: const Text('Campagne'), backgroundColor: TlUi.bg),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator(color: TlUi.iris)),
        error: (e, _) => Center(child: TextButton(onPressed: () => ref.invalidate(tlDetailProvider(widget.id)), child: Text('Erreur : $e\nRéessayer'))),
        data: (d) {
          final c = d.campaign;
          final owner = c.ownerId == _repo.uid;
          final editable = owner && const {'draft', 'pending_review', 'rejected'}.contains(c.status);
          final mine = d.applications.where((a) => a['tester_id'] == _repo.uid).firstOrNull;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              tlCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text('${c.text('product')} · ${tlStatuses[c.status]}', style: const TextStyle(color: TlUi.iris)),
                for (final e in {
                  'Description': c.text('description'),
                  'Test': tlTypes[c.text('test_type')] ?? '',
                  'Lieu': '${c.text('city')}, ${c.text('country')}',
                  'Places': '${c.seats}',
                  'Fin': c.text('ends_on'),
                  'Objectif': c.text('objective'),
                  'Instructions': c.text('instructions'),
                  'Récompense': c.text('reward'),
                  'Sécurité': c.text('safety_info'),
                  'Versions A/B': c.isAb ? '${c.text('variant_a')} / ${c.text('variant_b')}' : '',
                  'Note de modération': owner || d.admin ? c.text('moderation_note') : '',
                }.entries)
                  if (e.value.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${e.key} : ${e.value}')),
                const SizedBox(height: 8),
                TlMedia(folder: '${c.id}/product', canAdd: editable),
              ])),
              if (d.admin) ..._moderation(c),
              if (editable) ...[
                tlTitle('Test A/B (facultatif)'),
                _field('a', 'Nom de la version A', lines: 1),
                _field('b', 'Nom de la version B', lines: 1),
                _button('Enregistrer les versions', _v('a').isEmpty || _v('b').isEmpty ? null : () => _run(() => _repo.update(c.id, {'variant_a': _v('a'), 'variant_b': _v('b')}))),
              ],
              if (owner)
                ..._organizer(c, d.applications, d.feedback, d.analysis)
              else ...[
                ..._tester(c, mine, d.feedback.any((f) => f['tester_id'] == _repo.uid)),
                _field('report', 'Signaler un problème ou un abus'),
                TextButton.icon(
                  icon: const Icon(Icons.flag_outlined, size: 18, color: TlUi.coral),
                  label: const Text('Envoyer le signalement'),
                  onPressed: _busy || _v('report').isEmpty
                      ? null
                      : () => _run(() async {
                            await _repo.report(c.id, _v('report'));
                            _c('report').clear();
                          }),
                ),
              ],
            ]),
          );
        },
      ),
    );
  }

  List<Widget> _moderation(TlCampaign c) => [
        tlTitle('Modération'),
        _field('note', 'Motif (obligatoire pour refuser ou suspendre)'),
        if (c.status == 'pending_review') ...[
          _button('Approuver', () => _run(() => _repo.update(c.id, {'status': 'recruiting', 'moderation_note': ''}))),
          _button('Refuser', _v('note').isEmpty ? null : () => _run(() => _repo.update(c.id, {'status': 'rejected', 'moderation_note': _v('note')}))),
        ],
        if (c.status != 'suspended')
          _button('Suspendre', _v('note').isEmpty ? null : () => _run(() => _repo.update(c.id, {'status': 'suspended', 'moderation_note': _v('note')}))),
      ];

  List<Widget> _organizer(TlCampaign c, List<Map<String, dynamic>> apps, List<Map<String, dynamic>> feedback, String? analysis) {
    final next = const {
      'draft': ('recruiting', 'Soumettre à la modération'),
      'rejected': ('recruiting', 'Soumettre à nouveau'),
      'recruiting': ('testing', 'Démarrer le test'),
      'testing': ('completed', 'Clôturer la campagne'),
    }[c.status];
    final accepted = apps.where((a) => a['status'] == 'accepted').length;
    final stats = TlStats(feedback);
    return [
      if (next != null) _button(next.$2, () => _run(() => _repo.update(c.id, {'status': next.$1}))),
      tlTitle('Candidatures (${apps.length}) · retenus $accepted/${c.seats}'),
      for (final (i, a) in apps.indexed)
        tlCard(Row(children: [
          Expanded(child: Text('Candidat ${i + 1}${a['variant'] == null ? '' : ' (version ${a['variant']})'} : ${a['motivation']}')),
          if (a['status'] == 'pending' && c.status == 'recruiting') ...[
            IconButton(tooltip: 'Retenir', icon: const Icon(Icons.check_rounded, size: 20, color: TlUi.mint), onPressed: _busy ? null : () => _run(() => _repo.decide(a['id'] as String, 'accepted'))),
            IconButton(tooltip: 'Écarter', icon: const Icon(Icons.close_rounded, size: 20, color: TlUi.coral), onPressed: _busy ? null : () => _run(() => _repo.decide(a['id'] as String, 'rejected'))),
          ] else
            Text(const {'pending': 'En attente', 'accepted': 'Retenu', 'rejected': 'Écarté'}[a['status']] ?? '', style: const TextStyle(fontSize: 12, color: TlUi.soft)),
        ])),
      tlTitle('Résultats'),
      tlCard(Text(stats.lines().join('\n'), style: const TextStyle(height: 1.6))),
      if (c.isAb)
        for (final v in ['A', 'B'])
          tlCard(Text('Version $v : ${c.text('variant_${v.toLowerCase()}')}\n${TlStats(feedback.where((r) => r['variant'] == v).toList()).lines().join('\n')}')),
      if (stats.n < 30) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Petit échantillon : résultats indicatifs seulement.', style: TextStyle(color: TlUi.coral, fontSize: 12))),
      _button(analysis == null ? 'Analyser avec SONA IA' : 'Relancer l’analyse', stats.n < 3 ? null : () => _run(() => _repo.analyze(c.id))),
      if (analysis != null) tlCard(SelectableText(analysis)),
      _button('Exporter en PDF', stats.n == 0 ? null : () => _run(() => tlSharePdf(c, accepted, feedback, analysis))),
      tlTitle('Commentaires'),
      for (final r in feedback)
        tlCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Apprécié : ${r['liked']}\nÀ améliorer : ${r['improve']}'),
          TlMedia(folder: '${c.id}/feedback/${r['tester_id']}'),
        ])),
    ];
  }

  List<Widget> _tester(TlCampaign c, Map<String, dynamic>? mine, bool sent) {
    Widget note(String text) => tlCard(Text(text));
    if (mine == null) {
      if (c.status != 'recruiting') return [note('Le recrutement est fermé.')];
      return [
        tlTitle('Postuler'),
        _field('motivation', 'Pourquoi souhaitez-vous tester ?'),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _consent,
          onChanged: (v) => setState(() => _consent = v ?? false),
          title: const Text('J’ai lu les conditions et les informations de sécurité, et j’accepte de participer.', style: TextStyle(fontSize: 12.5)),
        ),
        _button('Envoyer ma candidature', _consent && _v('motivation').isNotEmpty ? () => _run(() => _repo.apply(c.id, _v('motivation'))) : null),
      ];
    }
    if (sent) return [note('Merci, votre avis a été enregistré.')];
    if (mine['status'] == 'rejected') return [note('Votre candidature n’a pas été retenue.')];
    if (mine['status'] != 'accepted') return [note('Candidature en attente.')];
    if (c.status != 'testing') return [note(c.status == 'recruiting' ? 'Vous êtes retenu. Le test n’a pas encore démarré.' : 'Ce test n’est pas ouvert.')];

    final ready = _notes.length == tlCriteria.length && _problem != null && _v('liked').isNotEmpty && _v('improve').isNotEmpty;
    return [
      if (mine['variant'] != null) note('Vous testez la version ${mine['variant']} : ${c.text('variant_${'${mine['variant']}'.toLowerCase()}')}'),
      tlTitle('Votre avis honnête'),
      for (final e in tlCriteria.entries)
        tlCard(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${e.value} (1 = faible, 5 = fort)'),
          Wrap(spacing: 6, children: [
            for (var v = 1; v <= 5; v++) ChoiceChip(label: Text('$v'), selected: _notes[e.key] == v, onSelected: (_) => setState(() => _notes[e.key] = v)),
          ]),
        ])),
      tlCard(Row(children: [
        const Expanded(child: Text('Avez-vous eu un problème ?')),
        for (final v in [true, false])
          Padding(padding: const EdgeInsets.only(left: 6), child: ChoiceChip(label: Text(v ? 'Oui' : 'Non'), selected: _problem == v, onSelected: (_) => setState(() => _problem = v))),
      ])),
      _field('liked', 'Ce que vous avez apprécié'),
      _field('improve', 'Ce qu’il faut améliorer (décrivez tout problème)'),
      _field('price', 'Prix que vous paieriez, en USD (facultatif)', lines: 1),
      TlMedia(folder: '${c.id}/feedback/${_repo.uid}', canAdd: true),
      _button('Envoyer mon avis', ready
          ? () => _run(() => _repo.sendFeedback({
                'campaign_id': c.id,
                ..._notes,
                'had_problem': _problem,
                'liked': _v('liked'),
                'improve': _v('improve'),
                'price': double.tryParse(_v('price').replaceAll(',', '.')),
              }))
          : null),
    ];
  }
}
