import 'package:flutter/foundation.dart';

/// Statut d'opération (la "saleté" du brouillon est un getter dérivé).
enum BpOpStatus { idle, saving, saved, error }

/// Niveau de remplissage d'une section.
enum BpSectionFill { empty, partial, complete }

@immutable
class BpSectionSpec {
  const BpSectionSpec({
    required this.key,
    required this.label,
    required this.hint,
    this.minChars = 40,
    this.isRequired = false,
  });

  final String key;
  final String label;
  final String hint;
  final int minChars;
  final bool isRequired;
}

/// Source de vérité unique des sections du Business Plan.
const kBpSections = <BpSectionSpec>[
  BpSectionSpec(
    key: 'executive_summary',
    label: 'Résumé exécutif',
    hint: 'Synthèse du projet : problème, solution, traction, demande.',
    minChars: 120,
    isRequired: true,
  ),
  BpSectionSpec(
    key: 'value_proposition',
    label: 'Proposition de valeur',
    hint: 'Quel problème résous-tu, pour qui, et pourquoi ta solution est unique ?',
    minChars: 80,
    isRequired: true,
  ),
  BpSectionSpec(
    key: 'market',
    label: 'Marché',
    hint: 'TAM / SAM / SOM, tendances, concurrence, personas.',
    minChars: 80,
    isRequired: true,
  ),
  BpSectionSpec(
    key: 'strategy',
    label: 'Stratégie',
    hint: 'Go-to-market, canaux d\'acquisition, pricing, partenariats.',
    minChars: 60,
  ),
  BpSectionSpec(
    key: 'team',
    label: 'Équipe',
    hint: 'Fondateurs, rôles clés, advisors, recrutements prévus.',
  ),
  BpSectionSpec(
    key: 'financials',
    label: 'Finances',
    hint: 'Modèle de revenus, projections 3 ans, burn rate, financement.',
    minChars: 80,
    isRequired: true,
  ),
  BpSectionSpec(
    key: 'risks',
    label: 'Risques',
    hint: 'Risques marché / tech / réglementaire et plans de mitigation.',
  ),
  BpSectionSpec(
    key: 'roadmap',
    label: 'Feuille de route',
    hint: 'Jalons 6 / 12 / 24 mois, livrables, métriques de succès.',
  ),
];

@immutable
class BpEditorState {
  const BpEditorState({
    this.draft = const <String, String>{},
    this.remote = const <String, dynamic>{},
    this.incomingRemote,
    this.status = BpOpStatus.idle,
    this.autosaveEnabled = true,
    this.lastSavedAt,
    this.error,
    this.hydrated = false,
  });

  /// Brouillon local (clés connues uniquement).
  final Map<String, String> draft;

  /// Snapshot serveur complet (préserve les clés inconnues au merge).
  final Map<String, dynamic> remote;

  /// Version distante reçue pendant l'édition → conflit à résoudre.
  final Map<String, dynamic>? incomingRemote;

  final BpOpStatus status;
  final bool autosaveEnabled;
  final DateTime? lastSavedAt;
  final String? error;
  final bool hydrated;

  bool get hasConflict => incomingRemote != null;

  Map<String, String> get remoteDraft => {
        for (final s in kBpSections) s.key: (remote[s.key] ?? '').toString(),
      };

  /// Dirty = différence réelle (les espaces de bordure ne comptent pas).
  bool get isDirty {
    if (!hydrated) return false;
    final r = remoteDraft;
    for (final s in kBpSections) {
      if ((draft[s.key] ?? '').trim() != (r[s.key] ?? '').trim()) return true;
    }
    return false;
  }

  BpSectionFill fillOf(String key) {
    final spec = kBpSections.firstWhere((s) => s.key == key);
    final len = (draft[key] ?? '').trim().length;
    if (len == 0) return BpSectionFill.empty;
    return len < spec.minChars ? BpSectionFill.partial : BpSectionFill.complete;
  }

  int get completedCount => kBpSections
      .where((s) => fillOf(s.key) == BpSectionFill.complete)
      .length;

  double get progress => completedCount / kBpSections.length;

  int get totalWords => draft.values.fold(0, (a, t) => a + countWords(t));

  int get readingMinutes => (totalWords / 200).ceil(); // ~200 mots/min

  static int countWords(String t) {
    final w = t.trim();
    return w.isEmpty ? 0 : w.split(RegExp(r'\s+')).length;
  }

  /// Payload de sauvegarde : merge non destructif + trim.
  Map<String, dynamic> buildPayload() {
    final out = Map<String, dynamic>.from(remote);
    for (final s in kBpSections) {
      out[s.key] = (draft[s.key] ?? '').trim();
    }
    return out;
  }

  static Map<String, String> draftFrom(Map<String, dynamic> sections) => {
        for (final s in kBpSections) s.key: (sections[s.key] ?? '').toString(),
      };

  static const _unset = Object();

  BpEditorState copyWith({
    Map<String, String>? draft,
    Map<String, dynamic>? remote,
    Object? incomingRemote = _unset,
    BpOpStatus? status,
    bool? autosaveEnabled,
    Object? lastSavedAt = _unset,
    Object? error = _unset,
    bool? hydrated,
  }) {
    return BpEditorState(
      draft: draft ?? this.draft,
      remote: remote ?? this.remote,
      incomingRemote: identical(incomingRemote, _unset)
          ? this.incomingRemote
          : incomingRemote as Map<String, dynamic>?,
      status: status ?? this.status,
      autosaveEnabled: autosaveEnabled ?? this.autosaveEnabled,
      lastSavedAt: identical(lastSavedAt, _unset)
          ? this.lastSavedAt
          : lastSavedAt as DateTime?,
      error: identical(error, _unset) ? this.error : error as String?,
      hydrated: hydrated ?? this.hydrated,
    );
  }
}
