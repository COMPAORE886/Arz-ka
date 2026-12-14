# Modèle de données

## Où vivent les données

| Quoi | Où | Protection |
|---|---|---|
| Toutes les données et les reçus | `boucle.db`, dans le dossier privé de l'application | SQLite chiffré en entier (format SQLCipher, AES-256) |
| La clé de la base | Coffre du téléphone (Keystore d'Android, trousseau d'iOS) | Tirée au hasard, jamais affichée, jamais dans un journal |
| Le code de verrouillage | Même coffre | Empreinte Argon2id salée ; le code n'est pas gardé |
| Une sauvegarde | Là où la personne la range | Fichier `.boucle`, AES-256-GCM, clé dérivée du mot de passe (Argon2id) |

Android ne copie pas ces fichiers, ni dans le nuage, ni d'un téléphone à l'autre (`res/xml/extraction.xml`) : la base arriverait sans sa clé, donc illisible. Seule une sauvegarde `.boucle` ramène les données.

## Les tables

```
reglages (1 ligne)          comptes ──┐                modeles ── fiches
                                      │                              │
cycles ── repartitions ── calebasses ─┼── operations ── ventilations │
                                      │     │  │  │  └───────────────┘
echeances ────────────────────────────┘     │  │  └── origine (remboursement d'une dépense)
objectifs ── allocations               dettes  tontines
scenarios                              pieces ── contenus (les reçus eux-mêmes)
notes ┄┄ liens vers tout le reste
```

| Table | Ce qu'elle garde |
|---|---|
| `reglages` | Salaire habituel, jour de paie, prénom, thème, mode discret, ordre de l'accueil, jours travaillés, conseils rangés. Colonne `devise`, toujours `XOF` aujourd'hui |
| `comptes` | Espèces, banque, mobile money, épargne ; solde de départ et date d'ouverture |
| `calebasses` | Les postes du budget, leur genre et leur montant prévu |
| `cycles`, `repartitions` | Chaque mois de paie à paie, ce qu'il a reçu du précédent, et ce que chaque calebasse a reçu |
| `operations` | Tout mouvement d'argent. Un seul signe : le montant est positif, le type dit le sens |
| `ventilations` | Les parts d'une dépense partagée entre plusieurs calebasses |
| `modeles`, `fiches` | Le modèle d'un employeur et les fiches de paie, mois par mois |
| `echeances` | Ce qui revient : loyer, forfait, frais d'école |
| `objectifs`, `allocations` | Ce qu'on prépare et l'argent étiqueté |
| `dettes`, `tontines` | Ce qu'on doit, ce qu'on nous doit, les cercles |
| `scenarios` | Les essais « Et si… » gardés |
| `pieces`, `contenus` | Les reçus : leur fiche, puis leur contenu, lu seulement quand on l'ouvre |
| `notes` (1.2) | Le carnet : jour, genre, texte, montant éventuel, liens en JSON, et l'opération née de la note |
| `sous_points` (1.3) | Les parties d'une calebasse : nom, montant prévu, ordre, rangé ou non. `operations.sous_point` dit celui d'une dépense |

Les liens d'une note ne sont **pas** des clés étrangères, exprès. Si la dette citée est supprimée puis ramenée par « Annuler », le lien revient avec elle ; en attendant, un lien sans cible ne s'affiche pas.

## Ce que la base refuse elle-même

Tables `STRICT`, clés étrangères actives, montants contrôlés : un transfert sans compte d'arrivée, une dette sans débiteur, une part de zéro franc ou deux confirmations de la même échéance ne peuvent pas être écrits, même en cas d'erreur dans l'application.

Chaque action s'écrit en **une seule transaction**. Si l'écriture échoue, l'écran revient à l'état d'avant et le dit.

## Faire évoluer le schéma

`lib/donnees/schema.dart` contient la liste des migrations, dans l'ordre. `PRAGMA user_version` dit où en est la base.

- **Une migration livrée ne se modifie plus.** On en ajoute une à la suite, et son test.
- Une base venue d'une version plus récente n'est pas ouverte : elle serait abîmée.
- **1 → 2** (version 1.2) : la table `notes`. Un test ouvre une base telle que la 1.1 l'écrivait et vérifie que rien n'est perdu. Les blocs de l'accueil nés avec la 1.2 se montrent une première fois, sans déplacer ceux que la personne avait rangés.
- **2 → 3** (version 1.3) : la table `sous_points` et la colonne `operations.sous_point`, ajoutée en dernière position. Le format des données passe à 3 : une application plus ancienne refuse une sauvegarde de la 1.3 au lieu d'en perdre les sous-points sans rien dire.
- Les données d’Arzèka 1.0 (JSON dans les préférences) sont traduites au premier lancement de la 1.1, relues, et seulement ensuite effacées.

## Le fichier de sauvegarde, format 1

```
« BOUCLE-SAUVEGARDE » | 1 octet de version | 4 octets de longueur | en-tête JSON | contenu chiffré
```

L'en-tête ne contient rien de personnel (date, sel, coût, nonce) et il est authentifié : le modifier rend le fichier illisible. Le contenu est le JSON complet et les reçus, compressés puis chiffrés. `test/fixtures/sauvegarde_format1.boucle` garde un vrai fichier de ce format : les versions futures devront toujours savoir l'ouvrir.

Le mot de passe peut être une **clé de 64 chiffres**, tapée avec ou sans espaces.

## La copie chiffrée (1.3, Android)

Même format de fichier. La clé est tirée une fois du secret (Argon2id) et gardée, avec son sel, l'adresse du document et la date de la dernière copie, dans le coffre du téléphone sous `copie-nuage` : **jamais dans les données**, donc jamais dans une sauvegarde. Le document est choisi par la personne dans la fenêtre « Enregistrer sous » d'Android ; il est récrit puis relu à chaque copie. Arzèka ne demande pas la permission Internet : c'est l'application de l'hébergeur qui envoie le fichier.
