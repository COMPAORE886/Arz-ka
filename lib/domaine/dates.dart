/// Le calendrier : jours de paie, mois courts, rythmes des échéances.
/// On ajoute des jours au calendrier, jamais des tranches de 24 heures : un changement d'heure décalerait la date.
library;

import 'dart:math' as math;

import 'modeles.dart';

DateTime jour(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime plusJours(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int joursDansLeMois(int annee, int mois) => DateTime(annee, mois + 1, 0).day;

/// Le même jour, [n] mois plus tard ; le 31 devient le dernier jour des mois courts.
DateTime plusMois(DateTime d, int n, {int? quantieme}) {
  final cible = DateTime(d.year, d.month + n);
  return DateTime(cible.year, cible.month, math.min(quantieme ?? d.day, joursDansLeMois(cible.year, cible.month)));
}

/// La date de paie d'un mois donné : le 31 devient le 30 ou le 28 dans les mois plus courts.
DateTime datePaie(int annee, int mois, int jourDePaie) => plusMois(DateTime(annee, mois), 0, quantieme: jourDePaie);

/// La première date de paie strictement après `apres`.
DateTime paieSuivante(DateTime apres, int jourDePaie) {
  final a = jour(apres);
  final ceMois = datePaie(a.year, a.month, jourDePaie);
  return ceMois.isAfter(a) ? ceMois : datePaie(a.year, a.month + 1, jourDePaie);
}

/// La dernière date de paie au plus tard `le` (pour démarrer un premier cycle).
DateTime dernierePaie(DateTime le, int jourDePaie) {
  final d = jour(le);
  final ceMois = datePaie(d.year, d.month, jourDePaie);
  return !ceMois.isAfter(d) ? ceMois : datePaie(d.year, d.month - 1, jourDePaie);
}

/// Une paie tombée un peu en avance (au plus dix jours) compte pour le mois qui suit : la prochaine est celle d'après.
DateTime finPrevue(Cycle c, int jourDePaie) {
  final suivante = paieSuivante(c.debut, jourDePaie);
  return !c.depart && ecartJours(c.debut, suivante) <= 10 ? paieSuivante(suivante, jourDePaie) : suivante;
}

/// Nombre de jours calendaires entre deux dates (insensible aux changements d'heure).
int ecartJours(DateTime de, DateTime a) =>
    DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(de.year, de.month, de.day)).inDays;

/// La date du tour numéro [i] (à partir de 0) d'un rythme commencé à [debut].
DateTime dateDuTour(DateTime debut, Rythme rythme, int i) => switch (rythme) {
      Rythme.unique => jour(debut),
      Rythme.hebdomadaire => plusJours(debut, 7 * i),
      Rythme.quinzaine => plusJours(debut, 14 * i),
      Rythme.mensuel => plusMois(debut, i),
      Rythme.trimestriel => plusMois(debut, 3 * i),
      Rythme.annuel => plusMois(debut, 12 * i),
    };

/// Les dates d'un rythme entre [de] et [a] compris.
Iterable<DateTime> datesDuRythme(DateTime debut, Rythme rythme, DateTime de, DateTime a, {DateTime? fin, int? tours}) sync* {
  for (var i = 0; tours == null || i < tours; i++) {
    final d = dateDuTour(debut, rythme, i);
    if (d.isAfter(a) || (fin != null && d.isAfter(fin))) return;
    if (!d.isBefore(jour(de))) yield d;
    if (rythme == Rythme.unique) return;
  }
}
