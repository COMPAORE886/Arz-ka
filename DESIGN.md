# Boucle : univers visuel

**La calebasse et le cauri.** Deux objets qui ont toujours gardé et compté la richesse en Afrique de l'Ouest :

- **La calebasse pyrogravée**, le récipient où l'on range et où l'on mesure. Chaque poste du budget est une calebasse qui se remplit le jour de la paie et se vide au fil du mois. Ses motifs de traits brûlés (lignes, losanges, zigzags) restent immobiles. C'est le contenu de la calebasse qui bouge.
- **Le cauri**, la monnaie de coquillage d'avant le franc. Il sert de jeton : pour compter l'épargne, marquer le jour de la paie et dessiner l'icône.

Aucune de ces deux sources n'a servi dans mes autres projets (Tiébélé, Faso Dan Fani, bronze et masques bwa).

## Couleurs

| Rôle | Clair | Sombre | Usage |
|---|---|---|---|
| Fond | Ivoire de cauri #F7F2E8 | Nuit de karité #15110D | Fond de l'application |
| Surface | #FFFDF8 | #1F1A15 | Cartes, feuilles |
| Texte | Brûlé #2B1A0E | Coton #F3EBDD | Texte principal |
| Calebasse | Miel #D9A13B | Miel #E4B356 | Niveau des calebasses, progression |
| Action, en aplat | Bissap #8E1F48 | Bissap profond #B83F6C | Boutons, sélection, dossier |
| Action, en mots | Bissap #8E1F48 | Bissap clair #DC6A92 | Liens, icônes, traits |
| Alerte | Piment #B83823 | #F0745E | Dépassement, solde négatif |
| Réussite | Néré #546E1D | #A3C25A | Argent qui entre, objectif atteint (petits signes seulement) |

- **Noir profond** : le thème sombre sur un fond #000000, pour les écrans OLED.
- **Deux bissaps la nuit.** Un mot doit s'éclaircir pour se lire sur du sombre ; un bouton de la même teinte virerait au rose bonbon. Le code les sépare : `bissap` pour les mots, `bissapPlein` pour les aplats.
- **Contrastes** : `test/contraste_test.dart` mesure chaque couple de couleurs dans les trois thèmes et échoue sous 4,5 (texte) ou 3 (repères).
- Pas de vert dominant : le néré ne sert qu'aux petits signes.
- Une calebasse de loyer vide veut dire « Payé », pas « problème ». Le piment ne sort que pour un dépassement, ou un quotidien presque vide.

### Graphiques

Cinq couleurs, toujours dans le même ordre, chacune attachée à un genre de calebasse et jamais à un rang :

| Genre | Clair | Sombre |
|---|---|---|
| Charges fixes, revenus (indigo) | #2C5AA0 | #5B8DD6 |
| Quotidien, dépenses (miel) | #B07A1C | #B98428 |
| Engagements (bissap) | #8E1F48 | #D65B86 |
| Imprévus (mauve) | #7A5BC7 | #8C7BE0 |
| Gardé (néré) | #5E7A22 | #7F9C3A |

Le calendrier des dépenses va du clair au foncé d'un seul miel. Chaque graphique a sa légende, sa valeur au toucher et sa version en tableau. Une estimation est en pointillés.

## Typographie

- **Fraunces** (SIL OFL, variable) : les montants et les grands titres. Sa graisse et son « adoucissement » sont réglables, ce qui donne des chiffres chauds, qui se lisent d'un coup d'œil.
- **Manrope** (SIL OFL, variable) : toute l'interface.
- Chiffres tabulaires pour les colonnes de montants.

## Formes et gestes

- La zone du pouce d'abord : les actions sont en bas de l'écran, le bouton « + » au centre de la barre.
- Zones tactiles de 48 dp au moins. Une vibration courte à chaque enregistrement.
- Coins généreux (20 dp aux cartes, 28 dp aux feuilles), à la manière des téléphones récents.
- Affichage bord à bord, sous la barre d'état et au-dessus de la barre de gestes.

## Mouvements

| Effet | Où | Source |
|---|---|---|
| Gooey Nav : la barre d'onglets, dont la pastille coule d'un onglet à l'autre | Navigation | React Bits, porté en Flutter |
| Elastic Slider : un curseur élastique qui résiste et rebondit | Répartir le salaire entre les calebasses | React Bits, porté en Flutter |
| Glass Surface : du verre dépoli qui laisse voir le contenu dessous | Barre d'onglets et feuilles | React Bits, porté en Flutter |
| Folder : un dossier qui s'entrouvre et laisse voir les bulletins | Fiches de paie | React Bits, porté en Flutter |
| La rivière du salaire : les flux se tracent depuis la paie vers chaque usage | Analyses | Création, d'après le principe de Sankey |
| Le cercle de la tontine : les tours payés autour de la cagnotte, un cauri sur le mien | Tontines | Création |
| Les cauris du code : chaque chiffre tapé pose un coquillage | Verrouillage | Création |
| La calebasse qui se remplit : une surface de liquide qui ondule et suit le montant | Calebasses, chiffre du jour | Création |
| La pluie de cauris : des cauris qui tombent dans la grande calebasse | Jour de paie | Création, moteur physique |
| L'arc de lune : le mois comme une lune qui décroît jusqu'à la paie | Mon mois | Création |

Avec « Réduire les animations » activé sur le téléphone, rien ne bouge : les niveaux et les chiffres s'affichent directement.
