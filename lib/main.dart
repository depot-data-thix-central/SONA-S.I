// lib/main.dart
// NYIKA IA — v2 : + Play Update Watch (AppUpdateGate).
// ★ Ajouts (2 lignes effectives) :
//   1. import 'widgets/app_update_gate.dart';
//   2. builder: du MaterialApp.router → couvre TOUTES les pages (invités inclus).
// Le gate est silencieux sur web/iOS, hors ligne, ou si Supabase n'est pas
// initialisé (toute erreur du check est avalée — jamais de blocage de l'app).
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/thix_design_policy.dart';
import 'l10n/app_localizations.dart';
import 'presentation/auth/sona_auth_page.dart';
import 'presentation/billing/billing_routes.dart';
import 'presentation/thix_ia/thix_ia_routes.dart';
import 'presentation/thix_portfolio/router.dart';
import 'widgets/app_update_gate.dart'; // ★ Play Update Watch

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Plus jamais de voile gris : toute erreur de build devient un écran lisible.
  ErrorWidget.builder = (FlutterErrorDetails d) => _SonaErrorScreen(details: d);

  if (_url.isNotEmpty && _key.isNotEmpty) {
    await Supabase.initialize(url: _url, anonKey: _key);
  }
  runApp(const ProviderScope(child: SonaApp()));
}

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
      final isGuestHome = loc == '/thix-ia';
      if (!loggedIn && !onAuth && !isGuestHome) {
        return '/login?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (loggedIn && onAuth) {
        final from = state.uri.queryParameters['from'];
        if (from != null &&
            from.isNotEmpty &&
            !from.startsWith('/login') &&
            !from.startsWith('/register')) {
          return from;
        }
        return '/thix-ia';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login',    builder: (_, s) => const SonaAuthPage(mode: AuthMode.signIn)),
      GoRoute(path: '/register', builder: (_, s) => const SonaAuthPage(mode: AuthMode.signUp)),
      ...ThixIaRouter.routes,
        ...ThixPortfolioRouter.routes,
        ...BillingRoutes.routes,
    ],
    errorBuilder: (_, state) => _SonaErrorScreen(
      message: 'Route introuvable : ${state.uri}',
    ),
  );

  @override
  void dispose() { _refresh.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'NYIKA IA',
    debugShowCheckedModeBanner: false,
    routerConfig: _router,
    // ★ Play Update Watch : bannière souple (snooze 24 h) ou overlay forcé.
    // Android uniquement ; check au démarrage + reprise (throttle 6 h).
    builder: (context, child) => AppUpdateGate(child: child ?? const SizedBox.shrink()),
    theme: ThixPolicy.lightTheme(),
    // ✅ Indispensable : sans ceci, AppLocalizations.of() renvoie null → crash gris.
    locale: const Locale('fr'),
    supportedLocales: AppLocalizations.supportedLanguages.map((c) => Locale(c)).toList(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
  );
}

/// Frontière d'erreur production : remplace le rectangle gris par un écran diagnostiquable.
class _SonaErrorScreen extends StatelessWidget {
  const _SonaErrorScreen({this.details, this.message});
  final FlutterErrorDetails? details;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message ?? details?.exceptionAsString() ?? 'Erreur inattendue';
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: const Color(0xFFF5F6FB),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: const [
                      Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 28),
                      SizedBox(width: 10),
                      Text('NYIKA IA — erreur d’affichage',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0E1530))),
                    ]),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE4E7F1)),
                      ),
                      child: SelectableText(text,
                          style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF4B5576))),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: ThixPolicy.primary),
                        onPressed: () {
                          // Recharge l'application proprement (web & mobile).
                          WidgetsBinding.instance.performReassemble();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Recharger'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
