/// Où vivent les données : sur le téléphone seulement, en JSON, dans le stockage privé de l'application.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domaine/modeles.dart';

abstract class Depot {
  Future<Donnees> charger();
  Future<void> enregistrer(Donnees donnees);
  Future<void> effacer();
}

class DepotTelephone implements Depot {
  static const _cle = 'boucle.donnees';

  @override
  Future<Donnees> charger() async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString(_cle);
    if (texte == null) return const Donnees();
    try {
      return Donnees.depuisJson((jsonDecode(texte) as Map).cast<String, Object?>());
    } on FormatException {
      return const Donnees();
    }
  }

  @override
  Future<void> enregistrer(Donnees donnees) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cle, jsonEncode(donnees.versJson()));
  }

  @override
  Future<void> effacer() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cle);
  }
}

/// Pour les tests : rien n'est écrit nulle part.
class DepotMemoire implements Depot {
  DepotMemoire([this._donnees = const Donnees()]);

  Donnees _donnees;
  int ecritures = 0;

  @override
  Future<Donnees> charger() async => _donnees;

  @override
  Future<void> enregistrer(Donnees donnees) async {
    ecritures++;
    _donnees = Donnees.depuisJson(jsonDecode(jsonEncode(donnees.versJson())) as Map<String, Object?>);
  }

  @override
  Future<void> effacer() async => _donnees = const Donnees();
}
