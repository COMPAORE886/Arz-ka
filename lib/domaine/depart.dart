/// Les calebasses proposées au premier lancement, et le mois d'exemple d'Awa (personne fictive).
library;

import 'dart:math' as math;

import 'calculs.dart';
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

/// Un mois ordinaire d'Awa, assistante comptable fictive à Ouagadougou, payée 185 000 F le 28.
/// Les dates suivent le jour où l'exemple est chargé, pour qu'il ait toujours l'air d'aujourd'hui.
Donnees exempleAwa(DateTime maintenant) {
  const salaire = 185000;
  const jourDePaie = 28;
  final debut = dernierePaie(maintenant, jourDePaie);
  final aujourdhui = jour(maintenant);
  final hasard = math.Random(2026);
  final operations = <Operation>[];
  var n = 0;
  void depense(DateTime j, int heure, int montant, String calebasse, String note) {
    if (j.isAfter(aujourdhui)) return;
    if (j == aujourdhui && heure > maintenant.hour) return;
    operations.add(Operation(
      id: 'ex${n++}',
      type: TypeOperation.depense,
      montant: montant,
      date: DateTime(j.year, j.month, j.day, heure, hasard.nextInt(50) + 5),
      calebasseId: calebasse,
      note: note,
    ));
  }

  final jours = ecartJours(debut, aujourdhui);
  for (var i = 0; i <= jours; i++) {
    final j = debut.add(Duration(days: i));
    depense(j, 12, (hasard.nextInt(5) + 3) * 500, 'marche', i.isEven ? 'Riz gras au maquis' : 'Marché de Gounghin');
    if (i % 3 == 1) depense(j, 7, 3000, 'transport', 'Essence pour la moto');
    if (i % 4 == 2) depense(j, 19, 1000, 'credit', 'Unités');
    if (i % 6 == 5) depense(j, 18, 1500, 'loisirs', 'Jus de bissap avec les collègues');
  }
  depense(debut.add(const Duration(days: 1)), 9, 45000, 'loyer', 'Loyer de décembre');
  depense(debut.add(const Duration(days: 2)), 17, 10000, 'famille', 'Pour maman');
  depense(debut.add(const Duration(days: 4)), 10, 11500, 'courant', 'Facture d’électricité');
  depense(debut.add(const Duration(days: 7)), 20, 10000, 'tontine', 'Cotisation de la tontine du bureau');
  depense(debut.add(const Duration(days: 9)), 16, 3000, 'ceremonies', 'Baptême chez les Ouédraogo');
  operations.sort((a, b) => b.date.compareTo(a.date));

  return Donnees(
    reglages: const Reglages(salaireHabituel: salaire, jourDePaie: jourDePaie, prenom: 'Awa'),
    calebasses: calebassesProposees,
    cycles: [
      Cycle(id: 'exemple', debut: debut, salaire: salaire, repartition: {for (final c in calebassesProposees) c.id: c.prevu}),
    ],
    operations: operations,
  );
}
