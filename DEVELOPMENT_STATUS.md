# État du projet

Version **1.2.0**, mise à jour le 11 décembre 2026. Ce fichier fait foi : ce qui n’y est pas marqué « fait » ne l’est pas.

## Fait et vérifié par des tests

| Domaine | Détail |
|---|---|
| Chiffre du jour et mois de paie à paie | Report du reste, paie en avance ou en retard, complément de salaire |
| Comptes | Espèces, banque, mobile money, épargne ; transferts avec frais ; correction de solde ; archivage |
| Opérations | Sept types, dépense partagée, remboursement, reçus joints, annulation, recherche, filtres |
| Calendrier (1.2) | Mois de paie et mois civil, argent de chaque soir passé et prévu, jours travaillés, valeur d’une journée |
| Carnet (1.2) | Cinq genres de notes, lecture de la date, de la somme et des noms dans la phrase, liens, rapprochement avec une opération |
| Dépenses (1.2) | Anneau à trois niveaux, vitesse, changements, mois empilés, tableau des mois, prévu et dépensé, jours et heures, petites dépenses, ce qui revient, étiquettes |
| Conseiller (1.2) | Note en cinq appuis et son chemin, seize familles de conseils, cinq questions |
| Liens (1.2) | Calebasses, comptes, dettes, tontines, objectifs, échéances, fiches et opérations se renvoient les uns aux autres |
| Fiches de paie | Gains et retenues en montant ou en pourcentage, modèle par employeur, écart avec le bulletin |
| Échéances | Rythmes de la semaine à l’année, confirmation, retard, saut d’une date |
| Dettes et prêts | Échéancier avec intérêts, mensualité calculée, remboursement partiel |
| Tontines | Tours, cagnotte, position, cercle commencé avant Boucle |
| Objectifs | Argent réservé, effort mensuel, date estimée |
| Simulations | Six exemples de départ, jusqu’à trois ans |
| Analyses | Neuf durées et le mois de paie, comparaison à durée égale, observations avec leur base |
| Rapports | PDF, XLSX, CSV, JSON |
| Import | Relevé CSV : aperçu, doublons, lignes refusées expliquées, annulation |
| Sécurité | Base chiffrée, code, biométrie, attente après cinq erreurs, écran masqué, mode discret |
| Sauvegarde | Fichier chiffré, restauration complète ou sans effet, rappel mensuel dans l’application |
| Sous-points de calebasse (1.3) | Répartition par tranches de 500 F avec reliquat au plus gros, dépense précisée ou laissée « sans précision », sous-point deviné d'une note ou d'une habitude, anneau des dépenses à trois niveaux, filtre et rapports, sous-point archivé quand il a servi |
| Reprise des versions 1.0 et 1.1 | Automatique au premier lancement |
| Affichage | Ouverture animée, trois thèmes, petits écrans, texte jusqu’à 200 % |

## Jamais essayé sur un vrai téléphone

L’APK est construit et contrôlé, mais aucun appareil n’était branché. Restent à vérifier en main : l’empreinte ou le visage, l’enregistrement d’un fichier, le masquage dans les applications récentes, la fluidité, la reprise des données de la 1.0, TalkBack.

## Corrigé en 1.2

- Depuis le bilan, la liste des opérations s’ouvrait sans titre ni bouton de retour. Elle a maintenant les deux, et un test le garde.

## Non commencé

| Fonction | Ce qu’elle demande |
|---|---|
| Rappels par notification | La permission de notifier et des alarmes exactes, à essayer sur plusieurs marques de téléphones |
| Widget d’écran d’accueil | Un module natif par plateforme, et une règle pour ne pas montrer un montant sur un écran verrouillé |
| Lecture des SMS d’Orange Money et de Moov Money | Une permission très surveillée par Google Play |
| Plusieurs devises | Aucun besoin exprimé ; la colonne `devise` existe |
| Mooré et dioula | Des traductions relues par des locuteurs |
| Jours fériés | Une liste officielle par année, vérifiée à la source |
| Journal des modifications | Qui a changé quoi et quand |
| Mode connecté, partage à deux, intelligence artificielle à distance | Contraires au principe « tout reste sur le téléphone » : à rediscuter avant tout code |

## Avant une publication

- [ ] Essai sur au moins deux téléphones, dont un ancien.
- [ ] Clé de signature créée et gardée par le propriétaire, **hors du dépôt**. Aujourd’hui, l’APK est signé avec la clé de développement : le Play Store le refuserait, et une application déjà installée ne pourrait pas être mise à jour avec une autre clé.
- [ ] Compte Google Play (25 USD, une fois), politique de confidentialité, captures.
- [ ] Pour iPhone : un Mac et un compte Apple Developer.

## Reprendre le travail

Lire `.claude/skills/boucle-finance/SKILL.md`, puis les documents cités par le `README.md`. Le travail avance par tranches qui se vérifient seules : une règle, sa table, son écran, ses tests.
