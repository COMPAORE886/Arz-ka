/// L'histoire d'Awa, assistante comptable fictive à Ouagadougou, payée le 28. Tout est inventé.
/// Elle sert à visiter Arzèka sans toucher à ses propres données, et aux tests sur plusieurs années.
library;

import 'dart:math' as math;

import 'calculs.dart';
import 'engagements.dart';
import 'modeles.dart';
import 'paie.dart';

const _calebasses = [
  Calebasse(id: 'loyer', nom: 'Loyer', icone: 'maison', genre: Genre.chargeFixe, prevu: 40000, ordre: 0),
  Calebasse(id: 'courant', nom: 'Électricité et eau', icone: 'eclair', genre: Genre.chargeFixe, prevu: 10000, ordre: 1),
  Calebasse(id: 'marche', nom: 'Marché et repas', icone: 'panier', genre: Genre.quotidien, prevu: 47000, ordre: 2),
  Calebasse(id: 'transport', nom: 'Transport', icone: 'moto', genre: Genre.quotidien, prevu: 18000, ordre: 3),
  Calebasse(id: 'credit', nom: 'Crédit et internet', icone: 'telephone', genre: Genre.quotidien, prevu: 12000, ordre: 4),
  Calebasse(id: 'loisirs', nom: 'Loisirs', icone: 'cafe', genre: Genre.quotidien, prevu: 5000, ordre: 5),
  Calebasse(id: 'famille', nom: 'Famille', icone: 'famille', genre: Genre.engagement, prevu: 10000, ordre: 6),
  Calebasse(id: 'tontine', nom: 'Tontine', icone: 'cercle', genre: Genre.engagement, prevu: 10000, ordre: 7),
  Calebasse(id: 'dettes', nom: 'Dettes', icone: 'dette', genre: Genre.engagement, prevu: 10000, ordre: 8),
  Calebasse(id: 'sante', nom: 'Santé', icone: 'sante', genre: Genre.imprevu, prevu: 4000, ordre: 9),
  Calebasse(id: 'ceremonies', nom: 'Cérémonies', icone: 'fete', genre: Genre.imprevu, prevu: 4000, ordre: 10),
  Calebasse(id: 'epargne', nom: 'Épargne', icone: 'cauri', genre: Genre.epargne, prevu: 15000, ordre: 11),
];

const _sousPoints = [
  SousPoint(id: 'midi', calebasseId: 'marche', nom: 'Repas de midi', prevu: 36000),
  SousPoint(id: 'samedi', calebasseId: 'marche', nom: 'Marché du samedi', prevu: 11000, ordre: 1),
  SousPoint(id: 'unites', calebasseId: 'credit', nom: 'Unités', prevu: 6000),
  SousPoint(id: 'internet-point', calebasseId: 'credit', nom: 'Internet', prevu: 5000, ordre: 1),
];

List<Rubrique> _rubriques(int base, int impot) => [
      Rubrique(libelle: 'Salaire de base', nature: Nature.gain, valeur: base, salaireDeBase: true),
      const Rubrique(libelle: 'Indemnité de logement', nature: Nature.gain, valeur: 30000),
      const Rubrique(libelle: 'Indemnité de transport', nature: Nature.gain, valeur: 20000),
      const Rubrique(libelle: 'Cotisation CNSS', nature: Nature.retenue, valeur: 550, mode: ModeRubrique.taux, surQuoi: BaseTaux.brut),
      Rubrique(libelle: 'Impôt (IUTS)', nature: Nature.retenue, valeur: impot),
    ];

/// [mois] cycles de paie terminés, plus celui en cours. Les dates suivent le jour où l'exemple est ouvert.
Donnees exempleAwa(DateTime maintenant, {int mois = 14}) {
  const jourDePaie = 28;
  final hasard = math.Random(2026);
  final operations = <Operation>[];
  var n = 0;

  void noter(TypeOperation type, DateTime jour, int heure, int montant, String compte, String note,
      {String? vers, String? calebasse, String? point, int frais = 0, int interets = 0, bool entrant = false, String? fiche, String? dette, String? tontine, DateTime? echeance}) {
    final date = DateTime(jour.year, jour.month, jour.day, heure, hasard.nextInt(50) + 5);
    if (montant <= 0 || date.isAfter(maintenant)) return;
    operations.add(Operation(
      id: 'ex${n++}',
      type: type,
      montant: montant,
      date: date,
      compteId: compte,
      versCompteId: vers,
      frais: frais,
      interets: interets,
      entrant: entrant,
      calebasseId: calebasse,
      sousPointId: point,
      note: note,
      ficheId: fiche,
      detteId: dette,
      tontineId: tontine,
      echeanceDate: echeance,
    ));
  }

  final dernier = dernierePaie(maintenant, jourDePaie);
  final debuts = [for (var i = mois; i >= 0; i--) plusMois(dernier, -i, quantieme: jourDePaie)];
  final ouverture = debuts.first;
  final fiches = <Fiche>[];
  final cycles = <Cycle>[];
  final allocations = <Allocation>[];

  // Un prêt de 100 000 F à 9 % sur douze mois, pris il y a cinq mois (ou au début, si l'histoire est plus courte).
  const capital = 100000, taux = 900, fraisDecole = 25000;
  final rangPret = math.max(0, debuts.length - 6);
  final mensualite = mensualitePour(capital: capital, tauxAnnuel: taux, mois: 12);
  final premiereEcheance = plusJours(debuts[rangPret], 12);
  final lignes = echeancier(capital: capital, tauxAnnuel: taux, mensualite: mensualite, premiere: premiereEcheance);
  // Une tontine de dix mains commencée il y a sept mois ; le tour d'Awa est le neuvième.
  final rangTontine = math.max(0, debuts.length - 7);
  final tontine = Tontine(
      id: 'bureau', nom: 'Tontine du bureau', cotisation: 10000, rythme: Rythme.mensuel, debut: plusJours(debuts[rangTontine], 7), parts: 10, monTour: 9, calebasseId: 'tontine');

  for (var i = 0; i < debuts.length; i++) {
    final debut = debuts[i];
    final suivant = plusMois(debut, 1, quantieme: jourDePaie);
    final jours = ecartJours(debut, suivant);
    // Une augmentation dix mois avant la fin de l'histoire.
    final rubriques = i < debuts.length - 10 ? _rubriques(140000, 3550) : _rubriques(150000, 4000);
    final fiche = Fiche(id: 'fiche$i', modeleId: 'cabinet', employeur: 'Cabinet Faso Comptes', mois: DateTime(debut.year, debut.month), prevueLe: debut, rubriques: rubriques);
    final net = CalculPaie(rubriques).net;
    fiches.add(fiche);
    cycles.add(Cycle(id: 'cycle$i', debut: debut, apport: 0, repartition: sansReliquat({for (final c in _calebasses) c.id: c.prevu}, _calebasses, net)));

    noter(TypeOperation.salaire, debut, 8, net, 'banque', 'Salaire', fiche: fiche.id);
    noter(TypeOperation.transfert, debut, 9, 60000, 'banque', 'Retrait au guichet', vers: 'especes');
    noter(TypeOperation.transfert, debut, 9, 44000, 'banque', 'Vers Orange Money', vers: 'orange', frais: 440, calebasse: 'credit');
    noter(TypeOperation.transfert, plusJours(debut, 1), 10, 15000, 'banque', 'Épargne du mois', vers: 'epargne', calebasse: 'epargne');
    noter(TypeOperation.depense, plusJours(debut, 1), 9, 40000, 'banque', 'Loyer', calebasse: 'loyer');
    noter(TypeOperation.depense, plusJours(debut, 2), 17, 10000, 'orange', 'Pour maman', calebasse: 'famille');
    noter(TypeOperation.depense, plusJours(debut, 4), 10, 8500 + hasard.nextInt(6) * 500, 'orange', 'Facture d’électricité', calebasse: 'courant');

    // Décembre et août coûtent plus cher : les fêtes, la rentrée.
    final fort = debut.month == 11 || debut.month == 7;
    for (var j = 0; j < jours; j++) {
      final date = plusJours(debut, j);
      final samedi = date.weekday == DateTime.saturday;
      noter(TypeOperation.depense, date, 12, (const [3, 3, 3, 3, 2][hasard.nextInt(5)] + (samedi ? 2 : 0)) * 500, 'especes',
          samedi ? 'Marché de Gounghin' : const ['Riz gras au maquis', 'Tô sauce gombo', 'Haricots et riz', 'Pain et omelette'][hasard.nextInt(4)], calebasse: 'marche', point: samedi ? 'samedi' : 'midi');
      if (j % 5 == 1) noter(TypeOperation.depense, date, 7, 3000, 'especes', 'Essence pour la moto', calebasse: 'transport');
      if (j % 5 == 3) noter(TypeOperation.depense, date, 19, 1000, 'orange', 'Unités', calebasse: 'credit', point: 'unites');
      if (j % 9 == 6) noter(TypeOperation.depense, date, 18, 1500, 'especes', 'Jus de bissap avec les collègues #amis', calebasse: 'loisirs');
    }
    if (fort) noter(TypeOperation.transfert, plusJours(debut, 9), 12, 12000, 'banque', 'Retrait pour les fêtes', vers: 'especes');
    if (i.isOdd || fort) noter(TypeOperation.depense, plusJours(debut, 10), 16, fort ? 12000 : 3000, 'especes', fort ? 'Fête de famille' : 'Baptême chez les Ouédraogo', calebasse: 'ceremonies');
    if (i % 4 == 2) noter(TypeOperation.depense, plusJours(debut, 15), 11, 6500, 'orange', 'Consultation et médicaments', calebasse: 'sante');
    if (i % 3 == 1) noter(TypeOperation.revenu, plusJours(debut, 18), 15, 12000, 'orange', 'Saisie de factures pour une boutique');
    noter(TypeOperation.depense, plusJours(debut, 16), 8, 5000, 'orange', 'Forfait internet', calebasse: 'credit', point: 'internet-point');
    // L'école se paie tous les trois mois : ce mois-là, la calebasse de la famille reçoit un peu de ce qui restait.
    if ((debuts.length - 1 - i) % 3 == 0) {
      cycles[i] = cycles[i].copyWith(repartition: {...cycles[i].repartition, 'famille': cycles[i].repartition['famille']! + fraisDecole});
      noter(TypeOperation.depense, plusJours(debut, 20), 9, fraisDecole, 'banque', 'Frais d’école de Safi', calebasse: 'famille');
    }
    if (i % 4 == 1) noter(TypeOperation.transfert, plusJours(debut, 25), 9, i < debuts.length - 10 ? 15000 : 45000, 'banque', 'Mis de côté en plus', vers: 'epargne');
    // Si les espèces baissent, elle retire un peu plus en milieu de mois.
    noter(TypeOperation.transfert, plusJours(debut, 14), 13, 12000, 'orange', 'Retrait chez l’agent', vers: 'especes', frais: 200, calebasse: 'credit');

    if (i == rangPret) {
      noter(TypeOperation.dette, debut, 11, capital, 'banque', 'Prêt reçu', entrant: true, dette: 'caisse');
      noter(TypeOperation.depense, plusJours(debut, 3), 15, 96000, 'banque', 'Toit de la maison familiale', calebasse: 'famille');
    }
    if (i > rangPret || i == rangPret) {
      final l = lignes.elementAtOrNull(i - rangPret);
      if (l != null) noter(TypeOperation.dette, l.date, 9, l.montant, 'banque', 'Mensualité du prêt', interets: l.interets, dette: 'caisse', calebasse: 'dettes', echeance: l.date);
    }
    if (i >= rangTontine && i - rangTontine < tontine.parts) {
      final date = dateDuTour(tontine.debut, tontine.rythme, i - rangTontine);
      noter(TypeOperation.tontine, date, 18, tontine.cotisation, 'orange', 'Cotisation', tontine: tontine.id, calebasse: 'tontine', echeance: date);
    }
    if (!plusJours(debut, 2).isAfter(maintenant)) {
      allocations.add(Allocation(id: 'al$i', objectifId: i.isEven ? 'moto' : 'urgence', montant: 15000, date: plusJours(debut, 2)));
    }
  }

  operations.sort((a, b) => b.date.compareTo(a.date));
  final prochaine = debuts.last;
  final donnees = Donnees(
    reglages: const Reglages(salaireHabituel: 185000, jourDePaie: jourDePaie, prenom: 'Awa'),
    comptes: [
      Compte(id: 'especes', nom: 'Espèces', type: TypeCompte.especes, soldeInitial: 18000, ouvertLe: ouverture),
      Compte(id: 'orange', nom: 'Orange Money', type: TypeCompte.orangeMoney, soldeInitial: 25000, ouvertLe: ouverture, ordre: 1),
      Compte(id: 'banque', nom: 'Compte en banque', type: TypeCompte.banque, soldeInitial: 42000, ouvertLe: ouverture, ordre: 2),
      Compte(id: 'epargne', nom: 'Mon épargne', type: TypeCompte.epargne, soldeInitial: 20000, ouvertLe: ouverture, ordre: 3),
    ],
    calebasses: _calebasses,
    sousPoints: _sousPoints,
    cycles: [cycles.first.copyWith(apport: 85000), ...cycles.skip(1)],
    operations: operations,
    modeles: [ModelePaie(id: 'cabinet', employeur: 'Cabinet Faso Comptes', rubriques: _rubriques(150000, 4000))],
    fiches: [
      ...fiches,
      Fiche(
        id: 'fiche-suivante',
        modeleId: 'cabinet',
        employeur: 'Cabinet Faso Comptes',
        mois: DateTime(prochaine.year, prochaine.month + 1),
        prevueLe: plusMois(prochaine, 1, quantieme: jourDePaie),
        rubriques: _rubriques(150000, 4000),
      ),
    ],
    echeances: [
      Echeance(id: 'internet', libelle: 'Forfait internet', montant: 5000, rythme: Rythme.mensuel, debut: plusJours(prochaine, 16), calebasseId: 'credit', compteId: 'orange'),
      Echeance(id: 'rentree', libelle: 'Frais d’école de Safi', montant: fraisDecole, rythme: Rythme.trimestriel, debut: plusJours(prochaine, 20), calebasseId: 'famille', compteId: 'banque'),
    ],
    objectifs: [
      Objectif(id: 'moto', nom: 'Une moto neuve', icone: 'moto', cible: 650000, creeLe: ouverture, pour: plusMois(dernier, 18)),
      Objectif(id: 'urgence', nom: 'Fonds d’urgence', icone: 'cauri', cible: 200000, creeLe: ouverture, priorite: 1),
    ],
    allocations: allocations,
    dettes: [
      Dette(
        id: 'caisse',
        avec: 'Caisse populaire',
        sens: SensDette.jeDois,
        capital: capital,
        debut: debuts[rangPret],
        tauxAnnuel: taux,
        mensualite: mensualite,
        premiereEcheance: premiereEcheance,
        calebasseId: 'dettes',
      ),
      Dette(id: 'mariam', avec: 'Mariam', sens: SensDette.onMeDoit, capital: 15000, debut: plusJours(prochaine, -20), note: 'Pour la rentrée de sa fille'),
    ],
    tontines: [tontine],
    notes: _carnet(prochaine, maintenant),
    scenarios: const [Scenario(id: 'loyer-plus-cher', nom: 'Un loyer plus cher', mois: 12, chargeEnPlus: 15000)],
  );
  return donnees.copyWith(cycles: reporterLesRestes(donnees));
}

/// Le carnet d'Awa : des prix, des heures en plus, des envies, et l'argent que Mariam doit lui rendre.
List<NoteFinanciere> _carnet(DateTime paie, DateTime maintenant) {
  final auj = jour(maintenant);
  NoteFinanciere note(String id, int apres, GenreNote genre, String texte, {int? montant, List<Lien> liens = const []}) {
    final date = plusJours(paie, apres);
    return NoteFinanciere(id: id, date: date, genre: genre, texte: texte, montant: montant, liens: liens, creeLe: date.isBefore(auj) ? date : plusJours(auj, -1));
  }

  return [
    note('heures', -9, GenreNote.travail, 'Trois heures en plus samedi, pour l’inventaire'),
    note('riz', 3, GenreNote.note, 'Le sac de riz a encore augmenté chez Issa. Comparer à Sankaryaré.', montant: 24000, liens: const [Lien(CibleLien.calebasse, 'marche')]),
    // Ce qui ne se sait qu'une fois le jour passé.
    if (!plusJours(paie, 6).isAfter(auj)) note('absence', 6, GenreNote.travail, 'Absente le matin, rendez-vous médical avec certificat'),
    note('pneus', 14, GenreNote.rappel, 'Demander le prix des pneus avant de décider pour la moto',
        liens: const [Lien(CibleLien.objectif, 'moto'), Lien(CibleLien.calebasse, 'transport')]),
    note('mariam-rend', 15, GenreNote.rentree, 'Mariam doit me rendre une première partie', montant: 5000, liens: const [Lien(CibleLien.dette, 'mariam')]),
    note('tenues', 25, GenreNote.depense, 'Tenues de fin d’année pour les enfants', montant: 4000, liens: const [Lien(CibleLien.calebasse, 'ceremonies')]),
  ];
}
