# Arzèka : cadrage

> Document de départ, écrit avant la version 1.0. L'état réel du projet est dans [DEVELOPMENT_STATUS.md](../DEVELOPMENT_STATUS.md), les règles de calcul en vigueur dans [FINANCIAL_RULES.md](FINANCIAL_RULES.md).

**Arzèka** est une application mobile qui aide un salarié à faire durer son salaire jusqu'au suivant. Son nom vient du mooré : *arzèka*, la prospérité, la richesse. Elle s'est d'abord appelée Boucle (« boucler le mois »).

Elle répond d'abord à une seule question, en un chiffre, dès l'ouverture : **« Combien je peux dépenser aujourd'hui pour arriver au prochain salaire ? »**

## Principes

- **Tout reste sur le téléphone.** Pas de compte, pas de serveur, pas de publicité. Les chiffres d'un salaire ne regardent que son propriétaire.
- **Une dépense se note en moins de trois secondes** : le montant, un geste pour la calebasse, c'est enregistré.
- **Hors connexion**, toujours.
- **Verrouillage** par code ou par empreinte, au choix.
- **En francs CFA (XOF)**, sans centimes. Les montants s'affichent comme on les dit : 185 000 F.

## Pour qui

Le salarié burkinabè payé au mois, dans le public ou le privé. Exemple fictif : **Awa, 29 ans, assistante comptable à Ouagadougou**. Elle touche 185 000 F nets le 28 du mois. Elle paie un loyer de 45 000 F, de l'essence pour sa moto et le crédit de son téléphone. Elle aide sa mère, cotise 10 000 F par mois à une tontine, et il y a les cérémonies (baptêmes, mariages, funérailles) qu'on ne prévoit pas.

## La méthode

On s'inspire de deux méthodes éprouvées :

- **Les enveloppes, ici des calebasses** (méthode de YNAB, Envy, Spend Control). Le jour de la paie, chaque franc reçoit une destination : loyer, marché, transport, famille, tontine, épargne…
- **Le chiffre unique du jour** (SafeToSpend, Weekly, DASPR) : ce qui reste pour le quotidien, divisé par le nombre de jours jusqu'à la prochaine paie.

Règles de calcul :

- **Reste du mois** = salaire + autres revenus − dépenses du mois.
- **Charges réservées** : les dépenses fixes pas encore payées (loyer, électricité, tontine) sont mises de côté et ne comptent pas dans le chiffre du jour.
- **À dépenser aujourd'hui** = (reste des calebasses du quotidien) ÷ (jours restants jusqu'à la paie, aujourd'hui compris). Il se recalcule après chaque dépense.
- **Projection** : au rythme des sept derniers jours, Arzèka annonce le jour où l'argent manquerait, ou ce qui restera le jour de paie.

## Les calebasses proposées

Elles sont modifiables et peuvent être retirées. Les montants proposés valent pour un salaire de 185 000 F.

| Calebasse | Genre | Proposé |
|---|---|---|
| Loyer | Charge fixe | 45 000 |
| Électricité et eau | Charge fixe | 12 000 |
| Marché et repas | Quotidien | 45 000 |
| Transport (essence, taxi) | Quotidien | 20 000 |
| Crédit et internet | Quotidien | 8 000 |
| Famille | Engagement | 15 000 |
| Tontine | Engagement | 10 000 |
| Santé | Imprévu | 5 000 |
| Cérémonies | Imprévu | 5 000 |
| Épargne | Épargne | 15 000 |
| Loisirs | Quotidien | 5 000 |

## Ce que fait la première version

1. **Bienvenue** en trois écrans : le salaire net, le jour de paie, les calebasses (proposées, ajustables).
2. **Mon mois** : le chiffre du jour, l'arc des jours jusqu'à la paie, le reste du mois, la projection, les calebasses qui s'épuisent.
3. **Noter une dépense** : un pavé numérique propre à l'application, le choix de la calebasse, une note facultative.
4. **Jour de paie** : déclarer le salaire reçu (et une prime, un revenu d'à côté), puis le répartir dans les calebasses.
5. **Calebasses** : prévu, dépensé, reste ; on peut déplacer de l'argent d'une calebasse à l'autre.
6. **Historique** : les dépenses jour par jour, la recherche, le bilan de chaque mois.
7. **Tontine et dettes** : les cotisations et la date de son tour ; ce que je dois et ce qu'on me doit, avec les échéances.
8. **Réglages** : salaire habituel, jour de paie, thème clair ou sombre, verrouillage, export et effacement des données.

## Plateformes

- **Flutter 3.50** (stable du 4 décembre 2026), un seul code pour Android et iPhone. Le moteur Impeller affiche jusqu'à 120 images par seconde.
- **Android 7 et plus** (API 24, cible API 36) : affichage bord à bord, retour prédictif et vibrations au toucher sur les téléphones récents, sans exclure les modèles plus anciens encore très répandus au Burkina.
- **iOS 17 et plus**. Pour l'installer sur un iPhone, il faudra un compte Apple Developer (99 USD par an) et une compilation sur un Mac ou dans le cloud.
- Une version web de développement sert uniquement à vérifier les écrans pendant la construction.

## Hors de la première version

- Widget d'écran d'accueil (« Aujourd'hui : 3 450 F »).
- Lecture des SMS d'Orange Money et de Moov Money pour noter les dépenses toutes seules.
- Rappels avant les échéances.
- Sauvegarde chiffrée et passage sur un nouveau téléphone.
- Mooré et dioula.

## Sources

- SafeToSpend, Weekly, DASPR : un seul chiffre, « ce qu'on peut dépenser aujourd'hui » (App Store).
- YNAB : « donner une mission à chaque franc », la méthode des enveloppes. https://ynab.com/ynab-an-alternative-to-mvelopes
- Spend Control : chaque enveloppe reçoit chaque jour sa part du budget. https://apps.apple.com/us/app/spend-control/id576207971
- Flutter, notes de version et feuille de route 2026. https://flutter.dev/blog/flutter-darts-2026-roadmap
