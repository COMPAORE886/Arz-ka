import 'dart:convert';

import 'package:boucle/app.dart';
import 'package:boucle/composants/argent.dart';
import 'package:boucle/composants/clavier.dart';
import 'package:boucle/composants/pave_code.dart';
import 'package:boucle/domaine/depart.dart';
import 'package:boucle/domaine/exemple.dart';
import 'package:boucle/domaine/format.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/donnees/coffre.dart';
import 'package:boucle/donnees/depot.dart';
import 'package:boucle/donnees/fichiers.dart';
import 'package:boucle/ecrans/a_venir.dart';
import 'package:boucle/ecrans/analyses.dart';
import 'package:boucle/ecrans/calebasses.dart';
import 'package:boucle/ecrans/comptes.dart';
import 'package:boucle/ecrans/dettes.dart';
import 'package:boucle/ecrans/et_si.dart';
import 'package:boucle/ecrans/fiches.dart';
import 'package:boucle/ecrans/import.dart';
import 'package:boucle/ecrans/objectifs.dart';
import 'package:boucle/ecrans/operations.dart';
import 'package:boucle/ecrans/paie.dart';
import 'package:boucle/ecrans/rapports.dart';
import 'package:boucle/ecrans/reglages.dart';
import 'package:boucle/ecrans/sauvegarde.dart';
import 'package:boucle/ecrans/securite.dart';
import 'package:boucle/ecrans/tontines.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:boucle/securite/empreinte.dart';
import 'package:boucle/securite/verrou.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

final _le = DateTime(2026, 12, 10, 9, 30);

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

class DepotEnPanne extends DepotMemoire {
  DepotEnPanne(super.donnees);
  @override
  Future<void> enregistrer(Donnees avant, Donnees apres, {Map<String, Uint8List> contenus = const {}}) => Future.error(StateError('mémoire pleine'));
}

const onglets = ['Opérations', 'Plan', 'Analyses', 'Mon mois'];

/// Un téléphone récent (390 × 844 points), animations coupées pour que les tests se posent.
Future<BoucleEtat> lancer(WidgetTester tester, {Donnees? donnees, Future<Depot> Function()? ouvrir, Verrou? verrou, Size ecran = const Size(390, 844), double texte = 1, Fichiers? fichiers}) async {
  tester.view.physicalSize = ecran * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  tester.platformDispatcher.textScaleFactorTestValue = texte;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final etat = BoucleEtat(ouvrir ?? () async => DepotMemoire(donnees ?? const Donnees()), horloge: () => _le);
  await etat.demarrer();
  await tester.pumpWidget(BoucleApp(
    etat: etat,
    verrou: verrou ?? Verrou(CoffreMemoire(), biometrie: SansBiometrie()),
    fichiers: fichiers ?? AucunFichier(),
  ));
  await tester.pumpAndSettle();
  return etat;
}

Future<BoucleEtat> lancerAvecAwa(WidgetTester tester, {Size ecran = const Size(390, 844), double texte = 1, ChoixTheme theme = ChoixTheme.systeme}) {
  final d = exempleAwa(_le);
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

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('boucle/ecran'), (_) async => null));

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
    await tester.ensureVisible(find.text('Orange Money'));
    await tester.tap(find.text('Orange Money'));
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
    expect(etat.donnees.comptes.single.type, TypeCompte.orangeMoney);
    expect(etat.donnees.calebasses, hasLength(11));
    // Le 10 décembre, entre la paie du 28 novembre et celle du 28 décembre : 18 jours sur 30.
    expect(etat.bilan!.cycle.depart, isTrue);
    expect(etat.bilan!.entrees, 111000);
    expect(etat.bilan!.joursRestants, 18);
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsOneWidget);
  });

  testWidgets('noter une dépense du marché baisse le chiffre du jour d’autant, et « Annuler » la reprend', (tester) async {
    final etat = await lancerAvecAwa(tester);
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

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(etat.bilan!.disponibleAujourdhui, avant);
  });

  testWidgets('déclarer sa paie ouvre un nouveau mois et ramène à « Mon mois »', (tester) async {
    final etat = await lancer(tester);
    await etat.configurer(salaire: 185000, jourDePaie: 28, calebasses: calebassesProposees, resteAujourdhui: 60000);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Déclarer une paie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Répartir dans les calebasses'));
    await tester.pumpAndSettle();
    // Le même jour, ce qui restait au départ s'ajoute au salaire.
    expect(find.text('Répartir ${fcfa(245000)}'), findsOneWidget);
    await tester.tap(find.text('Valider ma paie'));
    await tester.pumpAndSettle();
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsOneWidget);
    expect(etat.bilan!.entrees, 245000);
    expect(etat.donnees.operations.where((o) => o.type == TypeOperation.salaire), hasLength(1));
  });

  group('aucun écran ne déborde', () {
    final ecrans = <String, Widget Function()>{
      'calebasses': () => const EcranCalebasses(),
      'ce qui arrive': () => const EcranAVenir(),
      'objectifs': () => const EcranObjectifs(),
      'dettes': () => const EcranDettes(),
      'tontines': () => const EcranTontines(),
      'fiches': () => const EcranFiches(),
      'et si': () => const EcranEtSi(),
      'paie': () => const EcranPaie(),
      'comptes': () => const EcranComptes(),
      'opérations': () => const EcranOperations(),
      'analyses': () => const EcranAnalyses(),
      'rapports': () => const EcranRapports(),
      'sauvegarde': () => const EcranSauvegarde(),
      'réglages': () => const EcranReglages(),
    };
    for (final (nom, taille, texte, theme) in [
      ('téléphone courant', const Size(390, 844), 1.0, ChoixTheme.clair),
      ('petit téléphone', const Size(320, 568), 1.0, ChoixTheme.sombre),
      ('texte à 130 %', const Size(390, 844), 1.3, ChoixTheme.noir),
      ('texte à 200 %', const Size(390, 844), 2.0, ChoixTheme.clair),
    ]) {
      testWidgets(nom, (tester) async {
        final fautes = <String>[];
        var ou = '';
        final ancien = FlutterError.onError;
        FlutterError.onError = (d) => fautes.add('$ou : ${d.exceptionAsString().split('\n').first} ${RegExp(r'lib/\S+').firstMatch(d.toString())?[0] ?? ''}');
        addTearDown(() => FlutterError.onError = ancien);
        final etat = await lancerAvecAwa(tester, ecran: taille, texte: texte, theme: theme);
        for (final o in onglets) {
          ou = o;
          await onglet(tester, o);
          await toutParcourir(tester);
        }
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        for (final MapEntry(key: cle, value: ecran) in ecrans.entries) {
          ou = cle;
          nav.push(MaterialPageRoute<void>(builder: (_) => Material(child: ecran())));
          await tester.pumpAndSettle();
          await toutParcourir(tester);
          nav.pop();
          await tester.pumpAndSettle();
        }
        ou = 'import';
        nav.push(MaterialPageRoute<void>(builder: (_) => const EcranImport()));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Choisir un fichier CSV', skipOffstage: false));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Choisir un fichier CSV'));
        await tester.pumpAndSettle();
        await toutParcourir(tester);
        nav.pop();
        await tester.pumpAndSettle();
        ou = 'visite';
        etat.visiter();
        await tester.pumpAndSettle();
        FlutterError.onError = ancien;
        expect(fautes.toSet().join('\n'), isEmpty);
      });
    }

    testWidgets('premier lancement, petit écran et grand texte', (tester) async {
      for (final (taille, texte) in [(const Size(320, 568), 1.0), (const Size(390, 844), 1.6)]) {
        final etat = await lancer(tester, ecran: taille, texte: texte);
        await tester.tap(find.text('Commencer'));
        await tester.pumpAndSettle();
        await taper(tester, '2 5 0 000');
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('Continuer'));
          await tester.pumpAndSettle();
          await toutParcourir(tester);
        }
        await tester.tap(find.text('C’est parti'));
        await tester.pumpAndSettle();
        expect(etat.configure, isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('importer un relevé : on voit tout avant, les doublons restent décochés, tout s’annule', (tester) async {
    final etat = await lancerAvecAwa(tester);
    final avant = etat.donnees.operations.length, solde = etat.livre.soldes['banque']!;
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => const EcranImport()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Compte en banque'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir un fichier CSV'));
    await tester.pumpAndSettle();
    expect(find.text('4 opérations lues, dont 1 déjà notée'), findsOneWidget);
    expect(find.textContaining('Ligne 6'), findsOneWidget);
    expect(etat.donnees.operations, hasLength(avant));
    await tester.tap(find.text('Ajouter 2 opérations'));
    await tester.pumpAndSettle();
    expect(etat.livre.soldes['banque'], solde - 6500 + 20000);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(etat.donnees.operations, hasLength(avant));
  });

  testWidgets('visiter l’exemple ne touche pas aux vraies données', (tester) async {
    final etat = await lancer(tester);
    await tester.tap(find.text('Voir avec l’exemple d’Awa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu visites l’exemple'), findsOneWidget);
    await etat.noterDepense(montant: 500, calebasseId: 'marche');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(etat.configure, isFalse);
    expect(find.text('Commencer'), findsOneWidget);
  });

  testWidgets('en mode discret, aucun montant ne se lit nulle part', (tester) async {
    final etat = await lancerAvecAwa(tester);
    await etat.modifierReglages(etat.reglages!.copyWith(discret: true));
    await tester.pumpAndSettle();
    for (final o in onglets) {
      await onglet(tester, o);
      for (var i = 0; i < 8; i++) {
        final lus = [
          for (final t in tester.widgetList<RichText>(find.byType(RichText))) t.text.toPlainText(),
        ].where((t) => RegExp('\\d${fine}F').hasMatch(t));
        expect(lus, isEmpty, reason: 'onglet $o');
        final defilables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
        await tester.drag(defilables.first, const Offset(0, -400), warnIfMissed: false);
        await tester.pumpAndSettle();
      }
    }
    expect(find.text(montantCache), findsWidgets);
    await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Montrer les montants'));
    await tester.pumpAndSettle();
    expect(etat.masque, isFalse);
  });

  testWidgets('le code ferme l’application, et « Tout effacer » le redemande', (tester) async {
    final coffre = CoffreMemoire();
    final verrou = Verrou(coffre, biometrie: SansBiometrie(), horloge: () => _le, cout: const Cout(memoire: 64, iterations: 1));
    await tester.runAsync(() => verrou.definir('2580'));
    verrou.fermer();
    await lancer(tester, donnees: exempleAwa(_le), verrou: verrou);
    Future<void> composer(String code) async {
      for (final c in code.split('')) {
        await tester.tap(find.descendant(of: find.byType(PaveCode), matching: find.text(c)));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pumpAndSettle();
    }

    expect(find.text('Ton code'), findsOneWidget);
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsNothing);
    await composer('1111');
    expect(find.text('Ce n’est pas le bon code.'), findsOneWidget);
    await composer('2580');
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsNothing);
    expect(find.text('Ton code'), findsOneWidget);
    await composer('2580');

    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Tout effacer'), 300, scrollable: find.byType(Scrollable).hitTestable().first);
    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tout effacer').last);
    await tester.pumpAndSettle();
    expect(find.text('Ton code, pour tout effacer'), findsOneWidget);
    await composer('2580');
    expect(find.text('Commencer'), findsOneWidget);
    expect(verrou.actif, isFalse);
  });

  testWidgets('choisir un code : trop facile refusé, puis deux fois le même', (tester) async {
    final verrou = Verrou(CoffreMemoire(), biometrie: SansBiometrie(), cout: const Cout(memoire: 64, iterations: 1));
    await lancer(tester, donnees: exempleAwa(_le), verrou: verrou);
    tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => EcranSecurite(verrou: verrou)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demander un code'));
    await tester.pumpAndSettle();
    Future<void> composer(String code) async {
      for (final c in code.split('')) {
        await tester.tap(find.descendant(of: find.byType(PaveCode), matching: find.text(c)));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pumpAndSettle();
    }

    await composer('123456');
    expect(find.textContaining('Trop facile'), findsOneWidget);
    await composer('258036');
    expect(find.text('Encore une fois'), findsOneWidget);
    await composer('258037');
    expect(find.textContaining('différents'), findsOneWidget);
    await composer('258036');
    await composer('258036');
    expect(verrou.actif, isTrue);
    expect(find.text('Changer le code'), findsOneWidget);
  });

  testWidgets('une écriture impossible se dit, et l’écran revient à la vérité', (tester) async {
    final etat = await lancer(tester, ouvrir: () async => DepotEnPanne(exempleAwa(_le)));
    final avant = etat.bilan!.disponibleAujourdhui;
    await expectLater(etat.noterDepense(montant: 700, calebasseId: 'marche'), throwsA(isA<EcritureImpossible>()));
    await tester.pumpAndSettle();
    expect(find.text('Pas enregistré'), findsOneWidget);
    expect(etat.bilan!.disponibleAujourdhui, avant);
  });

  testWidgets('des données illisibles s’expliquent, et rien n’est remplacé sans accord', (tester) async {
    var ouvertures = 0;
    final etat = await lancer(tester, ouvrir: () async {
      ouvertures++;
      throw DonneesIllisibles('Le fichier des données est abîmé.', () async => DepotMemoire());
    });
    expect(find.text('Tes données ne s’ouvrent pas'), findsOneWidget);
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(ouvertures, 2);
    await tester.tap(find.text('Repartir d’une base vide'));
    await tester.pumpAndSettle();
    expect(etat.panne, isNotNull);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(etat.panne, isNull);
    expect(find.text('Commencer'), findsOneWidget);
  });

  testWidgets('le thème noir se choisit dans les réglages', (tester) async {
    final etat = await lancerAvecAwa(tester);
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Noir profond'));
    await tester.pumpAndSettle();
    expect(etat.reglages!.theme, ChoixTheme.noir);
    expect(Theme.of(tester.element(find.text('Affichage'))).scaffoldBackgroundColor, const Color(0xFF000000));
  });
}
