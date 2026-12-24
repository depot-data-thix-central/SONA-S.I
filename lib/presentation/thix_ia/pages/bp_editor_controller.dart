import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/bp_provider.dart';
import 'bp_editor_state.dart';

/// Contrôleur d'édition découplé de l'UI :
/// - autosave debouncé (1,2 s) avec backoff exponentiel en cas d'échec ;
/// - sérialisation des sauvegardes (jamais deux en vol, file d'attente) ;
/// - détection de conflits quand le serveur change pendant l'édition ;
/// - merge non destructif des clés inconnues du document.
class BpEditorController
    extends AutoDisposeFamilyNotifier<BpEditorState, String> {
  static const _debounceDelay = Duration(milliseconds: 1200);
  static const _retryDelays = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];

  late String _projectCode;
  Timer? _debounce;
  Timer? _retry;
  Future<bool>? _inFlight;
  bool _queued = false;
  int _retryCount = 0;
  bool _disposed = false;

  @override
  BpEditorState build(String projectCode) {
    _projectCode = projectCode;
    ref.onDispose(() {
      _disposed = true;
      _debounce?.cancel();
      _retry?.cancel();
    });
    return const BpEditorState();
  }

  // ---------------------------------------------------------------- hydration

  /// Appelé à chaque émission du provider document (chargement / refresh).
  void onRemoteUpdate(Map<String, dynamic> sections) {
    if (!state.hydrated) {
      hydrate(sections);
      return;
    }
    if (mapEquals(sections, state.remote)) return;
    if (state.isDirty) {
      // Le serveur a changé pendant qu'on éditait → conflit explicite.
      state = state.copyWith(incomingRemote: sections);
    } else {
      hydrate(sections);
    }
  }

  void hydrate(Map<String, dynamic> sections) {
    _debounce?.cancel();
    _retry?.cancel();
    _retryCount = 0;
    state = BpEditorState(
      draft: BpEditorState.draftFrom(sections),
      remote: Map<String, dynamic>.from(sections),
      hydrated: true,
      autosaveEnabled: state.autosaveEnabled,
      lastSavedAt: state.lastSavedAt,
    );
  }

  // ------------------------------------------------------------------ édition

  void updateField(String key, String value) {
    if (!state.hydrated) return;
    if ((state.draft[key] ?? '') == value) return;
    state = state.copyWith(
      draft: {...state.draft, key: value},
      status: BpOpStatus.idle,
      error: null,
    );
    _scheduleAutosave();
  }

  void setAutosave(bool enabled) {
    state = state.copyWith(autosaveEnabled: enabled);
    if (enabled && state.isDirty) {
      _scheduleAutosave();
    } else {
      _debounce?.cancel();
    }
  }

  void _scheduleAutosave() {
    _debounce?.cancel();
    if (!state.autosaveEnabled || state.hasConflict) return;
    _debounce = Timer(_debounceDelay, () {
      if (!_disposed && state.isDirty) save();
    });
  }

  // -------------------------------------------------------------- sauvegarde

  /// Sauvegarde manuelle ou auto. Sérialisée : si un save est en vol,
  /// on met en file et on rejoue après (aucune perte de frappe).
  Future<bool> save() {
    _debounce?.cancel();
    _retry?.cancel();
    if (state.hasConflict) return Future.value(false);
    if (_inFlight != null) {
      _queued = true;
      return _inFlight!;
    }
    final future = _performSave();
    _inFlight = future;
    return future.whenComplete(() {
      _inFlight = null;
      if (_queued && !_disposed) {
        _queued = false;
        save();
      }
    });
  }

  Future<bool> _performSave() async {
    if (!state.hydrated) return false;
    final payload = state.buildPayload();
    state = state.copyWith(status: BpOpStatus.saving, error: null);
    try {
      await ref
          .read(bpDocumentControllerProvider(_projectCode).notifier)
          .saveAndRecompile(payload);
      if (_disposed) return true;
      _retryCount = 0;
      state = state.copyWith(
        remote: payload,
        incomingRemote: null,
        status: BpOpStatus.saved,
        lastSavedAt: DateTime.now(),
        error: null,
      );
      return true;
    } catch (e, st) {
      // Observabilité : remonte vers Crashlytics / Sentry via FlutterError.
      FlutterError.reportError(FlutterErrorDetails(
        exception: e,
        stack: st,
        library: 'bp_editor',
        context: ErrorDescription('saveAndRecompile($_projectCode)'),
      ));
      if (_disposed) return false;
      state = state.copyWith(status: BpOpStatus.error, error: _humanize(e));
      _scheduleRetry();
      return false;
    }
  }

  void _scheduleRetry() {
    if (!state.autosaveEnabled || state.hasConflict) return;
    if (_retryCount >= _retryDelays.length) return;
    final delay = _retryDelays[_retryCount++];
    _retry?.cancel();
    _retry = Timer(delay, () {
      if (!_disposed && state.isDirty) save();
    });
  }

  /// Pour la garde de navigation : attend la fin des saves en vol.
  Future<void> waitUntilIdle() async {
    while (_inFlight != null) {
      await _inFlight;
    }
  }

  // ----------------------------------------------------------------- conflits

  /// L'utilisateur garde son brouillon : il devient la référence à pousser.
  void keepLocalVersion() {
    final incoming = state.incomingRemote;
    if (incoming == null) return;
    state = state.copyWith(
      remote: Map<String, dynamic>.from(incoming),
      incomingRemote: null,
      status: BpOpStatus.idle,
    );
    _scheduleAutosave();
  }

  /// L'utilisateur abandonne son brouillon au profit du serveur.
  void useRemoteVersion() {
    final incoming = state.incomingRemote;
    if (incoming == null) return;
    hydrate(incoming);
  }

  String _humanize(Object e) {
    final s = e.toString().replaceFirst(RegExp(r'^(Exception|Error):\s*'), '');
    return s.length > 180 ? '${s.substring(0, 180)}…' : s;
  }
}

final bpEditorControllerProvider = NotifierProvider.autoDispose
    .family<BpEditorController, BpEditorState, String>(
  BpEditorController.new,
);
