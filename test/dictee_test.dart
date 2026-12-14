/// Noter à la voix : les nombres dits en lettres, plusieurs dépenses d'une phrase, la feuille et le micro.
library;

import 'package:arzeka/domaine/dictee.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/format.dart';
import 'package:arzeka/donnees/voix.dart';
import 'package:arzeka/ecrans/dictee.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'outils_app.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app/ecran'), (_) async => null));
  tearDown(() => Voix.android = null);

  group('les nombres dits en lettres', () {
    test('de « cinq cents » à « un million deux cent mille »', () {
      const cas = {
        'mille': 1000,
        'deux mille': 2000,
        'deux mille cinq cents': 2500,
        'deux milles': 2000,
        'vingt-cinq mille': 25000,
        'cinq cents': 500,
        'trente et un mille': 31000,
        'quatre-vingt-dix mille': 90000,
        'soixante-quinze mille': 75000,
        'cent cinquante mille': 150000,
        'un million deux cent mille': 1200000,
        'septante mille': 70000,
      };
      cas.forEach((mots, valeur) => expect(valeurEnLettres(mots), valeur, reason: mots));
      expect(valeurEnLettres('pain'), isNull);
    });

    test('dans une phrase : « et » ne fond pas deux sommes, et « un pain » reste un pain', () {
      expect(chiffresDesMots('trois mille et deux mille'), '3000 et 2000');
      expect(chiffresDesMots('vingt et un mille au marché'), '21000 au marché');
      expect(chiffresDesMots('un pain à cent'), 'un pain à 100');
      expect(chiffresDesMots('neuf mille de crédit'), '9000 de crédit');
      // Une somme dite « deux mille » ne se prend pas pour l'année 2000.
      expect(lireDictee('2000 au marché', exempleAwa(DateTime(2026, 12, 10)), DateTime(2026, 12, 10)).single.montant, 2000);
    });
  });

  group('une phrase, plusieurs lignes', () {
    final maintenant = DateTime(2026, 12, 10, 18);
    final awa = exempleAwa(maintenant);

    test('« deux mille cinq cents au marché et trois mille d’unités hier avec Orange Money »', () {
      final l = lireDictee('Deux mille cinq cents au marché et trois mille d’unités hier avec Orange Money', awa, maintenant);
      expect(l, hasLength(2));
      expect((l[0].montant, l[0].libelle, l[0].calebasseId, l[0].date), (2500, 'Marché', 'marche', DateTime(2026, 12, 10)));
      expect((l[1].montant, l[1].calebasseId, l[1].sousPointId, l[1].date, l[1].compteId), (3000, 'credit', 'unites', DateTime(2026, 12, 9), 'orange'));
      expect(l.every((x) => x.prete), isTrue);
    });

    test('un morceau sans somme rejoint le suivant ; un revenu se reconnaît', () {
      final l = lireDictee('pain et lait, mille. Puis reçu dix mille de Mariam', awa, maintenant);
      expect([for (final x in l) (x.montant, x.revenu)], [(1000, false), (10000, true)]);
      expect(l[0].libelle, 'Pain et lait');
      expect(l[1].calebasseId, isNull);
    });

    test('demain n’est pas encore arrivé, et sans somme on la demande', () {
      expect(lireDictee('deux mille au marché demain', awa, maintenant).single.etat, EtatLigne.futur);
      final sans = lireDictee('des clous', awa, maintenant).single;
      expect((sans.etat, sans.prete), (EtatLigne.sansMontant, false));
      expect(sans.copyWith(montant: 500).prete, isFalse, reason: 'il manque encore la calebasse');
      expect(sans.copyWith(montant: 500, calebasseId: () => 'marche').prete, isTrue);
      // Un jour à venir se corrige en choisissant un jour vécu ; sans somme, la ligne attend toujours.
      final demain = lireDictee('deux mille au marché demain', awa, maintenant).single;
      expect(demain.copyWith(date: DateTime(2026, 12, 9)).prete, isTrue);
      expect(sans.copyWith(date: DateTime(2026, 12, 9)).etat, EtatLigne.sansMontant);
    });
  });

  testWidgets('sans micro, la feuille se remplit au clavier et note deux lignes d’un coup', (tester) async {
    final etat = await lancerAvecAwa(tester);
    final avant = etat.donnees.operations.length;
    ouvrirDictee(tester.element(find.text('À DÉPENSER AUJOURD’HUI')));
    await tester.pumpAndSettle();
    expect(find.byType(FeuilleDictee), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'deux mille cinq cents au marché et trois mille d’unités');
    await tester.pumpAndSettle();
    expect(find.text('Noter 2 lignes, ${fcfa(5500)}'), findsOneWidget);
    await tester.tap(find.text('Noter 2 lignes, ${fcfa(5500)}'));
    await tester.pumpAndSettle();
    expect(etat.donnees.operations.length, avant + 2);
    expect(etat.donnees.operations.where((o) => o.sousPointId == 'unites' && o.montant == 3000), isNotEmpty);
    expect(find.textContaining('Noté\u00A0: 2 lignes'), findsOneWidget);
  });

  testWidgets('avec le micro du téléphone : il écoute, montre ce qu’il entend, puis s’arrête', (tester) async {
    Voix.android = true;
    final messager = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final appels = <String>[];
    messager.setMockMethodCallHandler(const MethodChannel('app/voix'), (appel) async {
      appels.add(appel.method);
      return switch (appel.method) {
        'etat' => {'surAppareil': true, 'systeme': true},
        'ecouter' => 'ecoute',
        _ => null,
      };
    });
    final flux = _Flux();
    messager.setMockStreamHandler(const EventChannel('app/voix/evenements'), flux);
    addTearDown(() {
      messager.setMockMethodCallHandler(const MethodChannel('app/voix'), null);
      messager.setMockStreamHandler(const EventChannel('app/voix/evenements'), null);
    });

    await lancerAvecAwa(tester);
    ouvrirDictee(tester.element(find.text('À DÉPENSER AUJOURD’HUI')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Parler'));
    await tester.pump();
    expect(appels, containsAllInOrder(['etat', 'ecouter']));
    expect(find.text('Je t’écoute…'), findsOneWidget);
    flux.envoyer({'type': 'niveau', 'valeur': 8.0});
    await tester.pump(const Duration(milliseconds: 200));
    flux.envoyer({'type': 'partiel', 'texte': 'deux mille'});
    await tester.pump();
    flux.envoyer({'type': 'final', 'texte': 'deux mille au marché'});
    await tester.pumpAndSettle();
    expect(find.text('Noter 1 ligne, ${fcfa(2000)}'), findsOneWidget);
    expect(find.text('Je t’écoute…'), findsNothing);

    flux.envoyer({'type': 'erreur', 'code': 13});
    await tester.pumpAndSettle();
    expect(find.textContaining('Le français n’est pas installé'), findsOneWidget);
  });
}

class _Flux extends MockStreamHandler {
  MockStreamHandlerEventSink? _puits;

  void envoyer(Map<String, Object?> e) => _puits?.success(e);

  @override
  void onListen(Object? arguments, MockStreamHandlerEventSink events) {
    _puits = events;
  }

  @override
  void onCancel(Object? arguments) {
    _puits = null;
  }
}
