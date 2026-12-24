// lib/app_router.dart
// ============================================================================
// APP ROUTER — SONA A.I (THIX IA STANDALONE)
// ============================================================================

import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:thix_id/auth/auth_controller.dart';
import 'package:thix_id/nav.dart';
import 'package:thix_id/presentation/auth/login_page.dart';
import 'package:thix_id/presentation/thix_ia/pages/thix_ia_home_page.dart';
import 'package:thix_id/presentation/thix_ia/thix_ia_routes.dart';
import 'package:thix_id/services/session_snapshot.dart';
import 'package:thix_id/supabase/supabase_config.dart';
import 'package:thix_id/widgets/no_connection_overlay.dart';

class NoTransitionPage<T> extends Page<T> {
  final Widget child;
  const NoTransitionPage({required this.child, super.key});

  @override
  Route<T> createRoute(BuildContext context) => PageRouteBuilder<T>(
        settings: this,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (c, a, s) => child,
        transitionsBuilder: (c, a, s, ch) => ch,
      );
}

const String kNoConnectionPath = '/no-connection';

class AppConnectivity extends ChangeNotifier {
  AppConnectivity._();
  static final AppConnectivity instance = AppConnectivity._();

  bool _offline = false;
  bool _started = false;
  StreamSubscription<List<ConnectivityResult>>? _sub;

  bool get offline => _offline;
  bool get backendDown => false;
  bool get localOffline => _offline;

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_check());
    _sub = Connectivity().onConnectivityChanged.listen(_apply);
  }

  Future<void> _check() async {
    try {
      _apply(await Connectivity().checkConnectivity());
    } catch (_) {}
  }

  void _apply(List<ConnectivityResult> results) {
    final off =
        results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (off != _offline) {
      _offline = off;
      notifyListeners();
    }
  }

  void markBackendDown() {
    debugPrint('[AppConnectivity] markBackendDown ignoré');
  }

  Future<bool> markBackendUp() async {
    try {
      if (!SupabaseConfig.isInitialized) {
        await SupabaseConfig.initialize().timeout(const Duration(seconds: 10));
      }
      await Supabase.instance.client
          .from('profiles')
          .select('id')
          .limit(1)
          .timeout(const Duration(seconds: 5));

      try {
        await AuthController.instance.init().timeout(const Duration(seconds: 10));
      } catch (_) {}

      _offline = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[AppConnectivity] backend injoignable: $e');
      return false;
    }
  }

  void dispose() {
    _sub?.cancel();
  }
}

class _NoConnectionPage extends StatefulWidget {
  const _NoConnectionPage();

  @override
  State<_NoConnectionPage> createState() => _NoConnectionPageState();
}

class _NoConnectionPageState extends State<_NoConnectionPage> {
  bool _loading = false;

  Future<void> _retry() async {
    setState(() => _loading = true);
    final ok = await AppConnectivity.instance.markBackendUp();
    if (!mounted) return;
    setState(() => _loading = false);

    if (ok) {
      context.go('/thix-ia');
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = AppConnectivity.instance.localOffline
        ? 'Pas d’accès Internet'
        : 'Serveur inaccessible';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A2F5C),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const NoConnectionOverlay(),
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : TextButton(
                            onPressed: _retry,
                            child: const Text(
                              'Réessayer',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppRouter {
  static GoRouter create(
    AuthController auth, {
    Listenable? extraRefreshListenable,
    GlobalKey<NavigatorState>? navigatorKey,
  }) {
    AppConnectivity.instance.start();
    final refresh = Listenable.merge([
      extraRefreshListenable ?? auth,
      AppConnectivity.instance,
    ]);

    return GoRouter(
      navigatorKey: navigatorKey,
      initialLocation: '/thix-ia',
      refreshListenable: refresh,
      errorBuilder: (context, state) => Scaffold(
        backgroundColor: const Color(0xFF0B3D91),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SONA A.I',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Route non trouvée: ${state.matchedLocation}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/thix-ia'),
                child: const Text('Accueil Sona A.I'),
              ),
            ],
          ),
        ),
      ),
      redirect: (context, state) {
        final loc = state.matchedLocation;
        final hasSnapshot = SessionSnapshot.load() != null;
        final offline = AppConnectivity.instance.offline;

        if (offline && hasSnapshot && loc != kNoConnectionPath) {
          return '$kNoConnectionPath?from=${Uri.encodeComponent(state.uri.toString())}';
        }
        if (!offline && loc == kNoConnectionPath) {
          return '/thix-ia';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/thix-ia',
          name: 'thix-ia-home',
          pageBuilder: (_, __) =>
              const NoTransitionPage(child: ThixIaHomePage()),
        ),
        GoRoute(
          path: AppRoutes.login,
          name: 'login',
          pageBuilder: (_, __) => const NoTransitionPage(child: LoginPage()),
        ),
        GoRoute(
          path: kNoConnectionPath,
          name: 'noConnection',
          pageBuilder: (_, __) =>
              const NoTransitionPage(child: _NoConnectionPage()),
        ),
        ...ThixIaRouter.routes,
      ],
    );
  }
}

extension GoRouterBackHelpers on BuildContext {
  void popOrGo(String fallbackLocation) {
    final router = GoRouter.of(this);
    if (router.canPop()) {
      pop();
      return;
    }
    go(fallbackLocation);
  }
}
