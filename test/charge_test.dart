/// 100 000 opérations, soit des dizaines d'années de saisie : l'application doit rester utilisable.
/// Les limites sont larges, un téléphone étant plus lent que cet ordinateur ; les temps mesurés sont dans docs/VALIDATION.md.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:boucle/domaine/analyses.dart';
import 'package:boucle/domaine/calculs.dart';
import 'package:boucle/domaine/calendrier.dart';
import 'package:boucle/domaine/conseiller.dart';
import 'package:boucle/domaine/depenses.dart';
import 'package:boucle/domaine/exemple.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/domaine/recherche.dart';
import 'package:boucle/domaine/regles.dart';
import 'package:boucle/donnees/coffre.dart';
import 'package:boucle/donnees/depot_sqlite.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  test('cent mille opérations', () async {
    await initializeDateFormatting('fr');
    final maintenant = DateTime(2026, 12, 11, 10);
    final awa = exempleAwa(maintenant, mois: 60);
    final hasard = math.Random(7);
    final base = [
      ...awa.operations,
      for (var i = 0; i < 100000 - awa.operations.length; i++)
        Operation(
          id: 'c$i',
          type: TypeOperation.depense,
          montant: 50 + hasard.nextInt(40) * 50,
          date: maintenant.subtract(Duration(minutes: hasard.nextInt(60 * 24 * 1800))),
          compteId: const ['especes', 'orange', 'banque'][i % 3],
          calebasseId: const ['marche', 'transport', 'credit', 'loisirs'][i % 4],
          note: 'Dépense numéro $i',
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    final d = awa.copyWith(operations: base);
    expect(d.operations, hasLength(100000));

    final temps = <String, int>{};
    Future<T> mesurer<T>(String nom, int limiteMs, Future<T> Function() f) async {
      final c = Stopwatch()..start();
      final r = await f();
      temps[nom] = c.elapsedMilliseconds;
      expect(c.elapsedMilliseconds, lessThan(limiteMs), reason: nom);
      return r;
    }

    final dossier = Directory.systemTemp.createTempSync('boucle_charge');
    final coffre = CoffreMemoire();
    var depot = await DepotSqlite.ouvrir(dossier.path, coffre);
    await mesurer('tout écrire d’un coup', 30000, () => depot.enregistrer(const Donnees(), d));
    depot.fermer();
    final octets = File('${dossier.path}/boucle.db').lengthSync();
    final etat = BoucleEtat(() async => depot = await DepotSqlite.ouvrir(dossier.path, coffre), horloge: () => maintenant);
    await mesurer('ouvrir l’application', 10000, etat.demarrer);
    expect(etat.donnees.operations, hasLength(100000));
    await mesurer('premier bilan', 3000, () async => etat.bilan);
    await mesurer('noter une dépense', 3000, () => etat.noterDepense(montant: 500, calebasseId: 'marche'));
    await mesurer('bilan suivant', 3000, () async => etat.bilan);
    final x = etat.donnees;
    await mesurer('chercher un mot', 3000, () async => filtrer(x, const Filtre(texte: 'numéro 4242')));
    await mesurer('totaux de cinq ans', 3000, () async => Synthese(x, Periode.de(Duree.cinqAns, x, maintenant), maintenant).parMois);
    await mesurer('observations sur cinq ans', 6000, () async => observer(x, Duree.cinqAns, maintenant));
    // Ce que l'accueil recalcule à chaque changement : la note, les conseils, la semaine.
    await mesurer('note du conseiller', 1500, () async => Sante.de(x, maintenant));
    await mesurer('conseils', 1500, () async => conseils(x, maintenant));
    await mesurer('mois du calendrier', 1500, () async => MoisVu.de(x, maintenant, moisDePaie(x, maintenant, 0)!));
    await mesurer('dépenses sur cinq ans', 3000, () async => Depenses(x, Periode.de(Duree.cinqAns, x, maintenant), maintenant));
    await mesurer('ce qui revient', 3000, () async => recurrentes(x, maintenant));
    await mesurer('six paies vécues', 3000, () async => cyclesVecus(x, maintenant));
    await mesurer('chemin de la note', 3000, () async => chemin(x, maintenant));
    expect(Livre.de(x).tresorerie, isNotNull);
    expect(calculerBilan(x, maintenant), isNotNull);
    depot.fermer();
    dossier.deleteSync(recursive: true);
    // ignore: avoid_print
    print('Base : ${(octets / 1048576).toStringAsFixed(1)} Mo. ${temps.entries.map((e) => '${e.key} : ${e.value} ms').join(' ; ')}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
