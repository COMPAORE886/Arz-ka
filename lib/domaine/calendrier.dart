/// Le calendrier de l'argent : ce qui s'est passé, ce qui arrive, les notes, et ce qu'il resterait chaque soir.
library;

import 'analyses.dart';
import 'calculs.dart';
import 'engagements.dart';
import 'modeles.dart';
import 'regles.dart';
import 'verifications.dart';

class JourVu {
  JourVu(this.date);

  final DateTime date;
  final List<Operation> operations = [];

  /// Ce qui est attendu ce jour-là, sans les notes : elles ont leur propre liste.
  final List<Attendu> attendus = [];
  final List<NoteFinanciere> notes = [];

  /// La dépense de consommation, et ce qui est arrivé de l'extérieur (un transfert entre ses comptes n'en est pas).
  int depense = 0;
  int entree = 0;

  /// L'argent des comptes courants au soir de ce jour ; null quand Boucle ne peut pas le savoir.
  int? solde;

  /// Le solde est une prévision, pas un constat.
  bool prevu = false;

  /// Une paie est tombée, ou doit tomber, ce jour-là.
  bool paie = false;
}

class MoisVu {
  MoisVu._(this.periode, this.jours);

  final Periode periode;
  final List<JourVu> jours;
  int depenses = 0;
  int entrees = 0;

  /// Ce que la prévision retire chaque jour pour le quotidien ; null quand il n'y a pas de prévision.
  int? parJour;

  /// Le premier soir où l'argent manquerait.
  DateTime? sousZero;

  /// Des charges fixes du mois ne sont ni payées ni datées : la prévision ne peut pas les placer.
  int sansDate = 0;

  JourVu? le(DateTime d) {
    final i = ecartJours(periode.debut, d);
    return i < 0 || i >= jours.length ? null : jours[i];
  }

  /// Le dernier soir prévu : la veille de la paie.
  JourVu? get veille => jours.where((j) => j.prevu).lastOrNull;

  factory MoisVu.de(Donnees d, DateTime maintenant, Periode periode) {
    final livre = Livre.de(d);
    final aujourdhui = jour(maintenant), demain = plusJours(aujourdhui, 1);
    final m = MoisVu._(periode, [for (var i = 0; i < periode.jours; i++) JourVu(plusJours(periode.debut, i))]);

    for (final o in livre.entre(periode.debut, periode.fin)) {
      final j = m.le(o.date)!;
      j.operations.add(o);
      final depense = depenseDe(o);
      final entree = switch (o.type) {
        TypeOperation.revenu || TypeOperation.salaire => o.montant,
        TypeOperation.dette || TypeOperation.tontine when o.entrant => o.montant,
        _ => 0,
      };
      j
        ..depense += depense
        ..entree += entree;
      m
        ..depenses += depense
        ..entrees += entree;
    }
    final attendus_ = attendus(d, maintenant, plusJours(periode.fin, -1));
    for (final a in attendus_) {
      if (a.origine != OrigineAttendu.note) m.le(a.date)?.attendus.add(a);
    }
    for (final n in [...d.notes]..sort((a, b) => a.creeLe.compareTo(b.creeLe))) {
      m.le(n.date)?.notes.add(n);
    }
    for (final c in d.cycles) {
      if (!c.depart) m.le(c.debut)?.paie = true;
    }

    // Le passé, en remontant depuis les soldes d'aujourd'hui.
    final premier = premierJour(d);
    var solde = livre.courant;
    var i = 0;
    final vecues = livre.entre(periode.debut, DateTime(9999)).toList();
    for (var j = aujourdhui; !j.isBefore(periode.debut); j = plusJours(j, -1)) {
      if (premier != null && !j.isBefore(jour(premier))) m.le(j)?.solde = solde;
      while (i < vecues.length && !vecues[i].date.isBefore(j)) {
        surLesComptes(vecues[i++], (id, v) => livre.estEpargne(id) ? null : solde -= v);
      }
    }

    final reglages = d.reglages;
    final bilan = calculerBilan(d, maintenant);
    if (reglages == null || bilan == null) return m;
    // Les paies à venir, d'après la règle du jour de paie.
    for (var p = bilan.prochainePaie; p.isBefore(periode.fin); p = paieSuivante(p, reglages.jourDePaie)) {
      if (!p.isBefore(aujourdhui)) m.le(p)?.paie = true;
    }

    // L'avenir s'arrête la veille de la paie : après, tout dépend d'un argent pas encore reçu.
    if (bilan.paieEnRetard || !periode.fin.isAfter(demain) || !periode.debut.isBefore(bilan.prochainePaie)) return m;
    final sorties = <DateTime, int>{};
    final parCalebasse = <String, int>{};
    for (final a in attendus(d, maintenant, plusJours(bilan.prochainePaie, -1))) {
      if (a.entrant) continue;
      final le = a.date.isBefore(demain) ? demain : a.date;
      sorties[le] = (sorties[le] ?? 0) + a.montant;
      if (a.calebasseId != null) parCalebasse[a.calebasseId!] = (parCalebasse[a.calebasseId!] ?? 0) + a.montant;
    }
    for (final e in bilan.calebasses.where((e) => e.calebasse.genre == Genre.chargeFixe)) {
      final reste = e.reste - (parCalebasse[e.calebasse.id] ?? 0);
      if (reste > 0) m.sansDate += reste;
    }
    final parJour = m.parJour = bilan.moyenne7Jours?.round() ?? bilan.partDuJour;
    var prevu = livre.courant;
    for (var j = demain; j.isBefore(bilan.prochainePaie); j = plusJours(j, 1)) {
      prevu -= parJour + (sorties[j] ?? 0);
      if (prevu < 0) m.sousZero ??= j;
      m.le(j)
        ?..solde = prevu
        ..prevu = true;
    }
    return m;
  }
}

/// Le mois de paie en cours (0), les précédents (−1, −2…) et les suivants. Null avant le tout premier.
Periode? moisDePaie(Donnees d, DateTime maintenant, int decalage) {
  final enCours = cycleEnCours(d, maintenant);
  final reglages = d.reglages;
  if (enCours == null || reglages == null) return null;
  final cycles = [...d.cycles]..sort((a, b) => a.debut.compareTo(b.debut));
  final ici = cycles.indexWhere((c) => c.id == enCours.id);
  if (decalage < 0) {
    final i = ici + decalage;
    return i < 0 ? null : Periode(jour(cycles[i].debut), jour(cycles[i + 1].debut));
  }
  var debut = jour(enCours.debut);
  var fin = finPrevue(enCours, reglages.jourDePaie);
  // La paie tarde : le mois de paie continue jusqu'à ce soir.
  if (!fin.isAfter(jour(maintenant))) fin = plusJours(maintenant, 1);
  for (var i = 0; i < decalage; i++) {
    debut = fin;
    fin = paieSuivante(debut, reglages.jourDePaie);
  }
  return Periode(debut, fin);
}

/// Le mois du calendrier, décalé.
Periode moisCivil(DateTime maintenant, int decalage) =>
    Periode(DateTime(maintenant.year, maintenant.month + decalage), DateTime(maintenant.year, maintenant.month + decalage + 1));

/// Les jours où l'on travaille, d'après la semaine choisie dans les réglages.
int joursOuvres(Periode p, Set<int> semaine) => [for (var i = 0; i < p.jours; i++) if (semaine.contains(plusJours(p.debut, i).weekday)) i].length;
