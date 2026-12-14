"""Contrôle un APK livré, sans l'installer : permissions, copies de l'appareil, versions d'Android, signature, alignement 16 Ko.

    python outils/verifier_apk.py build/app/outputs/flutter-apk/app-arm64-v8a-release.apk

Échoue si l'application peut atteindre Internet, ou si une permission imprévue est arrivée avec une bibliothèque.
"""
import os
import re
import subprocess
import sys
from pathlib import Path

# Demander l'empreinte ou le visage (la première est l'ancien nom, pour Android 7 à 9).
ATTENDUES = {"android.permission.USE_FINGERPRINT", "android.permission.USE_BIOMETRIC", "android.permission.RECORD_AUDIO"}


def outils() -> Path:
    sdk = Path(os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk")
    return max((sdk / "build-tools").iterdir(), key=lambda d: [int(n) for n in d.name.split(".") if n.isdigit()])


def outil(nom: str) -> Path:
    """aapt2, zipalign et apksigner, avec l'extension que Windows leur donne (les vérifications GitHub tournent sous Linux)."""
    if os.name != "nt":
        return dossier / nom
    return dossier / (nom + (".bat" if nom == "apksigner" else ".exe"))


def lancer(*commande: object) -> tuple[int, str]:
    r = subprocess.run([str(c) for c in commande], capture_output=True, text=True, encoding="utf-8", errors="replace")
    return r.returncode, r.stdout + r.stderr


apk = Path(sys.argv[1])
dossier = outils()
_, badging = lancer(outil("aapt2"), "dump", "badging", apk)
paquet = re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", badging)
if not paquet:
    sys.exit(f"APK illisible : {badging[:300]}")
nom, code, version = paquet.groups()
minimum = re.search(r"(?:minSdkVersion|sdkVersion):'(\d+)'", badging)[1]
cible = re.search(r"targetSdkVersion:'(\d+)'", badging)[1]
permissions = set(re.findall(r"uses-permission(?:-sdk-23)?: name='([^']+)'", badging))
internes = {p for p in permissions if p.startswith(nom)}  # AndroidX en crée une, que seule l'application peut tenir.
print(f"{nom} {version} ({code}), Android API {minimum} à {cible}, {apk.stat().st_size / 1048576:.1f} Mo")
print("Permissions :", ", ".join(sorted(permissions)) or "aucune")

fautes = []
if "android.permission.INTERNET" in permissions:
    fautes.append("l'application peut atteindre Internet")
if imprevues := permissions - ATTENDUES - internes - {"android.permission.INTERNET"}:
    fautes.append(f"permissions imprévues : {', '.join(sorted(imprevues))}")
if "application-debuggable" in badging:
    fautes.append("l'application est débogable")
_, manifeste = lancer(outil("aapt2"), "dump", "xmltree", apk, "--file", "AndroidManifest.xml")
if not re.search(r":allowBackup\([^)]*\)=false", manifeste):
    fautes.append("Android peut sauvegarder les données dans le nuage")
if ":dataExtractionRules(" not in manifeste:
    fautes.append("un transfert de téléphone à téléphone copierait la base sans sa clé")
erreur, _ = lancer(outil("zipalign"), "-c", "-P", "16", "4", apk)
print("Bibliothèques alignées sur 16 Ko :", "non" if erreur else "oui")
if erreur:
    fautes.append("alignement 16 Ko refusé (exigé par les téléphones récents)")
erreur, signature = lancer(outil("apksigner"), "verify", "--print-certs", apk)
if erreur:
    fautes.append(f"signature refusée : {signature.strip()[:200]}")
elif "Android Debug" in signature:
    print("Signature : clé de développement. À remplacer avant le Play Store.")
else:
    print("Signature :", (re.search(r"certificate DN: (.+)", signature) or [None, "inconnue"])[1])

sys.exit("À CORRIGER : " + " ; ".join(fautes) if fautes else print("APK conforme."))
