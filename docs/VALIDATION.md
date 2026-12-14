# Validation

Ce qui a été vérifié pour la version 1.2.0, comment le refaire, et ce qui ne l'a pas été. Mesures du 11 décembre 2026 sur l'ordinateur de développement (Windows 11).

## Tests automatiques

`flutter analyze` ne signale rien. `flutter test` passe en entier (221 tests) :

| Fichier | Ce qu'il protège |
|---|---|
| `acceptation_test.dart` | Les cas chiffrés de référence : fiche de paie, paiement partiel, transfert avec frais, dépense partagée, dette, tontine, totaux par période |
| `calculs_test.dart` | Part du jour, report, paie en avance ou en retard, cohérence de l'exemple d'Awa |
| `etat_test.dart` | Chaque action et son annulation |
| `depot_test.dart` | Base chiffrée, migrations, reprise des données de la 1.0 et d'une base de la 1.1 |
| `carnet_test.dart` | Lecture d'une phrase, calendrier, soldes passés et prévus, liens, rapprochement |
| `conseiller_test.dart` | Dépenses, note et ses cinq appuis, conseils, cinq questions |
| `securite_test.dart` | Code, attente après les erreurs, sauvegarde chiffrée, mauvais mot de passe, fichier abîmé |
| `recherche_test.dart` | Recherche sans accents, filtres combinés |
| `releve_test.dart` | Relevés CSV : séparateurs, encodages, lignes refusées, doublons |
| `rapports_test.dart` | Écrit les PDF et les classeurs dans `build/rapports/` |
| `contraste_test.dart` | Chaque couple de couleurs dans les trois thèmes |
| `charge_test.dart` | 100 000 opérations |
| `app_test.dart` | Les parcours à l'écran, sur petit écran et en texte à 200 % |
| `parcours_test.dart` | Les parcours de la 1.2 et de la 1.3 : carnet, calendrier, anneau, conseiller, ouverture, sous-points de 70 000 F, « Mes mois », la machine, et aucun montant visible ou lu en mode discret |
| `sous_points_test.dart` | Parts des sous-points, bilan, devinette, filtre, refus |
| `annees_test.dart` | Une année en douze cases, comparaison d'années, un mois et le mois d'avant |
| `dictee_test.dart` | Nombres en lettres, plusieurs lignes par phrase, la feuille au clavier et avec le micro simulé |
| `annee_images_test.dart` | Le récit de l'année, le pagne, l'image gardée (un vrai PNG) |
| `copie_test.dart` | Clé de 64 chiffres, copie relue, récrite seulement après un changement, refus de l'hébergeur, activation à l'écran |

## Sur GitHub

`.github/workflows/verifications.yml` rejoue tout à chaque envoi sur `main` : `flutter analyze`, la suite de tests, puis un APK arm64 construit sous Linux et contrôlé par `outils/verifier_apk.py` (pas d'Internet, permissions attendues, signature, alignement 16 Ko). La clé utilisée là-bas est une clé de développement créée sur place : aucune clé n'est dans le dépôt.

## 100 000 opérations

Cela représente plus de 50 opérations par jour pendant cinq ans. La base pèse 14,9 Mo. Fourchettes sur plusieurs passages :

| Action | Temps mesuré |
|---|---|
| Ouvrir l'application | 1,5 à 4,5 s |
| Calculer le bilan du mois | 24 à 60 ms |
| Noter une dépense | 30 à 77 ms |
| Chercher un mot | 246 à 477 ms |
| Totaux sur cinq ans | 109 à 241 ms |
| Observations | 175 à 348 ms |
| Note du conseiller | 69 à 88 ms |
| Conseils | 430 à 436 ms |
| Un mois du calendrier | 22 à 31 ms |
| Analyse des dépenses sur cinq ans | 1,6 à 1,8 s |
| Chemin de la note | 569 à 714 ms |
| Tout écrire d'un coup (restauration) | 2,9 à 8,6 s |

La première mesure de l'analyse des dépenses donnait 5,3 s : le calcul du jour et du mois se refaisait à chaque ligne. Corrigé.

Un téléphone d'entrée de gamme sera plus lent : ces temps ne sont pas une promesse. Avec quelques milliers d'opérations, le cas normal, la marge est large.

## Contrastes

Règle WCAG 2.2 : 4,5 pour un texte, 3 pour un repère. Le premier passage a trouvé le piment, le néré et le bissap trop pâles ; les trois couleurs ont été foncées. Un contrôle à l'œil a trouvé ensuite le mot « Annuler », illisible sur son bandeau en thème sombre : corrigé, et mesuré depuis par le test. Les couleurs des graphiques sont attachées à un genre, doublées d'une légende, d'une valeur au toucher et d'un tableau : on peut tout lire sans distinguer les couleurs.

## Rapports

`python outils/verifier_rapports.py DOSSIER` ouvre les fichiers produits avec d'autres logiciels qu’Arzèka (openpyxl et PyMuPDF) et rend chaque page de PDF en image. Classeur de l'exemple : 5 feuilles, 832 opérations, aucune formule cachée (un libellé qui commence par `=` reste du texte).

## APK

`python outils/verifier_apk.py CHEMIN` échoue si l'application peut atteindre Internet, si une permission imprévue est arrivée avec une bibliothèque, si Android peut copier les données dans le nuage ou sur un autre téléphone, si l'application est débogable, ou si une bibliothèque n'est pas alignée sur 16 Ko. Les trois APK de la 1.2.0 passent (24 à 27 Mo) ; leurs seules permissions sont l'empreinte et le visage. L'écran de lancement d'Android 12 et plus y est bien de la couleur de l'ouverture.

## Écrans

Parcourus en version web, au format 390 × 844 et 320 × 568, avec l'exemple d'Awa. Pour la 1.2 : clair et sombre au grand format, clair au petit ; le noir profond n'a été revu que par les tests de contraste et de débordement. L'ouverture a été regardée image par image, puis dans l'application.

Ce passage a fait corriger la barre du bas (icône collée au bord de sa pastille), une fleur de santé trop verte, un tableau des mois trop sombre, et le mot « foncé », faux la nuit.

## Ce qui n'a pas été vérifié

- **Aucun essai sur un vrai téléphone**, ni sur émulateur : empreinte et visage, choix d'un fichier, masquage dans les applications récentes, fluidité, batterie, TalkBack.
- **iPhone** : jamais compilé.
- **La dictée** et **la copie chiffrée** : le micro et la fenêtre de documents d'Android sont simulés dans les tests ; leur code Android est compilé dans l'APK mais n'a jamais tourné. La réécriture d'un document dépend de l'application de l'hébergeur : Google Drive l'accepte d'ordinaire, d'autres peuvent refuser (Arzèka le dit alors).
- **Relevés réels** : l'import a été essayé sur des fichiers fabriqués, pas sur un vrai relevé d'une banque ou d'un opérateur du Burkina Faso.
- **Audit de sécurité indépendant** : aucun.
- **Compréhension par de vrais utilisateurs** : personne d'autre n'a encore essayé l'application.
