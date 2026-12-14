# Ce qu’Arzèka doit aux autres

## Polices

- Fraunces, © The Fraunces Project Authors (github.com/undercasetype/Fraunces). SIL Open Font License 1.1, texte complet dans `assets/fonts/OFL-Fraunces.txt`.
- Manrope, © The Manrope Project Authors (github.com/sharanda/manrope). SIL Open Font License 1.1, texte complet dans `assets/fonts/OFL-Manrope.txt`.

Les versions figées pour les rapports PDF viennent des mêmes fichiers (`outils/polices_pdf.py`).

## Effets

Réécrits en Dart d'après des composants de React Bits, © David Haz (reactbits.dev), licence MIT avec Commons Clause.
Aucun fichier de React Bits n'est repris ; la géométrie et les réglages des ressorts ont été étudiés dans le code d'origine.

- Elastic Slider : les curseurs de la paie.
- Folder : le dossier des fiches de paie.

L'ouverture de l'application reprend un principe du site Loopsii, de Stas Bondar et Oleksandr Burdin, raconté sur Codrops : le cercle du logo sert de décor d'entrée. La barre du bas reprend le principe du paquet clean_pill_navbar (licence MIT) : l'onglet ouvert montre son nom. Dans les deux cas, aucun code ni dessin n'est repris.

Effets de la version 1.3, réécrits sans reprendre de code :

- Les ondes gravées de la dictée : idée de raVe (github.com/ajm13/raVe), où les anneaux d'avant s'éloignent du centre.
- La courbe qui se trace dans la machine à remonter le mois : la technique du « line drawing » décrite par Jake Archibald (« Animated line drawing in SVG », 2013).
- Le pagne de l'année tissé sous les yeux : d'après le métier simulé de « Perpetua » (Davison, Pernin et Andrus, ACM SIGGRAPH) et « Infinite Loom » (Codrops). Les bandes cousues reprennent la construction du Faso Dan Fani.

## Méthodes

- Le placement des branches dans « Où va ton salaire » suit le principe des diagrammes de Sankey, comme d3-sankey (© Mike Bostock, licence BSD 3-Clause). Aucun code repris.
- L'épargne étalée sur plusieurs mois et les calebasses suivent la méthode des enveloppes, comme Actual Budget (licence MIT). Aucun code repris.
- Le partage au franc près, sans perdre de reste, suit la méthode de SplitPro (licence MIT). Aucun code repris.

## Chiffrement de la base

SQLite est dans le domaine public. Le chiffrement vient de SQLite3 Multiple Ciphers, © Ulrich Telle, licence MIT.

Les licences des paquets Dart et Flutter s'affichent dans l'application : Réglages, puis Licences et crédits.
