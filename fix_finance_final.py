from pathlib import Path
import re
import sys

BASE = Path("lib/presentation/thix_ia/go_to_market/finance")

def edit(relative, operations):
    path = BASE / relative

    if not path.exists():
        print(f"FICHIER INTROUVABLE : {path}")
        sys.exit(1)

    content = path.read_text(encoding="utf-8")

    for pattern, replacement, label in operations:
        updated, count = re.subn(
            pattern, replacement, content,
            count=1, flags=re.MULTILINE
        )

        if count != 1:
            print(f"ARRÊT : {label} ({count} occurrence)")
            sys.exit(1)

        content = updated
        print("OK :", label)

    path.write_text(content, encoding="utf-8")

# --------------------------------------------------
# 1. Création du rapport : fournir le vrai ownerId
# --------------------------------------------------

edit(
    "pages/gtm_financial_reports_page.dart",
    [
        (
            r"(final report = GtmFinancialReportModel\(\s*\n"
            r"\s*shopId:\s*widget\.shopId,\s*\n)",
            r"\1      ownerId: gtmDb.auth.currentUser!.id,\n",
            "Ajout du véritable ownerId",
        ),
        (
            r"(archive\(\s*\n"
            r"\s*reportId:\s*report\.id!,\s*\n)"
            r"\s*shopId:\s*report\.shopId,\s*\n",
            r"\1",
            "Suppression du shopId supplémentaire dans archive",
        ),
        (
            r"(deleteDraft\(\s*\n"
            r"\s*reportId:\s*report\.id!,\s*\n)"
            r"\s*shopId:\s*report\.shopId,\s*\n",
            r"\1",
            "Suppression du shopId supplémentaire dans deleteDraft",
        ),
    ]
)

# --------------------------------------------------
# 2. Page détail des rapports : appels nommés
# --------------------------------------------------

edit(
    "pages/gtm_financial_report_detail_page.dart",
    [
        (
            r"\.archive\(\s*report\.id!\s*\)",
            ".archive(reportId: report.id!)",
            "Appel archive avec reportId nommé",
        ),
        (
            r"\.deleteDraft\(\s*report\.id!\s*\)",
            ".deleteDraft(reportId: report.id!)",
            "Appel deleteDraft avec reportId nommé",
        ),
    ]
)

# --------------------------------------------------
# 3. Page détail des budgets : retirer shopId
#    de l'appel deleteDraft si présent.
# --------------------------------------------------

budget_detail = BASE / "pages/gtm_budget_detail_page.dart"

if not budget_detail.exists():
    print("FICHIER BUDGET DETAIL INTROUVABLE")
    sys.exit(1)

content = budget_detail.read_text(encoding="utf-8")

pattern = (
    r"(deleteDraft\(\s*\n"
    r"(?:[^)]*?)budgetId:\s*[^,\n]+,\s*\n)"
    r"\s*shopId:\s*[^,\n]+,\s*\n"
)

updated, count = re.subn(
    pattern, r"\1", content, count=1, flags=re.MULTILINE
)

if count:
    content = updated
    budget_detail.write_text(content, encoding="utf-8")
    print("OK : shopId supplémentaire retiré de deleteDraft budget")
else:
    print("INFO : aucun shopId supplémentaire détecté dans deleteDraft budget")

print("\nCORRECTIONS TERMINÉES.")
print("Aucune valeur fictive n'a été ajoutée.")
