// lib/main.dart
// NYIKA IA — Production Entry Point
// Supabase initialization guard + Play Update Gate.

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
import 'widgets/app_update_gate.dart';

const String _url = String.fromEnvironment('SUPABASE_URL');
const String _key = String.fromEnvironment('SUPABASE_ANON_KEY');

bool _supabaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Production error screen.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return _SonaErrorScreen(details: details);
  };

  // Initialize Supabase only when configuration is available.
  if (_url.isNotEmpty && _key.isNotEmpty) {
    try {
      await Supabase.initialize(
        url: _url,
        anonKey: _key,
      );
      _supabaseReady = true;
    } catch (error, stackTrace) {
      debugPrint('NYIKA IA: Supabase initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  } else {
    debugPrint('NYIKA IA: Supabase configuration is missing.');
  }

  runApp(const ProviderScope(child: SonaApp()));
}

// ------------------------------------------------------------
// AUTH STATE REFRESH
// ------------------------------------------------------------

class _AuthRefresh extends ChangeNotifier {
  StreamSubscription<AuthState>? _sub;

  _AuthRefresh() {
    if (_supabaseReady) {
      _sub = Supabase.instance.client.auth.onAuthStateChange.listen(
        (_) => notifyListeners(),
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('NYIKA IA: Auth state stream error: $error');
        },
      );
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

// ------------------------------------------------------------
// APPLICATION
// ------------------------------------------------------------

class SonaApp extends StatefulWidget {
  const SonaApp({super.key});

  @override
  State<SonaApp> createState() => _SonaAppState();
}

class _SonaAppState extends State<SonaApp> {
  late final _AuthRefresh _refresh;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();

    _refresh = _AuthRefresh();

    _router = GoRouter(
      initialLocation: '/thix-ia',
      refreshListenable: _refresh,

      redirect: (context, state) {
        final loggedIn = _supabaseReady &&
            Supabase.instance.client.auth.currentSession != null;

        final location = state.matchedLocation;

        final onAuth =
            location == '/login' || location == '/register';

        final isGuestHome = location == '/thix-ia';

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
        GoRoute(
          path: '/login',
          builder: (_, state) =>
              const SonaAuthPage(mode: AuthMode.signIn),
        ),
        GoRoute(
          path: '/register',
          builder: (_, state) =>
              const SonaAuthPage(mode: AuthMode.signUp),
        ),

        ...ThixIaRouter.routes,
        ...ThixPortfolioRouter.routes,
        ...BillingRoutes.routes,
      ],

      errorBuilder: (_, state) => _SonaErrorScreen(
        message: 'Route introuvable : ${state.uri}',
      ),
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'NYIKA IA',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,

      // Play Store update gate.
      // Android only, with graceful fallback.
      builder: (context, child) {
        return AppUpdateGate(
          child: child ?? const SizedBox.shrink(),
        );
      },

      theme: ThixPolicy.lightTheme(),

      locale: const Locale('fr'),

      supportedLocales: AppLocalizations.supportedLanguages
          .map((language) => Locale(language))
          .toList(),

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

// ------------------------------------------------------------
// PRODUCTION ERROR SCREEN
// ------------------------------------------------------------

class _SonaErrorScreen extends StatelessWidget {
  const _SonaErrorScreen({
    this.details,
    this.message,
  });

  final FlutterErrorDetails? details;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final errorText = message ??
        details?.exceptionAsString() ??
        'Erreur inattendue';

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
                    Row(
                      children: const [
                        Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 28,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'NYIKA IA — erreur d’affichage',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0E1530),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFE4E7F1),
                        ),
                      ),
                      child: SelectableText(
                        errorText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: Color(0xFF4B5576),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: ThixPolicy.primary,
                        ),
                        onPressed: () {
                          WidgetsBinding.instance.performReassemble();
                        },
                        icon: const Icon(
                          Icons.refresh_rounded,
                          size: 18,
                        ),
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
