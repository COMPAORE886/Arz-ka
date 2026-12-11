"""Ouvre les rapports écrits par « flutter test test/rapports_test.dart » avec de vrais lecteurs.

    python outils/verifier_rapports.py [dossier des images]

Demande openpyxl et pymupdf. Le classeur doit s'ouvrir, garder ses nombres et ne contenir aucune formule ;
chaque page des PDF est rendue en image pour être regardée.
"""
import sys
from pathlib import Path

import fitz
import openpyxl

rapports = Path(__file__).resolve().parent.parent / "build" / "rapports"
images = Path(sys.argv[1]) if len(sys.argv) > 1 else rapports
images.mkdir(parents=True, exist_ok=True)

classeur = openpyxl.load_workbook(rapports / "boucle.xlsx")
for feuille in classeur:
    formules = [c.coordinate for ligne in feuille.iter_rows() for c in ligne if c.data_type == "f"]
    nombres = sum(1 for ligne in feuille.iter_rows() for c in ligne if c.data_type == "n" and c.value is not None)
    print(f"{feuille.title} : {feuille.max_row - 1} lignes, {nombres} nombres, {len(formules)} formule")
    if formules:
        sys.exit(f"Formules inattendues : {formules[:5]}")

for fichier in sorted(rapports.glob("rapport-*.pdf")):
    document = fitz.open(fichier)
    print(f"{fichier.name} : {len(document)} pages, {fichier.stat().st_size // 1024} Ko")
    for i, page in enumerate(document):
        page.get_pixmap(dpi=100).save(images / f"{fichier.stem}-{i + 1}.png")
