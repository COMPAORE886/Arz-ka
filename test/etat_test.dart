import 'dart:typed_data';

import 'package:arzeka/domaine/depart.dart';
import 'package:arzeka/domaine/engagements.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/paie.dart';
import 'package:arzeka/domaine/releve.dart';
import 'package:arzeka/donnees/depot.dart';
import 'package:arzeka/etat/etat_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Une base qui refuse d'écrire, comme un téléphone sans place.
class DepotPlein extends DepotMemoire {
  bool plein = false;

  @override
  Future<void> enregistrer(Donnees avant, Donnees apres, {Map<String, Uint8List> contenus = const {}}) async {
    if (plein) throw StateError('plus de place');
    return super.enregistrer(avant, apres, contenus: contenus);
  }
}

class Banc {
  Banc(this.le);
  DateTime le;
  final depot = DepotPlein();
  late final etat = EtatApp(() async => depot, horloge: () => le);

  /// Ce qui doit rester vrai après chaque action : le mois et les comptes racontent la même histoire.
  void verifier() {
    expect(etat.bilan!.resteDuMois, etat.livre.courant, reason: 'reste du mois ≠ comptes de tous les jours');
    final ops = etat.donnees.operations;
    for (var i = 1; i < ops.length; i++) {
      expect(ops[i - 1].date.isBefore(ops[i].date), isFalse, reason: 'opérations mal rangées');
    }
  }
}

Future<Banc> demarrer({DateTime? le, int? reste = 90000}) async {
  final b = Banc(le ?? DateTime(2026, 12, 10, 9));
  await b.etat.demarrer();
  await b.etat.configurer(salaire: 185000, jourDePaie: 28, calebasses: calebassesProposees, resteAujourdhui: reste);
  b.verifier();
  return b;
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  group('premier mois', () {
    test('entre deux paies, il part de ce qui reste et des jours qui restent', () async {
      final b = (await demarrer()).etat.bilan!;
      expect(b.cycle.debut, DateTime(2026, 12, 10));
      expect(b.entrees, 90000);
      expect(b.cycle.reparti, 90000);
      expect(b.nonReparti, 0);
      expect(b.partDuJour, b.quotidienPrevu ~/ 18);
    });

    test('le jour de paie, le reste déclaré est ignoré : on part du salaire', () async {
      final banc = await demarrer(le: DateTime(2026, 12, 28, 8), reste: 50000);
      expect(banc.etat.bilan!.cycle.depart, isFalse);
      expect(banc.etat.bilan!.entrees, 185000);
      expect(banc.etat.livre.tresorerie, 185000);
    });
  });

  group('jour de paie', () {
    test('le reste du mois d’avant se reporte, et le salaire ouvre le mois', () async {
      final b = await demarrer();
      await b.etat.noterDepense(montant: 20000, calebasseId: 'marche');
      b.le = DateTime(2026, 12, 28, 10);
      await b.etat.declarerPaie(montant: 185000, repartition: {for (final c in calebassesProposees) c.id: c.prevu});
      expect(b.etat.bilan!.cycle.apport, 70000);
      expect(b.etat.bilan!.entrees, 255000);
      expect(b.etat.bilan!.nonReparti, 70000);
      b.verifier();
    });

    test('déclarée deux fois le même jour, la paie est corrigée, pas doublée', () async {
      final b = await demarrer();
      b.le = DateTime(2026, 12, 28, 10);
      await b.etat.declarerPaie(montant: 180000, repartition: const {});
      await b.etat.declarerPaie(montant: 185000, repartition: const {});
      expect(b.etat.donnees.operations.where((o) => o.type == TypeOperation.salaire), hasLength(1));
      expect(b.etat.donnees.cycles, hasLength(2));
      expect(b.etat.livre.tresorerie, 275000);
      b.verifier();
    });

    test('déclarée en retard, elle commence le jour où elle est tombée', () async {
      final b = await demarrer();
      b.le = DateTime(2026, 12, 30, 10);
      await b.etat.noterDepense(montant: 5000, calebasseId: 'marche', date: DateTime(2026, 12, 29, 12));
      await b.etat.declarerPaie(montant: 185000, repartition: const {'marche': 45000}, date: DateTime(2026, 12, 28));
      expect(b.etat.bilan!.cycle.debut, DateTime(2026, 12, 28));
      expect(b.etat.bilan!.cycle.apport, 90000);
      expect(b.etat.bilan!.quotidienDepenseAvant, 5000);
      b.verifier();
    });

    test('un modèle prépare la fiche suivante ; un paiement partiel ne change pas les habitudes', () async {
      final b = await demarrer();
      await b.etat.enregistrerModele(const ModelePaie(id: 'm', employeur: 'Faso Comptes', rubriques: [
        Rubrique(libelle: 'Salaire de base', nature: Nature.gain, valeur: 200000, salaireDeBase: true),
        Rubrique(libelle: 'CNSS', nature: Nature.retenue, valeur: 11000),
      ]));
      final fiche = b.etat.donnees.fiches.single;
      expect(fiche.prevueLe, DateTime(2026, 12, 28));
      b.le = DateTime(2026, 12, 28, 10);
      await b.etat.declarerPaie(montant: 100000, repartition: const {'marche': 10000}, ficheId: fiche.id);
      expect(SuiviFiche(fiche, b.etat.livre).reste, 89000);
      expect(b.etat.calebasse('marche')!.prevu, 45000);
      expect(b.etat.reglages!.salaireHabituel, 185000);
      expect(b.etat.donnees.fiches, hasLength(2));
      b.le = DateTime(2027, 1, 4, 10);
      await b.etat.encaisserSalaire(montant: 89000, ficheId: fiche.id);
      expect(SuiviFiche(fiche, b.etat.livre).etat, EtatFiche.recue);
      expect(b.etat.donnees.cycles, hasLength(2));
      b.verifier();
    });
  });

  group('opérations', () {
    test('corriger une dépense d’un mois passé corrige le report des mois suivants', () async {
      final b = await demarrer();
      final o = await b.etat.noterDepense(montant: 20000, calebasseId: 'marche');
      b.le = DateTime(2026, 12, 28, 10);
      await b.etat.declarerPaie(montant: 185000, repartition: const {});
      await b.etat.enregistrerOperation(o.copyWith(montant: 5000));
      expect(b.etat.bilan!.cycle.apport, 85000);
      b.verifier();
      final corbeille = await b.etat.supprimerOperation(o.id);
      expect(b.etat.bilan!.cycle.apport, 90000);
      await b.etat.restaurer(corbeille);
      expect(b.etat.bilan!.cycle.apport, 85000);
      b.verifier();
    });

    test('remplir la calebasse d’épargne crée le compte d’épargne et y déplace l’argent', () async {
      final b = await demarrer();
      final o = await b.etat.noterDepense(montant: 15000, calebasseId: 'epargne');
      expect(o.type, TypeOperation.transfert);
      expect(b.etat.livre.epargne, 15000);
      expect(b.etat.livre.tresorerie, 90000);
      await b.etat.noterDepense(montant: 1000, calebasseId: 'epargne');
      expect(b.etat.donnees.comptes.where((c) => c.estEpargne), hasLength(1));
      b.verifier();
    });

    test('effacer une dépense emporte ses remboursements et son reçu ; annuler rend tout', () async {
      final b = await demarrer();
      final recu = Uint8List.fromList([1, 2, 3]);
      final o = await b.etat.enregistrerOperation(
        Operation(id: 'x', type: TypeOperation.depense, montant: 8000, date: b.le, compteId: b.etat.compteHabituel, calebasseId: 'marche'),
        joints: [FichierJoint('recu.png', 'image/png', recu)],
      );
      await b.etat.enregistrerOperation(Operation(
          id: 'r', type: TypeOperation.remboursement, montant: 3000, date: b.le, compteId: o.compteId, calebasseId: 'marche', origineId: o.id));
      final corbeille = await b.etat.supprimerOperation(o.id);
      expect(b.etat.donnees.operations, isEmpty);
      expect(b.etat.donnees.pieces, isEmpty);
      await b.etat.restaurer(corbeille);
      expect(b.etat.donnees.operations, hasLength(2));
      expect(await b.etat.contenu(b.etat.donnees.pieces.single.id), recu);
      b.verifier();
    });

    test('ce qui fausserait les comptes est refusé, avec une phrase', () async {
      final b = await demarrer();
      Operation o(TypeOperation t, int montant, {DateTime? date, String? vers, Map<String, int> parts = const {}, String? origine}) => Operation(
          id: 'n$montant', type: t, montant: montant, date: date ?? b.le, compteId: b.etat.compteHabituel, versCompteId: vers, parts: parts, origineId: origine);
      Future<void> refuse(Operation op) => expectLater(b.etat.enregistrerOperation(op), throwsA(isA<Refus>()));
      await refuse(o(TypeOperation.depense, 0));
      await refuse(o(TypeOperation.depense, 500, date: DateTime(2026, 12, 11, 8)));
      await refuse(o(TypeOperation.depense, 500, date: DateTime(2026, 12, 9, 8)));
      await refuse(o(TypeOperation.transfert, 500, vers: b.etat.compteHabituel));
      await refuse(o(TypeOperation.depense, 500, parts: const {'marche': 200, 'transport': 200}));
      final achat = await b.etat.noterDepense(montant: 5000, calebasseId: 'marche');
      await refuse(o(TypeOperation.remboursement, 6000, origine: achat.id));
      expect(b.etat.donnees.operations, hasLength(1));
    });

    test('si la base ne peut pas écrire, l’écran revient en arrière et le dit', () async {
      final b = await demarrer();
      b.depot.plein = true;
      await expectLater(b.etat.noterDepense(montant: 1000, calebasseId: 'marche'), throwsA(isA<EcritureImpossible>()));
      expect(b.etat.donnees.operations, isEmpty);
      expect(b.etat.alerte.value, contains('rien n’a été changé'));
    });
  });

  group('comptes', () {
    test('argent déjà compté : il se déplace ; argent nouveau : il attend d’être réparti', () async {
      final b = await demarrer();
      final premier = b.etat.compteHabituel;
      await b.etat.ajouterCompte(nom: 'Orange Money', type: TypeCompte.orangeMoney, solde: 30000, depuis: premier);
      expect(b.etat.livre.tresorerie, 90000);
      expect(b.etat.solde(premier), 60000);
      b.verifier();
      await b.etat.ajouterCompte(nom: 'Banque', type: TypeCompte.banque, solde: 25000);
      expect(b.etat.livre.tresorerie, 115000);
      expect(b.etat.bilan!.nonReparti, 25000);
      b.verifier();
      await b.etat.ajouterCompte(nom: 'Livret', type: TypeCompte.epargne, solde: 200000);
      expect(b.etat.bilan!.nonReparti, 25000);
      expect(b.etat.livre.epargne, 200000);
      b.verifier();
    });

    test('rapprocher : dépenses oubliées ou correction, toujours visible', () async {
      final b = await demarrer();
      final id = b.etat.compteHabituel;
      await b.etat.rapprocher(id, 84000, calebasseId: 'marche');
      expect(b.etat.donnees.operations.first.type, TypeOperation.depense);
      await b.etat.rapprocher(id, 86000);
      expect(b.etat.donnees.operations.first.type, TypeOperation.ajustement);
      expect(b.etat.solde(id), 86000);
      b.verifier();
    });

    test('un compte plein, ou le dernier, ne se range pas', () async {
      final b = await demarrer();
      final id = b.etat.compteHabituel;
      await expectLater(b.etat.archiverCompte(id), throwsA(isA<Refus>()));
      await b.etat.rapprocher(id, 0);
      await expectLater(b.etat.archiverCompte(id), throwsA(isA<Refus>()));
    });
  });

  test('ranger une calebasse libère son reste et garde son nom ; jamais servie, elle disparaît', () async {
    final b = await demarrer();
    final prevu = b.etat.bilan!.calebasses.firstWhere((e) => e.calebasse.id == 'transport').prevu;
    await b.etat.noterDepense(montant: 2000, calebasseId: 'transport');
    await b.etat.retirerCalebasse('transport');
    expect(b.etat.calebasse('transport')!.archivee, isTrue);
    expect(b.etat.bilan!.nonReparti, prevu - 2000);
    await b.etat.retirerCalebasse('loisirs');
    expect(b.etat.calebasse('loisirs'), isNull);
    b.verifier();
  });

  test('les sous-points d’une calebasse se rangent ; celui qui a servi s’archive au lieu de disparaître', () async {
    final b = await demarrer();
    final marche = b.etat.calebasse('marche')!;
    await b.etat.enregistrerCalebasse(marche, sousPoints: [
      SousPoint(id: 's1', calebasseId: marche.id, nom: 'Essence'),
      SousPoint(id: 's2', calebasseId: marche.id, nom: 'Nourriture', ordre: 1),
    ]);
    expect(b.etat.sousPointsDe(marche.id).map((x) => x.nom), ['Essence', 'Nourriture']);
    await b.etat.noterDepense(montant: 2000, calebasseId: marche.id, sousPointId: 's1');
    // On retire les deux de la liste : s1 a servi (il s’archive), s2 n’a pas servi (il disparaît).
    await b.etat.enregistrerCalebasse(marche, sousPoints: const []);
    expect(b.etat.sousPointsDe(marche.id), isEmpty);
    expect(b.etat.donnees.sousPoints.firstWhere((x) => x.id == 's1').archive, isTrue);
    expect(b.etat.donnees.sousPoints.any((x) => x.id == 's2'), isFalse);
    b.verifier();
  });

  test('retirer une calebasse qui a servi garde ses sous-points ; jamais servie, ils partent avec elle', () async {
    final b = await demarrer();
    await b.etat.enregistrerCalebasse(b.etat.calebasse('loisirs')!, sousPoints: [const SousPoint(id: 'bar', calebasseId: 'loisirs', nom: 'Bar')]);
    await b.etat.retirerCalebasse('loisirs');
    expect(b.etat.calebasse('loisirs'), isNull);
    expect(b.etat.donnees.sousPoints.any((x) => x.calebasseId == 'loisirs'), isFalse);
    await b.etat.enregistrerCalebasse(b.etat.calebasse('transport')!, sousPoints: [const SousPoint(id: 'essence', calebasseId: 'transport', nom: 'Essence')]);
    await b.etat.noterDepense(montant: 1000, calebasseId: 'transport', sousPointId: 'essence');
    await b.etat.retirerCalebasse('transport');
    expect(b.etat.calebasse('transport')!.archivee, isTrue);
    expect(b.etat.donnees.sousPoints.singleWhere((x) => x.id == 'essence').calebasseId, 'transport');
    b.verifier();
  });

  test('on ne réserve pas deux fois le même argent', () async {
    final b = await demarrer();
    await b.etat.enregistrerObjectif(Objectif(id: 'moto', nom: 'Moto', icone: 'moto', cible: 300000, creeLe: b.le));
    await b.etat.reserver('moto', 60000);
    expect(() => b.etat.reserver('moto', 40000), throwsA(isA<Refus>()));
    expect(() => b.etat.reserver('moto', -70000), throwsA(isA<Refus>()));
    expect(b.etat.livre.tresorerie, 90000);
    b.verifier();
  });

  test('dettes, tontine et échéances : confirmées une fois, elles quittent la liste', () async {
    final b = await demarrer();
    final e = b.etat;
    await e.ajouterDette(Dette(id: 'd', avec: 'Issa', sens: SensDette.jeDois, capital: 30000, debut: b.le, mensualite: 10000, premiereEcheance: DateTime(2026, 12, 10)),
        compteId: e.compteHabituel);
    expect(e.livre.tresorerie, 120000);
    await e.enregistrerTontine(Tontine(id: 't', nom: 'Quartier', cotisation: 5000, rythme: Rythme.mensuel, debut: DateTime(2026, 12, 10), parts: 4, monTour: 1));
    await e.enregistrerEcheance(Echeance(id: 'e', libelle: 'Canal', montant: 5000, rythme: Rythme.mensuel, debut: DateTime(2026, 12, 8), calebasseId: 'loisirs'));
    List<Attendu> liste() => attendus(e.donnees, b.le, DateTime(2026, 12, 20));
    expect(liste().map((a) => a.origine), unorderedEquals(
        [OrigineAttendu.dette, OrigineAttendu.tontine, OrigineAttendu.cagnotte, OrigineAttendu.echeance]));
    for (final a in liste()) {
      await e.confirmer(a);
      b.verifier();
    }
    expect(liste(), isEmpty);
    expect(e.livre.tresorerie, 120000 - 10000 - 5000 + 20000 - 5000);
    expect(() => e.supprimerDette('d'), throwsA(isA<Refus>()));
    await expectLater(e.rembourser(e.donnees.dettes.single, montant: 25000), throwsA(isA<Refus>()));
    await e.supprimerEcheance('e');
    expect(e.donnees.echeances.single.active, isFalse);
  });

  test('l’exemple d’Awa se visite sans toucher aux vraies données', () async {
    final b = await demarrer();
    final vraies = b.etat.donnees;
    final ecritures = b.depot.ecritures;
    b.etat.visiter();
    expect(b.etat.reglages!.prenom, 'Awa');
    await b.etat.noterDepense(montant: 1000, calebasseId: 'marche');
    expect(b.depot.ecritures, ecritures);
    b.etat.quitterVisite();
    expect(identical(b.etat.donnees, vraies), isTrue);
  });

  test('données illisibles : rien ne démarre tout seul, on choisit', () async {
    final etat = EtatApp(() async => throw DonneesIllisibles('abîmées', () async => DepotMemoire()));
    await etat.demarrer();
    expect(etat.pret, isFalse);
    expect(etat.panne!.raison, 'abîmées');
    await etat.repartirDeZero();
    expect(etat.pret, isTrue);
    expect(etat.panne, isNull);
  });

  test('importer un relevé, puis tout annuler', () async {
    final b = await demarrer();
    final compte = b.etat.compteHabituel;
    await b.etat.noterDepense(montant: 1500, calebasseId: 'marche', note: 'Riz gras');
    final avant = b.etat.donnees.versJson();
    b.le = b.le.add(const Duration(hours: 5));
    final lignes = [LigneReleve(2, DateTime(2026, 12, 10, 12), 'RIZ GRAS', -2000), LigneReleve(3, DateTime(2026, 12, 10, 8), 'Inconnu', -700), LigneReleve(4, DateTime(2026, 12, 10, 12), 'Remise', 5000)];
    final ids = await b.etat.importerReleve(compte, lignes);
    b.verifier();
    expect(b.etat.livre.soldes[compte], 90000 - 1500 - 2000 - 700 + 5000);
    expect({for (final o in b.etat.donnees.operations) if (ids.contains(o.id)) o.note: (o.type, o.calebasseId)},
        {'RIZ GRAS': (TypeOperation.depense, 'marche'), 'Remise': (TypeOperation.revenu, null), 'Inconnu': (TypeOperation.depense, null)});
    await b.etat.annulerImport(ids);
    expect(b.etat.donnees.versJson(), avant);
    // Une seule ligne refusée, et rien n'entre.
    await expectLater(b.etat.importerReleve(compte, [lignes.first, LigneReleve(5, DateTime(2026, 11), 'Trop tôt', -10)]), throwsA(isA<Refus>()));
    expect(b.etat.donnees.versJson(), avant);
  });
}
