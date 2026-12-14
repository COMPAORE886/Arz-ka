/// La base SQLite chiffrée du téléphone (SQLite3 Multiple Ciphers, format SQLCipher 4 : AES-256 et HMAC-SHA-512).
/// Sa clé de 256 bits est tirée au hasard au premier lancement et gardée dans le coffre du téléphone.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as chemin;
import 'package:sqlite3/sqlite3.dart';

import '../domaine/migration_v1.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import 'coffre.dart';
import 'depot.dart';
import 'schema.dart';

/// Les données d'Arzèka 1.0, là où cette version les rangeait.
abstract class AnciennesDonnees {
  Future<String?> lire();
  Future<void> oublier();
}

class DepotSqlite implements Depot {
  DepotSqlite._(this._db, this._dossier, this._coffre, this._repartir);

  static const _nomFichier = 'boucle.db';
  static const _cle = 'cle-base';

  Database _db;
  final String _dossier;
  final Coffre _coffre;
  final Future<Depot> Function() _repartir;

  static Future<DepotSqlite> ouvrir(String dossier, Coffre coffre, {AnciennesDonnees? anciennes}) async {
    final fichier = File(chemin.join(dossier, _nomFichier));
    Future<Depot> repartir() async {
      final suffixe = DateTime.now().millisecondsSinceEpoch;
      if (fichier.existsSync()) fichier.renameSync(chemin.join(dossier, 'boucle-illisible-$suffixe.db'));
      final cle = await _lireCle(coffre);
      if (cle != null) await coffre.ecrire('cle-illisible-$suffixe', cle);
      await coffre.effacer(_cle);
      return ouvrir(dossier, coffre);
    }

    var cle = await _lireCle(coffre);
    if (fichier.existsSync() && cle == null) {
      throw DonneesIllisibles('La clé qui protège tes données n’est plus dans le coffre du téléphone.', repartir);
    }
    if (cle == null) {
      final hasard = math.Random.secure();
      cle = [for (var i = 0; i < 32; i++) hasard.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
      await coffre.ecrire(_cle, cle);
      // Une clé mal rangée rendrait la base illisible au prochain lancement : on s'en assure avant d'écrire dedans.
      if (await coffre.lire(_cle) != cle) throw StateError('Le coffre du téléphone n’a pas gardé la clé.');
    }

    final Database db;
    try {
      db = _ouvrirBase(fichier.path, cle);
    } on SqliteException catch (e) {
      throw DonneesIllisibles('Le fichier des données est abîmé (code ${e.resultCode}).', repartir);
    }
    final depot = DepotSqlite._(db, dossier, coffre, repartir);
    try {
      if (anciennes != null) await depot._reprendre(anciennes, repartir);
    } on Object {
      db.close();
      rethrow;
    }
    return depot;
  }

  static Future<String?> _lireCle(Coffre coffre) async {
    try {
      return await coffre.lire(_cle);
    } on Exception {
      return null;
    }
  }

  static Database _ouvrirBase(String fichier, String cle) {
    final db = sqlite3.open(fichier);
    try {
      db.execute("PRAGMA cipher = 'sqlcipher'");
      db.execute("PRAGMA key = \"x'$cle'\"");
      // Un SQLite ordinaire ignore « PRAGMA key » sans rien dire : on refuse d'écrire en clair.
      if (db.select('PRAGMA cipher').isEmpty) throw StateError('Cette version de SQLite ne chiffre pas.');
      db.select('SELECT count(*) FROM sqlite_master');
      db
        ..execute('PRAGMA foreign_keys = ON')
        ..execute('PRAGMA secure_delete = ON');
      if (db.userVersion > migrations.length) {
        throw StateError('Ces données viennent d’une version plus récente $deApp.');
      }
      while (db.userVersion < migrations.length) {
        final v = db.userVersion;
        db.execute('BEGIN IMMEDIATE');
        try {
          db
            ..execute(migrations[v])
            ..execute('PRAGMA user_version = ${v + 1}')
            ..execute('COMMIT');
        } on Object {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      return db;
    } on Object {
      db.close();
      rethrow;
    }
  }

  /// Traduit les données de la version 1 ; l'original n'est oublié qu'une fois la copie relue.
  Future<void> _reprendre(AnciennesDonnees anciennes, Future<Depot> Function() repartir) async {
    final texte = await anciennes.lire();
    if (texte == null) return;
    if (_db.select('SELECT 1 FROM reglages').isNotEmpty) return anciennes.oublier();
    final Donnees donnees;
    try {
      donnees = donneesDepuisV1((jsonDecode(texte) as Map).cast<String, Object?>());
    } on Object {
      throw DonneesIllisibles('Les données de la première version $deApp sont abîmées.', () async {
        await _coffre.ecrire('donnees-v1-illisibles', texte);
        await anciennes.oublier();
        return repartir();
      });
    }
    await remplacer(donnees, const {});
    if ((await charger()).operations.length != donnees.operations.length) throw StateError('La copie des anciennes données est incomplète.');
    await anciennes.oublier();
  }

  T _ensemble<T>(T Function() travail) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final resultat = travail();
      _db.execute('COMMIT');
      return resultat;
    } on Object {
      if (!_db.autocommit) _db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<Donnees> charger() async {
    try {
      return _charger();
    } on Exception catch (_) {
      throw _illisible();
    } on Error catch (_) {
      throw _illisible();
    }
  }

  DonneesIllisibles _illisible() => DonneesIllisibles('Une partie des données ne se lit plus.', () {
        _db.close();
        return _repartir();
      });

  Donnees _charger() {
    Map<String, List<Object?>> lire() => {
          for (final t in tables) t.nom: _lireTable(t),
        };
    final reglages = _db.select('SELECT contenu FROM reglages');
    final m = lire();
    return Donnees(
      reglages: reglages.isEmpty ? null : Reglages.depuisJson(jsonDecode(reglages.first['contenu'] as String) as Map<String, Object?>),
      comptes: m['comptes']!.cast<Compte>().toList(),
      calebasses: m['calebasses']!.cast<Calebasse>().toList(),
      sousPoints: m['sous_points']!.cast<SousPoint>().toList(),
      cycles: m['cycles']!.cast<Cycle>().toList(),
      operations: m['operations']!.cast<Operation>().toList(),
      modeles: m['modeles']!.cast<ModelePaie>().toList(),
      fiches: m['fiches']!.cast<Fiche>().toList(),
      echeances: m['echeances']!.cast<Echeance>().toList(),
      objectifs: m['objectifs']!.cast<Objectif>().toList(),
      allocations: m['allocations']!.cast<Allocation>().toList(),
      dettes: m['dettes']!.cast<Dette>().toList(),
      tontines: m['tontines']!.cast<Tontine>().toList(),
      scenarios: m['scenarios']!.cast<Scenario>().toList(),
      pieces: m['pieces']!.cast<Piece>().toList(),
      notes: m['notes']!.cast<NoteFinanciere>().toList(),
    );
  }

  List<Object?> _lireTable(TableDe<Object?> t) {
    final enfants = <String, Map<String, int>>{};
    if (t.enfants case (final nom, final parent, _)?) {
      for (final l in _db.select('SELECT $parent, calebasse, montant FROM $nom').rows) {
        (enfants[l[0] as String] ??= {})[l[1] as String] = l[2] as int;
      }
    }
    final tri = t.nom == 'operations' ? ' ORDER BY date DESC, rowid DESC' : ' ORDER BY rowid';
    return [
      for (final l in _db.select('SELECT ${t.colonnes.join(', ')} FROM ${t.nom}$tri').rows)
        t.depuisJson({
          for (var i = 0; i < t.colonnes.length; i++) t.colonnes[i]: l[i],
          if (t.enfants != null) t.enfants!.$3: enfants[l[0] as String] ?? const <String, int>{},
        }),
    ];
  }

  @override
  Future<void> enregistrer(Donnees avant, Donnees apres, {Map<String, Uint8List> contenus = const {}}) async => _ensemble(() {
        for (final t in tables) {
          _synchroniser(t, t.liste(avant), t.liste(apres));
        }
        _ecrireContenus(contenus);
        if (!identical(avant.reglages, apres.reglages)) _ecrireReglages(apres.reglages);
      });

  @override
  Future<void> remplacer(Donnees donnees, Map<String, Uint8List> contenus) async => _ensemble(() {
        // Les liens sont vérifiés à la fin (clés étrangères différées) : l'ordre n'importe pas.
        for (final t in tables) {
          if (t.enfants != null) _db.execute('DELETE FROM ${t.enfants!.$1}');
          _db.execute('DELETE FROM ${t.nom}');
        }
        for (final t in tables) {
          // Dans l'ordre inverse pour les opérations : les plus anciennes d'abord, comme à la saisie.
          final liste = t.liste(donnees);
          _ecrire(t, t.nom == 'operations' ? liste.reversed : liste);
        }
        _ecrireContenus(contenus);
        _ecrireReglages(donnees.reglages);
      });

  void _ecrireReglages(Reglages? r) => r == null
      ? _db.execute('DELETE FROM reglages')
      : _db.execute('INSERT INTO reglages (id, contenu) VALUES (1, ?) ON CONFLICT (id) DO UPDATE SET contenu = excluded.contenu', [jsonEncode(r.versJson())]);

  void _ecrireContenus(Map<String, Uint8List> contenus) =>
      contenus.forEach((id, octets) => _db.execute('INSERT OR REPLACE INTO contenus (piece, octets) VALUES (?, ?)', [id, octets]));

  /// N'écrit que les lignes différentes. Les listes partagent presque tous leurs éléments : on saute d'abord
  /// le début et la fin communs, ce qui évite de comparer cent mille opérations pour en ajouter une.
  void _synchroniser(TableDe<Object?> t, List<Object?> avant, List<Object?> apres) {
    if (identical(avant, apres)) return;
    var debut = 0;
    final plusCourte = math.min(avant.length, apres.length);
    while (debut < plusCourte && identical(avant[debut], apres[debut])) {
      debut++;
    }
    var finAvant = avant.length, finApres = apres.length;
    while (finAvant > debut && finApres > debut && identical(avant[finAvant - 1], apres[finApres - 1])) {
      finAvant--;
      finApres--;
    }
    final anciens = {for (final x in avant.getRange(debut, finAvant)) t.id(x): x};
    final changes = <Object?>[];
    for (final x in apres.getRange(debut, finApres)) {
      if (!identical(anciens.remove(t.id(x)), x)) changes.add(x);
    }
    // Les suppressions d'abord : une échéance annulée puis reconfirmée ne doit pas se heurter à elle-même.
    for (final id in anciens.keys) {
      _db.execute('DELETE FROM ${t.nom} WHERE id = ?', [id]);
    }
    _ecrire(t, changes);
  }

  void _ecrire(TableDe<Object?> t, Iterable<Object?> elements) {
    if (elements.isEmpty) return;
    final maj = [for (final c in t.colonnes.skip(1)) '$c = excluded.$c'].join(', ');
    final requete = _db.prepare('INSERT INTO ${t.nom} (${t.colonnes.join(', ')}) VALUES (${List.filled(t.colonnes.length, '?').join(', ')}) '
        'ON CONFLICT (id) DO UPDATE SET $maj');
    final part = t.enfants == null ? null : _db.prepare('INSERT INTO ${t.enfants!.$1} (${t.enfants!.$2}, calebasse, montant) VALUES (?, ?, ?)');
    try {
      for (final x in elements) {
        final json = t.versJson(x);
        requete.execute([for (final c in t.colonnes) _valeur(json[c])]);
        if (part == null) continue;
        final id = t.id(x), parts = t.parts!(x);
        _db.execute('DELETE FROM ${t.enfants!.$1} WHERE ${t.enfants!.$2} = ?', [id]);
        if (parts.isEmpty) continue;
        if (x is Operation && parts.values.fold<int>(0, (a, b) => a + b) != x.montant) {
          throw StateError('Les parts d’une dépense ne font pas son montant.');
        }
        parts.forEach((calebasse, montant) => part.execute([id, calebasse, montant]));
      }
    } finally {
      requete.close();
      part?.close();
    }
  }

  static Object? _valeur(Object? v) => switch (v) {
        bool() => v ? 1 : 0,
        List() => jsonEncode(v),
        _ => v,
      };

  @override
  Future<Uint8List?> contenu(String pieceId) async {
    final l = _db.select('SELECT octets FROM contenus WHERE piece = ?', [pieceId]);
    return l.isEmpty ? null : l.first['octets'] as Uint8List;
  }

  /// Efface le fichier et sa clé, puis repart d'une base vide avec une nouvelle clé.
  @override
  Future<void> effacer() async {
    _db.close();
    final fichier = File(chemin.join(_dossier, _nomFichier));
    if (fichier.existsSync()) fichier.deleteSync();
    await _coffre.effacer(_cle);
    _db = (await ouvrir(_dossier, _coffre))._db;
  }

  void fermer() => _db.close();
}
