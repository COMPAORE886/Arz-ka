import 'package:arzeka/domaine/calculs.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/recherche.dart';
import 'package:arzeka/domaine/verifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

void main() {
  const points = [
    SousPoint(id: 'midi', calebasseId: 'marche', nom: 'Repas de midi', prevu: 36000),
    SousPoint(id: 'samedi', calebasseId: 'marche', nom: 'Marché du samedi', prevu: 11000, ordre: 1),
  ];

  group('parts des sous-points', () {
    test('tout rentre quand la calebasse a reçu au moins la somme des sous-points', () {
      expect(partsDesSousPoints(points, 50000), {'midi': 36000, 'samedi': 11000});
    });

    test('reçu moins que prévu : chacun baisse par tranches de 500 F, le reliquat au plus gros', () {
      final r = partsDesSousPoints(points, 30000);
      expect(r, {'midi': 23000, 'samedi': 7000});
      expect(r.values.fold(0, (a, b) => a + b), 30000);
    });

    test('rien reçu, rien réparti', () {
      expect(partsDesSousPoints(points, 0), {'midi': 0, 'samedi': 0});
    });
  });

  group('le bilan par sous-point', () {
    test('ce qui est dépensé va à son sous-point, et le reste sans précision', () {
      final d = mois(debut: DateTime(2026, 11, 28), operations: [
        op(TypeOperation.depense, 5000, DateTime(2026, 12, 2, 12), calebasse: 'marche', point: 'midi'),
        op(TypeOperation.depense, 3000, DateTime(2026, 12, 3, 12), calebasse: 'marche'),
      ]).copyWith(sousPoints: const [
        SousPoint(id: 'midi', calebasseId: 'marche', nom: 'Midi', prevu: 20000),
        SousPoint(id: 'soir', calebasseId: 'marche', nom: 'Soir', prevu: 10000),
      ]);
      final marche = calculerBilan(d, DateTime(2026, 12, 10))!.calebasses.firstWhere((e) => e.calebasse.id == 'marche');
      expect(marche.depense, 8000);
      final midi = marche.sousPoints.firstWhere((x) => x.point!.id == 'midi');
      expect((midi.prevu, midi.depense, midi.reste), (20000, 5000, 15000));
      // Les 3 000 F sans sous-point deviennent « sans précision ».
      expect(marche.nonPrecise?.point, isNull);
      expect(marche.nonPrecise?.depense, 3000);
    });
  });

  group('deviner le sous-point d’une note', () {
    const sp = [
      SousPoint(id: 'essence', calebasseId: 'marche', nom: 'Essence'),
      SousPoint(id: 'resto', calebasseId: 'marche', nom: 'Restaurant'),
    ];

    test('par son nom cité dans la note', () {
      final d = mois(debut: DateTime(2026, 11, 28)).copyWith(sousPoints: sp);
      expect(sousPointDevine(d, 'marche', 'Essence pour la moto')?.id, 'essence');
      expect(sousPointDevine(d, 'marche', 'Un bonbon'), isNull);
    });

    test('sinon, celui d’une dépense passée écrite pareil', () {
      final d = mois(debut: DateTime(2026, 11, 28), operations: [
        op(TypeOperation.depense, 2000, DateTime(2026, 12, 1), calebasse: 'marche', point: 'resto', note: 'Chez Issa'),
      ]).copyWith(sousPoints: sp);
      expect(sousPointDevine(d, 'marche', 'chez issa')?.id, 'resto');
    });

    test('rien à deviner dans une calebasse sans sous-points', () {
      final d = mois(debut: DateTime(2026, 11, 28)).copyWith(sousPoints: sp);
      expect(sousPointDevine(d, 'loyer', 'Essence'), isNull);
    });
  });

  test('filtrer par sous-point, et chercher son nom', () {
    final d = mois(debut: DateTime(2026, 11, 28), operations: [
      op(TypeOperation.depense, 2000, DateTime(2026, 12, 2), calebasse: 'marche', point: 'midi', note: 'Riz'),
      op(TypeOperation.depense, 1500, DateTime(2026, 12, 3), calebasse: 'marche', note: 'Pain'),
    ]).copyWith(sousPoints: const [SousPoint(id: 'midi', calebasseId: 'marche', nom: 'Repas de midi')]);
    expect([for (final o in filtrer(d, const Filtre(calebasseId: 'marche', sousPointId: 'midi'))) o.montant], [2000]);
    expect([for (final o in filtrer(d, const Filtre(texte: 'repas de midi'))) o.montant], [2000]);
  });

  test('un sous-point doit appartenir à sa calebasse, et jamais sur une dépense partagée', () {
    final d = mois(debut: DateTime(2026, 11, 28)).copyWith(sousPoints: const [SousPoint(id: 'midi', calebasseId: 'marche', nom: 'Midi')]);
    final le = DateTime(2026, 12, 10), date = DateTime(2026, 12, 2, 12);
    expect(() => verifierOperation(d, op(TypeOperation.depense, 1000, date, calebasse: 'marche', point: 'midi'), le), returnsNormally);
    expect(() => verifierOperation(d, op(TypeOperation.depense, 1000, date, calebasse: 'loyer', point: 'midi'), le), throwsA(isA<Refus>()));
    expect(() => verifierOperation(d, op(TypeOperation.depense, 1000, date, point: 'midi', parts: {'marche': 600, 'loyer': 400}), le), throwsA(isA<Refus>()));
  });
}
