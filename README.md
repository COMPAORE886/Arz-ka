# Boucle

**Ton salaire, jusqu’au bout du mois.**

Boucle est une application mobile pour le salarié qui gère son propre salaire. Le jour de la paie, on range l’argent dans des **calebasses** (loyer, marché, transport, famille, tontine, épargne…). Ensuite, chaque matin, l’application donne un seul chiffre : **ce qu’on peut dépenser aujourd’hui** pour tenir jusqu’à la prochaine paie.

Ce n’est pas un logiciel de paie d’entreprise. Ce n’est pas non plus une banque : l’application ne touche jamais à l’argent, elle aide à le compter.

## Principes

- **Les données restent sur le téléphone.** Pas de compte, pas de serveur, pas de publicité, pas de traqueur.
- **Noter une dépense prend moins de trois secondes** : le bouton « + », le montant au pavé, la calebasse d’un geste.
- **Fonctionne hors connexion**, en francs CFA sans centimes.
- **Respecte les réglages du téléphone** : thème clair ou sombre, taille du texte, animations réduites, lecteur d’écran.

## Les écrans

| Écran | Rôle |
|---|---|
| Premier lancement | Salaire net, jour de paie, calebasses proposées (on coche, on ajuste). Ou l’exemple d’Awa pour essayer. |
| Mon mois | Le chiffre du jour, l’arc du mois jusqu’à la paie, le reste du mois, les charges encore à payer, la projection. |
| Calebasses | Chaque calebasse se remplit et se vide ; déplacer de l’argent de l’une à l’autre, modifier, ajouter. |
| Historique | Dépenses et revenus jour par jour ; glisser pour supprimer, avec « Annuler ». |
| La paie | Le montant reçu, puis la répartition avec des curseurs élastiques. Une pluie de cauris salue la paie. |
| Réglages | Prénom, salaire habituel, jour de paie, thème, export des données, tout effacer. |

## Le chiffre du jour

```
part du jour           = (budget quotidien prévu − dépensé avant aujourd’hui) ÷ jours restants jusqu’à la paie (aujourd’hui compris)
à dépenser aujourd’hui = part du jour − dépensé aujourd’hui
```

Seules les calebasses du **quotidien** (marché, transport, crédit, loisirs) entrent dans ce calcul. Les charges fixes, les engagements (famille, tontine), les imprévus et l’épargne sont suivis à part. Si on dépense moins un jour, le reste est réparti sur les jours suivants ; si on dépense plus, la part des jours suivants baisse. Le détail des règles est dans [docs/cadrage.md](docs/cadrage.md).

## Technique

- **Flutter 3.50** (Dart 3.14), Material via le paquet `material_ui`.
- Paquets : `shared_preferences` (stockage local en JSON), `intl` (dates et nombres en français), `flutter_localizations`.
- Polices embarquées : **Fraunces** (titres et montants) et **Manrope** (texte), toutes deux sous licence SIL Open Font License.
- Aucun appel réseau : la version web n’utilise pas non plus de CDN (`--no-web-resources-cdn`).

```
lib/
  domaine/     modèles, calculs du mois, formats (F CFA, dates), données de départ et exemple d’Awa
  donnees/     dépôt : SharedPreferences dans l’application, mémoire dans les tests
  etat/        BoucleEtat (ChangeNotifier) et PorteeBoucle (InheritedNotifier)
  theme/       palette claire et sombre, typographie, thème Material
  composants/  calebasse liquide, arc de la lune, cauri, barre gluante, pavé, curseur élastique, pluie de cauris
  ecrans/      bienvenue, coquille, accueil, saisie, calebasses, historique, paie, réglages
test/          calculs (16 tests) et parcours de l’interface (4 tests)
outils/        icone.py : dessine l’icône (calebasse et cauri) pour Android, iOS et le web
```

L’univers visuel, « la calebasse et le cauri », est décrit dans [DESIGN.md](DESIGN.md).

## Lancer, tester, construire

Sur ce poste, Flutter est installé dans `C:\outils\flutter` et s’appelle depuis PowerShell :

```powershell
C:\outils\flutter\bin\flutter.bat pub get
C:\outils\flutter\bin\flutter.bat analyze
C:\outils\flutter\bin\flutter.bat test
C:\outils\flutter\bin\flutter.bat run                                   # téléphone branché ou émulateur
C:\outils\flutter\bin\flutter.bat build web --no-web-resources-cdn      # version web dans build/web
C:\outils\flutter\bin\flutter.bat build apk --release                   # APK Android
```

## Plateformes

- **Android 7 et plus** (API 24), cible API 36 : pensée pour les téléphones récents (bord à bord, retour prédictif, 120 images par seconde), elle reste utilisable sur les modèles plus anciens encore très répandus.
- **iOS 17 et plus** : la publication demande un compte Apple Developer (99 USD par an).
- **Web** : pour la démonstration et les vérifications.

## Crédits

- Polices Fraunces (Undercase Type) et Manrope (Mikhail Sharanda), SIL Open Font License : fichiers `assets/fonts/OFL-*.txt`.
- Effets adaptés de [React Bits](https://reactbits.dev) (David Haz) : Gooey Nav pour la barre d’onglets, Elastic Slider pour les curseurs de la paie, Glass Surface pour le verre dépoli. Réécrits en Flutter, sans reprise de code.
- Motifs inspirés des calebasses pyrogravées d’Afrique de l’Ouest et du cauri, ancienne monnaie de la région.

© 2026 COMPAORE886. Tous droits réservés.
