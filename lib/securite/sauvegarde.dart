/// Le fichier de sauvegarde : tout Arzèka, chiffré avec un mot de passe que seule la personne connaît.
///
/// Format 1 : « BOUCLE-SAUVEGARDE », un octet de version, la longueur de l'en-tête (4 octets), l'en-tête en JSON
/// (date, sel, coût, nonce : rien de personnel), puis le contenu compressé et chiffré en AES-256-GCM.
/// L'en-tête entier est authentifié : le changer rend le fichier illisible.
library;

import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import 'empreinte.dart';

class SauvegardeIllisible implements Exception {
  const SauvegardeIllisible(this.message);
  final String message;

  @override
  String toString() => message;
}

class Sauvegarde {
  const Sauvegarde(this.creeLe, this.donnees, this.contenus);
  final DateTime creeLe;
  final Donnees donnees;
  final Map<String, Uint8List> contenus;
}

const _magie = 'BOUCLE-SAUVEGARDE';
const _format = 1;
const _debutEntete = _magie.length + 5;

/// Sans 0, O, 1, I, L ni U : rien ne se confond sur un papier.
const _alphabet = '23456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Un mot de passe tiré au hasard : 24 signes, environ 118 bits.
String proposerMotDePasse() {
  final hasard = math.Random.secure();
  return [for (var g = 0; g < 6; g++) [for (var i = 0; i < 4; i++) _alphabet[hasard.nextInt(_alphabet.length)]].join()].join('-');
}

/// Une clé de 64 chiffres, comme celle des sauvegardes chiffrées de WhatsApp : environ 212 bits, à noter sur papier.
String proposerCleChiffres() {
  final hasard = math.Random.secure();
  return [for (var g = 0; g < 16; g++) [for (var i = 0; i < 4; i++) hasard.nextInt(10)].join()].join(' ');
}

/// Un mot de passe proposé par Arzèka, ou une clé de 64 chiffres, se retape sans se soucier des espaces, des tirets
/// ni des majuscules.
String _normaliser(String secret) {
  final s = secret.trim();
  final brut = s.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  if (brut.length == 64 && RegExp(r'^\d+$').hasMatch(brut)) return brut;
  return brut.length == 24 && brut.split('').every(_alphabet.contains) ? brut : s;
}

/// Une clé déjà tirée d'un secret. La copie automatique la garde dans le coffre du téléphone : elle écrit
/// sans redemander le secret, et le fichier s'ouvre ensuite avec ce même secret, sur n'importe quel téléphone.
class CleDeSauvegarde {
  const CleDeSauvegarde(this.cle, this.sel, this.cout);
  final Uint8List cle;
  final Uint8List sel;
  final Cout cout;

  Map<String, Object?> versJson() => {'cle': base64Encode(cle), 'sel': base64Encode(sel), 'cout': cout.versJson()};

  factory CleDeSauvegarde.depuisJson(Map<String, Object?> j) =>
      CleDeSauvegarde(base64Decode(j['cle'] as String), base64Decode(j['sel'] as String), Cout.depuisJson((j['cout'] as Map).cast<String, Object?>()));
}

Future<CleDeSauvegarde> preparerCle(String secret, {Cout cout = Cout.normal}) async {
  final sel = octetsAuHasard(16);
  return CleDeSauvegarde(await deriver(_normaliser(secret), sel, cout), sel, cout);
}

Future<Uint8List> ecrireAvecCle(Donnees donnees, Map<String, Uint8List> contenus, CleDeSauvegarde cle, DateTime maintenant) =>
    compute(_ecrire, (donnees.versJson(), contenus, '', maintenant, cle.cout, cle));

/// Null si le mot de passe convient, sinon ce qui lui manque.
String? defautDuMotDePasse(String secret) {
  final s = secret.trim();
  if (s.length < 10) return 'Au moins 10 signes\u00A0: une phrase courte, c’est facile à retenir.';
  if (s.split('').toSet().length < 5) return 'Trop de signes répétés.';
  return null;
}

Future<Uint8List> ecrireSauvegarde(Donnees donnees, Map<String, Uint8List> contenus, String secret, DateTime maintenant, {Cout cout = Cout.normal}) =>
    compute(_ecrire, (donnees.versJson(), contenus, _normaliser(secret), maintenant, cout, null));

Future<Uint8List> _ecrire((Map<String, Object?>, Map<String, Uint8List>, String, DateTime, Cout, CleDeSauvegarde?) x) async {
  final (donnees, contenus, secret, maintenant, cout, prete) = x;
  final sel = prete?.sel ?? octetsAuHasard(16), nonce = octetsAuHasard(12);
  final entete = utf8.encode(jsonEncode({
    'donnees': Donnees.version,
    'cree_le': maintenant.toIso8601String(),
    'derivation': {...cout.versJson(), 'sel': base64Encode(sel)},
    'chiffrement': {'nom': 'aes-256-gcm', 'nonce': base64Encode(nonce)},
    'compression': 'gzip',
  }));
  final debut = BytesBuilder(copy: false)
    ..add(ascii.encode(_magie))
    ..addByte(_format)
    ..add((ByteData(4)..setUint32(0, entete.length)).buffer.asUint8List())
    ..add(entete);
  final prefixe = debut.toBytes();
  final clair = gzip.encode(utf8.encode(jsonEncode({
    'donnees': donnees,
    'contenus': {for (final e in contenus.entries) e.key: base64Encode(e.value)},
  })));
  final boite = await AesGcm.with256bits().encrypt(clair, secretKey: SecretKey(prete?.cle ?? await deriver(secret, sel, cout)), nonce: nonce, aad: prefixe);
  return (BytesBuilder(copy: false)
        ..add(prefixe)
        ..add(boite.cipherText)
        ..add(boite.mac.bytes))
      .toBytes();
}

Future<Sauvegarde> lireSauvegarde(Uint8List fichier, String secret) async {
  final (creeLe, donnees, contenus) = await compute(_lire, (fichier, _normaliser(secret)));
  return Sauvegarde(creeLe, donnees, contenus);
}

/// Pour reconnaître le fichier avant de demander le mot de passe.
DateTime dateDeLaSauvegarde(Uint8List fichier) => DateTime.parse(_entete(fichier)['cree_le'] as String);

Map<String, Object?> _entete(Uint8List f) {
  if (f.length < _debutEntete || ascii.decode(f.sublist(0, _magie.length), allowInvalid: true) != _magie) {
    throw const SauvegardeIllisible('Ce fichier n’est pas une sauvegarde $deApp.');
  }
  if (f[_magie.length] != _format) {
    throw const SauvegardeIllisible('Cette sauvegarde vient d’une version plus récente $deApp. Mets d’abord l’application à jour.');
  }
  final longueur = ByteData.sublistView(f, _magie.length + 1, _debutEntete).getUint32(0);
  if (longueur > 4096 || f.length < _debutEntete + longueur + 16) throw const SauvegardeIllisible('Ce fichier est incomplet ou abîmé.');
  try {
    return (jsonDecode(utf8.decode(f.sublist(_debutEntete, _debutEntete + longueur))) as Map).cast<String, Object?>();
  } on Object {
    throw const SauvegardeIllisible('Ce fichier est incomplet ou abîmé.');
  }
}

Future<(DateTime, Donnees, Map<String, Uint8List>)> _lire((Uint8List, String) x) async {
  final (f, secret) = x;
  final entete = _entete(f);
  const abime = SauvegardeIllisible('Ce fichier est incomplet ou abîmé.');
  final List<int> clair;
  try {
    final derivation = (entete['derivation'] as Map).cast<String, Object?>();
    final chiffrement = (entete['chiffrement'] as Map).cast<String, Object?>();
    final cout = Cout.depuisJson(derivation);
    if (!cout.raisonnable || chiffrement['nom'] != 'aes-256-gcm' || entete['compression'] != 'gzip') throw abime;
    final cle = await deriver(secret, base64Decode(derivation['sel'] as String), cout);
    final debutContenu = _debutEntete + ByteData.sublistView(f, _magie.length + 1, _debutEntete).getUint32(0);
    final prefixe = Uint8List.sublistView(f, 0, debutContenu);
    clair = await AesGcm.with256bits().decrypt(
      SecretBox(Uint8List.sublistView(f, debutContenu, f.length - 16), nonce: base64Decode(chiffrement['nonce'] as String), mac: Mac(Uint8List.sublistView(f, f.length - 16))),
      secretKey: SecretKey(cle),
      aad: prefixe,
    );
  } on SecretBoxAuthenticationError {
    throw const SauvegardeIllisible('Le mot de passe n’est pas le bon, ou le fichier a été abîmé.');
  } on SauvegardeIllisible {
    rethrow;
  } on Object {
    throw abime;
  }
  try {
    final j = (jsonDecode(utf8.decode(gzip.decode(clair))) as Map).cast<String, Object?>();
    final donnees = (j['donnees'] as Map).cast<String, Object?>();
    if ((donnees['version'] as int) > Donnees.version) {
      throw const SauvegardeIllisible('Cette sauvegarde vient d’une version plus récente $deApp. Mets d’abord l’application à jour.');
    }
    return (
      DateTime.parse(entete['cree_le'] as String),
      Donnees.depuisJson(donnees),
      {for (final e in (j['contenus'] as Map).entries) e.key as String: base64Decode(e.value as String)},
    );
  } on SauvegardeIllisible {
    rethrow;
  } on Object {
    throw abime;
  }
}
