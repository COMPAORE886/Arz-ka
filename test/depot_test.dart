/// La vraie base chiffrée, dans un dossier temporaire.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arzeka/domaine/calculs.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/regles.dart';
import 'package:arzeka/donnees/coffre.dart';
import 'package:arzeka/donnees/depot.dart';
import 'package:arzeka/donnees/depot_sqlite.dart';
import 'package:arzeka/donnees/schema.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'outils.dart';

class _Anciennes implements AnciennesDonnees {
  _Anciennes(this.texte);
  String? texte;

  @override
  Future<String?> lire() async => texte;

  @override
  Future<void> oublier() async => texte = null;
}

void main() {
  late Directory dossier;
  late CoffreMemoire coffre;
  final ouverts = <DepotSqlite>[];
  final awa = exempleAwa(DateTime(2026, 12, 10, 18));

  Future<DepotSqlite> ouvrir({AnciennesDonnees? anciennes}) async {
    final d = await DepotSqlite.ouvrir(dossier.path, coffre, anciennes: anciennes);
    ouverts.add(d);
    return d;
  }

  File fichier() => File('${dossier.path}/boucle.db');

  setUp(() {
    dossier = Directory.systemTemp.createTempSync('boucle_test');
    coffre = CoffreMemoire();
  });
  tearDown(() {
    for (final d in ouverts) {
      d.fermer();
    }
    ouverts.clear();
    dossier.deleteSync(recursive: true);
  });

  test('ce qui est écrit se relit à l’identique après fermeture', () async {
    await (await ouvrir()).enregistrer(const Donnees(), awa);
    ouverts.removeLast().fermer();
    final relu = await (await ouvrir()).charger();
    expect(Livre.de(relu).soldes, Livre.de(awa).soldes);
    final attendu = awa.versJson(), obtenu = relu.versJson();
    for (final cle in attendu.keys.where((c) => c != 'operations')) {
      expect(obtenu[cle], attendu[cle], reason: cle);
    }
    Map<String, Object?> parId(Donnees d) => {for (final o in d.operations) o.id: o.versJson()};
    expect(parId(relu), parId(awa));
  });

  test('le fichier est chiffré : ni en-tête SQLite, ni note lisible', () async {
    await (await ouvrir()).enregistrer(const Donnees(), awa);
    ouverts.removeLast().fermer();
    final octets = fichier().readAsBytesSync();
    final texte = latin1.decode(octets);
    expect(texte.startsWith('SQLite format 3'), isFalse);
    // Des mots assez longs pour ne pas surgir par hasard des octets chiffrés : trois lettres y tombent une fois sur cinquante.
    for (final mot in ['Loyer', 'Salaire', 'Gounghin', 'Cabinet Faso Comptes', 'Repas de midi']) {
      expect(texte.contains(mot), isFalse, reason: mot);
    }
    expect(texte.contains('CREATE TABLE'), isFalse);
  });

  test('une mauvaise clé, une clé perdue ou un fichier abîmé se disent, et rien n’est effacé', () async {
    await (await ouvrir()).enregistrer(const Donnees(), awa);
    ouverts.removeLast().fermer();
    final bonne = coffre.contenu['cle-base']!;
    final avant = fichier().readAsBytesSync();

    coffre.contenu['cle-base'] = '0' * 64;
    await expectLater(ouvrir(), throwsA(isA<DonneesIllisibles>()));
    coffre.contenu.remove('cle-base');
    await expectLater(ouvrir(), throwsA(isA<DonneesIllisibles>()));
    expect(coffre.contenu.containsKey('cle-base'), isFalse, reason: 'pas de nouvelle clé par-dessus l’ancienne base');
    expect(fichier().readAsBytesSync(), avant);

    coffre.contenu['cle-base'] = bonne;
    fichier().writeAsBytesSync(Uint8List.fromList(avant)..fillRange(0, 2000, 7));
    late DonneesIllisibles erreur;
    try {
      await ouvrir();
    } on DonneesIllisibles catch (e) {
      erreur = e;
    }
    final neuf = await erreur.repartirDeZero() as DepotSqlite;
    ouverts.add(neuf);
    expect((await neuf.charger()).configure, isFalse);
    expect(dossier.listSync().where((f) => f.path.contains('illisible')), hasLength(1));
  });

  test('seul ce qui change est écrit, et une suppression emporte ses parts', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    final nouvelle = op(TypeOperation.depense, 5000, DateTime(2026, 12, 10, 19), compte: 'especes', parts: {'marche': 3000, 'transport': 2000});
    final avec = awa.copyWith(operations: [nouvelle, ...awa.operations]);
    await depot.enregistrer(awa, avec);
    expect((await depot.charger()).operations.first.parts, {'marche': 3000, 'transport': 2000});
    final modifiee = avec.copyWith(operations: [nouvelle.copyWith(montant: 4000, parts: {'marche': 4000}), ...awa.operations]);
    await depot.enregistrer(avec, modifiee);
    expect((await depot.charger()).operations.first.parts, {'marche': 4000});
    await depot.enregistrer(modifiee, awa);
    expect((await depot.charger()).operations.length, awa.operations.length);
  });

  test('la base refuse ce qui fausserait les comptes', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    Future<void> tenter(Operation o) => depot.enregistrer(awa, awa.copyWith(operations: [o, ...awa.operations]));
    final le = DateTime(2026, 12, 10, 19);
    // Parts différentes du montant, compte inconnu, transfert vers soi-même.
    await expectLater(tenter(op(TypeOperation.depense, 5000, le, parts: {'marche': 3000})), throwsStateError);
    await expectLater(tenter(op(TypeOperation.depense, 5000, le, compte: 'inconnu')), throwsA(isA<SqliteException>()));
    await expectLater(tenter(op(TypeOperation.transfert, 5000, le, vers: 'especes')), throwsA(isA<SqliteException>()));
    // Une échéance déjà confirmée ne se confirme pas deux fois.
    final faite = awa.operations.firstWhere((o) => o.tontineId != null && o.echeanceDate != null);
    await expectLater(tenter(op(TypeOperation.tontine, 10000, le, tontine: faite.tontineId, echeanceDate: faite.echeanceDate)), throwsA(isA<SqliteException>()));
    final relu = await depot.charger();
    expect(relu.operations.length, awa.operations.length);
    expect(Livre.de(relu).soldes, Livre.de(awa).soldes);
  });

  test('un remplacement qui échoue laisse l’existant intact', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    final casse = exempleAwa(DateTime(2026, 12, 10, 18), mois: 3);
    final sansCompte = casse.copyWith(comptes: casse.comptes.sublist(1));
    await expectLater(depot.remplacer(sansCompte, const {}), throwsA(isA<SqliteException>()));
    expect((await depot.charger()).operations.length, awa.operations.length);
    await depot.remplacer(casse, const {});
    expect((await depot.charger()).operations.length, casse.operations.length);
  });

  test('les pièces jointes vivent dans la base et partent avec leur opération', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    final o = awa.operations.first;
    final recu = Uint8List.fromList(List.generate(5000, (i) => i % 251));
    final avec = awa.copyWith(pieces: [Piece(id: 'p', nom: 'reçu.jpg', typeMime: 'image/jpeg', taille: recu.length, operationId: o.id)]);
    await depot.enregistrer(awa, avec, contenus: {'p': recu});
    expect(await depot.contenu('p'), recu);
    await depot.enregistrer(avec, awa);
    expect(await depot.contenu('p'), isNull);
  });

  test('tout effacer change la clé et vide la base', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    final cle = coffre.contenu['cle-base'];
    await depot.effacer();
    expect((await depot.charger()).configure, isFalse);
    expect(coffre.contenu['cle-base'], isNot(cle));
  });

  test('toutes les migrations s’appliquent sur une base vide', () {
    final db = sqlite3.openInMemory();
    migrations.forEach(db.execute);
    final noms = [for (final l in db.select("SELECT name FROM sqlite_master WHERE type = 'table'")) l['name']];
    for (final t in tables) {
      expect(noms, contains(t.nom));
      final colonnes = [for (final l in db.select('PRAGMA table_info(${t.nom})')) l['name']];
      expect(colonnes, t.colonnes);
    }
    db.close();
  });

  test('une base d’Arzèka 1.1 s’ouvre sans rien perdre, et gagne le carnet', () async {
    // Une base 1.1 ignorait le carnet (1.2) et les sous-points (1.3) : « avant » n'a ni l'un ni les autres.
    final avant = awa.copyWith(
      notes: const [],
      sousPoints: const [],
      operations: [for (final o in awa.operations) o.copyWith(sousPointId: () => null)],
    );
    await (await ouvrir()).enregistrer(const Donnees(), avant);
    ouverts.removeLast().fermer();
    // On ramène le fichier à ce que la 1.1 écrivait : pas de table des notes, pas de réglages nés avec la 1.2.
    final ancien = sqlite3.open(fichier().path)
      ..execute("PRAGMA cipher = 'sqlcipher'")
      ..execute("PRAGMA key = \"x'${coffre.contenu['cle-base']}'\"")
      ..execute('DROP TABLE notes')
      ..execute('DROP TABLE sous_points')
      ..execute('ALTER TABLE operations DROP COLUMN sous_point')
      ..execute("""UPDATE reglages SET contenu = json_remove(json_set(contenu, '\$.modules', json('["comptes","aVenir"]')), '\$.modules_connus', '\$.conseils_ranges', '\$.jours_de_travail')""")
      ..execute('PRAGMA user_version = 1')
      ..close();
    expect(ancien, isNotNull);

    final depot = await ouvrir();
    final relu = await depot.charger();
    expect(Livre.de(relu).soldes, Livre.de(avant).soldes);
    final attendu = avant.versJson(), obtenu = relu.versJson();
    for (final cle in attendu.keys.where((c) => c != 'operations' && c != 'reglages')) {
      expect(obtenu[cle], attendu[cle], reason: cle);
    }
    expect(relu.operations.length, avant.operations.length);
    expect(relu.reglages!.joursDeTravail, {1, 2, 3, 4, 5});
    // L'ordre choisi en 1.1 est gardé ; les blocs nouveaux s'y ajoutent, ceux que la personne avait masqués le restent.
    expect(relu.reglages!.modules, containsAllInOrder([ModuleAccueil.comptes, ModuleAccueil.aVenir]));
    expect(relu.reglages!.modules, containsAll([ModuleAccueil.conseiller, ModuleAccueil.semaine, ModuleAccueil.depenses]));
    expect(relu.reglages!.modules, isNot(contains(ModuleAccueil.objectifs)));

    final note = NoteFinanciere(id: 'n', date: DateTime(2026, 12, 12), genre: GenreNote.note, texte: 'Premier mot', creeLe: DateTime(2026, 12, 10, 18));
    await depot.enregistrer(relu, relu.copyWith(notes: [note]));
    expect((await depot.charger()).notes.single.texte, 'Premier mot');
  });

  test('un sous-point se garde avec ses dépenses, et la base refuse celui qui n’existe pas', () async {
    final depot = await ouvrir();
    await depot.enregistrer(const Donnees(), awa);
    final relu = await depot.charger();
    expect([for (final x in relu.sousPoints) x.versJson()], [for (final x in awa.sousPoints) x.versJson()]);
    expect(relu.operations.where((o) => o.sousPointId == 'midi'), isNotEmpty);
    final perdue = op(TypeOperation.depense, 500, DateTime(2026, 12, 10, 19), calebasse: 'marche', point: 'inconnu');
    await expectLater(depot.enregistrer(relu, relu.copyWith(operations: [perdue, ...relu.operations])), throwsA(isA<SqliteException>()));
  });

  group('données d’Arzèka 1.0', () {
    final v1 = {
      'version': 1,
      'reglages': {'salaire': 185000, 'jour': 28, 'prenom': 'Issa', 'theme': 'sombre'},
      'calebasses': [
        {'id': 'marche', 'nom': 'Marché', 'icone': 'panier', 'genre': 'quotidien', 'prevu': 45000, 'ordre': 0},
        {'id': 'epargne', 'nom': 'Épargne', 'icone': 'cauri', 'genre': 'epargne', 'prevu': 15000, 'ordre': 1},
      ],
      'cycles': [
        {'id': 'c0', 'debut': '2026-11-10T00:00:00.000', 'salaire': 40000, 'repartition': {'marche': 30000}, 'depart': true},
        {'id': 'c1', 'debut': '2026-11-28T00:00:00.000', 'salaire': 185000, 'repartition': {'marche': 45000, 'epargne': 15000, 'fantome': 5000}},
      ],
      'operations': [
        {'id': 'o4', 'type': 'revenu', 'montant': 10000, 'date': '2026-12-05T10:00:00.000', 'calebasse': null, 'note': 'Extra'},
        {'id': 'o3', 'type': 'depense', 'montant': 15000, 'date': '2026-11-29T10:00:00.000', 'calebasse': 'epargne', 'note': ''},
        {'id': 'o2', 'type': 'depense', 'montant': 2500, 'date': '2026-11-20T10:00:00.000', 'calebasse': 'disparue', 'note': 'Vieux'},
        {'id': 'o1', 'type': 'depense', 'montant': 12000, 'date': '2026-11-12T10:00:00.000', 'calebasse': 'marche', 'note': ''},
      ],
    };

    test('reprises sans perte, l’original oublié seulement après', () async {
      final anciennes = _Anciennes(jsonEncode(v1));
      final d = await (await ouvrir(anciennes: anciennes)).charger();
      expect(anciennes.texte, isNull);
      expect(d.reglages!.prenom, 'Issa');
      expect(d.operations.length, 5, reason: 'quatre opérations et le salaire');
      expect(d.calebasses.firstWhere((c) => c.id == 'disparue').archivee, isTrue);
      final l = Livre.de(d);
      // 40 000 − 12 000 − 2 500 reportés, + 185 000 + 10 000 − 15 000 mis de côté.
      expect((l.courant, l.epargne), (205500, 15000));
      final b = calculerBilan(d, DateTime(2026, 12, 10))!;
      expect((b.cycle.apport, b.resteDuMois), (25500, 205500));
      expect(b.calebasses.firstWhere((e) => e.calebasse.id == 'epargne').reste, 0);
    });

    test('abîmées : signalées, puis gardées de côté si l’on repart de zéro', () async {
      final anciennes = _Anciennes('{"version":1,"cycles":');
      late DonneesIllisibles erreur;
      try {
        await ouvrir(anciennes: anciennes);
      } on DonneesIllisibles catch (e) {
        erreur = e;
      }
      expect(anciennes.texte, isNotNull);
      ouverts.add(await erreur.repartirDeZero() as DepotSqlite);
      expect(coffre.contenu['donnees-v1-illisibles'], startsWith('{"version"'));
    });
  });
}
