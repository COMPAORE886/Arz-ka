# Arzèka : univers visuel

**La calebasse et le cauri.** Deux objets qui ont toujours gardé et compté la richesse en Afrique de l'Ouest :

- **La calebasse pyrogravée**, le récipient où l'on range et où l'on mesure. Chaque poste du budget est une calebasse qui se remplit le jour de la paie et se vide au fil du mois. Ses motifs de traits brûlés (lignes, losanges, zigzags) restent immobiles. C'est le contenu de la calebasse qui bouge.
- **Le cauri**, la monnaie de coquillage d'avant le franc. Il sert de jeton : pour compter l'épargne, marquer le jour de la paie et dessiner l'icône.

Aucune de ces deux sources n'a servi dans mes autres projets (Tiébélé, Faso Dan Fani, bronze et masques bwa).

## La bande et le rebord (1.3.1)

L'intérieur de l'application ne doit pas ressembler à un modèle de tableau de bord : plus de cartes blanches bordées d'un filet, empilées l'une sous l'autre.

- **La bande.** Chaque onglet s'ouvre sur une bande teinte en bissap profond (`Palette.bande`), comme l'intérieur d'une calebasse trempée dans l'hibiscus. Le titre y est en Fraunces, les actions en écru. Sur « Mon mois », le chiffre du jour s'y lit en grand, couleur écru, avec l'arc de la paie en miel. Ce qui est posé sur la bande prend ses couleurs (`Palette.pourBande`) sans rien avoir à savoir.
- **Le rebord gravé.** Sous la bande, une coque claire où le pyrograveur a brûlé des losanges et des points, entre deux traits. Le même rebord, en petit, sert d'étiquette au-dessus de chaque titre de section, de bord gauche aux bandeaux et de trait sous l'onglet choisi d'un sélecteur. Immobile.
- **Moins de boîtes.** Les cartes n'ont plus de filet : une ombre chaude et douce le jour, un bord discret la nuit. Deux chiffres côte à côte se séparent par une ligne de points brûlés, pas par deux cases.
- **La barre du bas** prend la couleur de la bande ; l'onglet ouvert et le bouton « + » sont en miel.
- **Boutons en pilule**, puces bordées d'un trait de pyrogravure, titres des pages en Fraunces.

Un liseré tissé avait d'abord été essayé : trop proche de la reliure en Faso Dan Fani de SGS, il a été remplacé par le rebord gravé avant d'être livré.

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

Les calendriers et le tableau des mois montent en intensité d'un seul miel ; la nuit, plus fort veut dire plus clair, donc le texte dit « plus coloré », jamais « plus foncé ».

L'anneau des dépenses s'ouvre d'un niveau à l'autre (famille, calebasse, opérations). Le nom, la somme et la part sont écrits à côté : la couleur ne porte jamais seule le sens. La **fleur de bissap** du conseiller a cinq pétales, un par appui ; leur taille dit les points, et la fleur grande ouverte reste visible en fond. Une seule teinte : la note n'a pas besoin de feu tricolore. Chaque graphique a sa légende, sa valeur au toucher et sa version en tableau. Une estimation est en pointillés.

## Typographie

- **Fraunces** (SIL OFL, variable) : les montants et les grands titres. Sa graisse et son « adoucissement » sont réglables, ce qui donne des chiffres chauds, qui se lisent d'un coup d'œil.
- **Manrope** (SIL OFL, variable) : toute l'interface.
- Chiffres tabulaires pour les colonnes de montants.

### La douceur (version 1.2)

L'application avait des objets trop chargés pour leur taille. Trois règles depuis :

- **La calebasse** n'a plus de contour ni de motif gravé : une coque claire, le miel qui se devine à travers, un seul rang de points. La calebasse détaillée reste sur l'icône du téléphone, où elle a la place d'être lue.
- **La barre du bas** est une pilule pleine. Seul l'onglet ouvert dit son nom ; une teinte de bissap à 10 % glisse de l'un à l'autre. Le « + » est posé à côté, pas au milieu.
- **Les choix** entre deux ou trois vues partagent un même composant : une pastille claire sous le mot choisi.

## Formes et gestes

- La zone du pouce d'abord : les actions sont en bas de l'écran, le bouton « + » à droite de la barre. Un appui long sur « + » montre tout ce qu'on peut noter.
- Zones tactiles de 48 dp au moins. Une vibration courte à chaque enregistrement.
- Coins généreux (20 dp aux cartes, 28 dp aux feuilles), à la manière des téléphones récents.
- Affichage bord à bord, sous la barre d'état et au-dessus de la barre de gestes.

## Mouvements

| Effet | Où | Source |
|---|---|---|
| L'ouverture : un cauri trace un anneau de miel dans l'espace, la boucle se ferme dans un éclat, le nom monte, puis l'anneau devient la fenêtre qui découvre l'application. 1,75 s, et un toucher la passe | Au lancement | Création, sur le principe de Loopsii (Codrops) : le cercle du logo est le décor d'entrée |
| La pilule douce : le nom n'apparaît que sur l'onglet ouvert | Navigation | Création, d'après le principe de `clean_pill_navbar` |
| La fleur de bissap : les pétales s'ouvrent l'un après l'autre | Conseiller | Création |
| L'anneau qui se redessine en changeant de niveau | Dépenses | Création |
| Elastic Slider : un curseur élastique qui résiste et rebondit | Répartir le salaire entre les calebasses | React Bits, porté en Flutter |
| Folder : un dossier qui s'entrouvre et laisse voir les bulletins | Fiches de paie | React Bits, porté en Flutter |
| La rivière du salaire : les flux se tracent depuis la paie vers chaque usage | Analyses | Création, d'après le principe de Sankey |
| Le cercle de la tontine : les tours payés autour de la cagnotte, un cauri sur le mien | Tontines | Création |
| Les cauris du code : chaque chiffre tapé pose un coquillage | Verrouillage | Création |
| La calebasse qui se remplit : une surface de liquide qui ondule et suit le montant | Calebasses, chiffre du jour | Création |
| La pluie de cauris : des cauris qui tombent dans la grande calebasse | Jour de paie | Création, moteur physique |
| L'arc de lune : le mois comme une lune qui décroît jusqu'à la paie | Mon mois | Création |

| Les sous-points : une petite calebasse par sous-point, qui se vide avec lui | Détail d'une calebasse | Création |
| Les ondes gravées : à chaque élan de la voix, un cercle en zigzag ou en points, comme une frise pyrogravée, quitte le micro | Dictée | D'après raVe (ajm13) |
| La calebasse qui se remplit quand on remonte le temps, et la courbe rejouée qui se trace comme une plume | Machine à remonter le mois | Line drawing de Jake Archibald |
| Le pagne de l'année : douze bandes étroites tissées l'une après l'autre, la navette d'un bord à l'autre, puis cousues | Ton année en images | D'après Perpetua et Infinite Loom (Codrops) ; construction du Faso Dan Fani |
| Les mots qui montent l'un après l'autre | Ton année en images | Création |

Deux effets de la version 1.1 ont été retirés avec l'ancienne barre : Gooey Nav et Glass Surface.

Avec « Réduire les animations » activé sur le téléphone, rien ne bouge et l'ouverture ne se joue pas : les niveaux et les chiffres s'affichent directement.
