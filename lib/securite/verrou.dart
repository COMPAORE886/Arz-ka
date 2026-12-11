/// Le verrou de l'application : un code de 4 à 6 chiffres, et l'empreinte ou le visage si on le souhaite.
/// Il empêche d'ouvrir Arzèka sur un téléphone prêté ou laissé ouvert. Il ne chiffre pas la base :
/// c'est le rôle de la clé gardée dans le coffre du téléphone.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../domaine/nom.dart';
import '../donnees/coffre.dart';
import 'empreinte.dart';

abstract class Biometrie {
  Future<bool> disponible();
  Future<bool> demander(String raison);
}

class BiometrieTelephone implements Biometrie {
  final _service = LocalAuthentication();

  @override
  Future<bool> disponible() async {
    try {
      return await _service.isDeviceSupported() && await _service.canCheckBiometrics && (await _service.getAvailableBiometrics()).isNotEmpty;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> demander(String raison) async {
    try {
      return await _service.authenticate(localizedReason: raison, biometricOnly: true);
    } on Exception {
      return false;
    }
  }
}

enum DelaiVerrou {
  immediat('Tout de suite', Duration.zero),
  uneMinute('Après 1 minute', Duration(minutes: 1)),
  cinqMinutes('Après 5 minutes', Duration(minutes: 5));

  const DelaiVerrou(this.libelle, this.duree);
  final String libelle;
  final Duration duree;
}

enum Essai { bon, mauvais, bloque }

class Verrou extends ChangeNotifier {
  Verrou(this._coffre, {Biometrie? biometrie, DateTime Function()? horloge, this._cout = Cout.normal})
      : _biometrie = biometrie ?? BiometrieTelephone(),
        _horloge = horloge ?? DateTime.now;

  static const _cle = 'verrou';
  static const _canal = MethodChannel('app/ecran');

  /// Essais libres avant les premières attentes.
  static const essaisLibres = 5;

  final Coffre _coffre;
  final Biometrie _biometrie;
  final DateTime Function() _horloge;
  final Cout _cout;

  Map<String, Object?>? _etat;
  bool _ferme = false;
  bool _cache = false;
  DateTime? _sortie;
  bool _sortieVoulue = false;

  bool get actif => _etat != null;
  bool get ferme => _ferme;

  /// L'application passe à l'arrière-plan : on couvre l'écran avant que le téléphone n'en garde une image.
  bool get couvert => _cache && masquer;
  bool get parBiometrie => _etat?['biometrie'] == true;
  bool get masquer => _etat?['masquer'] == true;
  DelaiVerrou get delai => DelaiVerrou.values.byName((_etat?['delai'] as String?) ?? 'immediat');
  int get essais => (_etat?['essais'] as int?) ?? 0;
  int get longueur => (_etat?['longueur'] as int?) ?? 4;
  Future<bool> biometriePossible() => _biometrie.disponible();

  Future<void> demarrer() async {
    final texte = await _coffre.lire(_cle);
    if (texte != null) _etat = (jsonDecode(texte) as Map).cast<String, Object?>();
    _ferme = actif;
    await _protegerEcran();
    notifyListeners();
  }

  Future<void> _ecrire(Map<String, Object?> etat) async {
    await _coffre.ecrire(_cle, jsonEncode(etat));
    _etat = etat;
    notifyListeners();
  }

  static bool codeValable(String code) => RegExp(r'^\d{4,6}$').hasMatch(code);

  /// « 1234 », « 0000 », « 987654 » : les premiers que l'on essaie.
  static bool codeFacile(String code) {
    final c = code.codeUnits;
    final pas = {for (var i = 1; i < c.length; i++) c[i] - c[i - 1]};
    return pas.length == 1 && const {0, 1, -1}.contains(pas.first);
  }

  Future<void> definir(String code) async {
    if (!codeValable(code)) throw ArgumentError('Le code a de 4 à 6 chiffres.');
    final sel = octetsAuHasard(16);
    final empreinte = await compute(_calculer, (code, sel, _cout));
    await _ecrire({
      'sel': base64Encode(sel),
      'empreinte': base64Encode(empreinte),
      'cout': _cout.versJson(),
      'longueur': code.length,
      'essais': 0,
      'biometrie': parBiometrie,
      'masquer': _etat == null || masquer,
      'delai': delai.name,
    });
    await _protegerEcran();
  }

  Future<void> retirer() async {
    await _coffre.effacer(_cle);
    _etat = null;
    _ferme = false;
    await _protegerEcran();
    notifyListeners();
  }

  Future<void> regler({bool? biometrie, bool? masquer, DelaiVerrou? delai}) async {
    await _ecrire({
      ..._etat!,
      'biometrie': ?biometrie,
      'masquer': ?masquer,
      'delai': ?delai?.name,
    });
    await _protegerEcran();
  }

  /// Le temps d'attente avant le prochain essai ; zéro si l'on peut essayer.
  Duration get attente {
    final texte = _etat?['bloque'] as String?;
    if (texte == null) return Duration.zero;
    final depuis = DateTime.parse(texte);
    final passe = _horloge().difference(depuis);
    // Une horloge reculée ne fait pas gagner de temps.
    final reste = _penalite(essais) - (passe.isNegative ? Duration.zero : passe);
    return reste.isNegative ? Duration.zero : reste;
  }

  static Duration _penalite(int essais) => essais < essaisLibres
      ? Duration.zero
      : const [Duration(seconds: 30), Duration(minutes: 1), Duration(minutes: 5), Duration(minutes: 15), Duration(hours: 1)]
          [math.min(essais - essaisLibres, 4)];

  /// Vérifie le code sans ouvrir : pour changer le code ou effacer les données.
  Future<Essai> verifier(String code) async {
    final etat = _etat!;
    if (attente > Duration.zero) return Essai.bloque;
    // L'essai est compté avant d'être vérifié : fermer l'application pendant le calcul ne l'efface pas.
    final n = essais + 1;
    await _ecrire({...etat, 'essais': n, 'bloque': _horloge().toIso8601String()});
    final empreinte = await compute(_calculer, (code, base64Decode(etat['sel'] as String), Cout.depuisJson((etat['cout'] as Map).cast<String, Object?>())));
    if (!memesOctets(empreinte, base64Decode(etat['empreinte'] as String))) return Essai.mauvais;
    await _ecrire({...etat, 'essais': 0, 'bloque': null});
    return Essai.bon;
  }

  Future<Essai> ouvrir(String code) async {
    final essai = await verifier(code);
    if (essai == Essai.bon) _ouvrir();
    return essai;
  }

  Future<bool> ouvrirParBiometrie() async {
    if (!parBiometrie || !await _biometrie.demander('Ouvrir $nomApp')) return false;
    _ouvrir();
    return true;
  }

  Future<bool> confirmerParBiometrie(String raison) => _biometrie.demander(raison);

  void _ouvrir() {
    _ferme = false;
    _sortie = null;
    notifyListeners();
  }

  void fermer() {
    if (!actif || _ferme) return;
    _ferme = true;
    notifyListeners();
  }

  /// Quelque chose passe devant Arzèka (le volet des notifications, les applications récentes) : on la couvre.
  void voiler() {
    if (!actif || _cache) return;
    _cache = true;
    notifyListeners();
  }

  /// L'application quitte l'écran.
  void sortir() {
    if (!actif) return;
    _sortie ??= _horloge();
    _cache = true;
    notifyListeners();
  }

  void revenir() {
    if (!actif) return;
    final sortie = _sortie, voulue = _sortieVoulue;
    _sortie = null;
    _sortieVoulue = false;
    _cache = false;
    if (sortie != null) {
      final dehors = _horloge().difference(sortie);
      final permis = voulue && delai.duree < _tempsDeChoisir ? _tempsDeChoisir : delai.duree;
      if (dehors.isNegative || dehors >= permis) _ferme = true;
    }
    notifyListeners();
  }

  static const _tempsDeChoisir = Duration(minutes: 3);

  /// La fenêtre de fichiers du téléphone recouvre Arzèka : ce n'est pas un départ, on ne redemande pas le code.
  Future<T> enChoisissant<T>(Future<T> Function() f) async {
    _sortieVoulue = true;
    try {
      return await f();
    } finally {
      // Si l'on est encore dehors, c'est le retour qui consommera ce laissez-passer.
      if (_sortie == null) _sortieVoulue = false;
    }
  }

  /// Sur Android : pas de capture d'écran, ni d'aperçu dans les applications récentes.
  Future<void> _protegerEcran() async {
    try {
      await _canal.invokeMethod<void>('proteger', masquer);
    } on MissingPluginException {
      // iPhone, web et tests : le voile affiché en quittant l'application suffit ou ne sert pas.
    }
  }
}

Future<Uint8List> _calculer((String, List<int>, Cout) x) => deriver(x.$1, x.$2, x.$3);
