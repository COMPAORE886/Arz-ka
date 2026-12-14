/// Les calculs du mois, sans interface : chiffre du jour, projection, état des calebasses.
/// Fonctions pures, testées dans test/calculs_test.dart.
library;

import 'dart:math' as math;

import 'dates.dart';
import 'modeles.dart';
import 'regles.dart';

export 'dates.dart';

/// Un sous-point pendant le cycle : sa part de la calebasse, et ce qui en est sorti.
class EtatSousPoint {
  const EtatSousPoint(this.point, this.prevu, this.depense);

  /// Null pour ce que les sous-points ne précisent pas.
  final SousPoint? point;
  final int prevu;
  final int depense;

  int get reste => prevu - depense;
  double get niveau => prevu <= 0 ? 0 : (reste / prevu).clamp(0.0, 1.0);
}

/// Ce qu'une calebasse a reçu et laissé partir pendant le cycle.
class EtatCalebasse {
  const EtatCalebasse(this.calebasse, this.prevu, this.depense, [this.sousPoints = const []]);

  final Calebasse calebasse;
  final int prevu;
  final int depense;
  final List<EtatSousPoint> sousPoints;

  /// Ce qui n'appartient à aucun sous-point ; null s'il n'y a pas de sous-points, ou s'ils disent tout.
  EtatSousPoint? get nonPrecise {
    if (sousPoints.isEmpty) return null;
    final p = prevu - sousPoints.fold<int>(0, (s, x) => s + x.prevu), d = depense - sousPoints.fold<int>(0, (s, x) => s + x.depense);
    return p == 0 && d == 0 ? null : EtatSousPoint(null, p, d);
  }

  int get reste => prevu - depense;

  /// Niveau de la calebasse, de 0 (vide) à 1 (pleine).
  double get niveau => prevu <= 0 ? 0 : (reste / prevu).clamp(0.0, 1.0);
  bool get videe => prevu > 0 && reste <= 0;

  /// Un loyer payé vide sa calebasse, et c'est bien ainsi : seules les dépenses de tous les jours alertent en baissant.
  bool get enAlerte => reste < 0 || (calebasse.genre == Genre.quotidien && prevu > 0 && niveau < 0.15);

  /// Ce que veut dire une calebasse vide, selon ce qu'elle devait payer.
  String get motVide => switch (calebasse.genre) {
        Genre.chargeFixe => 'Payé',
        Genre.engagement => 'Tenu',
        Genre.epargne => 'Placé',
        _ => 'Vide',
      };
}

class Bilan {
  const Bilan({
    required this.cycle,
    required this.aujourdhui,
    required this.prochainePaie,
    required this.joursRestants,
    required this.joursDuCycle,
    required this.entrees,
    required this.sorties,
    required this.calebasses,
    required this.quotidienPrevu,
    required this.quotidienDepenseAvant,
    required this.quotidienDepenseAujourdhui,
    required this.aPayer,
    required this.moyenne7Jours,
    required this.paieEnRetard,
  });

  final Cycle cycle;
  final DateTime aujourdhui;
  final DateTime prochainePaie;

  /// Jours jusqu'à la paie, aujourd'hui compris (au moins 1).
  final int joursRestants;
  final int joursDuCycle;

  /// Le report du mois d'avant, plus tout l'argent arrivé pendant le cycle.
  final int entrees;

  /// Tout ce qui est sorti des calebasses : dépenses, mais aussi épargne, dettes et tontines.
  final int sorties;
  final List<EtatCalebasse> calebasses;
  final int quotidienPrevu;
  final int quotidienDepenseAvant;
  final int quotidienDepenseAujourdhui;

  /// Charges fixes pas encore réglées ce mois-ci.
  final int aPayer;

  /// Dépense quotidienne moyenne des sept derniers jours avant aujourd'hui ; null au premier jour du cycle.
  final double? moyenne7Jours;

  /// La date de paie est passée sans que le nouveau salaire ait été déclaré.
  final bool paieEnRetard;

  /// Argent reçu mais pas encore mis dans une calebasse (salaire non réparti, revenu d'à-côté, report).
  int get nonReparti => entrees - cycle.reparti;

  /// Ce qu'il reste hors épargne. Égal au solde des comptes courants (vérifié par les tests).
  int get resteDuMois => entrees - sorties;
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
    return plusJours(aujourdhui, (math.max(0, resteQuotidien) / m).floor() + 1);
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

/// Ce qui reste d'un cycle au matin du jour [fin] : le report proposé au cycle suivant.
int resteDuCycle(Donnees d, Cycle cycle, DateTime fin) {
  final livre = Livre.de(d);
  var reste = cycle.apport;
  for (final o in livre.entre(jour(cycle.debut), jour(fin))) {
    reste += entreeDuMois(o, livre.estEpargne);
    sortieDesCalebasses(o, livre.estEpargne, (_, montant) => reste -= montant);
  }
  return reste;
}

/// Donne à chaque cycle ce qui restait du précédent.
List<Cycle> reporterLesRestes(Donnees d) {
  final livre = Livre.de(d);
  final cycles = [...d.cycles]..sort((a, b) => a.debut.compareTo(b.debut));
  final resultat = <Cycle>[];
  var reste = cycles.first.apport;
  for (var i = 0; i < cycles.length; i++) {
    final c = cycles[i].copyWith(apport: reste);
    resultat.add(c);
    if (i + 1 == cycles.length) break;
    for (final o in livre.entre(jour(c.debut), jour(cycles[i + 1].debut))) {
      reste += entreeDuMois(o, livre.estEpargne);
      sortieDesCalebasses(o, livre.estEpargne, (_, montant) => reste -= montant);
    }
  }
  return resultat;
}

Bilan? calculerBilan(Donnees d, DateTime maintenant) {
  final reglages = d.reglages;
  final cycle = cycleEnCours(d, maintenant);
  if (reglages == null || cycle == null) return null;
  final livre = Livre.de(d);
  final aujourdhui = jour(maintenant);
  final prochaine = finPrevue(cycle, reglages.jourDePaie);
  final paieEnRetard = !aujourdhui.isBefore(prochaine);
  // Si la paie est en retard, on compte comme si elle tombait demain : le chiffre du jour reste utile.
  final finDuCycle = paieEnRetard ? plusJours(aujourdhui, 1) : prochaine;
  final joursRestants = math.max(1, ecartJours(aujourdhui, finDuCycle));
  final joursDuCycle = math.max(joursRestants, ecartJours(cycle.debut, finDuCycle));

  final sortiesParCalebasse = <String, int>{};
  final sortiesParPoint = <String, int>{};
  final quotidienParJour = <DateTime, int>{};
  var entrees = cycle.apport;
  var sorties = 0;
  for (final o in livre.entre(jour(cycle.debut), finDuCycle)) {
    entrees += entreeDuMois(o, livre.estEpargne);
    sortieDesCalebasses(o, livre.estEpargne, (id, montant) {
      sorties += montant;
      if (id == null) return;
      sortiesParCalebasse[id] = (sortiesParCalebasse[id] ?? 0) + montant;
      if (o.sousPointId case final point?) sortiesParPoint[point] = (sortiesParPoint[point] ?? 0) + montant;
      if (livre.calebasses[id]?.genre == Genre.quotidien) {
        final j = jour(o.date);
        quotidienParJour[j] = (quotidienParJour[j] ?? 0) + montant;
      }
    });
  }

  List<EtatSousPoint> sousPoints(Calebasse c) {
    final actifs = livre.sousPointsDe(c.id);
    final parts = partsDesSousPoints(actifs, cycle.repartition[c.id] ?? 0);
    return [
      for (final x in actifs) EtatSousPoint(x, parts[x.id]!, sortiesParPoint[x.id] ?? 0),
      for (final x in d.sousPoints)
        if (x.archive && x.calebasseId == c.id && (sortiesParPoint[x.id] ?? 0) != 0) EtatSousPoint(x, 0, sortiesParPoint[x.id]!),
    ];
  }

  final calebasses = [
    for (final c in [...d.calebasses]..sort((a, b) => a.ordre.compareTo(b.ordre)))
      if (!c.archivee || (cycle.repartition[c.id] ?? 0) > 0 || (sortiesParCalebasse[c.id] ?? 0) != 0)
        EtatCalebasse(c, cycle.repartition[c.id] ?? 0, sortiesParCalebasse[c.id] ?? 0, sousPoints(c)),
  ];
  final quotidienAujourdhui = quotidienParJour.remove(aujourdhui) ?? 0;

  double? moyenne;
  final joursPasses = ecartJours(cycle.debut, aujourdhui);
  if (joursPasses > 0) {
    final fenetre = math.min(7, joursPasses);
    var total = 0;
    for (var i = 1; i <= fenetre; i++) {
      total += quotidienParJour[plusJours(aujourdhui, -i)] ?? 0;
    }
    moyenne = total / fenetre;
  }

  return Bilan(
    cycle: cycle,
    aujourdhui: aujourdhui,
    prochainePaie: prochaine,
    joursRestants: joursRestants,
    joursDuCycle: joursDuCycle,
    entrees: entrees,
    sorties: sorties,
    calebasses: calebasses,
    quotidienPrevu: calebasses.where((e) => e.calebasse.genre == Genre.quotidien).fold(0, (s, e) => s + e.prevu),
    quotidienDepenseAvant: quotidienParJour.values.fold(0, (a, b) => a + b),
    quotidienDepenseAujourdhui: quotidienAujourdhui,
    aPayer: calebasses.where((e) => e.calebasse.genre == Genre.chargeFixe).fold(0, (s, e) => s + math.max(0, e.reste)),
    moyenne7Jours: moyenne,
    paieEnRetard: paieEnRetard,
  );
}

/// La part de chaque sous-point dans une calebasse qui a reçu [recu]. Si elle a reçu moins que la somme de ses
/// sous-points, chacun baisse en proportion, par tranches de 500 F ; ce que l'arrondi laisse va au plus gros.
Map<String, int> partsDesSousPoints(List<SousPoint> points, int recu) {
  final total = points.fold(0, (s, x) => s + x.prevu);
  if (total <= recu) return {for (final x in points) x.id: x.prevu};
  final parts = {for (final x in points) x.id: x.prevu * math.max(0, recu) ~/ total ~/ 500 * 500};
  final gros = points.reduce((a, b) => b.prevu > a.prevu ? b : a).id;
  final reliquat = math.max(0, recu) - parts.values.fold<int>(0, (a, b) => a + b);
  return {...parts, gros: parts[gros]! + reliquat};
}

/// Les montants proposés, ramenés à la somme à répartir et arrondis à 500 F vers le bas.
Map<String, int> proposerRepartition(List<Calebasse> calebasses, int somme) {
  final total = calebasses.fold(0, (s, c) => s + c.prevu);
  if (total == 0 || somme <= 0) return {for (final c in calebasses) c.id: 0};
  return {for (final c in calebasses) c.id: c.prevu * somme ~/ total ~/ 500 * 500};
}

/// L'arrondi à 500 F laisse un reliquat : il va à la plus grosse calebasse du quotidien.
Map<String, int> sansReliquat(Map<String, int> repartition, List<Calebasse> calebasses, int total) {
  final reliquat = total - repartition.values.fold<int>(0, (a, b) => a + b);
  if (reliquat <= 0 || calebasses.isEmpty) return repartition;
  final quotidien = calebasses.where((c) => c.genre == Genre.quotidien).toList();
  final cible = (quotidien.isEmpty ? calebasses : quotidien).reduce((a, b) => (repartition[b.id] ?? 0) > (repartition[a.id] ?? 0) ? b : a);
  return {...repartition, cible.id: (repartition[cible.id] ?? 0) + reliquat};
}

/// Partage [total] en [n] parts égales ; les francs restants vont aux premières parts, toujours de la même façon.
List<int> parts(int total, int n) => [for (var i = 0; i < n; i++) total ~/ n + (i < total % n ? 1 : 0)];
