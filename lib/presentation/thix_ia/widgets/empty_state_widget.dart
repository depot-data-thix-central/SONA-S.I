// lib/presentation/thix_ia/widgets/empty_state_widget.dart
// SONA S.I — États vides réutilisables (White Frosted Glass).
// API publique préservée à l'identique : EmptyStateWidget, EmptyProjects,
// EmptyAnalyses, EmptyFacts (mêmes constructeurs) → tous les importateurs compilent.
// Import cassé ../../../../core supprimé ; design unifié SonaGlass.
import 'package:flutter/material.dart';
import 'package:sona_ai/core/theme/sona_glass.dart';

/// ============================================================================
/// EMPTY STATE WIDGET — Réutilisable, premium, avec actions (primary + secondary)
/// ============================================================================
class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: SonaGlass.deep.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                  border: Border.all(color: SonaGlass.line),
                ),
                child: Icon(icon, size: 32, color: SonaGlass.deep),
              ),
              const SizedBox(height: 18),
              Text(title, textAlign: TextAlign.center, style: SonaGlass.display(size: 17)),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: SonaGlass.body(size: 13, h: 1.5),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 22),
                GlassButton(label: actionLabel!, onTap: onAction, expanded: true),
              ],
              if (secondaryActionLabel != null && onSecondaryAction != null) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: onSecondaryAction,
                  child: Text(secondaryActionLabel!, style: SonaGlass.label(size: 12.5, c: SonaGlass.blue)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyProjects extends StatelessWidget {
  const EmptyProjects({super.key, this.onCreate});
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return EmptyStateWidget(
      icon: Icons.lightbulb_outline_rounded,
      title: 'Aucun projet',
      subtitle: 'Transformez votre idée en business solide avec SONA. Créez votre premier projet en quelques secondes.',
      actionLabel: 'Créer mon premier projet',
      onAction: onCreate,
    );
  }
}

class EmptyAnalyses extends StatelessWidget {
  const EmptyAnalyses({super.key, this.onStart});
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    return EmptyStateWidget(
      icon: Icons.analytics_outlined,
      title: 'Aucune analyse',
      subtitle: 'Lancez votre première analyse IA : marché, concurrence, réglementation ou modèle financier.',
      actionLabel: 'Lancer une analyse',
      onAction: onStart,
    );
  }
}

class EmptyFacts extends StatelessWidget {
  const EmptyFacts({super.key});
  @override
  Widget build(BuildContext context) {
    return const EmptyStateWidget(
      icon: Icons.fact_check_outlined,
      title: 'Aucun fait vérifié',
      subtitle: 'Les faits sourcés apparaîtront ici après vos analyses. Chaque fait est vérifiable avec source officielle.',
    );
  }
}
