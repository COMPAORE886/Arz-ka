# Références de design

Consultées le **10 décembre 2026**. « Lu » veut dire que la page s'est ouverte et que son texte a été lu. Les écrans de plusieurs études de cas sont des images : les observations viennent alors de leur description écrite, et c'est précisé.

Rien n'a été copié ni téléchargé : on retient des principes. Les licences concernent le contenu de la page ou le code montré.

## Applications réelles

| # | Source | Ce qu'on y voit | Licence | Ce que Boucle en retient |
|---|---|---|---|---|
| 1 | [YNAB, les espaces de l'appli](https://support.ynab.com/en_us/spaces-in-the-mobile-app-S1iIZQoqgg.md) (màj 03/12/2026) | Cinq onglets. En haut de l'accueil, une alerte seulement s'il y a de l'argent à affecter ou un dépassement ; bouton d'ajout toujours en bas | Propriétaire | L'accueil parle d'abord de ce qui demande un geste ; le « + » ne bouge pas |
| 2 | [YNAB, ajouter depuis le plan](https://www.ynab.com/whats-new/add-transactions-from-your-plan) (24/09/2025) | L'ajout est à un toucher depuis trois onglets ; l'appui long sur une catégorie la présélectionne | Propriétaire | Depuis une calebasse, la dépense s'ouvre avec elle déjà choisie |
| 3 | [YNAB, saisie plus claire](https://www.ynab.com/whats-new/the-clearest-way-to-enter-transactions) (04/06/2026) | Le choix du type d'opération est simplifié ; le pavé sait multiplier et diviser | Propriétaire | Trois types en tête de la saisie ; un pavé qui additionne |
| 4 | [YNAB, fiche App Store](https://apps.apple.com/app/1010865877) | Planificateur de prêt : temps et intérêts gagnés. Un avis de 2025 reproche les changements d'interface répétés | Propriétaire | Montrer les intérêts évités ; ne pas déplacer ce que l'utilisateur connaît |
| 5 | [Copilot Money](https://apps.apple.com/us/app/id1447330651) | Graphiques et détection des dépenses récurrentes très appréciés ; un avis regrette de ne pas pouvoir exporter une recherche filtrée | Propriétaire | Une recherche filtrée s'exporte telle quelle |
| 6 | [Monarch, fiche App Store](https://apps.apple.com/us/app/id1459319842) | Deux objectifs distincts : « épargner » et « rembourser » ; tableau de bord réglable | Propriétaire | Objectifs et dettes séparés ; modules de l'accueil réglables |
| 7 | [Monarch, le budget](https://www.monarch.com/features/budgeting) | Trois paniers : fixe, flexible, non mensuel. Les grosses dépenses rares se divisent par douze | Propriétaire | Conforte les genres de calebasses ; mise de côté mensuelle pour les cérémonies |
| 8 | [Wallet by BudgetBakers](https://apps.apple.com/us/app/id1032467659) | Comptes illimités, rapports par compte et par dette. Un avis trouve pénible de faire défiler beaucoup de comptes | Propriétaire | Les comptes tiennent dans une bande ; le choix n'apparaît qu'à partir de deux |
| 9 | [Money Manager (Realbyte)](https://apps.apple.com/us/app/id560481810) | Vue calendrier, mois à date de début réglable, profils de paiement pour les dépenses fréquentes | Propriétaire | Calendrier des dépenses ; dépenses fréquentes proposées ; mois de paie à paie |
| 10 | [Spendee](https://apps.apple.com/us/app/id635861140) | Saisie sur un seul écran ; calendrier des paiements prévus ; les graphiques incluent le prévu | Propriétaire | Saisie en un écran ; le prévu se distingue du réel dans les graphiques |
| 11 | [N26 Spaces](https://n26.com/en-eu/spaces) | Sous-comptes, tri automatique du revenu, arrondis ; supprimer un espace rend l'argent au compte | Propriétaire | Fermer un objectif rend son argent au disponible |
| 12 | [BudgetVault](https://apps.apple.com/us/app/id6760205012) | Enveloppes sans compte ni serveur ; remboursement « boule de neige » ou « avalanche » | Propriétaire | La confidentialité comme argument ; comparer deux ordres de remboursement |
| 13 | [Actual Budget, les enveloppes](https://actualbudget.org/docs/getting-started/envelope-budgeting) | Chaque revenu est affecté ; on peut garder une somme pour le mois suivant ; le dépassement se reporte | Code MIT | Le reste du mois se reporte au suivant, en plus ou en moins |
| 14 | [Cashew](https://github.com/jameskokoska/Cashew) | Budgets à période libre, prêts suivis comme des objectifs, verrou biométrique ; écrit en Flutter | GPL-3.0, aucun code repris | Preuve qu'un graphique tactile reste fluide en Flutter |
| 15 | [Expense Manager](https://github.com/nkuppan/expensemanager) | Accueil : revenus, dépenses, solde net de la période ; un toucher bascule l'anneau | Apache 2.0, aucun code repris | Un toucher bascule entre dépenses et revenus |
| 16 | [SplitPro](https://github.com/oss-apps/split-pro) | Montants en entiers, centimes restants répartis toujours de la même façon | MIT, aucun code repris | Même règle pour partager une dépense entre calebasses |
| 17 | [MaTontine](https://apps.apple.com/us/app/id1636616436) | Le gérant suit les cotisations ; rappels sur les retards. Noms locaux : natt, pari, esusu | Propriétaire | Vocabulaire local ; on suit sa propre place, pas le groupe |
| 18 | [Cirkkle](https://apps.apple.com/app/id6740536188) | Tours de réception, historique, relance d'un cercle terminé | Propriétaire | « Recommencer la tontine » quand le dernier tour est passé |
| 19 | [Njangi](https://apps.apple.com/af/app/njangi/id6473000883) | Énumère les noms régionaux de la tontine ; aucun écran décrit | Propriétaire | Peu utile : cité par honnêteté |

## Études de cas

Publiées sur Contra ; les écrans sont des images, seul le texte a été lu. Aucune licence affichée : principes seulement.

| # | Source | Observation écrite | Retenu |
|---|---|---|---|
| 20 | [Budget Space, refonte](https://contra.com/p/lXZYMkRl-budget-space-app-uiux-redesign) (Irvan Wibowo, 03/10/2026) | Des tableaux denses remplacés par des demi-anneaux de limite | Déjà le rôle des calebasses : le niveau se voit avant de se lire |
| 21 | [Finova](https://contra.com/p/AeveAk6v-finova-personal-finance-mobile-app-uxui-case-study) (Tayyab Malik, 19/11/2026) | Cinq onglets ; le vert et le rouge ne servent jamais de décor | Couleurs d'état réservées |
| 22 | [Samurai](https://contra.com/p/e7mr3lNl-a-premium-fintech-mobile-experience) (Pranaw K, 24/08/2026) | Sombre, très contrasté, dégradés vitreux | Écarté ; depuis la 1.2, la barre elle-même n'est plus en verre |
| 23 | [Kaizen](https://contra.com/p/UEoomRvr-kaizen-personal-finance-os) (Ishwarya Suresh, 31/05/2026) | Trois directions comparées avant de choisir ; l'accueil commence par « pour quoi épargnes-tu ? » | Une question, pas un formulaire |
| 24 | [User-Centric Finance](https://contra.com/p/o2WeNvMk-user-centric-personal-finance-app-design) (Monodeep Samanta, 03/09/2026) | Situation, puis tendance, puis opération, puis détail, puis action | Ordre de l'écran Analyses |
| 25 | [Android Personal Finance](https://contra.com/p/X6ZmvsNQ-designing-an-android-personal-finance-app) (Ajeya S, 21/09/2026) | Police choisie pour ses chiffres de même largeur | Conforte Fraunces en chiffres tabulaires |

## Règles et composants

| # | Source | Règle chiffrée | Usage |
|---|---|---|---|
| 26 | [Android, accessibilité](https://developer.android.com/design/ui/mobile/guides/foundations/accessibility) | Texte d'au moins 12 sp ; contraste 4,5:1 (3:1 hors texte) ; cibles de 48 dp ; un geste destructif a aussi un bouton | Appliqué partout ; contrastes mesurés par un test |
| 27 | [Android, bord à bord](https://developer.android.com/design/ui/mobile/guides/layout-and-content/edge-to-edge) | Aucun geste sous les zones système ; la barre du bas reste visible au défilement | Barre fixe, marges système |
| 28 | [Android, qualité de base](https://developer.android.com/docs/quality-guidelines/core-app-quality) | 16 ms par image ; signe d'attente au-delà de 2 s ; biométrie pour l'argent ; permission demandée au moment utile | Verrou, dérivation de clé hors du fil principal |
| 29 | [Android, sécurité](https://developer.android.com/topic/security/best-practices) | AES 256 bits, intégrité par GCM, aucune donnée personnelle dans les journaux | Base et sauvegarde chiffrées |
| 30 | [Material 3 Expressive](https://developer.android.com/design/ui/wear/guides/get-started/design-language) | Un style de texte réservé aux grands chiffres ; les formes distinguent les conteneurs | Le chiffre du jour a son propre style |
| 31 | [Mobbin, finance](https://mobbin.com/explore/mobile/app-categories/finance) | Aperçu public (connexion demandée ensuite) : barre d'onglets, détails en feuille basse | Les détails s'ouvrent en feuille |
| 32 | [d3-sankey](https://github.com/d3/d3-sankey) | Hauteur des nœuds et épaisseur des liens proportionnelles aux valeurs | Principe de « la rivière du salaire », réécrite en Dart. BSD-3, aucun code repris |
| 33 | [React Bits](https://github.com/DavidHDev/react-bits) | Code lu pour la géométrie et les ressorts | Voir `THIRD_PARTY_NOTICES.md`. MIT + Commons Clause |
| 34 | [Kolonell, la tontine numérique](https://kolonell.com/en/blog/digital-tontine-rotating-savings-app-2026) (29/06/2026) | Article commercial : calendrier des tours fixé d'avance, reçus, rappels | Le calendrier des tours affiché en entier |

## Ajoutées pour la version 1.2

Consultées les 10 et 11 décembre 2026.

| # | Source | Observation | Retenu |
|---|---|---|---|
| 35 | [Exness, par Moving Brands](https://movingbrands.com/work/exness/) | L'identité entière repose sur un mouvement : le signe s'anime avant d'être un logo fixe. Propriétaire, rien n'est repris | L'ouverture raconte le nom : une boucle qui se ferme |
| 36 | [Loopsii, raconté sur Codrops](https://tympanus.net/codrops/?p=127164) (Stas Bondar, Oleksandr Burdin) | Le cercle du logo est aussi le décor d'entrée de la page. Aucune licence sur le code | Le principe seulement : l'anneau devient la fenêtre. Dessin et code refaits en Dart |
| 37 | [clean_pill_navbar](https://pub.dev/packages/clean_pill_navbar) | Barre en pilule où l'onglet ouvert s'élargit pour montrer son nom. MIT | Le principe ; aucun code repris, aucun paquet ajouté |
| 38 | [Applications de budget à calendrier, par Rob Berger](https://robberger.com/calendar-based-budgeting-apps/) | Le calendrier sert à voir le solde futur, jour par jour, pas seulement les échéances | « L'argent, soir après soir », arrêté la veille de la paie |
| 39 | [CFPB, le fonds d'urgence](https://www.consumerfinance.gov/an-essential-guide-to-building-an-emergency-fund/) | Commencer petit, de façon régulière ; le bon montant dépend de la situation | Le matelas commence par un mois ; « trois mois » est annoncé comme un repère |
| 40 | [CFPB, le rapport dettes sur revenus](https://www.consumerfinance.gov/ask-cfpb/what-is-a-debt-to-income-ratio-en-1791/) | Définition : mensualités divisées par revenu brut mensuel ; la limite varie selon le prêteur | La même division, sur les revenus notés. « Un tiers » est annoncé comme un repère courant |

Le CFPB est une agence des États-Unis : ses pages servent à définir des mots, pas à fixer une règle pour le Burkina Faso.

## Pages qui ont refusé la lecture

- Revolut (money-management) : accès refusé (403).
- UX Planet, « Home budget app » : accès refusé (403).
- Aide de Monarch sur le Sankey : accès refusé (403).
- YNAB, « The great remodel » : page disparue (404).
- m3.material.io : seul le titre s'affiche sans navigateur.
- Google Play (Money Manager, Djamo) : texte non fourni.

Elles ne comptent dans aucun tableau et ne fondent aucune décision.

## Directions comparées

| Direction | Pour | Contre | Décision |
|---|---|---|---|
| Tableau de bord dense, façon Finova ou Monarch | Tout d'un coup d'œil | Noie le chiffre du jour ; ressemble à toutes les autres | Non |
| Sombre et vitreux, façon Samurai | Effet immédiat | Contrastes fragiles, sans lien avec la culture de l'utilisateur | Non |
| **La calebasse et le cauri**, enrichie | Reconnaissable, déjà validée, le niveau se lit sans chiffre | Demande des dessins propres | **Oui** |
