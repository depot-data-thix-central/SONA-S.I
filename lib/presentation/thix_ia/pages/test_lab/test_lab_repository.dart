
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_lab_core.dart';

class TlRepository {
  SupabaseClient get _db => Supabase.instance.client;

  String? get uid => _db.auth.currentUser?.id;

  StorageFileApi get _files => _db.storage.from('test-lab');

  Future<bool> isAdmin() async =>
      await _db.rpc('tl_is_admin') == true;

  Future<List<TlCampaign>> campaigns() async {
    final rows = await _db
        .from('test_lab_campaigns')
        .select()
        .order('created_at', ascending: false);

    return rows.map(TlCampaign.new).toList();
  }

  Future<TlCampaign> campaign(String id) async {
    final row = await _db
        .from('test_lab_campaigns')
        .select()
        .eq('id', id)
        .single();

    return TlCampaign(row);
  }

  Future<Map<String, String>> myApplications() async {
    final userId = uid;

    if (userId == null) {
      throw StateError('Utilisateur non connecté.');
    }

    final rows = await _db
        .from('test_lab_applications')
        .select('campaign_id, status')
        .eq('tester_id', userId);

    return {
      for (final r in rows)
        r['campaign_id'] as String: r['status'] as String,
    };
  }

  Future<List<Map<String, dynamic>>> applications(String id) =>
      _db
          .from('test_lab_applications')
          .select()
          .eq('campaign_id', id)
          .order('created_at');

  Future<List<Map<String, dynamic>>> feedback(String id) =>
      _db
          .from('test_lab_feedback')
          .select()
          .eq('campaign_id', id)
          .order('created_at');

  Future<String?> analysis(String id) async {
    final rows = await _db
        .from('test_lab_analyses')
        .select('content')
        .eq('campaign_id', id)
        .order('created_at', ascending: false)
        .limit(1);

    return rows.isEmpty ? null : rows.first['content'] as String;
  }

  Future<List<Map<String, dynamic>>> reports() =>
      _db
          .from('test_lab_reports')
          .select()
          .eq('resolved', false)
          .order('created_at');

  // Création : retourne l'identifiant de la campagne.
  Future<String> create(Map<String, dynamic> data) async {
    final row = await _db
        .from('test_lab_campaigns')
        .insert(data)
        .select('id')
        .single();

    return row['id'] as String;
  }

  Future<void> update(String id, Map<String, dynamic> data) =>
      _db
          .from('test_lab_campaigns')
          .update(data)
          .eq('id', id);

  Future<void> apply(String id, String motivation) =>
      _db.from('test_lab_applications').insert({
        'campaign_id': id,
        'motivation': motivation,
        'consent': true,
      });

  Future<void> decide(String applicationId, String status) =>
      _db
          .from('test_lab_applications')
          .update({'status': status})
          .eq('id', applicationId);

  Future<void> sendFeedback(Map<String, dynamic> data) =>
      _db.from('test_lab_feedback').insert(data);

  Future<void> report(String id, String reason) =>
      _db.from('test_lab_reports').insert({
        'campaign_id': id,
        'reason': reason,
      });

  Future<void> resolve(String reportId) =>
      _db
          .from('test_lab_reports')
          .update({'resolved': true})
          .eq('id', reportId);

  Future<void> analyze(String id) =>
      _db.functions.invoke(
        'sona-testlab-analyze',
        body: {'campaign_id': id},
      );

  Future<void> upload(String folder, XFile file) async {
    final ext = file.name.split('.').last.toLowerCase();

    final type = const {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
    }[ext];

    if (type == null) {
      throw StateError(
        'Format accepté : JPG, PNG, WEBP, MP4, MOV.',
      );
    }

    final bytes = await file.readAsBytes();

    if (bytes.length > 50 * 1024 * 1024) {
      throw StateError('Fichier supérieur à 50 Mo.');
    }

    final path =
        '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';

    await _files.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: type),
    );
  }

  Future<List<({String name, String url})>> media(
    String folder,
  ) async {
    final items = await _files.list(path: folder);

    return [
      for (final f in items)
        if (f.id != null)
          (
            name: f.name,
            url: await _files.createSignedUrl(
              '$folder/${f.name}',
              3600,
            ),
          ),
    ];
  }
}

final tlRepoProvider = Provider((ref) => TlRepository());

final tlHomeProvider = FutureProvider.autoDispose((ref) async {
  final repo = ref.watch(tlRepoProvider);

  if (repo.uid == null) {
    throw StateError(
      'Connectez-vous pour accéder au TEST LAB.',
    );
  }

  return (
    campaigns: await repo.campaigns(),
    mine: await repo.myApplications(),
    admin: await repo.isAdmin(),
  );
});

final tlDetailProvider =
    FutureProvider.autoDispose.family((ref, String id) async {
  final repo = ref.watch(tlRepoProvider);

  return (
    campaign: await repo.campaign(id),
    applications: await repo.applications(id),
    feedback: await repo.feedback(id),
    analysis: await repo.analysis(id),
    admin: await repo.isAdmin(),
  );
});
