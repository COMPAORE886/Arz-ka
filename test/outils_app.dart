/// Lancer l'application entière dans un test : un téléphone, les données d'Awa, des gestes courts.
library;

import 'dart:convert';

import 'package:boucle/app.dart';
import 'package:boucle/composants/clavier.dart';
import 'package:boucle/domaine/exemple.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/donnees/coffre.dart';
import 'package:boucle/donnees/depot.dart';
import 'package:boucle/donnees/fichiers.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:boucle/securite/verrou.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Un jeudi de décembre, à mi-chemin entre deux paies.
final maintenantDesTests = DateTime(2026, 12, 10, 9, 30);

class SansBiometrie implements Biometrie {
  @override
  Future<bool> disponible() async => false;
  @override
  Future<bool> demander(String raison) async => false;
}

class AucunFichier implements Fichiers {
  @override
  Future<FichierJoint?> choisir({List<String>? extensions}) async => null;
  @override
  Future<bool> enregistrer(String nom, Uint8List octets) async => false;
}

/// Un relevé de banque : deux lignes nouvelles, une déjà notée par Awa, une trop ancienne, une incomprise.
class UnReleve extends AucunFichier {
  @override
  Future<FichierJoint?> choisir({List<String>? extensions}) async => FichierJoint('releve-decembre.csv', 'text/csv',
      utf8.encode('Date;Libellé;Débit;Crédit\n09/12/2026;Pharmacie du Progrès, avenue Kwamé N’Krumah;6 500;\n08/12/2026;Virement reçu;;20 000\n29/11/2026;Loyer;40 000;\n01/01/2020;Ancien;500;\nhier;Café;300;\n'));
}

const onglets = ['Calendrier', 'Dépenses', 'Plan', 'Mon mois'];

/// Un téléphone récent (390 × 844 points), animations coupées pour que les tests se posent.
Future<BoucleEtat> lancer(WidgetTester tester, {Donnees? donnees, Future<Depot> Function()? ouvrir, Verrou? verrou, Size ecran = const Size(390, 844), double texte = 1, Fichiers? fichiers, bool animations = false, bool poser = true}) async {
  tester.view.physicalSize = ecran * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !animations);
  tester.platformDispatcher.textScaleFactorTestValue = texte;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final etat = BoucleEtat(ouvrir ?? () async => DepotMemoire(donnees ?? const Donnees()), horloge: () => maintenantDesTests);
  await etat.demarrer();
  await tester.pumpWidget(BoucleApp(
    etat: etat,
    verrou: verrou ?? Verrou(CoffreMemoire(), biometrie: SansBiometrie()),
    fichiers: fichiers ?? AucunFichier(),
  ));
  if (poser) await tester.pumpAndSettle();
  return etat;
}

Future<BoucleEtat> lancerAvecAwa(WidgetTester tester, {Size ecran = const Size(390, 844), double texte = 1, ChoixTheme theme = ChoixTheme.systeme}) {
  final d = exempleAwa(maintenantDesTests);
  return lancer(tester, donnees: d.copyWith(reglages: d.reglages!.copyWith(theme: theme)), ecran: ecran, texte: texte, fichiers: UnReleve());
}

Future<void> taper(WidgetTester tester, String chiffres) async {
  for (final t in chiffres.split(' ')) {
    await tester.tap(find.descendant(of: find.byType(ClavierMontant), matching: find.text(t)));
    await tester.pump();
  }
}

Future<void> onglet(WidgetTester tester, String nom) async {
  await tester.tap(find.bySemanticsLabel(nom).last);
  await tester.pumpAndSettle();
}

/// Descend jusqu'en bas de la page : tout ce qu'elle contient se construit et se mesure.
Future<void> toutParcourir(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    final defilables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
    if (defilables.evaluate().isEmpty) return;
    await tester.drag(defilables.first, const Offset(0, -500), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}
