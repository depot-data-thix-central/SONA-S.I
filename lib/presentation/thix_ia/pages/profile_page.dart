// SONA S.I — Mon profil (thème « Iris » équilibré).
// Déconnexion, suppression de compte, édition, avatar, langue, sécurité, à propos,
// et EXPORT COMPLET des données personnelles (RGPD).
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

// ── Design tokens « Iris » ───────────────────────────────────────────────
abstract final class _Iris {
  static const bg = Color(0xFFFBFAFF);
  static const ink = Color(0xFF221B35);
  static const soft = Color(0xFF766F8A);
  static const line = Color(0xFFEDEAF6);
  static const mist = Color(0xFFF4F1FB);
  static const iris = Color(0xFF6C4CF1);
  static const orchid = Color(0xFFA45CF6);
  static const coral = Color(0xFFFF6B6B);
  static const mint = Color(0xFF0FAF8F);
  static const amber = Color(0xFFE8833A);
  static const maxW = 720.0;
  static const grad = LinearGradient(
    colors: [iris, orchid],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

TextStyle _ts(double s, {Color c = _Iris.ink, FontWeight w = FontWeight.w400, double? h, double? ls}) =>
    TextStyle(fontSize: s, color: c, fontWeight: w, height: h, letterSpacing: ls);

// ── Langue ───────────────────────────────────────────────────────────────
final _langNotifier = ValueNotifier<String?>(null);

String _langCode(BuildContext c) =>
    _langNotifier.value ?? Localizations.maybeLocaleOf(c)?.languageCode ?? 'fr';

String _t(BuildContext c, String fr, String en, [String? sw]) => switch (_langCode(c)) {
      'fr' => fr,
      'sw' => sw ?? en,
      _ => en,
    };

// ── Providers ────────────────────────────────────────────────────────────
final _profileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return null;
  try {
    final row = await Supabase.instance.client
        .from('profiles')
        .select('id, display_name, full_name, avatar_url, photo_url, occupation, '
            'profession, city, country, role_title, bio, created_at')
        .eq('id', user.id)
        .maybeSingle();
    if (row != null) return Map<String, dynamic>.from(row);
  } catch (_) {}
  return {
    'id': user.id,
    'display_name': user.userMetadata?['display_name'] ?? user.email?.split('@').first ?? 'Utilisateur',
    'avatar_url': user.userMetadata?['avatar_url'],
    'created_at': user.createdAt,
  };
});

final _isTesterProvider = FutureProvider.autoDispose<bool>((ref) async {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return false;
  try {
    final row = await Supabase.instance.client
        .from('test_lab_tester_profiles')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();
    return row != null;
  } catch (_) {
    return false;
  }
});

final _isOrganizerProvider = FutureProvider.autoDispose<bool>((ref) async {
  final uid = Supabase.instance.client.auth.currentUser?.id;
  if (uid == null) return false;
  try {
    final row = await Supabase.instance.client
        .from('test_lab_organizer_profiles')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();
    return row != null;
  } catch (_) {
    return false;
  }
});

// ── Page ─────────────────────────────────────────────────────────────────
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  bool _busy = false;

  String? get _email => Supabase.instance.client.auth.currentUser?.email;

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg, style: _ts(13, c: Colors.white)),
        backgroundColor: error ? _Iris.coral : _Iris.iris,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ));
  }

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (success != null && mounted) _toast(success);
    } catch (e) {
      if (mounted) _toast('${_t(context, 'Erreur', 'Error', 'Hitilafu')} : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── EXPORT COMPLET DES DONNÉES (RGPD) ─────────────────────────────────
  Future<void> _exportMyData() async {
    await _run(() async {
      final sb = Supabase.instance.client;
      final user = sb.auth.currentUser!;
      final uid = user.id;

      final errors = <String>[];
      final data = <String, dynamic>{};

      // Safe fetch avec capture d'erreur
      Future<List<Map<String, dynamic>>> safe(
        String label,
        Future<dynamic> Function() fn,
      ) async {
        try {
          final res = await fn();
          if (res is List) {
            return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
          if (res is Map) return [Map<String, dynamic>.from(res)];
          return [];
        } catch (e) {
          errors.add('$label: $e');
          return [];
        }
      }

      // ── 1. Profil ──
      try {
        final p = await sb.from('profiles').select().eq('id', uid).maybeSingle();
        data['profile'] = p == null ? null : Map<String, dynamic>.from(p);
      } catch (e) {
        errors.add('profiles: $e');
        data['profile'] = null;
      }

      // ── 2. Projets ──
      final projects = await safe('thix_projects',
        () => sb.from('thix_projects').select().eq('owner_id', uid));
      data['thix_projects'] = projects;

      // Codes projets pour filtrer les tables liées
      final codes = <String>{};
      for (final p in projects) {
        for (final k in ['code', 'project_code']) {
          final v = p[k]?.toString();
          if (v != null && v.isNotEmpty) codes.add(v);
        }
      }
      final codesArr = codes.toList();

      Future<List<Map<String, dynamic>>> byProject(String table) async {
        if (codesArr.isEmpty) return [];
        return safe(table,
          () => sb.from(table).select().inFilter('project_code', codesArr));
      }

      Future<List<Map<String, dynamic>>> byUser(String table) =>
          safe(table, () => sb.from(table).select().eq('user_id', uid));

      Future<List<Map<String, dynamic>>> byOwnerUid(String table) =>
          safe(table, () => sb.from(table).select().eq('owner_uid', uid));

      // ── 3. Analyses + Business Plan ──
      data['thix_analyses'] = await byProject('thix_analyses');
      data['thix_analysis_sources'] = await byProject('thix_analysis_sources');
      data['thix_bp_config'] = await byProject('thix_bp_config');
      data['thix_bp_documents'] = await byProject('thix_bp_documents');

      // ── 4. IA sessions + messages ──
      final iaSessions = await byProject('thix_ia_sessions');
      data['thix_ia_sessions'] = iaSessions;
      final sessionIds = iaSessions
          .map((s) => s['id']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (sessionIds.isNotEmpty) {
        data['thix_ia_messages'] = await safe('thix_ia_messages',
          () => sb.from('thix_ia_messages').select().inFilter('session_id', sessionIds));
      } else {
        data['thix_ia_messages'] = await byProject('thix_ia_messages');
      }

      // ── 5. Chat ──
      final chats = await byProject('thix_chat_chats');
      data['thix_chat_chats'] = chats;
      final chatIds = chats
          .map((c) => c['id']?.toString() ?? '')
          .where((c) => c.isNotEmpty)
          .toList();
      if (chatIds.isNotEmpty) {
        data['thix_chat_messages'] = await safe('thix_chat_messages',
          () => sb.from('thix_chat_messages').select().inFilter('chat_id', chatIds));
        data['thix_chat_participants'] = await safe('thix_chat_participants',
          () => sb.from('thix_chat_participants').select().inFilter('chat_id', chatIds));
        data['thix_chat_reactions'] = await safe('thix_chat_reactions',
          () => sb.from('thix_chat_reactions').select().inFilter('chat_id', chatIds));
        data['thix_chat_reads'] = await safe('thix_chat_reads',
          () => sb.from('thix_chat_reads').select().inFilter('chat_id', chatIds));
        data['thix_chat_deletions'] = await safe('thix_chat_deletions',
          () => sb.from('thix_chat_deletions').select().inFilter('chat_id', chatIds));
      } else {
        data['thix_chat_messages'] = [];
        data['thix_chat_participants'] = [];
        data['thix_chat_reactions'] = [];
        data['thix_chat_reads'] = [];
        data['thix_chat_deletions'] = [];
      }

      // ── 6. Documents ──
      data['thix_documents'] = await byProject('thix_documents');
      data['thix_document_chunks'] = await byProject('thix_document_chunks');

      // ── 7. Mémoire projet ──
      data['thix_project_memories'] = await byProject('thix_project_memories');
      data['thix_project_facts'] = await byProject('thix_project_facts');
      data['thix_project_questions'] = await byProject('thix_project_questions');
      data['thix_insights'] = await byProject('thix_insights');

      // ── 8. Exécution (toutes les tables thix_execution_*) ──
      const execTables = [
        'thix_execution_budget',
        'thix_execution_compliance',
        'thix_execution_experiments',
        'thix_execution_finances',
        'thix_execution_goals',
        'thix_execution_investors',
        'thix_execution_kpi_snapshots',
        'thix_execution_market_signals',
        'thix_execution_pipeline',
        'thix_execution_projects',
        'thix_execution_reports',
        'thix_execution_risks',
        'thix_execution_roadmap',
        'thix_execution_snapshots',
        'thix_execution_suppliers',
        'thix_execution_tasks',
        'thix_execution_team',
      ];
      for (final t in execTables) {
        data[t] = await byProject(t);
      }

      // ── 9. Portfolio (businesses + tables liées) ──
      final businesses = await byOwnerUid('businesses');
      data['businesses'] = businesses;
      final businessIds = businesses
          .map((b) => b['id']?.toString() ?? '')
          .where((b) => b.isNotEmpty)
          .toList();
      if (businessIds.isNotEmpty) {
        data['business_extras'] = await safe('business_extras',
          () => sb.from('business_extras').select().inFilter('business_id', businessIds));
        data['business_sections'] = await safe('business_sections',
          () => sb.from('business_sections').select().inFilter('business_id', businessIds));
        data['business_stats'] = await safe('business_stats',
          () => sb.from('business_stats').select().inFilter('business_id', businessIds));
        data['business_themes'] = await safe('business_themes',
          () => sb.from('business_themes').select().inFilter('business_id', businessIds));
      } else {
        data['business_extras'] = [];
        data['business_sections'] = [];
        data['business_stats'] = [];
        data['business_themes'] = [];
      }

      // ── 10. Finance personnelle ──
      data['thix_wallets'] = await byUser('thix_wallets');
      data['thix_transactions'] = await byUser('thix_transactions');
      data['thix_savings'] = await byUser('thix_savings');
      data['thix_loans'] = await byUser('thix_loans');
      data['thix_investors'] = await byUser('thix_investors');
      data['thix_investments'] = await byUser('thix_investments');

      // ── 11. Test Lab (optionnel) ──
      try {
        final t = await sb.from('test_lab_tester_profiles').select().eq('user_id', uid).maybeSingle();
        data['test_lab_tester_profiles'] = t == null ? null : Map<String, dynamic>.from(t);
      } catch (_) {}
      try {
        final o = await sb.from('test_lab_organizer_profiles').select().eq('user_id', uid).maybeSingle();
        data['test_lab_organizer_profiles'] = o == null ? null : Map<String, dynamic>.from(o);
      } catch (_) {}

      // ── Summary (nb lignes par table) ──
      final summary = <String, int>{};
      data.forEach((k, v) {
        if (v is List) {
          summary[k] = v.length;
        } else if (v != null) {
          summary[k] = 1;
        } else {
          summary[k] = 0;
        }
      });

      final payload = <String, dynamic>{
        'export_meta': {
          'exported_at': DateTime.now().toIso8601String(),
          'exported_by': 'SONA S.I',
          'format_version': '1.0',
        },
        'account': {
          'user_id': uid,
          'email': user.email,
          'created_at': user.createdAt,
          'metadata': user.userMetadata,
        },
        'summary': summary,
        'data': data,
        if (errors.isNotEmpty) 'errors': errors,
      };

      final json = const JsonEncoder.withIndent('  ').convert(payload);
      final bytes = utf8.encode(json);
      final fileName = 'sona_export_${DateTime.now().millisecondsSinceEpoch}.json';

      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/json', name: fileName)],
        subject: 'SONA S.I — Export de mes données',
        text: 'Export complet des données personnelles SONA S.I.',
      );
    }, success: _t(context, 'Export prêt', 'Export ready', 'Hamisha tayari'));
  }

  // ── Déconnexion ────────────────────────────────────────────────────────
  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_t(ctx, 'Se déconnecter ?', 'Sign out?', 'Toka?'), style: _ts(16, w: FontWeight.w700)),
        content: Text(
          _t(ctx, 'Vous devrez vous reconnecter pour accéder à vos projets.',
              'You will need to sign in again to access your projects.',
              'Utahitaji kuingia tena kufikia miradi yako.'),
          style: _ts(13, c: _Iris.soft, h: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t(ctx, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(13, c: _Iris.soft, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t(ctx, 'Se déconnecter', 'Sign out', 'Toka'), style: _ts(13, c: _Iris.amber, w: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await Supabase.instance.client.auth.signOut();
    }, success: _t(context, 'Déconnecté', 'Signed out', 'Umetoka'));
  }

  // ── Suppression du compte ──────────────────────────────────────────────
  Future<void> _deleteAccount() async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: _Iris.coral.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.warning_amber_rounded, size: 18, color: _Iris.coral),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(_t(ctx, 'Supprimer mon compte ?', 'Delete my account?', 'Futa akaunti yangu?'), style: _ts(16, w: FontWeight.w700))),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            _t(ctx, 'Cette action est définitive. Tous vos projets, analyses, documents et données seront perdus.',
                'This action is permanent. All your projects, analyses, documents and data will be lost.',
                'Kitendo hiki ni cha kudumu. Miradi yako yote, uchambuzi, nyaraka na data vitapotea.'),
            style: _ts(13, c: _Iris.ink, h: 1.5),
          ),
          const SizedBox(height: 10),
          Text(
            _t(ctx, 'Vous devrez créer un nouveau compte pour revenir.',
                'You will have to create a new account to come back.',
                'Utalazimika kuunda akaunti mpya kurudi.'),
            style: _ts(12, c: _Iris.soft, h: 1.4),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t(ctx, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(13, c: _Iris.soft, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t(ctx, 'Continuer', 'Continue', 'Endelea'), style: _ts(13, c: _Iris.coral, w: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final word = _t(context, 'SUPPRIMER', 'DELETE', 'FUTA');
    final confirm = await _askTypedConfirmation(word);
    if (confirm != true || !mounted) return;

    await _run(() async {
      try {
        await Supabase.instance.client.rpc('delete_my_account');
      } catch (_) {
        throw StateError(
            _t(context, 'Suppression indisponible. Contactez le support.',
                'Deletion unavailable. Please contact support.',
                'Kufuta hakupatikani. Wasiliana na usaidizi.'));
      }
      await Supabase.instance.client.auth.signOut();
    }, success: _t(context, 'Compte supprimé', 'Account deleted', 'Akaunti imefutwa'));
  }

  Future<bool?> _askTypedConfirmation(String word) {
    final ctrl = TextEditingController();
    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(_t(ctx, 'Confirmation finale', 'Final confirmation', 'Uthibitisho wa mwisho'),
              style: _ts(15.5, w: FontWeight.w700)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              _t(ctx, 'Tapez « $word » pour confirmer la suppression définitive.',
                  'Type "$word" to confirm permanent deletion.',
                  'Andika "$word" kuthibitisha kufuta kudumu.'),
              style: _ts(13, c: _Iris.soft, h: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setSt(() {}),
              style: _ts(14, w: FontWeight.w700),
              decoration: InputDecoration(
                hintText: word,
                hintStyle: _ts(13, c: _Iris.soft),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _Iris.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _Iris.coral, width: 1.4),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_t(ctx, 'Annuler', 'Cancel', 'Ghairi'), style: _ts(13, c: _Iris.soft, w: FontWeight.w700)),
            ),
            TextButton(
              onPressed: ctrl.text.trim().toUpperCase() == word.toUpperCase() ? () => Navigator.pop(ctx, true) : null,
              child: Text(_t(ctx, 'Supprimer définitivement', 'Delete permanently', 'Futa kabisa'),
                  style: _ts(13, c: ctrl.text.trim().toUpperCase() == word.toUpperCase() ? _Iris.coral : _Iris.soft, w: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  // ── Changement de mot de passe ─────────────────────────────────────────
  Future<void> _resetPassword() async {
    final mail = _email;
    if (mail == null) return;
    await _run(() async {
      await Supabase.instance.client.auth.resetPasswordForEmail(mail);
    }, success: _t(context, 'Email de réinitialisation envoyé', 'Reset email sent', 'Barua imetumwa'));
  }

  // ── Édition du profil ──────────────────────────────────────────────────
  Future<void> _editProfile(Map<String, dynamic> current) async {
    final name = TextEditingController(text: current['display_name']?.toString() ?? '');
    final occ = TextEditingController(text: current['occupation']?.toString() ?? '');
    final city = TextEditingController(text: current['city']?.toString() ?? '');
    final country = TextEditingController(text: current['country']?.toString() ?? '');
    final bio = TextEditingController(text: current['bio']?.toString() ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: _Iris.maxW),
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Material(
            color: Colors.white.withValues(alpha: 0.96),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: _Iris.line, borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(height: 14),
                  Text(_t(ctx, 'Modifier mon profil', 'Edit profile', 'Hariri wasifu'), style: _ts(16, w: FontWeight.w700)),
                  const SizedBox(height: 14),
                  _field(name, _t(ctx, 'Nom affiché', 'Display name', 'Jina la kuonyesha'), icon: Icons.person_outline_rounded),
                  _field(occ, _t(ctx, 'Profession / métier', 'Occupation', 'Kazi'), icon: Icons.work_outline_rounded),
                  _field(city, _t(ctx, 'Ville', 'City', 'Jiji'), icon: Icons.location_city_rounded),
                  _field(country, _t(ctx, 'Pays', 'Country', 'Nchi'), icon: Icons.public_rounded),
                  _field(bio, _t(ctx, 'Bio (optionnel)', 'Bio (optional)', 'Wasifu'), icon: Icons.notes_rounded, lines: 3, max: 400),
                  const SizedBox(height: 6),
                  _primaryBtn(
                    label: _t(ctx, 'Enregistrer', 'Save', 'Hifadhi'),
                    onTap: () => Navigator.pop(ctx, true),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );

    if (saved != true) {
      name.dispose(); occ.dispose(); city.dispose(); country.dispose(); bio.dispose();
      return;
    }

    await _run(() async {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      await Supabase.instance.client.from('profiles').upsert({
        'id': uid,
        'display_name': name.text.trim(),
        'full_name': name.text.trim(),
        'occupation': occ.text.trim(),
        'city': city.text.trim(),
        'country': country.text.trim(),
        'bio': bio.text.trim(),
      });
      ref.invalidate(_profileProvider);
    }, success: _t(context, 'Profil mis à jour', 'Profile updated', 'Wasifu umehifadhiwa'));

    name.dispose(); occ.dispose(); city.dispose(); country.dispose(); bio.dispose();
  }

  // ── Avatar ─────────────────────────────────────────────────────────────
  Future<void> _changeAvatar() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 800);
    if (file == null || !mounted) return;
    await _run(() async {
      final uid = Supabase.instance.client.auth.currentUser!.id;
      final bytes = await file.readAsBytes();
      final ext = file.name.split('.').last.toLowerCase();
      final path = 'avatars/$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await Supabase.instance.client.storage.from('avatars').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: 'image/$ext', upsert: true),
          );
      final url = Supabase.instance.client.storage.from('avatars').getPublicUrl(path);
      await Supabase.instance.client.from('profiles').upsert({
        'id': uid,
        'avatar_url': url,
        'photo_url': url,
      });
      await Supabase.instance.client.auth.updateUser(UserAttributes(data: {'avatar_url': url}));
      ref.invalidate(_profileProvider);
    }, success: _t(context, 'Photo mise à jour', 'Photo updated', 'Picha imehifadhiwa'));
  }

  // ── Navigation externe ─────────────────────────────────────────────────
  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      _toast(_t(context, 'Lien indisponible', 'Link unavailable', 'Kiungo hakipatikani'), error: true);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(_profileProvider);
    final isTester = ref.watch(_isTesterProvider).value ?? false;
    final isOrg = ref.watch(_isOrganizerProvider).value ?? false;

    return Scaffold(
      backgroundColor: _Iris.bg,
      body: Stack(children: [
        const Positioned(top: -80, right: -60, child: _Halo(_Iris.orchid, 200)),
        const Positioned(top: 160, left: -90, child: _Halo(_Iris.coral, 180)),
        Column(children: [
          _topBar(),
          Expanded(
            child: profile.when(
              loading: () => const Center(child: CircularProgressIndicator(color: _Iris.iris)),
              error: (e, _) => Center(child: Text('${_t(context, 'Erreur', 'Error', 'Hitilafu')} : $e', style: _ts(12.5, c: _Iris.coral))),
              data: (p) => _content(p ?? const {}, isTester, isOrg),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _topBar() => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.82),
              border: const Border(bottom: BorderSide(color: _Iris.line)),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _Iris.maxW),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                    child: Row(children: [
                      Semantics(
                        button: true,
                        label: _t(context, 'Retour', 'Back', 'Nyuma'),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, size: 20, color: _Iris.iris),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      Expanded(
                        child: Text(_t(context, 'Mon profil', 'My profile', 'Wasifu wangu'),
                            style: _ts(16, w: FontWeight.w700, ls: -0.2)),
                      ),
                      _langSelector(),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _langSelector() {
    final current = _langCode(context);
    final label = switch (current) { 'fr' => 'FR', 'sw' => 'SW', _ => 'EN' };
    return PopupMenuButton<String>(
      tooltip: _t(context, 'Langue', 'Language', 'Lugha'),
      initialValue: current,
      onSelected: (v) => setState(() => _langNotifier.value = v),
      color: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (_) => [
        _langItem('fr', 'Français', '🇫🇷'),
        _langItem('en', 'English', '🇬🇧'),
        _langItem('sw', 'Kiswahili', '🇹🇿'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _Iris.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.language_rounded, size: 13, color: _Iris.iris),
          const SizedBox(width: 4),
          Text(label, style: _ts(9.5, c: _Iris.iris, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _langItem(String code, String label, String flag) => PopupMenuItem<String>(
        value: code,
        height: 36,
        child: Row(children: [
          Text(flag, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(label, style: _ts(12, w: FontWeight.w600)),
        ]),
      );

  Widget _content(Map<String, dynamic> p, bool isTester, bool isOrg) {
    final name = (p['display_name'] ?? p['full_name'] ?? 'Utilisateur').toString();
    final photo = (p['avatar_url'] ?? p['photo_url'])?.toString() ?? '';
    final mail = _email ?? '';
    final created = p['created_at'] != null ? DateTime.tryParse(p['created_at'].toString()) : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _Iris.maxW),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // ── Carte identité ─────────────────────────────────────
              _Glass(
                blur: true,
                padding: const EdgeInsets.all(18),
                child: Column(children: [
                  Stack(alignment: Alignment.center, children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: _Iris.mist,
                      foregroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
                      child: Text(
                        name.isEmpty ? 'S' : name.characters.first.toUpperCase(),
                        style: _ts(30, c: _Iris.iris, w: FontWeight.w800),
                      ),
                    ),
                    Positioned(
                      right: 0, bottom: 0,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _busy ? null : _changeAvatar,
                          child: Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: _Iris.line),
                              boxShadow: [BoxShadow(color: _Iris.iris.withValues(alpha: 0.15), blurRadius: 8)],
                            ),
                            child: const Icon(Icons.camera_alt_outlined, size: 14, color: _Iris.iris),
                          ),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Text(name, style: _ts(18, w: FontWeight.w800, ls: -0.3)),
                  const SizedBox(height: 2),
                  Text(mail, style: _ts(12, c: _Iris.soft)),
                  if (created != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${_t(context, 'Membre depuis', 'Member since', 'Mwanachama tangu')} ${created.day}/${created.month}/${created.year}',
                      style: _ts(10.5, c: _Iris.soft),
                    ),
                  ],
                  if (isTester || isOrg) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                      if (isOrg) _badge(Icons.business_center_rounded, _t(context, 'Organisateur', 'Organizer', 'Mhudumu'), _Iris.iris),
                      if (isTester) _badge(Icons.science_outlined, _t(context, 'Testeur', 'Tester', 'Mjaribio'), _Iris.mint),
                    ]),
                  ],
                ]),
              ),
              const SizedBox(height: 12),

              // ── Informations personnelles ─────────────────────────
              _sectionTitle(_t(context, 'Informations personnelles', 'Personal information', 'Taarifa binafsi')),
              _Glass(
                child: Column(children: [
                  _infoRow(Icons.person_outline_rounded, _t(context, 'Nom affiché', 'Display name', 'Jina'), name),
                  _divider(),
                  _infoRow(Icons.work_outline_rounded, _t(context, 'Profession', 'Occupation', 'Kazi'),
                      (p['occupation'] ?? p['profession'] ?? '').toString().isEmpty ? '—' : (p['occupation'] ?? p['profession']).toString()),
                  _divider(),
                  _infoRow(Icons.location_city_rounded, _t(context, 'Ville', 'City', 'Jiji'),
                      (p['city'] ?? '').toString().isEmpty ? '—' : p['city'].toString()),
                  _divider(),
                  _infoRow(Icons.public_rounded, _t(context, 'Pays', 'Country', 'Nchi'),
                      (p['country'] ?? '').toString().isEmpty ? '—' : p['country'].toString()),
                  if ((p['bio'] ?? '').toString().trim().isNotEmpty) ...[
                    _divider(),
                    _infoRow(Icons.notes_rounded, _t(context, 'Bio', 'Bio', 'Wasifu'), p['bio'].toString(), lines: 3),
                  ],
                  _divider(),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: _outlineBtn(
                      label: _t(context, 'Modifier le profil', 'Edit profile', 'Hariri wasifu'),
                      icon: Icons.edit_outlined,
                      onTap: _busy ? null : () => _editProfile(p),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 12),

              // ── TEST LAB ──────────────────────────────────────────
              _sectionTitle('SONA TEST LAB'),
              _Glass(
                child: Column(children: [
                  _actionRow(
                    icon: Icons.science_outlined,
                    color: _Iris.mint,
                    title: _t(context, 'Profil testeur', 'Tester profile', 'Wasifu wa mjaribio'),
                    sub: isTester
                        ? _t(context, 'Gérer mes préférences et disponibilités', 'Manage my preferences & availability', 'Dhibiti mapendeleo yangu')
                        : _t(context, 'Devenir testeur', 'Become a tester', 'Kuwa mjaribio'),
                    onTap: () => _toast(_t(context, 'Bientôt disponible', 'Coming soon', 'Hivi karibuni'), error: false),
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.business_center_rounded,
                    color: _Iris.iris,
                    title: _t(context, 'Profil organisateur', 'Organizer profile', 'Wasifu wa mhudumu'),
                    sub: isOrg
                        ? _t(context, 'Gérer mon entreprise', 'Manage my company', 'Dhibiti kampuni yangu')
                        : _t(context, 'Créer mon espace organisateur', 'Create organizer space', 'Unda nafasi ya mhudumu'),
                    onTap: () => _toast(_t(context, 'Bientôt disponible', 'Coming soon', 'Hivi karibuni'), error: false),
                  ),
                ]),
              ),
              const SizedBox(height: 12),

              // ── Préférences ───────────────────────────────────────
              _sectionTitle(_t(context, 'Préférences', 'Preferences', 'Mapendeleo')),
              _Glass(
                child: Column(children: [
                  _actionRow(
                    icon: Icons.language_rounded,
                    color: _Iris.orchid,
                    title: _t(context, 'Langue', 'Language', 'Lugha'),
                    sub: switch (_langCode(context)) {
                      'fr' => 'Français',
                      'sw' => 'Kiswahili',
                      _ => 'English',
                    },
                    onTap: () {
                      showModalBottomSheet<void>(
                        context: context,
                        backgroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (ctx) => SafeArea(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(height: 8),
                            Container(width: 36, height: 4, decoration: BoxDecoration(color: _Iris.line, borderRadius: BorderRadius.circular(2))),
                            const SizedBox(height: 12),
                            for (final (code, label, flag) in const [
                              ('fr', 'Français', '🇫🇷'),
                              ('en', 'English', '🇬🇧'),
                              ('sw', 'Kiswahili', '🇹🇿'),
                            ])
                              ListTile(
                                leading: Text(flag, style: const TextStyle(fontSize: 20)),
                                title: Text(label, style: _ts(14, w: FontWeight.w600)),
                                trailing: _langCode(context) == code
                                    ? const Icon(Icons.check_rounded, color: _Iris.iris)
                                    : null,
                                onTap: () {
                                  setState(() => _langNotifier.value = code);
                                  Navigator.pop(ctx);
                                },
                              ),
                            const SizedBox(height: 8),
                          ]),
                        ),
                      );
                    },
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.notifications_none_rounded,
                    color: _Iris.amber,
                    title: _t(context, 'Notifications', 'Notifications', 'Tahadhari'),
                    sub: _t(context, 'Sélection, tests, récompenses', 'Selection, tests, rewards', 'Uteuzi, majaribio, tuzo'),
                    badge: _t(context, 'Bientôt', 'Soon', 'Karibu'),
                    onTap: null,
                  ),
                ]),
              ),
              const SizedBox(height: 12),

              // ── Sécurité ──────────────────────────────────────────
              _sectionTitle(_t(context, 'Sécurité', 'Security', 'Usalama')),
              _Glass(
                child: Column(children: [
                  _actionRow(
                    icon: Icons.lock_outline_rounded,
                    color: _Iris.iris,
                    title: _t(context, 'Mot de passe', 'Password', 'Nenosiri'),
                    sub: _t(context, 'Recevoir un email de réinitialisation', 'Receive a reset email', 'Pokea barua ya kubadilisha'),
                    onTap: _busy ? null : _resetPassword,
                  ),
                  _divider(),
                  _infoRow(Icons.alternate_email_rounded, 'Email', mail),
                ]),
              ),
              const SizedBox(height: 12),

              // ── Compte (danger zone + export) ─────────────────────
              _sectionTitle(_t(context, 'Compte', 'Account', 'Akaunti'), color: _Iris.coral),
              _Glass(
                child: Column(children: [
                  _actionRow(
                    icon: Icons.download_outlined,
                    color: _Iris.iris,
                    title: _t(context, 'Exporter mes données', 'Export my data', 'Hamisha data yangu'),
                    sub: _t(context, 'Fichier JSON contenant toutes vos données', 'JSON file containing all your data', 'Faili la JSON lenye data yako yote'),
                    onTap: _busy ? null : _exportMyData,
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.logout_rounded,
                    color: _Iris.amber,
                    title: _t(context, 'Se déconnecter', 'Sign out', 'Toka'),
                    sub: _t(context, 'Fermer la session sur cet appareil', 'Sign out from this device', 'Toka kwenye kifaa hiki'),
                    onTap: _busy ? null : _signOut,
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.delete_outline_rounded,
                    color: _Iris.coral,
                    title: _t(context, 'Supprimer mon compte', 'Delete my account', 'Futa akaunti yangu'),
                    sub: _t(context, 'Action définitive et irréversible', 'Permanent and irreversible action', 'Kitendo cha kudumu'),
                    onTap: _busy ? null : _deleteAccount,
                  ),
                ]),
              ),
              const SizedBox(height: 12),

              // ── À propos ──────────────────────────────────────────
              _sectionTitle(_t(context, 'À propos', 'About', 'Kuhusu')),
              _Glass(
                child: Column(children: [
                  _actionRow(
                    icon: Icons.mail_outline_rounded,
                    color: _Iris.soft,
                    title: _t(context, 'Nous contacter', 'Contact us', 'Wasiliana nasi'),
                    sub: 'support@sona-ai.app',
                    onTap: () => _open('mailto:support@sona-ai.app'),
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.description_outlined,
                    color: _Iris.soft,
                    title: _t(context, 'Conditions d’utilisation', 'Terms of service', 'Masharti ya matumizi'),
                    sub: 'www.thixid.com/sona-conditions-dutilisation',
                    onTap: () => _open('https://www.thixid.com/sona-conditions-dutilisation'),
                  ),
                  _divider(),
                  _actionRow(
                    icon: Icons.privacy_tip_outlined,
                    color: _Iris.soft,
                    title: _t(context, 'Confidentialité', 'Privacy policy', 'Sera ya faragha'),
                    sub: 'www.thixid.com/politique-de-confidentialité',
                    onTap: () => _open('https://www.thixid.com/politique-de-confidentialit%C3%A9'),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text('SONA S.I · v1.0.0', style: _ts(11, c: _Iris.soft)),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      ],
    );
  }

  // ── Petits composants ──────────────────────────────────────────────────
  Widget _sectionTitle(String text, {Color color = _Iris.ink}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
        child: Text(text, style: _ts(13, c: color, w: FontWeight.w800, ls: 0.2)),
      );

  Widget _divider() => const Divider(height: 1, color: _Iris.line);

  Widget _badge(IconData i, String label, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 12, color: c),
          const SizedBox(width: 4),
          Text(label, style: _ts(10.5, c: c, w: FontWeight.w800)),
        ]),
      );

  Widget _infoRow(IconData i, String label, String value, {int lines = 1}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: _Iris.iris.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(i, size: 16, color: _Iris.iris),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: _ts(10.5, c: _Iris.soft, w: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value, maxLines: lines, overflow: TextOverflow.ellipsis, style: _ts(13, w: FontWeight.w600)),
            ]),
          ),
        ]),
      );

  Widget _actionRow({
    required IconData icon,
    required Color color,
    required String title,
    String? sub,
    String? badge,
    VoidCallback? onTap,
  }) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(13, w: FontWeight.w600, c: onTap == null ? _Iris.soft : _Iris.ink)),
                if (sub != null) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(10.5, c: _Iris.soft)),
              ]),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: _Iris.mist, borderRadius: BorderRadius.circular(6)),
                child: Text(badge, style: _ts(9.5, c: _Iris.soft, w: FontWeight.w700)),
              ),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 18, color: _Iris.soft),
          ]),
        ),
      );

  Widget _outlineBtn({required String label, IconData? icon, VoidCallback? onTap}) => Material(
        color: Colors.transparent,
        child: Ink(
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _Iris.line),
            borderRadius: BorderRadius.circular(11),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[Icon(icon, size: 15, color: _Iris.iris), const SizedBox(width: 6)],
                Text(label, style: _ts(12.5, c: _Iris.iris, w: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );

  Widget _primaryBtn({required String label, VoidCallback? onTap}) => Material(
        color: Colors.transparent,
        child: Ink(
          height: 42,
          decoration: BoxDecoration(gradient: _Iris.grad, borderRadius: BorderRadius.circular(13)),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: onTap,
            child: Center(child: Text(label, style: _ts(13, c: Colors.white, w: FontWeight.w700))),
          ),
        ),
      );

  Widget _field(TextEditingController c, String label, {IconData? icon, int lines = 1, int? max}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          maxLines: lines,
          maxLength: max,
          style: _ts(13),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: _ts(12, c: _Iris.soft),
            prefixIcon: icon != null ? Icon(icon, size: 17, color: _Iris.iris) : null,
            counterText: '',
            filled: true,
            fillColor: _Iris.mist.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _Iris.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _Iris.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _Iris.iris, width: 1.4),
            ),
          ),
        ),
      );
}

// ── Composants locaux ────────────────────────────────────────────────────
class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = EdgeInsets.zero, this.blur = false});
  final Widget child;
  final EdgeInsets padding;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: blur ? 0.6 : 0.82),
        borderRadius: radius,
        border: Border.all(color: Colors.white, width: 1.1),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (blur) body = BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: body);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: _Iris.iris.withValues(alpha: 0.07), blurRadius: 12, blurStyle: BlurStyle.outer)],
      ),
      child: ClipRRect(borderRadius: radius, child: body),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo(this.color, this.size);
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.10), color.withValues(alpha: 0)]),
            ),
          ),
        ),
      );
}
