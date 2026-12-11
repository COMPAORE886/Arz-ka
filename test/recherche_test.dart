import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/habitudes.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/recherche.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

void main() {
  final d = mois(debut: DateTime(2026, 11, 28), operations: [
    op(TypeOperation.depense, 2500, DateTime(2026, 12, 3), calebasse: 'marche', note: 'Riz gras #amis'),
    op(TypeOperation.depense, 25000, DateTime(2026, 12, 2), calebasse: 'loyer', note: 'Électricité'),
    op(TypeOperation.transfert, 9000, DateTime(2026, 12, 1), compte: 'banque', vers: 'mobile'),
    op(TypeOperation.depense, 4000, DateTime(2026, 11, 30), parts: {'marche': 1000, 'loyer': 3000}, note: 'Courses'),
  ]);
  List<int> trouver(Filtre f) => [for (final o in filtrer(d, f)) o.montant];

  test('les accents, les majuscules et l’ordre des mots n’empêchent pas de trouver', () {
    expect(trouver(const Filtre(texte: 'ELECTRICITE')), [25000]);
    expect(trouver(const Filtre(texte: 'gras riz')), [2500]);
    expect(trouver(const Filtre(texte: '#amis')), [2500]);
    expect(trouver(const Filtre(texte: 'riz introuvable')), isEmpty);
  });

  test('un montant se cherche avec ou sans espace', () {
    expect(trouver(const Filtre(texte: '2 500')), [2500, 25000]);
    expect(trouver(const Filtre(texte: '25000')), [25000]);
  });

  test('une calebasse trouve aussi sa part d’une dépense partagée, un compte ses transferts reçus', () {
    expect(trouver(const Filtre(calebasseId: 'marche')), [2500, 4000]);
    expect(trouver(const Filtre(compteId: 'mobile')), [9000]);
    expect(trouver(const Filtre(types: {TypeOperation.transfert, TypeOperation.salaire})), [9000, 100000]);
  });

  test('la fin d’une période n’est pas comprise', () {
    expect(trouver(Filtre(debut: DateTime(2026, 12, 1), fin: DateTime(2026, 12, 3))), [25000, 9000]);
  });

  test('habitudes : au moins trois fois en trois mois, les plus fréquentes d’abord', () {
    final le = DateTime(2026, 12, 10, 18);
    final h = habitudes(exempleAwa(le), le);
    expect(h, isNotEmpty);
    expect(h.every((x) => x.fois >= 3), isTrue);
    expect([for (final x in h) x.fois], [...h.map((x) => x.fois)]..sort((a, b) => b.compareTo(a)));
    expect(habitudes(d, le), isEmpty);
  });
}
