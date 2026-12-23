# Arzèka

**Ton salaire, jusqu’au bout du mois.**

Arzèka est une application mobile pour le salarié qui gère son propre salaire. Le jour de la paie, on range l’argent dans des **calebasses** (loyer, marché, transport, famille, tontine, épargne…). Ensuite, chaque matin, l’application donne un seul chiffre : **ce qu’on peut dépenser aujourd’hui** pour tenir jusqu’à la prochaine paie.

Ce n’est ni un logiciel de paie d’entreprise, ni une banque : l’application ne touche jamais à l’argent, elle aide à le compter.

## Télécharger

La version **1.3.2** pour Android 7 et plus : [page de la version](https://github.com/COMPAORE886/Arz-ka/releases/tag/v1.3.2).

- `arzeka-1.3.2-arm64-v8a.apk` pour la plupart des téléphones, `arzeka-1.3.2-armeabi-v7a.apk` pour les plus anciens.
- Android demande d’autoriser l’installation depuis le navigateur : accepte pour ce fichier.
- C’est une préversion : elle n’a pas encore été essayée sur un grand nombre de téléphones.
- Si une version d’avant la 1.3.2 est installée : fais une sauvegarde dedans, désinstalle-la, installe la 1.3.2, puis touche « J’ai une sauvegarde ». L’identifiant et la signature de l’application ont changé pour la première publication.

## Principes

- **Tout reste sur le téléphone**, dans une base chiffrée. Pas de compte, pas de serveur, pas de publicité, et pas de permission Internet. La copie dans le nuage n’existe que si on la choisit ; elle part chiffrée par l’application de l’hébergeur, jamais par Arzèka.
- **Noter une dépense prend quelques secondes** : le bouton « + », le montant, la calebasse.
- **En francs CFA entiers.** Aucun montant n’est un nombre à virgule.
- **Respecte le téléphone** : thèmes clair, sombre et noir profond, grands textes jusqu’à 200 %, animations réduites, lecteur d’écran.

## Ce qu’elle fait

| | |
|---|---|
| **Mon mois** | Le chiffre du jour, l’arc jusqu’à la paie, les charges à payer, la projection, le conseil du moment. Les blocs se rangent à son goût |
| **Calendrier** | Le mois de paie jour par jour, l’argent prévu chaque soir, les jours travaillés, et un carnet qui comprend « vendredi, payer 25 000 F au menuisier » |
| **Dépenses** | De 7 jours à 5 ans : l’anneau que l’on ouvre jusqu’à l’opération, la vitesse, les mois, le prévu et le réel, les jours et les heures. À côté, la liste des opérations et le bilan |
| **Plan** | Conseiller, calebasses, fiches de paie, échéances, objectifs, dettes, tontines, simulations « Et si… » |
| **Sous-points** | À l’intérieur d’une calebasse : 70 000 F d’argent de poche, dont 20 000 F d’essence et 50 000 F de nourriture, chacun avec son reste |
| **Mes mois** | Chaque année en douze cases, chaque mois en détail, les années côte à côte |
| **À la voix** | « Deux mille cinq cents au marché et trois mille d’essence » devient deux lignes à vérifier. Sur Android, l’écoute se fait dans le téléphone |
| **La machine à remonter le mois** | Rejouer un mois passé sans une dépense, ou essayer un coup dur : jusqu’à quel jour tu tiens |
| **Ton année en images** | Quelques pages vraies, et le pagne de l’année tissé de tes jours, à garder en image sans aucun montant |
| **Changer de téléphone** | Tout dans un fichier chiffré ; sur Android, une copie chiffrée automatique dans ton Drive, que l’hébergeur ne peut pas lire |
| **Conseiller** | Une note sur cent en cinq appuis, des conseils qui disent d’où ils viennent, cinq questions. Des règles écrites, pas une intelligence artificielle |
| **Liens** | Chaque chose montre ce à quoi elle est reliée : une calebasse, ses échéances ; une dette, ses paiements ; une note, ce qu’elle cite |
| **Comptes** | Espèces, mobile money, banque, épargne ; transferts avec frais, correction de solde |
| **Sortir ses données** | PDF, Excel, CSV, JSON, sauvegarde chiffrée, copie chiffrée dans le nuage |
| **Faire entrer un relevé** | CSV avec aperçu ligne par ligne et doublons repérés |
| **Protéger** | Code, empreinte ou visage, mode discret, rien dans les applications récentes |

L’exemple d’Awa, inventé, permet de tout visiter sans rien saisir.

## Documents

| Pour | Lire |
|---|---|
| Utiliser Arzèka | [docs/GUIDE.md](docs/GUIDE.md) |
| Savoir où en est le projet | [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md) |
| Comprendre un chiffre | [docs/FINANCIAL_RULES.md](docs/FINANCIAL_RULES.md) |
| Toucher à la base | [docs/DATA_MODEL.md](docs/DATA_MODEL.md) |
| Voir ce qui a été vérifié | [docs/VALIDATION.md](docs/VALIDATION.md) |
| Dessiner un écran | [DESIGN.md](DESIGN.md), [docs/DESIGN_REFERENCES.md](docs/DESIGN_REFERENCES.md) |
| L’idée de départ | [docs/cadrage.md](docs/cadrage.md) |

## Le code

Flutter 3.50 (Dart 3.14). Les dépendances vont toujours du haut vers le bas : un écran connaît le domaine, jamais l’inverse.

```
lib/
  ecrans/      une page par fichier
  composants/  calebasse, ouverture, barre du bas, graphiques, grille du mois, arc de lune, pavés, formulaires
  etat/        EtatApp : les données, le bilan, et toutes les actions qui les changent
  rapports/    PDF, XLSX et CSV, écrits sur le téléphone
  donnees/     base SQLite chiffrée, migrations, coffre du téléphone, fichiers
  securite/    verrou, sauvegarde chiffrée, dérivation des clés
  domaine/     modèles et calculs purs, sans Flutter
  theme/       couleurs et typographie
outils/        icone.py, polices_pdf.py, verifier_rapports.py, verifier_apk.py
```

## Lancer, tester, construire

Sur ce poste, Flutter s’appelle depuis PowerShell :

```powershell
$flutter = "C:\outils\flutter\bin\flutter.bat"
& $flutter pub get
& $flutter analyze
& $flutter test
& $flutter run                                        # téléphone branché ou émulateur
& $flutter build apk --release --split-per-abi        # un APK par type de processeur
python outils\verifier_apk.py build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
& $flutter build web --release --no-web-resources-cdn # pour regarder les écrans, sans base chiffrée
```

`arm64-v8a` convient à presque tous les téléphones vendus depuis 2017 ; `armeabi-v7a`, aux plus anciens.

## Plateformes

- **Android 7 et plus** (API 24), cible API 36.
- **iPhone** : le code est prévu pour iOS, mais il n’a jamais été compilé. Il faut un Mac et un compte Apple Developer (99 USD par an).
- **Web** : pour vérifier les écrans pendant la construction. Les données n’y sont pas chiffrées, ne pas le publier comme application.

## Crédits

Polices Fraunces et Manrope (SIL OFL), effets adaptés de React Bits et réécrits en Dart, chiffrement SQLite3 Multiple Ciphers : tout est détaillé dans [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

© 2026 COMPAORE886. Tous droits réservés.
