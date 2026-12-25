import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/thix_design_policy.dart';
import 'presentation/auth/sona_auth_page.dart';
import 'presentation/thix_ia/thix_ia_routes.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_url.isNotEmpty && _key.isNotEmpty) {
    await Supabase.initialize(url: _url, anonKey: _key);
  }
  ErrorWidget.builder = (d) => Directionality(
    textDirection: TextDirection.ltr,
    child: Material(child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Text('${d.exception}\n\n${d.stack}'))));
  runApp(const ProviderScope(child: SonaApp()));
}

/// Rafraîchit le routeur à chaque login/logout.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) => notifyListeners());
  }
  late final StreamSubscription _sub;
  @override
  void dispose() { _sub.cancel(); super.dispose(); }
}

class SonaApp extends StatefulWidget {
  const SonaApp({super.key});
  @override
  State<SonaApp> createState() => _SonaAppState();
}

class _SonaAppState extends State<SonaApp> {
  late final _refresh = _AuthRefresh();
  late final GoRouter _router = GoRouter(
    initialLocation: '/thix-ia',
    refreshListenable: _refresh,
    redirect: (context, state) {
      final loggedIn = Supabase.instance.client.auth.currentSession != null;
      final loc = state.matchedLocation;
      final onAuth = loc == '/login' || loc == '/register';
      if (!loggedIn && !onAuth) {
        return '/login?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (loggedIn && onAuth) {
        final from = state.uri.queryParameters['from'];
        return (from != null && from.isNotEmpty) ? from : '/thix-ia';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login',    builder: (_, s) => const SonaAuthPage(mode: AuthMode.signIn)),
      GoRoute(path: '/register', builder: (_, s) => const SonaAuthPage(mode: AuthMode.signUp)),
      ...ThixIaRouter.routes,   // ✅ vraies pages : home, projects, create, detail, execution…
    ],
    errorBuilder: (_, state) => Scaffold(
      appBar: AppBar(title: const Text('SONA S.I')),
      body: Center(child: Text('Route introuvable : ${state.uri}')),
    ),
  );

  @override
  void dispose() { _refresh.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'SONA S.I',
    debugShowCheckedModeBanner: false,
    theme: ThixPolicy.lightTheme(),
    routerConfig: _router,
  );
}
