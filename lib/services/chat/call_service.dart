// lib/services/chat/call_service.dart
//
// ============================================================================
// CALL MEDIA SERVICE — v4.1 (mode privé, audio↔vidéo, partage d'écran, groupe)
// ============================================================================
// NEW v4.1 :
//  ✅ Partage d'écran : lastShareError = étape qui échoue + code d'erreur Agora
// v4.0 :
//  ✅ Mode PRIVÉ / NORMAL (haut-parleur coupé + anti-capture, imposé aussi
//     à l'interlocuteur via message de données Agora)
//  ✅ Bascule audio ↔ vidéo pendant l'appel (setLocalVideo)
//  ✅ Mode « Audio seul » (ne reçoit plus la vidéo)
//  ✅ Partage d'écran (startScreenShare / stopScreenShare)
//  ✅ Vidéos distantes détectées (remoteVideoUids), qui parle (speakingUids)
//  ✅ Qui partage son écran (remoteSharers)
// Hérite v3.0 : réseau faible, token auto, moteur sérialisé, join idempotent
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:screen_protector/screen_protector.dart';

import 'package:thix_id/models/chat/call_status.dart';
import 'package:thix_id/services/chat/call_foreground_service.dart';
import 'package:thix_id/services/chat/call_token_service.dart';

// ============================================================================
// CONSTANTS
// ============================================================================
const int _kMinAppIdLength = 10;
const int _kMaxChannelLength = 100;
const Duration _kTokenTimeout = Duration(seconds: 10);
const Duration _kJoinTimeout = Duration(seconds: 30);
const Duration _kPermissionTimeout = Duration(seconds: 60);
const Duration _kRetryDelay = Duration(milliseconds: 400);
const int _kMaxRetries = 3;
const Duration _kTokenCacheTtl = Duration(minutes: 30);
const Duration _kRemoteDropGrace = Duration(seconds: 25);

// ============================================================================
// VALIDATORS
// ============================================================================
class _CallMediaValidators {
  _CallMediaValidators._();

  static bool isValidChannel(String? channel) {
    if (channel == null) return false;
    final trimmed = channel.trim();
    if (trimmed.isEmpty || trimmed.length > _kMaxChannelLength) return false;
    return RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(trimmed);
  }

  static bool isValidUid(int uid) => uid > 0 && uid <= 0x7FFFFFFF;

  static bool isValidAppId(String? appId) {
    if (appId == null) return false;
    final trimmed = appId.trim();
    if (trimmed.isEmpty || trimmed.length < _kMinAppIdLength) return false;
    return RegExp(r'^[a-zA-Z0-9]{10,}$').hasMatch(trimmed);
  }

  static String sanitizeToken(String? token) {
    if (token == null) return '';
    final trimmed = token.trim();
    return trimmed.length > 2048 ? trimmed.substring(0, 2048) : trimmed;
  }

  static String obfuscateAppId(String? appId) {
    if (appId == null || appId.length <= 6) return '***';
    return '${appId.substring(0, 6)}...';
  }
}

class _CachedToken {
  final CallTokenResult cred;
  final DateTime at;
  _CachedToken(this.cred, this.at);
}

// ============================================================================
// CALL MEDIA SERVICE (Singleton)
// ============================================================================
class CallMediaService {
  static final CallMediaService _instance = CallMediaService._internal();
  factory CallMediaService() => _instance;
  CallMediaService._internal() {
    debugPrint('[CallMediaService] 🚀 Singleton initialized');
  }

  // ── STATE ────────────────────────────────────────────────────────────
  RtcEngine? _engine;
  String? _initializedAppId;
  Future<void>? _engineInit;
  bool _joined = false;
  bool _joining = false;
  bool _joinIssued = false;
  String? _channel;
  int? _uid;
  bool _isDisposed = false;
  int? _dataStreamId;
  final Set<int> _privPeers = <int>{};

  void Function(int)? _onUserJoined;
  void Function(int)? _onUserLeft;
  void Function(String)? _onError;

  final Map<String, _CachedToken> _tokenCache = {};
  final Map<int, Timer> _dropTimers = {};

  // ── ÉTAT RÉSEAU ──────────────────────────────────────────────────────
  final ValueNotifier<int> networkQuality = ValueNotifier<int>(0);
  final ValueNotifier<bool> reconnecting = ValueNotifier<bool>(false);
  final ValueNotifier<bool> remoteWeak = ValueNotifier<bool>(false);

  // ── ÉTAT v4.0 (écoutable par l'UI) ───────────────────────────────────
  /// MON choix : mode privé (persiste entre les appels).
  final ValueNotifier<bool> privateMode = ValueNotifier<bool>(false);

  /// Un interlocuteur a demandé le mode privé.
  final ValueNotifier<bool> privateByPeer = ValueNotifier<bool>(false);

  final ValueNotifier<bool> speakerOn = ValueNotifier<bool>(true);
  final ValueNotifier<bool> localVideoOn = ValueNotifier<bool>(false);
  final ValueNotifier<bool> audioOnly = ValueNotifier<bool>(false);
  final ValueNotifier<bool> screenSharing = ValueNotifier<bool>(false);
  final ValueNotifier<Set<int>> remoteVideoUids = ValueNotifier<Set<int>>(<int>{});
  final ValueNotifier<Set<int>> speakingUids = ValueNotifier<Set<int>>(<int>{});
  final ValueNotifier<Set<int>> remoteSharers = ValueNotifier<Set<int>>(<int>{});

  /// Dernière erreur du partage d'écran (étape + détail), vide si aucune.
  String lastShareError = '';

  bool get isPrivate => privateMode.value || privateByPeer.value;

  void _resetNetworkState() {
    networkQuality.value = 0;
    reconnecting.value = false;
    remoteWeak.value = false;
  }

  void _resetCallState() {
    privateByPeer.value = false;
    _privPeers.clear();
    localVideoOn.value = false;
    audioOnly.value = false;
    screenSharing.value = false;
    remoteVideoUids.value = <int>{};
    speakingUids.value = <int>{};
    remoteSharers.value = <int>{};
    _dataStreamId = null;
  }

  void _setAdd(ValueNotifier<Set<int>> n, int uid) {
    if (n.value.contains(uid)) return;
    n.value = {...n.value, uid};
  }

  void _setRemove(ValueNotifier<Set<int>> n, int uid) {
    if (!n.value.contains(uid)) return;
    n.value = n.value.where((e) => e != uid).toSet();
  }

  void _forgetRemote(int uid) {
    _setRemove(remoteVideoUids, uid);
    _setRemove(remoteSharers, uid);
    _setRemove(speakingUids, uid);
    if (_privPeers.remove(uid)) {
      final was = privateByPeer.value;
      privateByPeer.value = _privPeers.isNotEmpty;
      if (was != privateByPeer.value) unawaited(_applyPrivacy());
    }
  }

  // ── PUBLIC GETTERS ───────────────────────────────────────────────────
  RtcEngine? get engine => _engine;
  bool get isJoined => _joined;
  bool get isDisposed => _isDisposed;

  // ── PERMISSIONS ──────────────────────────────────────────────────────
  Future<void> _ensurePermissions(CallType type) async {
    if (_isDisposed) throw StateError('CallMediaService disposed');

    try {
      if (!kIsWeb) {
        final mic = await Permission.microphone.request().timeout(_kPermissionTimeout);
        if (!mic.isGranted) {
          throw PermissionDeniedException('Microphone permission denied');
        }
      }
    } on TimeoutException {
      throw TimeoutException('Microphone permission request timeout');
    } catch (e) {
      if (!kIsWeb) rethrow;
      debugPrint('[CallMediaService] ⚠️ Web mic permission: $e');
    }

    if (type == CallType.video && !kIsWeb) {
      try {
        final cam = await Permission.camera.request().timeout(_kPermissionTimeout);
        if (!cam.isGranted) {
          throw PermissionDeniedException('Camera permission denied');
        }
      } on TimeoutException {
        throw TimeoutException('Camera permission request timeout');
      } catch (e) {
        if (!kIsWeb) rethrow;
        debugPrint('[CallMediaService] ⚠️ Web camera permission: $e');
      }
    }
  }

  // ── ENGINE MANAGEMENT ────────────────────────────────────────────────
  Future<RtcEngine> _ensureEngine(String appId) async {
    if (_isDisposed) throw StateError('CallMediaService disposed');

    while (_engineInit != null) {
      try {
        await _engineInit;
      } catch (_) {}
    }
    if (_isDisposed) throw StateError('CallMediaService disposed');

    if (_engine != null && _initializedAppId == appId) return _engine!;

    final completer = Completer<void>();
    _engineInit = completer.future;
    try {
      return await _createEngine(appId);
    } finally {
      _engineInit = null;
      completer.complete();
    }
  }

  Future<RtcEngine> _createEngine(String appId) async {
    if (_engine != null) {
      debugPrint('[CallMediaService] 🔄 AppId changed, recreating engine');
      try {
        await _engine!.leaveChannel();
      } catch (_) {}
      try {
        await _engine!.release();
      } catch (_) {}
      _engine = null;
      _initializedAppId = null;
      _joined = false;
      _joinIssued = false;
    }

    final engine = createAgoraRtcEngine();

    await engine.initialize(
      RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );

    engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (conn, elapsed) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] ✓ Joined ${conn.channelId} (elapsed: ${elapsed}ms)');
          _joined = true;
          _dataStreamId = null;
          reconnecting.value = false;
          unawaited(_afterJoin());
        },
        onRejoinChannelSuccess: (conn, elapsed) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] 🔁 Rejoined ${conn.channelId}');
          _joined = true;
          reconnecting.value = false;
        },
        onUserJoined: (conn, remoteUid, elapsed) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] 👤 Remote joined: $remoteUid');
          _dropTimers.remove(remoteUid)?.cancel();
          remoteWeak.value = false;
          _onUserJoined?.call(remoteUid);
          // Le nouvel arrivant doit connaître mon état (privé / partage)
          Timer(const Duration(milliseconds: 1200), () {
            if (!_isDisposed) unawaited(_broadcastState());
          });
        },
        onUserOffline: (conn, remoteUid, reason) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] 👋 Remote offline: $remoteUid (reason: $reason)');

          if (reason == UserOfflineReasonType.userOfflineQuit) {
            _dropTimers.remove(remoteUid)?.cancel();
            remoteWeak.value = false;
            _forgetRemote(remoteUid);
            _onUserLeft?.call(remoteUid);
            return;
          }

          remoteWeak.value = true;
          _dropTimers.remove(remoteUid)?.cancel();
          _dropTimers[remoteUid] = Timer(_kRemoteDropGrace, () {
            _dropTimers.remove(remoteUid);
            if (_isDisposed) return;
            remoteWeak.value = false;
            _forgetRemote(remoteUid);
            _onUserLeft?.call(remoteUid);
          });
        },
        onLeaveChannel: (conn, stats) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] 🚪 Left channel ${conn.channelId}');
          _joined = false;
          _joinIssued = false;
        },
        onConnectionStateChanged: (conn, state, reason) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] 📶 Connection: $state ($reason)');
          switch (state) {
            case ConnectionStateType.connectionStateReconnecting:
              reconnecting.value = true;
              break;
            case ConnectionStateType.connectionStateConnected:
              reconnecting.value = false;
              break;
            case ConnectionStateType.connectionStateFailed:
              reconnecting.value = false;
              _onError?.call('agora: connection failed (${reason.name})');
              break;
            default:
              break;
          }
        },
        onNetworkQuality: (conn, remoteUid, txQuality, rxQuality) {
          if (_isDisposed) return;
          final worst = math.max(txQuality.value(), rxQuality.value());
          if (remoteUid == 0) {
            networkQuality.value = worst;
          } else {
            remoteWeak.value = txQuality.value() >= 4;
          }
        },
        onTokenPrivilegeWillExpire: (conn, token) {
          unawaited(_renewToken());
        },
        onRequestToken: (conn) {
          unawaited(_renewToken());
        },
        // Vidéo distante reçue / arrêtée (caméra OU partage d'écran)
        onRemoteVideoStateChanged: (conn, remoteUid, state, reason, elapsed) {
          if (_isDisposed) return;
          if (state == RemoteVideoState.remoteVideoStateDecoding) {
            _setAdd(remoteVideoUids, remoteUid);
          } else if (state == RemoteVideoState.remoteVideoStateStopped ||
              state == RemoteVideoState.remoteVideoStateFailed) {
            _setRemove(remoteVideoUids, remoteUid);
          }
        },
        // Qui parle (anneau vert en appel de groupe)
        onAudioVolumeIndication: (conn, speakers, speakerNumber, totalVolume) {
          if (_isDisposed) return;
          final s = <int>{};
          for (final sp in speakers) {
            if ((sp.volume ?? 0) > 20) s.add(sp.uid ?? 0);
          }
          if (!setEquals(s, speakingUids.value)) speakingUids.value = s;
        },
        // Messages d'état de l'interlocuteur (privé / partage)
        onStreamMessage: (conn, remoteUid, streamId, data, length, sentTs) {
          if (_isDisposed) return;
          _handleSignal(remoteUid, data);
        },
        // Le partage d'écran a été arrêté depuis le système
        onLocalVideoStateChanged: (source, state, reason) {
          if (_isDisposed) return;
          if (source == VideoSourceType.videoSourceScreenPrimary &&
              state == LocalVideoStreamState.localVideoStreamStateStopped &&
              screenSharing.value) {
            unawaited(stopScreenShare());
          }
        },
        onError: (err, msg) {
          if (_isDisposed) return;
          debugPrint('[CallMediaService] ⚠️ Agora error: code=$err msg=$msg');
        },
      ),
    );

    await engine.enableAudio();

    try {
      await engine.setAudioProfile(
        profile: AudioProfileType.audioProfileSpeechStandard,
        scenario: AudioScenarioType.audioScenarioChatroom,
      );
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ setAudioProfile: $e');
    }

    try {
      await engine.setLocalPublishFallbackOption(
          StreamFallbackOptions.streamFallbackOptionAudioOnly);
      await engine.setRemoteSubscribeFallbackOption(
          StreamFallbackOptions.streamFallbackOptionAudioOnly);
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ fallback options: $e');
    }

    try {
      await engine.enableAudioVolumeIndication(
          interval: 400, smooth: 3, reportVad: true);
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ volume indication: $e');
    }

    try {
      final loud = !isPrivate;
      await engine.setEnableSpeakerphone(loud);
      speakerOn.value = loud;
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ setEnableSpeakerphone: $e');
    }

    _engine = engine;
    _initializedAppId = appId;
    debugPrint('[CallMediaService] ✓ Engine initialized '
        '(appId=${_CallMediaValidators.obfuscateAppId(appId)})');
    return engine;
  }

  Future<void> _applyVideoProfile(RtcEngine engine) async {
    try {
      await engine.setVideoEncoderConfiguration(
        const VideoEncoderConfiguration(
          dimensions: VideoDimensions(width: 640, height: 360),
          frameRate: 15,
          bitrate: 0,
          degradationPreference: DegradationPreference.maintainFramerate,
        ),
      );
      await engine.enableDualStreamMode(enabled: true);
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ applyVideoProfile: $e');
    }
  }

  // ── SIGNALISATION (messages de données Agora) ────────────────────────
  Future<void> _ensureDataStream() async {
    if (_dataStreamId != null || _engine == null) return;
    try {
      _dataStreamId = await _engine!
          .createDataStream(DataStreamConfig(syncWithAudio: false, ordered: true));
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ createDataStream: $e');
    }
  }

  Future<void> _sendSignal(Map<String, dynamic> msg) async {
    final engine = _engine;
    if (engine == null || !_joined || _isDisposed) return;
    await _ensureDataStream();
    final id = _dataStreamId;
    if (id == null) return;
    try {
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(msg)));
      await engine.sendStreamMessage(streamId: id, data: bytes, length: bytes.length);
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ sendStreamMessage: $e');
    }
  }

  Future<void> _broadcastState() => _sendSignal({
        't': 'state',
        'priv': privateMode.value,
        'share': screenSharing.value,
      });

  void _handleSignal(int uid, Uint8List data) {
    try {
      final m = jsonDecode(utf8.decode(data));
      if (m is! Map || m['t'] != 'state') return;

      if (m['priv'] == true) {
        _privPeers.add(uid);
      } else {
        _privPeers.remove(uid);
      }
      final peerPrivate = _privPeers.isNotEmpty;
      final changed = privateByPeer.value != peerPrivate;
      privateByPeer.value = peerPrivate;

      if (m['share'] == true) {
        _setAdd(remoteSharers, uid);
      } else {
        _setRemove(remoteSharers, uid);
      }

      if (changed) unawaited(_applyPrivacy());
    } catch (_) {}
  }

  Future<void> _afterJoin() async {
    await _applyPrivacy();
    await Future.delayed(const Duration(milliseconds: 800));
    await _broadcastState();
  }

  // ── MODE PRIVÉ ───────────────────────────────────────────────────────
  Future<void> _applyPrivacy() async {
    final priv = isPrivate;

    if (!kIsWeb) {
      try {
        if (priv) {
          await ScreenProtector.preventScreenshotOn();
        } else {
          await ScreenProtector.preventScreenshotOff();
        }
      } catch (e) {
        debugPrint('[CallMediaService] ⚠️ ScreenProtector: $e');
      }
    }

    final e = _engine;
    if (e == null || !priv) return;
    try {
      await e.setDefaultAudioRouteToSpeakerphone(false);
      await e.setEnableSpeakerphone(false);
    } catch (err) {
      debugPrint('[CallMediaService] ⚠️ private route: $err');
    }
    speakerOn.value = false;
  }

  /// Active / désactive MON mode privé et prévient l'interlocuteur.
  Future<void> setPrivateMode(bool value) async {
    privateMode.value = value;
    await _applyPrivacy();
    await _broadcastState();
  }

  // ── TOKEN RETRIEVAL ──────────────────────────────────────────────────
  Future<CallTokenResult> _getTokenWithRetry({
    required String channel,
    required int uid,
    bool forceFresh = false,
  }) async {
    final key = '$channel:$uid';

    if (!forceFresh) {
      final cached = _tokenCache[key];
      if (cached != null && DateTime.now().difference(cached.at) < _kTokenCacheTtl) {
        return cached.cred;
      }
    }

    int attempt = 0;
    Object? lastError;

    while (attempt <= _kMaxRetries) {
      try {
        final cred = await CallTokenService()
            .getToken(channel: channel, uid: uid)
            .timeout(_kTokenTimeout);

        if (!_CallMediaValidators.isValidAppId(cred.appId)) {
          throw FormatException('Invalid appId received');
        }
        if (_CallMediaValidators.sanitizeToken(cred.token).isEmpty) {
          throw FormatException('Empty token received');
        }
        _tokenCache[key] = _CachedToken(cred, DateTime.now());
        return cred;
      } on TimeoutException {
        lastError = TimeoutException('Token request timeout');
      } catch (e) {
        lastError = e;
      }
      attempt++;
      if (attempt <= _kMaxRetries) {
        await Future.delayed(_kRetryDelay * attempt);
      }
    }
    throw lastError ?? Exception('Token retrieval failed after retries');
  }

  Future<void> _renewToken() async {
    final channel = _channel;
    final uid = _uid;
    if (_isDisposed || channel == null || uid == null || _engine == null) return;
    try {
      final cred = await _getTokenWithRetry(channel: channel, uid: uid, forceFresh: true);
      await _engine?.renewToken(_CallMediaValidators.sanitizeToken(cred.token));
      debugPrint('[CallMediaService] 🔑 Token renewed');
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ Token renew failed: $e');
    }
  }

  // ── LOCAL PREVIEW ────────────────────────────────────────────────────
  Future<void> prepareLocalPreview({
    required String channel,
    required int uid,
  }) async {
    if (_isDisposed) throw StateError('CallMediaService disposed');
    if (!_CallMediaValidators.isValidChannel(channel)) {
      throw ArgumentError('Invalid channel name');
    }
    if (!_CallMediaValidators.isValidUid(uid)) throw ArgumentError('Invalid uid');

    debugPrint('[CallMediaService] 📹 Preparing local preview (uid=$uid)');

    final tokenFuture = _getTokenWithRetry(channel: channel, uid: uid);
    unawaited(tokenFuture.then((_) {}, onError: (_) {}));

    await _ensurePermissions(CallType.video);
    final cred = await tokenFuture;

    try {
      final engine = await _ensureEngine(cred.appId.trim());
      await engine.enableVideo();
      await _applyVideoProfile(engine);
      await engine.enableLocalVideo(true);
      await engine.startPreview();
      localVideoOn.value = true;
      debugPrint('[CallMediaService] ✓ Local preview started');
    } catch (e) {
      debugPrint('[CallMediaService] ❌ prepareLocalPreview failed: '
          '${kDebugMode ? e : e.toString().split('\n').first}');
      rethrow;
    }
  }

  // ── JOIN CHANNEL ─────────────────────────────────────────────────────
  Future<void> join({
    required String channel,
    required CallType type,
    required int uid,
    required void Function(int remoteUid) onUserJoined,
    required void Function(int remoteUid) onUserLeft,
    required void Function(String error) onError,
  }) async {
    if (_isDisposed) throw StateError('CallMediaService disposed');

    if (!_CallMediaValidators.isValidChannel(channel)) {
      onError('Invalid channel name');
      throw ArgumentError('Invalid channel name');
    }
    if (!_CallMediaValidators.isValidUid(uid)) {
      onError('Invalid uid');
      throw ArgumentError('Invalid uid');
    }

    if (_channel == channel && (_joined || _joinIssued || _joining)) {
      _onUserJoined = onUserJoined;
      _onUserLeft = onUserLeft;
      _onError = onError;
      debugPrint('[CallMediaService] ⚠️ join ignored: already in this channel');
      return;
    }
    if (_joining) {
      debugPrint('[CallMediaService] ⚠️ join ignored: another join in progress');
      return;
    }
    _joining = true;

    _onUserJoined = onUserJoined;
    _onUserLeft = onUserLeft;
    _onError = onError;

    final tokenFuture = _getTokenWithRetry(channel: channel, uid: uid);
    unawaited(tokenFuture.then((_) {}, onError: (_) {}));

    try {
      await _ensurePermissions(type);
    } catch (e) {
      debugPrint('[CallMediaService] ❌ Permission denied: $e');
      onError('permission: ${e is PermissionDeniedException ? e.message : "denied"}');
      _joining = false;
      rethrow;
    }

    late final CallTokenResult cred;
    try {
      cred = await tokenFuture;
    } catch (e) {
      debugPrint('[CallMediaService] ❌ Token failed: '
          '${kDebugMode ? e : e.toString().split('\n').first}');
      onError('token: ${kDebugMode ? e : "retrieval failed"}');
      _joining = false;
      rethrow;
    }

    try {
      final engine = await _ensureEngine(cred.appId.trim());

      if (_joined && _channel != null && _channel != channel) {
        try {
          await engine.leaveChannel();
        } catch (_) {}
        _joined = false;
        _joinIssued = false;
      }

      // Module vidéo toujours actif : on peut RECEVOIR une vidéo même
      // si l'appel a démarré en audio (bascule audio → vidéo).
      await engine.enableVideo();
      if (type == CallType.video) {
        await _applyVideoProfile(engine);
        await engine.enableLocalVideo(true);
        await engine.startPreview();
      } else {
        await engine.enableLocalVideo(false);
      }
      localVideoOn.value = type == CallType.video;

      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);

      // Mode privé : haut-parleur coupé AVANT que le son arrive
      if (isPrivate) {
        try {
          await engine.setDefaultAudioRouteToSpeakerphone(false);
          await engine.setEnableSpeakerphone(false);
        } catch (_) {}
        speakerOn.value = false;
      }

      _channel = channel;
      _uid = uid;
      _joined = false;
      reconnecting.value = false;

      await engine
          .joinChannel(
            token: _CallMediaValidators.sanitizeToken(cred.token),
            channelId: channel,
            uid: uid,
            options: ChannelMediaOptions(
              clientRoleType: ClientRoleType.clientRoleBroadcaster,
              channelProfile: ChannelProfileType.channelProfileCommunication,
              publishMicrophoneTrack: true,
              publishCameraTrack: type == CallType.video,
              autoSubscribeAudio: true,
              autoSubscribeVideo: true,
            ),
          )
          .timeout(_kJoinTimeout);

      _joinIssued = true;
      debugPrint('[CallMediaService] ✓ Join sent (uid=$uid, video=${type == CallType.video})');
    } on TimeoutException {
      debugPrint('[CallMediaService] ❌ Join timeout');
      onError('agora: join timeout');
      await leave();
      _joining = false;
      rethrow;
    } catch (e) {
      debugPrint('[CallMediaService] ❌ Join failed: '
          '${kDebugMode ? e : e.toString().split('\n').first}');
      onError('agora: ${kDebugMode ? e : "join failed"}');
      await leave();
      _joining = false;
      rethrow;
    }

    _joining = false;

    try {
      await CallForegroundService.start(video: type == CallType.video);
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ Foreground service: $e');
    }
  }

  // ── MEDIA CONTROLS ───────────────────────────────────────────────────
  Future<void> setMuted(bool muted) async {
    if (_isDisposed || _engine == null) return;
    try {
      await _engine!.muteLocalAudioStream(muted);
    } catch (e) {
      debugPrint('[CallMediaService] ❌ setMuted failed: $e');
    }
  }

  Future<void> setVideoOff(bool off) async {
    if (_isDisposed || _engine == null) return;
    try {
      await _engine!.muteLocalVideoStream(off);
      if (!off) {
        await _engine!.enableLocalVideo(true);
        await _engine!.startPreview();
      }
    } catch (e) {
      debugPrint('[CallMediaService] ❌ setVideoOff failed: $e');
    }
  }

  Future<void> switchCamera() async {
    if (_isDisposed || _engine == null) return;
    try {
      await _engine!.switchCamera();
    } catch (e) {
      debugPrint('[CallMediaService] ❌ switchCamera failed: $e');
    }
  }

  /// Haut-parleur. Refusé en mode privé.
  Future<void> setSpeaker(bool on) async {
    if (_isDisposed || _engine == null) return;
    if (on && isPrivate) return;
    try {
      await _engine!.setEnableSpeakerphone(on);
      speakerOn.value = on;
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ setSpeaker: $e');
    }
  }

  // ── BASCULE AUDIO ↔ VIDÉO ────────────────────────────────────────────
  /// Active / coupe MA caméra pendant l'appel. Renvoie false si refusé.
  Future<bool> setLocalVideo(bool on) async {
    final e = _engine;
    if (e == null || _isDisposed) return false;

    if (on) {
      if (!kIsWeb) {
        final cam = await Permission.camera.request();
        if (!cam.isGranted) return false;
      }
      try {
        if (audioOnly.value) await setAudioOnly(false);
        await e.enableVideo();
        await _applyVideoProfile(e);
        await e.enableLocalVideo(true);
        await e.startPreview();
        await e.muteLocalVideoStream(false);
        if (!screenSharing.value) {
          await e.updateChannelMediaOptions(
              ChannelMediaOptions(publishCameraTrack: true));
        }
        localVideoOn.value = true;
        return true;
      } catch (err) {
        debugPrint('[CallMediaService] ❌ setLocalVideo(on): $err');
        return false;
      }
    }

    try {
      if (!screenSharing.value) {
        await e.updateChannelMediaOptions(
            ChannelMediaOptions(publishCameraTrack: false));
      }
      await e.enableLocalVideo(false);
      localVideoOn.value = false;
      return true;
    } catch (err) {
      debugPrint('[CallMediaService] ❌ setLocalVideo(off): $err');
      return false;
    }
  }

  /// « Audio seul » : plus de caméra, et on ne reçoit plus la vidéo.
  Future<void> setAudioOnly(bool value) async {
    final e = _engine;
    if (e == null || _isDisposed) return;
    audioOnly.value = value;
    try {
      await e.muteAllRemoteVideoStreams(value);
    } catch (err) {
      debugPrint('[CallMediaService] ⚠️ muteAllRemoteVideoStreams: $err');
    }
    if (value && localVideoOn.value) {
      await setLocalVideo(false);
    }
  }

  // ── PARTAGE D'ÉCRAN ──────────────────────────────────────────────────
  /// Démarre le partage. En cas d'échec, [lastShareError] contient l'étape
  /// qui a échoué et le détail de l'erreur (affiché par l'écran d'appel).
  Future<bool> startScreenShare() async {
    lastShareError = '';

    final e = _engine;
    if (e == null || _isDisposed) {
      lastShareError = 'moteur audio/vidéo non prêt';
      return false;
    }
    if (screenSharing.value) return true;

    var step = 'enableVideo';
    try {
      await e.enableVideo();

      step = 'startScreenCapture';
      await e.startScreenCapture(
        ScreenCaptureParameters2(
          captureAudio: false,
          captureVideo: true,
          videoParams: ScreenVideoParameters(
            dimensions: VideoDimensions(width: 1280, height: 720),
            frameRate: 15,
            bitrate: 0,
          ),
        ),
      );

      step = 'updateChannelMediaOptions';
      await e.updateChannelMediaOptions(
        ChannelMediaOptions(
          publishScreenCaptureVideo: true,
          publishScreenCaptureAudio: false,
          publishCameraTrack: false,
        ),
      );

      screenSharing.value = true;
      await _broadcastState();
      return true;
    } catch (err) {
      final detail = err.toString().split('\n').first;
      lastShareError = '$step → $detail';
      debugPrint('[CallMediaService] ❌ startScreenShare ($step): $err');
      screenSharing.value = false;
      try {
        await e.stopScreenCapture();
      } catch (_) {}
      return false;
    }
  }

  Future<void> stopScreenShare() async {
    final e = _engine;
    if (e == null) {
      screenSharing.value = false;
      return;
    }
    try {
      await e.stopScreenCapture();
    } catch (err) {
      debugPrint('[CallMediaService] ⚠️ stopScreenCapture: $err');
    }
    try {
      await e.updateChannelMediaOptions(
        ChannelMediaOptions(
          publishScreenCaptureVideo: false,
          publishScreenCaptureAudio: false,
          publishCameraTrack: localVideoOn.value,
        ),
      );
    } catch (err) {
      debugPrint('[CallMediaService] ⚠️ stop share options: $err');
    }
    screenSharing.value = false;
    await _broadcastState();
  }

  // ── LEAVE / DISPOSE ──────────────────────────────────────────────────
  void _cancelDropTimers() {
    for (final t in _dropTimers.values) {
      t.cancel();
    }
    _dropTimers.clear();
  }

  Future<void> leave() async {
    if (_isDisposed) return;

    debugPrint('[CallMediaService] 🚪 Leaving channel');
    _cancelDropTimers();

    if (screenSharing.value) {
      try {
        await _engine?.stopScreenCapture();
      } catch (_) {}
    }
    try {
      await _engine?.stopPreview();
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ stopPreview error: $e');
    }
    try {
      await _engine?.leaveChannel();
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ leaveChannel error: $e');
    }

    _joined = false;
    _joinIssued = false;
    _channel = null;
    _uid = null;
    _joining = false;
    _resetNetworkState();
    _resetCallState();

    // Fin de l'appel : on rend la capture d'écran
    if (!kIsWeb) {
      try {
        await ScreenProtector.preventScreenshotOff();
      } catch (_) {}
    }

    try {
      await CallForegroundService.stop();
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ Foreground stop: $e');
    }
  }

  Future<void> disposeEngine() async {
    if (_isDisposed) return;

    debugPrint('[CallMediaService] 🧹 Disposing engine');
    _isDisposed = true;
    _cancelDropTimers();

    try {
      await _engine?.stopScreenCapture();
    } catch (_) {}
    try {
      await _engine?.stopPreview();
    } catch (_) {}
    try {
      await _engine?.leaveChannel();
    } catch (_) {}
    try {
      await _engine?.release();
    } catch (e) {
      debugPrint('[CallMediaService] ⚠️ release error: $e');
    }

    _engine = null;
    _initializedAppId = null;
    _engineInit = null;
    _joined = false;
    _joinIssued = false;
    _joining = false;
    _channel = null;
    _uid = null;
    _onUserJoined = null;
    _onUserLeft = null;
    _onError = null;
    _tokenCache.clear();
    _resetNetworkState();
    _resetCallState();

    if (!kIsWeb) {
      try {
        await ScreenProtector.preventScreenshotOff();
      } catch (_) {}
    }
    try {
      await CallForegroundService.stop();
    } catch (_) {}

    _isDisposed = false;
    debugPrint('[CallMediaService] 👋 Engine disposed');
  }
}

// ============================================================================
// EXCEPTIONS
// ============================================================================
class PermissionDeniedException implements Exception {
  final String message;
  const PermissionDeniedException(this.message);

  @override
  String toString() => 'PermissionDeniedException: $message';
}
