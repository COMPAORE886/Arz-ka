# Règles de calcul

Ce document dit ce qu’Arzèka calcule et comment. Le code correspondant est dans `lib/domaine/` ; les cas chiffrés sont dans `test/acceptation_test.dart` et `test/calculs_test.dart`. Une règle qui change ici change aussi là-bas.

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

Un **mois** va d'une paie à la suivante. Une paie tombée jusqu'à dix jours en avance ouvre bien le mois suivant. Si la paie est en retard, Arzèka compte comme si elle tombait demain. Ce qui reste d'un mois passe au suivant ; un dépassement aussi.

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
- **Arzèka n'applique aucun barème d'impôt ni de cotisation.** Les retenues sont recopiées du bulletin.
- Modifier le modèle d'un employeur ne change aucune fiche passée.

## Dettes

- Intérêts du mois = capital restant × taux annuel ÷ 12.
- La mensualité calculée est la plus petite qui solde le prêt dans la durée voulue ; la dernière échéance est ajustée pour finir à zéro.
- Une mensualité qui ne couvre pas les intérêts est refusée : la dette ne finirait jamais.
- On ne peut pas rendre plus que ce qui reste dû, hors intérêts.

## Tontines

- Position = cotisé − reçu. Positive, le groupe me doit ; négative, j'ai eu mon tour et je dois encore cotiser.
- Les tours d'avant Arzèka se déclarent en deux montants (déjà mis, déjà reçu), sans créer d'opérations.

## Objectifs

Réserver de l'argent pour un objectif est une **étiquette** : aucun compte ne bouge. On ne peut pas réserver plus que ce qu'on a.

## Le calendrier

Le calendrier montre un mois de paie (du jour de paie à la veille de la suivante) ou un mois civil. Pour chaque soir, il donne l'argent des **comptes courants** : l'épargne n'y est pas.

- **Le passé** se remonte depuis les soldes d'aujourd'hui, opération par opération. Avant la première donnée, aucun solde n'est inventé.
- **L'avenir** s'arrête la veille de la paie. Après, tout dépend d'un argent pas encore reçu.

```
solde prévu ce soir = solde prévu la veille − rythme du quotidien − échéances de ce jour
```

- Le rythme est la moyenne du quotidien des sept derniers jours ; à défaut, la part du jour.
- Une échéance en retard compte pour demain.
- L'argent attendu (une créance, un tour de tontine) **n'est pas compté** tant qu'il n'est pas là.
- Une charge fixe ni payée ni datée ne peut pas être placée : le calendrier l'écrit sous la courbe au lieu de l'ignorer.
- **Jour de travail** = salaire habituel ÷ jours ouvrés du mois de paie. Du lundi au vendredi au départ, réglable. Les jours fériés ne sont pas retirés : la liste officielle change chaque année, et Arzèka n'affirme pas ce qu'il n'a pas vérifié.

## Le carnet

Une note a un jour, un genre (note, à faire, dépense prévue, argent attendu, au travail) et, si on veut, un montant et des liens vers une calebasse, un compte, un objectif, une dette, une tontine, une échéance ou une fiche.

- Arzèka **lit** la date, la somme et les noms connus dans la phrase, puis les montre avant d'enregistrer. Il propose, la personne décide.
- Une « dépense prévue » ou un « argent attendu » avec un montant rejoint ce qui arrive et le calendrier. La confirmer crée l'opération ; aucune note ne touche à l'argent toute seule.
- Une note « Au travail » se retrouve sur la fiche de paie du mois concerné.
- **Rapprocher** : quand on note une opération, Arzèka demande si c'est celle qu'on attendait. Il faut le même sens, dix jours d'écart au plus, un montant à 20 % près, et la même calebasse ou un mot commun.

## Les dépenses

- Une calebasse **a suffi** si ce qui en est sorti ne dépasse pas ce qu'elle avait reçu, à 2 % près. La même règle sert au tableau « Prévu et dépensé », à la note et aux conseils.
- **Petite dépense** : 1 000 F ou moins.
- **Ce qui revient** : même libellé, au moins trois fois en 190 jours, montants à 30 % près, à un mois d'écart (26 à 35 jours) ou une semaine (6 à 8 jours).
- **Tableau des mois** : chaque case se compare à la moyenne de sa propre ligne, sans le dernier mois, souvent en cours. Cinq tons : moins de 60 %, 90 %, 111 %, 141 % de l'habitude, et au-delà.
- **Les heures** : une opération notée à minuit pile vient d'un relevé sans heure ; elle est laissée de côté.

## Les sous-points (1.3)

- Un **sous-point** est une partie d'une calebasse : « Essence » et « Nourriture » dans « Argent de poche ». Sa part est son montant prévu.
- Si la calebasse a reçu au moins la somme de ses sous-points, chacun reçoit sa part, et le reste est « pas précisé ». Si elle a reçu moins, chaque part baisse en proportion, **par tranches de 500 F vers le bas** ; ce que l'arrondi laisse va au plus gros sous-point. La somme des parts égale toujours ce que la calebasse a reçu, au franc près.
- Exemple chiffré : 70 000 F dont 20 000 d'essence et 50 000 de nourriture. Reçu 50 000 F : 14 000 et 36 000 (14 285 et 35 714 avant arrondi, 500 F d'arrondi au plus gros).
- Une dépense précise un sous-point **de sa calebasse** seulement, et jamais une dépense partagée. Un remboursement revient dans le sous-point de la dépense.
- Un sous-point retiré qui a servi se range : ses dépenses gardent son nom, et sa part redevient « pas précisé ».

## La machine à remonter le mois (1.3)

- **Rejouer** un mois part de l'argent de tous les jours (hors épargne) au matin du premier jour, recalculé depuis les soldes d'aujourd'hui, puis applique chaque opération vraie. Le mois rejoué y ajoute, chaque soir, ce que les dépenses retirées avaient coûté. Seules des dépenses payées avec l'argent de tous les jours se retirent ; d'une dépense partagée, seule la part de la calebasse retirée. « Sans les dépenses du vendredi » laisse loyer et factures.
- **Un coup dur** part de l'argent de tous les jours d'aujourd'hui (et de l'épargne si on le demande). Chaque jour jusqu'à la paie, retard compris, il retire le rythme : la moyenne par jour des 30 derniers jours vécus, sans loyer, factures ni épargne. Il ajoute ce qui est prévu dans « Ce qui arrive » à sa date (une attente en retard compte pour aujourd'hui), retire aujourd'hui les charges fixes pas encore payées qui ne sont pas des échéances connues, et la dépense imprévue. Le salaire attendu n'arrive qu'à la paie.
- « Tu tiens jusqu'au… » est le dernier soir encore au-dessus de zéro. La phrase dit toujours sa base.
- Exemple chiffré : 76 000 F, 40 000 F de loyer à payer, 2 000 F par jour, paie le 28 : 34 000 F ce soir, zéro le 27, on tient. Cinq jours de retard : on tient jusqu'au 27 décembre. 10 000 F d'imprévu : jusqu'au 22.

## « Mes mois » et l'année en images (1.3)

- Une année se compare à la précédente **au même jour de l'année**, et seulement si Arzèka connaît la précédente depuis son 1er janvier.
- Un mois se compare au mois d'avant coupé au même nombre de jours vécus. Le plus cher, le plus léger et la moyenne ne prennent que les mois complets connus depuis leur premier jour.
- **Un mois de paie tenu** finit sans que l'argent de tous les jours passe sous zéro (reste du mois positif ou nul le matin de la paie suivante).
- Dans le pagne, chaque jour prend une teinte selon le quart de l'année où tombe sa dépense ; l'indigo dit « rien dépensé », l'écru « pas encore connu ». L'image gardée ne porte aucun montant.

## La dictée (1.3)

- Les nombres dits en lettres deviennent des chiffres (« deux mille cinq cents » vaut 2 500, « quatre-vingt-dix mille » 90 000). « Et » ne lie que « vingt et un » et ses pareils : « trois mille et deux mille » restent deux sommes. Un nombre de quatre chiffres dicté est une somme, pas une année.
- Une phrase se coupe en lignes aux « et », « puis », virgules et points ; un morceau sans somme rejoint le suivant. Chaque ligne passe par la même lecture que le carnet (jour, calebasse, sous-point, compte), puis se montre avant d'être notée. Un jour à venir est refusé.

## La note du conseiller

Cinq appuis de vingt points. Un appui pas encore mesurable n'est pas compté : la note se ramène à cent avec les autres. Il en faut trois au moins ; sinon, Arzèka attend.

| Appui | Ce qui est mesuré | 20 points | 0 point |
|---|---|---|---|
| Vivre avec ce que tu gagnes | Part des revenus gardée, trois derniers mois civils complets | 20 % gardés (8 points si rien n'est gardé) | 20 % dépensés en trop |
| Avoir un matelas | Épargne ou argent réservé, le plus grand des deux, en mois de dépenses | Trois mois d'avance | Rien de côté |
| Des dettes légères | Mensualités ÷ revenus mensuels | Aucune dette | 40 % des revenus |
| Des calebasses qui tiennent | Part des calebasses suivies qui ont suffi, trois derniers mois de paie | Toutes | Aucune |
| Voir venir | Rien en retard (8), tout réparti (4), de l'argent mis de côté depuis deux mois (4), un quotidien qui tient (4) | Les quatre | Aucun |

Le chemin de la note, paie après paie, **refait le calcul** avec ce qu’Arzèka savait à ce moment-là.

Cette note est la nôtre. Elle ne mesure pas la solvabilité, aucune banque ne l'utilise, et elle ne quitte pas le téléphone. « Trois mois d'avance » et « un tiers des revenus en dettes » sont des repères courants, cités comme tels, pas des règles officielles.

## Les conseils

Des règles écrites, pas une intelligence artificielle. Chaque conseil dit ce qui l'a déclenché, et on peut le ranger trente jours.

| Conseil | Il paraît quand |
|---|---|
| Paiement en retard | Une échéance est passée sans être confirmée |
| Comptes à sec, ou quotidien trop rapide | La prévision du calendrier passe sous zéro, ou les calebasses du quotidien se vident avant la paie |
| Argent sans place | De l'argent reçu n'est dans aucune calebasse |
| Vérifier le bulletin | Une note « Au travail » attend, et la paie du mois est tombée |
| Calebasse trop petite, trop grande | Trois mois de suite au-dessus du prévu, ou sous la moitié |
| Préparer une grosse dépense | Elle est à vingt jours ou plus et pèse au moins un quart d'un mois de revenus |
| Tour de tontine | La cagnotte est attendue dans les 45 jours |
| Matelas | Moins d'un mois de dépenses de côté, et aucun objectif pour cela |
| Objectif en retard sur sa date | Le rythme des trois derniers mois est sous 90 % de l'effort nécessaire |
| Dettes lourdes | Les mensualités dépassent un tiers des revenus |
| Payer un peu plus | Au moins 1 000 F d'intérêts gagnés sur la dette la plus chère |
| Mettre une date | De l'argent prêté depuis trente jours, sans date de retour |
| En faire une échéance | Une dépense revient sans être connue, ou une charge du mois n'a pas de date |
| Petites dépenses, frais | 5 % des revenus en petites dépenses (quinze au moins), ou 1 000 F de frais, en trente jours |
| Jour le plus cher | Un jour de la semaine se détache, sur douze semaines |
| Le mois qui vient | Il avait coûté 15 % de plus que d'habitude l'an dernier |
| Sauvegarde | Vingt opérations notées, et aucune sauvegarde depuis trente jours |
| Bonne nouvelle | Toutes les calebasses du quotidien ont tenu au dernier mois de paie |

## Les cinq questions

- **« Est-ce que je peux me l'offrir ? »** Argent libre = comptes courants − ce que gardent les calebasses − ce qui doit sortir avant la paie − l'argent réservé aux objectifs. Oui si le prix y tient. « Avec prudence » s'il faut prendre sur le quotidien sans faire baisser la part du jour de plus de 30 %. « Attends » sinon.
- **« Quand pourrai-je ? »** Prix ÷ somme mise de côté par mois, au mois supérieur.
- **« Combien mettre de côté ? »** Ce que laissait le mois le plus serré des six derniers, à 500 F vers le bas. Si ce mois était à sec, un quart d'un mois ordinaire.
- **« Par quelle dette commencer ? »** Le taux le plus élevé d'abord ; à taux égal, la plus petite.
- **« Combien me coûte cette habitude ? »** Prix × fois par semaine × 52, et le douzième pour un mois.

Arzèka ne conseille aucun placement et ne calcule aucun impôt.

## Import d'un relevé

- Une ligne « déjà notée » a le même montant, sur le même compte, à deux jours près. Deux dépenses identiques le même jour comptent pour deux.
- Les lignes d'avant l'ouverture du compte dans Arzèka sont écartées : le solde de départ les compte déjà.
- Un montant avec des centimes non nuls est refusé, pas arrondi.
