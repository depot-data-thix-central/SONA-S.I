import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'storage_service.dart';

/// Upload helper du module Network, maintenant sur Cloudflare R2.
class UploadService {
  static const String avatarBucket = 'avatars';
  static const String storyBucket = 'stories';

  final SupabaseClient _client;
  UploadService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  Future<String> uploadAvatar(PlatformFile file, String userId) async {
    final ext = _extOf(file.name);
    final path = 'avatars/$userId/${_stamp()}$ext';
    return _uploadPublic(bucket: avatarBucket, file: file, objectPath: path);
  }

  Future<String> uploadStoryImage(PlatformFile file) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('Utilisateur non connecte.');
    final ext = _extOf(file.name);
    final path = 'stories/$uid/${_stamp()}$ext';
    return _uploadPublic(bucket: storyBucket, file: file, objectPath: path);
  }

  Future<String> _uploadPublic({
    required String bucket,
    required PlatformFile file,
    required String objectPath,
  }) async {
    try {
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception('Fichier sans bytes: active withData=true dans FilePicker.');
      }
      final url = await StorageService.instance.upload(
        bucket: bucket,
        path: objectPath,
        bytes: bytes,
        contentType: _contentTypeForPath(file.name),
      );
      if (url.trim().isEmpty) throw Exception('Storage: URL vide.');
      return url;
    } catch (e) {
      debugPrint('UploadService: upload failed bucket=$bucket path=$objectPath err=$e');
      rethrow;
    }
  }

  String _stamp() => DateTime.now().toIso8601String().replaceAll(':', '-');

  String _extOf(String filename) {
    final dot = filename.lastIndexOf('.');
    if (dot == -1) return '.jpg';
    final ext = filename.substring(dot).toLowerCase();
    if (ext.length > 6) return '.jpg';
    return ext;
  }

  String _contentTypeForPath(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.webp')) return 'image/webp';
    if (p.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }
}
