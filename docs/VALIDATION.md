# Validation

Ce qui a été vérifié pour la version 1.1.0, comment le refaire, et ce qui ne l'a pas été. Mesures du 11 décembre 2026 sur l'ordinateur de développement (Windows 11).

## Tests automatiques

`flutter analyze` ne signale rien. `flutter test` passe en entier :

| Fichier | Ce qu'il protège |
|---|---|
| `acceptation_test.dart` | Les cas chiffrés de référence : fiche de paie, paiement partiel, transfert avec frais, dépense partagée, dette, tontine, totaux par période |
| `calculs_test.dart` | Part du jour, report, paie en avance ou en retard, cohérence de l'exemple d'Awa |
| `etat_test.dart` | Chaque action et son annulation |
| `depot_test.dart` | Base chiffrée, migrations, reprise des données de la 1.0 |
| `securite_test.dart` | Code, attente après les erreurs, sauvegarde chiffrée, mauvais mot de passe, fichier abîmé |
| `recherche_test.dart` | Recherche sans accents, filtres combinés |
| `releve_test.dart` | Relevés CSV : séparateurs, encodages, lignes refusées, doublons |
| `rapports_test.dart` | Écrit les PDF et les classeurs dans `build/rapports/` |
| `contraste_test.dart` | Chaque couple de couleurs dans les trois thèmes |
| `charge_test.dart` | 100 000 opérations |
| `app_test.dart` | Les parcours à l'écran, sur petit écran et en texte à 200 % |

## 100 000 opérations

Cela représente plus de 50 opérations par jour pendant cinq ans. La base pèse 14,8 Mo. Fourchettes sur plusieurs passages :

| Action | Temps mesuré |
|---|---|
| Ouvrir l'application | 1,5 à 3,1 s |
| Calculer le bilan du mois | 24 à 60 ms |
| Noter une dépense | 30 à 77 ms |
| Chercher un mot | 259 à 477 ms |
| Totaux sur cinq ans | 109 à 201 ms |
| Observations | 175 à 266 ms |
| Tout écrire d'un coup (restauration) | 2,9 à 7,5 s |

Un téléphone d'entrée de gamme sera plus lent : ces temps ne sont pas une promesse. Avec quelques milliers d'opérations, le cas normal, la marge est large.

## Contrastes

Règle WCAG 2.2 : 4,5 pour un texte, 3 pour un repère. Le premier passage a trouvé le piment, le néré et le bissap trop pâles ; les trois couleurs ont été foncées. Un contrôle à l'œil a trouvé ensuite le mot « Annuler », illisible sur son bandeau en thème sombre : corrigé, et mesuré depuis par le test. Les couleurs des graphiques sont attachées à un genre, doublées d'une légende, d'une valeur au toucher et d'un tableau : on peut tout lire sans distinguer les couleurs.

## Rapports

`python outils/verifier_rapports.py DOSSIER` ouvre les fichiers produits avec d'autres logiciels que Boucle (openpyxl et PyMuPDF) et rend chaque page de PDF en image. Classeur de l'exemple : 5 feuilles, 832 opérations, aucune formule cachée (un libellé qui commence par `=` reste du texte).

## APK

`python outils/verifier_apk.py CHEMIN` échoue si l'application peut atteindre Internet, si une permission imprévue est arrivée avec une bibliothèque, si Android peut copier les données dans le nuage ou sur un autre téléphone, si l'application est débogable, ou si une bibliothèque n'est pas alignée sur 16 Ko.

## Écrans

Parcourus en version web, au format 390 × 844 et 320 × 568, en clair, sombre et noir profond, avec l'exemple d'Awa.

## Ce qui n'a pas été vérifié

- **Aucun essai sur un vrai téléphone**, ni sur émulateur : empreinte et visage, choix d'un fichier, masquage dans les applications récentes, fluidité, batterie, TalkBack.
- **iPhone** : jamais compilé.
- **Relevés réels** : l'import a été essayé sur des fichiers fabriqués, pas sur un vrai relevé d'une banque ou d'un opérateur du Burkina Faso.
- **Audit de sécurité indépendant** : aucun.
- **Compréhension par de vrais utilisateurs** : personne d'autre n'a encore essayé l'application.
