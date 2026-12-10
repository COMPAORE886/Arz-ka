import 'package:boucle/domaine/calculs.dart';
import 'package:boucle/domaine/depart.dart';
import 'package:boucle/domaine/format.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:flutter_test/flutter_test.dart';

const quotidien = Calebasse(id: 'q', nom: 'Marché', icone: 'panier', genre: Genre.quotidien, prevu: 30000, ordre: 0);
const loyer = Calebasse(id: 'l', nom: 'Loyer', icone: 'maison', genre: Genre.chargeFixe, prevu: 40000, ordre: 1);

Donnees mois({required DateTime debut, List<Operation> operations = const [], int salaire = 100000}) => Donnees(
      reglages: const Reglages(salaireHabituel: 100000, jourDePaie: 28),
      calebasses: const [quotidien, loyer],
      cycles: [Cycle(id: 'c', debut: debut, salaire: salaire, repartition: const {'q': 30000, 'l': 40000})],
      operations: operations,
    );

Operation depense(DateTime date, int montant, [String calebasse = 'q']) =>
    Operation(id: '${date.toIso8601String()}$montant$calebasse', type: TypeOperation.depense, montant: montant, date: date, calebasseId: calebasse);

void main() {
  group('dates de paie', () {
    test('le 31 devient le dernier jour des mois courts', () {
      expect(datePaie(2027, 2, 31), DateTime(2027, 2, 28));
      expect(datePaie(2028, 2, 31), DateTime(2028, 2, 29));
      expect(datePaie(2026, 4, 31), DateTime(2026, 4, 30));
    });

    test('la paie suivante passe au mois et à l’année d’après', () {
      expect(paieSuivante(DateTime(2026, 12, 10), 28), DateTime(2026, 12, 28));
      expect(paieSuivante(DateTime(2026, 12, 28), 28), DateTime(2027, 1, 28));
      expect(paieSuivante(DateTime(2026, 12, 29, 18), 28), DateTime(2027, 1, 28));
    });

    test('la dernière paie, pour démarrer un premier cycle', () {
      expect(dernierePaie(DateTime(2026, 12, 10), 28), DateTime(2026, 11, 28));
      expect(dernierePaie(DateTime(2026, 12, 28), 28), DateTime(2026, 12, 28));
      expect(dernierePaie(DateTime(2027, 1, 5), 28), DateTime(2026, 12, 28));
    });

    test('l’écart en jours ignore l’heure', () {
      expect(ecartJours(DateTime(2026, 12, 10, 23), DateTime(2026, 12, 28, 1)), 18);
    });
  });

  group('chiffre du jour', () {
    test('le quotidien restant divisé par les jours jusqu’à la paie', () {
      // Cycle du 28/11 au 28/12 ; le 10/12 au matin, 12 000 F de quotidien déjà dépensés : 18 000 F pour 18 jours.
      final d = mois(debut: DateTime(2026, 11, 28), operations: [depense(DateTime(2026, 12, 2, 12), 12000)]);
      final b = calculerBilan(d, DateTime(2026, 12, 10, 8))!;
      expect(b.joursRestants, 18);
      expect(b.partDuJour, 1000);
      expect(b.disponibleAujourdhui, 1000);
      expect(b.prochainePaie, DateTime(2026, 12, 28));
    });

    test('une dépense du jour diminue le disponible, sans toucher la part du jour', () {
      final d = mois(debut: DateTime(2026, 11, 28), operations: [
        depense(DateTime(2026, 12, 2, 12), 12000),
        depense(DateTime(2026, 12, 10, 12), 1500),
      ]);
      final b = calculerBilan(d, DateTime(2026, 12, 10, 18))!;
      expect(b.partDuJour, 1000);
      expect(b.disponibleAujourdhui, -500);
      expect(b.resteQuotidien, 16500);
    });

    test('le loyer n’entre pas dans le chiffre du jour mais reste à payer', () {
      final d = mois(debut: DateTime(2026, 11, 28), operations: [depense(DateTime(2026, 11, 29, 9), 15000, 'l')]);
      final b = calculerBilan(d, DateTime(2026, 12, 10))!;
      expect(b.partDuJour, 30000 ~/ 18);
      expect(b.aPayer, 25000);
      expect(b.depenses, 15000);
      expect(b.resteDuMois, 85000);
    });

    test('l’argent non réparti est signalé', () {
      final b = calculerBilan(mois(debut: DateTime(2026, 11, 28)), DateTime(2026, 12, 10))!;
      expect(b.nonReparti, 30000);
    });

    test('les dépenses d’un autre cycle ne comptent pas', () {
      final d = mois(debut: DateTime(2026, 11, 28), operations: [depense(DateTime(2026, 11, 20), 9000)]);
      expect(calculerBilan(d, DateTime(2026, 12, 10))!.depenses, 0);
    });

    test('une paie en retard laisse un chiffre du jour utile', () {
      final b = calculerBilan(mois(debut: DateTime(2026, 11, 28)), DateTime(2026, 12, 29))!;
      expect(b.paieEnRetard, isTrue);
      expect(b.joursRestants, 1);
    });
  });

  group('projection', () {
    test('au rythme des sept derniers jours', () {
      final ops = [for (var i = 1; i <= 7; i++) depense(DateTime(2026, 12, 10 - i, 12), 2000)];
      final b = calculerBilan(mois(debut: DateTime(2026, 11, 28), operations: ops), DateTime(2026, 12, 10))!;
      expect(b.moyenne7Jours, 2000);
      // 30 000 − 14 000 = 16 000 F restants ; 17 jours après aujourd'hui à 2 000 F : il manquerait 18 000 F.
      expect(b.soldeProjete, 16000 - 34000);
      expect(b.jourDeManque, DateTime(2026, 12, 19));
    });

    test('pas de projection le jour même de la paie', () {
      final b = calculerBilan(mois(debut: DateTime(2026, 12, 10)), DateTime(2026, 12, 10, 9))!;
      expect(b.moyenne7Jours, isNull);
      expect(b.jourDeManque, isNull);
    });
  });

  group('répartition proposée', () {
    test('ramenée au salaire et arrondie à 500 F, sans le dépasser', () {
      final r = proposerRepartition(calebassesProposees, 150000);
      expect(r.values.every((v) => v % 500 == 0), isTrue);
      expect(r.values.fold(0, (a, b) => a + b), lessThanOrEqualTo(150000));
      expect(r['loyer'], 36000);
    });
  });

  group('exemple d’Awa', () {
    test('un mois cohérent, toujours daté d’aujourd’hui', () {
      final maintenant = DateTime(2026, 12, 10, 18);
      final d = exempleAwa(maintenant);
      final b = calculerBilan(d, maintenant)!;
      expect(b.cycle.debut, DateTime(2026, 11, 28));
      expect(b.revenus, 185000);
      expect(b.nonReparti, 0);
      expect(d.operations.every((o) => !o.date.isAfter(maintenant)), isTrue);
      expect(b.partDuJour, greaterThan(0));
    });

    test('les données passent par le JSON sans perte', () {
      final d = exempleAwa(DateTime(2026, 12, 10, 18));
      final relu = Donnees.depuisJson(d.versJson());
      expect(relu.operations.length, d.operations.length);
      expect(calculerBilan(relu, DateTime(2026, 12, 10, 18))!.depenses, calculerBilan(d, DateTime(2026, 12, 10, 18))!.depenses);
    });
  });

  group('mise en forme', () {
    test('francs CFA à la française', () {
      expect(fcfa(185000), '185\u00A0000\u00A0F');
      expect(fcfa(-1200), '−1\u00A0200\u00A0F');
      expect(fcfa(0), '0\u00A0F');
    });
  });
}
