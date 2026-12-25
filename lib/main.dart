import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:sona_ai/app_router.dart';
import 'package:sona_ai/auth/auth_controller.dart';
import 'package:sona_ai/supabase/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SupabaseConfig.initialize();           // lit SUPABASE_URL / ANON_KEY (dart-define)
    await AuthController.instance.init();        // restaure session + snapshot Hive
  } catch (e) {
    debugPrint('[SONA] init backend: $e');       // l'app démarre quand même (mode offline)
  }
  runApp(const ProviderScope(child: SonaApp()));
}

class SonaApp extends StatelessWidget {
  const SonaApp({super.key});
  @override
  Widget build(BuildContext context) {
    final router = AppRouter.create(AuthController.instance);
    return MaterialApp.router(
      title: 'SONA S.I',
      debugShowCheckedModeBanner: false,
      routerConfig: router,                      // ✅ GoRouter présent → les clics fonctionnent
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A1F44)),
        useMaterial3: true,
      ),
    );
  }
}
