---
name: arzeka-finance
description: Conçoit, développe, améliore, teste et livre Arzèka, l'application mobile Flutter qui aide un salarié d'Afrique de l'Ouest à faire durer son salaire jusqu'au suivant (salaire, comptes, calebasses, objectifs, dettes, tontines, analyses, rapports, sauvegarde chiffrée, hors connexion). À utiliser pour toute demande de création, de modification, d'audit ou de livraison de cette application.
---

# Arzèka : construire et faire évoluer l'application

Adapté du skill « SALARY ONE — Android Finance Engineering ». Les exigences de fiabilité, de confidentialité et de preuve sont reprises telles quelles ; le produit, la technique et l'univers visuel sont ceux d’Arzèka.

## Ce qui ne se discute pas

1. **Une question d'abord.** À l'ouverture, Arzèka répond à « combien je peux dépenser aujourd'hui pour arriver à la paie ? ». Toute nouvelle fonction se range derrière ce chiffre, jamais devant.
2. **L'argent en francs entiers.** Aucun `double` dans un montant. Les taux sont en points de base (1 % = 100). Un arrondi a une règle écrite dans `docs/FINANCIAL_RULES.md`.
3. **Une opération, un effet connu.** `lib/domaine/regles.dart` dit seul ce qu'une opération fait à la trésorerie, au revenu, à la dépense et aux calebasses. Aucun écran ne refait ce calcul.
4. **Le passé ne bouge pas.** On archive, on ne supprime pas ce qui a servi. Changer un modèle de paie ne touche aucune fiche passée.
5. **Le téléphone, et lui seul.** Pas de compte, de serveur, de publicité, de mesure d'audience, ni de permission INTERNET dans l'application livrée. Une copie peut quitter le téléphone seulement si la personne la choisit, chiffrée avant de partir avec une clé qu'elle seule connaît, et par l'application de son hébergeur. Le micro ne sert qu'à dicter, avec la reconnaissance du téléphone ; le service vocal du système seulement après un avertissement accepté.
6. **Rien ne se perd en silence.** Des données illisibles se signalent et se conservent ; une restauration réussit en entier ou ne change rien.
7. **Dire vrai.** Un test non lancé, un APK non essayé, une fonction absente se disent. `DEVELOPMENT_STATUS.md` fait foi.

## Choix adaptés au projet

| Skill d'origine | Dans Arzèka | Pourquoi |
|---|---|---|
| SALARY ONE, émeraude et or | Arzèka, « la calebasse et le cauri » (`DESIGN.md`) | L'univers plaît à l'utilisateur ; pas de vert dominant |
| Kotlin, Compose, Room, Hilt | Flutter, SQLite chiffré, `ChangeNotifier` | Un seul code Android et iPhone, base déjà écrite |
| Variantes Offline Strict et Connected | Une seule : hors connexion stricte | Rien dans le produit n'a besoin du réseau |
| Android 13 minimum | Android 7 (API 24), cible API 36 | Les téléphones anciens restent courants au Burkina |
| Budgets par catégories | Calebasses, cinq genres, cycle de paie à paie | La méthode que l'utilisateur a validée |
| Multidevise | Franc CFA (XOF) seul, colonne `devise` prête | Aucun besoin exprimé ; pas de total trompeur |

## Avant de coder

- Lire `DEVELOPMENT_STATUS.md`, `DESIGN.md`, `docs/FINANCIAL_RULES.md`, `docs/DATA_MODEL.md`.
- Pour un nouvel écran : consulter `docs/DESIGN_REFERENCES.md`, la compléter avec des pages **réellement ouvertes** (URL, date, licence, ce qu'on en retient). Une page qui refuse l'accès se note comme non lue.
- Pour un effet animé : chercher d'abord (React Bits, Codrops…), vérifier qu'il n'a servi dans aucun autre projet, le créditer dans `THIRD_PARTY_NOTICES.md`.
- Pour une bibliothèque : lire sa documentation à jour, vérifier sa licence et les permissions Android qu'elle ajoute.

## Construire par tranches

Une tranche = domaine + stockage + écran + tests, qui compile et se vérifie seule.

1. Règle dans `lib/domaine/` (fonctions pures), avec ses tests.
2. Colonne ou table dans `lib/donnees/schema.dart` : **nouvelle migration numérotée**, jamais de modification d'une ancienne.
3. Action dans `lib/etat/boucle_etat.dart`.
4. Écran dans `lib/ecrans/`, avec ses états vide, normal et erreur, et le mode discret.
5. Vérifications, puis commit.

## Vérifier

Sur ce poste, Flutter se lance depuis PowerShell :

```powershell
& "C:\outils\flutter\bin\flutter.bat" analyze
& "C:\outils\flutter\bin\flutter.bat" test
& "C:\outils\flutter\bin\flutter.bat" build apk --release --split-per-abi
python outils\verifier_apk.py build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

`verifier_apk.py` lit le manifeste final et échoue si la permission INTERNET ou une permission imprévue apparaît.

Les scénarios d'acceptation sont dans `test/acceptation_test.dart`. Toute règle financière nouvelle y ajoute son cas chiffré. Le test de charge (`test/charge_test.dart`) porte sur 100 000 opérations.

Regarder les écrans pour de vrai : clair, sombre, grand texte (200 %), petit écran (360 dp), lecteur d'écran. Consigner dans `docs/VALIDATION.md` ce qui a été lancé, réussi, échoué ou impossible.

## Écrire dans l'application

- Tutoiement, phrases courtes, mots du quotidien : « il te reste », « tu dois », « on te doit ».
- Une espace insécable (`\u00A0`) devant `? ! : ;` et dans les guillemets : un signe ne reste jamais seul en début de ligne.
- Jamais de reproche. « Le marché dépasse de 3 000 F », pas « tu as trop dépensé ».
- Une prévision annonce sa base : « au rythme des 7 derniers jours ».
- Un pourcentage ne s'affiche que si la base n'est ni nulle ni absente.
- Trésorerie, excédent, épargne et patrimoine sont quatre choses différentes : toujours les nommer par leur nom.

## Interdits

- Bouton sans effet, écran rempli de faux chiffres, exemple mélangé aux vraies données.
- Paiement réel, calcul d'impôt national non vérifié, conseil de placement.
- Montant, code secret ou clé dans un journal, un message d'erreur ou un fichier temporaire.
- Clé de signature ou fichier de secrets dans le dépôt.

## Livrer

`README.md`, `DEVELOPMENT_STATUS.md`, `docs/VALIDATION.md` et le guide `docs/GUIDE.md` à jour, APK vérifié, limites écrites. Les phases futures restent marquées « non commencé ».
