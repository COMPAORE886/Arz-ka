/// La copie chiffrée automatique, comme les sauvegardes chiffrées de WhatsApp : le fichier part chez l'hébergeur
/// que la personne choisit (Google Drive, OneDrive…), mais il y arrive chiffré avec une clé qu'elle seule connaît.
/// L'hébergeur ne voit qu'un bloc illisible ; Arzèka n'a toujours pas accès à Internet : c'est l'application de
/// l'hébergeur, déjà sur le téléphone, qui envoie le fichier.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domaine/modeles.dart';
import '../etat/etat_app.dart';
import '../securite/empreinte.dart';
import '../securite/sauvegarde.dart';
import 'coffre.dart';

/// Un document choisi par la personne dans la fenêtre « Enregistrer sous » du téléphone.
typedef Document = ({String uri, String lieu});

abstract class Nuage {
  /// Null si la personne a renoncé.
  Future<Document?> choisir(String nom);

  /// Réécrit le document, puis le relit : faux si l'hébergeur n'a pas gardé exactement ces octets.
  Future<bool> ecrire(String uri, Uint8List octets);

  /// Rend l'accès au document.
  Future<void> oublier(String uri);
}

/// Par la fenêtre de documents d'Android (voir Nuage.kt).
class NuageAndroid implements Nuage {
  static const _canal = MethodChannel('app/nuage');

  @override
  Future<Document?> choisir(String nom) async {
    final r = await _canal.invokeMapMethod<String, Object?>('choisir', {'nom': nom});
    return r == null ? null : (uri: r['uri'] as String, lieu: r['lieu'] as String? ?? 'un dossier du téléphone');
  }

  @override
  Future<bool> ecrire(String uri, Uint8List octets) async => await _canal.invokeMethod<bool>('ecrire', {'uri': uri, 'octets': octets}) ?? false;

  @override
  Future<void> oublier(String uri) => _canal.invokeMethod<void>('oublier', {'uri': uri});
}

/// Où va la copie, avec quelle clé, et comment s'est passée la dernière.
class ReglageCopie {
  const ReglageCopie({required this.document, required this.cle, this.derniere, this.echec = false});

  final Document document;
  final CleDeSauvegarde cle;
  final DateTime? derniere;

  /// La dernière tentative n'a pas pu écrire.
  final bool echec;

  ReglageCopie apres(DateTime quand, {required bool reussie}) =>
      ReglageCopie(document: document, cle: cle, derniere: reussie ? quand : derniere, echec: !reussie);

  Map<String, Object?> versJson() => {'uri': document.uri, 'lieu': document.lieu, 'cle': cle.versJson(), 'derniere': derniere?.toIso8601String(), 'echec': echec};

  factory ReglageCopie.depuisJson(Map<String, Object?> j) => ReglageCopie(
        document: (uri: j['uri'] as String, lieu: j['lieu'] as String),
        cle: CleDeSauvegarde.depuisJson((j['cle'] as Map).cast<String, Object?>()),
        derniere: j['derniere'] == null ? null : DateTime.parse(j['derniere'] as String),
        echec: j['echec'] == true,
      );
}

/// La copie chiffrée de ce téléphone. Son réglage vit dans le coffre du téléphone, jamais dans les données :
/// une sauvegarde ouverte ailleurs n'emporte ni la clé ni l'adresse du document.
class CopieChiffree extends ChangeNotifier {
  CopieChiffree(this._coffre, this._nuage, {this.cout = Cout.normal});

  static const _cle = 'copie-nuage';
  static const nomDuFichier = 'arzeka-copie.arzeka';

  final Coffre _coffre;
  final Nuage _nuage;
  final Cout cout;
  ReglageCopie? _reglage;
  bool _enCours = false;

  /// Les données de la dernière copie réussie, pour ne pas récrire ce qui n'a pas changé.
  Donnees? _copiees;

  ReglageCopie? get reglage => _reglage;
  bool get active => _reglage != null;
  bool get enCours => _enCours;

  Future<void> charger() async {
    try {
      final texte = await _coffre.lire(_cle);
      _reglage = texte == null ? null : ReglageCopie.depuisJson((jsonDecode(texte) as Map).cast<String, Object?>());
    } on Object {
      _reglage = null;
    }
    notifyListeners();
  }

  Future<void> _garder(ReglageCopie? r) async {
    _reglage = r;
    r == null ? await _coffre.effacer(_cle) : await _coffre.ecrire(_cle, jsonEncode(r.versJson()));
    notifyListeners();
  }

  /// La fenêtre « Enregistrer sous » du téléphone, pour choisir où ranger la copie.
  Future<Document?> choisir() async {
    try {
      return await _nuage.choisir(nomDuFichier);
    } on PlatformException {
      return null;
    }
  }

  /// Tire la clé du secret. Lent exprès : c'est ce qui protège la copie contre qui essaierait des secrets au hasard.
  Future<CleDeSauvegarde> preparer(String secret) => preparerCle(secret, cout: cout);

  /// Fait la première copie dans [document] ; la copie n'est active que si elle a été écrite et relue.
  Future<bool> activer(EtatApp etat, Document document, CleDeSauvegarde cle) async {
    final ancien = _reglage;
    if (ancien != null && ancien.document.uri != document.uri) await _oublier(ancien.document.uri);
    final r = ReglageCopie(document: document, cle: cle);
    if (!await _ecrire(etat, r)) {
      await _oublier(document.uri);
      return false;
    }
    await _garder(r.apres(etat.maintenant, reussie: true));
    return true;
  }

  /// Copie si les données ont changé depuis la dernière fois (ou toujours, si [forcer]). Rend faux en cas d'échec.
  Future<bool> copier(EtatApp etat, {bool forcer = false}) async {
    final r = _reglage;
    if (r == null || _enCours || etat.enVisite || !etat.configure) return true;
    if (!forcer && identical(_copiees, etat.donnees)) return true;
    final ok = await _ecrire(etat, r);
    await _garder(r.apres(etat.maintenant, reussie: ok));
    return ok;
  }

  Future<bool> _ecrire(EtatApp etat, ReglageCopie r) async {
    _enCours = true;
    notifyListeners();
    final donnees = etat.donnees;
    try {
      final octets = await ecrireAvecCle(donnees, await etat.tousLesContenus(), r.cle, etat.maintenant);
      final ok = await _nuage.ecrire(r.document.uri, octets);
      if (ok) _copiees = donnees;
      return ok;
    } on Object {
      return false;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }

  Future<void> arreter() async {
    final r = _reglage;
    if (r != null) await _oublier(r.document.uri);
    _copiees = null;
    await _garder(null);
  }

  Future<void> _oublier(String uri) async {
    try {
      await _nuage.oublier(uri);
    } on Object {
      // L'accès était peut-être déjà rendu.
    }
  }
}
