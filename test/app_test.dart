import 'dart:convert';

import 'package:boucle/app.dart';
import 'package:boucle/composants/clavier.dart';
import 'package:boucle/domaine/depart.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/donnees/depot.dart';
import 'package:boucle/domaine/format.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Un téléphone récent (390 × 844 points), animations coupées pour que les tests se posent.
Future<BoucleEtat> lancer(WidgetTester tester, {bool exemple = false}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final etat = BoucleEtat(DepotMemoire(), horloge: () => DateTime(2026, 12, 10, 9, 30));
  await etat.demarrer();
  if (exemple) await etat.chargerExemple();
  await tester.pumpWidget(BoucleApp(etat: etat));
  await tester.pumpAndSettle();
  return etat;
}

Future<void> taper(WidgetTester tester, String chiffres) async {
  for (final t in chiffres.split(' ')) {
    await tester.tap(find.descendant(of: find.byType(ClavierMontant), matching: find.text(t)));
    await tester.pump();
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('premier lancement : du salaire aux calebasses, puis le chiffre du jour', (tester) async {
    final etat = await lancer(tester);
    expect(find.text('Ton salaire, jusqu’au bout du mois.'), findsOneWidget);

    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Awa');
    await taper(tester, '1 8 5 000');
    expect(find.text(fcfa(185000)), findsOneWidget);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('28'));
    await tester.pump();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();

    expect(find.text('Tes calebasses'), findsOneWidget);
    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();

    expect(etat.configure, isTrue);
    expect(etat.reglages!.salaireHabituel, 185000);
    expect(etat.reglages!.jourDePaie, 28);
    expect(etat.reglages!.prenom, 'Awa');
    expect(etat.donnees.calebasses, hasLength(11));
    // Le 10 décembre, entre la paie du 28 novembre et celle du 28 décembre : 18 jours sur 30.
    expect(etat.bilan!.cycle.depart, isTrue);
    expect(etat.bilan!.cycle.salaire, 111000);
    expect(etat.bilan!.joursRestants, 18);
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsOneWidget);
  });

  group('premier mois', () {
    Future<BoucleEtat> configure(DateTime le, {int? reste}) async {
      final etat = BoucleEtat(DepotMemoire(), horloge: () => le);
      await etat.demarrer();
      await etat.configurer(salaire: 185000, jourDePaie: 28, calebasses: calebassesProposees, resteAujourdhui: reste);
      return etat;
    }

    test('entre deux paies, il part de ce qui reste et des jours qui restent', () async {
      final etat = await configure(DateTime(2026, 12, 10, 8), reste: 90000);
      final b = etat.bilan!;
      expect(b.cycle.debut, DateTime(2026, 12, 10));
      expect(b.revenus, 90000);
      expect(b.cycle.reparti, 90000); // pas de reliquat hors calebasse au départ
      expect(b.nonReparti, 0);
      expect(b.quotidienPrevu, lessThan(78000));
      expect(b.partDuJour, b.quotidienPrevu ~/ 18);
    });

    test('le jour de paie, le reste déclaré est ignoré : on part du salaire', () async {
      final etat = await configure(DateTime(2026, 12, 28, 8), reste: 50000);
      expect(etat.bilan!.cycle.depart, isFalse);
      expect(etat.bilan!.cycle.debut, DateTime(2026, 12, 28));
      expect(etat.bilan!.revenus, 185000);
    });

    test('le cycle de départ survit à l’enregistrement', () async {
      final etat = await configure(DateTime(2026, 12, 10, 8), reste: 90000);
      final relu = Donnees.depuisJson(jsonDecode(jsonEncode(etat.donnees.versJson())) as Map<String, Object?>);
      expect(relu.cycles.single.depart, isTrue);
    });
  });

  testWidgets('noter une dépense du marché baisse le chiffre du jour d’autant', (tester) async {
    final etat = await lancer(tester, exemple: true);
    final avant = etat.bilan!.disponibleAujourdhui;

    await tester.tap(find.bySemanticsLabel('Noter une dépense'));
    await tester.pumpAndSettle();
    await taper(tester, '2 000');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Marché et repas'));
    await tester.pump();
    await tester.tap(find.text('Noter ${fcfa(2000)}'));
    await tester.pumpAndSettle();

    expect(etat.bilan!.disponibleAujourdhui, avant - 2000);
    expect(etat.donnees.operations.first.montant, 2000);
    expect(etat.donnees.operations.first.calebasseId, 'marche');

    // « Annuler » dans le message remet tout comme avant.
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(etat.bilan!.disponibleAujourdhui, avant);
  });

  testWidgets('les quatre onglets s’affichent sans débordement', (tester) async {
    await lancer(tester, exemple: true);
    for (final onglet in ['Calebasses', 'Historique', 'Réglages', 'Mon mois']) {
      await tester.tap(find.bySemanticsLabel(onglet));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('texte agrandi à 130 % : ni le premier lancement ni les onglets ne débordent', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final etat = await lancer(tester);
    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();
    await taper(tester, '2 5 0 000');
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('C’est parti'));
    await tester.pumpAndSettle();
    expect(etat.configure, isTrue);
    await etat.chargerExemple();
    await tester.pumpAndSettle();
    for (final onglet in ['Calebasses', 'Historique', 'Réglages', 'Mon mois']) {
      await tester.tap(find.bySemanticsLabel(onglet));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('le thème sombre se choisit dans les réglages', (tester) async {
    final etat = await lancer(tester, exemple: true);
    await tester.tap(find.bySemanticsLabel('Réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    expect(etat.reglages!.theme.name, 'sombre');
    expect(Theme.of(tester.element(find.text('Réglages').first)).brightness, Brightness.dark);
  });
}
