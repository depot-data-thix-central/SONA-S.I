// ============================================================================
// SONA TEST LAB — Détail de campagne · Édition Ultra Avancée
// Fichier : test_lab_campaign_page.dart  (remplacement direct)
//
// Dépendances : flutter_riverpod, video_player (+ vos modules core/repo/widgets)
//
// Nouveautés : hero dégradé avec badges live (places, deadline J-x), galerie
// photos + vidéos (visionneuse plein écran avec navigation, lecteur vidéo avec
// seek/mute), timeline de statut animée, dashboard organisateur (anneau de
// score, barres par critère, prix moyen, taux de problèmes, comparaison A/B
// avec meneur), candidatures filtrables, formulaire testeur (étoiles animées,
// progression live, consentement), modération avec confirmations, squelettes
// shimmer, export PDF & analyse SONA IA conservés à l’identique.
// ============================================================================

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import 'test_lab_core.dart';
import 'test_lab_repository.dart';
import 'test_lab_widgets.dart';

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
  static const amberInk = Color(0xFF775B2A);
}

const Map<String, Color> _statusColors = {
  'draft': _C.steel,
  'pending_review': _C.amber,
  'recruiting': _C.teal,
  'testing': _C.blue,
  'completed': _C.navy,
  'closed': _C.steel,
  'rejected': TlUi.coral,
  'suspended': TlUi.coral,
};

const Map<String, IconData> _statusIcons = {
  'draft': Icons.edit_note_outlined,
  'pending_review': Icons.hourglass_top_rounded,
  'recruiting': Icons.person_search_rounded,
  'testing': Icons.science_outlined,
  'completed': Icons.verified_rounded,
  'closed': Icons.lock_outline_rounded,
  'rejected': Icons.block_rounded,
  'suspended': Icons.gpp_bad_outlined,
};

const List<String> _noteLabels = [
  '', 'Très faible', 'Faible', 'Moyen', 'Bien', 'Excellent',
];

// ─────────────────────────────── Page ───────────────────────────────────────

class TestLabCampaignPage extends ConsumerStatefulWidget {
  const TestLabCampaignPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<TestLabCampaignPage> createState() => _CampaignState();
}

class _CampaignState extends ConsumerState<TestLabCampaignPage> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, int> _notes = {};
  final ScrollController _scroll = ScrollController();

  bool _consent = false;
  bool _busy = false;
  bool? _problem;
  String _appFilter = 'all';
  int? _splitEdit;
  int _refreshTick = 0;

  TextEditingController _c(String key, {String initial = ''}) =>
      _text.putIfAbsent(key, () => TextEditingController(text: initial));

  String _v(String key) => _c(key).text.trim();

  TlRepository get _repo => ref.read(tlRepoProvider);

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  // ─────────────────────────── Utilitaires ──────────────────────────────────

  void _message(String message, {Color? color, IconData? icon}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 9),
            ],
            Expanded(
                child: Text(message, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color ?? _C.navyDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<bool> _confirm(
      String title, String message, String confirmLabel, Color color) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title,
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: TlUi.ink)),
        content: Text(message,
            style:
                const TextStyle(fontSize: 12.5, height: 1.5, color: TlUi.soft)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler',
                style: TextStyle(
                    color: _C.steel,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _run(Future<void> Function() action,
      {String? successMessage}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ref.invalidate(tlDetailProvider(widget.id));
      if (successMessage != null) {
        _message(successMessage, icon: Icons.check_circle_outline_rounded);
      }
    } catch (e) {
      _message('Action impossible : $e', color: TlUi.coral);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshTick++);
    ref.invalidate(tlDetailProvider(widget.id));
    try {
      await ref.read(tlDetailProvider(widget.id).future);
    } catch (_) {
      _message('Actualisation impossible.', color: TlUi.coral);
    }
  }

  double? _avg(List<Map<String, dynamic>> rows, String key,
      {bool positiveOnly = false}) {
    final vals = <double>[
      for (final r in rows)
        if (r[key] is num && (!positiveOnly || (r[key] as num) > 0))
          (r[key] as num).toDouble(),
    ];
    if (vals.isEmpty) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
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
    return (label: 'J-$days', color: _C.gold);
  }

  // ─────────────────────────── Build ────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(tlDetailProvider(widget.id));

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: TlUi.bg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: _C.navy,
          title: const Text('Campagne TEST LAB',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5)),
          actions: [
            IconButton(
              tooltip: 'Copier la référence',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: widget.id));
                _message('Référence copiée.', icon: Icons.copy_rounded);
              },
              icon: const Icon(Icons.tag_rounded, size: 20, color: _C.steel),
            ),
            IconButton(
              tooltip: 'Actualiser',
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 21, color: _C.steel),
            ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: TlUi.line),
          ),
        ),
        body: detail.when(
          loading: _loadingView,
          error: (e, _) => _errorView('$e'),
          data: _dataView,
        ),
      ),
    );
  }

  Widget _loadingView() {
    return ListView(
      padding: const EdgeInsets.all(15),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _ShimmerBox(height: 170, radius: 20),
                const SizedBox(height: 14),
                const _ShimmerBox(height: 220, radius: 18),
                const SizedBox(height: 14),
                _shimmerCard(),
                const SizedBox(height: 14),
                _shimmerCard(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _shimmerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TlUi.line),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ShimmerBox(height: 15, radius: 6),
          SizedBox(height: 10),
          _ShimmerBox(height: 11, radius: 6),
          SizedBox(height: 8),
          FractionallySizedBox(
              widthFactor: 0.65, child: _ShimmerBox(height: 11, radius: 6)),
        ],
      ),
    );
  }

  Widget _errorView(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: TlUi.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 62, height: 62,
                  decoration: const BoxDecoration(
                      color: _C.tile, shape: BoxShape.circle),
                  child: const Icon(Icons.cloud_off_outlined,
                      size: 30, color: _C.steel),
                ),
                const SizedBox(height: 13),
                const Text('Impossible de charger cette campagne.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: TlUi.ink)),
                const SizedBox(height: 6),
                Text(error,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, height: 1.5, color: TlUi.soft)),
                const SizedBox(height: 15),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(tlDetailProvider(widget.id)),
                  style: FilledButton.styleFrom(
                    backgroundColor: _C.navy,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Réessayer',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dataView(dynamic d) {
    final c = d.campaign as TlCampaign;
    final apps = (d.applications as List).cast<Map<String, dynamic>>();
    final feedback = (d.feedback as List).cast<Map<String, dynamic>>();
    final analysis = d.analysis as String?;
    final admin = d.admin == true;
    final owner = c.ownerId == _repo.uid;

    final editable = owner &&
        const {'draft', 'pending_review', 'rejected'}.contains(c.status);

    Map<String, dynamic>? mine;
    for (final application in apps) {
      if (application['tester_id'] == _repo.uid) {
        mine = application;
        break;
      }
    }
    final sent = feedback.any((f) => f['tester_id'] == _repo.uid);
    final accepted = apps.where((a) => a['status'] == 'accepted').length;

    final sections = <Widget>[
      _hero(c, owner, accepted),
      if (const {'rejected', 'suspended'}.contains(c.status) &&
          c.text('moderation_note').isNotEmpty)
        _banner(
          c.status == 'rejected' ? TlUi.coral : _C.amber,
          c.status == 'rejected'
              ? Icons.block_rounded
              : Icons.gpp_bad_outlined,
          c.status == 'rejected'
              ? 'Campagne refusée par la modération'
              : 'Campagne suspendue',
          c.text('moderation_note'),
        ),
      if (owner) _timeline(c.status),
      _galleryCard(c),
      _textCard(Icons.description_outlined, _C.blue, 'Description du produit',
          c.text('description')),
      _detailsCard(c, accepted),
      _textCard(Icons.track_changes_outlined, _C.teal, 'Objectif du test',
          c.text('objective')),
      _textCard(Icons.assignment_outlined, _C.steel,
          'Instructions pour les testeurs', c.text('instructions')),
      if (c.text('reward').isNotEmpty) _rewardCard(c),
      _safetyCard(c),
      if (c.isAb && !editable) _abPublicCard(c),
    ];

    if (admin) sections.addAll(_moderation(c));

    if (editable) sections.addAll(_abConfig(c));

    if (owner) {
      sections.addAll(_organizer(c, apps, feedback, analysis, accepted));
    } else {
      sections.addAll(_tester(c, mine, sent));
      if (c.status != 'suspended' && c.status != 'completed') {
        sections.addAll(_reportSection(c));
      }
    }

    sections.add(const SizedBox(height: 8));
    sections.add(const Text(
      'SONA TEST LAB — Les retours sont exploratoires et ne constituent pas une garantie de réussite commerciale.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 10.5, height: 1.5, color: TlUi.soft),
    ));

    return Stack(
      children: [
        RefreshIndicator(
          color: _C.navy,
          backgroundColor: Colors.white,
          onRefresh: _refresh,
          child: Scrollbar(
            controller: _scroll,
            thickness: 6,
            radius: const Radius.circular(8),
            thumbColor: _C.navy.withOpacity(0.3),
            child: SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 30),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < sections.length; i++)
                        _reveal(i, sections[i]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_busy)
          const Positioned(
            top: 0, left: 0, right: 0,
            child: LinearProgressIndicator(
              minHeight: 3,
              color: _C.goldDeep,
              backgroundColor: Color(0xFFE8EDF4),
            ),
          ),
      ],
    );
  }

  Widget _reveal(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + min(i, 8) * 50),
      curve: Curves.easeOutCubic,
      builder: (_, v, ch) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: ch),
      ),
      child: child,
    );
  }

  // ─────────────────────────── Hero & entête ────────────────────────────────

  Widget _hero(TlCampaign c, bool owner, int accepted) {
    final statusColor = _statusColors[c.status] ?? TlUi.soft;
    final deadline = _deadline(c);
    final available = (c.seats - accepted).clamp(0, c.seats);
    final lieu =
        [c.text('city'), c.text('country')].where((e) => e.isNotEmpty).join(', ');
    final type = c.text('test_type');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 15),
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
            right: -26, top: -34,
            child: Container(
              width: 115, height: 115,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05)),
            ),
          ),
          Positioned(
            left: -16, bottom: -42,
            child: Container(
              width: 88, height: 88,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: _C.gold.withOpacity(0.09)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.biotech_outlined, color: _C.gold, size: 16),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text('SONA TEST LAB',
                        style: TextStyle(
                            color: _C.gold,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: statusColor.withOpacity(0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_statusIcons[c.status] ?? Icons.help_outline,
                            size: 12, color: statusColor),
                        const SizedBox(width: 4),
                        Text(tlStatuses[c.status] ?? c.status,
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: statusColor)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(c.name,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      height: 1.25)),
              const SizedBox(height: 5),
              Text(c.text('product'),
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 12.5,
                      height: 1.4)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 7, runSpacing: 7,
                children: [
                  if (owner)
                    _heroPill(Icons.star_rounded, 'Votre campagne',
                        highlight: true),
                  if (lieu.isNotEmpty)
                    _heroPill(Icons.location_on_outlined, lieu),
                  _heroPill(Icons.groups_outlined,
                      '$available/${c.seats} places'),
                  if (deadline != null)
                    _heroPill(Icons.timer_outlined, deadline.label,
                        highlight: true),
                  if (type.isNotEmpty)
                    _heroPill(Icons.science_outlined,
                        tlTypes[type] ?? type),
                  if (c.isAb)
                    _heroPill(Icons.compare_arrows_rounded, 'Test A/B'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroPill(IconData icon, String label, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? _C.gold.withOpacity(0.18)
            : Colors.white.withOpacity(0.11),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: highlight
                ? _C.gold.withOpacity(0.45)
                : Colors.white.withOpacity(0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _C.gold),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _timeline(String status) {
    const order = ['draft', 'pending_review', 'recruiting', 'testing', 'completed'];
    const labels = ['Brouillon', 'Revue', 'Recrutement', 'Test', 'Clôturé'];
    final idx = order.indexOf(status);
    if (idx < 0) return const SizedBox.shrink();
    final progress = idx / (order.length - 1);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TlUi.line),
      ),
      child: SizedBox(
        height: 52,
        child: Stack(
          children: [
            Positioned(
              left: 24, right: 24, top: 11,
              child: Container(height: 2.5, color: TlUi.line),
            ),
            Positioned(
              left: 24, right: 24, top: 11,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: Container(height: 2.5, color: _C.teal),
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < order.length; i++)
                  Expanded(
                    child: Column(
                      children: [
                        Container(
                          width: 24, height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < idx
                                ? _C.teal
                                : i == idx
                                    ? _C.navy
                                    : Colors.white,
                            border: Border.all(
                              color: i < idx
                                  ? _C.teal
                                  : i == idx
                                      ? _C.gold
                                      : TlUi.line,
                              width: i == idx ? 2 : 1.4,
                            ),
                          ),
                          child: i < idx
                              ? const Icon(Icons.check_rounded,
                                  size: 13, color: Colors.white)
                              : i == idx
                                  ? const Icon(Icons.circle,
                                      size: 8, color: _C.gold)
                                  : Text('${i + 1}',
                                      style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: TlUi.soft)),
                        ),
                        const SizedBox(height: 5),
                        Text(labels[i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: i == idx ? _C.navy : TlUi.soft)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── Cartes d’information ─────────────────────────

  Widget _galleryCard(TlCampaign c) {
    return _card(
      margin: const EdgeInsets.only(bottom: 14),
      children: [
        _cardHeader(Icons.perm_media_outlined, _C.violet,
            'Photos & vidéos du produit'),
        const SizedBox(height: 12),
        TlProductGallery(
          key: ValueKey('${c.id}-$_refreshTick'),
          folder: '${c.id}/product',
          videoFolder: '${c.id}/video',
        ),
      ],
    );
  }

  Widget _textCard(IconData icon, Color color, String title, String text) {
    if (text.isEmpty) return const SizedBox.shrink();
    return _card(
      margin: const EdgeInsets.only(bottom: 14),
      children: [
        _cardHeader(icon, color, title),
        const SizedBox(height: 9),
        SelectableText(text,
            style: const TextStyle(
                fontSize: 13, height: 1.55, color: Color(0xFF26364B))),
      ],
    );
  }

  Widget _detailsCard(TlCampaign c, int accepted) {
    final start = DateTime.tryParse(c.text('starts_on'));
    final end = DateTime.tryParse(c.text('ends_on'));
    final days = (start != null && end != null)
        ? end.difference(start).inDays
        : null;
    final ageMin = c.text('age_min');
    final gender = c.text('gender');
    const genderLabels = {'all': 'Tous', 'female': 'Femmes', 'male': 'Hommes'};

    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    return _card(
      margin: const EdgeInsets.only(bottom: 14),
      children: [
        _cardHeader(Icons.tune_rounded, _C.navy, 'Organisation du test'),
        const SizedBox(height: 6),
        if (start != null || end != null)
          _kv(Icons.calendar_month_outlined, 'Calendrier',
              '${start != null ? fmt(start) : '…'} → ${end != null ? fmt(end) : '…'}${days != null ? ' ($days jours)' : ''}'),
        _kv(Icons.groups_outlined, 'Places',
            '$accepted retenue(s) sur ${c.seats}'),
        if (c.text('venue').isNotEmpty)
          _kv(Icons.place_outlined, 'Lieu du test', c.text('venue')),
        if (c.text('remote_channel').isNotEmpty)
          _kv(Icons.forum_outlined, 'Canal à distance',
              c.text('remote_channel')),
        if (c.text('visibility') == 'invite')
          _kv(Icons.lock_outline_rounded, 'Accès',
              'Sur invitation${c.text('access_code').isNotEmpty ? ' · code ${c.text('access_code')}' : ''}'),
        if (ageMin.isNotEmpty)
          _kv(Icons.cake_outlined, 'Âge ciblé',
              '$ageMin – ${c.text('age_max').isEmpty ? '+' : c.text('age_max')} ans'),
        if (genderLabels.containsKey(gender))
          _kv(Icons.person_outline, 'Genre ciblé', genderLabels[gender]!),
        if (c.text('adults_only') == 'true')
          _kv(Icons.no_accounts_outlined, 'Restriction', 'Public 18+ uniquement'),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: c.seats == 0 ? 0 : accepted / c.seats),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: _C.tile,
              valueColor: const AlwaysStoppedAnimation<Color>(_C.teal),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          c.seats - accepted <= 0
              ? 'Toutes les places sont attribuées.'
              : '${c.seats - accepted} place(s) encore disponible(s).',
          style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: c.seats - accepted <= 0 ? TlUi.coral : _C.teal),
        ),
      ],
    );
  }

  Widget _kv(IconData icon, String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: _C.steel),
          const SizedBox(width: 9),
          SizedBox(
            width: 108,
            child: Text(k,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: TlUi.soft)),
          ),
          Expanded(
            child: Text(v,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: TlUi.ink,
                    height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _rewardCard(TlCampaign c) {
    final amount = c.text('reward_amount');
    final currency = c.text('reward_currency');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _C.gold.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.goldDeep.withOpacity(0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.card_giftcard_outlined, color: _C.goldDeep, size: 19),
              SizedBox(width: 8),
              Text('Récompense proposée',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _C.goldDeep)),
            ],
          ),
          const SizedBox(height: 8),
          Text(c.text('reward'),
              style: const TextStyle(
                  fontSize: 12.5, height: 1.5, color: _C.amberInk)),
          if (amount.isNotEmpty && amount != '0' && currency.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('$amount $currency par testeur',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _C.goldDeep)),
            ),
          const SizedBox(height: 8),
          Text(
            'La récompense ne dépend jamais d’un avis positif : votre retour doit rester honnête.',
            style: TextStyle(
                fontSize: 10.5,
                height: 1.4,
                color: _C.amberInk.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }

  Widget _safetyCard(TlCampaign c) {
    final safety = c.text('safety_info');
    final sensitive = tlSensitive.contains(c.category);
    if (safety.isEmpty && !sensitive) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _C.amberBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.amberLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.health_and_safety_outlined,
                  color: Color(0xFF9A7026), size: 19),
              SizedBox(width: 8),
              Text('Sécurité du produit',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _C.amberInk)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            safety.isEmpty
                ? 'Catégorie sensible : les informations de sécurité n’ont pas encore été fournies. Soyez prudent avant de participer.'
                : safety,
            style: const TextStyle(
                fontSize: 12.5, height: 1.55, color: _C.amberInk),
          ),
        ],
      ),
    );
  }

  Widget _abPublicCard(TlCampaign c) {
    final split = int.tryParse(c.text('variant_split')) ?? 50;
    return _card(
      margin: const EdgeInsets.only(bottom: 14),
      children: [
        _cardHeader(Icons.compare_arrows_rounded, _C.violet,
            'Expérimentation A/B'),
        const SizedBox(height: 10),
        _variantTile('A', _C.steel, c.text('variant_a'),
            c.text('variant_a_desc')),
        const SizedBox(height: 9),
        _variantTile('B', _C.violet, c.text('variant_b'),
            c.text('variant_b_desc')),
        const SizedBox(height: 12),
        _splitBar(split),
      ],
    );
  }

  Widget _variantTile(String letter, Color color, String name, String desc) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26, height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(letter,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isEmpty ? 'Version $letter' : name,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(desc,
                      style: const TextStyle(
                          fontSize: 11, height: 1.4, color: TlUi.soft)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _splitBar(int split) {
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth;
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          height: 26,
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                width: w * split / 100,
                color: _C.steel,
                alignment: Alignment.center,
                child: Text('A · $split%',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ),
              Expanded(
                child: Container(
                  color: _C.violet,
                  alignment: Alignment.center,
                  child: Text('B · ${100 - split}%',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  // ─────────────────────────── Modération ───────────────────────────────────

  List<Widget> _moderation(TlCampaign c) {
    return [
      _sectionHeader(Icons.shield_outlined, _C.amber,
          'Modération administrative'),
      _card(children: [
        _field('note', 'Motif de refus ou de suspension',
            icon: Icons.gavel_rounded),
        if (c.status == 'pending_review') ...[
          _gradientButton(
            'Approuver la campagne',
            Icons.check_circle_outline_rounded,
            () => _run(
              () => _repo.update(c.id, {
                'status': 'recruiting',
                'moderation_note': '',
              }),
              successMessage: 'Campagne approuvée.',
            ),
            color: _C.teal,
          ),
          _outlineButton(
            'Refuser la campagne',
            Icons.cancel_outlined,
            _v('note').isEmpty
                ? null
                : () async {
                    if (await _confirm(
                        'Refuser cette campagne ?',
                        'Le créateur sera informé du motif et pourra corriger puis soumettre à nouveau.',
                        'Refuser',
                        TlUi.coral)) {
                      await _run(
                        () => _repo.update(c.id, {
                          'status': 'rejected',
                          'moderation_note': _v('note'),
                        }),
                        successMessage: 'Campagne refusée.',
                      );
                    }
                  },
            color: TlUi.coral,
          ),
        ],
        if (c.status != 'suspended' && c.status != 'completed')
          _outlineButton(
            'Suspendre la campagne',
            Icons.pause_circle_outline_rounded,
            _v('note').isEmpty
                ? null
                : () async {
                    if (await _confirm(
                        'Suspendre cette campagne ?',
                        'Elle ne sera plus visible des testeurs. La réactivation nécessite une action administrative dédiée.',
                        'Suspendre',
                        _C.amber)) {
                      await _run(
                        () => _repo.update(c.id, {
                          'status': 'suspended',
                          'moderation_note': _v('note'),
                        }),
                        successMessage: 'Campagne suspendue.',
                      );
                    }
                  },
            color: _C.amber,
          ),
        if (c.status == 'suspended')
          _banner(TlUi.coral, Icons.gpp_bad_outlined, 'Campagne suspendue',
              'Sa réactivation nécessite une action administrative dédiée.'),
      ]),
    ];
  }

  // ─────────────────────────── Configuration A/B (owner) ────────────────────

  List<Widget> _abConfig(TlCampaign c) {
    _splitEdit ??= int.tryParse(c.text('variant_split')) ?? 50;
    final ready =
        _v2('a', c.text('variant_a')).isNotEmpty &&
        _v2('b', c.text('variant_b')).isNotEmpty;

    return [
      _sectionHeader(Icons.compare_arrows_rounded, _C.violet,
          'Configuration A/B'),
      _card(children: [
        _variantTile('A', _C.steel, 'Version A', ''),
        const SizedBox(height: 8),
        _field('a', 'Nom de la version A',
            lines: 1, maxLength: 100, initial: c.text('variant_a')),
        _field('ad', 'Description de la version A (facultatif)',
            lines: 2, maxLength: 300, initial: c.text('variant_a_desc')),
        const SizedBox(height: 4),
        _variantTile('B', _C.violet, 'Version B', ''),
        const SizedBox(height: 8),
        _field('b', 'Nom de la version B',
            lines: 1, maxLength: 100, initial: c.text('variant_b')),
        _field('bd', 'Description de la version B (facultatif)',
            lines: 2, maxLength: 300, initial: c.text('variant_b_desc')),
        const SizedBox(height: 6),
        const Text('Répartition des testeurs',
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: _C.steel)),
        const SizedBox(height: 8),
        _splitBar(_splitEdit!),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: _C.steel,
            inactiveTrackColor: _C.violet.withOpacity(0.3),
            thumbColor: _C.gold,
            overlayColor: _C.gold.withOpacity(0.2),
          ),
          child: Slider(
            value: _splitEdit!.toDouble(),
            min: 10, max: 90, divisions: 16,
            label: 'A ${_splitEdit!}% · B ${100 - _splitEdit!}%',
            onChanged: _busy
                ? null
                : (v) => setState(() => _splitEdit = v.round()),
          ),
        ),
        _gradientButton(
          'Enregistrer les versions',
          Icons.save_outlined,
          ready
              ? () => _run(
                    () => _repo.update(c.id, {
                      'variant_a': _v('a'),
                      'variant_b': _v('b'),
                      'variant_a_desc': _v('ad'),
                      'variant_b_desc': _v('bd'),
                      'variant_split': _splitEdit,
                    }),
                    successMessage: 'Versions enregistrées.',
                  )
              : null,
        ),
      ]),
    ];
  }

  String _v2(String key, String initial) => _c(key, initial: initial).text.trim();

  // ─────────────────────────── Dashboard organisateur ───────────────────────

  List<Widget> _organizer(
    TlCampaign c,
    List<Map<String, dynamic>> apps,
    List<Map<String, dynamic>> feedback,
    String? analysis,
    int accepted,
  ) {
    final next = const {
      'draft': ('pending_review', 'Soumettre à la modération'),
      'rejected': ('pending_review', 'Soumettre à nouveau'),
      'recruiting': ('testing', 'Démarrer le test'),
      'testing': ('completed', 'Clôturer la campagne'),
    }[c.status];

    final pending = apps.where((a) => a['status'] == 'pending').length;
    final available = (c.seats - accepted).clamp(0, c.seats);
    final stats = TlStats(feedback);

    final filteredApps = _appFilter == 'all'
        ? apps
        : apps.where((a) => a['status'] == _appFilter).toList();

    return [
      _sectionHeader(Icons.dashboard_outlined, _C.navy,
          'Gestion de la campagne'),

      if (c.status == 'pending_review')
        _banner(_C.amber, Icons.hourglass_top_rounded, 'En cours de validation',
            'Votre campagne est en attente de validation administrative.'),
      if (c.status == 'recruiting')
        _banner(_C.teal, Icons.people_outline_rounded, 'Recrutement en cours',
            '$pending candidature(s) en attente · $available place(s) encore disponible(s).'),

      if (next != null)
        _gradientButton(
          next.$2,
          next.$1 == 'completed'
              ? Icons.flag_rounded
              : Icons.arrow_forward_rounded,
          () async {
            if (next.$1 == 'completed') {
              final ok = await _confirm(
                'Clôturer la campagne ?',
                'Les testeurs ne pourront plus envoyer d’avis. Les résultats resteront consultables.',
                'Clôturer',
                _C.navy,
              );
              if (!ok) return;
            }
            await _run(
              () => _repo.update(c.id, {'status': next.$1}),
              successMessage: next.$1 == 'pending_review'
                  ? 'Campagne soumise à la modération.'
                  : next.$1 == 'testing'
                      ? 'Phase de test démarrée.'
                      : 'Campagne clôturée.',
            );
          },
        ),

      _sectionHeader(Icons.how_to_reg_outlined, _C.teal, 'Candidatures',
          count: apps.length),
      _appFilters(apps),
      const SizedBox(height: 8),
      if (apps.isEmpty)
        _emptyBox(Icons.inbox_outlined,
            'Aucune candidature reçue pour le moment.')
      else if (filteredApps.isEmpty)
        _emptyBox(Icons.filter_alt_off_outlined,
            'Aucune candidature dans ce filtre.')
      else
        for (final (index, application) in filteredApps.indexed)
          _applicationCard(
            index: index,
            application: application,
            campaign: c,
            accepted: accepted,
          ),

      _sectionHeader(Icons.insights_outlined, _C.blue, 'Résultats du test',
          count: stats.n),
      _statsDashboard(c, feedback, stats),

      if (c.isAb) ...[
        _sectionHeader(Icons.compare_arrows_rounded, _C.violet,
            'Comparaison A/B'),
        _abCompare(c, feedback),
      ],

      if (stats.n > 0 && stats.n < 30)
        _banner(_C.amber, Icons.info_outline_rounded, 'Petit échantillon',
            'Les résultats sont indicatifs et ne doivent pas être généralisés à l’ensemble du marché.'),

      _gradientButton(
        analysis == null
            ? 'Analyser avec SONA IA'
            : 'Relancer l’analyse SONA IA',
        Icons.auto_awesome_outlined,
        stats.n < 3 || (c.status != 'completed' && c.status != 'testing')
            ? null
            : () => _run(
                  () => _repo.analyze(c.id),
                  successMessage: 'Analyse demandée à SONA IA.',
                ),
        color: _C.violet,
      ),

      if (analysis != null) _analysisCard(analysis),

      _outlineButton(
        'Exporter le rapport PDF',
        Icons.picture_as_pdf_outlined,
        stats.n == 0
            ? null
            : () => _run(() => tlSharePdf(c, accepted, feedback, analysis)),
        color: _C.steel,
      ),

      _sectionHeader(Icons.forum_outlined, _C.steel,
          'Retours des participants', count: feedback.length),
      if (feedback.isEmpty)
        _emptyBox(Icons.rate_review_outlined,
            'Les retours apparaîtront ici après les tests.')
      else
        for (final row in feedback) _feedbackCard(c, row),
    ];
  }

  Widget _appFilters(List<Map<String, dynamic>> apps) {
    int n(String s) => apps.where((a) => a['status'] == s).length;
    final items = {
      'all': ('Toutes', apps.length, _C.navy),
      'pending': ('En attente', n('pending'), _C.amber),
      'accepted': ('Retenus', n('accepted'), _C.teal),
      'rejected': ('Écartés', n('rejected'), TlUi.coral),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.entries.map((e) {
          final selected = _appFilter == e.key;
          final color = e.value.$3;
          return Padding(
            padding: const EdgeInsets.only(right: 7),
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _appFilter = e.key);
              },
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: selected ? color : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: selected ? color : TlUi.line,
                      width: selected ? 1.4 : 1),
                ),
                child: Text('${e.value.$1} · ${e.value.$2}',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : TlUi.ink)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _applicationCard({
    required int index,
    required Map<String, dynamic> application,
    required TlCampaign campaign,
    required int accepted,
  }) {
    final status = application['status']?.toString() ?? 'pending';
    final canDecide = status == 'pending' && campaign.status == 'recruiting';
    final hasRoom = accepted < campaign.seats;

    const statusLabels = {
      'pending': ('En attente', _C.amber, Icons.hourglass_top_rounded),
      'accepted': ('Retenu', _C.teal, Icons.check_circle_outline_rounded),
      'rejected': ('Écarté', TlUi.coral, Icons.cancel_outlined),
    };
    final meta = statusLabels[status] ?? ('Inconnu', TlUi.soft, Icons.help_outline);

    return _card(
      margin: const EdgeInsets.only(bottom: 10),
      children: [
        Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: _C.tile,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.person_outline,
                  color: _C.navy, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Candidat ${index + 1}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: TlUi.ink)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: meta.$2.withOpacity(0.09),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: meta.$2.withOpacity(0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(meta.$3, size: 11, color: meta.$2),
                  const SizedBox(width: 4),
                  Text(meta.$1,
                      style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: meta.$2)),
                ],
              ),
            ),
          ],
        ),
        if (application['variant'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _metaChip(
                Icons.compare_arrows_rounded,
                'Version ${application['variant']}',
                application['variant'].toString().toUpperCase() == 'A'
                    ? _C.steel
                    : _C.violet),
          ),
        const SizedBox(height: 9),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: _C.field,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: TlUi.line),
          ),
          child: Text(
            application['motivation']?.toString() ?? '',
            style: const TextStyle(
                fontSize: 12, height: 1.5, color: Color(0xFF26364B)),
          ),
        ),
        if (canDecide) ...[
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy || !hasRoom
                      ? null
                      : () => _run(
                            () => _repo.decide(
                                application['id'] as String, 'accepted'),
                            successMessage: 'Candidat retenu.',
                          ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _C.teal,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _C.tile,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Retenir',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => _repo.decide(
                                application['id'] as String, 'rejected'),
                            successMessage: 'Candidature refusée.',
                          ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TlUi.coral,
                    side: const BorderSide(color: TlUi.coral, width: 1.2),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Écarter',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          if (!hasRoom)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Toutes les places sont attribuées.',
                  style: TextStyle(fontSize: 10, color: TlUi.coral)),
            ),
        ],
      ],
    );
  }

  // ─────────────────────────── Statistiques ─────────────────────────────────

  Widget _statsDashboard(
      TlCampaign c, List<Map<String, dynamic>> feedback, TlStats stats) {
    final scoreColor = stats.score < 40
        ? TlUi.coral
        : stats.score < 70
            ? _C.amber
            : _C.teal;
    final priceAvg = _avg(feedback, 'price', positiveOnly: true);
    final problems =
        feedback.where((f) => f['had_problem'] == true).length;
    final answered =
        feedback.where((f) => f['had_problem'] != null).length;
    final problemRate =
        answered == 0 ? null : (problems / answered * 100).round();

    return _card(
      margin: const EdgeInsets.only(bottom: 12),
      children: [
        Row(
          children: [
            SizedBox(
              width: 86, height: 86,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: stats.score / 100),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => CustomPaint(
                  painter: _ScoreRing(v, scoreColor),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${(v * 100).round()}',
                            style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: scoreColor)),
                        const Text('/100',
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: TlUi.soft)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Indice de validation',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: TlUi.ink)),
                  const SizedBox(height: 4),
                  Text('${stats.n} retour(s) analysé(s)',
                      style: const TextStyle(
                          fontSize: 11, color: TlUi.soft)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6, runSpacing: 6,
                    children: [
                      if (priceAvg != null)
                        _metaChip(Icons.payments_outlined,
                            'Prix moyen ${priceAvg.toStringAsFixed(2)} USD',
                            _C.goldDeep),
                      if (problemRate != null)
                        _metaChip(Icons.report_problem_outlined,
                            '$problemRate% de problèmes',
                            problemRate > 30 ? TlUi.coral : _C.amber),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final entry in tlCriteria.entries)
          _criterionBar(entry.value, _avg(feedback, entry.key)),
        const SizedBox(height: 6),
        for (final line in stats.lines())
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.chevron_right_rounded,
                    size: 15, color: _C.steel),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(line,
                      style: const TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Color(0xFF344258))),
                ),
              ],
            ),
          ),
        const Divider(height: 20),
        const Text(
          'Score exploratoire uniquement. Il ne représente pas une probabilité de réussite commerciale.',
          style: TextStyle(fontSize: 10, color: TlUi.soft, height: 1.4),
        ),
      ],
    );
  }

  Widget _criterionBar(String label, double? avg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: TlUi.ink)),
              ),
              Text(avg == null ? '—' : '${avg.toStringAsFixed(1)}/5',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: avg == null ? TlUi.soft : _C.teal)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (avg ?? 0) / 5),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: _C.tile,
                valueColor: AlwaysStoppedAnimation<Color>(
                    avg == null ? TlUi.line : _C.teal),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _abCompare(TlCampaign c, List<Map<String, dynamic>> feedback) {
    final rowsA = feedback
        .where((r) => r['variant']?.toString().toUpperCase() == 'A')
        .toList();
    final rowsB = feedback
        .where((r) => r['variant']?.toString().toUpperCase() == 'B')
        .toList();
    final sA = TlStats(rowsA);
    final sB = TlStats(rowsB);
    final leader = (sA.n > 0 && sB.n > 0 && sA.score != sB.score)
        ? (sA.score > sB.score ? 'A' : 'B')
        : null;
    final split = int.tryParse(c.text('variant_split')) ?? 50;

    Widget card(String letter, Color color, TlStats s,
        List<Map<String, dynamic>> rows) {
      return _card(
        margin: const EdgeInsets.only(bottom: 10),
        children: [
          Row(
            children: [
              Container(
                width: 26, height: 26,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle),
                child: Text(letter,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                    c.text('variant_${letter.toLowerCase()}').isEmpty
                        ? 'Version $letter'
                        : c.text('variant_${letter.toLowerCase()}'),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ),
              if (leader == letter)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _C.goldDeep,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.emoji_events_outlined,
                          size: 11, color: Colors.white),
                      SizedBox(width: 4),
                      Text('En tête',
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              _metaChip(Icons.forum_outlined, '${s.n} retour(s)', _C.steel),
              const SizedBox(width: 6),
              _metaChip(Icons.insights_outlined, 'Score ${s.score}/100', color),
              if (_avg(rows, 'price', positiveOnly: true) != null) ...[
                const SizedBox(width: 6),
                _metaChip(
                    Icons.payments_outlined,
                    '${_avg(rows, 'price', positiveOnly: true)!.toStringAsFixed(2)} USD',
                    _C.goldDeep),
              ],
            ],
          ),
          const SizedBox(height: 10),
          for (final line in s.lines())
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(line,
                  style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: Color(0xFF344258))),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card('A', _C.steel, sA, rowsA),
        card('B', _C.violet, sB, rowsB),
        _splitBar(split),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _analysisCard(String analysis) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _C.violet.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.violet.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: _C.violet, size: 18),
              SizedBox(width: 8),
              Text('Analyse SONA IA',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _C.violet)),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(analysis,
              style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: Color(0xFF26364B))),
        ],
      ),
    );
  }

  Widget _feedbackCard(TlCampaign c, Map<String, dynamic> row) {
    final testerId = row['tester_id']?.toString() ?? '';
    final variant = row['variant']?.toString();
    final price = row['price'];
    final problem = row['had_problem'];

    return _card(
      margin: const EdgeInsets.only(bottom: 10),
      children: [
        Row(
          children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: _C.tile,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.person_outline,
                  size: 17, color: _C.navy),
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text('Retour d’un testeur',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: TlUi.ink)),
            ),
            if (variant != null)
              _metaChip(Icons.compare_arrows_rounded, 'Version $variant',
                  variant.toUpperCase() == 'A' ? _C.steel : _C.violet),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10, runSpacing: 6,
          children: [
            for (final entry in tlCriteria.entries)
              if (row[entry.key] is num)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${entry.value} ',
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: TlUi.soft)),
                    for (var s = 1; s <= 5; s++)
                      Icon(
                        s <= (row[entry.key] as num).toInt()
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 13,
                        color: _C.goldDeep,
                      ),
                  ],
                ),
          ],
        ),
        const SizedBox(height: 10),
        _quoteBlock(Icons.thumb_up_outlined, _C.teal, 'Apprécié',
            row['liked']?.toString() ?? 'Non renseigné'),
        const SizedBox(height: 7),
        _quoteBlock(Icons.build_outlined, _C.amber, 'À améliorer',
            row['improve']?.toString() ?? 'Non renseigné'),
        const SizedBox(height: 9),
        Wrap(
          spacing: 6, runSpacing: 6,
          children: [
            _metaChip(
              problem == true
                  ? Icons.report_problem_outlined
                  : Icons.check_circle_outline_rounded,
              problem == true
                  ? 'Problème signalé'
                  : problem == false
                      ? 'Aucun problème'
                      : 'Problème non renseigné',
              problem == true ? TlUi.coral : _C.teal,
            ),
            if (price is num && price > 0)
              _metaChip(Icons.payments_outlined,
                  'Prix: ${price.toString()} USD', _C.goldDeep),
          ],
        ),
        if (testerId.isNotEmpty) ...[
          const SizedBox(height: 10),
          TlMedia(folder: '${c.id}/feedback/$testerId'),
        ],
      ],
    );
  }

  Widget _quoteBlock(IconData icon, Color color, String title, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(title,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(text,
              style: const TextStyle(
                  fontSize: 12, height: 1.45, color: Color(0xFF26364B))),
        ],
      ),
    );
  }

  // ─────────────────────────── Expérience testeur ───────────────────────────

  List<Widget> _tester(
      TlCampaign c, Map<String, dynamic>? mine, bool sent) {
    if (mine == null) {
      if (c.status != 'recruiting') {
        return [
          _banner(_C.steel, Icons.lock_outline_rounded, 'Recrutement fermé',
              'Le recrutement est fermé pour cette campagne.'),
        ];
      }
      return [
        _sectionHeader(Icons.rocket_launch_outlined, _C.teal,
            'Participer à ce test'),
        _card(children: [
          if (_repo.uid == null)
            _banner(_C.amber, Icons.lock_outline_rounded, 'Connexion requise',
                'Connectez-vous pour envoyer votre candidature.')
          else ...[
            const Text(
              'Expliquez en quelques phrases pourquoi vous souhaitez tester ce produit. Une motivation sincère augmente vos chances d’être retenu.',
              style: TextStyle(fontSize: 11.5, height: 1.5, color: TlUi.soft),
            ),
            const SizedBox(height: 6),
            _field('motivation',
                'Pourquoi souhaitez-vous tester ce produit ou service ?',
                lines: 3, maxLength: 800, showCounter: true,
                icon: Icons.edit_note_outlined),
            _consentTile(
              _consent,
              'J’ai lu les conditions de participation et les informations de sécurité. Je consens à participer volontairement.',
              (v) => setState(() => _consent = v),
            ),
            const SizedBox(height: 8),
            _gradientButton(
              'Envoyer ma candidature',
              Icons.send_rounded,
              _consent && _v('motivation').isNotEmpty
                  ? () => _run(
                        () => _repo.apply(c.id, _v('motivation')),
                        successMessage: 'Candidature envoyée.',
                      )
                  : null,
              color: _C.teal,
            ),
          ],
        ]),
      ];
    }

    if (sent) {
      return [
        _banner(TlUi.mint, Icons.check_circle_outline_rounded,
            'Merci pour votre contribution !',
            'Votre avis a été enregistré et alimente les résultats de la campagne.'),
        if (_repo.uid != null)
          _card(children: [
            _cardHeader(Icons.perm_media_outlined, _C.violet,
                'Vos médias partagés'),
            const SizedBox(height: 10),
            TlMedia(folder: '${c.id}/feedback/${_repo.uid}'),
          ]),
      ];
    }

    if (mine['status'] == 'rejected') {
      return [
        _banner(TlUi.coral, Icons.cancel_outlined, 'Candidature non retenue',
            'Votre candidature n’a pas été retenue pour cette campagne. D’autres tests vous attendent dans « Découvrir ».'),
      ];
    }

    if (mine['status'] != 'accepted') {
      return [
        _banner(_C.amber, Icons.hourglass_empty_rounded,
            'Candidature en attente',
            'Votre candidature est en attente de décision de l’organisateur.'),
      ];
    }

    if (c.status != 'testing') {
      return [
        _banner(_C.teal, Icons.verified_outlined, 'Vous êtes retenu !',
            c.status == 'recruiting'
                ? 'Le test n’a pas encore démarré. Vous pourrez donner votre avis dès son ouverture.'
                : 'La phase de test n’est pas actuellement ouverte.'),
      ];
    }

    // ── Formulaire d’avis ──
    final totalRequired = tlCriteria.length + 3;
    final doneCount = _notes.length +
        (_problem != null ? 1 : 0) +
        (_v('liked').isNotEmpty ? 1 : 0) +
        (_v('improve').isNotEmpty ? 1 : 0);
    final ready = doneCount >= totalRequired;
    final variant = mine['variant']?.toString();

    return [
      _sectionHeader(Icons.rate_review_outlined, _C.teal,
          'Votre expérience de test'),

      if (variant != null)
        _card(children: [
          _variantTile(
            variant.toUpperCase(),
            variant.toUpperCase() == 'A' ? _C.steel : _C.violet,
            c.text('variant_${variant.toLowerCase()}').isEmpty
                ? 'Version $variant'
                : c.text('variant_${variant.toLowerCase()}'),
            c.text('variant_${variant.toLowerCase()}_desc'),
          ),
        ]),

      _card(children: [
        Row(
          children: [
            const Expanded(
              child: Text('Progression de votre avis',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: TlUi.ink)),
            ),
            Text('$doneCount/$totalRequired',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: ready ? _C.teal : _C.steel)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: doneCount / totalRequired),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => LinearProgressIndicator(
              value: v.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: _C.tile,
              valueColor: AlwaysStoppedAnimation<Color>(
                  ready ? _C.teal : _C.goldDeep),
            ),
          ),
        ),
      ]),

      for (final entry in tlCriteria.entries)
        _starCard(entry.key, entry.value),

      _card(children: [
        const Text('Avez-vous rencontré un problème ?',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: TlUi.ink)),
        const SizedBox(height: 10),
        Row(
          children: [
            _problemChoice(true, 'Oui', Icons.report_problem_outlined,
                TlUi.coral),
            const SizedBox(width: 9),
            _problemChoice(false, 'Non', Icons.check_circle_outline_rounded,
                _C.teal),
          ],
        ),
      ]),

      _card(children: [
        _field('liked', 'Ce que vous avez apprécié',
            lines: 3, maxLength: 800, showCounter: true,
            icon: Icons.thumb_up_outlined),
        _field('improve', 'Ce qu’il faut améliorer ou corriger',
            lines: 3, maxLength: 800, showCounter: true,
            icon: Icons.build_outlined),
        _field('price',
            'Prix que vous seriez prêt à payer (USD, facultatif)',
            lines: 1, maxLength: 20,
            icon: Icons.payments_outlined,
            keyboard: const TextInputType.numberWithOptions(decimal: true)),
      ]),

      _sectionHeader(Icons.perm_media_outlined, _C.violet,
          'Photos & vidéos de votre expérience'),
      _card(children: [
        TlMedia(
          folder: '${c.id}/feedback/${_repo.uid}',
          canAdd: true,
        ),
      ]),

      const SizedBox(height: 12),
      _gradientButton(
        'Envoyer mon avis',
        Icons.send_rounded,
        ready ? () => _submitFeedback(c) : null,
        color: _C.teal,
      ),
      if (!ready)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Il reste ${totalRequired - doneCount} élément(s) à compléter : '
            'les ${tlCriteria.length} notes, le problème rencontré et vos deux commentaires.',
            style: const TextStyle(
                fontSize: 10.5, height: 1.5, color: TlUi.soft),
          ),
        ),
    ];
  }

  Widget _starCard(String key, String label) {
    final value = _notes[key];
    return _card(
      margin: const EdgeInsets.only(bottom: 10),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: TlUi.ink)),
            ),
            if (value != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _C.gold.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${_noteLabels[value]} · $value/5',
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _C.goldDeep)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var v = 1; v <= 5; v++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  onTap: _busy
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _notes[key] = v);
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedScale(
                    scale: value == v ? 1.18 : 1,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      value != null && v <= value
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 34,
                      color: value != null && v <= value
                          ? _C.goldDeep
                          : TlUi.line,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text('1 = Très faible · 5 = Excellent',
            style: TextStyle(fontSize: 10, color: TlUi.soft)),
      ],
    );
  }

  Widget _problemChoice(
      bool value, String label, IconData icon, Color color) {
    final selected = _problem == value;
    return Expanded(
      child: InkWell(
        onTap: _busy
            ? null
            : () {
                HapticFeedback.selectionClick();
                setState(() => _problem = value);
              },
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? color : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: selected ? color : TlUi.line,
                width: selected ? 1.5 : 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: selected ? Colors.white : color),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : TlUi.ink)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _consentTile(bool value, String text, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: _busy
          ? null
          : () {
              HapticFeedback.selectionClick();
              onChanged(!value);
            },
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22, height: 22,
              decoration: BoxDecoration(
                color: value ? _C.teal : Colors.white,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                    color: value ? _C.teal : TlUi.line, width: 1.5),
              ),
              child: value
                  ? const Icon(Icons.check_rounded,
                      size: 15, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 11.5, height: 1.45, color: TlUi.ink)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitFeedback(TlCampaign c) async {
    if (_busy) return;
    final priceText = _v('price').replaceAll(',', '.');
    final price = priceText.isEmpty ? null : double.tryParse(priceText);
    if (priceText.isNotEmpty &&
        (price == null || !price.isFinite || price < 0)) {
      _message('Veuillez saisir un prix valide.', color: TlUi.coral);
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

  // ─────────────────────────── Signalement ──────────────────────────────────

  List<Widget> _reportSection(TlCampaign c) {
    return [
      _sectionHeader(Icons.flag_outlined, TlUi.coral, 'Signalement'),
      _card(children: [
        const Text(
          'Un contenu trompeur, un produit dangereux ou un comportement abusif ? Signalez-le à la modération SONA.',
          style: TextStyle(fontSize: 11.5, height: 1.5, color: TlUi.soft),
        ),
        const SizedBox(height: 6),
        _field('report', 'Décrivez le problème ou l’abus',
            lines: 3, maxLength: 800, showCounter: true,
            icon: Icons.flag_outlined),
        _outlineButton(
          'Envoyer le signalement',
          Icons.flag_rounded,
          _v('report').isEmpty
              ? null
              : () => _run(
                    () async {
                      await _repo.report(c.id, _v('report'));
                      _c('report').clear();
                    },
                    successMessage: 'Signalement transmis.',
                  ),
          color: TlUi.coral,
        ),
      ]),
    ];
  }

  // ─────────────────────────── Widgets communs ──────────────────────────────

  Widget _card({required List<Widget> children, EdgeInsets? margin}) {
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: TlUi.line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF182B45).withOpacity(0.03),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _cardHeader(IconData icon, Color color, String title) {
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
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: TlUi.ink)),
        ),
      ],
    );
  }

  Widget _sectionHeader(IconData icon, Color color, String title,
      {int? count}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: _C.navy)),
          ),
          if (count != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('$count',
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: color)),
            ),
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

  Widget _banner(Color color, IconData icon, String title, String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
                const SizedBox(height: 3),
                Text(text,
                    style: const TextStyle(
                        fontSize: 11.5, height: 1.45, color: TlUi.soft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyBox(IconData icon, String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TlUi.line),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: TlUi.soft),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12, height: 1.5, color: TlUi.soft)),
        ],
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    int lines = 2,
    int maxLength = 800,
    bool showCounter = false,
    TextInputType? keyboard,
    IconData? icon,
    String initial = '',
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: _c(key, initial: initial),
        maxLines: lines,
        minLines: lines,
        maxLength: maxLength,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) {
          if (mounted) setState(() {});
        },
        style: const TextStyle(fontSize: 13, height: 1.5, color: TlUi.ink),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 12, color: TlUi.soft),
          floatingLabelStyle: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: _C.steel),
          counterText: showCounter ? null : '',
          counterStyle: const TextStyle(fontSize: 10, color: TlUi.soft),
          prefixIcon: icon == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Icon(icon, size: 18, color: TlUi.soft),
                ),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 42, minHeight: 42),
          filled: true,
          fillColor: _C.field,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: TlUi.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: TlUi.line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: _C.steel, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _gradientButton(String label, IconData icon, VoidCallback? onTap,
      {Color? color}) {
    final base = color ?? _C.navy;
    final enabled = onTap != null && !_busy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
                colors: [base, Color.lerp(base, Colors.white, 0.18)!]),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: base.withOpacity(0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 18),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _outlineButton(String label, IconData icon, VoidCallback? onTap,
      {required Color color}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton.icon(
          onPressed: _busy ? null : onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color, width: 1.3),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          icon: Icon(icon, size: 18),
          label: Text(label,
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

// ─────────────────────────── Anneau de score ────────────────────────────────

class _ScoreRing extends CustomPainter {
  _ScoreRing(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = _C.tile;
    canvas.drawCircle(center, r, track);
    if (v <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: r);
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [color.withOpacity(0.55), color, color],
        transform: const GradientRotation(-pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -pi / 2, 2 * pi * v.clamp(0.0, 1.0), false, fg);
  }

  @override
  bool shouldRepaint(_ScoreRing old) => old.v != v || old.color != color;
}

// ─────────────────────────── Shimmer ────────────────────────────────────────

class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox({this.width, this.height, this.radius = 0});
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

// ============================================================================
// GALERIE PRODUIT — PHOTOS + VIDÉOS (widget public, API compatible)
// ============================================================================

class TlProductGallery extends ConsumerStatefulWidget {
  const TlProductGallery({
    super.key,
    required this.folder,
    this.videoFolder,
  });

  final String folder;
  final String? videoFolder;

  @override
  ConsumerState<TlProductGallery> createState() => _TlProductGalleryState();
}

class _GalleryData {
  const _GalleryData(this.photos, this.videos);
  final List<({String name, String url})> photos;
  final List<({String name, String url})> videos;
}

class _TlProductGalleryState extends ConsumerState<TlProductGallery> {
  late Future<_GalleryData> _future;

  static const _imageExt = {'.jpg', '.jpeg', '.png', '.webp', '.heic'};
  static const _videoExt = {'.mp4', '.mov', '.webm', '.m4v'};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TlProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.folder != widget.folder ||
        oldWidget.videoFolder != widget.videoFolder) {
      _load();
    }
  }

  void _load() {
    _future = _fetch();
  }

  Future<_GalleryData> _fetch() async {
    final repo = ref.read(tlRepoProvider);
    final empty = <({String name, String url})>[];
    final photosFuture = repo.media(widget.folder);
    final videosFuture = widget.videoFolder == null
        ? Future.value(empty)
        : repo
            .media(widget.videoFolder!)
            .catchError((_) => empty);

    final results = await Future.wait([photosFuture, videosFuture]);

    bool isImage(String n) => _imageExt.any(n.toLowerCase().endsWith);
    bool isVideo(String n) => _videoExt.any(n.toLowerCase().endsWith);

    final photos = results[0].where((m) => isImage(m.name)).toList();
    final seen = <String>{};
    final videos = <({String name, String url})>[];
    for (final m in [...results[0], ...results[1]]) {
      if (isVideo(m.name) && seen.add(m.url)) videos.add(m);
    }
    return _GalleryData(photos, videos);
  }

  void _refresh() {
    setState(_load);
  }

  void _openViewer(List<({String name, String url})> photos, int index) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.94),
      builder: (_) => _PhotoViewer(photos: photos, initialIndex: index),
    );
  }

  void _openVideo(({String name, String url}) video) {
    showDialog<void>(
      context: context,
      builder: (_) => _VideoPlayerDialog(video: video),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_GalleryData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            children: const [
              _ShimmerBox(radius: 11),
              _ShimmerBox(radius: 11),
              _ShimmerBox(radius: 11),
            ],
          );
        }

        if (snapshot.hasError) {
          return Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _C.amberBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _C.amberLine),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_outlined,
                    color: _C.amber, size: 19),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text('Impossible de charger les médias du produit.',
                      style:
                          TextStyle(fontSize: 12, color: _C.amberInk)),
                ),
                IconButton(
                  tooltip: 'Réessayer',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded,
                      color: _C.amber, size: 20),
                ),
              ],
            ),
          );
        }

        final data = snapshot.data ?? const _GalleryData([], []);
        final photos = data.photos;
        final videos = data.videos;

        if (photos.isEmpty && videos.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 25),
            decoration: BoxDecoration(
              color: _C.field,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: TlUi.line),
            ),
            child: const Column(
              children: [
                Icon(Icons.photo_library_outlined,
                    size: 32, color: TlUi.soft),
                SizedBox(height: 8)
                SizedBox(height: 8),
                Text('Aucun média disponible.',
                    style: TextStyle(fontSize: 12, color: TlUi.soft)),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _countPill(Icons.photo_library_outlined,
                    '${photos.length} photo(s)', _C.violet),
                const SizedBox(width: 7),
                _countPill(Icons.videocam_outlined,
                    '${videos.length} vidéo(s)', _C.teal),
                const Spacer(),
                IconButton(
                  tooltip: 'Recharger les médias',
                  visualDensity: VisualDensity.compact,
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded,
                      size: 17, color: TlUi.soft),
                ),
              ],
            ),
            const SizedBox(height: 9),
            if (photos.isNotEmpty)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: photos.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final item = photos[index];
                  return GestureDetector(
                    onTap: () => _openViewer(photos, index),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Stack(fit: StackFit.expand, children: [
                        Image.network(
                          item.url,
                          fit: BoxFit.cover,
                          loadingBuilder: (_, child, progress) =>
                              progress == null
                                  ? child
                                  : const _ShimmerBox(radius: 0),
                          errorBuilder: (_, __, ___) => Container(
                            color: _C.tile,
                            child: const Icon(Icons.broken_image_outlined,
                                color: TlUi.soft),
                          ),
                        ),
                        if (index == 0)
                          Positioned(
                            left: 5, bottom: 5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: _C.goldDeep,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star_rounded,
                                      size: 10, color: Colors.white),
                                  SizedBox(width: 3),
                                  Text('Principale',
                                      style: TextStyle(
                                          fontSize: 8,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white)),
                                ],
                              ),
                            ),
                          ),
                        const Positioned(
                          right: 6, bottom: 6,
                          child: Icon(Icons.zoom_in_rounded,
                              color: Colors.white,
                              size: 19,
                              shadows: [
                                Shadow(color: Colors.black54, blurRadius: 5),
                              ]),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            if (videos.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final video in videos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: _C.field,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                      side: const BorderSide(color: TlUi.line),
                    ),
                    child: InkWell(
                      onTap: () => _openVideo(video),
                      child: Padding(
                        padding: const EdgeInsets.all(9),
                        child: Row(
                          children: [
                            Container(
                              width: 92, height: 58,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [_C.navyDeep, _C.steel],
                                ),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: Colors.white,
                                  size: 28),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(video.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: TlUi.ink)),
                                  const SizedBox(height: 3),
                                  const Row(
                                    children: [
                                      Icon(Icons.videocam_outlined,
                                          size: 12, color: _C.teal),
                                      SizedBox(width: 4),
                                      Text('Toucher pour lire',
                                          style: TextStyle(
                                              fontSize: 10.5,
                                              color: TlUi.soft)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded,
                                color: TlUi.soft),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _countPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

// ─────────────────────────── Visionneuse photos ─────────────────────────────

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.initialIndex});
  final List<({String name, String url})> photos;
  final int initialIndex;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _page =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text('${_index + 1}/${widget.photos.length}',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.photos[_index].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 11)),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          Flexible(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PageView.builder(
                controller: _page,
                itemCount: widget.photos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  minScale: 0.7,
                  maxScale: 5,
                  child: Center(
                    child: Image.network(
                      widget.photos[i].url,
                      fit: BoxFit.contain,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const SizedBox(
                              height: 260,
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: _C.gold, strokeWidth: 2),
                              ),
                            ),
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 250,
                        child: Center(
                          child: Icon(Icons.broken_image_outlined,
                              color: Colors.white, size: 40),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.photos.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _index ? _C.gold : Colors.white30,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── Lecteur vidéo ──────────────────────────────────

class _VideoPlayerDialog extends StatefulWidget {
  const _VideoPlayerDialog({required this.video});
  final ({String name, String url}) video;

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  late final VideoPlayerController _c =
      VideoPlayerController.networkUrl(Uri.parse(widget.video.url));
  bool _ready = false;
  bool _error = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().timeout(const Duration(seconds: 20)).then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      _c.play();
    }).catchError((_) {
      if (mounted) setState(() => _error = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.videocam_outlined,
                      color: _C.teal, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.video.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: TlUi.ink)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded,
                        color: TlUi.soft, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: Colors.black,
                  child: _error
                      ? const SizedBox(
                          height: 200,
                          child: Center(
                            child: Text(
                                'Lecture impossible pour cette vidéo.',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ),
                        )
                      : !_ready
                          ? const SizedBox(
                              height: 200,
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: _C.gold, strokeWidth: 2),
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: _c.value.aspectRatio == 0
                                  ? 16 / 9
                                  : _c.value.aspectRatio,
                              child: VideoPlayer(_c),
                            ),
                ),
              ),
              if (_ready)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _c,
                  builder: (_, value, __) {
                    final total = value.duration.inMilliseconds;
                    final pos =
                        value.position.inMilliseconds.clamp(0, max(1, total));
                    return Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: _C.teal,
                            inactiveTrackColor: _C.teal.withOpacity(0.15),
                            thumbColor: _C.gold,
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7),
                            overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14),
                          ),
                          child: Slider(
                            value: pos.toDouble(),
                            min: 0,
                            max: max(1, total).toDouble(),
                            onChanged: (v) =>
                                _c.seekTo(Duration(milliseconds: v.round())),
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: () =>
                                  value.isPlaying ? _c.pause() : _c.play(),
                              icon: Icon(
                                value.isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_fill_rounded,
                                color: _C.navy,
                                size: 34,
                              ),
                            ),
                            Text(
                                '${_fmt(value.position)} / ${_fmt(value.duration)}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TlUi.soft)),
                            const Spacer(),
                            if (value.isBuffering)
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: SizedBox(
                                  width: 14, height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: _C.teal),
                                ),
                              ),
                            IconButton(
                              onPressed: () {
                                setState(() => _muted = !_muted);
                                _c.setVolume(_muted ? 0 : 1);
                              },
                              icon: Icon(
                                _muted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: _C.steel,
                                size: 21,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
