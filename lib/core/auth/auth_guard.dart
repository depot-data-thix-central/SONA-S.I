import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthGuard {
  static bool get isSignedIn =>
      Supabase.instance.client.auth.currentSession != null;

  static Future<bool> ensureSignedIn(
    BuildContext context, {
    required Future<void> Function() openLogin,
    String message = 'Connectez-vous pour utiliser cette fonctionnalité.',
  }) async {
    if (isSignedIn) return true;

    final shouldLogin = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Connexion requise',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(message),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Se connecter'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Continuer sans compte'),
              ),
            ],
          ),
        ),
      ),
    );

    if (shouldLogin == true && context.mounted) {
      await openLogin();
    }
    return isSignedIn;
  }
}
