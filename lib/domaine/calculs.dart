/// Les calculs du mois, sans interface : prochaine paie, chiffre du jour, projection.
/// Fonctions pures, testées dans test/calculs_test.dart.
library;

import 'dart:math' as math;

import 'modeles.dart';

DateTime jour(DateTime d) => DateTime(d.year, d.month, d.day);

int joursDansLeMois(int annee, int mois) => DateTime(annee, mois + 1, 0).day;

/// La date de paie d'un mois donné : le 31 devient le 30 ou le 28 dans les mois plus courts.
DateTime datePaie(int annee, int mois, int jourDePaie) {
  final normalise = DateTime(annee, mois);
  return DateTime(normalise.year, normalise.month, math.min(jourDePaie, joursDansLeMois(normalise.year, normalise.month)));
}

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

/// Nombre de jours calendaires entre deux dates (insensible aux changements d'heure).
int ecartJours(DateTime de, DateTime a) =>
    DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(de.year, de.month, de.day)).inDays;

/// Ce qu'une calebasse a reçu et dépensé pendant le cycle.
class EtatCalebasse {
  const EtatCalebasse(this.calebasse, this.prevu, this.depense);

  final Calebasse calebasse;
  final int prevu;
  final int depense;

  int get reste => prevu - depense;

  /// Niveau de la calebasse, de 0 (vide) à 1 (pleine).
  double get niveau => prevu <= 0 ? 0 : (reste / prevu).clamp(0.0, 1.0);
  bool get videe => prevu > 0 && reste <= 0;
}

class Bilan {
  const Bilan({
    required this.cycle,
    required this.aujourdhui,
    required this.prochainePaie,
    required this.joursRestants,
    required this.joursDuCycle,
    required this.revenus,
    required this.depenses,
    required this.calebasses,
    required this.quotidienPrevu,
    required this.quotidienDepenseAvant,
    required this.quotidienDepenseAujourdhui,
    required this.aPayer,
    required this.nonReparti,
    required this.moyenne7Jours,
    required this.paieEnRetard,
  });

  final Cycle cycle;
  final DateTime aujourdhui;
  final DateTime prochainePaie;

  /// Jours jusqu'à la paie, aujourd'hui compris (au moins 1).
  final int joursRestants;
  final int joursDuCycle;
  final int revenus;
  final int depenses;
  final List<EtatCalebasse> calebasses;
  final int quotidienPrevu;
  final int quotidienDepenseAvant;
  final int quotidienDepenseAujourdhui;

  /// Charges fixes pas encore réglées ce mois-ci.
  final int aPayer;

  /// Argent reçu mais pas encore mis dans une calebasse (salaire non réparti, revenu d'à-côté).
  final int nonReparti;

  /// Dépense quotidienne moyenne des sept derniers jours avant aujourd'hui ; null au premier jour du cycle.
  final double? moyenne7Jours;

  /// La date de paie est passée sans que le nouveau salaire ait été déclaré.
  final bool paieEnRetard;

  int get resteDuMois => revenus - depenses;
  int get resteQuotidien => quotidienPrevu - quotidienDepenseAvant - quotidienDepenseAujourdhui;

  /// La part d'aujourd'hui : ce qui reste du quotidien au matin, divisé par les jours jusqu'à la paie.
  int get partDuJour => math.max(0, quotidienPrevu - quotidienDepenseAvant) ~/ joursRestants;

  /// Ce qu'on peut encore dépenser aujourd'hui ; négatif si la part du jour est dépassée.
  int get disponibleAujourdhui => partDuJour - quotidienDepenseAujourdhui;

  int get joursEcoules => joursDuCycle - joursRestants;

  /// Ce qui resterait au quotidien le jour de paie, au rythme des sept derniers jours.
  int? get soldeProjete {
    final m = moyenne7Jours;
    if (m == null) return null;
    return resteQuotidien - (m * (joursRestants - 1)).round();
  }

  /// Le jour où le quotidien serait vide à ce rythme, s'il tombe avant la paie.
  DateTime? get jourDeManque {
    final m = moyenne7Jours;
    final solde = soldeProjete;
    if (m == null || solde == null || solde >= 0 || m <= 0) return null;
    final jours = math.max(0, resteQuotidien) / m;
    return aujourdhui.add(Duration(days: jours.floor() + 1));
  }
}

Cycle? cycleEnCours(Donnees d, DateTime maintenant) {
  final aujourdhui = jour(maintenant);
  Cycle? meilleur;
  for (final c in d.cycles) {
    if (!jour(c.debut).isAfter(aujourdhui) && (meilleur == null || c.debut.isAfter(meilleur.debut))) meilleur = c;
  }
  return meilleur;
}

bool _dansLeCycle(DateTime date, DateTime debut, DateTime fin) {
  final j = jour(date);
  return !j.isBefore(jour(debut)) && j.isBefore(jour(fin));
}

Bilan? calculerBilan(Donnees d, DateTime maintenant) {
  final reglages = d.reglages;
  final cycle = cycleEnCours(d, maintenant);
  if (reglages == null || cycle == null) return null;
  final aujourdhui = jour(maintenant);
  final prochaine = paieSuivante(cycle.debut, reglages.jourDePaie);
  final paieEnRetard = !aujourdhui.isBefore(prochaine);
  // Si la paie est en retard, on compte comme si elle tombait demain : le chiffre du jour reste utile.
  final finDuCycle = paieEnRetard ? aujourdhui.add(const Duration(days: 1)) : prochaine;
  final joursRestants = math.max(1, ecartJours(aujourdhui, finDuCycle));
  final joursDuCycle = math.max(joursRestants, ecartJours(cycle.debut, finDuCycle));

  final duCycle = d.operations.where((o) => _dansLeCycle(o.date, cycle.debut, finDuCycle)).toList();
  final depensesParCalebasse = <String, int>{};
  var depenses = 0;
  var revenusEnPlus = 0;
  var quotidienAvant = 0;
  var quotidienAujourdhui = 0;
  final genres = {for (final c in d.calebasses) c.id: c.genre};
  final quotidienParJour = <DateTime, int>{};
  for (final o in duCycle) {
    if (o.estDepense) {
      depenses += o.montant;
      if (o.calebasseId != null) depensesParCalebasse[o.calebasseId!] = (depensesParCalebasse[o.calebasseId!] ?? 0) + o.montant;
      if (genres[o.calebasseId] == Genre.quotidien) {
        if (jour(o.date) == aujourdhui) {
          quotidienAujourdhui += o.montant;
        } else {
          quotidienAvant += o.montant;
          quotidienParJour[jour(o.date)] = (quotidienParJour[jour(o.date)] ?? 0) + o.montant;
        }
      }
    } else {
      revenusEnPlus += o.montant;
    }
  }

  final calebasses = [
    for (final c in [...d.calebasses]..sort((a, b) => a.ordre.compareTo(b.ordre)))
      EtatCalebasse(c, cycle.repartition[c.id] ?? 0, depensesParCalebasse[c.id] ?? 0),
  ];
  final quotidienPrevu = calebasses.where((e) => e.calebasse.genre == Genre.quotidien).fold(0, (s, e) => s + e.prevu);
  final aPayer = calebasses.where((e) => e.calebasse.genre == Genre.chargeFixe).fold(0, (s, e) => s + math.max(0, e.reste));

  double? moyenne;
  final joursPasses = ecartJours(cycle.debut, aujourdhui);
  if (joursPasses > 0) {
    final fenetre = math.min(7, joursPasses);
    var total = 0;
    for (var i = 1; i <= fenetre; i++) {
      total += quotidienParJour[aujourdhui.subtract(Duration(days: i))] ?? 0;
    }
    moyenne = total / fenetre;
  }

  return Bilan(
    cycle: cycle,
    aujourdhui: aujourdhui,
    prochainePaie: prochaine,
    joursRestants: joursRestants,
    joursDuCycle: joursDuCycle,
    revenus: cycle.salaire + revenusEnPlus,
    depenses: depenses,
    calebasses: calebasses,
    quotidienPrevu: quotidienPrevu,
    quotidienDepenseAvant: quotidienAvant,
    quotidienDepenseAujourdhui: quotidienAujourdhui,
    aPayer: aPayer,
    nonReparti: cycle.salaire + revenusEnPlus - cycle.reparti,
    moyenne7Jours: moyenne,
    paieEnRetard: paieEnRetard,
  );
}

/// Les montants proposés, ramenés au salaire de la personne et arrondis à 500 F.
Map<String, int> proposerRepartition(List<Calebasse> calebasses, int salaire) {
  final total = calebasses.fold(0, (s, c) => s + c.prevu);
  if (total == 0 || salaire <= 0) return {for (final c in calebasses) c.id: 0};
  final proposition = {for (final c in calebasses) c.id: ((c.prevu * salaire / total) / 500).floor() * 500};
  return proposition;
}
