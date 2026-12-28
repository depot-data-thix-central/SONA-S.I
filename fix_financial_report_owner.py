from pathlib import Path
import shutil

path = Path(
    "lib/presentation/thix_ia/go_to_market/finance/pages/"
    "gtm_financial_report_form_page.dart"
)

if not path.exists():
    raise SystemExit("ERREUR : fichier introuvable.")

content = path.read_text()

old = """    final report = GtmFinancialReportModel(
      id: widget.report?.id,
      shopId: shopId,
      ownerId: widget.report?.ownerId ?? Supabase.instance.client.auth.currentUser?.id,
"""

new = """    final currentUserId =
        Supabase.instance.client.auth.currentUser?.id;

    final ownerId = widget.report?.ownerId ?? currentUserId;

    if (ownerId == null || ownerId.trim().isEmpty) {
      _showError(gs(
        context,
        'Session utilisateur invalide. Reconnectez-vous avant de continuer.',
        'Invalid user session. Please sign in again.',
        'Kipindi cha mtumiaji si sahihi. Tafadhali ingia tena.',
      ));
      return;
    }

    final report = GtmFinancialReportModel(
      id: widget.report?.id,
      shopId: shopId,
      ownerId: ownerId,
"""

if content.count(old) != 1:
    raise SystemExit(
        "ERREUR : bloc attendu absent ou présent plusieurs fois. "
        "Aucune modification effectuée."
    )

backup = Path(str(path) + ".bak")
shutil.copy2(path, backup)

content = content.replace(old, new, 1)

old_creator = (
    "createdBy: widget.report?.createdBy "
    "?? Supabase.instance.client.auth.currentUser?.id,"
)
new_creator = "createdBy: widget.report?.createdBy ?? ownerId,"

if content.count(old_creator) != 1:
    shutil.copy2(backup, path)
    raise SystemExit(
        "ERREUR : expression createdBy inattendue. "
        "Fichier restauré depuis la sauvegarde."
    )

content = content.replace(old_creator, new_creator, 1)
path.write_text(content)

print("CORRECTION APPLIQUÉE.")
print(f"Sauvegarde : {backup}")
print("ownerId est maintenant vérifié avant la création du rapport.")
print("createdBy conserve le créateur initial ou utilise le propriétaire.")
