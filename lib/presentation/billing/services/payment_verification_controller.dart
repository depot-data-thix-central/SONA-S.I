import 'dart:async';

enum VerificationPhase {
  verifying,
  succeeded,
  failed,
  pendingTimeout,
  cancelled,
  expired,
}

/// Polling du statut BACKEND uniquement.
/// Ne conclut jamais au succès sur une redirection ou un webhook.
class PaymentVerificationController {
  PaymentVerificationController({
    required this.verify,
    this.interval = const Duration(seconds: 3),
    this.timeout = const Duration(seconds: 120),
  });

  /// Renvoie le statut client confirmé par le backend.
  final Future<String> Function() verify;
  final Duration interval;
  final Duration timeout;

  Timer? _timer;
  int _elapsed = 0;
  bool _disposed = false;
  bool _running = false;
  String lastStatus = 'unknown';

  final _controller = StreamController<VerificationPhase>.broadcast();
  Stream<VerificationPhase> get phases => _controller.stream;

  void start() {
    if (_disposed || _running) return;
    _running = true;
    _elapsed = 0;
    _emit(VerificationPhase.verifying);
    _tick();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  void restart() {
    _timer?.cancel();
    _running = false;
    start();
  }

  Future<void> _tick() async {
    if (_disposed) return;
    _elapsed += interval.inSeconds;
    try {
      final status = (await verify()).trim().toLowerCase();
      if (_disposed) return;
      lastStatus = status;
      switch (status) {
        case 'succeeded':
        case 'success':
        case 'successful':
          _finish(VerificationPhase.succeeded);
          break;
        case 'failed':
          _finish(VerificationPhase.failed);
          break;
        case 'cancelled':
        case 'canceled':
          _finish(VerificationPhase.cancelled);
          break;
        case 'expired':
          _finish(VerificationPhase.expired);
          break;
        default:
          if (_elapsed >= timeout.inSeconds) {
            _finish(VerificationPhase.pendingTimeout);
          }
      }
    } catch (_) {
      // Erreur réseau temporaire : on continue de polling jusqu'au timeout.
      if (_elapsed >= timeout.inSeconds) _finish(VerificationPhase.pendingTimeout);
    }
  }

  void _emit(VerificationPhase p) {
    if (!_disposed && !_controller.isClosed) _controller.add(p);
  }

  void _finish(VerificationPhase p) {
    _timer?.cancel();
    _running = false;
    _emit(p);
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _controller.close();
  }
}
