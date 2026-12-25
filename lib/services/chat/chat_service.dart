// lib/services/chat/chat_service.dart
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:realtime_client/realtime_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'package:sona_ai/models/chat/chat_conversation.dart';
import 'package:sona_ai/models/chat/chat_message.dart';
import 'package:sona_ai/models/chat/group_info.dart';
import 'package:sona_ai/models/chat/user_status.dart';
import 'package:sona_ai/services/storage_service.dart'; // ✅ R2 via upload-proxy + r2-sign

// ============================================================================
// CONSTANTS
// ============================================================================
const int _kDefaultLimit = 20;
const int _kMaxLimit = 100;
const int _kMaxMessageLength = 10000;
const int _kMaxPreviewLength = 120;
const int _kMaxProfileNameLength = 100;
const int _kMaxInFilterSize = 100;
const int _kMaxFileBytes = 50 * 1024 * 1024;
const int _kProfileCacheTtlMinutes = 5;
const int _kMaxCacheSize = 500;
const int _kEditWindowMinutes = 15;
const int _kDeleteForAllWindowMinutes = 15;
const int _kMaxForwardRecipients = 5;
const int _kMaxPinnedMessages = 3;
const Duration _kPresenceHeartbeat = Duration(seconds: 45);
const Duration _kDbTimeout = Duration(seconds: 15);
const Duration _kStorageTimeout = Duration(seconds: 60);
const Duration _kMessageSyncInterval = Duration(seconds: 20);
const Duration _kPresenceDebounce = Duration(seconds: 1);

const Duration _kPresenceStaleAfter = Duration(seconds: 120);
const Duration _kTypingExpiry = Duration(seconds: 6);
const Duration _kTypingIdleCleanup = Duration(seconds: 30);
const int _kCatchupPageSize = 100;
const int _kCatchupMaxMessages = 500;
const int _kBackoffMaxSeconds = 60;
const int _kMaxHiddenIds = 1000;
const int _kMaxMentions = 20;

const Set<String> _kAllowedBuckets = {
  'audio_uploads',
  'chat-media',
  'images',
  'videos',
  'documents',
  'avatars',
};

/// Buckets qui doivent rester en accès public (URLs non signées)
const Set<String> _kPublicBuckets = {'avatars'};

const Set<String> _kAllowedMediaTypes = {
  'image',
  'video',
  'audio',
  'document',
  'location',
  'contact',
  'call_audio',
  'call_video',
  'sticker',
  'gif',
};

// ============================================================================
// VALIDATORS
// ============================================================================
class _ChatValidators {
  _ChatValidators._();

  static final RegExp _ctrlKeepNl = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');
  static final RegExp _tags = RegExp(r'<[a-zA-Z/!?][^>\n]*>');
  static final RegExp _jsScheme = RegExp(r'(javascript|vbscript)\s*:', caseSensitive: false);
  static final RegExp _handler = RegExp(r'on\w+\s*=', caseSensitive: false);
  static final RegExp _bidi = RegExp(r'[\u200B\u200E\u200F\u202A-\u202E\u2066-\u2069\uFEFF]');
  static final RegExp _trailSpaces = RegExp(r'[ \t]+(?=\n)');
  static final RegExp _manyNl = RegExp(r'\n{4,}');
  static final RegExp _ws = RegExp(r'\s+');

  static bool isValidUuid(String? id) {
    if (id == null) return false;
    final trimmed = id.trim();
    if (trimmed.isEmpty || trimmed.length > 100) return false;
    return RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(trimmed);
  }

  static String sanitizeContent(
    String? input, {
    int maxLength = _kMaxMessageLength,
    bool keepLineBreaks = true,
  }) {
    if (input == null) return '';
    var s = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    s = s
        .replaceAll(_tags, '')
        .replaceAll(_jsScheme, '')
        .replaceAll(_handler, '')
        .replaceAll(_ctrlKeepNl, '')
        .replaceAll(_bidi, '');
    if (keepLineBreaks) {
      s = s.replaceAll(_trailSpaces, '').replaceAll(_manyNl, '\n\n\n');
    } else {
      s = s.replaceAll(_ws, ' ');
    }
    s = s.trim();
    if (s.length > maxLength) {
      var end = maxLength;
      final unit = s.codeUnitAt(end - 1);
      if (unit >= 0xD800 && unit <= 0xDBFF) end--;
      s = s.substring(0, end);
    }
    return s;
  }

  static String sanitizeName(String? input, {int maxLength = _kMaxProfileNameLength}) {
    return sanitizeContent(input, maxLength: maxLength, keepLineBreaks: false);
  }

  static String escapeLike(String s) =>
      s.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');

  static bool isValidMediaType(String? type) {
    if (type == null || type.isEmpty) return false;
    return _kAllowedMediaTypes.contains(type.toLowerCase());
  }

  static bool isValidBucket(String? bucket) {
    if (bucket == null || bucket.isEmpty) return false;
    return _kAllowedBuckets.contains(bucket);
  }

  static bool isValidExtension(String? ext) {
    if (ext == null || ext.isEmpty) return false;
    final clean = ext.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return clean.isNotEmpty && clean.length <= 10;
  }

  static String truncatePreview(String? text, {int maxLength = _kMaxPreviewLength}) {
    if (text == null) return '';
    final trimmed = text.replaceAll(_ws, ' ').trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= maxLength) return trimmed;
    final truncated = trimmed.substring(0, maxLength);
    final lastSpace = truncated.lastIndexOf(' ');
    return (lastSpace > maxLength ~/ 2 ? truncated.substring(0, lastSpace) : truncated) + '…';
  }

  static String obfuscate(String? s) {
    if (s == null || s.length <= 8) return '***';
    return '${s.substring(0, 4)}...${s.substring(s.length - 4)}';
  }
}

// ============================================================================
// PROFILE CACHE (TTL)
// ============================================================================
class _ProfileCacheEntry {
  final Map<String, dynamic> profile;
  final DateTime expiresAt;

  _ProfileCacheEntry(this.profile, this.expiresAt);

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class _ProfileCache {
  final Map<String, _ProfileCacheEntry> _cache = {};

  Map<String, dynamic>? get(String userId) {
    final entry = _cache[userId];
    if (entry == null || entry.isExpired) {
      _cache.remove(userId);
      return null;
    }
    return entry.profile;
  }

  void put(String userId, Map<String, dynamic> profile) {
    if (_cache.length >= _kMaxCacheSize) {
      _cache.remove(_cache.keys.first);
    }
    _cache[userId] = _ProfileCacheEntry(
      profile,
      DateTime.now().add(const Duration(minutes: _kProfileCacheTtlMinutes)),
    );
  }

  void invalidate(String userId) => _cache.remove(userId);
  void clear() => _cache.clear();
}

// ============================================================================
// CHAT SERVICE — P0/P1/P2 Enterprise
// ============================================================================
class ChatService {
  final SupabaseClient _supabase;
  Timer? _presenceHeartbeat;
  final _ProfileCache _profileCache = _ProfileCache();
  bool _isDisposed = false;

  final Map<String, RealtimeChannel> _typingChannels = <String, RealtimeChannel>{};
  final Map<String, Completer<void>> _typingReady = <String, Completer<void>>{};
  final Map<String, void Function(String senderId, bool isTyping)> _typingListeners = {};
  final Map<String, Timer> _typingExpiry = <String, Timer>{};
  final Map<String, Timer> _typingIdleCleanup = <String, Timer>{};

  ChatService(this._supabase) {
    debugPrint('[ChatService] 🚀 Initialized');
  }

  String get currentUserId => _supabase.auth.currentUser?.id ?? '';
  User? get currentUser => _supabase.auth.currentUser;
  bool get isAuthenticated => currentUserId.isNotEmpty;

  // ============================================================
  // HELPERS
  // ============================================================

  static String _resolveDisplayName(Map<String, dynamic>? profile) {
    if (profile == null) return 'Utilisateur inconnu';
    final displayName = _ChatValidators.sanitizeName(profile['display_name'] as String?);
    if (displayName.isNotEmpty) return displayName;
    final fullName = _ChatValidators.sanitizeName(profile['full_name'] as String?);
    if (fullName.isNotEmpty) return fullName;
    return 'Utilisateur inconnu';
  }

  Future<void> _assertParticipant(String conversationId) async {
    if (!_ChatValidators.isValidUuid(conversationId)) {
      throw ArgumentError('conversationId invalide');
    }
    if (currentUserId.isEmpty || !_ChatValidators.isValidUuid(currentUserId)) {
      throw StateError('Non authentifié');
    }

    final row = await _supabase
        .from('conversation_participants')
        .select('user_id')
        .eq('conversation_id', conversationId)
        .eq('user_id', currentUserId)
        .maybeSingle()
        .timeout(_kDbTimeout);

    if (row == null) {
      throw StateError('Accès refusé à cette conversation');
    }
  }

  Future<Map<String, dynamic>?> _getProfile(String userId) async {
    if (!_ChatValidators.isValidUuid(userId)) return null;

    final cached = _profileCache.get(userId);
    if (cached != null) return cached;

    try {
      final row = await _supabase
          .from('profiles')
          .select('id, display_name, full_name, avatar_url')
          .eq('id', userId)
          .maybeSingle()
          .timeout(_kDbTimeout);

      if (row != null) {
        final map = Map<String, dynamic>.from(row);
        _profileCache.put(userId, map);
        return map;
      }
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getProfile ${_ChatValidators.obfuscate(userId)}: $e');
    }
    return null;
  }

  Future<void> _warmProfiles(String conversationId) async {
    try {
      final rows = await _supabase
          .from('conversation_participants')
          .select('user_id')
          .eq('conversation_id', conversationId)
          .timeout(_kDbTimeout);

      final ids = (rows as List)
          .map((r) => (r['user_id'] ?? '').toString())
          .where((id) => _ChatValidators.isValidUuid(id) && _profileCache.get(id) == null)
          .toList();
      if (ids.isEmpty) return;

      for (final chunk in _chunkIds(ids)) {
        final profiles = await _supabase
            .from('profiles')
            .select('id, display_name, full_name, avatar_url')
            .inFilter('id', chunk)
            .timeout(_kDbTimeout);
        for (final p in (profiles as List)) {
          final map = Map<String, dynamic>.from(p as Map);
          _profileCache.put(map['id'].toString(), map);
        }
      }
    } catch (e) {
      debugPrint('[ChatService] ⚠️ warmProfiles: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  List<List<String>> _chunkIds(List<String> ids) {
    final chunks = <List<String>>[];
    for (var i = 0; i < ids.length; i += _kMaxInFilterSize) {
      chunks.add(ids.skip(i).take(_kMaxInFilterSize).toList());
    }
    return chunks;
  }

  ChatMessage _messageFromRow(Map<String, dynamic> row) {
    final map = Map<String, dynamic>.from(row);
    final profile = map['profiles'] is Map ? Map<String, dynamic>.from(map['profiles'] as Map) : null;
    map['sender_name'] = _resolveDisplayName(profile);
    map['sender_avatar'] = profile?['avatar_url'];
    map['content'] = _ChatValidators.sanitizeContent(map['content'] as String?);
    return ChatMessage.fromJson(map);
  }

  Future<Set<String>> _hiddenMessageIds() async {
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return {};
    try {
      final rows = await _supabase
          .from('deleted_messages')
          .select('message_id')
          .eq('user_id', uid)
          .limit(_kMaxHiddenIds)
          .timeout(_kDbTimeout);
      return (rows as List).map((r) => r['message_id'].toString()).toSet();
    } catch (_) {
      return {};
    }
  }

  // ============================================================
  // 🎯 HELPER : résout une URL média via r2-sign (public ou signée)
  // ============================================================
  Future<String?> _resolveMediaUrl(String bucket, String path) async {
    try {
      // ✅ R2 : r2-sign gère public URL (buckets publics) ou URL signée (privés)
      return await StorageService.instance.urlFor(bucket: bucket, path: path);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ resolveMediaUrl($bucket/$path): $e');
      return null;
    }
  }

  /// ✅ Après upload : `uploadResult` peut être une URL publique (bucket public R2)
  /// ou une key (bucket privé R2) → on résout via r2-sign si nécessaire.
  Future<String?> _resolveUploadedMedia({
    required String bucket,
    required String path,
    required String uploadResult,
  }) async {
    if (uploadResult.startsWith('http://') || uploadResult.startsWith('https://')) {
      return uploadResult;
    }
    return _resolveMediaUrl(bucket, path);
  }

  /// ✅ Content-Type à partir de l'extension (utilisé pour l'upload R2)
  String _contentTypeForExtension(String ext) {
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
      case 'm4a':
        return 'audio/mp4';
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'aac':
        return 'audio/aac';
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      default:
        return 'application/octet-stream';
    }
  }

  // ============================================================
  // PRÉSENCE
  // ============================================================

  Future<void> startPresenceHeartbeat() async {
    if (_isDisposed) return;
    _presenceHeartbeat?.cancel();
    await updatePresence('online');
    _presenceHeartbeat = Timer.periodic(_kPresenceHeartbeat, (_) async {
      if (!_isDisposed) await updatePresence('online');
    });
    debugPrint('[ChatService] ⏱️ Presence heartbeat started');
  }

  Future<void> stopPresenceHeartbeat() async {
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = null;
    await updatePresence('offline');
    debugPrint('[ChatService] ⏹️ Presence heartbeat stopped');
  }

  Future<void> updatePresence(String status, {String? customStatus}) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return;

    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _supabase
          .from('user_presence')
          .upsert({
            'user_id': uid,
            'status': status,
            'custom_status': customStatus != null
                ? _ChatValidators.sanitizeContent(customStatus, maxLength: 200, keepLineBreaks: false)
                : null,
            'last_seen_at': now,
            'updated_at': now,
          })
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ updatePresence: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Map<String, dynamic> _normalizePresenceRow(Map<String, dynamic> row) {
    final map = Map<String, dynamic>.from(row);
    if (map['status']?.toString() == 'online') {
      final lastSeen = DateTime.tryParse(map['last_seen_at']?.toString() ?? '');
      if (lastSeen == null ||
          DateTime.now().toUtc().difference(lastSeen.toUtc()) > _kPresenceStaleAfter) {
        map['status'] = 'offline';
      }
    }
    return map;
  }

  Future<List<UserStatus>> getUsersPresence(List<String> userIds) async {
    if (_isDisposed) return [];
    final validIds = userIds.where(_ChatValidators.isValidUuid).toList();
    if (validIds.isEmpty) return [];

    try {
      final allResults = <UserStatus>[];
      for (final chunk in _chunkIds(validIds)) {
        final response = await _supabase
            .from('user_presence')
            .select('*, profiles!user_id(display_name, full_name, avatar_url)')
            .inFilter('user_id', chunk)
            .timeout(_kDbTimeout);
        allResults.addAll((response as List)
            .map((e) => UserStatus.fromJson(_normalizePresenceRow(Map<String, dynamic>.from(e as Map)))));
      }
      return allResults;
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getUsersPresence: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Future<UserStatus?> getUserPresence(String userId) async {
    final list = await getUsersPresence([userId]);
    return list.isNotEmpty ? list.first : null;
  }

  // ============================================================
  // CONVERSATIONS
  // ============================================================

  Future<List<ChatConversation>> getConversations({
    int limit = _kDefaultLimit,
    int offset = 0,
    String filter = 'all',
  }) async {
    if (_isDisposed) return [];

    try {
      if (!_ChatValidators.isValidUuid(currentUserId)) return [];

      final safeLimit = limit.clamp(1, _kMaxLimit);
      final safeOffset = offset.clamp(0, 10000);

      final response = await _supabase
          .rpc(
            'rpc_get_user_conversations',
            params: {
              'p_limit': safeLimit,
              'p_offset': safeOffset,
              'p_filter': filter,
            },
          )
          .timeout(_kDbTimeout);

      if (response == null) return [];

      final data = response as List;
      final conversations = data.map((row) {
        final map = Map<String, dynamic>.from(row as Map);
        return _conversationFromRpcRow(map);
      }).toList();

      final otherUserIds = <String>{};
      for (final conv in conversations) {
        if (!conv.isGroup) {
          final otherId = conv.participantIds.firstWhere(
            (id) => id != currentUserId,
            orElse: () => '',
          );
          if (_ChatValidators.isValidUuid(otherId)) otherUserIds.add(otherId);
        }
      }

      if (otherUserIds.isNotEmpty) {
        await _enrichConversationsWithProfiles(conversations, otherUserIds.toList());
      }

      return conversations;
    } catch (e) {
      debugPrint('[ChatService] ❌ getConversations: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  ChatConversation _conversationFromRpcRow(Map<String, dynamic> map) {
    ChatMessage? lastMessage;
    final preview = map['last_message_preview'] as String?;
    if (preview != null && preview.isNotEmpty) {
      lastMessage = ChatMessage(
        id: map['last_message_id']?.toString() ?? '',
        conversationId: map['id']?.toString() ?? '',
        senderId: map['last_message_sender_id']?.toString() ?? '',
        senderName: '',
        content: _ChatValidators.truncatePreview(preview),
        createdAt: map['last_message_at'] != null
            ? DateTime.parse(map['last_message_at'].toString())
            : DateTime.now().toUtc(),
        isDelivered: map['last_message_is_delivered'] == true,
        isRead: map['last_message_is_read'] == true,
      );
    }

    final isEscalation = map['is_escalation'] == true ||
        map['is_escalated'] == true ||
        map['escalation_status']?.toString() == 'escalated';

    return ChatConversation(
      id: map['id']?.toString() ?? '',
      isGroup: map['is_group'] == true,
      groupName: _ChatValidators.sanitizeName(map['group_name'] as String?),
      groupAvatar: map['group_avatar'] as String?,
      participantIds: (map['participant_ids'] as List?)
              ?.map((e) => e.toString())
              .where(_ChatValidators.isValidUuid)
              .toList() ??
          [],
      otherParticipantName: _ChatValidators.sanitizeName(map['other_display_name'] as String?),
      otherParticipantAvatar: map['other_avatar_url'] as String?,
      lastMessage: lastMessage,
      unreadCount: (map['unread_count'] as num?)?.toInt() ?? 0,
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'].toString())
          : DateTime.now().toUtc(),
      isPinned: map['is_pinned'] == true,
      pinnedAt: map['pinned_at'] != null ? DateTime.tryParse(map['pinned_at'].toString()) : null,
      isArchived: map['is_archived'] == true,
      isMuted: map['is_muted'] == true,
      muteUntil: map['mute_until'] != null ? DateTime.tryParse(map['mute_until'].toString()) : null,
      isLocked: map['is_locked'] == true,
      draft: map['draft'] as String?,
      isEscalation: isEscalation,
      clientName: _ChatValidators.sanitizeName(map['client_display_name'] as String?),
      clientAvatar: map['client_avatar_url'] as String?,
      escalatedByName: _ChatValidators.sanitizeName(
        map['escalated_by_name'] as String? ??
            map['agent_display_name'] as String? ??
            map['from_agent_name'] as String?,
      ),
      agentAvatar: map['agent_avatar_url'] as String? ??
          map['escalated_by_avatar'] as String? ??
          map['agent_avatar'] as String?,
    );
  }

  Future<void> _enrichConversationsWithProfiles(
    List<ChatConversation> conversations,
    List<String> otherUserIds,
  ) async {
    try {
      final toFetch = <String>[];
      for (final id in otherUserIds) {
        if (_profileCache.get(id) == null) toFetch.add(id);
      }

      for (final chunk in _chunkIds(toFetch)) {
        final profilesResponse = await _supabase
            .from('profiles')
            .select('id, display_name, full_name, avatar_url')
            .inFilter('id', chunk)
            .timeout(_kDbTimeout);

        for (final p in (profilesResponse as List)) {
          final map = Map<String, dynamic>.from(p as Map);
          final id = map['id'].toString();
          _profileCache.put(id, map);
        }
      }

      for (var i = 0; i < conversations.length; i++) {
        final conv = conversations[i];
        if (!conv.isGroup) {
          final otherId = conv.participantIds.firstWhere(
            (id) => id != currentUserId,
            orElse: () => '',
          );
          final profile = _profileCache.get(otherId);
          if (profile != null) {
            conversations[i] = conv.copyWith(
              otherParticipantName: _resolveDisplayName(profile),
              otherParticipantAvatar: profile['avatar_url'] as String?,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[ChatService] ⚠️ Enrich profiles: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<int> getTotalUnreadCount() async {
    if (_isDisposed) return 0;
    try {
      final result = await _supabase.rpc('rpc_get_total_unread').timeout(_kDbTimeout);
      return (result as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getTotalUnreadCount: ${kDebugMode ? e : e.toString().split('\n').first}');
      return 0;
    }
  }

  Future<void> markConversationAsRead(String conversationId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) {
      throw ArgumentError('conversationId invalide');
    }
    try {
      await _supabase
          .rpc('rpc_mark_conversation_read', params: {'p_conversation_id': conversationId})
          .timeout(_kDbTimeout);
      debugPrint('[ChatService] ✓ Marked read: ${_ChatValidators.obfuscate(conversationId)}');
    } catch (e) {
      debugPrint('[ChatService] ❌ markConversationAsRead: ${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  Future<void> markAsUnread(String conversationId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({'unread_count': 1})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ markAsUnread: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> togglePinned(String conversationId, bool isPinned) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({
            'is_pinned': isPinned,
            'pinned_at': isPinned ? DateTime.now().toUtc().toIso8601String() : null,
          })
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ togglePinned: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> toggleMute(String conversationId, bool isMuted) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({'is_muted': isMuted, 'mute_until': null})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ toggleMute: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> muteConversationWithDuration(String conversationId, Duration? duration) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      final muteUntil = duration != null ? DateTime.now().add(duration) : null;
      await _supabase
          .from('conversation_participants')
          .update({
            'is_muted': duration != null,
            'mute_until': muteUntil?.toUtc().toIso8601String(),
          })
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ muteConversationWithDuration: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> archiveConversation(String conversationId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({'is_archived': true})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ archiveConversation: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> unarchiveConversation(String conversationId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({'is_archived': false})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ unarchiveConversation: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> toggleLockConversation(String conversationId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      final current = await _supabase
          .from('conversation_participants')
          .select('is_locked')
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .maybeSingle()
          .timeout(_kDbTimeout);

      final isLocked = current?['is_locked'] == true;
      await _supabase
          .from('conversation_participants')
          .update({'is_locked': !isLocked})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ toggleLockConversation: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> saveDraft(String conversationId, String? draft) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;
    try {
      await _supabase
          .from('conversation_participants')
          .update({'draft': draft})
          .eq('conversation_id', conversationId)
          .eq('user_id', currentUserId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ saveDraft: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<ChatConversation?> getConversation(String conversationId) async {
    if (_isDisposed) return null;
    if (!_ChatValidators.isValidUuid(conversationId)) return null;

    try {
      final uid = currentUserId;
      if (!_ChatValidators.isValidUuid(uid)) return null;

      final response = await _supabase
          .from('conversations')
          .select('''
            *,
            conversation_participants (
              user_id,
              role,
              profiles!user_id (display_name, full_name, avatar_url)
            )
          ''')
          .eq('id', conversationId)
          .maybeSingle()
          .timeout(_kDbTimeout);

      if (response == null) return null;

      final participants = response['conversation_participants'] as List? ?? [];
      final participantIds = participants
          .map((p) => p['user_id'].toString())
          .where(_ChatValidators.isValidUuid)
          .toList();

      String? otherName;
      String? otherAvatar;

      if (!(response['is_group'] ?? false) && participants.isNotEmpty) {
        final other = participants.firstWhere(
          (p) => p['user_id'] != uid,
          orElse: () => participants.first,
        );
        final profile = other['profiles'] as Map<String, dynamic>?;
        otherName = _resolveDisplayName(profile);
        otherAvatar = profile?['avatar_url'] as String?;
      }

      final isEscalation = response['is_escalated'] == true ||
          response['is_escalation'] == true ||
          response['escalation_status']?.toString() == 'escalated';

      return ChatConversation(
        id: response['id'].toString(),
        isGroup: response['is_group'] ?? false,
        groupName: _ChatValidators.sanitizeName(response['group_name'] as String?),
        groupAvatar: response['group_avatar'] as String?,
        participantIds: participantIds,
        otherParticipantName: otherName,
        otherParticipantAvatar: otherAvatar,
        unreadCount: 0,
        updatedAt: DateTime.parse(response['updated_at'].toString()),
        isPinned: response['is_pinned'] ?? false,
        isEscalation: isEscalation,
        clientName: _ChatValidators.sanitizeName(response['client_display_name'] as String?),
        clientAvatar: response['client_avatar_url'] as String?,
        escalatedByName: _ChatValidators.sanitizeName(
          response['escalated_by_name'] as String? ?? response['from_agent_name'] as String?,
        ),
        agentAvatar: response['agent_avatar_url'] as String?,
      );
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getConversation: ${kDebugMode ? e : e.toString().split('\n').first}');
      return null;
    }
  }

  // ============================================================
  // CRÉATION DE CONVERSATIONS
  // ============================================================

  Future<ChatConversation> createDirectConversation(String otherUserId) async {
    if (_isDisposed) throw StateError('ChatService disposed');
    if (!_ChatValidators.isValidUuid(currentUserId)) {
      throw StateError('Non authentifié');
    }
    if (!_ChatValidators.isValidUuid(otherUserId)) {
      throw ArgumentError('otherUserId invalide');
    }
    if (otherUserId == currentUserId) {
      throw ArgumentError('Impossible de créer une conversation avec soi-même');
    }

    final convId = await _supabase
        .rpc('create_direct_conversation', params: {'p_other_user_id': otherUserId})
        .timeout(_kDbTimeout);

    final id = convId?.toString();
    if (!_ChatValidators.isValidUuid(id)) {
      throw StateError('Impossible de créer la conversation');
    }

    debugPrint('[ChatService] ✓ Created direct conv: ${_ChatValidators.obfuscate(id)}');
    return (await getConversation(id!)) ??
        ChatConversation(
          id: id,
          isGroup: false,
          participantIds: [currentUserId, otherUserId],
          updatedAt: DateTime.now().toUtc(),
        );
  }

  Future<ChatConversation> createConversation({
    required List<String> participantIds,
    bool isGroup = false,
    String? groupName,
    String? groupAvatar,
  }) async {
    if (_isDisposed) throw StateError('ChatService disposed');
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) {
      throw StateError('Non authentifié');
    }

    final validParticipants = participantIds.where(_ChatValidators.isValidUuid).toList();
    if (validParticipants.isEmpty) {
      throw ArgumentError('Aucun participant valide');
    }

    final conversationId = const Uuid().v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final safeGroupName = isGroup ? _ChatValidators.sanitizeName(groupName, maxLength: 80) : null;

    await _supabase
        .from('conversations')
        .insert({
          'id': conversationId,
          'is_group': isGroup,
          'group_name': safeGroupName,
          'group_avatar': groupAvatar,
          'created_at': now,
          'updated_at': now,
        })
        .timeout(_kDbTimeout);

    final allParticipants = {...validParticipants, uid}.toList();

    await _supabase
        .from('conversation_participants')
        .insert(
          allParticipants
              .map((userId) => {
                    'conversation_id': conversationId,
                    'user_id': userId,
                    'role': userId == uid ? 'admin' : 'member',
                    'last_read_at': now,
                  })
              .toList(),
        )
        .timeout(_kDbTimeout);

    debugPrint('[ChatService] ✓ Created conversation: ${_ChatValidators.obfuscate(conversationId)} '
        '(participants=${allParticipants.length})');

    return ChatConversation(
      id: conversationId,
      isGroup: isGroup,
      groupName: safeGroupName,
      groupAvatar: groupAvatar,
      participantIds: allParticipants,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  // ============================================================
  // MESSAGES — CRUD + P0/P1
  // ============================================================

  Future<List<ChatMessage>> getMessages(
    String conversationId, {
    int limit = 50,
    int offset = 0,
  }) async {
    if (_isDisposed) return [];
    if (!_ChatValidators.isValidUuid(conversationId)) return [];

    try {
      await _assertParticipant(conversationId);

      final safeLimit = limit.clamp(1, _kMaxLimit);
      final safeOffset = offset.clamp(0, 10000);

      final response = await _supabase
          .from('messages')
          .select('''
            *,
            profiles!sender_id (display_name, full_name, avatar_url)
          ''')
          .eq('conversation_id', conversationId)
          .eq('is_deleted_for_all', false)
          .order('created_at', ascending: false)
          .range(safeOffset, safeOffset + safeLimit - 1)
          .timeout(_kDbTimeout);

      final hidden = await _hiddenMessageIds();
      return (response as List)
          .map((e) => _messageFromRow(Map<String, dynamic>.from(e as Map)))
          .where((m) => !hidden.contains(m.id))
          .toList();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getMessages: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Future<ChatMessage> sendMessage({
    required String conversationId,
    required String content,
    String? mediaUrl,
    String? mediaType,
    String? mediaName,
    int? mediaSize,
    String? replyToId,
    bool isEphemeral = false,
    int? ephemeralDuration,
    bool isViewOnce = false,
    List<String> mentionedUserIds = const [],
    bool isForwarded = false,
    String? forwardedFromConversationId,
    String? forwardedFromSenderName,
    String? threadParentId,
    String? annotations,
  }) async {
    if (_isDisposed) throw StateError('ChatService disposed');

    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) {
      throw StateError('Non authentifié');
    }
    if (!_ChatValidators.isValidUuid(conversationId)) {
      throw ArgumentError('conversationId invalide');
    }
    if (mediaType != null && !_ChatValidators.isValidMediaType(mediaType)) {
      throw ArgumentError('mediaType invalide');
    }
    if (replyToId != null && !_ChatValidators.isValidUuid(replyToId)) {
      throw ArgumentError('replyToId invalide');
    }

    await _assertParticipant(conversationId);

    final sanitizedContent = _ChatValidators.sanitizeContent(content);
    if (sanitizedContent.isEmpty && mediaUrl == null) {
      throw ArgumentError('Message vide');
    }

    var mentions = mentionedUserIds.where(_ChatValidators.isValidUuid).toSet().take(_kMaxMentions).toList();
    if (mentions.isNotEmpty) {
      final parts = await _supabase
          .from('conversation_participants')
          .select('user_id')
          .eq('conversation_id', conversationId)
          .timeout(_kDbTimeout);
      final partIds = (parts as List).map((r) => r['user_id'].toString()).toSet();
      mentions = mentions.where(partIds.contains).toList();
    }

    final now = DateTime.now().toUtc();
    final deleteAt = isEphemeral && ephemeralDuration != null && ephemeralDuration > 0
        ? now.add(Duration(seconds: ephemeralDuration))
        : null;

    final payload = <String, dynamic>{
      'conversation_id': conversationId,
      'sender_id': uid,
      'content': sanitizedContent,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'media_name': mediaName != null
          ? _ChatValidators.sanitizeContent(mediaName, maxLength: 255, keepLineBreaks: false)
          : null,
      'media_size': mediaSize,
      'reply_to_id': replyToId,
      'is_ephemeral': isEphemeral,
      'ephemeral_duration': ephemeralDuration,
      'delete_at': deleteAt?.toIso8601String(),
      'is_view_once': isViewOnce,
      'mentioned_user_ids': mentions.isEmpty ? null : mentions,
      'is_forwarded': isForwarded,
      'forwarded_from_conversation_id': forwardedFromConversationId,
      'forwarded_from_sender_name': forwardedFromSenderName,
      'thread_parent_id': threadParentId,
      'annotations': annotations,
    };

    payload.removeWhere((key, value) => value == null);

    final response = await _supabase
        .from('messages')
        .insert(payload)
        .select('*, profiles!sender_id(display_name, full_name, avatar_url)')
        .single()
        .timeout(_kDbTimeout);

    final profile = response['profiles'] as Map<String, dynamic>?;
    response['sender_name'] = _resolveDisplayName(profile);
    response['sender_avatar'] = profile?['avatar_url'];
    response['content'] = sanitizedContent;

    debugPrint('[ChatService] ✓ Message sent (conv=${_ChatValidators.obfuscate(conversationId)})');

    return ChatMessage.fromJson(response);
  }

  Future<ChatMessage?> editMessage(String messageId, String newContent) async {
    if (_isDisposed) return null;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) throw StateError('Non authentifié');
    if (!_ChatValidators.isValidUuid(messageId)) throw ArgumentError('messageId invalide');

    final sanitized = _ChatValidators.sanitizeContent(newContent);
    if (sanitized.isEmpty) throw ArgumentError('Contenu vide');

    try {
      final response = await _supabase
          .rpc('rpc_edit_message', params: {
            'p_message_id': messageId,
            'p_user_id': uid,
            'p_new_content': sanitized,
            'p_window_minutes': _kEditWindowMinutes,
          })
          .timeout(_kDbTimeout);

      if (response is Map) {
        debugPrint('[ChatService] ✓ Message edited: ${_ChatValidators.obfuscate(messageId)}');
        return ChatMessage.fromJson(Map<String, dynamic>.from(response));
      }

      final cutoff = DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: _kEditWindowMinutes))
          .toIso8601String();
      final updated = await _supabase
          .from('messages')
          .update({
            'content': sanitized,
            'is_edited': true,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', messageId)
          .eq('sender_id', uid)
          .gt('created_at', cutoff)
          .select('id')
          .timeout(_kDbTimeout);

      if ((updated as List).isEmpty) {
        throw StateError('Fenêtre d’édition expirée ou message introuvable');
      }

      debugPrint('[ChatService] ✓ Message edited (fallback): ${_ChatValidators.obfuscate(messageId)}');
      return null;
    } catch (e) {
      debugPrint('[ChatService] ❌ editMessage: ${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  Future<void> deleteMessageForAll(String messageId) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) throw StateError('Non authentifié');
    if (!_ChatValidators.isValidUuid(messageId)) throw ArgumentError('messageId invalide');

    try {
      await _supabase
          .from('messages')
          .update({
            'is_deleted_for_all': true,
            'is_deleted': true,
            'content': '',
            'media_url': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', messageId)
          .eq('sender_id', uid)
          .timeout(_kDbTimeout);

      debugPrint('[ChatService] ✓ Message deleted for all: ${_ChatValidators.obfuscate(messageId)}');
    } catch (e) {
      debugPrint('[ChatService] ❌ deleteMessageForAll: ${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  Future<void> deleteMessage(String messageId) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) throw StateError('Non authentifié');
    if (!_ChatValidators.isValidUuid(messageId)) throw ArgumentError('messageId invalide');

    try {
      final row = await _supabase
          .from('messages')
          .select('conversation_id')
          .eq('id', messageId)
          .maybeSingle()
          .timeout(_kDbTimeout);
      final convId = row?['conversation_id']?.toString();
      if (convId == null) throw StateError('Message introuvable');
      await _assertParticipant(convId);

      await _supabase
          .from('deleted_messages')
          .upsert({
            'message_id': messageId,
            'user_id': uid,
            'deleted_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'message_id,user_id')
          .timeout(_kDbTimeout);

      debugPrint('[ChatService] ✓ Message hidden for me: ${_ChatValidators.obfuscate(messageId)}');
    } catch (e) {
      debugPrint('[ChatService] ❌ deleteMessage: ${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  Future<List<ChatMessage>> forwardMessage({
    required String originalMessageId,
    required List<String> targetConversationIds,
  }) async {
    if (_isDisposed) throw StateError('ChatService disposed');
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) throw StateError('Non authentifié');
    if (!_ChatValidators.isValidUuid(originalMessageId)) throw ArgumentError('originalMessageId invalide');
    if (targetConversationIds.isEmpty || targetConversationIds.length > _kMaxForwardRecipients) {
      throw ArgumentError('Forward: 1 à $_kMaxForwardRecipients conversations max');
    }

    final originalRows = await _supabase
        .from('messages')
        .select('*, profiles!sender_id(display_name, full_name, avatar_url)')
        .eq('id', originalMessageId)
        .maybeSingle()
        .timeout(_kDbTimeout);

    if (originalRows == null) throw StateError('Message original introuvable');

    final original = ChatMessage.fromJson(Map<String, dynamic>.from(originalRows));
    await _assertParticipant(original.conversationId);
    if (original.isDeletedForAll) throw StateError('Message supprimé');

    final forwardedMessages = <ChatMessage>[];

    for (final targetConvId in targetConversationIds) {
      if (!_ChatValidators.isValidUuid(targetConvId)) continue;

      try {
        final msg = await sendMessage(
          conversationId: targetConvId,
          content: original.content,
          mediaUrl: original.mediaUrl,
          mediaType: original.mediaType,
          mediaName: original.mediaName,
          mediaSize: original.mediaSize,
          isForwarded: true,
          forwardedFromConversationId: original.conversationId,
          forwardedFromSenderName: original.senderName,
        );
        forwardedMessages.add(msg);
      } catch (e) {
        debugPrint('[ChatService] ⚠️ Forward to ${_ChatValidators.obfuscate(targetConvId)} failed: $e');
      }
    }

    debugPrint('[ChatService] ✓ Forwarded ${forwardedMessages.length}/${targetConversationIds.length}');
    return forwardedMessages;
  }

  Future<void> pinMessage(String messageId, String conversationId) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;
    if (!_ChatValidators.isValidUuid(conversationId)) return;

    try {
      await _assertParticipant(conversationId);

      final pinnedCount = await _supabase
          .from('messages')
          .select('id')
          .eq('conversation_id', conversationId)
          .eq('is_pinned', true)
          .timeout(_kDbTimeout);

      if ((pinnedCount as List).length >= _kMaxPinnedMessages) {
        throw StateError('Maximum $_kMaxPinnedMessages messages épinglés atteint');
      }

      await _supabase
          .from('messages')
          .update({'is_pinned': true})
          .eq('id', messageId)
          .eq('conversation_id', conversationId)
          .timeout(_kDbTimeout);

      debugPrint('[ChatService] ✓ Message pinned: ${_ChatValidators.obfuscate(messageId)}');
    } catch (e) {
      debugPrint('[ChatService] ❌ pinMessage: ${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  Future<void> unpinMessage(String messageId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      final row = await _supabase
          .from('messages')
          .select('conversation_id')
          .eq('id', messageId)
          .maybeSingle()
          .timeout(_kDbTimeout);
      final convId = row?['conversation_id']?.toString();
      if (convId != null) await _assertParticipant(convId);

      await _supabase
          .from('messages')
          .update({'is_pinned': false})
          .eq('id', messageId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ unpinMessage: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> toggleStarMessage(String messageId) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      final existing = await _supabase
          .from('starred_messages')
          .select('id')
          .eq('message_id', messageId)
          .eq('user_id', uid)
          .maybeSingle()
          .timeout(_kDbTimeout);

      if (existing != null) {
        await _supabase
            .from('starred_messages')
            .delete()
            .eq('message_id', messageId)
            .eq('user_id', uid)
            .timeout(_kDbTimeout);
        debugPrint('[ChatService] ✓ Message unstarred: ${_ChatValidators.obfuscate(messageId)}');
      } else {
        await _supabase
            .from('starred_messages')
            .insert({
              'message_id': messageId,
              'user_id': uid,
              'starred_at': DateTime.now().toUtc().toIso8601String(),
            })
            .timeout(_kDbTimeout);
        debugPrint('[ChatService] ✓ Message starred: ${_ChatValidators.obfuscate(messageId)}');
      }
    } catch (e) {
      debugPrint('[ChatService] ⚠️ toggleStarMessage: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<List<ChatMessage>> getStarredMessages({int limit = 50}) async {
    if (_isDisposed) return [];
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return [];

    try {
      final response = await _supabase
          .from('starred_messages')
          .select('messages(*, profiles!sender_id(display_name, full_name, avatar_url))')
          .eq('user_id', uid)
          .order('starred_at', ascending: false)
          .limit(limit)
          .timeout(_kDbTimeout);

      return (response as List)
          .where((e) => e['messages'] != null)
          .map((e) => _messageFromRow(Map<String, dynamic>.from(e['messages'] as Map)))
          .toList();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getStarredMessages: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Future<List<ChatMessage>> getPinnedMessages(String conversationId) async {
    if (_isDisposed) return [];
    if (!_ChatValidators.isValidUuid(conversationId)) return [];

    try {
      final response = await _supabase
          .from('messages')
          .select('*, profiles!sender_id(display_name, full_name, avatar_url)')
          .eq('conversation_id', conversationId)
          .eq('is_pinned', true)
          .order('created_at', ascending: false)
          .limit(_kMaxPinnedMessages)
          .timeout(_kDbTimeout);

      return (response as List).map((e) => _messageFromRow(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getPinnedMessages: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Future<List<ChatMessage>> searchInConversation(
    String conversationId,
    String query, {
    int limit = 30,
  }) async {
    if (_isDisposed) return [];
    if (!_ChatValidators.isValidUuid(conversationId)) return [];
    final sanitizedQuery = _ChatValidators.sanitizeContent(query, maxLength: 200, keepLineBreaks: false);
    if (sanitizedQuery.isEmpty) return [];

    try {
      final response = await _supabase
          .from('messages')
          .select('*, profiles!sender_id(display_name, full_name, avatar_url)')
          .eq('conversation_id', conversationId)
          .eq('is_deleted_for_all', false)
          .ilike('content', '%${_ChatValidators.escapeLike(sanitizedQuery)}%')
          .order('created_at', ascending: false)
          .limit(limit)
          .timeout(_kDbTimeout);

      return (response as List).map((e) => _messageFromRow(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ searchInConversation: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Future<void> markViewOnceAsSeen(String messageId) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      await _supabase
          .from('messages')
          .update({'has_been_viewed': true})
          .eq('id', messageId)
          .eq('has_been_viewed', false)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ markViewOnceAsSeen: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> setMessageReminder(String messageId, DateTime reminderAt) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      await _supabase
          .from('messages')
          .update({'reminder_at': reminderAt.toUtc().toIso8601String()})
          .eq('id', messageId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ setMessageReminder: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> saveTranscription(String messageId, String transcription) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      await _supabase
          .from('messages')
          .update({'transcription': _ChatValidators.sanitizeContent(transcription, maxLength: 5000)})
          .eq('id', messageId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ saveTranscription: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> saveAnnotations(String messageId, String annotationsJson) async {
    if (_isDisposed) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;

    try {
      await _supabase
          .from('messages')
          .update({'annotations': annotationsJson})
          .eq('id', messageId)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ saveAnnotations: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  Future<void> toggleReaction(String messageId, String reaction) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid)) return;
    if (!_ChatValidators.isValidUuid(messageId)) return;
    if (reaction.isEmpty || reaction.length > 10) return;

    try {
      final existing = await _supabase
          .from('message_reactions')
          .select('id, reaction')
          .eq('message_id', messageId)
          .eq('user_id', uid)
          .maybeSingle()
          .timeout(_kDbTimeout);

      if (existing != null) {
        if (existing['reaction'] == reaction) {
          await _supabase
              .from('message_reactions')
              .delete()
              .eq('message_id', messageId)
              .eq('user_id', uid)
              .timeout(_kDbTimeout);
        } else {
          await _supabase
              .from('message_reactions')
              .update({'reaction': reaction})
              .eq('id', existing['id'])
              .timeout(_kDbTimeout);
        }
      } else {
        await _supabase
            .from('message_reactions')
            .insert({
              'message_id': messageId,
              'user_id': uid,
              'reaction': reaction,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            })
            .timeout(_kDbTimeout);
      }
    } catch (e) {
      debugPrint('[ChatService] ⚠️ toggleReaction: ${kDebugMode ? e : e.toString().split('\n').first}');
    }
  }

  // ============================================================
  // REALTIME
  // ============================================================

  Stream<List<ChatMessage>> subscribeToMessages(String conversationId) {
    final controller = StreamController<List<ChatMessage>>();

    if (!_ChatValidators.isValidUuid(conversationId)) {
      scheduleMicrotask(() => controller.close());
      return controller.stream;
    }

    unawaited(_warmProfiles(conversationId));

    var lastSeen = DateTime.now().toUtc().subtract(const Duration(seconds: 30));
    var seeded = false;
    var syncing = false;
    var backoffSec = 0;
    Timer? syncTimer;

    final versions = <String, int>{};
    int versionOf(Map<String, dynamic> m) => Object.hash(
          m['content'],
          m['is_edited'],
          m['is_deleted'],
          m['is_deleted_for_all'],
          m['has_been_viewed'],
          m['media_url'],
          m['is_pinned'],
        );
    bool shouldEmit(Map<String, dynamic> map, ChatMessage msg) {
      final v = versionOf(map);
      if (versions[msg.id] == v) return false;
      versions[msg.id] = v;
      if (versions.length > 1000) versions.remove(versions.keys.first);
      return true;
    }

    void track(ChatMessage m) {
      if (m.createdAt.isAfter(lastSeen)) lastSeen = m.createdAt;
    }

    Future<void> catchUp() async {
      if (_isDisposed || controller.isClosed || syncing) return;
      syncing = true;
      try {
        if (!seeded) {
          final latest = await _supabase
              .from('messages')
              .select('created_at')
              .eq('conversation_id', conversationId)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle()
              .timeout(_kDbTimeout);
          final t = DateTime.tryParse(latest?['created_at']?.toString() ?? '');
          if (t != null) lastSeen = t.toUtc();
          seeded = true;
        }

        final hidden = await _hiddenMessageIds();
        var fetched = 0;
        while (fetched < _kCatchupMaxMessages && !controller.isClosed) {
          final rows = await _supabase
              .from('messages')
              .select('*, profiles!sender_id(display_name, full_name, avatar_url)')
              .eq('conversation_id', conversationId)
              .eq('is_deleted_for_all', false)
              .gt('created_at', lastSeen.toUtc().toIso8601String())
              .order('created_at', ascending: true)
              .limit(_kCatchupPageSize)
              .timeout(_kDbTimeout);
          final list = rows as List;
          if (list.isEmpty) break;

          final emit = <ChatMessage>[];
          for (final r in list) {
            final map = Map<String, dynamic>.from(r as Map);
            final msg = _messageFromRow(map);
            track(msg);
            if (hidden.contains(msg.id)) continue;
            if (shouldEmit(map, msg)) emit.add(msg);
          }
          if (emit.isNotEmpty && !controller.isClosed) controller.add(emit);
          fetched += list.length;
          if (list.length < _kCatchupPageSize) break;
        }
        backoffSec = 0;
      } catch (e) {
        backoffSec = backoffSec == 0 ? 5 : (backoffSec * 2).clamp(0, _kBackoffMaxSeconds);
        debugPrint('[ChatService] ⚠️ catchUp (backoff ${backoffSec}s): ${kDebugMode ? e : "error"}');
      } finally {
        syncing = false;
      }
    }

    void scheduleNext() {
      syncTimer?.cancel();
      if (_isDisposed || controller.isClosed) return;
      final delay = backoffSec > 0 ? Duration(seconds: backoffSec) : _kMessageSyncInterval;
      syncTimer = Timer(delay, () async {
        await catchUp();
        scheduleNext();
      });
    }

    final channel = _supabase.channel('messages:$conversationId');

    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) async {
            if (_isDisposed || controller.isClosed) return;

            if (payload.eventType == PostgresChangeEvent.delete) return;

            try {
              final raw = payload.newRecord;
              if (raw.isNotEmpty) {
                final map = Map<String, dynamic>.from(raw);
                final senderId = map['sender_id']?.toString();

                if (senderId != null && _ChatValidators.isValidUuid(senderId)) {
                  final profile = _profileCache.get(senderId) ??
                      await _getProfile(senderId).timeout(const Duration(seconds: 2), onTimeout: () => null);
                  map['sender_name'] = _resolveDisplayName(profile);
                  map['sender_avatar'] = profile?['avatar_url'];
                } else {
                  map['sender_name'] ??= 'Utilisateur';
                }

                map['content'] = _ChatValidators.sanitizeContent(map['content'] as String?);

                final msg = ChatMessage.fromJson(map);
                track(msg);
                if (shouldEmit(map, msg) && !controller.isClosed) {
                  controller.add([msg]);
                }
                return;
              }
            } catch (e) {
              debugPrint('[ChatService] ⚠️ Realtime payload parse: ${kDebugMode ? e : "error"}');
            }

            if (!controller.isClosed) {
              final messages = await getMessages(conversationId);
              if (!controller.isClosed) controller.add(messages);
            }
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            unawaited(catchUp());
            scheduleNext();
          } else if (status == RealtimeSubscribeStatus.channelError ||
              status == RealtimeSubscribeStatus.timedOut) {
            backoffSec = backoffSec == 0 ? 5 : (backoffSec * 2).clamp(0, _kBackoffMaxSeconds);
            scheduleNext();
          }
        });

    scheduleNext();

    controller.onCancel = () {
      syncTimer?.cancel();
      try {
        _supabase.removeChannel(channel);
      } catch (_) {}
      if (!controller.isClosed) controller.close();
    };

    return controller.stream;
  }

  // ============================================================
  // GROUPES + PRESENCE + UPLOAD
  // ============================================================

  Future<void> markAsRead(String conversationId) => markConversationAsRead(conversationId);

  Future<List<GroupMember>> getGroupMembers(String conversationId) async {
    if (_isDisposed) return [];
    if (!_ChatValidators.isValidUuid(conversationId)) return [];

    try {
      final response = await _supabase
          .from('conversation_participants')
          .select('''
            user_id,
            role,
            profiles!user_id (display_name, full_name, avatar_url)
          ''')
          .eq('conversation_id', conversationId)
          .timeout(_kDbTimeout);

      return (response as List).map((row) {
        final map = Map<String, dynamic>.from(row as Map);
        final profile = map['profiles'] as Map<String, dynamic>?;
        final userId = map['user_id']?.toString() ?? '';

        return GroupMember(
          userId: userId,
          displayName: _resolveDisplayName(profile),
          avatarUrl: profile?['avatar_url']?.toString(),
          role: GroupRoleX.fromString(map['role']?.toString()),
          isOnline: false,
          joinedAt: DateTime.now().toUtc(),
        );
      }).toList();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getGroupMembers: ${kDebugMode ? e : e.toString().split('\n').first}');
      return [];
    }
  }

  Stream<List<UserStatus>> subscribeToPresence(List<String> userIds) {
    final controller = StreamController<List<UserStatus>>();
    final validIds = userIds.where(_ChatValidators.isValidUuid).take(_kMaxInFilterSize).toList();

    if (validIds.isEmpty) {
      scheduleMicrotask(() => controller.close());
      return controller.stream;
    }

    getUsersPresence(validIds).then((list) {
      if (!controller.isClosed) controller.add(list);
    });

    final sorted = [...validIds]..sort();
    final channelName = 'presence:${sorted.length}:${Object.hashAll(sorted)}';
    Timer? debounce;
    final channel = _supabase.channel(channelName);

    void refresh() async {
      if (_isDisposed || controller.isClosed) return;
      final list = await getUsersPresence(validIds);
      if (!controller.isClosed) controller.add(list);
    }

    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'user_presence',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.inFilter,
            column: 'user_id',
            value: validIds,
          ),
          callback: (_) {
            if (_isDisposed || controller.isClosed) return;
            debounce?.cancel();
            debounce = Timer(_kPresenceDebounce, refresh);
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) refresh();
        });

    controller.onCancel = () {
      debounce?.cancel();
      try {
        _supabase.removeChannel(channel);
      } catch (_) {}
      if (!controller.isClosed) controller.close();
    };

    return controller.stream;
  }

  // ============================================================
  // 🎯 UPLOAD + URL RÉSOLUTION  → Cloudflare R2
  // ============================================================

  /// Upload un fichier vers Cloudflare R2 via `StorageService.instance.upload`
  /// (Edge Function `upload-proxy`).
  ///
  /// Retourne l'URL publique (bucket public) ou une URL signée (bucket privé).
  Future<String?> uploadFileWithUniqueName(
    String bucket,
    String folder,
    Uint8List data,
    String extension,
  ) async {
    if (_isDisposed) return null;

    if (!_ChatValidators.isValidBucket(bucket)) {
      debugPrint('[ChatService] ❌ Invalid bucket: $bucket');
      return null;
    }
    if (!_ChatValidators.isValidExtension(extension)) {
      debugPrint('[ChatService] ❌ Invalid extension: $extension');
      return null;
    }
    if (data.length > _kMaxFileBytes) {
      debugPrint('[ChatService] ❌ File too large: ${data.length} bytes');
      return null;
    }
    if (folder.contains('..') || folder.startsWith('/')) {
      debugPrint('[ChatService] ❌ Invalid folder path: $folder');
      return null;
    }

    try {
      final safeFolder = folder.replaceAll(RegExp(r'[^a-zA-Z0-9_/-]'), '');
      final uniqueName = '${const Uuid().v4()}.$extension';
      final path = '$safeFolder/$uniqueName';

      // ✅ R2 : upload-proxy (JSON + base64 côté client StorageService)
      final uploadResult = await StorageService.instance.upload(
        bucket: bucket,
        path: path,
        bytes: data,
        contentType: _contentTypeForExtension(extension),
      );

      debugPrint('[ChatService] ✓ File uploaded: $bucket/$path');

      // Résout URL (publique si bucket public, sinon via r2-sign)
      return await _resolveUploadedMedia(
        bucket: bucket,
        path: path,
        uploadResult: uploadResult,
      );
    } catch (e) {
      debugPrint('[ChatService] ❌ uploadFileWithUniqueName: ${kDebugMode ? e : e.toString().split('\n').first}');
      return null;
    }
  }

  // ============================================================
  // ✅ P2: TYPING BROADCAST + RÔLE + DELIVERED
  // ============================================================

  RealtimeChannel _ensureTypingChannel(String conversationId) {
    final existing = _typingChannels[conversationId];
    if (existing != null) return existing;

    final channel = _supabase.channel('typing:$conversationId');
    channel.onBroadcast(
      event: 'typing',
      callback: (Map<String, dynamic> payload) {
        final sid = (payload['senderId'] ?? '').toString();
        final typing = payload['isTyping'] == true;
        if (sid.isEmpty || sid == currentUserId) return;
        final cb = _typingListeners[conversationId];
        if (cb == null) return;
        cb(sid, typing);

        final key = '$conversationId:$sid';
        _typingExpiry[key]?.cancel();
        if (typing) {
          _typingExpiry[key] = Timer(_kTypingExpiry, () {
            final cb2 = _typingListeners[conversationId];
            if (cb2 != null) cb2(sid, false);
          });
        } else {
          _typingExpiry.remove(key);
        }
      },
    );

    final ready = Completer<void>();
    _typingReady[conversationId] = ready;
    channel.subscribe((status, [error]) {
      if (status == RealtimeSubscribeStatus.subscribed && !ready.isCompleted) {
        ready.complete();
      }
    });

    _typingChannels[conversationId] = channel;
    return channel;
  }

  void _removeTypingChannel(String conversationId) {
    _typingIdleCleanup.remove(conversationId)?.cancel();
    _typingExpiry.removeWhere((k, t) {
      if (k.startsWith('$conversationId:')) {
        t.cancel();
        return true;
      }
      return false;
    });
    _typingReady.remove(conversationId);
    final ch = _typingChannels.remove(conversationId);
    if (ch != null) {
      try {
        _supabase.removeChannel(ch);
      } catch (_) {}
    }
  }

  void _scheduleTypingIdleCleanup(String conversationId) {
    if (_typingListeners.containsKey(conversationId)) return;
    _typingIdleCleanup[conversationId]?.cancel();
    _typingIdleCleanup[conversationId] = Timer(_kTypingIdleCleanup, () {
      if (!_typingListeners.containsKey(conversationId)) {
        _removeTypingChannel(conversationId);
      }
    });
  }

  Future<void> sendTypingStatus(String conversationId, {required bool isTyping}) async {
    if (_isDisposed) return;
    final uid = currentUserId;
    if (!_ChatValidators.isValidUuid(uid) || !_ChatValidators.isValidUuid(conversationId)) return;

    try {
      _ensureTypingChannel(conversationId);
      final ready = _typingReady[conversationId];
      if (ready != null && !ready.isCompleted) {
        await ready.future.timeout(const Duration(seconds: 5), onTimeout: () {});
      }
      await _typingChannels[conversationId]?.sendBroadcastMessage(
        event: 'typing',
        payload: <String, dynamic>{'senderId': uid, 'isTyping': isTyping},
      );
      _scheduleTypingIdleCleanup(conversationId);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ sendTypingStatus: $e');
    }
  }

  void startTypingListener(
    String conversationId,
    void Function(String senderId, bool isTyping) onEvent,
  ) {
    if (_isDisposed || !_ChatValidators.isValidUuid(conversationId)) return;
    _typingListeners[conversationId] = onEvent;
    _typingIdleCleanup.remove(conversationId)?.cancel();
    _ensureTypingChannel(conversationId);
  }

  void stopTypingListener(String conversationId) {
    _typingListeners.remove(conversationId);
    _removeTypingChannel(conversationId);
  }

  Future<String> getUserRole(String userId) async {
    if (_isDisposed || !_ChatValidators.isValidUuid(userId)) return '';

    try {
      final row = await _supabase
          .from('profiles')
          .select('role, account_type')
          .eq('id', userId)
          .maybeSingle()
          .timeout(_kDbTimeout);

      if (row == null) return '';

      return (row['role'] ?? row['account_type'] ?? '').toString();
    } catch (e) {
      debugPrint('[ChatService] ⚠️ getUserRole: $e');
      return '';
    }
  }

  Future<void> markMessagesDelivered(List<String> messageIds) async {
    if (_isDisposed || messageIds.isEmpty) return;

    try {
      final chunk = messageIds.take(_kMaxInFilterSize).toList();

      await _supabase
          .from('messages')
          .update(<String, dynamic>{'is_delivered': true})
          .inFilter('id', chunk)
          .timeout(_kDbTimeout);
    } catch (e) {
      debugPrint('[ChatService] ⚠️ markMessagesDelivered: $e');
    }
  }

  // ✅ Envoi audio → Cloudflare R2 via StorageService
  Future<ChatMessage> sendAudioMessage({
    required String conversationId,
    required Uint8List audioData,
    required int duration,
    String? fileName,
    bool isEphemeral = false,
    int? ephemeralDuration,
    String? replyToId,
  }) async {
    if (_isDisposed) throw StateError('ChatService disposed');
    if (!_ChatValidators.isValidUuid(conversationId)) {
      throw ArgumentError('conversationId invalide');
    }
    if (audioData.length > _kMaxFileBytes) {
      throw ArgumentError('Audio trop volumineux');
    }
    if (duration < 0 || duration > 3600) {
      throw ArgumentError('Durée audio invalide');
    }

    const extension = 'm4a';
    final uniqueName = '${const Uuid().v4()}.$extension';
    final path = 'messages/$conversationId/$uniqueName';

    // ✅ Upload R2 via upload-proxy
    final uploadResult = await StorageService.instance.upload(
      bucket: 'audio_uploads',
      path: path,
      bytes: audioData,
      contentType: 'audio/mp4',
    );

    final audioUrl = await _resolveUploadedMedia(
      bucket: 'audio_uploads',
      path: path,
      uploadResult: uploadResult,
    );
    if (audioUrl == null) throw StateError('Échec génération URL audio');

    return sendMessage(
      conversationId: conversationId,
      content: '🎤 Message audio (${duration}s)',
      mediaUrl: audioUrl,
      mediaType: 'audio',
      isEphemeral: isEphemeral,
      ephemeralDuration: ephemeralDuration,
      replyToId: replyToId,
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _presenceHeartbeat?.cancel();
    _presenceHeartbeat = null;

    for (final t in _typingExpiry.values) {
      t.cancel();
    }
    _typingExpiry.clear();
    for (final t in _typingIdleCleanup.values) {
      t.cancel();
    }
    _typingIdleCleanup.clear();
    _typingListeners.clear();
    _typingReady.clear();
    for (final channel in _typingChannels.values) {
      try {
        _supabase.removeChannel(channel);
      } catch (_) {}
    }
    _typingChannels.clear();

    _profileCache.clear();
    debugPrint('[ChatService] 👋 Disposed');
  }
}
