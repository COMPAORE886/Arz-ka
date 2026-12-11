/// Les calculs lents et volontairement coûteux : transformer un secret en clé (Argon2id, RFC 9106).
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Le coût du calcul, écrit à côté de chaque empreinte pour pouvoir l'augmenter plus tard.
class Cout {
  const Cout({required this.memoire, required this.iterations, this.parallele = 1});

  /// En kibioctets.
  final int memoire;
  final int iterations;
  final int parallele;

  /// Le minimum conseillé par l'OWASP pour Argon2id (19 Mio, deux passages).
  static const normal = Cout(memoire: 19456, iterations: 2);

  /// Refuse les valeurs absurdes d'un fichier fabriqué pour saturer la mémoire du téléphone.
  bool get raisonnable => memoire >= 8 && memoire <= 262144 && iterations >= 1 && iterations <= 10 && parallele >= 1 && parallele <= 4;

  Map<String, Object?> versJson() => {'nom': 'argon2id', 'memoire': memoire, 'iterations': iterations, 'parallele': parallele};

  factory Cout.depuisJson(Map<String, Object?> j) {
    if (j['nom'] != 'argon2id') throw const FormatException('Fonction de dérivation inconnue.');
    return Cout(memoire: j['memoire'] as int, iterations: j['iterations'] as int, parallele: j['parallele'] as int);
  }
}

Uint8List octetsAuHasard(int n) {
  final hasard = math.Random.secure();
  return Uint8List.fromList([for (var i = 0; i < n; i++) hasard.nextInt(256)]);
}

Future<Uint8List> deriver(String secret, List<int> sel, Cout cout, {int longueur = 32}) async {
  final cle = await Argon2id(memory: cout.memoire, parallelism: cout.parallele, iterations: cout.iterations, hashLength: longueur)
      .deriveKey(secretKey: SecretKey(utf8.encode(secret)), nonce: sel);
  return Uint8List.fromList(await cle.extractBytes());
}

/// Compare sans s'arrêter au premier octet différent : le temps de réponse ne dit rien du secret.
bool memesOctets(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var ecart = 0;
  for (var i = 0; i < a.length; i++) {
    ecart |= a[i] ^ b[i];
  }
  return ecart == 0;
}
