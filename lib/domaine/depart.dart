/// Les calebasses proposées au premier lancement.
library;

import 'modeles.dart';

/// Montants proposés pour un salaire de 185 000 F ; ramenés ensuite au salaire de chacun.
const calebassesProposees = [
  Calebasse(id: 'loyer', nom: 'Loyer', icone: 'maison', genre: Genre.chargeFixe, prevu: 45000, ordre: 0),
  Calebasse(id: 'courant', nom: 'Électricité et eau', icone: 'eclair', genre: Genre.chargeFixe, prevu: 12000, ordre: 1),
  Calebasse(id: 'marche', nom: 'Marché et repas', icone: 'panier', genre: Genre.quotidien, prevu: 45000, ordre: 2),
  Calebasse(id: 'transport', nom: 'Transport', icone: 'moto', genre: Genre.quotidien, prevu: 20000, ordre: 3),
  Calebasse(id: 'credit', nom: 'Crédit et internet', icone: 'telephone', genre: Genre.quotidien, prevu: 8000, ordre: 4),
  Calebasse(id: 'loisirs', nom: 'Loisirs', icone: 'cafe', genre: Genre.quotidien, prevu: 5000, ordre: 5),
  Calebasse(id: 'famille', nom: 'Famille', icone: 'famille', genre: Genre.engagement, prevu: 15000, ordre: 6),
  Calebasse(id: 'tontine', nom: 'Tontine', icone: 'cercle', genre: Genre.engagement, prevu: 10000, ordre: 7),
  Calebasse(id: 'sante', nom: 'Santé', icone: 'sante', genre: Genre.imprevu, prevu: 5000, ordre: 8),
  Calebasse(id: 'ceremonies', nom: 'Cérémonies', icone: 'fete', genre: Genre.imprevu, prevu: 5000, ordre: 9),
  Calebasse(id: 'epargne', nom: 'Épargne', icone: 'cauri', genre: Genre.epargne, prevu: 15000, ordre: 10),
];
