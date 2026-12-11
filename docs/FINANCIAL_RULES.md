# Règles de calcul

Ce document dit ce que Boucle calcule et comment. Le code correspondant est dans `lib/domaine/` ; les cas chiffrés sont dans `test/acceptation_test.dart` et `test/calculs_test.dart`. Une règle qui change ici change aussi là-bas.

## L'argent

- Tous les montants sont des **francs CFA entiers**. Aucun nombre à virgule n'entre dans un montant.
- Les taux sont en **points de base** : 5,5 % s'écrit 550.
- Les divisions s'arrondissent selon une règle écrite, jamais au hasard :

| Calcul | Arrondi |
|---|---|
| Part du jour | au franc inférieur : on n'annonce jamais plus que ce qu'il y a |
| Retenue ou prime en pourcentage | au franc le plus proche |
| Intérêts d'un mois | au franc le plus proche |
| Effort mensuel pour un objectif | au franc supérieur : sinon la date serait manquée |
| Partage d'une dépense en parts égales | les francs restants vont aux premières parts |
| Répartition proposée le jour de paie | à 500 F vers le bas, le reliquat va à la plus grosse calebasse du quotidien |

## Quatre mots à ne pas confondre

| Mot | Ce que c'est |
|---|---|
| **Argent sur les comptes** (trésorerie) | La somme des soldes : espèces, mobile money, banque, épargne |
| **Gagné moins dépensé** (excédent) | Les revenus d'une période moins ses dépenses. Ce n'est pas un solde |
| **Épargne** | L'argent rangé sur un compte de type « épargne », hors des calebasses |
| **Ce que je possède** (patrimoine) | Comptes + ce qu'on me doit + position dans les tontines − ce que je dois |

## Ce que fait chaque opération

| Opération | Comptes | Revenu | Dépense | Calebasse |
|---|---|---|---|---|
| Salaire, autre revenu | + | oui | | l'argent attend d'être réparti |
| Dépense | − | | oui | se vide |
| Remboursement d'une dépense | + | | diminue la dépense | se remplit |
| Transfert entre deux comptes | − puis + | | les frais seulement | les frais seulement |
| Transfert vers l'épargne | − puis + | | les frais seulement | se vide du montant |
| Argent emprunté | + | **non** | | l'argent attend d'être réparti |
| Remboursement d'une dette | − | | les intérêts seulement | se vide du montant entier |
| Argent prêté, puis rendu | − puis + | les intérêts reçus | **non** | se vide, puis attend |
| Cotisation de tontine | − | | **non** | se vide |
| Cagnotte reçue | + | **non** | | l'argent attend d'être réparti |
| Correction de solde | + ou − | | **non** | + ou − sur l'argent à répartir |

Emprunter n'enrichit pas, cotiser n'appauvrit pas : l'argent change de place.

## Le chiffre du jour

```
quotidien prévu        = somme des calebasses « quotidien » (marché, transport, crédit, loisirs…)
part du jour           = (quotidien prévu − dépensé avant aujourd'hui) ÷ jours jusqu'à la paie, aujourd'hui compris
à dépenser aujourd'hui = part du jour − dépensé aujourd'hui
```

Exemple : il reste 48 560 F au quotidien ce matin et 17 jours avant la paie. La part du jour est de 2 856 F. Après un repas à 1 000 F, il reste 1 856 F pour aujourd'hui.

Les charges fixes, les engagements, les imprévus et l'épargne n'entrent jamais dans ce chiffre.

Un **mois** va d'une paie à la suivante. Une paie tombée jusqu'à dix jours en avance ouvre bien le mois suivant. Si la paie est en retard, Boucle compte comme si elle tombait demain. Ce qui reste d'un mois passe au suivant ; un dépassement aussi.

**Vérification permanente** : le reste du mois est toujours égal à l'argent des comptes hors épargne. Un test le contrôle à 45 dates différentes de l'exemple, un autre après chaque action.

## Projection

- **Fin du mois** : moyenne du quotidien des sept derniers jours, sans compter aujourd'hui, multipliée par les jours à venir.
- **« Et si… »** : moyenne des revenus et des dépenses des six derniers mois complets, à défaut le salaire habituel et les montants prévus. Les dettes suivent leur échéancier. La hausse des prix s'applique au prorata : au mois *k*, taux annuel × *k* ÷ 12.

Une projection affiche toujours sa base. Ce n'est pas une promesse.

## Comparer deux périodes

- À durée égale : quatorze jours de ce mois se comparent aux quatorze premiers jours du mois d'avant.
- Pas de pourcentage si la base est nulle, ni avant trois jours vécus.
- Une calebasse n'est citée que si l'écart atteint 2 000 F et 10 %.
- Taux d'épargne = (revenus − dépenses) ÷ revenus. Sans revenu, il n'existe pas.

## Fiche de paie

```
brut = somme des gains          net = brut − retenues
```

- Un gain en pourcentage porte sur le salaire de base ; une retenue, sur la base ou sur le brut.
- Le net du bulletin, s'il est saisi, l'emporte sur le net calculé ; l'écart est signalé.
- **Boucle n'applique aucun barème d'impôt ni de cotisation.** Les retenues sont recopiées du bulletin.
- Modifier le modèle d'un employeur ne change aucune fiche passée.

## Dettes

- Intérêts du mois = capital restant × taux annuel ÷ 12.
- La mensualité calculée est la plus petite qui solde le prêt dans la durée voulue ; la dernière échéance est ajustée pour finir à zéro.
- Une mensualité qui ne couvre pas les intérêts est refusée : la dette ne finirait jamais.
- On ne peut pas rendre plus que ce qui reste dû, hors intérêts.

## Tontines

- Position = cotisé − reçu. Positive, le groupe me doit ; négative, j'ai eu mon tour et je dois encore cotiser.
- Les tours d'avant Boucle se déclarent en deux montants (déjà mis, déjà reçu), sans créer d'opérations.

## Objectifs

Réserver de l'argent pour un objectif est une **étiquette** : aucun compte ne bouge. On ne peut pas réserver plus que ce qu'on a.

## Import d'un relevé

- Une ligne « déjà notée » a le même montant, sur le même compte, à deux jours près. Deux dépenses identiques le même jour comptent pour deux.
- Les lignes d'avant l'ouverture du compte dans Boucle sont écartées : le solde de départ les compte déjà.
- Un montant avec des centimes non nuls est refusé, pas arrondi.
