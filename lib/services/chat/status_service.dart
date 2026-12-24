// lib/services/chat/status_service.dart
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../models/chat/user_status_story.dart';
import '../storage_service.dart'; // ✅ R2 via upload-proxy + r2-sign

class StatusService {
  final SupabaseClient _supabase;

  StatusService(this._supabase);

  String get _uid => _supabase.auth.currentUser?.id ?? '';

  // ============================================================
  // HELPERS
  // ============================================================

  /// Content-Type à partir de l'extension (image ou vidéo).
  String _contentTypeForExtension(String ext, {bool isVideo = false}) {
    final e = ext.toLowerCase().replaceAll('.', '');
    switch (e) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
        return 'image/heic';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      default:
        return isVideo ? 'video/mp4' : 'image/jpeg';
    }
  }

  /// Supprime (best-effort) le fichier R2 correspondant à une URL.
  /// • URL publique R2 : https://pub-xxx.r2.dev/<bucket>/<path>
  /// • URL legacy Supabase Storage : https://xxx.supabase.co/storage/v1/object/public/<bucket>/<path>
  Future<void> _deleteMediaFromUrl(String? url) async {
    if (url == null || url.isEmpty) return;
    try {
      final uri = Uri.parse(url);

      if (url.contains('r2.dev')) {
        final fullPath = uri.path.startsWith('/') ? uri.path.substring(1) : uri.path;
        final parts = fullPath.split('/');
        if (parts.length >= 2) {
          await StorageService.instance.remove(
            bucket: parts.first,
            path: parts.skip(1).join('/'),
          );
        }
      } else if (url.contains('/storage/v1/object/public/')) {
        // Legacy Supabase Storage
        final path = uri.path.replaceFirst('/storage/v1/object/public/', '');
        final bucket = path.split('/').first;
        final filePath = path.replaceFirst('$bucket/', '');
        await _supabase.storage.from(bucket).remove([filePath]);
      }
    } catch (e) {
      debugPrint('[StatusService] delete media error: $e');
    }
  }

  // ============================================================
  // LECTURE
  // ============================================================

  /// Liste des statuts visibles (moi + connexions)
  Future<List<UserStatusStory>> getVisibleStatuses() async {
    try {
      final res = await _supabase.rpc('rpc_get_visible_statuses');
      if (res == null) return [];
      return (res as List)
          .map((e) => UserStatusStory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      debugPrint('❌ getVisibleStatuses: $e');
      return [];
    }
  }

  // ============================================================
  // CRÉATION
  // ============================================================

  /// Créer un statut texte
  Future<String?> createTextStatus({
    required String content,
    String background = '#1D4ED8',
  }) async {
    try {
      final id = await _supabase.rpc('rpc_create_status', params: {
        'p_content': content,
        'p_media_url': null,
        'p_media_type': 'text',
        'p_background': background,
      });
      return id?.toString();
    } catch (e) {
      debugPrint('❌ createTextStatus: $e');
      return null;
    }
  }

  /// ✅ Créer un statut image → upload R2 (bucket `chat-media`) via StorageService
  Future<String?> createImageStatus({
    required Uint8List bytes,
    required String extension,
    String? caption,
  }) async {
    if (_uid.isEmpty) return null;

    final name = '${const Uuid().v4()}.$extension';
    final path = 'statuses/$_uid/$name';

    String uploadedUrl;
    try {
      uploadedUrl = await StorageService.instance.upload(
        bucket: 'chat-media',
        path: path,
        bytes: bytes,
        contentType: _contentTypeForExtension(extension, isVideo: false),
      );
    } catch (e) {
      debugPrint('❌ createImageStatus upload: $e');
      return null;
    }

    try {
      final id = await _supabase.rpc('rpc_create_status', params: {
        'p_content': caption,
        'p_media_url': uploadedUrl,
        'p_media_type': 'image',
        'p_background': '#000000',
      });
      return id?.toString();
    } catch (e) {
      // Rollback : supprime le fichier R2 déjà uploadé
      await _deleteMediaFromUrl(uploadedUrl);
      debugPrint('❌ createImageStatus rpc: $e');
      return null;
    }
  }

  /// ✅ Créer un statut vidéo → upload R2 (bucket `chat-media`) via StorageService
  Future<String?> createVideoStatus({
    required Uint8List bytes,
    required String extension,
    String? caption,
  }) async {
    if (_uid.isEmpty) return null;

    final name = '${const Uuid().v4()}.$extension';
    final path = 'statuses/$_uid/$name';

    String uploadedUrl;
    try {
      uploadedUrl = await StorageService.instance.upload(
        bucket: 'chat-media',
        path: path,
        bytes: bytes,
        contentType: _contentTypeForExtension(extension, isVideo: true),
      );
    } catch (e) {
      debugPrint('❌ createVideoStatus upload: $e');
      return null;
    }

    try {
      final id = await _supabase.rpc('rpc_create_status', params: {
        'p_content': caption,
        'p_media_url': uploadedUrl,
        'p_media_type': 'video',
        'p_background': '#000000',
      });
      return id?.toString();
    } catch (e) {
      // Rollback : supprime le fichier R2 déjà uploadé
      await _deleteMediaFromUrl(uploadedUrl);
      debugPrint('❌ createVideoStatus rpc: $e');
      return null;
    }
  }

  // ============================================================
  // VU / SUPPRESSION
  // ============================================================

  /// Marquer comme vu
  Future<void> markViewed(String statusId) async {
    try {
      await _supabase.rpc('rpc_mark_status_viewed', params: {
        'p_status_id': statusId,
      });
    } catch (e) {
      debugPrint('❌ markViewed: $e');
    }
  }

  /// ✅ Supprimer mon statut ET son fichier R2 associé
  Future<void> deleteStatus(String statusId) async {
    // 1) Récupère l'URL média AVANT la suppression de la ligne
    String? mediaUrl;
    try {
      final row = await _supabase
          .from('status_stories')
          .select('media_url, media_type')
          .eq('id', statusId)
          .maybeSingle();

      if (row != null) {
        final mt = row['media_type']?.toString() ?? 'text';
        if (mt == 'image' || mt == 'video') {
          mediaUrl = row['media_url']?.toString();
        }
      }
    } catch (e) {
      debugPrint('[StatusService] fetch media before delete: $e');
    }

    // 2) Supprime la ligne (RPC)
    try {
      await _supabase.rpc('rpc_delete_status', params: {
        'p_status_id': statusId,
      });
    } catch (e) {
      debugPrint('❌ deleteStatus: $e');
      rethrow;
    }

    // 3) Supprime le fichier R2 (best-effort, après succès du RPC)
    if (mediaUrl != null && mediaUrl.isNotEmpty) {
      await _deleteMediaFromUrl(mediaUrl);
    }
  }

  // ============================================================
  // RÉACTIONS, REPOST, VUES, RÉPONSE
  // ============================================================

  /// Réagir à un statut
  Future<void> react(String statusId, String reaction) async {
    try {
      await _supabase.rpc('rpc_react_to_status', params: {
        'p_status_id': statusId,
        'p_reaction': reaction,
      });
    } catch (e) {
      debugPrint('❌ react: $e');
    }
  }

  /// ✅ Reposter un statut (garde le type et l'URL d'origine — pas de nouvel upload)
  Future<String?> repost(UserStatusStory source) async {
    try {
      String mediaType = 'text';
      String? mediaUrl;

      if (source.isVideo) {
        mediaType = 'video';
        mediaUrl = source.mediaUrl;
      } else if (source.isImage) {
        mediaType = 'image';
        mediaUrl = source.mediaUrl;
      }

      final id = await _supabase.rpc('rpc_create_status', params: {
        'p_content': source.content,
        'p_media_url': mediaUrl,
        'p_media_type': mediaType,
        'p_background': source.background,
      });

      return id?.toString();
    } catch (e) {
      debugPrint('❌ repost: $e');
      return null;
    }
  }

  /// Récupérer la liste des personnes qui ont vu un statut
  Future<List<Map<String, dynamic>>> getViewers(String statusId) async {
    try {
      final res = await _supabase.rpc(
        'rpc_get_status_viewers',
        params: {'p_status_id': statusId},
      );
      if (res == null) return [];
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('❌ getViewers: $e');
      return [];
    }
  }

  /// ✅ Réponse à un statut → message privé au propriétaire (façon WhatsApp).
  Future<void> replyToStatus({
    required String statusId,
    required String text,
  }) async {
    try {
      final uid = _supabase.auth.currentUser?.id;
      if (uid == null) throw StateError('Non connecté');

      // 1) Récupération du statut pour trouver le propriétaire
      final row = await _supabase
          .from('status_stories')
          .select('user_id, content, media_type')
          .eq('id', statusId)
          .single();

      final ownerId = row['user_id'] as String;
      if (ownerId == uid) throw StateError('own_status');

      // 2) Création ou récupération de la conversation 1:1
      final convIdRaw = await _supabase
          .rpc('create_direct_conversation', params: {'p_other_user_id': ownerId});

      final convId = convIdRaw?.toString();
      if (convId == null || convId.isEmpty) {
        throw StateError('Impossible de créer la conversation');
      }

      // 3) Construction de la citation (façon WhatsApp)
      final original = (row['content'] as String?)?.trim() ?? '';
      final excerpt = original.length > 80 ? '${original.substring(0, 80)}…' : original;
      final isMedia = row['media_type'] != null && row['media_type'] != 'text';
      final quote = isMedia ? '↩️ Statut (média)' : '↩️ Statut : « $excerpt »';

      // 4) Envoi du message
      await _supabase.from('messages').insert({
        'conversation_id': convId,
        'sender_id': uid,
        'content': '$quote\n\n$text',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      debugPrint('✅ replyToStatus envoyé dans la conv $convId');
    } catch (e) {
      debugPrint('❌ replyToStatus: $e');
      rethrow;
    }
  }
}
