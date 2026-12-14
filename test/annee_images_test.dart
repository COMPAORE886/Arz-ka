/// « Ton année en images » : des phrases vraies, un pagne tissé de chaque jour, une image sans montant.
library;

import 'package:arzeka/composants/pagne.dart';
import 'package:arzeka/domaine/annee_images.dart';
import 'package:arzeka/domaine/annees.dart';
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/regles.dart';
import 'package:arzeka/ecrans/annee_images.dart';
import 'package:arzeka/etat/etat_app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'outils.dart' show mois;
import 'outils_app.dart';

class _Garde extends AucunFichier {
  String? nom;
  Uint8List? octets;

  @override
  Future<bool> enregistrer(String nom, Uint8List octets) async {
    this.nom = nom;
    this.octets = octets;
    return true;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app/ecran'), (_) async => null));
  final maintenant = DateTime(2026, 12, 10, 18);
  final awa = exempleAwa(maintenant);

  test('l’année d’Awa : ses mois tenus, sa calebasse, son mot, ses jours, son épargne', () {
    final r = RecitAnnee(awa, 2026, maintenant);
    expect(r.racontable, isTrue);
    expect(r.joursConnus, 344, reason: 'du 1er janvier au 10 décembre compris');
    expect(r.moisVecus, 11, reason: 'paies du 28 décembre 2025 au 28 novembre 2026, finies en 2026');
    expect(r.moisTenus, lessThanOrEqualTo(r.moisVecus));
    expect(r.calebasseDeLAnnee!.$1.id, 'marche');
    expect(r.motDeLAnnee!.$2, greaterThanOrEqualTo(3));
    expect(r.jours!.cher, DateTime.saturday, reason: 'le marché de Gounghin, le samedi');
    expect(r.epargne, greaterThan(0));
    // Les jours du pagne disent la même chose que le livre.
    var total = 0;
    for (final o in Livre.de(awa).entre(DateTime(2026), DateTime(2027))) {
      depenseParCalebasse(o, (_, v) => total += v);
    }
    expect(r.parJour.values.fold(0, (a, b) => a + b), total);
    expect(r.joursSansDepense, inInclusiveRange(0, r.joursConnus));
  });

  test('peu de données : rien n’est inventé', () {
    final r = RecitAnnee(mois(debut: DateTime(2026, 12, 1), salaire: 0), 2026, maintenant);
    expect((r.racontable, r.calebasseDeLAnnee, r.motDeLAnnee, r.jours, r.moisVecus), (false, null, null, null, 0));
  });

  test('le pagne : douze bandes, une case par jour, écru avant Arzèka, indigo les jours sans dépense', () {
    final trame = Pagne.trame(2026, {DateTime(2026, 3, 2): 500, DateTime(2026, 3, 3): 50000}, DateTime(2026, 3, 1), DateTime(2026, 12, 11));
    expect([for (final b in trame) b.length], [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]);
    expect(trame[1].toSet(), {0});
    expect(trame[2].sublist(0, 3), [1, 2, 5], reason: 'le jour le plus cher prend la teinte la plus profonde');
    expect(trame[11][9], 1);
    expect(trame[11][10], 0, reason: 'le 11 décembre n’est pas encore vécu');
    expect(premiereDonnee(awa), isNotNull);
  });

  testWidgets('les pages défilent d’un toucher, et le pagne se garde en image sans montant', (tester) async {
    final garde = _Garde();
    final etat = await lancer(tester, donnees: exempleAwa(maintenantDesTests), fichiers: garde);
    expect(etat, isA<EtatApp>());
    ouvrirAnneeEnImages(tester.element(find.text('À DÉPENSER AUJOURD’HUI')), 2026);
    await tester.pumpAndSettle();
    expect(find.text('Ton '), findsOneWidget);
    for (var i = 0; i < 12 && find.text('Garder l’image').evaluate().isEmpty; i++) {
      await tester.tapAt(const Offset(330, 400));
      await tester.pumpAndSettle();
    }
    expect(find.text('Garder l’image'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Garder l’image'));
      for (var i = 0; i < 50 && garde.octets == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
    });
    await tester.pumpAndSettle();
    expect(garde.nom, 'arzeka-annee-2026.png');
    expect(garde.octets!.sublist(1, 4), 'PNG'.codeUnits);
    await tester.tapAt(const Offset(330, 400));
    await tester.pumpAndSettle();
    expect(find.byType(EcranAnneeEnImages), findsNothing);
  });
}
