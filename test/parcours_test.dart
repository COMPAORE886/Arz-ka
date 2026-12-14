/// Les parcours de la version 1.2 : le calendrier, le carnet, les dépenses, le conseiller, et ce qui les relie.
library;

import 'package:arzeka/composants/graphiques.dart';
import 'package:arzeka/composants/ouverture.dart';
import 'package:arzeka/domaine/depenses.dart' show petiteDepense;
import 'package:arzeka/domaine/exemple.dart';
import 'package:arzeka/domaine/format.dart';
import 'package:arzeka/domaine/modeles.dart';
import 'package:arzeka/ecrans/a_venir.dart';
import 'package:arzeka/ecrans/calebasses.dart';
import 'package:arzeka/ecrans/carnet.dart';
import 'package:arzeka/ecrans/conseiller.dart';
import 'package:arzeka/ecrans/fiches.dart';
import 'package:arzeka/ecrans/machine.dart';
import 'package:arzeka/ecrans/mes_mois.dart';
import 'package:arzeka/ecrans/objectifs.dart';
import 'package:arzeka/ecrans/operations.dart';
import 'package:arzeka/ecrans/saisie.dart';
import 'package:arzeka/etat/etat_app.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'outils_app.dart';

NavigatorState _nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> _pousser(WidgetTester tester, Widget ecran) async {
  _nav(tester).push(MaterialPageRoute<void>(builder: (_) => ecran));
  await tester.pumpAndSettle();
}

/// Fait venir un élément au milieu de l'écran, puis le touche.
Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _retour(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

Future<void> _chercher(WidgetTester tester, Finder f, {double pas = 300}) async {
  await tester.scrollUntilVisible(f, pas, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable().first, maxScrolls: 80);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('app/ecran'), (_) async => null));

  testWidgets('une phrase écrite au carnet devient une attente, dans le calendrier et dans ce qui arrive', (tester) async {
    final etat = await lancerAvecAwa(tester);
    ouvrirNote(tester.element(find.text('À DÉPENSER AUJOURD’HUI')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Payer 25 000 F au menuisier le 15');
    await tester.pumpAndSettle();
    expect(find.text('Lu dans ta note. Touche pour changer.'), findsWidgets);
    expect(find.text(fcfa(25000)), findsOneWidget);
    await _toucher(tester, find.text('Enregistrer'));

    final note = etat.donnees.notes.firstWhere((n) => n.texte.contains('menuisier'));
    expect(note.montant, 25000);
    expect(note.date, DateTime(2026, 12, 15));
    expect(note.genre, GenreNote.depense);

    await onglet(tester, 'Calendrier');
    final jour = find.bySemanticsLabel(RegExp('^mardi 15 décembre'));
    await _toucher(tester, jour.first);
    await _chercher(tester, find.textContaining('menuisier'));
    expect(find.textContaining('menuisier'), findsWidgets);
  });

  testWidgets('70 000 F d’argent de poche, 20 000 d’essence, 50 000 de nourriture, puis une dépense d’essence', (tester) async {
    final etat = await lancerAvecAwa(tester);
    await etat.noterRevenu(montant: 80000, note: 'Petit travail');
    await _pousser(tester, const EcranCalebasses());
    await _chercher(tester, find.text('Ajouter une calebasse'));
    await _toucher(tester, find.text('Ajouter une calebasse'));
    await tester.enterText(find.byType(TextField).last, 'Argent de poche');
    await tester.pumpAndSettle();
    await _toucher(tester, find.text('Montant prévu chaque mois'));
    await taper(tester, '7 0 000');
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();
    for (final (nom, montant) in const [('Essence', '2 0 000'), ('Nourriture', '5 0 000')]) {
      await _toucher(tester, find.text('Ajouter un sous-point'));
      await tester.enterText(find.byType(TextField).last, nom);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await taper(tester, montant);
      await tester.tap(find.textContaining('Valider '));
      await tester.pumpAndSettle();
    }
    expect(find.text('Tout est précisé.'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final c = etat.donnees.calebasses.last;
    expect((c.nom, c.prevu), ('Argent de poche', 70000));
    expect([for (final x in etat.sousPointsDe(c.id)) (x.nom, x.prevu)], [('Essence', 20000), ('Nourriture', 50000)]);
    expect(etat.bilan!.calebasses.firstWhere((e) => e.calebasse.id == c.id).prevu, 70000, reason: 'remplie dès ce mois-ci');

    ouvrirSaisie(_nav(tester).context, calebasseId: c.id);
    await tester.pumpAndSettle();
    await taper(tester, '3 000');
    await _toucher(tester, find.widgetWithText(ChoiceChip, 'Essence'));
    expect(find.text('Essence\u00A0: il restera ${fcfa(17000)}'), findsOneWidget);
    await tester.tap(find.text('Noter ${fcfa(3000)}'));
    await tester.pumpAndSettle();
    expect(etat.livre.nomDuPoste(c.id, etat.donnees.operations.first.sousPointId), 'Argent de poche · Essence');

    ouvrirDetailCalebasse(_nav(tester).context, c.id);
    await tester.pumpAndSettle();
    await _chercher(tester, find.text('Reste ${fcfa(50000)}'));
    expect(find.text('Reste ${fcfa(17000)}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le calendrier passe du mois de paie au mois civil, et d’un mois à l’autre', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Calendrier');
    expect(find.textContaining(RegExp(r'^Du \d+ nov.* au \d+ déc')), findsOneWidget);
    await tester.tap(find.text('Mois civil'));
    await tester.pumpAndSettle();
    expect(find.text('Décembre 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Mois précédent'));
    await tester.pumpAndSettle();
    expect(find.text('Novembre 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Revenir à aujourd’hui'));
    await tester.pumpAndSettle();
    expect(find.text('Décembre 2026'), findsOneWidget);
  });

  testWidgets('l’anneau s’ouvre : une famille, une calebasse, ses sous-points, puis les opérations', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Dépenses');
    await _chercher(tester, find.text('Quotidien'));
    await _toucher(tester, find.text('Quotidien').last);
    expect(find.textContaining('toutes les familles'), findsOneWidget);
    // « Marché et repas » a des sous-points : on y descend au lieu d’ouvrir tout de suite ses opérations.
    await _toucher(tester, find.text('Marché et repas').first);
    expect(find.textContaining('Marché et repas\u00A0: retour'), findsOneWidget);
    await _toucher(tester, find.text('Repas de midi').first);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Repas de midi')), findsOneWidget);
    expect(find.byType(EcranOperations), findsOneWidget);
    await _retour(tester);
    expect(find.byType(EcranOperations), findsNothing);
  });

  testWidgets('« Mes mois » : une année en douze cases, un mois ouvert, ses sous-points, puis le mois d’avant', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Dépenses');
    await tester.tap(find.byTooltip('Mes mois, année par année'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranMesMois), findsOneWidget);
    expect(find.text('Dépensé depuis le 1er janvier'), findsOneWidget);
    await _toucher(tester, find.text('2025'));
    expect(find.text('Dépensé en 2025'), findsOneWidget);
    await _toucher(tester, find.text('2026').first);
    await _toucher(tester, find.bySemanticsLabel(RegExp('^Novembre 2026')));
    expect(find.text('Novembre 2026'), findsOneWidget);
    await _chercher(tester, find.text('Marché et repas'));
    await _toucher(tester, find.text('Marché et repas'));
    expect(find.text('Repas de midi'), findsOneWidget);
    await tester.tap(find.byTooltip('Mois précédent'));
    await tester.pumpAndSettle();
    expect(find.text('Octobre 2026'), findsOneWidget);
    await toutParcourir(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la machine : un coup dur depuis le Plan, puis un mois rejoué sans une calebasse', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Plan');
    await _chercher(tester, find.text('La machine à remonter le mois'));
    await _toucher(tester, find.text('La machine à remonter le mois'));
    expect(find.byType(EcranMachine), findsOneWidget);
    expect(find.textContaining(RegExp('^Tu tiens|^L’argent manque')), findsOneWidget);
    await _toucher(tester, find.text('La moto en panne'));
    await _chercher(tester, find.text('Rejouer un mois'), pas: -300);
    await _toucher(tester, find.text('Rejouer un mois'));
    final levier = find.widgetWithText(FilterChip, 'sans Loisirs');
    await _chercher(tester, levier);
    await _toucher(tester, levier);
    expect(find.textContaining('Sans Loisirs, tu aurais'), findsOneWidget);
    await toutParcourir(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toucher une part l’écrit au centre de l’anneau', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Dépenses');
    await _chercher(tester, find.byType(Anneau));
    expect(find.text('Touche une part'), findsOneWidget);
    final boite = tester.getRect(find.byType(Anneau));
    await tester.tapAt(boite.topCenter + const Offset(12, 14));
    await tester.pumpAndSettle();
    expect(find.text('Touche une part'), findsNothing);
  });

  testWidgets('depuis le bilan, une liste d’opérations a son titre et son retour', (tester) async {
    await lancerAvecAwa(tester);
    await onglet(tester, 'Dépenses');
    await tester.tap(find.text('Bilan'));
    await tester.pumpAndSettle();
    final calebasse = find.text('Marché et repas');
    await _chercher(tester, calebasse);
    await _toucher(tester, calebasse.first);
    expect(tester.takeException(), isNull);
    expect(find.byType(EcranOperations), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
    await _retour(tester);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('une dépense qui ressemble à une attente peut la régler en même temps', (tester) async {
    final etat = await lancerAvecAwa(tester);
    await etat.enregistrerEcheance(Echeance(id: 'eau', libelle: 'Facture d’eau', montant: 6400, rythme: Rythme.unique, debut: DateTime(2026, 12, 12), calebasseId: 'marche'));
    ouvrirSaisie(tester.element(find.text('À DÉPENSER AUJOURD’HUI')), calebasseId: 'marche');
    await tester.pumpAndSettle();
    await taper(tester, '6 5 00');
    await tester.pumpAndSettle();
    final propose = find.textContaining('Facture d’eau');
    expect(propose, findsOneWidget);
    await tester.tap(propose);
    await tester.pumpAndSettle();
    expect(find.textContaining('sera réglé en même temps'), findsOneWidget);
    await tester.tap(find.text('Noter ${fcfa(6500)}'));
    await tester.pumpAndSettle();
    expect(etat.donnees.operations.first.montant, 6500);
    expect(etat.donnees.operations.first.echeanceId, 'eau');
  });

  testWidgets('le conseiller donne sa note, explique ses points, et range un conseil', (tester) async {
    final etat = await lancerAvecAwa(tester);
    await _pousser(tester, const EcranConseiller());
    expect(find.byType(FleurSante), findsOneWidget);
    await tester.tap(find.text('Avoir un matelas'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Comment ça compte'), findsOneWidget);

    final plusTard = find.text('Plus tard');
    await _chercher(tester, plusTard);
    final avant = plusTard.evaluate().length;
    expect(avant, greaterThan(0));
    await _toucher(tester, plusTard.first);
    expect(etat.reglages!.conseilsRanges, hasLength(1));
    expect(find.text('Rangé pour trente jours.'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(etat.reglages!.conseilsRanges, isEmpty);
  });

  for (final (nom, taille, texte) in [('téléphone courant', const Size(390, 844), 1.0), ('petit téléphone', const Size(320, 568), 1.0), ('texte à 200 %', const Size(390, 844), 2.0)]) {
    testWidgets('les cinq questions répondent, $nom', (tester) async {
      await lancerAvecAwa(tester, ecran: taille, texte: texte);
      await _pousser(tester, const EcranConseiller());
      for (final (question, attendu) in [
        ('Est-ce que je peux me l’offrir\u00A0?', RegExp('^(Oui|Mieux vaut)')),
        ('Quand pourrai-je me l’offrir\u00A0?', RegExp(r'^En .+, dans \d+ mois')),
        ('Combien mettre de côté\u00A0?', RegExp('^(Par mois|Rien que)')),
        ('Par quelle dette commencer\u00A0?', RegExp('^(Par |Aucune|.+c’est ta seule)')),
        ('Combien me coûte cette habitude\u00A0?', RegExp('^Par an, soit')),
      ]) {
        await _chercher(tester, find.text(question));
        await _toucher(tester, find.text(question));
        if (find.byType(FilledButton).evaluate().isNotEmpty && find.textContaining(RegExp('^Voir la ')).evaluate().isNotEmpty) {
          await taper(tester, '3 5 000');
          await tester.tap(find.textContaining(RegExp('^Voir la ')));
          await tester.pumpAndSettle();
        }
        expect(find.textContaining(attendu), findsWidgets, reason: question);
        expect(tester.takeException(), isNull, reason: question);
        _nav(tester).pop();
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('une note « Au travail » se retrouve sur la fiche de paie du mois', (tester) async {
    final etat = await lancerAvecAwa(tester);
    final fiche = etat.donnees.fiches.firstWhere((f) => f.mois.year == 2026 && f.mois.month == 11, orElse: () => etat.donnees.fiches.last);
    await etat.enregistrerNote(NoteFinanciere(id: 'sup', date: DateTime(fiche.mois.year, fiche.mois.month, 14), genre: GenreNote.travail, texte: 'Six heures en plus samedi', creeLe: DateTime(2026, 11, 14)));
    ouvrirDetailFiche(tester.element(find.text('À DÉPENSER AUJOURD’HUI')), fiche.id);
    await tester.pumpAndSettle();
    await _chercher(tester, find.text('Six heures en plus samedi'));
    expect(find.text('Ce que tu avais noté'), findsOneWidget);
  });

  testWidgets('l’ouverture se joue une fois, se passe d’un toucher, et laisse la place', (tester) async {
    await lancer(tester, donnees: exempleAwa(maintenantDesTests), animations: true, poser: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(Ouverture), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(Ouverture), findsNothing);
    expect(find.text('À DÉPENSER AUJOURD’HUI'), findsOneWidget);
  });

  testWidgets('en mode discret, ni le conseiller, ni les graphiques ne disent un montant', (tester) async {
    final poignee = tester.ensureSemantics();
    final etat = await lancerAvecAwa(tester);
    await etat.modifierReglages(etat.reglages!.copyWith(discret: true));
    await tester.pumpAndSettle();

    void verifier(String ou) {
      // Le seuil des petites dépenses est le même pour tout le monde : il ne dit rien de la personne.
      final lus = [for (final t in tester.widgetList<RichText>(find.byType(RichText))) t.text.toPlainText()];
      expect(lus.where((t) => RegExp('\\d${fine}F').hasMatch(t.replaceAll('${fcfa(petiteDepense)} ou moins', ''))), isEmpty, reason: ou);
      final dits = <String>[];
      void visiter(SemanticsNode n) {
        dits.add('${n.label} ${n.value}');
        n.visitChildren((x) {
          visiter(x);
          return true;
        });
      }

      visiter(tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ?? tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
      expect(dits.where((t) => RegExp('\\d$fine?( francs|F\\b)').hasMatch(t.replaceAll('${fcfa(petiteDepense)} ou moins', ''))), isEmpty, reason: '$ou, lecteur d’écran');
    }

    Future<void> descendre(String ou) async {
      for (var i = 0; i < 14; i++) {
        verifier(ou);
        final defilables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
        await tester.drag(defilables.first, const Offset(0, -420), warnIfMissed: false);
        await tester.pumpAndSettle();
      }
    }

    for (final o in onglets) {
      await onglet(tester, o);
      await descendre(o);
    }
    await _pousser(tester, const EcranConseiller());
    await descendre('conseiller');
    _nav(tester).pop();
    await tester.pumpAndSettle();
    await _pousser(tester, const EcranCarnet());
    await descendre('carnet');
    poignee.dispose();
  });

  testWidgets('un objectif et une échéance disent à quoi ils sont reliés', (tester) async {
    final etat = await lancerAvecAwa(tester);
    final page = tester.element(find.text('À DÉPENSER AUJOURD’HUI'));
    ouvrirObjectif(page, existant: etat.donnees.objectifs.firstWhere((o) => o.nom == 'Une moto neuve'));
    await tester.pumpAndSettle();
    await _chercher(tester, find.text('Relié à'), pas: 120);
    expect(find.widgetWithText(ActionChip, 'Transport'), findsOneWidget);
    expect(find.textContaining('prix des pneus'), findsOneWidget);
    _nav(tester).pop();
    await tester.pumpAndSettle();

    ouvrirEcheance(page, existante: etat.donnees.echeances.firstWhere((e) => e.calebasseId != null));
    await tester.pumpAndSettle();
    await _chercher(tester, find.text('Relié à'), pas: 120);
    expect(find.text('Écrire une note'), findsOneWidget);
  });
}
