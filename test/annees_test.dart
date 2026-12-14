/// « Mes mois » : les douze cases d'une année, un mois en détail, une année comparée à la précédente.
library;

import 'package:arzeka/domaine/annees.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/regles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'outils.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  final maintenant = DateTime(2026, 12, 10, 18);
  final awa = exempleAwa(maintenant);

  test('une année : douze cases, vides avant Arzèka et après aujourd’hui, et leur somme fait l’année', () {
    final v = AnneeVue(awa, 2026, maintenant);
    expect(v.mois, hasLength(12));
    // L'histoire d'Awa commence le 28 septembre 2025 : toute l'année 2026 est connue, décembre est en cours.
    expect(v.mois.every((m) => m != null), isTrue);
    expect(v.mois.fold(0, (s, m) => s + m!.depenses), v.depense);
    expect(v.complets, hasLength(11));
    expect(v.plusCher!.depenses >= v.plusLeger!.depenses, isTrue);
    expect(v.moyenne, v.complets.fold(0, (s, m) => s + m.depenses) ~/ 11);
    final avant = AnneeVue(awa, 2025, maintenant);
    expect([for (final m in avant.mois) m == null], [...List.filled(8, true), ...List.filled(4, false)]);
    // Septembre 2025 commence le 28 : il n'est pas complet, il ne compte pas dans la moyenne.
    expect(avant.complets.map((m) => m.mois.month), [10, 11, 12]);
  });

  test('les dépenses de l’année sont celles du livre, au franc près', () {
    final v = AnneeVue(awa, 2026, maintenant);
    var attendu = 0;
    for (final o in Livre.de(awa).entre(DateTime(2026), DateTime(2027))) {
      attendu += depenseDe(o);
    }
    expect(v.depense, attendu);
    expect(v.depenses.total, attendu);
    expect(v.garde, v.revenus - v.depense);
  });

  test('deux années ne se comparent que si l’année d’avant est connue depuis le 1er janvier', () {
    expect(comparerAnnees(awa, 2026, maintenant), isNull, reason: 'Awa n’a commencé qu’en septembre 2025');
    final longue = exempleAwa(maintenant, mois: 26);
    final c = comparerAnnees(longue, 2026, maintenant)!;
    expect(c.ici, AnneeVue(longue, 2026, maintenant).depense);
    expect(c.avant, greaterThan(0));
    expect(c.variation, isNotNull);
    expect(anneesConnues(longue, maintenant), [2024, 2025, 2026]);
  });

  test('un mois : son total, ses sous-points, et le mois d’avant au même jour', () {
    final m = MoisVu(awa, DateTime(2026, 12), maintenant);
    expect(m.periode.debut, DateTime(2026, 12));
    expect(m.ici.parSousPoint.keys, containsAll(['midi', 'unites']));
    // Décembre n'est pas fini : novembre est coupé au même jour.
    expect(m.avant!.periode.fin, DateTime(2026, 11, 11));
    expect(m.variationAvant, isNotNull);
    final rien = MoisVu(mois(debut: DateTime(2026, 12, 1)), DateTime(2026, 12), maintenant);
    expect((rien.avant, rien.variationAvant), (null, null));
  });

  test('sans rien noter, une seule année et pas de chiffre inventé', () {
    final vide = mois(debut: DateTime(2026, 12, 1), salaire: 0);
    expect(anneesConnues(vide, maintenant), [2026]);
    final v = AnneeVue(vide, 2026, maintenant);
    expect((v.depense, v.moyenne, v.plusCher), (0, null, null));
    expect(premiereDonnee(const Donnees()), isNull);
  });
}
