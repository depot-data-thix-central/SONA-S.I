// ╔══════════════════════════════════════════════════════════════════════╗
// ║ ⚠️ PATCH OLD — FICHIER OBSOLÈTE                                     ║
// ║                                                                      ║
// ║ Le système de parrainage QR a été supprimé.                          ║
// ║ Ce fichier est un squelette vide qui évite de casser le router.      ║
// ║                                                                      ║
// ║ La route '/scanner_activation' existe toujours dans app_router.dart  ║
// ║ mais affiche maintenant cet écran de repli.                          ║
// ║                                                                      ║
// ║ À supprimer définitivement quand la route sera retirée du router.    ║
// ╚══════════════════════════════════════════════════════════════════════╝

import 'package:flutter/material.dart';

/// Écran de repli — le scanner de parrainage a été retiré.
class ScannerActivationScreen extends StatelessWidget {
  const ScannerActivationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parrainage'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 64,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              const Text(
                'Fonctionnalité désactivée',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Le système de parrainage par QR code n\'est plus disponible dans cette version.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Retour'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
