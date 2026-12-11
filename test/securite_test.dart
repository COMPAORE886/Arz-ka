import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/donnees/coffre.dart';
import 'package:arzeka/securite/empreinte.dart';
import 'package:arzeka/securite/sauvegarde.dart';
import 'package:arzeka/securite/verrou.dart';
import 'package:flutter_test/flutter_test.dart';

const leger = Cout(memoire: 64, iterations: 1);

class FausseBiometrie implements Biometrie {
  bool reponse = true;

  @override
  Future<bool> disponible() async => true;

  @override
  Future<bool> demander(String raison) async => reponse;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Argon2id donne le même résultat qu’OpenSSL', () async {
    // openssl kdf -keylen 32 -kdfopt pass:password -kdfopt salt:somesalt -kdfopt iter:2 -kdfopt memcost:65536 -kdfopt lanes:1 ARGON2ID
    final cle = await deriver('password', utf8.encode('somesalt'), const Cout(memoire: 65536, iterations: 2));
    expect([for (final o in cle) o.toRadixString(16).padLeft(2, '0')].join(), '09316115d5cf24ed5a15a31a3ba326e5cf32edc24702987c02b6566f61913cf7');
  });

  group('verrou', () {
    var le = DateTime(2026, 12, 10, 9);
    late CoffreMemoire coffre;
    late FausseBiometrie biometrie;
    Future<Verrou> creer() async {
      final v = Verrou(coffre, biometrie: biometrie, horloge: () => le, cout: leger);
      await v.demarrer();
      return v;
    }

    setUp(() {
      le = DateTime(2026, 12, 10, 9);
      coffre = CoffreMemoire();
      biometrie = FausseBiometrie();
    });

    test('sans code, rien n’est fermé ; avec un code, l’application s’ouvre fermée', () async {
      final v = await creer();
      expect(v.ferme, isFalse);
      await v.definir('4820');
      final suivant = await creer();
      expect(suivant.ferme, isTrue);
      expect(await suivant.ouvrir('1111'), Essai.mauvais);
      expect(suivant.ferme, isTrue);
      expect(await suivant.ouvrir('4820'), Essai.bon);
      expect(suivant.ferme, isFalse);
    });

    test('le code n’est écrit nulle part', () async {
      await (await creer()).definir('482051');
      expect(coffre.contenu.values.single, isNot(contains('482051')));
    });

    test('cinq essais ratés, puis des attentes de plus en plus longues, même après un redémarrage', () async {
      await (await creer()).definir('4820');
      var v = await creer();
      for (var i = 0; i < 5; i++) {
        expect(await v.ouvrir('0001'), Essai.mauvais);
      }
      expect(v.attente, const Duration(seconds: 30));
      expect(await v.ouvrir('4820'), Essai.bloque);
      v = await creer();
      expect(v.attente, const Duration(seconds: 30));
      le = le.subtract(const Duration(days: 1)); // reculer l'horloge ne sert à rien
      expect(v.attente, const Duration(seconds: 30));
      le = le.add(const Duration(days: 1, seconds: 31));
      expect(await v.ouvrir('0002'), Essai.mauvais);
      expect(v.attente, const Duration(minutes: 1));
      le = le.add(const Duration(minutes: 2));
      expect(await v.ouvrir('4820'), Essai.bon);
      expect(v.essais, 0);
    });

    test('il se referme après le délai choisi, et cache l’écran dès qu’on le quitte', () async {
      final v = await creer();
      await v.definir('4820');
      await v.regler(delai: DelaiVerrou.uneMinute);
      v.sortir();
      expect(v.couvert, isTrue);
      le = le.add(const Duration(seconds: 30));
      v.revenir();
      expect((v.ferme, v.couvert), (false, false));
      v.sortir();
      le = le.add(const Duration(seconds: 61));
      v.revenir();
      expect(v.ferme, isTrue);
    });

    test('l’empreinte n’ouvre que si on l’a choisie', () async {
      final v = await creer();
      await v.definir('4820');
      v.fermer();
      expect(await v.ouvrirParBiometrie(), isFalse);
      await v.regler(biometrie: true);
      biometrie.reponse = false;
      expect(await v.ouvrirParBiometrie(), isFalse);
      biometrie.reponse = true;
      expect(await v.ouvrirParBiometrie(), isTrue);
      await v.retirer();
      expect(coffre.contenu, isEmpty);
    });

    test('codes trop faciles', () {
      expect(['1234', '0000', '987654', '111111'].every(Verrou.codeFacile), isTrue);
      expect(['4820', '1235', '2468'].any(Verrou.codeFacile), isFalse);
      expect(Verrou.codeValable('12a4'), isFalse);
    });
  });

  group('sauvegarde', () {
    final le = DateTime(2026, 12, 10, 9);
    final donnees = exempleAwa(le);
    final contenus = {'p1': Uint8List.fromList(List.generate(5000, (i) => i % 251))};
    const phrase = 'le mil pousse à Saponé';

    test('ce qui est sauvegardé se relit à l’identique', () async {
      final f = await ecrireSauvegarde(donnees, contenus, phrase, le, cout: leger);
      expect(dateDeLaSauvegarde(f), le);
      final s = await lireSauvegarde(f, '  $phrase ');
      expect(jsonEncode(s.donnees.versJson()), jsonEncode(donnees.versJson()));
      expect(s.contenus['p1'], contenus['p1']);
    });

    test('le fichier ne dit rien : ni prénom, ni montant, ni note', () async {
      final f = latin1.decode(await ecrireSauvegarde(donnees, contenus, phrase, le, cout: leger));
      for (final mot in ['Awa', 'Salaire', 'banque', '185000']) {
        expect(f, isNot(contains(mot)));
      }
    });

    test('mauvais mot de passe, fichier coupé, modifié ou étranger : refusé, avec une phrase', () async {
      final f = await ecrireSauvegarde(donnees, contenus, phrase, le, cout: leger);
      Future<void> refuse(Uint8List x, String secret, String message) =>
          expectLater(lireSauvegarde(x, secret), throwsA(isA<SauvegardeIllisible>().having((e) => e.message, 'message', contains(message))));
      await refuse(f, 'une autre phrase', 'mot de passe');
      await refuse(Uint8List.sublistView(f, 0, f.length - 40), phrase, 'mot de passe');
      for (final position in [60, f.length ~/ 2, f.length - 3]) {
        await refuse(Uint8List.fromList(f)..[position] ^= 1, phrase, '');
      }
      await refuse(Uint8List.sublistView(f, 0, 30), phrase, 'abîmé');
      await refuse(utf8.encode('{"version":2}'), phrase, 'pas une sauvegarde');
      await refuse(Uint8List.fromList(f)..[17] = 9, phrase, 'plus récente');
    });

    test('un coût de calcul démesuré est refusé avant de remplir la mémoire', () async {
      final f = await ecrireSauvegarde(donnees, contenus, phrase, le, cout: leger);
      // « 64 » devient « 99999999 » dans l'en-tête, dont la longueur suit.
      final longueur = ByteData.sublistView(f, 18, 22).getUint32(0);
      final entete = utf8.encode(utf8.decode(f.sublist(22, 22 + longueur)).replaceFirst('"memoire":64', '"memoire":99999999'));
      final faux = Uint8List.fromList([...f.sublist(0, 18), ...(ByteData(4)..setUint32(0, entete.length)).buffer.asUint8List(), ...entete, ...f.sublist(22 + longueur)]);
      await expectLater(lireSauvegarde(faux, phrase), throwsA(isA<SauvegardeIllisible>()));
    });

    test('le mot de passe proposé se retape sans tirets ni majuscules', () async {
      final propose = proposerMotDePasse();
      expect(propose, matches(RegExp(r'^([2-9A-HJ-KMNP-TV-Z]{4}-){5}[2-9A-HJ-KMNP-TV-Z]{4}$')));
      expect(defautDuMotDePasse(propose), isNull);
      final f = await ecrireSauvegarde(const Donnees(), const {}, propose, le, cout: leger);
      await lireSauvegarde(f, propose.toLowerCase().replaceAll('-', ' '));
      expect(defautDuMotDePasse('court'), isNotNull);
      expect(defautDuMotDePasse('aaaaaaaaaaaa'), isNotNull);
    });

    test('une sauvegarde écrite par la version 1.1 se lira toujours', () async {
      final modele = File('test/fixtures/sauvegarde_format1.boucle');
      if (!modele.existsSync()) {
        modele.parent.createSync(recursive: true);
        modele.writeAsBytesSync(await ecrireSauvegarde(donnees, const {}, phrase, le, cout: leger));
      }
      final s = await lireSauvegarde(modele.readAsBytesSync(), phrase);
      expect(s.donnees.reglages!.prenom, 'Awa');
      expect(s.donnees.operations, isNotEmpty);
    });
  });
}
