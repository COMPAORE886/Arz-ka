/// Les questions que l'on pose au conseiller : il répond avec les chiffres de Boucle et dit comment il a compté.
library;

import 'dart:math' as math;

import 'analyses.dart';
import 'calculs.dart';
import 'calendrier.dart';
import 'depenses.dart';
import 'engagements.dart';
import 'modeles.dart';
import 'regles.dart';
import 'verifications.dart';

enum Avis { oui, prudence, attendre }

/// « Est-ce que je peux me l'offrir ? »
class AvisAchat {
  const AvisAchat({required this.avis, required this.libre, required this.partAvant, required this.partApres, required this.paie, required this.dixiemesDeJour});

  final Avis avis;

  /// L'argent des comptes courants, moins tout ce qui est déjà promis d'ici la paie.
  final int libre;
  final int partAvant;
  final int partApres;
  final DateTime paie;

  /// Le prix en jours de travail, en dixièmes ; null sans salaire ni jour travaillé.
  final int? dixiemesDeJour;
}

/// Ce que les comptes courants gardent de libre une fois payé tout ce qui est prévu avant la paie.
int argentLibre(Donnees d, DateTime maintenant) {
  final bilan = calculerBilan(d, maintenant)!;
  final livre = Livre.de(d);
  final parCalebasse = <String, int>{};
  var promis = 0;
  for (final a in attendus(d, maintenant, plusJours(bilan.prochainePaie, -1))) {
    if (a.entrant) continue;
    final genre = livre.calebasses[a.calebasseId]?.genre;
    // Ce qui sortira d'une calebasse est déjà compté dans ce que cette calebasse garde.
    if (genre != null) parCalebasse[a.calebasseId!] = (parCalebasse[a.calebasseId!] ?? 0) + a.montant;
    if (genre == null) promis += a.montant;
  }
  for (final e in bilan.calebasses) {
    promis += math.max(math.max(0, e.reste), parCalebasse.remove(e.calebasse.id) ?? 0);
  }
  promis += parCalebasse.values.fold(0, (s, v) => s + v);
  // Ce qu'un objectif a réservé sans quitter les comptes courants.
  promis += math.max(0, livre.alloue - livre.epargne);
  return livre.courant - promis;
}

AvisAchat avisAchat(Donnees d, DateTime maintenant, int montant) {
  final bilan = calculerBilan(d, maintenant)!;
  final libre = argentLibre(d, maintenant);
  final manque = montant - math.max(0, libre);
  final apres = manque <= 0 ? bilan.partDuJour : math.max(0, bilan.resteQuotidien - manque) ~/ bilan.joursRestants;
  return AvisAchat(
    avis: manque <= 0
        ? Avis.oui
        : manque <= bilan.resteQuotidien && montant <= Livre.de(d).courant && apres * 10 >= bilan.partDuJour * 7
            ? Avis.prudence
            : Avis.attendre,
    libre: libre,
    partAvant: bilan.partDuJour,
    partApres: apres,
    paie: bilan.prochainePaie,
    dixiemesDeJour: enJoursDeTravail(d, maintenant, montant),
  );
}

/// « Combien mettre de côté ? » : ce que même le mois le plus serré laissait.
class MiseDeCote {
  const MiseDeCote({required this.proposee, required this.serre, required this.nombreDeMois, required this.depenses});
  final int proposee;

  /// Le plus petit écart entre gagné et dépensé, parmi les mois regardés.
  final MoisDeSynthese serre;
  final int nombreDeMois;

  /// La dépense mensuelle moyenne : un mois de tranquillité.
  final int depenses;
}

MiseDeCote? miseDeCote(Donnees d, DateTime maintenant) {
  final mois = moisComplets(d, maintenant, 6);
  if (mois.length < 2) return null;
  final tri = [...mois]..sort((a, b) => a.excedent.compareTo(b.excedent));
  final milieu = tri[tri.length ~/ 2].excedent;
  // Un mois à sec n'interdit pas d'épargner : on vise alors le quart d'un mois ordinaire.
  final base = tri.first.excedent > 0 ? tri.first.excedent : math.max(0, milieu) ~/ 4;
  return MiseDeCote(
    proposee: base ~/ 500 * 500,
    serre: tri.first,
    nombreDeMois: mois.length,
    depenses: mois.fold(0, (s, m) => s + m.depenses) ~/ mois.length,
  );
}

/// Ce qu'une mensualité plus forte ferait gagner sur une dette qui a un taux.
({int mois, int interets})? gainEnPayantPlus(SuiviDette s, DateTime maintenant, int enPlus) {
  final suite = s.aVenir(maintenant);
  if (suite.isEmpty || enPlus <= 0) return null;
  final vite = echeancier(capital: s.reste, tauxAnnuel: s.dette.tauxAnnuel, mensualite: s.dette.mensualite! + enPlus, premiere: suite.first.date);
  int interets(List<LigneEcheancier> l) => l.fold(0, (t, x) => t + x.interets);
  return vite.isEmpty ? null : (mois: suite.length - vite.length, interets: interets(suite) - interets(vite));
}

/// Les dettes à rendre, de celle qui coûte le plus cher à celle qui ne coûte rien ; à taux égal, la plus petite d'abord.
List<SuiviDette> ordreDesDettes(Donnees d) {
  final livre = Livre.de(d);
  return [for (final x in d.dettes) if (x.sens == SensDette.jeDois) SuiviDette(x, livre)]
    ..removeWhere((s) => s.finie)
    ..sort((a, b) => a.dette.tauxAnnuel != b.dette.tauxAnnuel ? b.dette.tauxAnnuel.compareTo(a.dette.tauxAnnuel) : a.reste.compareTo(b.reste));
}

/// « Quand pourrai-je ? » : le nombre de mois pour réunir ce prix, en mettant la même somme de côté chaque mois.
int? moisPourReunir(int prix, int parMois) => prix <= 0 || parMois <= 0 ? null : (prix + parMois - 1) ~/ parMois;

/// Le prix en jours de travail, en dixièmes, sur un mois de paie ordinaire ; null sans salaire ni jour travaillé.
int? enJoursDeTravail(Donnees d, DateTime maintenant, int montant) {
  final bilan = calculerBilan(d, maintenant), salaire = d.reglages!.salaireHabituel;
  if (bilan == null || salaire <= 0) return null;
  final ouvres = joursOuvres(Periode(jour(bilan.cycle.debut), plusJours(bilan.cycle.debut, bilan.joursDuCycle)), d.reglages!.joursDeTravail);
  return ouvres == 0 ? null : montant * ouvres * 10 ~/ salaire;
}

/// « Combien me coûte cette habitude ? » Une année compte cinquante-deux semaines.
({int parMois, int parAn}) coutHabitude(int prix, int foisParSemaine) {
  final an = prix * foisParSemaine * 52;
  return (parMois: an ~/ 12, parAn: an);
}

/// Une dépense que l'on refait souvent : son prix moyen, et combien de fois par semaine.
class Habitude {
  const Habitude(this.nom, this.prix, this.foisParSemaine);
  final String nom;
  final int prix;
  final int foisParSemaine;
}

/// Ce qui revient au moins une fois par semaine, sur les 90 derniers jours, hors loyer et factures ; le plus cher d'abord.
List<Habitude> habitudesChiffrees(Donnees d, DateTime maintenant) {
  final debut = plusJours(maintenant, -89);
  final premier = premierJour(d);
  if (premier == null) return const [];
  final periode = Periode(premier.isAfter(debut) ? premier : debut, plusJours(maintenant, 1));
  final jours = periode.jours;
  if (jours < 14) return const [];
  final s = Depenses(d, periode, maintenant, filtre: const FiltreDepenses(sansFixes: true));
  return [
    for (final l in s.libelles)
      if (l.fois * 7 >= jours) Habitude(l.nom, l.total ~/ l.fois, (l.fois * 7 / jours).round()),
  ];
}
