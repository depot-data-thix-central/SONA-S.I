from pathlib import Path
import re
import sys

ROOT = Path("lib/presentation/thix_ia/go_to_market/finance")

def patch(path, changes):
    p = Path(path)
    if not p.exists():
        print(f"FICHIER INTROUVABLE : {p}")
        sys.exit(1)

    content = p.read_text(encoding="utf-8")

    for pattern, replacement, label in changes:
        content, count = re.subn(
            pattern, replacement, content,
            count=1, flags=re.MULTILINE
        )
        if count != 1:
            print(f"ARRÊT : {label} — {count} occurrence(s).")
            sys.exit(1)
        print("OK :", label)

    p.write_text(content, encoding="utf-8")

# 1. Modèle des rapports
model_path = ROOT / "models/gtm_financial_report_model.dart"
model = model_path.read_text(encoding="utf-8")

if not re.search(r"final\s+int\?\s+fileSize\s*;", model):
    model = re.sub(
        r"(final\s+String\s+ownerId\s*;)",
        r"\1\n  final int? fileSize;",
        model,
        count=1
    )
    if not re.search(r"final\s+int\?\s+fileSize\s*;", model):
        print("ERREUR : impossible d'ajouter fileSize.")
        sys.exit(1)
    model_path.write_text(model, encoding="utf-8")
    print("OK : champ fileSize")
else:
    print("OK : fileSize déjà déclaré")

# 2. Provider des rapports
patch(
    ROOT / "providers/gtm_financial_report_providers.dart",
    [
        (
            r"Future<GtmFinancialReportModel>\s+archive\s*\(\s*String\s+reportId\s*\)\s*async\s*\{",
            "Future<GtmFinancialReportModel> archive({required String reportId}) async {",
            "archive avec reportId nommé",
        ),
        (
            r"Future<void>\s+deleteDraft\s*\(\s*\[\s*dynamic\s+reportId\s*,\s*dynamic\s+shopId\s*\]\s*\)\s*async\s*\{",
            "Future<void> deleteDraft({required String reportId}) async {",
            "deleteDraft rapport avec reportId nommé",
        ),
    ]
)

# 3. Provider des budgets
patch(
    ROOT / "providers/gtm_budget_providers.dart",
    [
        (
            r"Future<void>\s+deleteDraft\s*\(\s*\[\s*dynamic\s+budgetId\s*,\s*dynamic\s+shopId\s*\]\s*\)\s*async\s*\{",
            "Future<void> deleteDraft({required String budgetId}) async {",
            "deleteDraft budget avec budgetId nommé",
        ),
    ]
)

# 4. Import Supabase : chercher le vrai formulaire
forms = list(ROOT.rglob("gtm_financial_report_form_page.dart"))

if forms:
    form_path = forms[0]
    form = form_path.read_text(encoding="utf-8")
    imp = "import 'package:supabase_flutter/supabase_flutter.dart';"

    if imp not in form:
        lines = form.splitlines()
        index = 1 if lines and lines[0].startswith("//") else 0
        lines.insert(index, imp)
        form_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print("OK : import Supabase")
    else:
        print("OK : import Supabase déjà présent")
else:
    print("ATTENTION : formulaire Supabase introuvable.")

print("\nPATCH TERMINÉ.")
print("ownerId reste obligatoire : aucune fausse valeur n'a été ajoutée.")
