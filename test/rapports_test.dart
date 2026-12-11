/// Les exports : mêmes chiffres qu'à l'écran, et aucune note ne peut devenir une formule.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:arzeka/domaine/analyses.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/regles.dart';
import 'package:arzeka/rapports/pdf.dart';
import 'package:arzeka/rapports/tableaux.dart';
import 'package:arzeka/rapports/tableur.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

/// Les fichiers restent dans build/rapports, pour être ouverts par de vrais logiciels (outils/verifier_rapports.py).
void garder(String nom, List<int> octets) => File('build/rapports/$nom')
  ..createSync(recursive: true)
  ..writeAsBytesSync(octets);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final maintenant = DateTime(2026, 12, 11, 10);
  final awa = exempleAwa(maintenant);

  group('CSV', () {
    List<String> lignes(List<int> o) => utf8.decode(o.skip(3).toList()).trim().split('\r\n');

    test('une note qui ressemble à une formule est désarmée', () {
      final f = Feuille('x', const [('Note', 10), ('Montant', 10)], [
        ['=HYPERLINK("http://mechant")', -500],
        ['+226 70 00 00 00', 1],
        ['  @SUM(A1)', 2],
        ['Riz; haricots', 3],
        ['Il a dit "oui"', null],
      ]);
      final csv = ecrireCsv(f);
      expect(csv.take(3), [0xEF, 0xBB, 0xBF]);
      expect(lignes(csv), [
        'Note;Montant',
        '"\'=HYPERLINK(""http://mechant"")";-500',
        "'+226 70 00 00 00;1",
        "'  @SUM(A1);2",
        '"Riz; haricots";3',
        '"Il a dit ""oui""";',
      ]);
    });

    test('la colonne « effet » somme à ce que les comptes ont gagné', () {
      final total = [for (final l in tableauOperations(awa, awa.operations).lignes) l.last! as int].fold(0, (a, b) => a + b);
      final depart = awa.comptes.fold(0, (s, c) => s + c.soldeInitial);
      expect(total, Livre.de(awa).tresorerie - depart);
    });
  });

  test('XLSX : cinq onglets, des nombres en nombres, des notes en texte', () {
    final piege = awa.copyWith(operations: [
      op(TypeOperation.depense, 700, DateTime(2026, 12, 11, 9), note: '=1+1 <b>&"', calebasse: 'marche'),
      ...awa.operations,
    ]);
    final s = Synthese(piege, Periode.de(Duree.an, piege, maintenant), maintenant);
    final octets = ecrireXlsx([tableauOperations(piege, piege.operations), tableauMois(s), tableauCalebasses(piege, s), tableauPaies(piege), tableauComptes(piege)]);
    garder('boucle.xlsx', octets);
    final archive = ZipDecoder().decodeBytes(octets);
    final premiere = utf8.decode(archive.files.firstWhere((f) => f.name.endsWith('sheet1.xml')).readBytes()!);
    expect(premiere, isNot(contains('<f>')));
    expect(premiere, contains('=1+1 &lt;b&gt;&amp;'));
    expect(archive.files.where((f) => f.name.startsWith('xl/worksheets/')), hasLength(5));
  });

  test('PDF : il s’écrit pour un mois, une année et une base vide', () async {
    for (final (nom, donnees, duree) in [('mois', awa, Duree.cycle), ('annee', awa, Duree.an), ('vide', const Donnees(), Duree.mois)]) {
      final octets = await ecrirePdf(donnees, Periode.de(duree, donnees, maintenant), maintenant);
      expect(latin1.decode(octets.take(5).toList()), '%PDF-');
      expect(octets.length, greaterThan(5000));
      garder('rapport-$nom.pdf', octets);
    }
  });
}
