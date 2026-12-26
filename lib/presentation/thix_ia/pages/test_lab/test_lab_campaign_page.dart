Dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';
import 'test_lab_widgets.dart';

class TestLabCampaignPage extends ConsumerStatefulWidget {
  const TestLabCampaignPage({
    super.key,
    required this.id,
  });

  final String id;

  @override
  ConsumerState<TestLabCampaignPage> createState() => _CampaignState();
}

class _CampaignState extends ConsumerState<TestLabCampaignPage> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, int> _notes = {};

  bool _consent = false;
  bool _busy = false;
  bool? _problem;

  TextEditingController _c(String key) {
    return _text.putIfAbsent(key, TextEditingController.new);
  }

  String _v(String key) => _c(key).text.trim();

  TlRepository get _repo => ref.read(tlRepoProvider);

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _run(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      await action();

      if (!mounted) return;

      ref.invalidate(tlDetailProvider(widget.id));

      if (successMessage != null) {
        _message(successMessage);
      }
    } catch (e) {
      if (mounted) {
        _message('Action impossible : $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _button(
    String label,
    VoidCallback? onTap, {
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _busy ? null : onTap,
          icon: icon == null
              ? const SizedBox.shrink()
              : Icon(icon, size: 18),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF173B69),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFE7EAF0),
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    int lines = 2,
    int maxLength = 800,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: _c(key),
        maxLines: lines,
        maxLength: maxLength,
        keyboardType: keyboardType,
        onChanged: (_) {
          if (mounted) setState(() {});
        },
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: TlUi.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: TlUi.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: Color(0xFF173B69),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(tlDetailProvider(widget.id));

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FB),
      appBar: AppBar(
        title: const Text(
          'Campagne TEST LAB',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF173B69),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _busy
                ? null
                : () => ref.invalidate(tlDetailProvider(widget.id)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
            color: Color(0xFF173B69),
          ),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 40,
                  color: TlUi.soft,
                ),
                const SizedBox(height: 12),
                Text(
                  'Impossible de charger cette campagne.\n$e',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(tlDetailProvider(widget.id)),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (d) {
          final c = d.campaign;
          final owner = c.ownerId == _repo.uid;

          final editable = owner &&
              const {
                'draft',
                'pending_review',
                'rejected',
              }.contains(c.status);

          Map<String, dynamic>? mine;

          for (final application in d.applications) {
            if (application['tester_id'] == _repo.uid) {
              mine = application;
              break;
            }
          }

          final sent = d.feedback.any(
            (f) => f['tester_id'] == _repo.uid,
          );

          return Stack(
            children: [
              RefreshIndicator(
                color: const Color(0xFF173B69),
                onRefresh: () async {
                  ref.invalidate(tlDetailProvider(widget.id));
                  await ref.read(tlDetailProvider(widget.id).future);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _campaignHeader(c),

                      if (d.admin) ..._moderation(c),

                      if (editable) ...[
                        _sectionTitle('Configuration A/B'),
                        _field(
                          'a',
                          'Nom de la version A',
                          lines: 1,
                        ),
                        _field(
                          'b',
                          'Nom de la version B',
                          lines: 1,
                        ),
                        _button(
                          'Enregistrer les versions',
                          _v('a').isEmpty || _v('b').isEmpty
                              ? null
                              : () => _run(
                                    () => _repo.update(c.id, {
                                      'variant_a': _v('a'),
                                      'variant_b': _v('b'),
                                    }),
                                    successMessage:
                                        'Versions enregistrées.',
                                  ),
                          icon: Icons.save_outlined,
                        ),
                      ],

                      if (owner)
                        ..._organizer(
                          c,
                          d.applications,
                          d.feedback,
                          d.analysis,
                        )
                      else ...[
                        ..._tester(c, mine, sent),
                        if (c.status != 'suspended' &&
                            c.status != 'completed') ...[
                          _sectionTitle('Signalement'),
                          _field(
                            'report',
                            'Décrivez le problème ou l’abus',
                          ),
                          TextButton.icon(
                            onPressed: _busy || _v('report').isEmpty
                                ? null
                                : () => _run(
                                      () async {
                                        await _repo.report(
                                          c.id,
                                          _v('report'),
                                        );
                                        _c('report').clear();
                                      },
                                      successMessage:
                                          'Signalement transmis.',
                                    ),
                            icon: const Icon(
                              Icons.flag_outlined,
                              color: TlUi.coral,
                              size: 18,
                            ),
                            label: const Text(
                              'Envoyer le signalement',
                            ),
                          ),
                        ],
                      ],

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),

              if (_busy)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: Color(0xFF173B69),
                    backgroundColor: Color(0xFFE8EDF4),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ============================================================
  // CAMPAIGN HEADER + PRODUCT GALLERY
  // ============================================================

  Widget _campaignHeader(TlCampaign c) {
    final status = tlStatuses[c.status] ?? c.status;

    final details = <String, String>{
      'Description': c.text('description'),
      'Test': tlTypes[c.text('test_type')] ?? '',
      'Lieu': [
        c.text('city'),
        c.text('country'),
      ].where((e) => e.isNotEmpty).join(', '),
      'Places disponibles': '${c.seats}',
      'Date de fin': c.text('ends_on'),
      'Objectif': c.text('objective'),
      'Instructions': c.text('instructions'),
      'Récompense': c.text('reward'),
      'Sécurité': c.text('safety_info'),
      'Versions A/B': c.isAb
          ? '${c.text('variant_a')} / ${c.text('variant_b')}'
          : '',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TlUi.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.science_outlined,
                color: Color(0xFF173B69),
                size: 21,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SONA TEST LAB',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    color: Color(0xFF173B69),
                  ),
                ),
              ),
              _statusChip(status),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            c.name,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w900,
              color: Color(0xFF172B45),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            c.text('product'),
            style: const TextStyle(
              fontSize: 13,
              color: TlUi.soft,
            ),
          ),
          const Divider(height: 25),

          for (final entry in details.entries)
            if (entry.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: TlUi.soft,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Color(0xFF26364B),
                      ),
                    ),
                  ],
                ),
              ),

          const Divider(height: 18),

          Row(
            children: [
              const Icon(
                Icons.photo_library_outlined,
                size: 19,
                color: Color(0xFF173B69),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Photos et vidéos du produit',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          TlProductGallery(
            key: ValueKey(c.id),
            folder: '${c.id}/product',
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF173B69),
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 17, 2, 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: Color(0xFF173B69),
        ),
      ),
    );
  }

  // ============================================================
  // MODERATION
  // ============================================================

  List<Widget> _moderation(TlCampaign c) {
    return [
      _sectionTitle('Modération administrative'),
      _field(
        'note',
        'Motif de refus ou de suspension',
      ),

      if (c.status == 'pending_review') ...[
        _button(
          'Approuver la campagne',
          () => _run(
            () => _repo.update(c.id, {
              'status': 'recruiting',
              'moderation_note': '',
            }),
            successMessage: 'Campagne approuvée.',
          ),
          icon: Icons.check_circle_outline,
        ),
        _button(
          'Refuser la campagne',
          _v('note').isEmpty
              ? null
              : () => _run(
                    () => _repo.update(c.id, {
                      'status': 'rejected',
                      'moderation_note': _v('note'),
                    }),
                    successMessage: 'Campagne refusée.',
                  ),
          icon: Icons.cancel_outlined,
        ),
      ],

      if (c.status != 'suspended' &&
          c.status != 'completed')
        _button(
          'Suspendre la campagne',
          _v('note').isEmpty
              ? null
              : () => _run(
                    () => _repo.update(c.id, {
                      'status': 'suspended',
                      'moderation_note': _v('note'),
                    }),
                    successMessage: 'Campagne suspendue.',
                  ),
          icon: Icons.pause_circle_outline,
        ),

      if (c.status == 'suspended')
        const Text(
          'Cette campagne est suspendue. Sa réactivation nécessite une action administrative dédiée.',
          style: TextStyle(
            fontSize: 12,
            color: TlUi.coral,
          ),
        ),
    ];
  }

  // ============================================================
  // ORGANIZER DASHBOARD
  // ============================================================

  List<Widget> _organizer(
    TlCampaign c,
    List<Map<String, dynamic>> apps,
    List<Map<String, dynamic>> feedback,
    String? analysis,
  ) {
    final next = const {
      'draft': (
        'pending_review',
        'Soumettre à la modération',
      ),
      'rejected': (
        'pending_review',
        'Soumettre à nouveau',
      ),
      'recruiting': (
        'testing',
        'Démarrer le test',
      ),
      'testing': (
        'completed',
        'Clôturer la campagne',
      ),
    }[c.status];

    final accepted = apps.where(
      (a) => a['status'] == 'accepted',
    ).length;

    final pending = apps.where(
      (a) => a['status'] == 'pending',
    ).length;

    final available = (c.seats - accepted).clamp(0, c.seats);

    final stats = TlStats(feedback);

    return [
      _sectionTitle('Gestion de la campagne'),

      if (c.status == 'pending_review')
        _info(
          'Votre campagne est en attente de validation administrative.',
          Icons.hourglass_top_rounded,
        ),

      if (c.status == 'rejected')
        _warning(
          'Votre campagne a été refusée. Consultez la note de modération avant de la soumettre à nouveau.',
        ),

      if (c.status == 'recruiting')
        _info(
          '$pending candidature(s) en attente · $available place(s) encore disponible(s).',
          Icons.people_outline,
        ),

      if (next != null)
        _button(
          next.$2,
          () => _run(
            () => _repo.update(c.id, {
              'status': next.$1,
            }),
            successMessage: next.$1 == 'pending_review'
                ? 'Campagne soumise à la modération.'
                : next.$1 == 'testing'
                    ? 'Phase de test démarrée.'
                    : 'Campagne clôturée.',
          ),
          icon: Icons.arrow_forward_rounded,
        ),

      _sectionTitle(
        'Candidatures (${apps.length}) · retenus $accepted/${c.seats}',
      ),

      if (apps.isEmpty)
        _empty('Aucune candidature reçue pour le moment.'),

      for (final (index, application) in apps.indexed)
        _applicationCard(
          index: index,
          application: application,
          campaign: c,
          accepted: accepted,
        ),

      _sectionTitle('Résultats du test'),

      _statsCard(stats),

      if (c.isAb) ...[
        _sectionTitle('Comparaison A/B'),
        for (final variant in ['A', 'B'])
          _variantCard(variant, c, feedback),
      ],

      if (stats.n < 30)
        _warning(
          'Petit échantillon : les résultats sont indicatifs et ne doivent pas être généralisés à l’ensemble du marché.',
        ),

      _button(
        analysis == null
            ? 'Analyser avec SONA IA'
            : 'Relancer l’analyse SONA IA',
        stats.n < 3 ||
                (c.status != 'completed' && c.status != 'testing')
            ? null
            : () => _run(
                  () => _repo.analyze(c.id),
                  successMessage: 'Analyse demandée à SONA IA.',
                ),
        icon: Icons.auto_awesome_outlined,
      ),

      if (analysis != null) ...[
        _sectionTitle('Analyse SONA IA'),
        tlCard(
          SelectableText(
            analysis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.55,
              color: Color(0xFF26364B),
            ),
          ),
        ),
      ],

      _button(
        'Exporter le rapport PDF',
        stats.n == 0
            ? null
            : () => _run(
                  () => tlSharePdf(
                    c,
                    accepted,
                    feedback,
                    analysis,
                  ),
                ),
        icon: Icons.picture_as_pdf_outlined,
      ),

      _sectionTitle('Retours des participants'),

      if (feedback.isEmpty)
        _empty('Les retours apparaîtront ici après les tests.'),

      for (final row in feedback)
        _feedbackCard(c, row),
    ];
  }

  Widget _applicationCard({
    required int index,
    required Map<String, dynamic> application,
    required TlCampaign campaign,
    required int accepted,
  }) {
    final status = application['status']?.toString() ?? 'pending';

    final canDecide = status == 'pending' &&
        campaign.status == 'recruiting';

    final hasRoom = accepted < campaign.seats;

    final statusLabels = const {
      'pending': 'En attente',
      'accepted': 'Retenu',
      'rejected': 'Écarté',
    };

    return tlCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 17,
                backgroundColor: Color(0xFFEAF0F8),
                child: Icon(
                  Icons.person_outline,
                  color: Color(0xFF173B69),
                  size: 19,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Candidat ${index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                statusLabels[status] ?? status,
                style: TextStyle(
                  color: status == 'accepted'
                      ? TlUi.mint
                      : status == 'rejected'
                          ? TlUi.coral
                          : TlUi.soft,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          if (application['variant'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Version : ${application['variant']}',
                style: const TextStyle(
                  fontSize: 11,
                  color: TlUi.soft,
                ),
              ),
            ),

          const SizedBox(height: 9),

          Text(
            application['motivation']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
            ),
          ),

          if (canDecide) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy || !hasRoom
                        ? null
                        : () => _run(
                              () => _repo.decide(
                                application['id'] as String,
                                'accepted',
                              ),
                              successMessage: 'Candidat retenu.',
                            ),
                    icon: const Icon(Icons.check, size: 17),
                    label: const Text('Retenir'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _run(
                              () => _repo.decide(
                                application['id'] as String,
                                'rejected',
                              ),
                              successMessage: 'Candidature refusée.',
                            ),
                    icon: const Icon(Icons.close, size: 17),
                    label: const Text('Écarter'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TlUi.coral,
                    ),
                  ),
                ),
              ],
            ),

            if (!hasRoom)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text(
                  'Toutes les places sont attribuées.',
                  style: TextStyle(
                    fontSize: 10,
                    color: TlUi.coral,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statsCard(TlStats stats) {
    return tlCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Indicateurs de validation',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '${stats.score}/100',
                style: const TextStyle(
                  color: Color(0xFF173B69),
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final line in stats.lines())
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                line,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Color(0xFF344258),
                ),
              ),
            ),
          const Divider(),
          const Text(
            'Score exploratoire uniquement. Il ne représente pas une probabilité de réussite commerciale.',
            style: TextStyle(
              fontSize: 10,
              color: TlUi.soft,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _variantCard(
    String variant,
    TlCampaign campaign,
    List<Map<String, dynamic>> feedback,
  ) {
    final rows = feedback.where(
      (r) => r['variant']?.toString().toUpperCase() == variant,
    ).toList();

    return tlCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Version $variant',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF173B69),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            campaign.text('variant_${variant.toLowerCase()}'),
            style: const TextStyle(fontSize: 12),
          ),
          const Divider(height: 20),
          for (final line in TlStats(rows).lines())
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                line,
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _feedbackCard(
    TlCampaign campaign,
    Map<String, dynamic> row,
  ) {
    final testerId = row['tester_id']?.toString() ?? '';

    return tlCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (row['variant'] != null)
            Text(
              'Version ${row['variant']}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF173B69),
                fontSize: 12,
              ),
            ),
          const SizedBox(height: 7),
          Text(
            'Apprécié : ${row['liked'] ?? 'Non renseigné'}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            'À améliorer : ${row['improve'] ?? 'Non renseigné'}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            'Problème signalé : ${row['had_problem'] == true ? 'Oui' : row['had_problem'] == false ? 'Non' : 'Non renseigné'}',
            style: const TextStyle(
              fontSize: 11,
              color: TlUi.soft,
            ),
          ),
          if (testerId.isNotEmpty)
            TlMedia(
              folder: '${campaign.id}/feedback/$testerId',
            ),
        ],
      ),
    );
  }

  // ============================================================
  // TESTER EXPERIENCE
  // ============================================================

  List<Widget> _tester(
    TlCampaign c,
    Map<String, dynamic>? mine,
    bool sent,
  ) {
    Widget note(String text) => tlCard(
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
            ),
          ),
        );

    if (mine == null) {
      if (c.status != 'recruiting') {
        return [note('Le recrutement est fermé.')];
      }

      return [
        _sectionTitle('Participer à ce test'),

        _field(
          'motivation',
          'Pourquoi souhaitez-vous tester ce produit ou service ?',
        ),

        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _consent,
          onChanged: _busy
              ? null
              : (value) => setState(
                    () => _consent = value ?? false,
                  ),
          title: const Text(
            'J’ai lu les conditions de participation et les informations de sécurité. '
            'Je consens à participer volontairement.',
            style: TextStyle(fontSize: 12),
          ),
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: const Color(0xFF173B69),
        ),

        _button(
          'Envoyer ma candidature',
          _consent && _v('motivation').isNotEmpty
              ? () => _run(
                    () => _repo.apply(
                      c.id,
                      _v('motivation'),
                    ),
                    successMessage: 'Candidature envoyée.',
                  )
              : null,
          icon: Icons.send_outlined,
        ),
      ];
    }

    if (sent) {
      return [
        _info(
          'Merci ! Votre avis a été enregistré.',
          Icons.check_circle_outline,
        ),
      ];
    }

    if (mine['status'] == 'rejected') {
      return [note('Votre candidature n’a pas été retenue.')];
    }

    if (mine['status'] != 'accepted') {
      return [
        _info(
          'Votre candidature est en attente de décision.',
          Icons.hourglass_empty_rounded,
        ),
      ];
    }

    if (c.status != 'testing') {
      return [
        _info(
          c.status == 'recruiting'
              ? 'Vous êtes retenu. Le test n’a pas encore démarré.'
              : 'La phase de test n’est pas actuellement ouverte.',
          Icons.info_outline,
        ),
      ];
    }

    final ready = tlCriteria.keys.every(
          (key) => _notes[key] != null,
        ) &&
        _problem != null &&
        _v('liked').isNotEmpty &&
        _v('improve').isNotEmpty;

    return [
      _sectionTitle('Votre expérience de test'),

      if (mine['variant'] != null)
        note(
          'Vous testez la version ${mine['variant']} : '
          '${c.text('variant_${mine['variant'].toString().toLowerCase()}')}',
        ),

      _sectionTitle('Évaluation du produit'),

      for (final entry in tlCriteria.entries)
        tlCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                '1 = Très faible · 5 = Excellent',
                style: TextStyle(
                  fontSize: 10,
                  color: TlUi.soft,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                children: [
                  for (var value = 1; value <= 5; value++)
                    ChoiceChip(
                      label: Text('$value'),
                      selected: _notes[entry.key] == value,
                      onSelected: _busy
                          ? null
                          : (_) => setState(
                                () => _notes[entry.key] = value,
                              ),
                      selectedColor: const Color(0xFFDCE8F7),
                      labelStyle: TextStyle(
                        color: _notes[entry.key] == value
                            ? const Color(0xFF173B69)
                            : TlUi.soft,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

      tlCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Avez-vous rencontré un problème ?',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final value in [true, false])
                  ChoiceChip(
                    label: Text(value ? 'Oui' : 'Non'),
                    selected: _problem == value,
                    onSelected: _busy
                        ? null
                        : (_) => setState(
                              () => _problem = value,
                            ),
                  ),
              ],
            ),
          ],
        ),
      ),

      _field(
        'liked',
        'Ce que vous avez apprécié',
      ),

      _field(
        'improve',
        'Ce qu’il faut améliorer ou corriger',
      ),

      _field(
        'price',
        'Prix que vous seriez prêt à payer (USD, facultatif)',
        lines: 1,
        maxLength: 20,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
        ),
      ),

      _sectionTitle('Photos et vidéos de votre expérience'),

      TlMedia(
        folder: '${c.id}/feedback/${_repo.uid}',
        canAdd: true,
      ),

      const SizedBox(height: 12),

      _button(
        'Envoyer mon avis',
        ready ? () => _submitFeedback(c) : null,
        icon: Icons.send_rounded,
      ),

      if (!ready)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Veuillez compléter les quatre notes, indiquer si vous avez rencontré un problème et renseigner vos deux commentaires.',
            style: TextStyle(
              fontSize: 10,
              color: TlUi.soft,
            ),
          ),
        ),
    ];
  }

  Future<void> _submitFeedback(TlCampaign c) async {
    if (_busy) return;

    final priceText = _v('price').replaceAll(',', '.');
    final price = priceText.isEmpty ? null : double.tryParse(priceText);

    if (priceText.isNotEmpty &&
        (price == null || !price.isFinite || price < 0)) {
      _message('Veuillez saisir un prix valide.');
      return;
    }

    await _run(
      () => _repo.sendFeedback({
        'campaign_id': c.id,
        ..._notes,
        'had_problem': _problem,
        'liked': _v('liked'),
        'improve': _v('improve'),
        'price': price,
      }),
      successMessage: 'Merci ! Votre avis a été enregistré.',
    );
  }

  // ============================================================
  // SMALL UI HELPERS
  // ============================================================

  Widget _info(String message, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: const Color(0xFF173B69),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF173B69),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _warning(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline,
            color: Color(0xFFB66A20),
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11,
                height: 1.4,
                color: Color(0xFF80501F),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        style: const TextStyle(
          color: TlUi.soft,
          fontSize: 12,
        ),
      ),
    );
  }
}

// ============================================================
// PRODUCT IMAGE GALLERY
// ============================================================

class TlProductGallery extends ConsumerStatefulWidget {
  const TlProductGallery({
    super.key,
    required this.folder,
  });

  final String folder;

  @override
  ConsumerState<TlProductGallery> createState() =>
      _TlProductGalleryState();
}

class _TlProductGalleryState
    extends ConsumerState<TlProductGallery> {
  late Future<List<({String name, String url})>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TlProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.folder != widget.folder) {
      _load();
    }
  }

  void _load() {
    _future = ref.read(tlRepoProvider).media(widget.folder);
  }

  void _refresh() {
    setState(_load);
  }

  void _openImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              InteractiveViewer(
                minScale: 0.7,
                maxScale: 4,
                child: Center(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      height: 250,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(
                  Icons.close,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<({String name, String url})>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF173B69),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  color: Color(0xFFB66A20),
                  size: 19,
                ),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Impossible de charger les photos du produit.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF80501F),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Réessayer',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          );
        }

        final media = snapshot.data ?? [];

        final images = media.where((item) {
          final name = item.name.toLowerCase();

          return name.endsWith('.jpg') ||
              name.endsWith('.jpeg') ||
              name.endsWith('.png') ||
              name.endsWith('.webp');
        }).toList();

        if (images.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 25),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F8FB),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: TlUi.line),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.photo_library_outlined,
                  size: 32,
                  color: TlUi.soft,
                ),
                SizedBox(height: 8),
                Text(
                  'Aucune photo disponible.',
                  style: TextStyle(
                    fontSize: 12,
                    color: TlUi.soft,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${images.length} photo(s)',
              style: const TextStyle(
                color: TlUi.soft,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 9),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: images.length,
              gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1,
              ),
              itemBuilder: (context, index) {
                final item = images[index];

                return GestureDetector(
                  onTap: () => _openImage(item.url),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          item.url,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;

                            return Container(
                              color: const Color(0xFFF0F3F8),
                              child: const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF173B69),
                                  ),
                                ),
                              ),
                            );
                          },
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFFF0F3F8),
                            child: const Icon(
                              Icons.broken_image_outlined,
                              color: TlUi.soft,
                            ),
                          ),
                        ),
                        const Positioned(
                          right: 6,
                          bottom: 6,
                          child: Icon(
                            Icons.zoom_in,
                            color: Colors.white,
                            size: 20,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                blurRadius: 5,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
