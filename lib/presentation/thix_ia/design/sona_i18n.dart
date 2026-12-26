import 'package:flutter/widgets.dart';

class Tr {
  const Tr(this.fr, this.en, this.sw);
  final String fr, en, sw;
  String of(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) { 'fr' => fr, 'sw' => sw, _ => en };
}

abstract final class Sl {
  static const home = Tr('Accueil', 'Home', 'Mwanzo');
  static const projects = Tr('Projets', 'Projects', 'Miradi');
  static const newProject = Tr('Nouveau projet', 'New project', 'Mradi mpya');
  static const search = Tr('Rechercher un projet', 'Search projects', 'Tafuta mradi');
  static const emptyTitle = Tr('Aucun projet', 'No project', 'Hakuna mradi');
  static const emptyText = Tr('Créez un projet ou changez votre recherche.',
      'Create a project or change your search.', 'Unda mradi au badilisha utafutaji.');
  static const errorTitle = Tr('Chargement impossible', 'Could not load', 'Imeshindikana kupakia');
  static const errorText = Tr('Vérifiez votre connexion puis réessayez.',
      'Check your connection and try again.', 'Angalia mtandao kisha ujaribu tena.');
  static const retry = Tr('Réessayer', 'Try again', 'Jaribu tena');
  static const setActive = Tr('Définir comme actif', 'Set as active', 'Fanya uwe hai');
  static const activated = Tr('Projet actif mis à jour', 'Active project updated', 'Mradi hai umebadilishwa');
  static const draft = Tr('Brouillon', 'Draft', 'Rasimu');
  static const active = Tr('Actif', 'Active', 'Hai');
  static const analyzing = Tr('Analyse en cours', 'Analyzing', 'Inachambuliwa');
  static const paused = Tr('En pause', 'Paused', 'Imesitishwa');
  static const archived = Tr('Archivé', 'Archived', 'Imehifadhiwa');
  static const language = Tr('Langue', 'Language', 'Lugha');
}
