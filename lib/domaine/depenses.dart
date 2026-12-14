/// Où part l'argent, sur plusieurs mois : par calebasse, par jour, par heure, par libellé, et ce qui revient.
/// Tous les totaux passent par [depenseParCalebasse] : ils disent la même chose que le bilan.
library;

import 'dart:math' as math;

import 'analyses.dart';
import 'calculs.dart';
import 'calendrier.dart';
import 'modeles.dart';
import 'recherche.dart';
import 'regles.dart';

/// Une petite dépense : celle qu'on oublie le soir même.
const petiteDepense = 1000;

class FiltreDepenses {
  const FiltreDepenses({this.compteId, this.genre, this.sansFixes = false});

  final String? compteId;
  final Genre? genre;

  /// Laisser de côté loyer et factures, pour ne voir que ce qui se décide au jour le jour.
  final bool sansFixes;

  bool get vide => compteId == null && genre == null && !sansFixes;
  bool garde(Genre g) => (genre == null || g == genre) && (!sansFixes || g != Genre.chargeFixe);

  @override
  bool operator ==(Object other) => other is FiltreDepenses && other.compteId == compteId && other.genre == genre && other.sansFixes == sansFixes;

  @override
  int get hashCode => Object.hash(compteId, genre, sansFixes);
}

/// Toutes les dépenses notées sous le même mot.
class Libelle {
  Libelle(this.nom, this.calebasseId);
  final String nom;
  final String? calebasseId;
  int total = 0;
  int fois = 0;
}

class Depenses {
  Depenses(Donnees d, this.periode, DateTime maintenant, {this.filtre = const FiltreDepenses()}) {
    final livre = Livre.de(d);
    for (var m = DateTime(periode.debut.year, periode.debut.month); m.isBefore(periode.fin) && !m.isAfter(maintenant); m = DateTime(m.year, m.month + 1)) {
      parMois[m] = {};
    }
    final parNote = <String, Libelle>{};
    // Les opérations se suivent : le jour et le mois ne se recalculent que lorsqu'ils changent.
    var leJour = periode.fin, lendemain = periode.fin;
    Map<String?, int>? leMois;
    for (final o in livre.entre(periode.debut, periode.fin)) {
      if (filtre.compteId != null && o.compteId != filtre.compteId) continue;
      if (o.date.isBefore(leJour) || !o.date.isBefore(lendemain)) {
        leJour = jour(o.date);
        lendemain = plusJours(leJour, 1);
        leMois = parMois[DateTime(leJour.year, leJour.month)];
      }
      final mois = leMois;
      var part = 0;
      depenseParCalebasse(o, (id, montant) {
        final g = livre.calebasses[id]?.genre ?? Genre.imprevu;
        if (!filtre.garde(g)) return;
        part += montant;
        parGenre[g] = (parGenre[g] ?? 0) + montant;
        parCalebasse[id] = (parCalebasse[id] ?? 0) + montant;
        if (o.sousPointId case final point?) parSousPoint[point] = (parSousPoint[point] ?? 0) + montant;
        if (mois != null) mois[id] = (mois[id] ?? 0) + montant;
      });
      if (part == 0) continue;
      total += part;
      parJour[leJour] = (parJour[leJour] ?? 0) + part;
      parCompte[o.compteId] = (parCompte[o.compteId] ?? 0) + part;
      for (final e in o.etiquettes) {
        parEtiquette[e] = (parEtiquette[e] ?? 0) + part;
      }
      if (o.type != TypeOperation.depense) continue;
      nombre++;
      parSemaine[leJour.weekday] += part;
      // Une ligne importée d'un relevé n'a souvent pas d'heure : minuit pile ne dit rien.
      final heure = o.date.hour;
      if (heure != 0 || o.date.minute != 0) parHeure[heure] += part;
      if (part <= petiteDepense) {
        petites += part;
        nombreDePetites++;
      }
      grosses.add((o, part));
      if (o.note.isNotEmpty) {
        final l = parNote[plat(o.note)] ??= Libelle(o.note, o.calebasseId ?? o.parts.keys.firstOrNull);
        l
          ..total += part
          ..fois += 1;
      }
    }
    grosses.sort((a, b) => b.$2.compareTo(a.$2));
    libelles = parNote.values.toList()..sort((a, b) => b.total.compareTo(a.total));
    joursVecus = math.max(1, periode.jusqua(maintenant).jours);
  }

  final Periode periode;
  final FiltreDepenses filtre;
  int total = 0;
  int nombre = 0;
  final Map<Genre, int> parGenre = {};
  final Map<String?, int> parCalebasse = {};

  /// Ce qui a été précisé ; le reste d'une calebasse est la différence avec [parCalebasse].
  final Map<String, int> parSousPoint = {};
  final Map<String, int> parCompte = {};
  final Map<DateTime, int> parJour = {};
  final Map<String, int> parEtiquette = {};
  final Map<DateTime, Map<String?, int>> parMois = {};

  /// De 1 (lundi) à 7 (dimanche) ; la case 0 ne sert pas.
  final List<int> parSemaine = List.filled(8, 0);
  final List<int> parHeure = List.filled(24, 0);
  final List<(Operation, int)> grosses = [];
  late final List<Libelle> libelles;
  int petites = 0;
  int nombreDePetites = 0;
  late final int joursVecus;

  int get parJourVecu => total ~/ joursVecus;
  int get joursSansDepense => joursVecus - parJour.values.where((v) => v > 0).length;

  /// Le total au soir de chaque jour vécu : la pente dit si l'argent part vite.
  late final List<int> cumul = () {
    var somme = 0;
    return [for (var i = 0; i < joursVecus; i++) somme += parJour[plusJours(periode.debut, i)] ?? 0];
  }();

  List<MapEntry<String?, int>> get calebassesTriees => [for (final e in parCalebasse.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
}

/// La période choisie, [recul] fois plus tôt ; null avant le premier mois de paie connu.
Periode? periodeReculee(Duree duree, Donnees d, DateTime maintenant, int recul) {
  if (recul == 0) return Periode.de(duree, d, maintenant);
  if (duree == Duree.cycle) return moisDePaie(d, maintenant, -recul);
  final p = Periode.de(duree, d, maintenant);
  if (duree == Duree.semaine) return Periode(plusJours(p.debut, -7 * recul), plusJours(p.fin, -7 * recul));
  final n = -duree.nombreDeMois * recul;
  return Periode(plusMois(p.debut, n), plusMois(p.fin, n));
}

/// Un mois de paie terminé : ce que chaque calebasse avait reçu, et ce qui en est sorti.
class CycleVecu {
  const CycleVecu(this.cycle, this.fin, this.calebasses);
  final Cycle cycle;
  final DateTime fin;
  final Map<String, ({int prevu, int depense})> calebasses;

  bool tenue(String id) => calebasses[id] == null || aSuffi(calebasses[id]!);
}

/// Une calebasse a suffi quand ce qui en est sorti ne dépasse pas ce qu'elle avait reçu, à 2 % près :
/// un arrondi au marché n'est pas un dépassement.
bool aSuffi(({int prevu, int depense}) v) => v.depense * 100 <= v.prevu * 102;

/// Les derniers mois de paie terminés, du plus ancien au plus récent.
List<CycleVecu> cyclesVecus(Donnees d, DateTime maintenant, {int nombre = 6}) {
  final livre = Livre.de(d);
  final enCours = cycleEnCours(d, maintenant);
  final cycles = [...d.cycles]..sort((a, b) => a.debut.compareTo(b.debut));
  final vecus = <CycleVecu>[];
  for (var i = cycles.length - 2; i >= 0 && vecus.length < nombre; i--) {
    final c = cycles[i], fin = jour(cycles[i + 1].debut);
    if (enCours == null || cycles[i + 1].debut.isAfter(enCours.debut)) continue;
    final sorties = <String, int>{};
    for (final o in livre.entre(jour(c.debut), fin)) {
      sortieDesCalebasses(o, livre.estEpargne, (id, v) => id == null ? null : sorties[id] = (sorties[id] ?? 0) + v);
    }
    vecus.add(CycleVecu(c, fin, {
      for (final id in {...c.repartition.keys, ...sorties.keys}) id: (prevu: c.repartition[id] ?? 0, depense: sorties[id] ?? 0),
    }));
  }
  return vecus.reversed.toList();
}

/// Une dépense qui revient sans qu'Arzèka la connaisse comme échéance.
class Recurrente {
  const Recurrente({required this.libelle, required this.montant, required this.rythme, required this.prochaine, required this.fois, this.calebasseId, required this.compteId});
  final String libelle;
  final int montant;
  final Rythme rythme;
  final DateTime prochaine;
  final int fois;
  final String? calebasseId;
  final String compteId;
}

/// Même libellé, montants voisins, intervalles réguliers (une semaine ou un mois), au moins trois fois.
List<Recurrente> recurrentes(Donnees d, DateTime maintenant) {
  final livre = Livre.de(d);
  final connues = {for (final e in d.echeances) if (e.active) plat(e.libelle)};
  final groupes = <String, List<Operation>>{};
  for (final o in livre.entre(plusJours(maintenant, -190), plusJours(maintenant, 1))) {
    if (o.type != TypeOperation.depense || o.note.isEmpty || o.echeanceId != null) continue;
    final nom = plat(o.note);
    if (!connues.contains(nom)) (groupes[nom] ??= []).add(o);
  }
  final liste = <Recurrente>[];
  for (final ops in groupes.values) {
    if (ops.length < 3) continue;
    final trois = ops.take(4).toList(); // Les plus récentes d'abord.
    final ecarts = [for (var i = 0; i + 1 < trois.length; i++) ecartJours(trois[i + 1].date, trois[i].date)];
    final montants = [for (final o in trois) o.montant]..sort();
    if (montants.last > montants.first * 1.3) continue;
    final rythme = ecarts.every((e) => e >= 26 && e <= 35)
        ? Rythme.mensuel
        : ecarts.length >= 3 && ecarts.every((e) => e >= 6 && e <= 8)
            ? Rythme.hebdomadaire
            : null;
    if (rythme == null) continue;
    final derniere = trois.first;
    final prochaine = dateDuTour(jour(derniere.date), rythme, 1);
    // Trop en retard : l'habitude s'est arrêtée.
    if (ecartJours(prochaine, maintenant) > 10) continue;
    liste.add(Recurrente(
      libelle: derniere.note,
      montant: montants[montants.length ~/ 2],
      rythme: rythme,
      prochaine: prochaine.isBefore(jour(maintenant)) ? jour(maintenant) : prochaine,
      fois: ops.length,
      calebasseId: derniere.calebasseId,
      compteId: derniere.compteId,
    ));
  }
  return liste..sort((a, b) => b.montant.compareTo(a.montant));
}
