/// « Ton année en images » : ce qu'une année raconte, en quelques phrases vraies et un pagne tissé de ses jours.
/// Chaque chiffre vient du livre ; une phrase sans base suffisante n'est pas dite.
library;

import 'analyses.dart';
import 'annees.dart';
import 'calculs.dart';
import 'modeles.dart';
import 'recherche.dart';
import 'regles.dart';

class RecitAnnee {
  RecitAnnee(Donnees d, this.annee, DateTime maintenant) {
    final livre = Livre.de(d);
    final premiere = premiereDonnee(d);
    final fin = DateTime(annee + 1).isAfter(maintenant) ? plusJours(jour(maintenant), 1) : DateTime(annee + 1);
    final debut = premiere == null || premiere.isBefore(DateTime(annee)) ? DateTime(annee) : premiere;
    joursConnus = debut.isBefore(fin) ? ecartJours(debut, fin) : 0;
    final s = Synthese(d, Periode(DateTime(annee), DateTime(annee + 1)), maintenant);
    epargne = s.epargnePlacee;
    total = s.depenses;

    final parCalebasse = <String, int>{}, parSemaine = List.filled(8, 0), mots = <String, (String, int)>{};
    for (final o in livre.entre(DateTime(annee), DateTime(annee + 1))) {
      depenseParCalebasse(o, (id, v) {
        final j = jour(o.date);
        parJour[j] = (parJour[j] ?? 0) + v;
        final g = livre.calebasses[id]?.genre;
        if (id != null && g != Genre.chargeFixe) parCalebasse[id] = (parCalebasse[id] ?? 0) + v;
        if (g == Genre.quotidien) parSemaine[o.date.weekday] += v;
      });
      if (o.type != TypeOperation.depense) continue;
      nombre++;
      if (o.note.trim().length >= 3) {
        final cle = plat(o.note).trim();
        mots[cle] = (mots[cle]?.$1 ?? o.note.trim(), (mots[cle]?.$2 ?? 0) + 1);
      }
    }
    joursSansDepense = joursConnus - [for (var j = debut; j.isBefore(fin); j = plusJours(j, 1)) if ((parJour[j] ?? 0) > 0) j].length;

    final calebasse = parCalebasse.entries.where((e) => e.value > 0).fold<MapEntry<String, int>?>(null, (m, e) => m == null || e.value > m.value ? e : m);
    if (calebasse != null && livre.calebasses[calebasse.key] != null) calebasseDeLAnnee = (livre.calebasses[calebasse.key]!, calebasse.value);

    final mot = mots.values.fold<(String, int)?>(null, (m, e) => m == null || e.$2 > m.$2 ? e : m);
    if (mot != null && mot.$2 >= 3) motDeLAnnee = mot;

    // Les jours se comparent sur au moins huit semaines.
    if (joursConnus >= 56 && parSemaine.any((v) => v > 0)) {
      var cher = 1, calme = 1;
      for (var j = 2; j <= 7; j++) {
        if (parSemaine[j] > parSemaine[cher]) cher = j;
        if (parSemaine[j] < parSemaine[calme]) calme = j;
      }
      if (cher != calme) jours = (cher: cher, calme: calme);
    }

    // Un mois de paie tenu : fini sans que l'argent de tous les jours passe sous zéro.
    final cycles = [...d.cycles]..sort((a, b) => a.debut.compareTo(b.debut));
    for (var i = 0; i + 1 < cycles.length; i++) {
      final finCycle = jour(cycles[i + 1].debut);
      if (finCycle.year != annee || finCycle.isAfter(maintenant)) continue;
      moisVecus++;
      if (resteDuCycle(d, cycles[i], finCycle) >= 0) moisTenus++;
    }
  }

  final int annee;

  /// Les jours de l'année qu'Arzèka a connus jusqu'ici.
  late final int joursConnus;
  final Map<DateTime, int> parJour = {};
  int total = 0;
  int nombre = 0;
  late final int joursSansDepense;
  late final int epargne;
  int moisVecus = 0;
  int moisTenus = 0;

  /// La calebasse qui a le plus coûté, loyer et factures mis à part.
  (Calebasse, int)? calebasseDeLAnnee;

  /// Le libellé le plus souvent noté, au moins trois fois.
  (String, int)? motDeLAnnee;

  /// Le jour de la semaine le plus cher et le plus calme, pour les dépenses de tous les jours.
  ({int cher, int calme})? jours;

  /// Assez de jours pour raconter une année : un mois au moins.
  bool get racontable => joursConnus >= 30 && nombre > 0;
}
