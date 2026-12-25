import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/thix_design_policy.dart';
import 'presentation/thix_ia/core/constants/thix_ia_routes.dart';
import 'presentation/thix_ia/pages/thix_ia_home_page.dart';

const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: _supabaseUrl,
      anonKey: _supabaseAnonKey,
    );
  }

  runApp(const ProviderScope(child: SonaAiApp()));
}

class SonaAiApp extends StatelessWidget {
  const SonaAiApp({super.key});

  static final GoRouter _router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const ThixIaHomePage(),
      ),
      GoRoute(
        path: ThixIARoutes.projects,
        builder: (_, __) => const ThixIaHomePage(),
      ),
      GoRoute(
        path: ThixIARoutes.createProject,
        builder: (_, __) => const _GuestPlaceholderPage(
          title: 'Nouveau projet',
          message: 'Mode invité actif : la création de projet sera reliée après l’auth.',
        ),
      ),
      GoRoute(
        path: '/business/create',
        builder: (_, __) => const _GuestPlaceholderPage(
          title: 'Créer mon site',
          message: 'Module THIX Portfolio en mode invité.',
        ),
      ),
      GoRoute(
        path: '/business/mine',
        builder: (_, __) => const _GuestPlaceholderPage(
          title: 'Mes sites',
          message: 'Aucun site chargé en mode invité.',
        ),
      ),
    ],
    errorBuilder: (_, state) => _GuestPlaceholderPage(
      title: 'Route non trouvée',
      message: state.uri.toString(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SONA S.I — Command Center',
      debugShowCheckedModeBanner: false,
      theme: ThixPolicy.lightTheme(),
      darkTheme: ThixPolicy.darkTheme(),
      routerConfig: _router,
    );
  }
}

class _GuestPlaceholderPage extends StatelessWidget {
  const _GuestPlaceholderPage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: const Text('Retour au Command Center'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
