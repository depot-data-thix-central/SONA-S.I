/// Media Service (Production Enterprise)
/// ✅ Upload vers Cloudflare R2 via StorageService (upload-proxy + r2-sign)
/// ✅ Cleanup R2 + fallback legacy Supabase Storage
/// ✅ Race-condition-safe batch analytics
import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import 'package:thix_id/models/media_content.dart';
import 'package:thix_id/services/storage_service.dart'; // ✅ R2 via upload-proxy

// ============================================================================
// TYPES & CALLBACKS
// ============================================================================

typedef ProgressCallback = void Function(double progress);

class FeedPage {
  final List<MediaContent> items;
  final List<Map<String, dynamic>> raw;
  const FeedPage({required this.items, required this.raw});

  bool get isEmpty => items.isEmpty;
}

// ============================================================================
// EXCEPTIONS DOMAIN-SPECIFIC
// ============================================================================

class MediaException implements Exception {
  final String code;
  final String message;
  final Object? cause;
  MediaException(this.code, this.message, [this.cause]);

  @override
  String toString() => 'MediaException[$code]: $message';
}

class MediaValidationException extends MediaException {
  MediaValidationException(String code, String message) : super(code, message);
}

class MediaPermissionException extends MediaException {
  MediaPermissionException(String message) : super('PERMISSION_DENIED', message);
}

class MediaUploadException extends MediaException {
  MediaUploadException(String message, [Object? cause])
      : super('UPLOAD_FAILED', message, cause);
}

// ============================================================================
// VALIDATORS
// ============================================================================

class _MediaValidators {
  _MediaValidators._();

  static final _uuidRegex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  static bool isValidUuid(String? id) {
    if (id == null || id.isEmpty) return false;
    return _uuidRegex.hasMatch(id);
  }

  static void requireValidUuid(String? id, String fieldName) {
    if (!isValidUuid(id)) {
      throw MediaValidationException(
        'INVALID_UUID',
        '$fieldName invalide: "$id"',
      );
    }
  }

  static String extractFileName(String url) {
    try {
      final uri = Uri.parse(url);
      final cleanPath = uri.path.split('?').first;
      final name = p.basename(cleanPath);
      if (name.contains('..') || name.contains('/')) {
        return '';
      }
      return name;
    } catch (_) {
      return '';
    }
  }
}

// ============================================================================
// LOGGING
// ============================================================================

class _MediaLogger {
  static const _tag = 'MediaService';

  static void info(String msg, [Map<String, dynamic>? data]) =>
      _log('INFO', msg, data);
  static void warn(String msg, [Map<String, dynamic>? data]) =>
      _log('WARN', msg, data);
  static void error(String msg, [Map<String, dynamic>? data]) =>
      _log('ERROR', msg, data);

  static void _log(String level, String msg, Map<String, dynamic>? data) {
    if (!kDebugMode && level == 'INFO') return;
    final dataStr = data != null
        ? ' ${data.entries.map((e) => '${e.key}=${e.value}').join(', ')}'
        : '';
    debugPrint('[$_tag] [$level] $msg$dataStr');
  }
}

// ============================================================================
// MUTEX (protection race condition)
// ============================================================================

class _AsyncLock {
  Future<void>? _last;

  Future<T> run<T>(Future<T> Function() action) async {
    while (_last != null) {
      try {
        await _last;
      } catch (_) {}
    }
    final completer = Completer<void>();
    _last = completer.future;
    try {
      return await action();
    } finally {
      _last = null;
      completer.complete();
    }
  }
}

// ============================================================================
// MAIN SERVICE
// ============================================================================

class MediaService {
  static MediaService? _instance;

  final SupabaseClient _client;
  final Uuid _uuid = const Uuid();
  final _AsyncLock _flushLock = _AsyncLock();

  final Set<String> _pendingViews = {};
  Timer? _viewTimer;
  int _consecutiveFailures = 0;
  bool _disposed = false;

  static const _maxFileSize = 500 * 1024 * 1024;
  static const _maxThumbSize = 10 * 1024 * 1024;
  static const _maxCoverSize = 5 * 1024 * 1024;
  static const _batchThreshold = 10;
  static const _flushInterval = Duration(seconds: 15);
  static const _maxRetryDelay = Duration(minutes: 2);
  static const _supabaseTimeout = Duration(seconds: 15);
  static const _uploadTimeout = Duration(minutes: 5);

  static const _allowedVideoExts = {
    '.mp4', '.mov', '.avi', '.mkv', '.webm', '.m4v'
  };
  static const _allowedImageExts = {'.jpg', '.jpeg', '.png', '.webp'};

  factory MediaService({SupabaseClient? client}) {
    _instance ??= MediaService._internal(client ?? Supabase.instance.client);
    return _instance!;
  }

  MediaService._internal(this._client) {
    _MediaLogger.info('Initialized', {'client': _client.runtimeType.toString()});
  }

  SupabaseClient get supabase => _client;

  @visibleForTesting
  static void resetForTesting() {
    _instance?.dispose();
    _instance = null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _viewTimer?.cancel();
    _viewTimer = null;
    _MediaLogger.info('Disposed');
  }

  // ============================================================================
  // MIME DETECTION
  // ============================================================================

  String _detectMimeType(Uint8List bytes) {
    if (bytes.length < 12) return 'application/octet-stream';

    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }

    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }

    if (bytes.length >= 8 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      final brand = String.fromCharCodes(bytes.sublist(8, 12));
      if (brand == 'qt  ' || brand == 'M4V ') return 'video/quicktime';
      return 'video/mp4';
    }

    if (bytes[0] == 0x1A &&
        bytes[1] == 0x45 &&
        bytes[2] == 0xDF &&
        bytes[3] == 0xA3) {
      final header = String.fromCharCodes(
          bytes.sublist(0, bytes.length.clamp(0, 100)));
      if (header.contains('webm')) return 'video/webm';
      return 'video/x-matroska';
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x41 &&
        bytes[9] == 0x56 &&
        bytes[10] == 0x49 &&
        bytes[11] == 0x20) {
      return 'video/x-msvideo';
    }

    return 'application/octet-stream';
  }

  // ============================================================================
  // FILE VALIDATION
  // ============================================================================

  void _validateVideo(PlatformFile file) {
    if (file.size > _maxFileSize) {
      throw MediaValidationException(
        'FILE_TOO_LARGE',
        'Vidéo trop volumineuse: ${(file.size / 1024 / 1024).toStringAsFixed(1)} MB '
            '(max ${_maxFileSize ~/ 1024 ~/ 1024} MB)',
      );
    }

    final ext = p.extension(file.name).toLowerCase();
    if (!_allowedVideoExts.contains(ext)) {
      throw MediaValidationException(
        'UNSUPPORTED_FORMAT',
        'Format vidéo non supporté: $ext',
      );
    }

    final bytes = file.bytes;
    if (bytes == null) {
      throw MediaValidationException(
          'NO_BYTES', 'Bytes manquants (withData: true requis)');
    }

    final mime = _detectMimeType(bytes);
    if (!mime.startsWith('video/')) {
      throw MediaValidationException(
        'MIME_MISMATCH',
        'Extension $ext mais MIME détecté: $mime (fichier déguisé?)',
      );
    }
  }

  void _validateImage(PlatformFile file) {
    if (file.size > _maxCoverSize) {
      throw MediaValidationException(
        'FILE_TOO_LARGE',
        'Image trop volumineuse: ${(file.size / 1024 / 1024).toStringAsFixed(1)} MB',
      );
    }

    final ext = p.extension(file.name).toLowerCase();
    if (!_allowedImageExts.contains(ext)) {
      throw MediaValidationException(
          'UNSUPPORTED_FORMAT', 'Format image non supporté: $ext');
    }

    final bytes = file.bytes;
    if (bytes == null) {
      throw MediaValidationException('NO_BYTES', 'Bytes manquants');
    }

    final mime = _detectMimeType(bytes);
    if (!mime.startsWith('image/')) {
      throw MediaValidationException(
        'MIME_MISMATCH',
        'Extension $ext mais MIME détecté: $mime',
      );
    }
  }

  void _validateBytes(Uint8List bytes, String ext, int maxSize) {
    if (bytes.isEmpty) {
      throw MediaValidationException('EMPTY_BYTES', 'Bytes vides');
    }
    if (bytes.length > maxSize) {
      throw MediaValidationException(
        'FILE_TOO_LARGE',
        'Fichier trop volumineux: ${(bytes.length / 1024 / 1024).toStringAsFixed(1)} MB',
      );
    }
    final mime = _detectMimeType(bytes);
    final expected = ext.toLowerCase().replaceAll('.', '');
    if (expected == 'jpg' || expected == 'jpeg') {
      if (mime != 'image/jpeg') {
        throw MediaValidationException(
            'MIME_MISMATCH', 'Attendu JPEG, reçu: $mime');
      }
    } else if (expected == 'png' && mime != 'image/png') {
      throw MediaValidationException(
          'MIME_MISMATCH', 'Attendu PNG, reçu: $mime');
    } else if (expected == 'webp' && mime != 'image/webp') {
      throw MediaValidationException(
          'MIME_MISMATCH', 'Attendu WebP, reçu: $mime');
    }
  }

  // ============================================================================
  // OWNERSHIP & PERMISSIONS
  // ============================================================================

  Future<bool> _isMediaOwner(String mediaId) async {
    _MediaValidators.requireValidUuid(mediaId, 'mediaId');
    final user = _client.auth.currentUser;
    if (user == null) return false;

    try {
      final media = await _client
          .from('media_content')
          .select('user_id')
          .eq('id', mediaId)
          .maybeSingle()
          .timeout(_supabaseTimeout);
      return media?['user_id'] == user.id;
    } catch (e) {
      _MediaLogger.warn('Ownership check failed',
          {'mediaId': mediaId, 'error': '$e'});
      return false;
    }
  }

  bool _isCurrentUserAdmin() {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final role = user.userMetadata?['role'] ?? user.appMetadata?['role'];
    return role == 'admin' || role == 'superadmin';
  }

  Future<void> _checkPermissions(String mediaId) async {
    if (_isCurrentUserAdmin()) return;
    if (await _isMediaOwner(mediaId)) return;
    throw MediaPermissionException('Non autorisé à modifier ce média');
  }

  // ============================================================================
  // BATCH ANALYTICS
  // ============================================================================

  void registerView(String id) {
    if (_disposed) return;
    if (!_MediaValidators.isValidUuid(id)) {
      _MediaLogger.warn('Invalid media id ignored', {'id': id});
      return;
    }
    _flushLock.run(() async {
      _pendingViews.add(id);
      if (_pendingViews.length >= _batchThreshold) {
        await _flushLocked();
      } else {
        _viewTimer ??=
            Timer(_flushInterval, () => _flushLock.run(_flushLocked));
      }
    });
  }

  Future<void> _flushLocked() async {
    _viewTimer?.cancel();
    _viewTimer = null;
    if (_pendingViews.isEmpty) return;

    final batch = _pendingViews.toList();
    _pendingViews.clear();

    try {
      await _client
          .rpc('batch_register_views', params: {'p_media_ids': batch})
          .timeout(_supabaseTimeout);
      _consecutiveFailures = 0;
      _MediaLogger.info('Batch flushed', {'count': batch.length});
    } catch (e) {
      _consecutiveFailures++;
      final delaySec = (30 * (1 << (_consecutiveFailures - 1)))
          .clamp(30, _maxRetryDelay.inSeconds);
      _MediaLogger.warn('Batch flush failed, scheduling retry', {
        'count': batch.length,
        'failures': _consecutiveFailures,
        'retryIn': '${delaySec}s',
      });
      _pendingViews.addAll(batch);
      _viewTimer =
          Timer(Duration(seconds: delaySec), () => _flushLock.run(_flushLocked));
    }
  }

  Future<void> flushPendingViews() => _flushLock.run(_flushLocked);

  // ============================================================================
  // FEED
  // ============================================================================

  Future<FeedPage> fetchEnrichedFeed({
    required List<String> seenIds,
    int limit = 12,
  }) async {
    try {
      final uid = _client.auth.currentUser?.id;
      final data = await _client
          .rpc('get_feed_with_creator', params: {
            'p_seen_ids': seenIds,
            'p_limit': limit,
            'p_uid': uid,
          })
          .timeout(_supabaseTimeout);

      if (data is! List) {
        _MediaLogger.error('Unexpected feed data type',
            {'type': data.runtimeType.toString()});
        return const FeedPage(items: [], raw: []);
      }

      final items = <MediaContent>[];
      final raw = <Map<String, dynamic>>[];
      for (final row in data) {
        if (row is Map) {
          final m = Map<String, dynamic>.from(row);
          raw.add(m);
          items.add(MediaContent.fromJson(m));
        }
      }
      return FeedPage(items: items, raw: raw);
    } catch (e) {
      _MediaLogger.error('fetchEnrichedFeed failed', {'error': '$e'});
      return const FeedPage(items: [], raw: []);
    }
  }

  Future<FeedPage> fetchShuffledFeed({
    required List<String> seenIds,
    int limit = 12,
  }) async {
    try {
      final data = await _client
          .rpc('get_shuffled_feed', params: {
            'p_seen_ids': seenIds,
            'p_limit': limit,
          })
          .timeout(_supabaseTimeout);

      if (data is! List) return const FeedPage(items: [], raw: []);
      final items = data
          .whereType<Map>()
          .map((e) => MediaContent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return FeedPage(items: items, raw: const []);
    } catch (e) {
      _MediaLogger.error('fetchShuffledFeed failed', {'error': '$e'});
      return const FeedPage(items: [], raw: []);
    }
  }

  // ============================================================================
  // LIKES / FOLLOW
  // ============================================================================

  Future<bool> toggleLike(String id) async {
    _MediaValidators.requireValidUuid(id, 'mediaId');
    try {
      final r = await _client
          .rpc('toggle_media_like', params: {'p_media_id': id})
          .timeout(_supabaseTimeout);
      if (r is bool) return r;
      _MediaLogger.warn('toggleLike unexpected return type',
          {'type': r.runtimeType.toString()});
      return false;
    } catch (e) {
      _MediaLogger.error('toggleLike failed', {'id': id, 'error': '$e'});
      return false;
    }
  }

  Future<bool> toggleFollow(String targetId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return false;
    _MediaValidators.requireValidUuid(targetId, 'targetId');
    if (uid == targetId) return false;

    try {
      final result = await _client
          .rpc('toggle_follow', params: {
            'p_follower_id': uid,
            'p_following_id': targetId,
          })
          .timeout(_supabaseTimeout);
      return result == true;
    } catch (e) {
      _MediaLogger.warn('toggleFollow RPC failed, using fallback',
          {'error': '$e'});
      return await _toggleFollowFallback(uid, targetId);
    }
  }

  Future<bool> _toggleFollowFallback(String uid, String targetId) async {
    try {
      final existing = await _client
          .from('follows')
          .select()
          .eq('follower_id', uid)
          .eq('following_id', targetId)
          .maybeSingle()
          .timeout(_supabaseTimeout);

      if (existing != null) {
        await _client
            .from('follows')
            .delete()
            .eq('follower_id', uid)
            .eq('following_id', targetId)
            .timeout(_supabaseTimeout);
        return false;
      } else {
        await _client
            .from('follows')
            .insert({'follower_id': uid, 'following_id': targetId})
            .timeout(_supabaseTimeout);
        return true;
      }
    } catch (e) {
      _MediaLogger.error('toggleFollow fallback failed', {'error': '$e'});
      return false;
    }
  }

  Future<bool> isFollowing(String targetId) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid == targetId) return false;
    _MediaValidators.requireValidUuid(targetId, 'targetId');
    try {
      final ex = await _client
          .from('follows')
          .select('follower_id')
          .eq('follower_id', uid)
          .eq('following_id', targetId)
          .maybeSingle()
          .timeout(_supabaseTimeout);
      return ex != null;
    } catch (e) {
      _MediaLogger.error('isFollowing failed', {'error': '$e'});
      return false;
    }
  }

  Future<Set<String>> getLikedMediaIds(List<String> ids) async {
    if (ids.isEmpty) return {};
    final validIds = ids.where(_MediaValidators.isValidUuid).toList();
    if (validIds.isEmpty) return {};

    try {
      final r = await _client
          .rpc('get_liked_media_ids', params: {'p_media_ids': validIds})
          .timeout(_supabaseTimeout);
      if (r is List) return r.map((e) => e.toString()).toSet();
      return {};
    } catch (e) {
      _MediaLogger.warn('getLikedMediaIds RPC failed, using chunked fallback',
          {'error': '$e'});
      return await _getLikedIdsFallback(validIds);
    }
  }

  Future<Set<String>> _getLikedIdsFallback(List<String> ids) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return {};

    final result = <String>{};
    const chunkSize = 500;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(i, (i + chunkSize).clamp(0, ids.length));
      try {
        final r = await _client
            .from('media_likes')
            .select('media_id')
            .eq('user_id', uid)
            .inFilter('media_id', chunk)
            .timeout(_supabaseTimeout);
        if (r is List) {
          result.addAll(r.map((e) => (e as Map)['media_id'].toString()));
        }
      } catch (e) {
        _MediaLogger.error('getLikedIds chunk failed',
            {'chunk': i, 'error': '$e'});
      }
    }
    return result;
  }

  // ============================================================================
  // PROFILE
  // ============================================================================

  Future<Map<String, dynamic>?> fetchProfile(String userId) async {
    _MediaValidators.requireValidUuid(userId, 'userId');
    try {
      return await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle()
          .timeout(_supabaseTimeout);
    } catch (e) {
      _MediaLogger.error('fetchProfile failed', {'error': '$e'});
      return null;
    }
  }

  Future<Map<String, dynamic>> fetchUserStats(String userId) async {
    _MediaValidators.requireValidUuid(userId, 'userId');
    try {
      final results = await Future.wait([
        _client
            .from('follows')
            .count(CountOption.exact)
            .eq('following_id', userId)
            .timeout(_supabaseTimeout),
        _client
            .from('follows')
            .count(CountOption.exact)
            .eq('follower_id', userId)
            .timeout(_supabaseTimeout),
        _client
            .from('media_content')
            .count(CountOption.exact)
            .eq('user_id', userId)
            .timeout(_supabaseTimeout),
      ]);
      return {
        'followers': results[0],
        'following': results[1],
        'posts': results[2],
      };
    } catch (e) {
      _MediaLogger.error('fetchUserStats failed', {'error': '$e'});
      return {'followers': 0, 'following': 0, 'posts': 0};
    }
  }

  // ============================================================================
  // ADMIN
  // ============================================================================

  Future<List<MediaContent>> fetchAllMedia({int page = 0, int limit = 50}) {
    return fetchAllMediaPaginated(offset: page * limit, limit: limit);
  }

  Future<List<MediaContent>> fetchAllMediaPaginated({
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final data = await _client
          .from('media_content')
          .select()
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1)
          .timeout(_supabaseTimeout);

      if (data is! List) return [];
      return data
          .whereType<Map>()
          .map((e) => MediaContent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      _MediaLogger.error('fetchAllMediaPaginated failed', {'error': '$e'});
      return [];
    }
  }

  // ============================================================================
  // ✅ UPLOAD VERS CLOUDFLARE R2 (via StorageService → upload-proxy)
  // ============================================================================

  /// Upload un fichier vers R2 avec retry. Retourne l'URL publique R2.
  Future<String> _uploadWithRetry(
    Uint8List bytes,
    String path,
    String contentType,
  ) async {
    var attempt = 0;
    const maxAttempts = 3;
    while (true) {
      attempt++;
      try {
        final url = await StorageService.instance
            .upload(
              bucket: 'media',
              path: path,
              bytes: bytes,
              contentType: contentType,
            )
            .timeout(_uploadTimeout);
        return url;
      } catch (e) {
        if (attempt >= maxAttempts) {
          throw MediaUploadException(
              'Upload failed after $maxAttempts attempts', e);
        }
        final delay = Duration(seconds: 1 << (attempt - 1));
        _MediaLogger.warn('Upload retry', {
          'path': path,
          'attempt': attempt,
          'delay': delay.inSeconds,
        });
        await Future.delayed(delay);
      }
    }
  }

  Future<String> _uploadFile(
      PlatformFile f, String base, String expectedType) async {
    if (expectedType == 'video') {
      _validateVideo(f);
    } else if (expectedType == 'image') {
      _validateImage(f);
    }

    final bytes = f.bytes;
    if (bytes == null) {
      throw MediaValidationException('NO_BYTES', 'withData: true requis');
    }

    final ext = p.extension(f.name).toLowerCase();
    final name = '${_uuid.v4()}$ext';
    final path = '$base/$name';
    final mime = _detectMimeType(bytes);

    return _uploadWithRetry(bytes, path, mime);
  }

  Future<String> _uploadBytes(Uint8List bytes, String base, String ext) async {
    _validateBytes(bytes, ext, _maxThumbSize);
    final name = '${_uuid.v4()}$ext';
    final path = '$base/$name';
    final mime = _detectMimeType(bytes);
    return _uploadWithRetry(bytes, path, mime);
  }

  Future<Uint8List?> _generateThumbnail(PlatformFile videoFile) async {
    if (kIsWeb) return null;
    final path = videoFile.path;
    if (path == null) return null;
    try {
      return await VideoThumbnail.thumbnailData(
        video: path,
        imageFormat: ImageFormat.JPEG,
        quality: 75,
        maxWidth: 720,
      ).timeout(const Duration(seconds: 10), onTimeout: () => null);
    } catch (e) {
      _MediaLogger.warn('Thumbnail generation failed', {'error': '$e'});
      return null;
    }
  }

  // ============================================================================
  // ✅ CLEANUP — supprime depuis R2 (via r2-sign) ou legacy Supabase Storage
  // ============================================================================

  /// Supprime (best-effort) une liste d'URLs (R2 publique ou legacy Supabase).
  Future<void> _cleanupFiles(List<String> urls) async {
    final validUrls = urls.where((u) => u.isNotEmpty).toList();
    if (validUrls.isEmpty) return;

    for (final url in validUrls) {
      await _deleteMediaFromUrl(url);
    }

    _MediaLogger.info('Cleaned up orphaned files', {'count': validUrls.length});
  }

  /// Supprime un fichier à partir de son URL (R2 ou legacy Supabase Storage).
  Future<void> _deleteMediaFromUrl(String url) async {
    try {
      final uri = Uri.parse(url);

      if (url.contains('r2.dev')) {
        // URL publique R2 : https://pub-xxx.r2.dev/<bucket>/<path>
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
        final p = uri.path.replaceFirst('/storage/v1/object/public/', '');
        final bucket = p.split('/').first;
        final filePath = p.replaceFirst('$bucket/', '');
        await _client.storage.from(bucket).remove([filePath]);
      }
    } catch (e) {
      _MediaLogger.warn('Cleanup failed', {'url': url, 'error': '$e'});
    }
  }

  // ============================================================================
  // CREATE
  // ============================================================================

  Future<MediaContent> insertWithFiles(
    MediaContent item, {
    PlatformFile? coverFile,
    PlatformFile? videoFile,
    List<PlatformFile>? episodeFiles,
    double trimStart = 0.0,
    double trimEnd = 0.0,
    bool muteOriginal = false,
    String? musicPath,
    String? voicePath,
    ProgressCallback? onProgress,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw MediaPermissionException('Utilisateur non connecté');
    }

    final nid = _uuid.v4();
    final uploadedUrls = <String>[];

    final totalSteps = 1 + (episodeFiles?.length ?? 0) + 1 + 1;
    var doneSteps = 0;
    void bump() {
      doneSteps++;
      onProgress?.call((doneSteps / totalSteps).clamp(0.0, 1.0));
    }

    String? coverUrl, videoUrl;
    final episodeUrls = <String>[];

    try {
      if (videoFile != null) {
        videoUrl =
            await _uploadFile(videoFile, 'thix_media/$nid/videos', 'video');
        uploadedUrls.add(videoUrl);
      }
      bump();

      if (episodeFiles != null) {
        for (final ep in episodeFiles) {
          final url =
              await _uploadFile(ep, 'thix_media/$nid/episodes', 'video');
          episodeUrls.add(url);
          uploadedUrls.add(url);
          bump();
        }
      }

      if (coverFile != null) {
        coverUrl =
            await _uploadFile(coverFile, 'thix_media/$nid/covers', 'image');
        uploadedUrls.add(coverUrl);
      } else if (videoFile != null) {
        final thumb = await _generateThumbnail(videoFile);
        if (thumb != null) {
          coverUrl =
              await _uploadBytes(thumb, 'thix_media/$nid/covers', '.jpg');
          uploadedUrls.add(coverUrl);
        }
      }
      bump();

      final ins = item
          .copyWith(
            id: nid,
            userId: user.id,
            coverUrl: coverUrl,
            videoUrl: videoUrl,
            episodesUrls: episodeUrls,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          )
          .toJson();

      ins['trim_start'] = trimStart;
      ins['trim_end'] = trimEnd;
      ins['mute_original'] = muteOriginal;
      if (musicPath != null) ins['music_path'] = musicPath;
      if (voicePath != null) ins['voice_path'] = voicePath;

      final res = await _client
          .from('media_content')
          .insert(ins)
          .select()
          .single()
          .timeout(_supabaseTimeout);

      bump();
      _MediaLogger.info('Media created', {'id': nid});
      return MediaContent.fromJson(Map<String, dynamic>.from(res as Map));
    } catch (e, stack) {
      await _cleanupFiles(uploadedUrls);
      _MediaLogger.error('insertWithFiles failed with details', {
        'id': nid,
        'rolledBack': uploadedUrls.length,
        'error': e.toString(),
        'stack': stack.toString(),
      });
      if (e is MediaException) rethrow;
      throw MediaUploadException(
          'Échec de la publication : ${e.toString()}', e);
    }
  }

  // ============================================================================
  // UPDATE
  // ============================================================================

  Future<MediaContent> updateWithFiles(
    MediaContent ex, {
    PlatformFile? newCoverFile,
    PlatformFile? newVideoFile,
    List<PlatformFile>? newEpisodeFiles,
    double? trimStart,
    double? trimEnd,
    bool? muteOriginal,
    String? musicPath,
    String? voicePath,
    ProgressCallback? onProgress,
  }) async {
    _MediaValidators.requireValidUuid(ex.id, 'mediaId');
    await _checkPermissions(ex.id);

    final uploadedUrls = <String>[];
    final totalSteps = 1 + (newEpisodeFiles?.length ?? 0) + 1 + 1;
    var doneSteps = 0;
    void bump() {
      doneSteps++;
      onProgress?.call((doneSteps / totalSteps).clamp(0.0, 1.0));
    }

    String? coverUrl = ex.coverUrl;
    String? videoUrl = ex.videoUrl;
    final episodeUrls = List<String>.from(ex.episodesUrls);

    try {
      if (newVideoFile != null) {
        videoUrl = await _uploadFile(
            newVideoFile, 'thix_media/${ex.id}/videos', 'video');
        uploadedUrls.add(videoUrl);
      }
      bump();

      if (newEpisodeFiles != null) {
        for (final ep in newEpisodeFiles) {
          final url =
              await _uploadFile(ep, 'thix_media/${ex.id}/episodes', 'video');
          episodeUrls.add(url);
          uploadedUrls.add(url);
          bump();
        }
      }

      if (newCoverFile != null) {
        coverUrl = await _uploadFile(
            newCoverFile, 'thix_media/${ex.id}/covers', 'image');
        uploadedUrls.add(coverUrl);
      } else if (newVideoFile != null &&
          (coverUrl == null || coverUrl.isEmpty)) {
        final thumb = await _generateThumbnail(newVideoFile);
        if (thumb != null) {
          coverUrl =
              await _uploadBytes(thumb, 'thix_media/${ex.id}/covers', '.jpg');
          uploadedUrls.add(coverUrl);
        }
      }
      bump();

      final updated = ex.copyWith(
        coverUrl: coverUrl,
        videoUrl: videoUrl,
        episodesUrls: episodeUrls,
        updatedAt: DateTime.now(),
      );

      final updateData = updated.toJson();
      if (trimStart != null) updateData['trim_start'] = trimStart;
      if (trimEnd != null) updateData['trim_end'] = trimEnd;
      if (muteOriginal != null) updateData['mute_original'] = muteOriginal;
      if (musicPath != null) updateData['music_path'] = musicPath;
      if (voicePath != null) updateData['voice_path'] = voicePath;

      await _client
          .from('media_content')
          .update(updateData)
          .eq('id', ex.id)
          .timeout(_supabaseTimeout);

      bump();
      _MediaLogger.info('Media updated', {'id': ex.id});
      return updated;
    } catch (e, stack) {
      await _cleanupFiles(uploadedUrls);
      _MediaLogger.error('updateWithFiles failed with details', {
        'id': ex.id,
        'error': e.toString(),
        'stack': stack.toString(),
      });
      if (e is MediaException) rethrow;
      throw MediaUploadException(
          'Échec de la mise à jour : ${e.toString()}', e);
    }
  }

  Future<void> updateMediaMeta(
      String mediaId, Map<String, dynamic> updates) async {
    _MediaValidators.requireValidUuid(mediaId, 'mediaId');
    await _checkPermissions(mediaId);

    try {
      await _client
          .from('media_content')
          .update(updates)
          .eq('id', mediaId)
          .timeout(_supabaseTimeout);
      _MediaLogger.info('Media metadata updated', {'id': mediaId});
    } catch (e) {
      _MediaLogger.error('updateMediaMeta failed',
          {'id': mediaId, 'error': '$e'});
      throw MediaException(
          'UPDATE_FAILED', 'Impossible de mettre à jour le média', e);
    }
  }

  // ============================================================================
  // DELETE  ✅ supprime aussi les fichiers R2
  // ============================================================================

  Future<void> deleteMedia(MediaContent item) async {
    _MediaValidators.requireValidUuid(item.id, 'mediaId');
    await _checkPermissions(item.id);

    // 1) Récupère les URLs média (R2 ou legacy)
    final urlsToDelete = <String>[];
    if (item.videoUrl.isNotEmpty) urlsToDelete.add(item.videoUrl);
    if (item.coverUrl.isNotEmpty) urlsToDelete.add(item.coverUrl);
    urlsToDelete.addAll(item.episodesUrls.where((u) => u.isNotEmpty));

    try {
      // 2) Supprime les fichiers (R2 + fallback legacy) — best-effort
      if (urlsToDelete.isNotEmpty) {
        await _cleanupFiles(urlsToDelete);
      }

      // 3) Supprime la ligne
      await _client
          .from('media_content')
          .delete()
          .eq('id', item.id)
          .timeout(_supabaseTimeout);

      _MediaLogger.info('Media deleted',
          {'id': item.id, 'files': urlsToDelete.length});
    } catch (e) {
      _MediaLogger.error('deleteMedia failed',
          {'id': item.id, 'error': '$e'});
      throw MediaException('DELETE_FAILED', 'Échec de la suppression', e);
    }
  }

  // ============================================================================
  // REPOST
  // ============================================================================

  Future<bool> repostMedia(String mediaId) async {
    _MediaValidators.requireValidUuid(mediaId, 'mediaId');

    final user = _client.auth.currentUser;
    if (user == null) {
      throw MediaPermissionException('Utilisateur non connecté');
    }

    try {
      final original = await _client
          .from('media_content')
          .select()
          .eq('id', mediaId)
          .maybeSingle()
          .timeout(_supabaseTimeout);

      if (original == null) {
        throw MediaException('NOT_FOUND', 'Média introuvable');
      }

      if (original['user_id'] == user.id) {
        throw MediaException(
            'SELF_REPOST', 'Impossible de reposter votre propre média');
      }

      final existing = await _client
          .from('media_content')
          .select('id')
          .eq('user_id', user.id)
          .eq('repost_of', mediaId)
          .maybeSingle()
          .timeout(_supabaseTimeout);

      if (existing != null) {
        _MediaLogger.warn('Media already reposted',
            {'mediaId': mediaId, 'userId': user.id});
        return true;
      }

      final repostId = _uuid.v4();
      final now = DateTime.now().toIso8601String();

      final repostData = {
        'id': repostId,
        'user_id': user.id,
        'title': original['title'],
        'subtitle': original['subtitle'],
        'type': original['type'],
        'video_url': original['video_url'],
        'cover_url': original['cover_url'],
        'episodes_urls': original['episodes_urls'],
        'is_paid': false,
        'price': null,
        'repost_of': mediaId,
        'repost_count': 0,
        'like_count': 0,
        'comment_count': 0,
        'view_count': 0,
        'created_at': now,
        'updated_at': now,
      };

      await _client
          .from('media_content')
          .insert(repostData)
          .timeout(_supabaseTimeout);

      try {
        await _client
            .rpc('increment_repost_count', params: {'p_media_id': mediaId})
            .timeout(_supabaseTimeout);
      } catch (e) {
        _MediaLogger.warn('Failed to increment repost count',
            {'error': '$e'});
      }

      _MediaLogger.info('Media reposted', {
        'originalId': mediaId,
        'repostId': repostId,
        'userId': user.id,
      });
      return true;
    } catch (e) {
      _MediaLogger.error('repostMedia failed',
          {'mediaId': mediaId, 'error': '$e'});
      if (e is MediaException) rethrow;
      throw MediaException('REPOST_FAILED', 'Échec du repost', e);
    }
  }
}
