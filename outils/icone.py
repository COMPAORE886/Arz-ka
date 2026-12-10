"""Dessine l'icône de Boucle (calebasse de miel et cauri sur fond bissap) et l'écrit
dans toutes les tailles attendues par Android, iOS et le web.

    python outils/icone.py

Nécessite Pillow. Le dessin se fait à 1024 px puis il est réduit, pour des bords nets.
"""
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

RACINE = Path(__file__).resolve().parent.parent
T = 1024

BISSAP = (142, 31, 72)
MIEL = (217, 161, 59)
MIEL_PROFOND = (168, 112, 32)
MIEL_CLAIR = (240, 196, 106)
PYRO = (92, 52, 22)
IVOIRE = (250, 240, 220)
IVOIRE_OMBRE = (214, 196, 166)


def calque():
    return Image.new("RGBA", (T, T), (0, 0, 0, 0))


def masque_ellipse(boite):
    m = Image.new("L", (T, T), 0)
    ImageDraw.Draw(m).ellipse(boite, fill=255)
    return m


def cauri(taille, angle):
    """Un cauri vu de dessous : coque ivoire, fente sombre bordée de dents."""
    l, h = taille, int(taille * 0.7)
    im = Image.new("RGBA", (l + 40, l + 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ox, oy = 20, 20 + (l - h) // 2
    d.ellipse((ox, oy + 10, ox + l, oy + h + 10), fill=IVOIRE_OMBRE)
    d.ellipse((ox, oy, ox + l, oy + h), fill=IVOIRE)
    cy = oy + h / 2
    # Les dents : de courtes crêtes de part et d'autre de la fente, dans la coque.
    for i in range(10):
        t = 0.2 + i * 0.067
        x = ox + l * t
        demi = h * 0.05 * math.sin(math.pi * (t - 0.06) / 0.88)
        for signe in (-1, 1):
            d.line((x, cy + signe * demi, x, cy + signe * (demi + h * 0.13)), fill=IVOIRE_OMBRE, width=max(5, l // 30))
    # La fente : une amande sombre, effilée aux deux bouts.
    haut, bas = [], []
    for k in range(41):
        t = 0.06 + 0.88 * k / 40
        demi = h * 0.05 * math.sin(math.pi * k / 40)
        haut.append((ox + l * t, cy - demi))
        bas.append((ox + l * t, cy + demi))
    d.polygon(haut + bas[::-1], fill=PYRO)
    # Un reflet sur le dos de la coque.
    d.arc((ox + l * 0.12, oy + h * 0.08, ox + l * 0.88, oy + h * 0.9), 205, 250, fill=(255, 251, 242), width=max(6, l // 28))
    return im.rotate(angle, resample=Image.BICUBIC, expand=True)


def premier_plan(echelle=1.0):
    """La calebasse et le cauri, sans fond, centrés et mis à l'échelle."""
    im = calque()
    d = ImageDraw.Draw(im)
    g, dr, haut_bord = 232, 792, 450
    # Le corps de la calebasse : moitié basse d'une ellipse.
    corps = (g, haut_bord - 300, dr, haut_bord + 320)
    d.pieslice(corps, 0, 180, fill=MIEL)
    # Pyrogravure : frise en zigzag et rang de points, gardés dans le corps.
    motif = calque()
    dm = ImageDraw.Draw(motif)
    y, pas = 560, 52
    pts = [(x, y + (0 if (i % 2) else 34)) for i, x in enumerate(range(g - 20, dr + 40, pas))]
    dm.line(pts, fill=PYRO, width=16, joint="curve")
    for x in range(g + 60, dr - 40, 70):
        dm.ellipse((x - 11, 652 - 11, x + 11, 652 + 11), fill=PYRO)
    for x in (392, 512, 632):
        dm.polygon([(x, 700), (x + 26, 726), (x, 752), (x - 26, 726)], outline=PYRO, width=10)
    masque = Image.new("L", (T, T), 0)
    ImageDraw.Draw(masque).pieslice(corps, 0, 180, fill=255)
    motif.putalpha(ImageChops.multiply(motif.getchannel("A"), masque))
    im.alpha_composite(motif)
    # Le bord et le miel à l'intérieur.
    d.ellipse((g, haut_bord - 62, dr, haut_bord + 62), fill=MIEL_PROFOND)
    d.ellipse((g + 26, haut_bord - 44, dr - 26, haut_bord + 44), fill=MIEL_CLAIR)
    d.arc((g + 70, haut_bord - 30, dr - 160, haut_bord + 20), 200, 300, fill=IVOIRE, width=10)
    # Le cauri posé au-dessus.
    c = cauri(300, 24)
    im.alpha_composite(c, (int(512 - c.width / 2 + 40), int(haut_bord - 70 - c.height * 0.72)))
    if echelle != 1.0:
        n = int(T * echelle)
        petit = im.resize((n, n), Image.LANCZOS)
        im = calque()
        im.alpha_composite(petit, ((T - n) // 2, (T - n) // 2 + int(T * 0.02)))
    return im


def icone_pleine(echelle, rond=False):
    fond = Image.new("RGBA", (T, T), BISSAP + (255,))
    fond.alpha_composite(premier_plan(echelle))
    if rond:
        fond.putalpha(masque_ellipse((0, 0, T - 1, T - 1)))
    return fond


def ecrire(im, chemin, taille, opaque=False):
    chemin.parent.mkdir(parents=True, exist_ok=True)
    sortie = im.resize((taille, taille), Image.LANCZOS)
    if opaque:
        sortie = sortie.convert("RGB")
    sortie.save(chemin, optimize=True)


def main():
    res = RACINE / "android/app/src/main/res"
    pleine = icone_pleine(0.86)
    ronde = icone_pleine(0.80, rond=True)
    avant = premier_plan(0.62)  # zone sûre des icônes adaptatives : les deux tiers du centre
    blanc = Image.new("RGBA", (T, T), (255, 255, 255, 255))
    blanc.putalpha(avant.getchannel("A"))
    for dossier, base in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        ecrire(pleine, res / f"mipmap-{dossier}/ic_launcher.png", base)
        ecrire(ronde, res / f"mipmap-{dossier}/ic_launcher_round.png", base)
        ecrire(avant, res / f"mipmap-{dossier}/ic_launcher_foreground.png", int(base * 2.25))
        ecrire(blanc, res / f"mipmap-{dossier}/ic_launcher_monochrome.png", int(base * 2.25))
    adaptatif = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
        '</adaptive-icon>\n'
    )
    (res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    for nom in ("ic_launcher", "ic_launcher_round"):
        (res / f"mipmap-anydpi-v26/{nom}.xml").write_text(adaptatif, encoding="utf-8")
    (res / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#8E1F48</color>\n</resources>\n',
        encoding="utf-8",
    )

    # iOS : icônes opaques, sans coins arrondis (le système les arrondit).
    jeu = RACINE / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for image in json.loads((jeu / "Contents.json").read_text(encoding="utf-8"))["images"]:
        cote = float(image["size"].split("x")[0]) * int(image["scale"][0])
        ecrire(pleine, jeu / image["filename"], int(math.ceil(cote)), opaque=True)

    # Web : icônes de l'application installée et favicon.
    web = RACINE / "web"
    ecrire(pleine, web / "icons/Icon-192.png", 192)
    ecrire(pleine, web / "icons/Icon-512.png", 512)
    masquable = icone_pleine(0.66)
    ecrire(masquable, web / "icons/Icon-maskable-192.png", 192)
    ecrire(masquable, web / "icons/Icon-maskable-512.png", 512)
    ecrire(icone_pleine(0.98), web / "favicon.png", 64)
    pleine.save(RACINE / "docs/icone.png")


if __name__ == "__main__":
    main()
