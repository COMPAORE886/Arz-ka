/// De quoi écrire des cas courts : des comptes, des calebasses et des opérations minimales.
library;

import 'package:arzeka/domaine/modeles.dart';

final ouverture = DateTime(2026, 1, 1);

final especes = Compte(id: 'especes', nom: 'Espèces', type: TypeCompte.especes, ouvertLe: ouverture);
final banque = Compte(id: 'banque', nom: 'Banque', type: TypeCompte.banque, ouvertLe: ouverture, ordre: 1);
final mobile = Compte(id: 'mobile', nom: 'Orange Money', type: TypeCompte.orangeMoney, ouvertLe: ouverture, ordre: 2);
final epargne = Compte(id: 'epargne', nom: 'Mon épargne', type: TypeCompte.epargne, ouvertLe: ouverture, ordre: 3);

const marche = Calebasse(id: 'marche', nom: 'Marché', icone: 'panier', genre: Genre.quotidien, prevu: 30000, ordre: 0);
const loyer = Calebasse(id: 'loyer', nom: 'Loyer', icone: 'maison', genre: Genre.chargeFixe, prevu: 40000, ordre: 1);
const cote = Calebasse(id: 'cote', nom: 'Épargne', icone: 'cauri', genre: Genre.epargne, prevu: 15000, ordre: 2);

var _n = 0;
String id(String prefixe) => '$prefixe${_n++}';

Operation op(
  TypeOperation type,
  int montant,
  DateTime date, {
  String compte = 'especes',
  String? vers,
  String? calebasse,
  String? point,
  int frais = 0,
  int interets = 0,
  bool entrant = false,
  Map<String, int> parts = const {},
  String? fiche,
  String? dette,
  String? tontine,
  String? origine,
  String? echeance,
  DateTime? echeanceDate,
  String note = '',
  String? identifiant,
}) =>
    Operation(
      id: identifiant ?? id('o'),
      type: type,
      montant: montant,
      date: date,
      compteId: compte,
      versCompteId: vers,
      calebasseId: calebasse,
      sousPointId: point,
      frais: frais,
      interets: interets,
      entrant: entrant,
      parts: parts,
      ficheId: fiche,
      detteId: dette,
      tontineId: tontine,
      origineId: origine,
      echeanceId: echeance,
      echeanceDate: echeanceDate,
      note: note,
    );

/// L'argent de poche de 70 000 F : 20 000 F d'essence et 50 000 F de nourriture.
const poche = Calebasse(id: 'poche', nom: 'Argent de poche', icone: 'cafe', genre: Genre.quotidien, prevu: 70000, ordre: 3);
const essence = SousPoint(id: 'essence', calebasseId: 'poche', nom: 'Essence', prevu: 20000);
const nourriture = SousPoint(id: 'nourriture', calebasseId: 'poche', nom: 'Nourriture', prevu: 50000, ordre: 1);

Operation depense(DateTime date, int montant, [String calebasse = 'marche']) => op(TypeOperation.depense, montant, date, calebasse: calebasse);

/// Un mois commencé le [debut], avec [salaire] reçu ce jour-là sur les espèces.
Donnees mois({required DateTime debut, List<Operation> operations = const [], int salaire = 100000, int apport = 0, Map<String, int>? repartition}) => Donnees(
      reglages: const Reglages(salaireHabituel: 100000, jourDePaie: 28),
      comptes: [especes.copyWith(soldeInitial: apport), banque, mobile, epargne],
      calebasses: const [marche, loyer, cote],
      cycles: [Cycle(id: 'c', debut: debut, apport: apport, repartition: repartition ?? const {'marche': 30000, 'loyer': 40000})],
      operations: [
        ...operations,
        if (salaire > 0) op(TypeOperation.salaire, salaire, debut),
      ]..sort((a, b) => b.date.compareTo(a.date)),
    );
