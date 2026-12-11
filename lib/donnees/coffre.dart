/// Le petit coffre des secrets : la clé de la base et l'empreinte du code.
/// Sur Android, il s'appuie sur le Keystore ; sur iPhone, sur le trousseau.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class Coffre {
  Future<String?> lire(String cle);
  Future<void> ecrire(String cle, String valeur);
  Future<void> effacer(String cle);
}

class CoffreTelephone implements Coffre {
  // Par défaut, ce paquet vide le coffre à la première erreur de lecture : la clé de la base serait perdue,
  // et toutes les données avec elle. On préfère l'erreur, que l'application sait expliquer.
  static const _stockage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.unlocked_this_device),
  );

  @override
  Future<String?> lire(String cle) => _stockage.read(key: 'boucle.$cle');

  @override
  Future<void> ecrire(String cle, String valeur) => _stockage.write(key: 'boucle.$cle', value: valeur);

  @override
  Future<void> effacer(String cle) => _stockage.delete(key: 'boucle.$cle');
}

class CoffreMemoire implements Coffre {
  final Map<String, String> contenu = {};

  @override
  Future<String?> lire(String cle) async => contenu[cle];

  @override
  Future<void> ecrire(String cle, String valeur) async => contenu[cle] = valeur;

  @override
  Future<void> effacer(String cle) async => contenu.remove(cle);
}
