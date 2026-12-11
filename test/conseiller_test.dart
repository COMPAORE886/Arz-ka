/// L'analyse des dépenses et le conseiller : des totaux qui s'accordent, des conseils qui disent vrai.
library;

import 'package:boucle/domaine/analyses.dart';
import 'package:boucle/domaine/calculs.dart';
import 'package:boucle/domaine/conseiller.dart';
import 'package:boucle/domaine/depenses.dart';
import 'package:boucle/domaine/engagements.dart';
import 'package:boucle/domaine/exemple.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/domaine/questions.dart';
import 'package:boucle/domaine/regles.dart';
import 'package:boucle/donnees/depot.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'outils.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  final le = DateTime(2026, 12, 10, 9, 30);
  final awa = exempleAwa(le);

  /// Des mois de paie ouverts le 28, payés [salaire], avec les opérations voulues.
  Donnees vie({
    int nombre = 4,
    int salaire = 100000,
    Map<String, int> repartition = const {'marche': 60000, 'loyer': 40000},
    List<Operation> operations = const [],
    List<Dette> dettes = const [],
    List<Echeance> echeances = const [],
  }) {
    final debuts = [for (var i = nombre; i >= 0; i--) plusMois(DateTime(2026, 11, 28), -i)];
    return Donnees(
      reglages: Reglages(salaireHabituel: salaire, jourDePaie: 28),
      comptes: [especes, banque, mobile, epargne],
      calebasses: const [marche, loyer, cote],
      cycles: [for (final (i, d) in debuts.indexed) Cycle(id: 'c$i', debut: d, apport: 0, repartition: repartition)],
      operations: [for (final d in debuts) op(TypeOperation.salaire, salaire, d), ...operations]..sort((a, b) => b.date.compareTo(a.date)),
      dettes: dettes,
      echeances: echeances,
    );
  }

  group('dépenses', () {
    test('chaque découpe redonne le même total que le bilan', () {
      int somme(Iterable<int> v) => v.fold(0, (a, b) => a + b);
      for (final duree in Duree.values) {
        final periode = Periode.de(duree, awa, le);
        final x = Depenses(awa, periode, le);
        expect(x.total, Synthese(awa, periode, le).depenses, reason: duree.name);
        expect(somme(x.parGenre.values), x.total);
        expect(somme(x.parCalebasse.values), x.total);
        expect(somme(x.parCompte.values), x.total);
        expect(somme(x.parJour.values), x.total);
        expect(somme([for (final m in x.parMois.values) ...m.values]), x.total);
        expect(x.cumul.last, x.total);
        expect(somme(x.parSemaine), somme(x.grosses.map((g) => g.$2)));
      }
    });

    test('les filtres se complètent', () {
      final p = Periode.de(Duree.trimestre, awa, le);
      int total([FiltreDepenses f = const FiltreDepenses()]) => Depenses(awa, p, le, filtre: f).total;
      expect([for (final g in Genre.values) total(FiltreDepenses(genre: g))].fold(0, (a, b) => a + b), total());
      expect([for (final c in awa.comptes) total(FiltreDepenses(compteId: c.id))].fold(0, (a, b) => a + b), total());
      expect(total(const FiltreDepenses(sansFixes: true)), total() - total(const FiltreDepenses(genre: Genre.chargeFixe)));
    });

    test('reculer d’une période ne laisse ni trou ni recouvrement', () {
      for (final duree in Duree.values) {
        for (var n = 0; n < 3; n++) {
          expect(periodeReculee(duree, awa, le, n + 1)!.fin, periodeReculee(duree, awa, le, n)!.debut, reason: '${duree.name} $n');
        }
      }
    });

    test('un remboursement diminue sa calebasse, et une part ne compte que chez elle', () {
      final d = vie(operations: [
        op(TypeOperation.depense, 9000, DateTime(2026, 12, 1, 12), parts: const {'marche': 5000, 'loyer': 4000}),
        op(TypeOperation.remboursement, 2000, DateTime(2026, 12, 2, 12), calebasse: 'marche'),
      ]);
      final x = Depenses(d, Periode.de(Duree.mois, d, le), le);
      expect(x.parCalebasse, {'marche': 3000, 'loyer': 4000});
      expect(x.total, 7000);
    });

    test('ce qui revient chaque mois se remarque, sauf si c’est déjà une échéance', () {
      final ops = [for (var i = 0; i < 4; i++) op(TypeOperation.depense, 6000 + i * 100, plusMois(DateTime(2026, 11, 20), -i).add(const Duration(hours: 18)), calebasse: 'marche', note: 'Abonnement télé')];
      final r = recurrentes(vie(operations: ops), le).single;
      expect((r.libelle, r.rythme, r.prochaine, r.calebasseId), ('Abonnement télé', Rythme.mensuel, DateTime(2026, 12, 20), 'marche'));
      final connue = vie(operations: ops, echeances: [Echeance(id: 'e', libelle: 'Abonnement tele', montant: 6000, rythme: Rythme.mensuel, debut: DateTime(2026, 12, 20))]);
      expect(recurrentes(connue, le), isEmpty);
      // Des montants sans rapport ne font pas une habitude.
      expect(recurrentes(vie(operations: [for (final (i, o) in ops.indexed) o.copyWith(montant: 1000 * (i * i + 1))]), le), isEmpty);
    });

    test('les mois de paie terminés, calebasse par calebasse', () {
      final d = vie(operations: [op(TypeOperation.depense, 65000, DateTime(2026, 11, 5, 12), calebasse: 'marche')]);
      final v = cyclesVecus(d, le);
      expect(v, hasLength(4));
      expect(v.last.calebasses['marche'], (prevu: 60000, depense: 65000));
      expect(v.last.tenue('marche'), isFalse);
      expect(v.first.tenue('marche'), isTrue);
    });
  });

  group('les cinq appuis', () {
    int? points(Donnees d, Question q) => Sante.de(d, le).appuis.firstWhere((a) => a.question == q).points;

    test('sans histoire, pas de note inventée', () async {
      final etat = BoucleEtat(() async => DepotMemoire(), horloge: () => le);
      await etat.demarrer();
      await etat.configurer(salaire: 100000, jourDePaie: 28, calebasses: const [marche, loyer], resteAujourdhui: 50000);
      final s = Sante.de(etat.donnees, le);
      expect([for (final a in s.appuis) if (a.points == null) a.question], [Question.vivre, Question.matelas, Question.tenir]);
      expect(s.total, isNull);
    });

    test('garder un cinquième de ses revenus vaut vingt, tout dépenser vaut huit', () {
      List<Operation> depenser(int montant) => [for (final m in [9, 10, 11]) op(TypeOperation.depense, montant, DateTime(2026, m, 10, 12), calebasse: 'marche')];
      expect(points(vie(operations: depenser(80000)), Question.vivre), 20);
      expect(points(vie(operations: depenser(100000)), Question.vivre), 8);
      expect(points(vie(operations: depenser(130000)), Question.vivre), 0);
    });

    test('zéro dette vaut vingt, un cinquième du revenu en vaut dix', () {
      expect(points(vie(), Question.dettes), 20);
      Dette dette(int mensualite) =>
          Dette(id: 'x', avec: 'Caisse', sens: SensDette.jeDois, capital: 300000, debut: DateTime(2026, 8, 1), mensualite: mensualite, premiereEcheance: DateTime(2027, 1, 5));
      expect(points(vie(dettes: [dette(20000)]), Question.dettes), 10);
      expect(points(vie(dettes: [dette(45000)]), Question.dettes), 0);
    });

    test('le chemin d’Awa, paie après paie', () {
      final c = chemin(awa, le);
      expect(c, hasLength(6));
      expect(c.every((p) => p.$2 >= 0 && p.$2 <= 100), isTrue);
      expect(c.last.$1, DateTime(2026, 11, 27));
      expect(Sante.de(awa, le).total, isNotNull);
    });
  });

  group('conseils', () {
    Iterable<String> cles(Donnees d) => conseils(d, le).map((c) => c.cle);

    test('ce qui presse passe devant, et chaque geste a de quoi s’ouvrir', () {
      for (var j = 0; j < 40; j += 3) {
        final quand = plusJours(le, j).add(const Duration(hours: 18));
        final liste = conseils(exempleAwa(quand), quand);
        final tons = [for (final c in liste) c.ton == Ton.attention ? 0 : 1];
        expect(tons, [...tons]..sort());
        expect({for (final c in liste) c.cle}, hasLength(liste.length), reason: 'une clé par conseil');
        for (final c in liste) {
          expect(c.geste == null, c.bouton == null);
          if (c.geste == Geste.creerEcheance) expect([c.libelle, c.montant, c.date, c.rythme], everyElement(isNotNull));
          if (c.geste == Geste.ajusterCalebasse) expect(c.montant! > 0 && c.id != null, isTrue);
          if (c.geste == Geste.creerObjectif) expect(c.montant! > 0 && c.libelle != null, isTrue);
        }
      }
    });

    test('Awa avait noté des heures en plus : le bulletin est à vérifier', () {
      final c = conseils(awa, le).firstWhere((c) => c.cle.startsWith('bulletin'));
      expect(c.geste, Geste.voirFiche);
      final reglee = awa.copyWith(notes: [for (final n in awa.notes) n.copyWith(faite: true)]);
      expect(cles(reglee).where((c) => c.startsWith('bulletin')), isEmpty);
    });

    test('une calebasse trop petite trois mois de suite se voit proposer sa vraie taille', () {
      const repartition = {'marche': 30000, 'loyer': 40000};
      Operation grosse(int mois) => op(TypeOperation.depense, 42300, DateTime(2026, mois, 10, 12), calebasse: 'marche');
      final c = conseils(vie(repartition: repartition, operations: [for (final m in [9, 10, 11]) grosse(m)]), le).firstWhere((c) => c.cle == 'petite-marche');
      expect(c.montant, 42500);
      expect(cles(vie(repartition: repartition, operations: [grosse(11)])), isNot(contains('petite-marche')));
    });

    test('un conseil rangé revient au bout d’un mois', () async {
      final etat = BoucleEtat(() async => DepotMemoire(awa), horloge: () => le);
      await etat.demarrer();
      final cle = cles(etat.donnees).first;
      await etat.rangerConseil(cle);
      expect(cles(etat.donnees), isNot(contains(cle)));
      expect(conseils(etat.donnees, le, tous: true).map((c) => c.cle), contains(cle));
      expect(etat.reglages!.conseilsRanges[cle], DateTime(2027, 1, 9));
      await etat.rangerConseil(cle, revenir: true);
      expect(cles(etat.donnees), contains(cle));
    });

    test('en mode discret, aucun montant ne s’échappe', () {
      for (final c in conseils(awa, le, f: (_) => '•••', tous: true)) {
        final tout = '${c.titre} ${c.pourquoi} ${c.base} ${c.bouton}'.replaceAll('1 000 F ou moins', '');
        expect(RegExp(r'\d F\b').hasMatch(tout), isFalse, reason: tout);
      }
    });
  });

  group('questions', () {
    test('un achat : ce qui est promis ne se dépense pas deux fois', () {
      final d = vie(repartition: const {'marche': 30000, 'loyer': 40000});
      final libre = argentLibre(d, le);
      expect(libre, Livre.de(d).courant - 70000);
      expect(avisAchat(d, le, libre).avis, Avis.oui);
      final petit = avisAchat(d, le, libre + 3000);
      expect(petit.avis, Avis.prudence);
      expect(petit.partApres, (30000 - 3000) ~/ calculerBilan(d, le)!.joursRestants);
      expect(avisAchat(d, le, libre + 20000).avis, Avis.attendre);
      // 100 000 F pour 20 jours ouvrés du 28 novembre au 27 décembre : 5 000 F, c'est un jour.
      expect(avisAchat(d, le, 5000).dixiemesDeJour, 10);
    });

    test('mettre de côté : ce que même le mois le plus serré laissait', () {
      final d = vie(operations: [for (final (i, m) in [9, 10, 11].indexed) op(TypeOperation.depense, 70000 + i * 8300, DateTime(2026, m, 10, 12), calebasse: 'marche')]);
      final m = miseDeCote(d, le)!;
      expect(m.serre.excedent, 13400);
      expect(m.proposee, 13000);
      expect(miseDeCote(vie(nombre: 0), le), isNull);
    });

    test('payer plus vite : des mois et des intérêts en moins', () {
      final s = SuiviDette(awa.dettes.first, Livre.de(awa));
      final g = gainEnPayantPlus(s, le, 5000)!;
      expect(g.mois > 0 && g.interets > 0, isTrue);
      expect(gainEnPayantPlus(s, le, 0), isNull);
    });

    test('l’ordre des dettes : la plus chère, puis la plus petite', () {
      Dette x(String id, int capital, int taux) => Dette(id: id, avec: id, sens: SensDette.jeDois, capital: capital, debut: DateTime(2026, 8, 1), tauxAnnuel: taux);
      final d = vie(dettes: [x('grande', 50000, 0), x('petite', 5000, 0), x('chere', 90000, 1200)]);
      expect([for (final s in ordreDesDettes(d)) s.dette.id], ['chere', 'petite', 'grande']);
    });
  });
}
