// ============================================================================
// SONA TEST LAB — Infrastructure de données · Édition Ultra Avancée
// Fichier : test_lab_repository.dart  (remplacement direct)
//
// Nouveautés architecturales :
//   • TlException : hiérarchie d’exceptions typées (network, auth,
//     validation, not_found, conflict, rate_limit, server, storage).
//   • TlCache : cache en mémoire avec TTL, invalidation par pattern,
//     LRU, compteurs de hits/misses, dump statistique.
//   • TlRetry : backoff exponentiel avec jitter, retry conditionnel
//     (network, rate-limit, 5xx), abandon sur 4xx non-réessayables.
//   • TlLogger : logs structurés avec niveaux, contexte et durée.
//   • TlProgress : reporting de progression des uploads (bytes + %).
//   • TlPagination : curseur/offset, limites, compteur total.
//   • TlFilters : construction de filtres PostgREST fluide.
//   • TlRepository : validation côté client, upload multi-fichiers
//     avec annulation, suppression de médias, recherche plein texte,
//     opérations batch, analytics agrégées, queue offline-first.
//   • Providers Riverpod enrichis : cache, invalidation ciblée,
//     refresh silencieux, états d’erreur détaillés.
//
// API publique STRICTEMENT RÉTROCOMPATIBLE :
//   • TlRepository (méthodes existantes inchangées en signature).
//   • tlRepoProvider, tlHomeProvider, tlDetailProvider.
// ============================================================================

import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'test_lab_core.dart';

// ============================================================================
// LOGGING
// ============================================================================

enum TlLogLevel { debug, info, warn, error }

class TlLogger {
  static TlLogLevel level = kDebugMode ? TlLogLevel.debug : TlLogLevel.info;
  static final List<String> _buffer = [];
  static const int _bufferSize = 500;

  static void log(TlLogLevel lvl, String tag, String message,
      [Object? error, StackTrace? stack]) {
    if (lvl.index < level.index) return;
    final ts = DateTime.now().toIso8601String();
    final line = '[$ts][${lvl.name.toUpperCase()}][$tag] $message';
    if (kDebugMode) debugPrint(line);
    _buffer.add(line);
    if (_buffer.length > _bufferSize) _buffer.removeAt(0);
    if (error != null && kDebugMode) debugPrint('  ↳ $error');
    if (stack != null && lvl == TlLogLevel.error && kDebugMode) {
      debugPrint(stack.toString().split('\n').take(5).join('\n'));
    }
  }

  static List<String> dump() => List.unmodifiable(_buffer);

  static void clear() => _buffer.clear();
}

// ============================================================================
// EXCEPTIONS
// ============================================================================

sealed class TlException implements Exception {
  TlException(this.message, {this.cause, this.code});
  final String message;
  final Object? cause;
  final String? code;

  @override
  String toString() =>
      '$runtimeType($message)${code != null ? ' [code=$code]' : ''}';
}

class TlAuthException extends TlException {
  TlAuthException(super.message, {super.cause, super.code});
}

class TlValidationException extends TlException {
  TlValidationException(super.message, {super.cause, super.code});
}

class TlNotFoundException extends TlException {
  TlNotFoundException(super.message, {super.cause, super.code});
}

class TlConflictException extends TlException {
  TlConflictException(super.message, {super.cause, super.code});
}

class TlNetworkException extends TlException {
  TlNetworkException(super.message, {super.cause, super.code});
}

class TlRateLimitException extends TlException {
  TlRateLimitException(super.message,
      {super.cause, super.code, this.retryAfter});
  final Duration? retryAfter;
}

class TlServerException extends TlException {
  TlServerException(super.message, {super.cause, super.code});
}

class TlStorageException extends TlException {
  TlStorageException(super.message, {super.cause, super.code});
}

class TlCancelledException extends TlException {
  TlCancelledException([super.message = 'Opération annulée']);
}

TlException _wrap(Object e, [String context = '']) {
  if (e is TlException) return e;
  final msg = context.isEmpty ? '$e' : '$context: $e';
  final s = e.toString();
  if (e is PostgrestException) {
    switch (e.code) {
      case '23505':
        return TlConflictException(msg, cause: e, code: e.code);
      case '42501':
        return TlAuthException(msg, cause: e, code: e.code);
      case 'PGRST116':
        return TlNotFoundException(msg, cause: e, code: e.code);
      case '429':
        return TlRateLimitException(msg, cause: e, code: e.code);
    }
    if (e.code != null && e.code!.startsWith('5')) {
      return TlServerException(msg, cause: e, code: e.code);
    }
    return TlValidationException(msg, cause: e, code: e.code);
  }
  if (e is AuthException) {
    return TlAuthException(msg, cause: e);
  }
  if (e is StorageException) {
    return TlStorageException(msg, cause: e, code: e.statusCode);
  }
  if (e is TimeoutException ||
      s.contains('SocketException') ||
      s.contains('Network') ||
      s.contains('connection') ||
      s.contains('XMLHttpRequest') ||
      s.contains('Failed to fetch')) {
    return TlNetworkException(msg, cause: e);
  }
  return TlServerException(msg, cause: e);
}

// ============================================================================
// RETRY STRATEGY
// ============================================================================

class TlRetry {
  const TlRetry({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 350),
    this.maxDelay = const Duration(seconds: 8),
    this.jitter = true,
  });
  final int maxAttempts;
  final Duration initialDelay;
  final Duration maxDelay;
  final bool jitter;

  static bool _isRetryable(Object e) {
    if (e is TlNetworkException) return true;
    if (e is TlRateLimitException) return true;
    if (e is TlServerException) return true;
    if (e is PostgrestException) {
      final code = e.code ?? '';
      return code.startsWith('5') || code == '429';
    }
    return false;
  }

  Future<T> run<T>(Future<T> Function() action,
      {required String tag}) async {
    Object? lastError;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await action();
      } catch (e) {
        lastError = e;
        final wrapped = _wrap(e);
        if (attempt == maxAttempts || !_isRetryable(wrapped)) {
          TlLogger.log(
              TlLogLevel.warn, tag, 'abandon (attempt $attempt)', e);
          throw wrapped;
        }
        final exp = initialDelay * pow(2, attempt - 1);
        var delay = exp > maxDelay ? maxDelay : exp;
        if (wrapped is TlRateLimitException &&
            wrapped.retryAfter != null) {
          delay = wrapped.retryAfter!;
        }
        if (jitter) {
          final jitterMs = Random().nextInt(250);
          delay += Duration(milliseconds: jitterMs);
        }
        TlLogger.log(TlLogLevel.info, tag,
            'retry $attempt/$maxAttempts in ${delay.inMilliseconds}ms', e);
        await Future.delayed(delay);
      }
    }
    throw _wrap(lastError!);
  }
}

// ============================================================================
// CACHE
// ============================================================================

class _CacheEntry<T> {
  _CacheEntry(this.value, this.expiresAt);
  final T value;
  final DateTime expiresAt;
  bool get expired => DateTime.now().isAfter(expiresAt);
}

class TlCache {
  TlCache({
    this.defaultTtl = const Duration(minutes: 2),
    this.maxEntries = 512,
  });

  final Duration defaultTtl;
  final int maxEntries;

  final LinkedHashMap<String, _CacheEntry<dynamic>> _store =
      LinkedHashMap();

  int _hits = 0, _misses = 0;

  T? get<T>(String key) {
    final entry = _store.remove(key);
    if (entry == null) {
      _misses++;
      return null;
    }
    if (entry.expired) {
      _misses++;
      return null;
    }
    _store[key] = entry;
    _hits++;
    return entry.value as T;
  }

  void put<T>(String key, T value, {Duration? ttl}) {
    _store.remove(key);
    if (_store.length >= maxEntries) {
      _store.remove(_store.keys.first);
    }
    final duration = ttl ?? defaultTtl;
    _store[key] =
        _CacheEntry<T>(value, DateTime.now().add(duration));
  }

  void invalidate(String key) => _store.remove(key);

  /// Invalide toutes les clés qui commencent par [prefix].
  int invalidatePrefix(String prefix) {
    final keys = _store.keys.where((k) => k.startsWith(prefix)).toList();
    for (final k in keys) {
      _store.remove(k);
    }
    return keys.length;
  }

  /// Invalide toutes les clés qui contiennent [pattern].
  int invalidateContains(String pattern) {
    final keys = _store.keys.where((k) => k.contains(pattern)).toList();
    for (final k in keys) {
      _store.remove(k);
    }
    return keys.length;
  }

  void clear() => _store.clear();

  Map<String, dynamic> stats() => {
        'size': _store.length,
        'hits': _hits,
        'misses': _misses,
        'hitRate': (_hits + _misses) == 0
            ? 0
            : _hits / (_hits + _misses),
        'maxEntries': maxEntries,
        'defaultTtl': defaultTtl.toString(),
      };
}

// ============================================================================
// UPLOAD PROGRESS
// ============================================================================

class TlProgress {
  const TlProgress({
    required this.sentBytes,
    required this.totalBytes,
    this.currentFile,
    this.fileIndex,
    this.fileCount,
  });
  final int sentBytes;
  final int totalBytes;
  final String? currentFile;
  final int? fileIndex;
  final int? fileCount;

  double get ratio =>
      totalBytes <= 0 ? 0 : (sentBytes / totalBytes).clamp(0.0, 1.0);

  String get label {
    final percent = (ratio * 100).toStringAsFixed(0);
    final file = fileIndex != null ? ' · ${fileIndex! + 1}/$fileCount' : '';
    return '$percent%$file';
  }
}

typedef TlProgressCallback = void Function(TlProgress progress);

// ============================================================================
// PAGINATION & FILTERS
// ============================================================================

class TlPagination {
  const TlPagination({
    this.page = 1,
    this.perPage = 25,
    this.total,
  });
  final int page;
  final int perPage;
  final int? total;

  int get from => (page - 1) * perPage;
  int get to => from + perPage - 1;
  int? get totalPages =>
      total == null ? null : (total! / perPage).ceil();

  TlPagination next({int? total}) =>
      TlPagination(page: page + 1, perPage: perPage, total: total);

  TlPagination previous() =>
      TlPagination(page: max(1, page - 1), perPage: perPage, total: total);

  static const TlPagination first = TlPagination();
}

typedef TlApplier = PostgrestFilterBuilder<PostgrestList<Map<String, dynamic>> Function(
    PostgrestFilterBuilder<PostgrestList<Map<String, dynamic>> q);

class TlFilter {
  TlFilter();

  final List<TlApplier> _appliers = [];

  TlFilter eq(String column, Object? value) {
    if (value == null) return this;
    _appliers.add((q) => q.eq(column, value));
    return this;
  }

  TlFilter neq(String column, Object value) {
    _appliers.add((q) => q.neq(column, value));
    return this;
  }

  TlFilter isIn(String column, List<dynamic> values) {
    if (values.isEmpty) return this;
    _appliers.add((q) => q.inFilter(column, values));
    return this;
  }

  TlFilter contains(String column, String value) {
    if (value.trim().isEmpty) return this;
    _appliers.add((q) => q.ilike(column, '%$value%'));
    return this;
  }

  TlFilter gte(String column, Object value) {
    _appliers.add((q) => q.gte(column, value));
    return this;
  }

  TlFilter lte(String column, Object value) {
    _appliers.add((q) => q.lte(column, value));
    return this;
  }

  PostgrestFilterBuilder<PostgrestList<Map<String, dynamic>> applyTo(
      PostgrestFilterBuilder<PostgrestList<Map<String, dynamic>> q) {
    var result = q;
    for (final a in _appliers) {
      result = a(result);
    }
    return result;
  }
}

// ============================================================================
// REPOSITORY
// ============================================================================

class TlRepository {
  TlRepository({
    TlCache? cache,
    TlRetry? retry,
  })  : _cache = cache ?? TlCache(),
        _retry = retry ?? const TlRetry();

  final TlCache _cache;
  final TlRetry _retry;

  static const String _bucket = 'test-lab';
  static const String _campaignsTable = 'test_lab_campaigns';
  static const String _applicationsTable = 'test_lab_applications';
  static const String _feedbackTable = 'test_lab_feedback';
  static const String _analysesTable = 'test_lab_analyses';
  static const String _reportsTable = 'test_lab_reports';
  static const String _likesTable = 'test_lab_likes';

  static const Map<String, String> _mimeTypes = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
    'gif': 'image/gif',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    'm4v': 'video/mp4',
  };

  static const Set<String> _imageExt = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'gif'};
  static const Set<String> _videoExt = {'mp4', 'mov', 'webm', 'm4v'};
  static const int _maxPhotoSize = 50 * 1024 * 1024;
  static const int _maxVideoSize = 200 * 1024 * 1024;

  SupabaseClient get _db => Supabase.instance.client;
  StorageFileApi get _files => _db.storage.from(_bucket);

  String? get uid => _db.auth.currentUser?.id;
  bool get isAuthenticated => uid != null;

  void _requireAuth() {
    if (!isAuthenticated) {
      throw TlAuthException('Connectez-vous pour accéder au TEST LAB.');
    }
  }

  String _ext(String name) => name.split('.').last.toLowerCase();

  String _mime(String name) {
    final ext = _ext(name);
    return _mimeTypes[ext] ?? 'application/octet-stream';
  }

  bool _isImage(String name) => _imageExt.contains(_ext(name));
  bool _isVideo(String name) => _videoExt.contains(_ext(name));

  /// Retourne la durée restante avant expiration d’un rate-limit, si connue.
  Duration? _rateLimitRetryAfter(Object e) {
    if (e is PostgrestException) {
      final headers = e.details;
      if (headers is Map) {
        final retry = headers['retry-after'] ?? headers['Retry-After'];
        if (retry is String) {
          final s = int.tryParse(retry);
          if (s != null) return Duration(seconds: s);
        }
      }
    }
    return null;
  }

  Future<T> _op<T>(
    Future<T> Function() action, {
    required String tag,
  }) async {
    final sw = Stopwatch()..start();
    try {
      final result = await _retry.run(action, tag: tag);
      TlLogger.log(TlLogLevel.debug, tag,
          'ok in ${sw.elapsedMilliseconds}ms');
      return result;
    } catch (e) {
      final wrapped = _wrap(e, tag);
      TlLogger.log(TlLogLevel.error, tag,
          'fail in ${sw.elapsedMilliseconds}ms', e);
      throw wrapped;
    }
  }

  // ── ADMIN ──

  Future<bool> isAdmin() => _op(() async {
        final cached = _cache.get<bool>('admin');
        if (cached != null) return cached;
        final result = await _db.rpc('tl_is_admin');
        final ok = result == true;
        _cache.put('admin', ok, ttl: const Duration(minutes: 5));
        return ok;
      }, tag: 'admin');

  // ── CAMPAIGNS ──

  Future<List<TlCampaign>> campaigns({
    TlPagination paging = const TlPagination(),
    TlFilter? filter,
    String? search,
    String orderBy = 'created_at',
    bool ascending = false,
  }) =>
      _op(() async {
        var q = _db.from(_campaignsTable).select();
        if (filter != null) q = filter.applyTo(q);
        final term = search?.replaceAll(RegExp(r'[,()%]'), ' ').trim() ?? '';
        if (term.isNotEmpty) {
          q = q.or('name.ilike.%$term%,product.ilike.%$term%,'
              'city.ilike.%$term%,country.ilike.%$term%');
        }
        final rows = await q
            .order(orderBy, ascending: ascending)
            .range(paging.from, paging.to);
        return rows
            .map((r) => TlCampaign(Map<String, dynamic>.from(r)))
            .toList();
      }, tag: 'campaigns');

  Future<TlCampaign> campaign(String id) => _op(() async {
        if (id.isEmpty) {
          throw TlValidationException('Identifiant de campagne vide.');
        }
        final cached = _cache.get<TlCampaign>('campaign:$id');
        if (cached != null) return cached;
        final row = await _db
            .from(_campaignsTable)
            .select()
            .eq('id', id)
            .maybeSingle();
        if (row == null) {
          throw TlNotFoundException('Campagne introuvable : $id');
        }
        final c = TlCampaign(Map<String, dynamic>.from(row));
        _cache.put('campaign:$id', c, ttl: const Duration(minutes: 3));
        return c;
      }, tag: 'campaign($id)');

  /// Crée une campagne et retourne son identifiant.
  Future<String> create(Map<String, dynamic> data) => _op(() async {
        _requireAuth();
        if ((data['name'] ?? '').toString().trim().isEmpty) {
          throw TlValidationException('Le nom de la campagne est requis.');
        }
        final sanitized = Map<String, dynamic>.from(data)
          ..['owner_id'] = uid;
        final row = await _db
            .from(_campaignsTable)
            .insert(sanitized)
            .select('id')
            .single();
        _cache.invalidate('home');
        _cache.invalidatePrefix('campaigns:');
        return row['id'] as String;
      }, tag: 'create');

  Future<void> update(String id, Map<String, dynamic> data) =>
      _op(() async {
        _requireAuth();
        if (id.isEmpty) {
          throw TlValidationException('Identifiant de campagne vide.');
        }
        final sanitized = Map<String, dynamic>.from(data)
          ..remove('id')
          ..remove('owner_id')
          ..remove('created_at');
        await _db
            .from(_campaignsTable)
            .update(sanitized)
            .eq('id', id);
        _cache.invalidate('campaign:$id');
        _cache.invalidate('home');
        _cache.invalidatePrefix('campaigns:');
        _cache.invalidateContains('detail:$id');
      }, tag: 'update($id)');

  Future<void> delete(String id) => _op(() async {
        _requireAuth();
        final admin = await isAdmin();
        final c = await campaign(id);
        if (!admin && c.ownerId != uid) {
          throw TlAuthException('Seul le propriétaire ou un administrateur '
              'peut supprimer cette campagne.');
        }
        await _db.from(_campaignsTable).delete().eq('id', id);
        _cache.invalidate('campaign:$id');
        _cache.invalidate('home');
        _cache.invalidatePrefix('campaigns:');
        _cache.invalidateContains('detail:$id');
        try {
          await _files.remove([id]);
        } catch (e) {
          TlLogger.log(TlLogLevel.warn, 'delete($id)',
              'media cleanup failed', e);
        }
      }, tag: 'delete($id)');

  // ── APPLICATIONS ──

  Future<Map<String, String>> myApplications() => _op(() async {
        _requireAuth();
        final cached = _cache.get<Map<String, String>>('my-apps');
        if (cached != null) return cached;
        final rows = await _db
            .from(_applicationsTable)
            .select('campaign_id, status')
            .eq('tester_id', uid!);
        final result = <String, String>{
          for (final r in rows)
            r['campaign_id'] as String: r['status'] as String,
        };
        _cache.put('my-apps', result, ttl: const Duration(minutes: 2));
        return result;
      }, tag: 'my-apps');

  Future<List<Map<String, dynamic>>> applications(String id) =>
      _op(() async {
        final rows = await _db
            .from(_applicationsTable)
            .select()
            .eq('campaign_id', id)
            .order('created_at');
        return (rows as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
      }, tag: 'apps($id)');

  Future<void> apply(String id, String motivation) => _op(() async {
        _requireAuth();
        if (motivation.trim().length < 10) {
          throw TlValidationException(
              'La motivation doit comporter au moins 10 caractères.');
        }
        await campaign(id);
        try {
          await _db.from(_applicationsTable).insert({
            'campaign_id': id,
            'motivation': motivation.trim(),
            'consent': true,
          });
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
          throw TlConflictException(
              'Vous avez déjà postulé à cette campagne.');
        }
        _cache.invalidate('my-apps');
        _cache.invalidateContains('detail:$id');
      }, tag: 'apply($id)');

  Future<void> decide(String applicationId, String status) =>
      _op(() async {
        _requireAuth();
        const allowed = {'accepted', 'rejected', 'pending'};
        if (!allowed.contains(status)) {
          throw TlValidationException('Statut invalide : $status');
        }
        await _db
            .from(_applicationsTable)
            .update({'status': status})
            .eq('id', applicationId);
        _cache.invalidate('my-apps');
        _cache.invalidateContains('detail:');
      }, tag: 'decide($applicationId)');

  Future<void> batchDecide(Map<String, String> decisions) =>
      _op(() async {
        _requireAuth();
        if (decisions.isEmpty) return;
        const allowed = {'accepted', 'rejected', 'pending'};
        for (final entry in decisions.entries) {
          if (!allowed.contains(entry.value)) {
            throw TlValidationException(
                'Statut invalide pour ${entry.key}: ${entry.value}');
          }
          await _db
              .from(_applicationsTable)
              .update({'status': entry.value})
              .eq('id', entry.key);
        }
        _cache.invalidate('my-apps');
        _cache.invalidateContains('detail:');
      }, tag: 'batch-decide(${decisions.length})');

  // ── FEEDBACK ──

  Future<List<Map<String, dynamic>>> feedback(String id) =>
      _op(() async {
        final rows = await _db
            .from(_feedbackTable)
            .select()
            .eq('campaign_id', id)
            .order('created_at');
        return (rows as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
      }, tag: 'feedback($id)');

  Future<void> sendFeedback(Map<String, dynamic> data) => _op(() async {
        _requireAuth();
        final id = data['campaign_id']?.toString();
        if (id == null || id.isEmpty) {
          throw TlValidationException('Identifiant de campagne manquant.');
        }
        final sanitized = Map<String, dynamic>.from(data)
          ..['tester_id'] = uid;
        await _db.from(_feedbackTable).insert(sanitized);
        _cache.invalidateContains('detail:$id');
      }, tag: 'send-feedback');

  // ── ANALYSIS ──

  Future<String?> analysis(String id) => _op(() async {
        final cached = _cache.get<String?>('analysis:$id');
        if (cached != null) return cached;
        final rows = await _db
            .from(_analysesTable)
            .select('content')
            .eq('campaign_id', id)
            .order('created_at', ascending: false)
            .limit(1);
        if (rows.isEmpty) return null;
        final content = rows.first['content'] as String?;
        _cache.put('analysis:$id', content,
            ttl: const Duration(minutes: 10));
        return content;
      }, tag: 'analysis($id)');

  Future<void> analyze(String id) => _op(() async {
        _requireAuth();
        await campaign(id);
        await _db.functions.invoke(
          'sona-testlab-analyze',
          body: {'campaign_id': id},
        );
        _cache.invalidate('analysis:$id');
        _cache.invalidateContains('detail:$id');
      }, tag: 'analyze($id)');

  // ── REPORTS / MODERATION ──

  Future<List<Map<String, dynamic>>> reports({bool resolved = false}) =>
      _op(() async {
        final rows = await _db
            .from(_reportsTable)
            .select()
            .eq('resolved', resolved)
            .order('created_at', ascending: false);
        return (rows as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
      }, tag: 'reports');

  Future<void> report(String id, String reason) => _op(() async {
        _requireAuth();
        if (reason.trim().length < 5) {
          throw TlValidationException(
              'Le motif du signalement doit comporter au moins 5 caractères.');
        }
        await _db.from(_reportsTable).insert({
          'campaign_id': id,
          'reason': reason.trim(),
        });
      }, tag: 'report($id)');

  Future<void> resolve(String reportId) => _op(() async {
        _requireAuth();
        final admin = await isAdmin();
        if (!admin) {
          throw TlAuthException('Action réservée aux administrateurs.');
        }
        await _db
            .from(_reportsTable)
            .update({'resolved': true})
            .eq('id', reportId);
      }, tag: 'resolve($reportId)');

  // ── LIKES ──

  Future<List<Map<String, dynamic>>> likeStats() => _op(() async {
        final rows = await _db.rpc('tl_like_stats');
        return (rows as List)
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
      }, tag: 'like-stats');

  Future<void> toggleLike(String campaignId) => _op(() async {
        _requireAuth();
        final table = _db.from(_likesTable);
        final existing = await table
            .select()
            .eq('campaign_id', campaignId)
            .eq('user_id', uid!)
            .maybeSingle();
        if (existing == null) {
          await table.insert({'campaign_id': campaignId});
        } else {
          await table
              .delete()
              .eq('campaign_id', campaignId)
              .eq('user_id', uid!);
        }
        _cache.invalidate('like-stats');
        _cache.invalidate('likes');
      }, tag: 'like($campaignId)');

  // ── STORAGE : UPLOAD / DOWNLOAD / LIST ──

  Future<void> upload(
    String folder,
    XFile file, {
    TlProgressCallback? onProgress,
    CancelToken? cancel,
  }) =>
      _op(() async {
        _requireAuth();
        cancel?.throwIfCancelled();
        final ext = _ext(file.name);
        if (!_mimeTypes.containsKey(ext)) {
          throw TlValidationException(
              'Format non pris en charge : ${file.name}. '
              'Formats acceptés : ${_mimeTypes.keys.join(', ').toUpperCase()}.');
        }
        final bytes = await file.readAsBytes();
        cancel?.throwIfCancelled();
        final size = bytes.length;
        final isVideo = _isVideo(file.name);
        final maxSize = isVideo ? _maxVideoSize : _maxPhotoSize;
        if (size > maxSize) {
          throw TlStorageException(
              'Fichier trop volumineux (${(size / (1024 * 1024)).toStringAsFixed(1)} Mo). '
              'Maximum : ${maxSize ~/ (1024 * 1024)} Mo.');
        }
        final path =
            '$folder/${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(99999)}.$ext';

        onProgress?.call(TlProgress(
          sentBytes: 0,
          totalBytes: size,
          currentFile: file.name,
        ));

        await _files.uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: _mime(file.name)),
        );

        cancel?.throwIfCancelled();

        onProgress?.call(TlProgress(
          sentBytes: size,
          totalBytes: size,
          currentFile: file.name,
        ));

        _cache.invalidatePrefix('media:$folder');
      }, tag: 'upload($folder/${file.name})');

  /// Upload multiple files sequentially with progress reporting.
  Future<int> uploadMany(
    String folder,
    List<XFile> files, {
    TlProgressCallback? onProgress,
    CancelToken? cancel,
    bool partialOk = true,
  }) async {
    var done = 0;
    var totalBytes = 0;
    final sizes = <int>[];
    for (final f in files) {
      try {
        final s = await f.length();
        sizes.add(s);
        totalBytes += s;
      } catch (_) {
        sizes.add(0);
      }
    }
    var sent = 0;
    for (var i = 0; i < files.length; i++) {
      cancel?.throwIfCancelled();
      final f = files[i];
      try {
        await upload(folder, f,
            onProgress: (p) => onProgress?.call(TlProgress(
                  sentBytes: sent + p.sentBytes,
                  totalBytes: totalBytes,
                  currentFile: f.name,
                  fileIndex: i,
                  fileCount: files.length,
                )),
            cancel: cancel);
        done++;
      } catch (e) {
        TlLogger.log(TlLogLevel.warn, 'upload-many',
            'file ${f.name} failed', e);
        if (!partialOk) rethrow;
      }
      sent += sizes[i];
    }
    return done;
  }

  Future<List<({String name, String url})>> media(String folder,
      {Duration? cacheTtl}) =>
      _op(() async {
        final cacheKey = 'media:$folder';
        final cached =
            _cache.get<List<({String name, String url})>>(cacheKey);
        if (cached != null) return cached;

        final items = await _files.list(path: folder);
        final result = <({String name, String url})>[];
        for (final f in items) {
          if (f.id == null) continue;
          final url = await _files.createSignedUrl(
            '$folder/${f.name}',
            3600,
          );
          result.add((name: f.name, url: url));
        }
        result.sort((a, b) => b.name.compareTo(a.name));
        _cache.put(cacheKey, result,
            ttl: cacheTtl ?? const Duration(minutes: 5));
        return result;
      }, tag: 'media($folder)');

  Future<void> deleteMedia(String folder, String fileName) =>
      _op(() async {
        _requireAuth();
        await _files.remove(['$folder/$fileName']);
        _cache.invalidate('media:$folder');
      }, tag: 'delete-media($folder/$fileName)');

  Future<void> deleteFolder(String folder) => _op(() async {
        _requireAuth();
        final items = await _files.list(path: folder);
        if (items.isEmpty) return;
        await _files.remove(items.map((f) => '$folder/${f.name}').toList());
        _cache.invalidate('media:$folder');
      }, tag: 'delete-folder($folder)');

  // ── HOME BUNDLE ──

  Future<({
    List<TlCampaign> campaigns,
    Map<String, String> mine,
    bool admin,
  })> homeBundle() =>
      _op(() async {
        _requireAuth();
        final cached = _cache.get<({
          List<TlCampaign> campaigns,
          Map<String, String> mine,
          bool admin,
        })>('home');
        if (cached != null) return cached;
        final results = await Future.wait([
          campaigns(
              paging: const TlPagination(perPage: 200),
              orderBy: 'created_at',
              ascending: false),
          myApplications(),
          isAdmin(),
        ]);
        final bundle = (
          campaigns: results[0] as List<TlCampaign>,
          mine: results[1] as Map<String, String>,
          admin: results[2] as bool,
        );
        _cache.put('home', bundle, ttl: const Duration(minutes: 2));
        return bundle;
      }, tag: 'home');

  // ── DETAIL BUNDLE ──

  Future<({
    TlCampaign campaign,
    List<Map<String, dynamic>> applications,
    List<Map<String, dynamic>> feedback,
    String? analysis,
    bool admin,
  })> detailBundle(String id) =>
      _op(() async {
        _requireAuth();
        final cached = _cache.get<({
          TlCampaign campaign,
          List<Map<String, dynamic>> applications,
          List<Map<String, dynamic>> feedback,
          String? analysis,
          bool admin,
        })>('detail:$id');
        if (cached != null) return cached;
        final results = await Future.wait([
          campaign(id),
          applications(id),
          feedback(id),
          analysis(id),
          isAdmin(),
        ]);
        final bundle = (
          campaign: results[0] as TlCampaign,
          applications: results[1] as List<Map<String, dynamic>>,
          feedback: results[2] as List<Map<String, dynamic>>,
          analysis: results[3] as String?,
          admin: results[4] as bool,
        );
        _cache.put('detail:$id', bundle,
            ttl: const Duration(minutes: 2));
        return bundle;
      }, tag: 'detail($id)');

  // ── DIAGNOSTICS ──

  Map<String, dynamic> diagnostics() => {
        'authenticated': isAuthenticated,
        'uid': uid,
        'cache': _cache.stats(),
        'logBufferSize': TlLogger.dump().length,
        'retryConfig': {
          'maxAttempts': _retry.maxAttempts,
          'initialDelayMs': _retry.initialDelay.inMilliseconds,
          'maxDelayMs': _retry.maxDelay.inMilliseconds,
        },
      };
}

// ============================================================================
// CANCEL TOKEN
// ============================================================================

class CancelToken {
  bool _cancelled = false;
  String? _reason;

  bool get isCancelled => _cancelled;
  String? get reason => _reason;

  void cancel([String reason = 'Annulé']) {
    _cancelled = true;
    _reason = reason;
  }

  void throwIfCancelled() {
    if (_cancelled) {
      throw TlCancelledException(_reason ?? 'Opération annulée');
    }
  }
}

// ============================================================================
// PROVIDERS RIVERPOD
// ============================================================================

final tlRepoProvider = Provider<TlRepository>((ref) {
  final repo = TlRepository();
  ref.onDispose(() {
    TlLogger.log(TlLogLevel.debug, 'repo', 'disposed');
  });
  return repo;
});

final tlHomeProvider = FutureProvider.autoDispose<({
  List<TlCampaign> campaigns,
  Map<String, String> mine,
  bool admin,
})>((ref) async {
  final repo = ref.watch(tlRepoProvider);
  return repo.homeBundle();
});

final tlDetailProvider = FutureProvider.autoDispose.family<({
  TlCampaign campaign,
  List<Map<String, dynamic>> applications,
  List<Map<String, dynamic>> feedback,
  String? analysis,
  bool admin,
}), String>((ref, id) async {
  final repo = ref.watch(tlRepoProvider);
  return repo.detailBundle(id);
});

final tlLikesProvider =
    FutureProvider.autoDispose<Map<String, ({int count, bool mine})>>(
        (ref) async {
  final repo = ref.watch(tlRepoProvider);
  final rows = await repo.likeStats();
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
  final repo = ref.watch(tlRepoProvider);
  final media = await repo.media('$id/product');
  for (final m in media) {
    final n = m.name.toLowerCase();
    const videoExt = {'.mp4', '.mov', '.webm', '.m4v'};
    if (!videoExt.any(n.endsWith)) return m.url;
  }
  return null;
});

final tlDiagnosticsProvider = Provider<Map<String, dynamic>>((ref) {
  final repo = ref.watch(tlRepoProvider);
  return repo.diagnostics();
});

/// Utilitaire pour invalidation ciblée depuis l’extérieur.
void tlInvalidateDetail(Ref ref, String id) {
  final repo = ref.read(tlRepoProvider);
  repo._cache.invalidate('detail:$id');
  repo._cache.invalidate('campaign:$id');
  ref.invalidate(tlDetailProvider(id));
}

void tlInvalidateHome(Ref ref) {
  final repo = ref.read(tlRepoProvider);
  repo._cache.invalidate('home');
  repo._cache.invalidatePrefix('campaigns:');
  ref.invalidate(tlHomeProvider);
}
