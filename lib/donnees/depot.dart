/// Où vivent les données : sur le téléphone, et nulle part ailleurs.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../domaine/modeles.dart';

abstract class Depot {
  Future<Donnees> charger();

  /// Écrit en une seule fois ce qui a changé entre [avant] et [apres] : tout passe, ou rien ne change.
  Future<void> enregistrer(Donnees avant, Donnees apres, {Map<String, Uint8List> contenus = const {}});

  /// Remplace tout (restauration d'une sauvegarde). En cas d'échec, l'existant reste intact.
  Future<void> remplacer(Donnees donnees, Map<String, Uint8List> contenus);

  /// Le contenu d'une pièce jointe.
  Future<Uint8List?> contenu(String pieceId);
  Future<void> effacer();
}

/// Les données existent, mais Arzèka n'arrive pas à les lire. On ne les remplace jamais en silence.
class DonneesIllisibles implements Exception {
  const DonneesIllisibles(this.raison, this.repartirDeZero);

  final String raison;

  /// Met l'ancien fichier de côté, sans le supprimer, et recommence avec une base vide.
  final Future<Depot> Function() repartirDeZero;

  @override
  String toString() => 'DonneesIllisibles : $raison';
}

/// Pour les tests, la visite d'exemple et la version web de développement : rien n'est écrit nulle part.
class DepotMemoire implements Depot {
  DepotMemoire([this._donnees = const Donnees()]);

  Donnees _donnees;
  final Map<String, Uint8List> _contenus = {};
  int ecritures = 0;

  static Donnees _copie(Donnees d) => Donnees.depuisJson(jsonDecode(jsonEncode(d.versJson())) as Map<String, Object?>);

  @override
  Future<Donnees> charger() async => _donnees;

  @override
  Future<void> enregistrer(Donnees avant, Donnees apres, {Map<String, Uint8List> contenus = const {}}) async {
    ecritures++;
    _donnees = _copie(apres);
    _contenus.addAll(contenus);
  }

  @override
  Future<void> remplacer(Donnees donnees, Map<String, Uint8List> contenus) async {
    _donnees = _copie(donnees);
    _contenus
      ..clear()
      ..addAll(contenus);
  }

  @override
  Future<Uint8List?> contenu(String pieceId) async => _contenus[pieceId];

  @override
  Future<void> effacer() async {
    _donnees = const Donnees();
    _contenus.clear();
  }
}
