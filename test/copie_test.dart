/// Changer de téléphone et la copie chiffrée : une clé de 64 chiffres, un fichier que l'hébergeur ne peut pas lire,
/// une copie récrite seulement quand quelque chose a changé.
library;

import 'dart:convert';

import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/donnees/coffre.dart';
import 'package:arzeka/donnees/nuage.dart';
import 'package:arzeka/ecrans/sauvegarde.dart';
import 'package:arzeka/etat/etat_app.dart';
import 'package:arzeka/securite/empreinte.dart';
import 'package:arzeka/securite/sauvegarde.dart';
import 'package:arzeka/securite/verrou.dart';
import 'package:arzeka/app.dart';
import 'package:arzeka/donnees/depot.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'outils_app.dart';

const _vite = Cout(memoire: 64, iterations: 1);

class _Drive implements Nuage {
  final fichiers = <String, Uint8List>{};
  bool refuse = false;
  int ecritures = 0;
  final oublies = <String>[];

  @override
  Future<Document?> choisir(String nom) async => (uri: 'content://drive/$nom', lieu: 'Google Drive');

  @override
  Future<bool> ecrire(String uri, Uint8List octets) async {
    ecritures++;
    if (refuse) return false;
    fichiers[uri] = octets;
    return true;
  }

  @override
  Future<void> oublier(String uri) async => oublies.add(uri);
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app/ecran'), (_) async => null));

  test('une clé de 64 chiffres ouvre la copie, tapée avec ou sans espaces ; le fichier ne dit rien en clair', () async {
    final cle = proposerCleChiffres();
    expect(cle.replaceAll(' ', ''), matches(RegExp(r'^\d{64}$')));
    final awa = exempleAwa(DateTime(2026, 12, 10, 18));
    final prete = await preparerCle(cle, cout: _vite);
    final f = await ecrireAvecCle(awa, const {}, prete, DateTime(2026, 12, 10, 18));
    expect(latin1.decode(f).contains('Awa'), isFalse);
    expect(latin1.decode(f).contains('Loyer'), isFalse);
    final relue = await lireSauvegarde(f, cle.replaceAll(' ', '-'));
    expect(relue.donnees.operations.length, awa.operations.length);
    expect(relue.donnees.sousPoints.length, awa.sousPoints.length);
    await expectLater(lireSauvegarde(f, proposerCleChiffres()), throwsA(isA<SauvegardeIllisible>()));
  });

  test('la copie : activée après une première écriture relue, récrite seulement après un changement', () async {
    final etat = EtatApp(() async => DepotMemoire(exempleAwa(DateTime(2026, 12, 10, 18))), horloge: () => DateTime(2026, 12, 10, 18));
    await etat.demarrer();
    final coffre = CoffreMemoire(), drive = _Drive();
    final copie = CopieChiffree(coffre, drive, cout: _vite);
    final cle = await copie.preparer('une phrase assez longue');
    expect(await copie.activer(etat, (await copie.choisir())!, cle), isTrue);
    expect((copie.active, drive.ecritures), (true, 1));
    // Rien n'a changé : rien n'est récrit.
    await copie.copier(etat);
    expect(drive.ecritures, 1);
    await etat.noterDepense(montant: 500, calebasseId: 'marche');
    await copie.copier(etat);
    expect(drive.ecritures, 2);
    final f = drive.fichiers.values.single;
    expect((await lireSauvegarde(f, 'une phrase assez longue')).donnees.operations.length, etat.donnees.operations.length);
    // Le réglage vit dans le coffre du téléphone, pas dans les données ni dans la copie.
    expect(coffre.contenu.keys, contains('copie-nuage'));
    expect(jsonEncode(etat.donnees.versJson()).contains('drive'), isFalse);
    final relue = CopieChiffree(coffre, drive, cout: _vite);
    await relue.charger();
    expect(relue.reglage!.document.lieu, 'Google Drive');

    drive.refuse = true;
    await etat.noterDepense(montant: 700, calebasseId: 'marche');
    expect(await copie.copier(etat), isFalse);
    expect(copie.reglage!.echec, isTrue);
    await copie.arreter();
    expect((copie.active, coffre.contenu.containsKey('copie-nuage'), drive.oublies.length), (false, false, 1));
  });

  test('un hébergeur qui refuse la première copie ne l’active pas', () async {
    final etat = EtatApp(() async => DepotMemoire(exempleAwa(DateTime(2026, 12, 10, 18))), horloge: () => DateTime(2026, 12, 10, 18));
    await etat.demarrer();
    final drive = _Drive()..refuse = true;
    final copie = CopieChiffree(CoffreMemoire(), drive, cout: _vite);
    expect(await copie.activer(etat, (await copie.choisir())!, await copie.preparer('une phrase assez longue')), isFalse);
    expect(copie.active, isFalse);
  });

  testWidgets('activer la copie à l’écran : la clé, la case cochée, Google Drive, et la copie se met à jour en quittant', (tester) async {
    final drive = _Drive();
    final copie = CopieChiffree(CoffreMemoire(), drive, cout: _vite);
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final etat = EtatApp(() async => DepotMemoire(exempleAwa(maintenantDesTests)), horloge: () => maintenantDesTests);
    await etat.demarrer();
    await tester.pumpWidget(Application(etat: etat, verrou: Verrou(CoffreMemoire(), biometrie: SansBiometrie()), fichiers: AucunFichier(), copie: copie));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    ouvrirSauvegarde(nav.context);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Activer la copie chiffrée'), 200);
    await tester.tap(find.text('Activer la copie chiffrée'));
    await tester.pumpAndSettle();
    expect(find.text('Clé de 64 chiffres'), findsOneWidget);
    await tester.tap(find.text('Je l’ai notée, loin de ce téléphone'));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('Choisir où ranger la copie'));
      for (var i = 0; i < 100 && find.text('Où ranger la copie').evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.tap(find.text('D’accord'));
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && !copie.active; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(copie.active, isTrue);
    expect(find.text('Dans Google Drive'), findsOneWidget);
    await etat.noterDepense(montant: 500, calebasseId: 'marche');
    await tester.runAsync(() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      for (var i = 0; i < 100 && drive.ecritures < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(drive.ecritures, 2);
  });
}
