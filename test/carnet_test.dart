/// Le carnet, le calendrier, les liens : ce qui est noté doit se retrouver partout, et ne jamais se compter deux fois.
library;

import 'dart:convert';

import 'package:boucle/domaine/analyses.dart';
import 'package:boucle/domaine/calculs.dart';
import 'package:boucle/domaine/calendrier.dart';
import 'package:boucle/domaine/depart.dart';
import 'package:boucle/domaine/engagements.dart';
import 'package:boucle/domaine/exemple.dart';
import 'package:boucle/domaine/lecture_note.dart';
import 'package:boucle/domaine/liens.dart';
import 'package:boucle/domaine/modeles.dart';
import 'package:boucle/domaine/regles.dart';
import 'package:boucle/donnees/depot.dart';
import 'package:boucle/etat/boucle_etat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));
  final le = DateTime(2026, 12, 10, 9, 30); // Un jeudi.
  final awa = exempleAwa(le);

  NoteFinanciere note(String id, DateTime date, GenreNote genre, {String texte = 'Note', int? montant, List<Lien> liens = const []}) =>
      NoteFinanciere(id: id, date: date, genre: genre, texte: texte, montant: montant, liens: liens, creeLe: le);

  Future<BoucleEtat> partir() async {
    final etat = BoucleEtat(() async => DepotMemoire(), horloge: () => le);
    await etat.demarrer();
    await etat.configurer(salaire: 185000, jourDePaie: 28, calebasses: calebassesProposees, resteAujourdhui: 90000);
    return etat;
  }

  group('lire une note', () {
    LectureNote lire(String t) => lireNote(t, awa, le);

    test('les montants, sous toutes leurs formes', () {
      for (final (texte, attendu) in [
        ('Payer 25 000 F au menuisier', 25000),
        ('payer 25 000 au menuisier', 25000),
        ('Acompte de 25.000 FCFA', 25000),
        ('25 mille pour le mouton', 25000),
        ('Terrain à 1,5 million', 1500000),
        ('12k de tissu', 12000),
        ('50 F de glace', 50),
        ('entre 5000 et 7500', 7500),
      ]) {
        expect(lire(texte).montant, attendu, reason: texte);
      }
    });

    test('un jour, une heure, une année ou un numéro ne sont pas de l’argent', () {
      for (final texte in ['Rendez-vous le 15 à 14h30', 'Inventaire du 15 janvier 2027', 'Appeler le 70 12 34 56', 'Appeler 70123456', 'Réunion 15/01/2027', '3 pneus à voir']) {
        expect(lire(texte).montant, isNull, reason: texte);
      }
    });

    test('les jours, à partir d’un jeudi 10 décembre', () {
      for (final (texte, attendu) in [
        ('Rendre demain', DateTime(2026, 12, 11)),
        ('Marché après-demain', DateTime(2026, 12, 12)),
        ('Acheté hier', DateTime(2026, 12, 9)),
        ('Vendredi chez Issa', DateTime(2026, 12, 11)),
        ('Jeudi, le loyer', DateTime(2026, 12, 17)),
        ('samedi dernier', DateTime(2026, 12, 5)),
        ('Le 20, la facture', DateTime(2026, 12, 20)),
        ('Le 5, la tontine', DateTime(2027, 1, 5)),
        ('Rentrée le 4 janvier', DateTime(2027, 1, 4)),
        ('Inventaire du 25 novembre', DateTime(2026, 11, 25)),
        ('Réunion 15/01/2027', DateTime(2027, 1, 15)),
        ('dans deux semaines', DateTime(2026, 12, 24)),
        ('Fin du mois', DateTime(2026, 12, 31)),
        ('À la paie, acheter le riz', DateTime(2026, 12, 28)),
      ]) {
        expect(lire(texte).date, attendu, reason: texte);
      }
      expect(lire('Réunion 30/02').date, isNull);
      expect(lire('Penser aux pneus').date, isNull);
    });

    test('ce dont on parle', () {
      expect(lire('Mariam doit me rendre 5 000 F').liens, [const Lien(CibleLien.dette, 'mariam')]);
      expect(lire('Mariam doit me rendre 5 000 F').genre, GenreNote.rentree);
      expect(lire('Payer 3 000 F de transport').liens, [const Lien(CibleLien.calebasse, 'transport')]);
      expect(lire('Payer 3 000 F de transport').genre, GenreNote.depense);
      expect(lire('Deux heures sup samedi').genre, GenreNote.travail);
      expect(lire('Appeler le garagiste pour la moto').liens, contains(const Lien(CibleLien.objectif, 'moto')));
      // Déjà dépensé sous ce libellé : la calebasse est connue.
      expect(lire('Riz gras au maquis samedi').liens, contains(const Lien(CibleLien.calebasse, 'marche')));
      expect(lire('Il fait chaud').genre, isNull);
    });
  });

  group('une note qui annonce de l’argent', () {
    test('attend avec le reste, puis devient une opération, une seule fois', () async {
      final etat = await partir();
      final premiere = etat.calebassesActives.first.id;
      await etat.enregistrerNote(note('n', DateTime(2026, 12, 12), GenreNote.depense, texte: 'Tissu', montant: 8000, liens: [Lien(CibleLien.calebasse, premiere)]));
      List<Attendu> liste() => [for (final a in attendus(etat.donnees, le, DateTime(2026, 12, 31))) if (a.origine == OrigineAttendu.note) a];
      expect(liste().single.montant, 8000);
      expect(liste().single.calebasseId, premiere);

      final avant = etat.livre.courant;
      await etat.confirmer(liste().single, montant: 7500);
      expect(liste(), isEmpty);
      expect(etat.livre.courant, avant - 7500);
      final n = etat.donnees.notes.single;
      expect(etat.livre.reglee(n), isTrue);
      expect(etat.donnees.operations.first.calebasseId, premiere);

      // L'opération effacée, la note attend de nouveau ; « Annuler » règle les deux.
      final corbeille = await etat.supprimerOperation(n.operationId!);
      expect(liste(), hasLength(1));
      await etat.restaurer(corbeille);
      expect(liste(), isEmpty);
    });

    test('reliée à une dette, elle la rembourse', () async {
      final etat = await partir();
      await etat.ajouterDette(Dette(id: 'm', avec: 'Mariam', sens: SensDette.onMeDoit, capital: 15000, debut: DateTime(2026, 11, 20)));
      await etat.enregistrerNote(note('n', DateTime(2026, 12, 12), GenreNote.rentree, montant: 5000, liens: const [Lien(CibleLien.dette, 'm')]));
      await etat.confirmer(attendus(etat.donnees, le, DateTime(2026, 12, 31)).firstWhere((a) => a.origine == OrigineAttendu.note));
      expect(etat.donnees.operations.first.type, TypeOperation.dette);
      expect(SuiviDette(etat.donnees.dettes.single, etat.livre).reste, 10000);
      expect(Synthese(etat.donnees, Periode(DateTime(2026, 12), DateTime(2027)), le).revenus, 0, reason: 'être remboursé n’enrichit pas');
    });

    test('sans montant, cochée ou au passé lointain, elle n’attend rien', () {
      final d = awa.copyWith(notes: [
        note('a', DateTime(2026, 12, 12), GenreNote.depense),
        note('b', DateTime(2026, 12, 12), GenreNote.depense, montant: 100).copyWith(faite: true),
        note('c', DateTime(2026, 10, 1), GenreNote.depense, montant: 100),
        note('d', DateTime(2026, 12, 12), GenreNote.note, montant: 100),
      ]);
      expect(attendus(d, le, DateTime(2026, 12, 31)).where((a) => a.origine == OrigineAttendu.note), isEmpty);
    });

    test('une opération déjà notée peut s’y relier sans compter double', () async {
      final etat = await partir();
      await etat.enregistrerEcheance(Echeance(id: 'eau', libelle: 'Eau', montant: 4000, rythme: Rythme.mensuel, debut: DateTime(2026, 12, 12)));
      final a = attendus(etat.donnees, le, DateTime(2026, 12, 20)).single;
      final o = await etat.noterDepense(montant: 4200, note: 'Eau');
      final avant = etat.livre.courant;
      await etat.relierOperation(o.id, a);
      expect(attendus(etat.donnees, le, DateTime(2026, 12, 20)), isEmpty);
      expect(etat.livre.courant, avant);
    });

    test('un mot au moins', () async {
      final etat = await partir();
      expect(() => etat.enregistrerNote(note('n', le, GenreNote.note, texte: '  ')), throwsA(isA<Refus>()));
    });
  });

  group('calendrier', () {
    test('les soirs passés retombent sur les soldes, et le dernier est celui d’aujourd’hui', () {
      final m = MoisVu.de(awa, le, moisDePaie(awa, le, 0)!);
      final livre = Livre.de(awa);
      expect(m.le(le)!.solde, livre.courant);
      expect(m.le(le)!.prevu, isFalse);
      // D'un soir à l'autre, l'écart est exactement ce qui a bougé sur les comptes courants.
      for (var i = 1; i < m.jours.length && !m.jours[i].date.isAfter(jour(le)); i++) {
        var bouge = 0;
        for (final o in m.jours[i].operations) {
          surLesComptes(o, (id, v) => livre.estEpargne(id) ? null : bouge += v);
        }
        expect(m.jours[i].solde! - m.jours[i - 1].solde!, bouge);
      }
      expect(m.depenses, Synthese(awa, m.periode, le).depenses);
    });

    test('la prévision s’arrête la veille de la paie, sans compter l’argent attendu', () {
      final m = MoisVu.de(awa, le, moisDePaie(awa, le, 0)!);
      final bilan = calculerBilan(awa, le)!;
      expect(m.veille!.date, plusJours(bilan.prochainePaie, -1));
      final sorties = attendus(awa, le, m.veille!.date).where((a) => !a.entrant).fold(0, (s, a) => s + a.montant);
      expect(m.veille!.solde, Livre.de(awa).courant - sorties - m.parJour! * (bilan.joursRestants - 1));
      final civil = MoisVu.de(awa, le, moisCivil(le, 0));
      expect(civil.le(DateTime(2026, 12, 28))!.solde, isNull);
      expect(civil.le(DateTime(2026, 12, 28))!.paie, isTrue);
      expect(civil.le(DateTime(2026, 12, 20))!.solde, m.le(DateTime(2026, 12, 20))!.solde);
    });

    test('les mois de paie se suivent sans trou, dans les deux sens', () {
      for (var i = -13; i < 6; i++) {
        expect(moisDePaie(awa, le, i)!.fin, moisDePaie(awa, le, i + 1)!.debut);
      }
      expect(moisDePaie(awa, le, -15), isNull);
      expect(moisDePaie(awa, le, 0)!.contient(le), isTrue);
      // Paie en retard : le mois continue jusqu'à ce soir.
      final tard = DateTime(2027, 1, 3, 10);
      expect(moisDePaie(awa, tard, 0)!.contient(tard), isTrue);
    });

    test('les jours ouvrés', () {
      expect(joursOuvres(moisCivil(le, 0), {1, 2, 3, 4, 5}), 23);
      expect(joursOuvres(moisCivil(le, 0), {6}), 4);
      expect(joursOuvres(moisCivil(le, 0), {}), 0);
    });
  });

  group('liens', () {
    test('ils se lisent dans les deux sens', () {
      const transport = Lien(CibleLien.calebasse, 'transport'), moto = Lien(CibleLien.objectif, 'moto');
      expect(relations(awa, moto), contains(transport), reason: 'reliés par la note sur les pneus');
      expect(relations(awa, transport), contains(moto));
      const caisse = Lien(CibleLien.dette, 'caisse'), dettes = Lien(CibleLien.calebasse, 'dettes');
      expect(relations(awa, caisse), contains(dettes));
      expect(relations(awa, dettes), contains(caisse));
      final paiement = awa.operations.firstWhere((o) => o.detteId == 'caisse');
      expect(relations(awa, Lien(CibleLien.operation, paiement.id)), containsAll([caisse, dettes]));
      expect(relations(awa, caisse), contains(Lien(CibleLien.operation, paiement.id)));
    });

    test('une cible disparue ne montre rien, et n’empêche rien', () {
      const perdu = Lien(CibleLien.objectif, 'effacé');
      expect(nomDuLien(awa, perdu), isNull);
      final d = awa.copyWith(notes: [note('n', le, GenreNote.note, liens: const [perdu, Lien(CibleLien.calebasse, 'marche')])]);
      expect(relations(d, const Lien(CibleLien.calebasse, 'marche')), isNot(contains(perdu)));
    });

    test('une clé inconnue se laisse de côté à la relecture', () {
      expect(Lien.depuisCle('licorne:1'), isNull);
      expect(Lien.depuisCle('rien'), isNull);
      expect(Lien.depuisCle('dette:a:b'), const Lien(CibleLien.dette, 'a:b'));
    });
  });

  test('le carnet survit à la sauvegarde, et une sauvegarde 1.1 se relit', () {
    final relu = Donnees.depuisJson(jsonDecode(jsonEncode(awa.versJson())) as Map<String, Object?>);
    expect([for (final n in relu.notes) n.versJson()], [for (final n in awa.notes) n.versJson()]);
    final ancien = (jsonDecode(jsonEncode(awa.versJson())) as Map<String, Object?>)..remove('notes');
    (ancien['reglages'] as Map)
      ..remove('modules_connus')
      ..remove('conseils_ranges')
      ..remove('jours_de_travail')
      ..['modules'] = ['comptes', 'calebasses'];
    final d = Donnees.depuisJson(ancien);
    expect(d.notes, isEmpty);
    expect(d.reglages!.joursDeTravail, {1, 2, 3, 4, 5});
    // Les nouveaux blocs se montrent une première fois ; ceux que la personne avait retirés restent retirés.
    expect(d.reglages!.modules, containsAll([ModuleAccueil.conseiller, ModuleAccueil.semaine, ModuleAccueil.depenses]));
    expect(d.reglages!.modules, isNot(contains(ModuleAccueil.objectifs)));
    final choisi = Reglages.depuisJson(d.reglages!.copyWith(modules: [ModuleAccueil.comptes]).versJson());
    expect(choisi.modules, [ModuleAccueil.comptes]);
  });
}
