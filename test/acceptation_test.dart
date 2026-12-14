/// Les scénarios d'acceptation du skill, un par ligne de son tableau (voir docs/VALIDATION.md).
library;

import 'package:arzeka/domaine/analyses.dart';
import 'package:arzeka/domaine/calculs.dart';
import 'package:arzeka/domaine/depenses.dart';
import 'package:arzeka/domaine/engagements.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/machine.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/paie.dart';
import 'package:arzeka/domaine/regles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'outils.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  const rubriques = [
    Rubrique(libelle: 'Salaire de base', nature: Nature.gain, valeur: 450000, salaireDeBase: true),
    Rubrique(libelle: 'Indemnités', nature: Nature.gain, valeur: 75000),
    Rubrique(libelle: 'Retenues', nature: Nature.retenue, valeur: 45000),
  ];
  final fiche = Fiche(id: 'f', employeur: 'Employeur', mois: DateTime(2026, 11), prevueLe: DateTime(2026, 11, 28), rubriques: rubriques);
  Donnees avecFiche(List<Operation> ops) => Donnees(comptes: [especes, banque], fiches: [fiche], operations: ops);

  group('salaire', () {
    test('450 000 + 75 000 − 45 000 : net 480 000, et aucune entrée avant réception', () {
      expect(CalculPaie(rubriques).brut, 525000);
      expect(CalculPaie(rubriques).net, 480000);
      final d = avecFiche(const []);
      expect(Livre.de(d).tresorerie, 0);
      expect(SuiviFiche(fiche, Livre.de(d)).reste, 480000);
      expect(Synthese(d, Periode(DateTime(2026, 11), DateTime(2026, 12)), DateTime(2026, 12, 5)).revenus, 0);
    });

    test('paiement partiel de 300 000 : 180 000 attendus ; le solde ensuite, sans doublon', () {
      final premier = op(TypeOperation.salaire, 300000, DateTime(2026, 11, 28), compte: 'banque', fiche: 'f');
      final s = SuiviFiche(fiche, Livre.de(avecFiche([premier])));
      expect((s.recu, s.reste, s.etat), (300000, 180000, EtatFiche.partielle));
      final complet = avecFiche([op(TypeOperation.salaire, 180000, DateTime(2026, 12, 3), compte: 'banque', fiche: 'f'), premier]);
      expect(SuiviFiche(fiche, Livre.de(complet)).etat, EtatFiche.recue);
      expect(Livre.de(complet).tresorerie, 480000);
    });

    test('un pourcentage porte sur sa base, et le brut ne se compte pas lui-même', () {
      final c = CalculPaie(const [
        Rubrique(libelle: 'Base', nature: Nature.gain, valeur: 150000, salaireDeBase: true),
        Rubrique(libelle: 'Ancienneté', nature: Nature.gain, valeur: 500, mode: ModeRubrique.taux),
        Rubrique(libelle: 'CNSS', nature: Nature.retenue, valeur: 550, mode: ModeRubrique.taux, surQuoi: BaseTaux.brut),
      ]);
      expect(c.brut, 157500);
      expect(c.retenues, 8663); // 157 500 × 5,5 % = 8 662,5, arrondi au franc supérieur
    });

    test('changer le modèle ne touche pas les fiches passées', () {
      const modele = ModelePaie(id: 'm', employeur: 'Employeur', rubriques: rubriques);
      final novembre = ficheDuMois(modele, id: 'n', mois: DateTime(2026, 11), prevueLe: DateTime(2026, 11, 28));
      final augmente = modele.copyWith(rubriques: [const Rubrique(libelle: 'Salaire de base', nature: Nature.gain, valeur: 500000, salaireDeBase: true), ...rubriques.skip(1)]);
      final decembre = ficheDuMois(augmente, id: 'd', mois: DateTime(2026, 12), prevueLe: DateTime(2026, 12, 28));
      expect(CalculPaie(novembre.rubriques).net, 480000);
      expect(CalculPaie(decembre.rubriques).net, 530000);
    });

    test('un net déclaré différent du net calculé se signale', () {
      final s = SuiviFiche(fiche.copyWith(netDeclare: () => 478500), Livre.de(avecFiche(const [])));
      expect((s.net, s.ecartDeclare), (478500, -1500));
    });
  });

  test('transfert banque → Mobile Money de 50 000 avec 500 de frais', () {
    final t = op(TypeOperation.transfert, 50000, DateTime(2026, 12, 2), compte: 'banque', vers: 'mobile', frais: 500);
    final d = Donnees(comptes: [banque.copyWith(soldeInitial: 100000), mobile], operations: [t]);
    final l = Livre.de(d);
    expect((l.soldes['banque'], l.soldes['mobile'], l.tresorerie), (49500, 50000, 99500));
    expect((revenuDe(t), depenseDe(t)), (0, 500));
  });

  test('excédent et allocation virtuelle : 480 000 − 180 000 − 120 000 = 180 000, dont 100 000 réservés', () {
    final d = Donnees(
      comptes: [banque],
      operations: [
        op(TypeOperation.depense, 120000, DateTime(2026, 12, 4), compte: 'banque'),
        op(TypeOperation.depense, 180000, DateTime(2026, 12, 3), compte: 'banque'),
        op(TypeOperation.salaire, 480000, DateTime(2026, 12, 1), compte: 'banque'),
      ],
      objectifs: [Objectif(id: 'x', nom: 'Terrain', icone: 'maison', cible: 1000000, creeLe: ouverture)],
      allocations: [Allocation(id: 'a', objectifId: 'x', montant: 100000, date: DateTime(2026, 12, 5))],
    );
    final l = Livre.de(d);
    expect(Synthese(d, Periode(DateTime(2026, 12), DateTime(2027)), DateTime(2026, 12, 10)).excedent, 180000);
    expect((l.tresorerie, l.alloue, l.tresorerie - l.alloue), (180000, 100000, 80000));
  });

  test('une dépense partagée de 10 000 se compte une fois', () {
    final o = op(TypeOperation.depense, 10000, DateTime(2026, 12, 2), parts: {'marche': 6500, 'loyer': 3500});
    final d = Donnees(comptes: [especes], calebasses: const [marche, loyer], operations: [o]);
    final s = Synthese(d, Periode(DateTime(2026, 12), DateTime(2027)), DateTime(2026, 12, 10));
    expect(s.depenses, 10000);
    expect(s.parCalebasse, {'marche': 6500, 'loyer': 3500});
    expect(parts(10000, 3), [3334, 3333, 3333]);
  });

  test('emprunt : le capital n’est ni un revenu ni une dépense, les intérêts comptent une fois', () {
    final dette = Dette(id: 'x', avec: 'Caisse', sens: SensDette.jeDois, capital: 100000, debut: DateTime(2026, 10), tauxAnnuel: 900);
    final recu = op(TypeOperation.dette, 100000, DateTime(2026, 10, 1), entrant: true, dette: 'x');
    final rendu = op(TypeOperation.dette, 8750, DateTime(2026, 11, 1), interets: 750, dette: 'x');
    final d = Donnees(comptes: [especes], dettes: [dette], operations: [rendu, recu]);
    final s = Synthese(d, Periode(DateTime(2026, 10), DateTime(2026, 12)), DateTime(2026, 12, 10));
    expect((s.revenus, s.depenses), (0, 750));
    expect(Livre.de(d).tresorerie, 91250);
    final suivi = SuiviDette(dette, Livre.de(d));
    expect((suivi.reste, suivi.interets), (92000, 750));
    expect(Patrimoine(d).net, 91250 - 92000);
  });

  test('argent prêté : le remboursement n’est pas un revenu, sauf les intérêts', () {
    final creance = Dette(id: 'm', avec: 'Mariam', sens: SensDette.onMeDoit, capital: 15000, debut: DateTime(2026, 11));
    final d = Donnees(comptes: [especes.copyWith(soldeInitial: 20000)], dettes: [creance], operations: [
      op(TypeOperation.dette, 5000, DateTime(2026, 12, 1), entrant: true, dette: 'm'),
      op(TypeOperation.dette, 15000, DateTime(2026, 11, 2), dette: 'm'),
    ]);
    final s = Synthese(d, Periode(DateTime(2026, 11), DateTime(2027)), DateTime(2026, 12, 10));
    expect((s.revenus, s.depenses, Livre.de(d).tresorerie), (0, 0, 10000));
    expect(SuiviDette(creance, Livre.de(d)).reste, 10000);
    expect(Patrimoine(d).net, 20000);
  });

  test('échéancier : se termine à zéro, la mensualité calculée est la plus petite qui suffit', () {
    for (final (capital, taux, n) in [(100000, 900, 12), (1500000, 1150, 36), (60000, 0, 7), (25000, 2400, 3)]) {
      final m = mensualitePour(capital: capital, tauxAnnuel: taux, mois: n);
      final lignes = echeancier(capital: capital, tauxAnnuel: taux, mensualite: m, premiere: DateTime(2026, 1, 31));
      expect(lignes.length, lessThanOrEqualTo(n));
      expect(lignes.last.resteApres, 0);
      expect(lignes.fold(0, (s, l) => s + l.principal), capital);
      expect(echeancier(capital: capital, tauxAnnuel: taux, mensualite: m - 1, premiere: DateTime(2026, 1, 31)).length, greaterThan(n));
    }
    expect(echeancier(capital: 100000, tauxAnnuel: 2400, mensualite: 2000, premiere: DateTime(2026)), isEmpty, reason: 'ne couvre pas les intérêts');
  });

  test('un remboursement diminue la dépense de sa calebasse, à sa propre date', () {
    final achat = op(TypeOperation.depense, 8000, DateTime(2026, 11, 29), calebasse: 'marche', identifiant: 'achat');
    final d = mois(debut: DateTime(2026, 11, 28), operations: [achat, op(TypeOperation.remboursement, 3000, DateTime(2026, 12, 2), calebasse: 'marche', origine: 'achat')]);
    final b = calculerBilan(d, DateTime(2026, 12, 10))!;
    expect(b.calebasses.firstWhere((e) => e.calebasse.id == 'marche').depense, 5000);
    expect(Livre.de(d).rembourseParOperation['achat'], 3000);
  });

  test('mettre de côté vide la calebasse sans être une dépense', () {
    final d = mois(
      debut: DateTime(2026, 11, 28),
      repartition: const {'marche': 30000, 'loyer': 40000, 'cote': 15000},
      operations: [op(TypeOperation.transfert, 15000, DateTime(2026, 11, 29), vers: 'epargne', calebasse: 'cote')],
    );
    final b = calculerBilan(d, DateTime(2026, 12, 10))!;
    expect(b.calebasses.firstWhere((e) => e.calebasse.id == 'cote').reste, 0);
    final s = Synthese(d, Periode(DateTime(2026, 11), DateTime(2026, 12)), DateTime(2026, 12, 10));
    expect((s.depenses, s.epargnePlacee), (0, 15000));
    expect((Livre.de(d).epargne, Livre.de(d).courant), (15000, 85000));
  });

  test('tontine : cotiser n’appauvrit pas, recevoir n’enrichit pas', () {
    final t = Tontine(id: 't', nom: 'Bureau', cotisation: 10000, rythme: Rythme.mensuel, debut: DateTime(2026, 8, 5), parts: 5, monTour: 3);
    final d = Donnees(comptes: [especes.copyWith(soldeInitial: 100000)], tontines: [t], operations: [
      op(TypeOperation.tontine, 50000, DateTime(2026, 10, 5), tontine: 't', entrant: true),
      for (final m in [10, 9, 8]) op(TypeOperation.tontine, 10000, DateTime(2026, m, 5), tontine: 't', echeanceDate: DateTime(2026, m, 5)),
    ]);
    final s = SuiviTontine(t, Livre.de(d));
    expect((s.position, t.cagnotte), (-20000, 50000));
    expect(Patrimoine(d).net, 100000);
    expect(s.tourEnCours(DateTime(2026, 11, 2)), 4);
    expect([for (var i = 1; i <= 5; i++) s.cotisationFaite(i)], [true, true, true, false, false]);
    final a = Synthese(d, Periode(DateTime(2026, 8), DateTime(2026, 11)), DateTime(2026, 11, 2));
    expect((a.revenus, a.depenses), (0, 0));
  });

  test('tontine commencée avant Arzèka : les tours passés comptent, sans inventer d’opérations', () {
    final t = Tontine(
        id: 't', nom: 'Quartier', cotisation: 10000, rythme: Rythme.mensuel, debut: DateTime(2026, 6, 5), parts: 10, monTour: 2, dejaMis: 60000, dejaRecu: 100000);
    final d = Donnees(comptes: [especes.copyWith(soldeInitial: 80000)], tontines: [t], operations: [
      op(TypeOperation.tontine, 10000, DateTime(2026, 12, 5), tontine: 't', echeanceDate: DateTime(2026, 12, 5)),
    ]);
    final s = SuiviTontine(t, Livre.de(d));
    expect((s.cotise, s.recu, s.position), (70000, 100000, -30000));
    expect([for (var i = 1; i <= 8; i++) s.cotisationFaite(i)], [true, true, true, true, true, true, true, false]);
    // Rien d'avant Arzèka n'est réclamé, et ce qu'elle doit encore au groupe pèse sur ce qu'elle possède.
    expect(attendus(d, DateTime(2026, 12, 10), DateTime(2027, 1, 31)).map((a) => a.date), [DateTime(2027, 1, 5)]);
    expect(Patrimoine(d).net, 70000 - 30000);
    expect(Tontine.depuisJson(t.versJson()).versJson(), t.versJson());
  });

  group('échéances', () {
    final e = Echeance(id: 'net', libelle: 'Internet', montant: 5000, rythme: Rythme.mensuel, debut: DateTime(2026, 10, 31));

    test('attendues jusqu’à confirmation, une seule fois par date', () {
      final d = Donnees(comptes: [especes], echeances: [e]);
      List<DateTime> dates(Donnees d) => [for (final a in attendus(d, DateTime(2026, 11, 20), DateTime(2026, 12, 31))) a.date];
      expect(dates(d), [DateTime(2026, 10, 31), DateTime(2026, 11, 30), DateTime(2026, 12, 31)]);
      expect(Livre.de(d).tresorerie, 0);
      final confirmee = d.copyWith(operations: [op(TypeOperation.depense, 5000, DateTime(2026, 11, 2), echeance: 'net', echeanceDate: DateTime(2026, 10, 31))]);
      expect(dates(confirmee), [DateTime(2026, 11, 30), DateTime(2026, 12, 31)]);
      final sautee = d.copyWith(echeances: [e.copyWith(ignorees: [DateTime(2026, 11, 30)])]);
      expect(dates(sautee), [DateTime(2026, 10, 31), DateTime(2026, 12, 31)]);
    });

    test('le 31 tient compte des mois courts et des années bissextiles', () {
      final d = [for (final x in datesDuRythme(DateTime(2027, 12, 31), Rythme.mensuel, DateTime(2028, 1), DateTime(2028, 4, 30))) x];
      expect(d, [DateTime(2028, 1, 31), DateTime(2028, 2, 29), DateTime(2028, 3, 31), DateTime(2028, 4, 30)]);
    });
  });

  group('analyses', () {
    final maintenant = DateTime(2026, 12, 10, 20);
    final awa = exempleAwa(maintenant, mois: 36);

    test('les totaux sur 3, 6, 12 et 24 mois égalent la somme des opérations', () {
      for (final duree in [Duree.mois, Duree.trimestre, Duree.semestre, Duree.an, Duree.deuxAns, Duree.troisAns]) {
        final p = Periode.de(duree, awa, maintenant);
        final s = Synthese(awa, p, maintenant);
        final ops = awa.operations.where((o) => p.contient(o.date));
        expect(s.nombre, ops.length);
        expect(s.depenses, ops.fold(0, (t, o) => t + depenseDe(o)));
        expect(s.revenus, ops.fold(0, (t, o) => t + revenuDe(o)));
        expect(s.parCalebasse.values.fold(0, (a, b) => a + b), s.depenses);
        expect(s.parJour.values.fold(0, (a, b) => a + b), s.depenses);
        expect(s.parMois.fold(0, (t, m) => t + m.depenses), s.depenses);
        expect(s.parMois.length, duree.nombreDeMois);
        expect(s.incomplete, isTrue, reason: 'décembre n’est pas fini');
      }
    });

    test('la trésorerie de fin de mois raconte la même histoire que les soldes', () {
      final s = Synthese(awa, Periode.de(Duree.troisAns, awa, maintenant), maintenant);
      expect(s.parMois.last.tresorerieFin, Livre.de(awa).tresorerie);
      for (var i = 1; i < s.parMois.length; i++) {
        final m = s.parMois[i];
        final prets = awa.operations.where((o) => o.date.year == m.mois.year && o.date.month == m.mois.month).fold(0, (t, o) {
          var v = 0;
          surLesComptes(o, (_, x) => v += x);
          return t + v - revenuDe(o) + depenseDe(o);
        });
        expect(m.tresorerieFin - s.parMois[i - 1].tresorerieFin, m.excedent + prets);
      }
    });

    test('dix jours de décembre se comparent à dix jours de novembre', () {
      final p = Periode.de(Duree.mois, awa, maintenant);
      final avant = p.precedente(Duree.mois, awa, maintenant);
      expect((avant.debut, avant.fin), (DateTime(2026, 11), DateTime(2026, 11, 11)));
      final semaine = Periode.de(Duree.semaine, awa, maintenant);
      expect((semaine.debut, semaine.jours), (DateTime(2026, 12, 4), 7));
      expect(semaine.precedente(Duree.semaine, awa, maintenant).debut, DateTime(2026, 11, 27));
    });

    test('pas de pourcentage sans base, ni de taux d’épargne sans revenu', () {
      expect(variation(0, 5000), isNull);
      expect(variation(20000, 23000), 1500);
      final vide = Synthese(const Donnees(), Periode(DateTime(2026), DateTime(2027)), maintenant);
      expect((vide.tauxEpargne, vide.premiereDonnee), (null, null));
    });

    test('les observations citent leur base et ne plantent pas sans données', () {
      final liste = observer(awa, Duree.mois, maintenant);
      expect(liste, isNotEmpty);
      for (final o in liste) {
        expect(o.base.trim(), isNotEmpty);
      }
      expect(observer(mois(debut: DateTime(2026, 12, 10)), Duree.an, maintenant), isA<List<Observation>>());
      // Le jour de la paie, une seule journée vécue : aucun pourcentage.
      expect(observer(awa, Duree.cycle, DateTime(2026, 11, 28, 12)).where((o) => o.calebasseId != null), isEmpty);
    });

    test('le solde du mois égale toujours l’argent des comptes courants', () {
      for (var i = 0; i < 400; i += 9) {
        final jourVu = plusJours(maintenant, -i);
        final d = awa.copyWith(operations: [for (final o in awa.operations) if (!o.date.isAfter(jourVu)) o]);
        expect(calculerBilan(d, jourVu)!.resteDuMois, Livre.de(d).courant, reason: 'le $jourVu');
      }
    });
  });

  group('les sous-points d’une calebasse', () {
    final debut = DateTime(2026, 11, 28), le = DateTime(2026, 12, 10, 18);
    Donnees avec(List<Operation> ops, {int recu = 70000, List<SousPoint> points = const [essence, nourriture]}) {
      final d = mois(debut: debut, operations: ops, repartition: {'poche': recu});
      return d.copyWith(calebasses: [...d.calebasses, poche], sousPoints: points);
    }

    EtatCalebasse etat(Donnees d) => calculerBilan(d, le)!.calebasses.firstWhere((e) => e.calebasse.id == 'poche');

    test('70 000 F dont 20 000 d’essence et 50 000 de nourriture : chacun a son reste, et la somme fait la calebasse', () {
      final e = etat(avec([
        op(TypeOperation.depense, 3000, DateTime(2026, 12, 2), calebasse: 'poche', point: 'essence'),
        op(TypeOperation.depense, 12000, DateTime(2026, 12, 3), calebasse: 'poche', point: 'nourriture'),
        op(TypeOperation.depense, 1000, DateTime(2026, 12, 4), calebasse: 'poche'),
      ]));
      expect([for (final x in e.sousPoints) (x.prevu, x.depense, x.reste)], [(20000, 3000, 17000), (50000, 12000, 38000)]);
      expect((e.nonPrecise!.prevu, e.nonPrecise!.depense), (0, 1000));
      expect(e.reste, 54000);
      expect(e.sousPoints.fold(0, (s, x) => s + x.reste) + e.nonPrecise!.reste, e.reste);
    });

    test('rien de plus à dire quand tout est précisé ; sinon la différence se montre', () {
      expect(etat(avec(const [])).nonPrecise, isNull);
      expect(etat(avec(const [], points: const [essence])).nonPrecise!.prevu, 50000);
      expect(etat(avec(const [], points: const [])).nonPrecise, isNull);
    });

    test('50 000 F reçus au lieu de 70 000 : 14 000 et 36 000, et jamais un franc de plus ou de moins', () {
      expect([for (final x in etat(avec(const [], recu: 50000)).sousPoints) x.prevu], [14000, 36000]);
      for (final recu in const [0, 499, 10000, 69999, 70000, 90000]) {
        final parts = partsDesSousPoints(const [essence, nourriture], recu);
        expect(parts.values.fold(0, (a, b) => a + b), recu < 70000 ? recu : 70000, reason: '$recu');
      }
      expect(partsDesSousPoints(const [essence], -5000), {'essence': 0});
      expect(partsDesSousPoints(const [], 5000), isEmpty);
    });

    test('un remboursement revient dans son sous-point', () {
      final e = etat(avec([
        op(TypeOperation.remboursement, 1000, DateTime(2026, 12, 5), calebasse: 'poche', point: 'essence', origine: 'plein'),
        op(TypeOperation.depense, 3000, DateTime(2026, 12, 2), calebasse: 'poche', point: 'essence', identifiant: 'plein'),
      ]));
      expect(e.sousPoints.first.reste, 18000);
    });

    test('un sous-point retiré reste dans le mois où il a servi, et sa part redevient « sans précision »', () {
      final e = etat(avec([op(TypeOperation.depense, 3000, DateTime(2026, 12, 2), calebasse: 'poche', point: 'essence')], points: [essence.copyWith(archive: true), nourriture]));
      expect([for (final x in e.sousPoints) (x.point!.id, x.prevu, x.depense)], [('nourriture', 50000, 0), ('essence', 0, 3000)]);
      expect(e.nonPrecise!.prevu, 20000);
    });

    test('les dépenses d’une période disent aussi leurs sous-points', () {
      final d = avec([
        op(TypeOperation.depense, 3000, DateTime(2026, 12, 2), calebasse: 'poche', point: 'essence'),
        op(TypeOperation.depense, 1000, DateTime(2026, 12, 4), calebasse: 'poche'),
      ]);
      final x = Depenses(d, Periode(DateTime(2026, 12), DateTime(2027)), le);
      expect(x.parCalebasse['poche'], 4000);
      expect(x.parSousPoint, {'essence': 3000});
    });
  });

  group('la machine à remonter le mois', () {
    // Paie de 100 000 F le 28 novembre ; 2 000 F de marché chaque jour du 28 novembre au 9 décembre ; loyer pas encore payé.
    final debut = DateTime(2026, 11, 28), le = DateTime(2026, 12, 10, 9);
    final d = mois(debut: debut, operations: [
      for (var i = 0; i < 12; i++) op(TypeOperation.depense, 2000, DateTime(2026, 11, 28 + i, 12), calebasse: 'marche', note: i.isEven ? 'Riz' : 'Pain'),
    ]);

    test('rejouer sans le marché : 24 000 F de plus au soir du 9 décembre, et rien ne change sans levier', () {
      final p = Periode(debut, DateTime(2026, 12, 28));
      final vrai = Rejeu(d, p, le, const {});
      expect(vrai.rejoue, vrai.reel);
      expect(vrai.reel.last, Livre.de(d).courant, reason: 'le dernier soir vécu est l’argent d’aujourd’hui');
      final sans = Rejeu(d, p, le, {const SansCalebasse('marche')});
      expect(sans.garde, 24000);
      expect(Rejeu(d, p, le, {const SansLibelle('riz')}).garde, 12000);
      expect(Rejeu(d, p, le, {SansJour(DateTime(2026, 12, 5).weekday)}).garde, 4000, reason: 'deux samedis dans la période');
    });

    test('une dépense partagée ne rend que la part retirée', () {
      final part = op(TypeOperation.depense, 5000, DateTime(2026, 12, 9, 18), parts: {'marche': 3000, 'loyer': 2000});
      expect(retire(part, {const SansCalebasse('marche')}, Livre.de(d)), 3000);
      expect(retire(part, {SansJour(part.date.weekday)}, Livre.de(d)), 3000, reason: 'le loyer est une charge fixe');
    });

    test('un coup dur : 76 000 F, 40 000 de loyer à payer, 2 000 F par jour ; on tient pile jusqu’à la paie, et cinq jours de retard font manquer', () {
      final s = simulerCoupDur(d, le, const CoupDur())!;
      expect((s.rythme, s.depart, s.paie), (2000, 76000, DateTime(2026, 12, 28)));
      expect(s.argent.first, 34000);
      expect((s.tient, s.marge), (true, 0));
      final tard = simulerCoupDur(d, le, const CoupDur(retard: 5))!;
      expect((tard.tient, tard.tientJusqua, tard.paie), (false, DateTime(2026, 12, 27), DateTime(2027, 1, 2)));
      final panne = simulerCoupDur(d, le, const CoupDur(depense: 10000))!;
      expect([for (var i = 0; i < s.argent.length; i++) s.argent[i] - panne.argent[i]].toSet(), {10000});
      expect(panne.tientJusqua, DateTime(2026, 12, 22));
    });
  });

  test('une projection ne change pas les données et annonce sa base', () {
    final maintenant = DateTime(2026, 12, 10, 20);
    final awa = exempleAwa(maintenant);
    final avant = Livre.de(awa).tresorerie;
    final p = projeter(awa, const Scenario(id: 's', nom: 'Sans salaire', mois: 24, salaire: -10000), maintenant);
    expect(p.mois.length, 24);
    expect(p.premierMoisSousZero, isNotNull);
    expect(p.base, contains('6'));
    expect(Livre.de(awa).tresorerie, avant);
    final neutre = projeter(awa, const Scenario(id: 'n', nom: 'Rien ne change', mois: 1), maintenant);
    final m = neutre.mois.single;
    expect(m.tresorerie, avant + m.entrees - m.sorties);
  });

  test('objectif : effort mensuel, rythme observé et mois restants', () {
    final o = Objectif(id: 'x', nom: 'Moto', icone: 'moto', cible: 300000, creeLe: DateTime(2026, 6), pour: DateTime(2027, 6, 10));
    final d = Donnees(objectifs: [o], allocations: [
      for (final m in [10, 11, 12]) Allocation(id: 'a$m', objectifId: 'x', montant: 20000, date: DateTime(2026, m, 1)),
    ]);
    final s = SuiviObjectif(o, Livre.de(d));
    final le = DateTime(2026, 12, 10);
    expect((s.alloue, s.reste, s.effortMensuel(le)), (60000, 240000, 40000));
    expect((s.rythme(le), s.moisRestants(le)), (20000, 12));
  });
}
