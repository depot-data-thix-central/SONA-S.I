// ============================================================================
// SONA TEST LAB — Accueil · Charte violet & blanc (Version Compacte + Gestion)
// Fichier : test_lab_home_page.dart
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
    FutureProvider.autoDispose<Map<String, ({int count, bool mine})>>(
        (ref) async {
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

// ─────────────────────────────── Charte ─────────────────────────────────────

class _C {
  static const violet = Color(0xFF6C4CF1);
  static const violetDeep = Color(0xFF4B2FC4);
  static const soft = Color(0xFFF3F1FD);
  static const line = Color(0xFFE2DDFB);
  static const bg = Color(0xFFFAF9FF);
  static const ink = Color(0xFF1F1B33);
  static const muted = Color(0xFF716D88);
  static const success = Color(0xFF12906F);
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFE5484D);
}

BoxDecoration _panel({double radius = 16}) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _C.line),
      boxShadow: [
        BoxShadow(
          color: _C.violet.withOpacity(0.04),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );

const Map<String, ({Color color, IconData icon, String desc})> _statusMeta = {
  'recruiting': (
    color: _C.success,
    icon: Icons.person_search_rounded,
    desc: 'Recrute des testeurs : participez maintenant.'
  ),
  'testing': (
    color: _C.violet,
    icon: Icons.science_outlined,
    desc: 'Test en cours : les participants donnent leurs retours.'
  ),
  'paused': (
    color: _C.warning,
    icon: Icons.pause_circle_outline_rounded,
    desc: 'Mise en pause par le propriétaire : reprise possible.'
  ),
  'pending_review': (
    color: _C.warning,
    icon: Icons.hourglass_top_rounded,
    desc: 'En attente de validation par l’équipe SONA.'
  ),
  'draft': (
    color: _C.muted,
    icon: Icons.edit_note_outlined,
    desc: 'Brouillon : visible uniquement par vous.'
  ),
  'completed': (
    color: _C.violetDeep,
    icon: Icons.verified_rounded,
    desc: 'Test terminé : résultats disponibles.'
  ),
  'closed': (
    color: _C.muted,
    icon: Icons.lock_outline_rounded,
    desc: 'Campagne clôturée.'
  ),
  'suspended': (
    color: _C.danger,
    icon: Icons.gpp_bad_outlined,
    desc: 'Suspendue par la modération SONA.'
  ),
  'rejected': (
    color: _C.danger,
    icon: Icons.block_rounded,
    desc: 'Non conforme aux règles SONA.'
  ),
};

({Color color, IconData icon, String desc}) _meta(String status) =>
    _statusMeta[status] ??
    (color: _C.muted, icon: Icons.help_outline_rounded, desc: 'Statut inconnu.');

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

// ─────────────────────────── Modèle d'action ────────────────────────────────

class _OwnerAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _OwnerAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

// ─────────────────────────────── Page ───────────────────────────────────────

class TestLabHomePage extends ConsumerStatefulWidget {
  const TestLabHomePage({super.key});

  @override
  ConsumerState<TestLabHomePage> createState() => _HomeState();
}

class _HomeState extends ConsumerState<TestLabHomePage> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _search = '', _category = 'all', _statusFilter = 'all';
  String _sort = 'recent';

  final _liking = <String>{};
  final _resolving = <String>{};
  final _updating = <String>{};
  final Map<String, ({int count, bool mine})> _likeOverride = {};

  Future<List<Map<String, dynamic>>>? _reportsFuture;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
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
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(m, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color ?? _C.violetDeep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _invalidate() {
    ref.invalidate(tlCoverProvider);
    ref.invalidate(tlLikesProvider);
    ref.invalidate(tlHomeProvider);
  }

  Future<void> _refresh() async {
    _invalidate();
    setState(() => _reportsFuture = null);
    try {
      await ref.read(tlHomeProvider.future);
    } catch (_) {
      _message('Actualisation impossible. Vérifiez votre connexion.',
          color: _C.danger, icon: Icons.wifi_off_rounded);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _invalidate();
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
        _message('Impossible d’enregistrer votre like.', color: _C.danger);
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
        setState(() {
          _reportsFuture = _repo.reports();
        });
        _message('Signalement traité.', icon: Icons.task_alt_rounded);
      }
    } catch (_) {
      _message('Action impossible.', color: _C.danger);
    } finally {
      _resolving.remove(reportId);
      if (mounted) setState(() {});
    }
  }

  // ─────────────── Gestion propriétaire : statut / suppression ──────────────

  Future<void> _setStatus(TlCampaign c, String newStatus) async {
    if (!_updating.add(c.id)) return;
    try {
      // ⚠️ Table attendue : test_lab_campaigns (même préfixe que test_lab_likes)
      await Supabase.instance.client
          .from('test_lab_campaigns')
          .update({'status': newStatus}).eq('id', c.id);
      if (!mounted) return;
      _message('Statut mis à jour.', icon: Icons.task_alt_rounded);
      _invalidate();
    } catch (_) {
      if (mounted) _message('Mise à jour impossible.', color: _C.danger);
    } finally {
      _updating.remove(c.id);
    }
  }

  Future<void> _confirmStatus(
    TlCampaign c,
    String newStatus,
    String title,
    String subtitle, {
    Color? confirmColor,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w900, color: _C.ink)),
        content: Text(subtitle,
            style: const TextStyle(fontSize: 12.5, color: _C.muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Annuler', style: TextStyle(color: _C.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: confirmColor ?? _C.violet,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _setStatus(c, newStatus);
  }

  Future<void> _confirmDelete(TlCampaign c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Supprimer cette campagne ?',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w900, color: _C.ink)),
        content: const Text('Cette action est irréversible.',
            style: TextStyle(fontSize: 12.5, color: _C.muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Annuler', style: TextStyle(color: _C.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: _C.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!_updating.add(c.id)) return;
    try {
      await Supabase.instance.client
          .from('test_lab_campaigns')
          .delete()
          .eq('id', c.id);
      if (!mounted) return;
      _message('Campagne supprimée.', icon: Icons.check_circle_rounded);
      _invalidate();
    } catch (_) {
      if (mounted) _message('Suppression impossible.', color: _C.danger);
    } finally {
      _updating.remove(c.id);
    }
  }

  List<_OwnerAction> _ownerActions(TlCampaign c) {
    final a = <_OwnerAction>[];
    final s = c.status;
    const editable = {
      'draft',
      'pending_review',
      'recruiting',
      'testing',
      'paused',
      'rejected',
    };

    // Voir
    a.add(_OwnerAction(
      label: 'Voir la campagne',
      icon: Icons.visibility_outlined,
      color: _C.violet,
      onTap: () => _open(TestLabCampaignPage(id: c.id)),
    ));

    // Modifier
    if (editable.contains(s)) {
      a.add(_OwnerAction(
        label: 'Modifier',
        icon: Icons.edit_outlined,
        color: _C.violet,
        // ⚠️ TestLabCreatePage doit accepter `campaignId` (optionnel).
        onTap: () => _open(TestLabCreatePage(campaignId: c.id)),
      ));
    }

    // Transitions
    if (s == 'draft') {
      a.add(_OwnerAction(
        label: 'Soumettre à validation',
        icon: Icons.send_rounded,
        color: _C.violet,
        onTap: () => _confirmStatus(
          c,
          'pending_review',
          'Soumettre cette campagne à validation ?',
          'Elle sera vérifiée par l’équipe SONA avant publication.',
        ),
      ));
    } else if (s == 'pending_review') {
      a.add(_OwnerAction(
        label: 'Annuler la soumission',
        icon: Icons.undo_rounded,
        color: _C.warning,
        onTap: () => _confirmStatus(
          c,
          'draft',
          'Repasser en brouillon ?',
          'La campagne ne sera plus examinée.',
        ),
      ));
    } else if (s == 'rejected') {
      a.add(_OwnerAction(
        label: 'Soumettre à nouveau',
        icon: Icons.send_rounded,
        color: _C.violet,
        onTap: () => _confirmStatus(
          c,
          'pending_review',
          'Soumettre à nouveau ?',
          'Après corrections, la campagne repartira en revue.',
        ),
      ));
    } else if (s == 'recruiting' || s == 'testing') {
      a.add(_OwnerAction(
        label: 'Mettre en pause',
        icon: Icons.pause_circle_outline_rounded,
        color: _C.warning,
        onTap: () => _confirmStatus(
          c,
          'paused',
          'Mettre la campagne en pause ?',
          'Les testeurs ne la verront plus tant qu’elle est en pause.',
          confirmColor: _C.warning,
        ),
      ));
      a.add(_OwnerAction(
        label: 'Clôturer',
        icon: Icons.lock_outline_rounded,
        color: _C.muted,
        onTap: () => _confirmStatus(
          c,
          'closed',
          'Clôturer la campagne ?',
          'La campagne ne pourra plus recruter de nouveaux testeurs.',
        ),
      ));
    } else if (s == 'paused') {
      a.add(_OwnerAction(
        label: 'Réactiver',
        icon: Icons.play_circle_outline_rounded,
        color: _C.success,
        onTap: () => _confirmStatus(
          c,
          'recruiting',
          'Réactiver la campagne ?',
          'La campagne redeviendra visible et ouverte au recrutement.',
          confirmColor: _C.success,
        ),
      ));
      a.add(_OwnerAction(
        label: 'Clôturer',
        icon: Icons.lock_outline_rounded,
        color: _C.muted,
        onTap: () => _confirmStatus(
          c,
          'closed',
          'Clôturer la campagne ?',
          'La campagne ne pourra plus recruter de nouveaux testeurs.',
        ),
      ));
    } else if (s == 'closed') {
      a.add(_OwnerAction(
        label: 'Réactiver',
        icon: Icons.play_circle_outline_rounded,
        color: _C.success,
        onTap: () => _confirmStatus(
          c,
          'recruiting',
          'Réactiver la campagne ?',
          'La campagne redeviendra visible et ouverte au recrutement.',
          confirmColor: _C.success,
        ),
      ));
    }

    // Suppression (brouillon uniquement)
    if (s == 'draft') {
      a.add(_OwnerAction(
        label: 'Supprimer',
        icon: Icons.delete_outline_rounded,
        color: _C.danger,
        onTap: () => _confirmDelete(c),
      ));
    }

    return a;
  }

  void _showOwnerSheet(TlCampaign c) {
    final actions = _ownerActions(c);
    final meta = _meta(c.status);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: _C.soft,
                    child: Icon(meta.icon, size: 16, color: meta.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _C.ink,
                          ),
                        ),
                        Text(
                          tlStatuses[c.status] ?? c.status,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: meta.color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final a in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: a.color.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        a.onTap();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 9),
                        child: Row(
                          children: [
                            Icon(a.icon, size: 17, color: a.color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                a.label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: a.color,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded,
                                size: 17, color: _C.muted),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  ({String label, IconData icon, bool primary}) _action(
      TlCampaign c, bool owner, String? application) {
    if (owner) {
      return (label: 'Gérer', icon: Icons.settings_outlined, primary: true);
    }
    if (application == 'accepted') {
      return c.status == 'testing'
          ? (
              label: 'Avis',
              icon: Icons.rate_review_outlined,
              primary: true
            )
          : (label: 'Retenu', icon: Icons.verified_rounded, primary: false);
    }
    if (application == 'pending') {
      return (
        label: 'En attente',
        icon: Icons.hourglass_top_rounded,
        primary: false
      );
    }
    if (application == null && c.status == 'recruiting') {
      return (
        label: 'Participer',
        icon: Icons.rocket_launch_rounded,
        primary: true
      );
    }
    return (label: 'Voir', icon: Icons.visibility_outlined, primary: false);
  }

  ({String label, Color color})? _deadline(TlCampaign c) {
    if (c.status != 'recruiting' &&
        c.status != 'testing' &&
        c.status != 'paused') {
      return null;
    }
    final end = DateTime.tryParse(c.text('ends_on'));
    if (end == null) return null;
    final now = DateTime.now();
    final days = DateTime.utc(end.year, end.month, end.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    if (days < 0) return (label: 'Terminé', color: _C.danger);
    if (days == 0) return (label: 'Dernier jour', color: _C.warning);
    if (days <= 3) return (label: 'J-$days', color: _C.warning);
    return (label: 'J-$days', color: _C.violet);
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
    final likes = ref.watch(tlLikesProvider).valueOrNull ?? const {};
    final totalLikes = likes.values.fold<int>(0, (a, b) => a + b.count);

    if (d.admin) _reportsFuture ??= _repo.reports();

    return DefaultTabController(
      key: ValueKey(d.admin),
      length: d.admin ? 4 : 3,
      child: Builder(builder: (context) {
        final tc = DefaultTabController.of(context);
        final header = <Widget>[
          _stats(discover.length, owned.length, tests.length, totalLikes),
          _searchField(tc),
          _services(tc, owned.length, tests.length, review.length, d.admin),
        ];

        return Scaffold(
          backgroundColor: _C.bg,
          appBar: _appBar(),
          floatingActionButton: _createButton(),
          body: NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverToBoxAdapter(
                child: _centered(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Column(
                      children: [
                        for (final w in header)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: w,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _discoverTab(discover),
                _ownedTab(owned),
                _testsTab(tc, tests, d.mine),
                if (d.admin) _moderationTab(review, d.campaigns),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _centered(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: child,
        ),
      );

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      foregroundColor: _C.ink,
      elevation: 0,
      toolbarHeight: 52,
      titleSpacing: 12,
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('SONA S.I',
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: _C.violet,
                  height: 1.1)),
          Text('Test Lab',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: _C.ink,
                  height: 1.15)),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Actualiser',
          visualDensity: VisualDensity.compact,
          iconSize: 19,
          onPressed: _refresh,
          icon: const Icon(Icons.refresh_rounded, color: _C.violet),
        ),
        IconButton(
          tooltip: 'Légende des statuts',
          visualDensity: VisualDensity.compact,
          iconSize: 19,
          onPressed: _legendSheet,
          icon: const Icon(Icons.info_outline_rounded, color: _C.violet),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _createButton() {
    return FloatingActionButton.extended(
      backgroundColor: _C.violet,
      foregroundColor: Colors.white,
      elevation: 2,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onPressed: () => _open(const TestLabCreatePage()),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: const Text('Créer',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }

  // ─────────────────────────── En-tête ──────────────────────────────────────

  Widget _stats(int active, int owned, int tests, int likes) {
    Widget stat(int value, String label) => Expanded(
          child: Column(
            children: [
              Text('$value',
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: _C.violet,
                      height: 1.1)),
              const SizedBox(height: 2),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: _C.muted)),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: _panel(radius: 16),
      child: Row(
        children: [
          stat(active, 'Actives'),
          stat(owned, 'Campagnes'),
          stat(tests, 'Mes tests'),
          stat(likes, 'Likes'),
        ],
      ),
    );
  }

  Widget _searchField(TabController tc) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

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
      style: const TextStyle(fontSize: 12.5, color: _C.ink),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        filled: true,
        fillColor: Colors.white,
        hintText: 'Produit, campagne, ville…',
        hintStyle: const TextStyle(fontSize: 12, color: _C.muted),
        prefixIcon: const Icon(Icons.search_rounded, color: _C.violet, size: 18),
        prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                onPressed: () {
                  _debounce?.cancel();
                  _searchCtrl.clear();
                  setState(() => _search = '');
                },
                icon: const Icon(Icons.close_rounded, color: _C.muted),
              ),
        enabledBorder: border(_C.line),
        focusedBorder: border(_C.violet, 1.3),
      ),
    );
  }

  Widget _services(TabController tc, int owned, int tests, int review,
      bool admin) {
    final items = [
      (Icons.travel_explore_rounded, 'Découvrir', 0),
      (Icons.campaign_outlined, 'Campagnes', owned),
      (Icons.science_outlined, 'Mes tests', tests),
      if (admin) (Icons.shield_outlined, 'Modération', review),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: _panel(radius: 16),
      child: AnimatedBuilder(
        animation: tc,
        builder: (_, __) => Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: tc.index == i,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      tc.animateTo(i);
                    },
                    child: Column(
                      children: [
                        Badge(
                          isLabelVisible: items[i].$3 > 0,
                          label: Text('${items[i].$3}',
                              style: const TextStyle(fontSize: 9)),
                          backgroundColor: _C.danger,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: tc.index == i ? _C.violet : _C.soft,
                              border: Border.all(color: _C.line),
                            ),
                            child: Icon(items[i].$1,
                                size: 19,
                                color: tc.index == i
                                    ? Colors.white
                                    : _C.violet),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(items[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    tc.index == i ? _C.violet : _C.ink)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────── Onglet Découvrir ─────────────────────────────

  Widget _discoverTab(List<TlCampaign> discover) {
    final likes = ref.watch(tlLikesProvider).valueOrNull ?? const {};

    final shown = discover.where((c) {
      final text =
          '${c.name} ${c.text('product')} ${c.text('city')} ${c.text('country')}'
              .toLowerCase();
      return text.contains(_search) &&
          (_category == 'all' || c.category == _category) &&
          (_statusFilter == 'all' || c.status == _statusFilter);
    }).toList();

    int endOf(TlCampaign c) =>
        DateTime.tryParse(c.text('ends_on'))?.millisecondsSinceEpoch ??
        9999999999999;
    if (_sort == 'popular') {
      shown.sort((a, b) =>
          (likes[b.id]?.count ?? 0).compareTo(likes[a.id]?.count ?? 0));
    } else if (_sort == 'ending') {
      shown.sort((a, b) => endOf(a).compareTo(endOf(b)));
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

    return _list('discover', [
      _statusFilters(),
      const SizedBox(height: 8),
      _categoryFilters(catCounts),
      const SizedBox(height: 12),
      if (showFeatured) ...[
        _sectionHeader(Icons.workspace_premium_outlined, 'À la une', null),
        const SizedBox(height: 6),
        SizedBox(
          height: 156,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: min(5, featured.length),
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _featuredCard(featured[i]),
          ),
        ),
        const SizedBox(height: 12),
      ],
      _sectionHeader(Icons.grid_view_rounded, 'Campagnes', shown.length,
          trailing: _sortMenu()),
      const SizedBox(height: 8),
      if (shown.isEmpty)
        _emptyState(
          Icons.search_off_rounded,
          'Aucune campagne trouvée.',
          'Essayez d’autres mots-clés ou réinitialisez les filtres.',
          actionLabel: 'Réinitialiser',
          onAction: () {
            _debounce?.cancel();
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
        _grid([
          for (final c in shown) _card(c, c.ownerId == _repo.uid, null),
        ]),
    ]);
  }

  Widget _pill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        avatar:
            Icon(icon, size: 14, color: selected ? Colors.white : _C.violet),
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          onTap();
        },
        selectedColor: _C.violet,
        backgroundColor: Colors.white,
        side: BorderSide(color: selected ? _C.violet : _C.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : _C.ink,
        ),
      ),
    );
  }

  Widget _statusFilters() {
    const items = {
      'all': ('Toutes', Icons.apps_rounded),
      'recruiting': ('Recrutement', Icons.person_search_rounded),
      'testing': ('En test', Icons.science_outlined),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final e in items.entries)
            _pill(
              label: e.value.$1,
              icon: e.value.$2,
              selected: _statusFilter == e.key,
              onTap: () => setState(() => _statusFilter = e.key),
            ),
        ],
      ),
    );
  }

  Widget _categoryFilters(Map<String, int> counts) {
    final cats = <String>{'all', ...counts.keys};
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final v in cats)
            _pill(
              label: v == 'all'
                  ? 'Catégories'
                  : '${tlCategories[v] ?? v} · ${counts[v] ?? 0}',
              icon: _catIcons[v] ?? Icons.category_outlined,
              selected: _category == v,
              onTap: () => setState(() => _category = v),
            ),
        ],
      ),
    );
  }

  Widget _sortMenu() {
    const labels = {
      'recent': 'Récentes',
      'popular': 'Populaires',
      'ending': 'Fin proche',
    };
    return PopupMenuButton<String>(
      onSelected: (v) => setState(() => _sort = v),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (_) => [
        for (final e in labels.entries)
          CheckedPopupMenuItem(
            value: e.key,
            checked: _sort == e.key,
            child: Text(e.value, style: const TextStyle(fontSize: 12.5)),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: _C.soft,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort_rounded, size: 14, color: _C.violet),
            const SizedBox(width: 4),
            Text(labels[_sort]!,
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: _C.violet)),
          ],
        ),
      ),
    );
  }

  Widget _featuredCard(TlCampaign c) {
    final like = _effectiveLike(c.id);
    final owner = c.ownerId == _repo.uid;
    return SizedBox(
      width: 230,
      child: Material(
        color: _C.violetDeep,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          onTap: () => _open(TestLabCampaignPage(id: c.id)),
          onLongPress: owner ? () => _showOwnerSheet(c) : null,
          child: Stack(fit: StackFit.expand, children: [
            _cover(c.id),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xEE22134F)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: 8,
              child: _badge(
                  icon: Icons.workspace_premium_outlined,
                  label: 'À la une',
                  color: _C.violet),
            ),
            if (owner)
              Positioned(
                right: 6,
                top: 6,
                child: Material(
                  color: Colors.white.withOpacity(0.9),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _showOwnerSheet(c),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.more_horiz_rounded,
                          size: 15, color: _C.violet),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 11, color: Colors.white70),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(c.text('city'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white70)),
                      ),
                      Icon(
                          like.mine
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 13,
                          color: Colors.white),
                      const SizedBox(width: 3),
                      Text('${like.count}',
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ],
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ─────────────────────────── Mes campagnes ────────────────────────────────

  Widget _ownedTab(List<TlCampaign> owned) {
    if (owned.isEmpty) {
      return _list('owned', [
        _emptyState(
          Icons.campaign_outlined,
          'Aucune campagne pour le moment.',
          'Créez votre première campagne pour faire tester votre produit.',
          actionLabel: 'Créer ma campagne',
          onAction: () => _open(const TestLabCreatePage()),
        ),
      ]);
    }

    int count(Set<String> s) =>
        owned.where((c) => s.contains(c.status)).length;
    const order = {
      'recruiting': 0,
      'testing': 1,
      'paused': 2,
      'pending_review': 3,
      'draft': 4,
      'rejected': 5,
      'closed': 6,
      'completed': 7,
    };
    final sorted = [...owned]..sort(
        (a, b) => (order[a.status] ?? 8).compareTo(order[b.status] ?? 8));

    return _list('owned', [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _infoPill(Icons.bolt_rounded, _C.success,
              '${count({'recruiting', 'testing'})} active(s)'),
          _infoPill(Icons.pause_circle_outline_rounded, _C.warning,
              '${count({'paused'})} en pause'),
          _infoPill(Icons.edit_note_outlined, _C.violet,
              '${count({'draft'})} brouillon(s)'),
          _infoPill(Icons.hourglass_top_rounded, _C.warning,
              '${count({'pending_review'})} en revue'),
        ],
      ),
      const SizedBox(height: 10),
      _sectionHeader(
          Icons.campaign_outlined, 'Vos campagnes', sorted.length),
      const SizedBox(height: 8),
      _grid([for (final c in sorted) _card(c, true, null)]),
    ]);
  }

  // ─────────────────────────── Mes tests ────────────────────────────────────

  Widget _testsTab(TabController tc, List<TlCampaign> tests,
      Map<String, String> mine) {
    if (tests.isEmpty) {
      return _list('tests', [
        _emptyState(
          Icons.science_outlined,
          'Vous ne participez à aucun test.',
          'Explorez les campagnes en recrutement et candidatez.',
          actionLabel: 'Explorer',
          onAction: () => tc.animateTo(0),
        ),
      ]);
    }

    List<Widget> section(
        String title, IconData icon, List<TlCampaign> items) {
      if (items.isEmpty) return const [];
      return [
        _sectionHeader(icon, title, items.length),
        const SizedBox(height: 8),
        _grid([
          for (final c in items)
            _card(c, c.ownerId == _repo.uid, mine[c.id]),
        ]),
        const SizedBox(height: 4),
      ];
    }

    return _list('tests', [
      ...section('Acceptées, à vous de jouer', Icons.verified_rounded,
          tests.where((c) => mine[c.id] == 'accepted').toList()),
      ...section('Candidatures en attente', Icons.hourglass_top_rounded,
          tests.where((c) => mine[c.id] == 'pending').toList()),
      ...section(
          'Autres candidatures',
          Icons.history_rounded,
          tests
              .where((c) =>
                  mine[c.id] != 'accepted' && mine[c.id] != 'pending')
              .toList()),
    ]);
  }

  // ─────────────────────────── Modération ───────────────────────────────────

  Widget _moderationTab(List<TlCampaign> review, List<TlCampaign> all) {
    final names = {for (final c in all) c.id: c.name};

    return _list('moderation', [
      _sectionHeader(Icons.flag_outlined, 'Signalements', null),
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
              onAction: () => setState(() {
                _reportsFuture = _repo.reports();
              }),
            );
          }
          if (!snap.hasData) return const _ShimmerBox(height: 56, radius: 14);

          final reports = snap.data!;
          if (reports.isEmpty) {
            return _emptyState(Icons.verified_rounded,
                'Aucun signalement.', 'Tout est calme.');
          }
          return Column(
            children: [
              for (final r in reports)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: _panel(radius: 14),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 0),
                      onTap: () => _open(TestLabCampaignPage(
                          id: r['campaign_id'] as String)),
                      leading: const CircleAvatar(
                        radius: 15,
                        backgroundColor: _C.soft,
                        child: Icon(Icons.flag_rounded,
                            color: _C.danger, size: 15),
                      ),
                      title: Text('${r['reason']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w800)),
                      subtitle: Text(
                          names[r['campaign_id']] ??
                              'Campagne ${r['campaign_id']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10.5)),
                      trailing: _resolving.contains(r['id'])
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _C.violet),
                            )
                          : IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              tooltip: 'Marquer comme traité',
                              onPressed: () => _resolve(r['id'] as String),
                              icon: const Icon(Icons.task_alt_rounded,
                                  color: _C.violet),
                            ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      _sectionHeader(
          Icons.fact_check_outlined, 'Campagnes à valider', review.length),
      const SizedBox(height: 8),
      if (review.isEmpty)
        _emptyState(Icons.verified_outlined, 'Aucune campagne à valider.',
            'Les nouvelles campagnes soumises apparaîtront ici.')
      else
        _grid([
          for (final c in review) _card(c, c.ownerId == _repo.uid, null),
        ]),
    ]);
  }

  // ─────────────────────────── Carte campagne ───────────────────────────────

  Widget _grid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (_, box) {
        final columns = box.maxWidth >= 660 ? 2 : 1;
        final width = (box.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < cards.length; i++)
              SizedBox(width: width, child: _reveal(i, cards[i])),
          ],
        );
      },
    );
  }

  Widget _card(TlCampaign c, bool owner, String? application) {
    final like = _effectiveLike(c.id);
    final action = _action(c, owner, application);
    final meta = _meta(c.status);
    final deadline = _deadline(c);
    final type = c.text('test_type');
    final seats = c.text('seats');
    final hasAb =
        c.text('variant_a').isNotEmpty && c.text('variant_b').isNotEmpty;
    void open() => _open(TestLabCampaignPage(id: c.id));
    final updating = _updating.contains(c.id);

    final buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(9));
    const buttonText = TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800);

    // Bouton principal : "Gérer" ouvre la feuille de gestion pour le propriétaire
    VoidCallback primaryAction = () {
      if (owner) {
        _showOwnerSheet(c);
      } else {
        open();
      }
    };

    return Container(
      decoration: _panel(radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: open,
          onLongPress: owner ? () => _showOwnerSheet(c) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 8,
                child: Stack(fit: StackFit.expand, children: [
                  _cover(c.id),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: _badge(
                        icon: meta.icon,
                        label: tlStatuses[c.status] ?? c.status,
                        color: meta.color),
                  ),
                  if (deadline != null)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: _badge(
                          icon: Icons.timer_outlined,
                          label: deadline.label,
                          color: deadline.color),
                    ),
                  if (owner)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: _badge(
                          icon: Icons.star_rounded,
                          label: 'Votre campagne',
                          color: _C.violet),
                    ),
                  if (owner)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Material(
                        color: Colors.white.withOpacity(0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _showOwnerSheet(c),
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(Icons.more_horiz_rounded,
                                size: 16, color: _C.violet),
                          ),
                        ),
                      ),
                    ),
                  if (updating)
                    Positioned.fill(
                      child: Container(
                        color: Colors.white.withOpacity(0.55),
                        child: const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: _C.violet),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: _C.ink)),
                    const SizedBox(height: 2),
                    Text('${c.text('product')} · ${c.text('city')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: _C.muted)),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        _infoPill(
                            _catIcons[c.category] ?? Icons.category_outlined,
                            _C.violet,
                            tlCategories[c.category] ?? c.category),
                        if (type.isNotEmpty)
                          _infoPill(
                              _typeIcons[type] ?? Icons.science_outlined,
                              _C.violet,
                              tlTypes[type] ?? type),
                        if (seats.isNotEmpty)
                          _infoPill(Icons.groups_outlined, _C.violet,
                              '$seats places'),
                        if (c.text('reward').isNotEmpty)
                          _infoPill(Icons.card_giftcard_outlined,
                              _C.warning, 'Récompense'),
                        if (hasAb)
                          _infoPill(Icons.compare_arrows_rounded, _C.violet,
                              'A/B'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _likeButton(c.id, like),
                        const Spacer(),
                        if (action.primary)
                          FilledButton.icon(
                            onPressed: updating ? null : primaryAction,
                            style: FilledButton.styleFrom(
                              backgroundColor: _C.violet,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: const Size(0, 30),
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              shape: buttonShape,
                            ),
                            icon: Icon(action.icon, size: 14),
                            label: Text(action.label, style: buttonText),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: updating ? null : open,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _C.violet,
                              side: const BorderSide(color: _C.line),
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: const Size(0, 30),
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              shape: buttonShape,
                            ),
                            icon: Icon(action.icon, size: 14),
                            label: Text(action.label, style: buttonText),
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
    final color = like.mine ? _C.violet : _C.muted;
    return TextButton.icon(
      onPressed: () => _like(id, like.mine),
      style: TextButton.styleFrom(
        foregroundColor: color,
        backgroundColor: like.mine ? _C.soft : Colors.transparent,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      icon: AnimatedScale(
        scale: like.mine ? 1.12 : 1,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        child: Icon(
          like.mine
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          size: 16,
        ),
      ),
      label: Text('${like.count}',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }

  Widget _badge(
      {required IconData icon, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ],
      ),
    );
  }

  Widget _cover(String id) {
    final async = ref.watch(tlCoverProvider(id));
    const fallback = ColoredBox(
      color: _C.soft,
      child: Center(
        child: Icon(Icons.science_outlined, color: _C.violet, size: 28),
      ),
    );
    if (async.isLoading) return const _ShimmerBox();
    final url = async.valueOrNull;
    if (url == null) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : const _ShimmerBox(),
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  // ─────────────────────────── Structure & états ────────────────────────────

  Widget _list(String key, List<Widget> children) => RefreshIndicator(
        color: _C.violet,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: ListView(
          key: PageStorageKey(key),
          primary: true,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 84),
          children: [
            _centered(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      );

  Widget _sectionHeader(IconData icon, String title, int? count,
      {Widget? trailing}) {
    return Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: _C.soft,
          child: Icon(icon, size: 14, color: _C.violet),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            count == null ? title : '$title ($count)',
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w900, color: _C.ink),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _infoPill(IconData icon, Color color, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3.5),
          Text(label,
              style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: color)),
        ],
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String text,
      {String? actionLabel, VoidCallback? onAction}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: _panel(radius: 16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: _C.soft,
            child: Icon(icon, size: 22, color: _C.violet),
          ),
          const SizedBox(height: 10),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _C.ink)),
          const SizedBox(height: 4),
          Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11, height: 1.4, color: _C.muted)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: _C.violet,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9)),
              ),
              child: Text(actionLabel,
                  style: const TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reveal(int i, Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 240 + min(i, 6) * 40),
      curve: Curves.easeOutCubic,
      builder: (_, v, ch) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: ch),
      ),
      child: child,
    );
  }

  Widget _loadingScaffold() {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: _appBar(),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: const [
          _ShimmerBox(height: 60, radius: 16),
          SizedBox(height: 10),
          _ShimmerBox(height: 42, radius: 12),
          SizedBox(height: 10),
          _ShimmerBox(height: 80, radius: 16),
          SizedBox(height: 12),
          _ShimmerBox(height: 200, radius: 16),
        ],
      ),
    );
  }

  Widget _errorScaffold() {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: _appBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: _emptyState(
            Icons.wifi_off_rounded,
            'Chargement impossible.',
            'Vérifiez votre connexion internet puis réessayez.',
            actionLabel: 'Réessayer',
            onAction: () => ref.invalidate(tlHomeProvider),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── Légende ──────────────────────────────────────

  void _legendSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Comprendre les statuts',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _C.ink)),
            const SizedBox(height: 6),
            for (final e in _statusMeta.entries)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: _C.soft,
                  child: Icon(e.value.icon, color: e.value.color, size: 16),
                ),
                title: Text(tlStatuses[e.key] ?? e.key,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: e.value.color)),
                subtitle: Text(e.value.desc,
                    style: const TextStyle(fontSize: 10.5)),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── Shimmer (squelettes) ───────────────────────────

class _ShimmerBox extends StatefulWidget {
  const _ShimmerBox({this.height, this.radius = 0});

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
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.6 + 3.2 * t, -0.3),
              end: Alignment(-0.6 + 3.2 * t, 0.3),
              colors: const [_C.soft, Color(0xFFE7E3FC), _C.soft],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}
