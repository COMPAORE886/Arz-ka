"""Fabrique les polices des rapports PDF : le paquet pdf ne sait pas lire une police variable.

Usage : python outils/polices_pdf.py   (demande fontTools)
"""
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

DOSSIER = Path(__file__).parent.parent / 'assets' / 'fonts'
# Latin de base, accents français, guillemets, tirets, apostrophe, euro et moins typographiques.
SIGNES = [*range(0x20, 0x7F), *range(0xA0, 0x180), 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x20AC, 0x2212, 0x2022]

for source, sortie, axes in [
    ('Manrope.ttf', 'pdf-texte.ttf', {'wght': 500}),
    ('Manrope.ttf', 'pdf-gras.ttf', {'wght': 750}),
    ('Fraunces.ttf', 'pdf-chiffres.ttf', {'wght': 600, 'SOFT': 100, 'WONK': 0, 'opsz': 36}),
]:
    police = TTFont(DOSSIER / source)
    connus = {a.axisTag for a in police['fvar'].axes}
    fixe = instancer.instantiateVariableFont(police, {k: v for k, v in axes.items() if k in connus})
    tri = subset.Subsetter(subset.Options(layout_features=['kern', 'liga'], name_IDs=['*'], notdef_outline=True))
    tri.populate(unicodes=SIGNES)
    tri.subset(fixe)
    fixe.save(DOSSIER / sortie)
    print(sortie, (DOSSIER / sortie).stat().st_size, 'octets')
