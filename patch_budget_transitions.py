from pathlib import Path
import shutil

root = Path.cwd()

provider = root / "lib/presentation/thix_ia/go_to_market/finance/providers/gtm_budget_providers.dart"
repository = root / "lib/presentation/thix_ia/go_to_market/finance/repositories/gtm_budget_repository.dart"

old_stubs = """  Future<void> delete({dynamic budgetId, dynamic shopId}) async {}
  Future<void> activate({dynamic budgetId, dynamic shopId}) async {}
  Future<void> complete({dynamic budgetId, dynamic shopId}) async {}
  Future<void> archive({dynamic budgetId, dynamic shopId}) async {}
  Future<void> reopen({dynamic budgetId, dynamic shopId}) async {}
"""

new_stubs = """  Future<void> _transition({
    required String budgetId,
    required bool Function(GtmBudgetModel) canTransition,
    required String status,
    required String actionLabel,
  }) async {
    final budget = await ref.read(gtmBudgetDetailProvider(budgetId).future);

    if (budget == null) {
      throw StateError('Budget introuvable ou inaccessible.');
    }

    if (!canTransition(budget)) {
      throw StateError('Transition impossible : $actionLabel.');
    }

    await changeStatus(budgetId: budgetId, status: status);
  }

  Future<void> delete({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await deleteDraft(budgetId: budgetId.toString());
  }

  Future<void> activate({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canActivate,
      status: 'active',
      actionLabel: 'activation',
    );
  }

  Future<void> complete({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canComplete,
      status: 'completed',
      actionLabel: 'clôture',
    );
  }

  Future<void> archive({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canArchive,
      status: 'archived',
      actionLabel: 'archivage',
    );
  }

  Future<void> reopen({dynamic budgetId, dynamic shopId}) async {
    if (budgetId == null) {
      throw ArgumentError('Identifiant du budget manquant.');
    }
    await _transition(
      budgetId: budgetId.toString(),
      canTransition: (budget) => budget.canReopen,
      status: 'active',
      actionLabel: 'réactivation',
    );
  }
"""

old_update = """      final row = await _db
          .from(table)
          .update({'status': status})
          .eq('shop_id', shopId)
          .eq('id', budgetId)
          .select()
          .single();
"""

new_update = """      final now = DateTime.now().toUtc().toIso8601String();
      final Map<String, dynamic> payload;

      switch (status) {
        case 'active':
          payload = {
            'status': 'active',
            'archived_at': null,
            'updated_at': now,
          };
          break;
        case 'completed':
          payload = {
            'status': 'completed',
            'completed_at': now,
            'updated_at': now,
          };
          break;
        case 'archived':
          payload = {
            'status': 'archived',
            'archived_at': now,
            'updated_at': now,
          };
          break;
        default:
          throw ArgumentError(
            'Transition de statut non prise en charge : $status',
          );
      }

      final row = await _db
          .from(table)
          .update(payload)
          .eq('shop_id', shopId)
          .eq('id', budgetId)
          .select()
          .single();
"""

# Vérifier tous les fichiers et blocs avant toute modification.
if not provider.is_file() or not repository.is_file():
    raise SystemExit("ERREUR : fichier introuvable. Vérifie le dossier du projet.")

p_text = provider.read_text()
r_text = repository.read_text()

if old_stubs not in p_text:
    raise SystemExit("ERREUR : bloc des méthodes vides introuvable. Aucun fichier modifié.")

if old_update not in r_text:
    raise SystemExit("ERREUR : bloc update du repository introuvable. Aucun fichier modifié.")

# Sauvegardes
shutil.copy2(provider, str(provider) + ".bak")
shutil.copy2(repository, str(repository) + ".bak")

# Modifications
provider.write_text(p_text.replace(old_stubs, new_stubs, 1))
repository.write_text(r_text.replace(old_update, new_update, 1))

print("PATCH APPLIQUÉ AVEC SUCCÈS")
print("1. Activation, clôture, archivage et réactivation implémentés.")
print("2. Vérification des transitions autorisées.")
print("3. Dates completed_at et archived_at enregistrées.")
print("4. Listes et détail actualisés via changeStatus.")
print("Sauvegardes .bak créées pour les deux fichiers.")
