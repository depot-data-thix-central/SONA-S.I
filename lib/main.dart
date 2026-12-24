import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  @override
  Widget build(BuildContext context) {
    final isSupabaseReady = _supabaseUrl.isNotEmpty && _supabaseAnonKey.isNotEmpty;

    return MaterialApp(
      title: 'SONA AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A1F44)),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('SONA AI (THIX IA)')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, size: 48),
                const SizedBox(height: 12),
                const Text(
                  'SONA AI est en ligne',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  isSupabaseReady
                      ? 'Supabase connecté (${Supabase.instance.client.auth.currentUser?.id ?? 'invité'})'
                      : 'Variables SUPABASE_URL / SUPABASE_ANON_KEY non injectées',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
