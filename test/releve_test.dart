import 'dart:convert';

import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/domaine/releve.dart';
import 'package:arzeka/domaine/verifications.dart';
import 'package:arzeka/rapports/tableaux.dart';
import 'package:arzeka/rapports/tableur.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

List<(DateTime, String, int)> lues(String texte, {Encoding codage = utf8}) =>
    [for (final l in lireReleve(codage.encode(texte)).lignes) (DateTime(l.date.year, l.date.month, l.date.day), l.libelle, l.montant)];

void main() {
  final le3 = DateTime(2026, 12, 3);

  test('les formats courants donnent les mêmes opérations', () {
    final attendu = [(le3, 'Marché', -1500), (le3, 'Salaire', 185000)];
    expect(lues('Date;Libellé;Montant\r\n03/12/2026;Marché;-1 500\r\n03/12/2026;Salaire;185 000\r\n'), attendu);
    expect(lues('date,description,amount\n2026-12-03,Marché,"-1,500.00"\n2026-12-03 08:15,Salaire,"185,000"\n'), attendu);
    expect(lues('Date\tMotif\tMontant\n3-12-26\tMarché\t(1.500,00)\n3.12.2026\tSalaire\t185.000 FCFA', codage: latin1), attendu);
    expect(lues('BANQUE DU FASO;;;;\nCompte 0123;;;;\nDate valeur;Date opération;Libellé;Débit;Crédit\n04/12/2026;03/12/2026;Marché;1 500,00;\n04/12/2026;03/12/2026;Salaire;;185 000,00\n;;Total;;\n'), attendu);
  });

  test('guillemets, retours à la ligne et formules désarmées', () {
    expect(lues('Date;Libellé;Montant\n03/12/2026;"Riz; dit ""gras""\nau maquis";-1000\n03/12/2026;\'=1+1;-5\n'), [(le3, 'Riz; dit "gras" au maquis', -1000), (le3, '=1+1', -5)]);
  });

  test('une ligne incomprise est refusée avec son numéro, les autres passent', () {
    final r = lireReleve(utf8.encode('Date;Libellé;Montant\n31/02/2026;a;-5\n03/12/2026;b;12,50\n;c;-5\n03/12/2026;d;abc\n03/12/2026;e;-700\n'));
    expect([for (final l in r.lignes) l.montant], [-700]);
    expect([for (final (n, _) in r.refus) n], [2, 3, 4, 5]);
    expect(r.refus[1].$2, contains('centimes'));
  });

  test('un fichier inutilisable explique quoi faire', () {
    expect(() => lireReleve(utf8.encode('bonjour')), throwsA(isA<Refus>()));
    expect(() => lireReleve([0x50, 0x4B, 3, 4, 0, 0]), throwsA(isA<Refus>().having((r) => r.message, 'message', contains('CSV'))));
    expect(() => lireReleve(utf8.encode('Date;Montant\n')), throwsA(isA<Refus>()));
    final boucle = ecrireCsv(tableauOperations(mois(debut: DateTime(2026, 11, 28)), [op(TypeOperation.depense, 500, le3)]));
    expect(() => lireReleve(boucle), throwsA(isA<Refus>().having((r) => r.message, 'message', contains('sauvegarde'))));
  });

  test('les doublons sont comptés un par un, à deux jours près', () {
    final d = mois(debut: DateTime(2026, 11, 28), operations: [
      op(TypeOperation.depense, 1500, DateTime(2026, 12, 3, 12), calebasse: 'marche', note: 'Riz gras'),
      op(TypeOperation.transfert, 9000, DateTime(2026, 12, 5), compte: 'especes', vers: 'mobile', frais: 100),
      op(TypeOperation.depense, 700, DateTime(2026, 12, 6), compte: 'mobile'),
    ]);
    final r = lireReleve(utf8.encode('Date;Libellé;Montant\n'
        '03/12/2026;Riz;-1500\n03/12/2026;Riz encore;-1500\n07/12/2026;Transfert;-9100\n06/12/2026;Autre compte;-700\n27/11/2026;Avant;-10\n31/12/2026;Plus tard;-10\n'));
    expect(comparerReleve(r.lignes, d, especes, DateTime(2026, 12, 10, 9)),
        [EtatLigne.dejaNotee, EtatLigne.nouvelle, EtatLigne.dejaNotee, EtatLigne.nouvelle, EtatLigne.tropTot, EtatLigne.future]);
    expect(calebassesParLibelle(d), {'riz gras': 'marche'});
  });
}
