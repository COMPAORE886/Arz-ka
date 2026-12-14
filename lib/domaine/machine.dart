/// La machine à remonter le mois. Deux questions, des chiffres vrais :
/// « Et si, ce mois-là, je n'avais pas… ? » rejoue un mois passé sans certaines dépenses ;
/// « Et si un coup dur arrivait ? » prolonge aujourd'hui jour par jour et dit jusqu'à quand on tient.
/// Aucune donnée n'est touchée. Une prolongation dit toujours sur quoi elle repose.
library;

import 'dart:math' as math;

import 'analyses.dart';
import 'annees.dart' show premiereDonnee;
import 'calculs.dart';
import 'depenses.dart' show petiteDepense;
import 'engagements.dart';
import 'format.dart';
import 'modeles.dart';
import 'recherche.dart';
import 'regles.dart';

// ————— Rejouer un mois —————

/// Ce qu'on retire d'un mois rejoué. Il ne touche qu'aux dépenses payées avec l'argent de tous les jours.
sealed class Levier {
  const Levier();

  /// Cette part de la dépense (celle de la calebasse [calebasseId]) disparaît-elle ?
  bool enleve(Operation o, String? calebasseId, Livre livre);

  /// « sans Loisirs », « sans les vendredis » : pour la phrase du résultat.
  String nom(Livre livre);
}

class SansCalebasse extends Levier {
  const SansCalebasse(this.id);
  final String id;
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => calebasseId == id;
  @override
  String nom(Livre livre) => 'sans ${livre.calebasses[id]?.nom ?? 'cette calebasse'}';
  @override
  bool operator ==(Object other) => other is SansCalebasse && other.id == id;
  @override
  int get hashCode => Object.hash('c', id);
}

class SansSousPoint extends Levier {
  const SansSousPoint(this.id);
  final String id;
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => o.sousPointId == id;
  @override
  String nom(Livre livre) => 'sans ${livre.sousPoints[id]?.nom ?? 'ce sous-point'}';
  @override
  bool operator ==(Object other) => other is SansSousPoint && other.id == id;
  @override
  int get hashCode => Object.hash('s', id);
}

/// Les dépenses d'un jour de la semaine, loyer et factures mis à part : « sans les sorties du vendredi ».
class SansJour extends Levier {
  const SansJour(this.jour);

  /// De 1 (lundi) à 7 (dimanche).
  final int jour;
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => o.date.weekday == jour && livre.calebasses[calebasseId]?.genre != Genre.chargeFixe;
  @override
  String nom(Livre livre) => 'sans les dépenses du ${joursDeLaSemaine[jour]}';
  @override
  bool operator ==(Object other) => other is SansJour && other.jour == jour;
  @override
  int get hashCode => Object.hash('j', jour);
}

class SansLibelle extends Levier {
  const SansLibelle(this.mot);
  final String mot;
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => plat(o.note).contains(plat(mot));
  @override
  String nom(Livre livre) => 'sans «\u00A0$mot\u00A0»';
  @override
  bool operator ==(Object other) => other is SansLibelle && plat(other.mot) == plat(mot);
  @override
  int get hashCode => Object.hash('l', plat(mot));
}

class SansPetites extends Levier {
  const SansPetites();
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => o.montant <= petiteDepense;
  @override
  String nom(Livre livre) => 'sans les petites dépenses';
  @override
  bool operator ==(Object other) => other is SansPetites;
  @override
  int get hashCode => 'p'.hashCode;
}

class SansOperation extends Levier {
  const SansOperation(this.id);
  final String id;
  @override
  bool enleve(Operation o, String? calebasseId, Livre livre) => o.id == id;
  @override
  String nom(Livre livre) {
    final o = livre.donnees.operations.where((x) => x.id == id).firstOrNull;
    return o == null ? 'sans cette dépense' : 'sans «\u00A0${o.note.isEmpty ? livre.calebasses[o.calebasseId]?.nom ?? 'cette dépense' : o.note}\u00A0»';
  }

  @override
  bool operator ==(Object other) => other is SansOperation && other.id == id;
  @override
  int get hashCode => Object.hash('o', id);
}

/// Ce que les leviers retirent d'une opération : seulement des dépenses, et seulement l'argent de tous les jours.
int retire(Operation o, Set<Levier> leviers, Livre livre) {
  if (o.type != TypeOperation.depense || leviers.isEmpty || livre.estEpargne(o.compteId)) return 0;
  final parts = o.parts.isEmpty ? {o.calebasseId: o.montant} : o.parts;
  var total = 0;
  parts.forEach((id, montant) {
    if (leviers.any((l) => l.enleve(o, id, livre))) total += montant;
  });
  return total;
}

/// Un mois rejoué : l'argent de tous les jours au soir de chaque jour, tel qu'il a été et tel qu'il aurait été.
class Rejeu {
  Rejeu._(this.periode, this.jours, this.reel, this.rejoue, this.retirees);

  factory Rejeu(Donnees d, Periode periode, DateTime maintenant, Set<Levier> leviers) {
    final livre = Livre.de(d);
    final vecue = periode.jusqua(maintenant);
    // L'argent courant au matin du premier jour : celui d'aujourd'hui, moins tout ce qui a bougé depuis.
    var argent = livre.courant;
    for (final o in livre.entre(vecue.debut, DateTime(9999))) {
      surLesComptes(o, (compte, v) => livre.estEpargne(compte) ? null : argent -= v);
    }
    final parJour = <DateTime, (int, int)>{};
    final retirees = <(Operation, int)>[];
    for (final o in livre.entre(vecue.debut, vecue.fin)) {
      var effet = 0;
      surLesComptes(o, (compte, v) => livre.estEpargne(compte) ? null : effet += v);
      final r = retire(o, leviers, livre);
      if (r > 0) retirees.add((o, r));
      final j = jour(o.date), avant = parJour[j] ?? (0, 0);
      parJour[j] = (avant.$1 + effet, avant.$2 + r);
    }
    final jours = <DateTime>[], reel = <int>[], rejoue = <int>[];
    var garde = 0;
    for (var j = vecue.debut; j.isBefore(vecue.fin); j = plusJours(j, 1)) {
      final (effet, r) = parJour[j] ?? (0, 0);
      argent += effet;
      garde += r;
      jours.add(j);
      reel.add(argent);
      rejoue.add(argent + garde);
    }
    return Rejeu._(vecue, jours, reel, rejoue, retirees..sort((a, b) => b.$2.compareTo(a.$2)));
  }

  final Periode periode;
  final List<DateTime> jours;
  final List<int> reel;
  final List<int> rejoue;

  /// Les dépenses retirées, la plus grosse d'abord, avec la part retirée.
  final List<(Operation, int)> retirees;

  int get garde => rejoue.isEmpty ? 0 : rejoue.last - reel.last;

  /// Le premier soir passé sous zéro, pour de vrai et dans le mois rejoué.
  DateTime? get manqueReel => _premierSousZero(reel);
  DateTime? get manqueRejoue => _premierSousZero(rejoue);

  DateTime? _premierSousZero(List<int> valeurs) {
    final i = valeurs.indexWhere((v) => v < 0);
    return i < 0 ? null : jours[i];
  }
}

/// Les leviers que ce mois propose : ses calebasses et sous-points les plus coûteux, ses jours, ses libellés, ses petites
/// dépenses, et sa plus grosse dépense. Rien n'est proposé qui ne retirerait rien.
List<Levier> leviersProposes(Donnees d, Periode periode, DateTime maintenant) {
  final livre = Livre.de(d);
  final calebasses = <String, int>{}, points = <String, int>{}, mots = <String, (String, int)>{};
  final jours = List.filled(8, 0);
  var petites = 0;
  Operation? grosse;
  for (final o in livre.entre(periode.debut, periode.jusqua(maintenant).fin)) {
    if (o.type != TypeOperation.depense || livre.estEpargne(o.compteId)) continue;
    final parts = o.parts.isEmpty ? {o.calebasseId: o.montant} : o.parts;
    parts.forEach((id, v) {
      if (id != null && livre.calebasses[id]?.genre != Genre.chargeFixe) calebasses[id] = (calebasses[id] ?? 0) + v;
      if (livre.calebasses[id]?.genre != Genre.chargeFixe) jours[o.date.weekday] += v;
    });
    if (o.sousPointId case final s?) points[s] = (points[s] ?? 0) + o.montant;
    if (o.montant <= petiteDepense) petites += o.montant;
    // Retirer le loyer ou une facture d'un mois rejoué ne dirait rien d'utile : on propose les dépenses qui se décident.
    final fixe = parts.keys.every((id) => livre.calebasses[id]?.genre == Genre.chargeFixe);
    if (!fixe && o.note.trim().length >= 3) {
      final cle = plat(o.note).trim();
      mots[cle] = (mots[cle]?.$1 ?? o.note.trim(), (mots[cle]?.$2 ?? 0) + o.montant);
    }
    if (grosse == null || o.montant > grosse.montant) grosse = o;
  }
  List<T> premiers<T>(Map<T, int> m, int n) => ([for (final e in m.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value))).take(n).map((e) => e.key).toList();
  final joursTries = [for (var j = 1; j <= 7; j++) if (jours[j] > 0) j]..sort((a, b) => jours[b].compareTo(jours[a]));
  return [
    for (final id in premiers(calebasses, 5)) SansCalebasse(id),
    for (final id in premiers(points, 3)) SansSousPoint(id),
    for (final j in joursTries.take(2)) SansJour(j),
    for (final cle in premiers({for (final e in mots.entries) e.key: e.value.$2}, 3)) SansLibelle(mots[cle]!.$1),
    if (petites > 0) const SansPetites(),
    if (grosse != null) SansOperation(grosse.id),
  ];
}

// ————— Un coup dur —————

class CoupDur {
  const CoupDur({this.retard = 0, this.depense = 0, this.rentreesPerdues = const {}, this.avecEpargne = false});

  /// La paie arrive ce nombre de jours plus tard que prévu.
  final int retard;

  /// Une dépense qui tombe aujourd'hui : la moto en panne, une ordonnance.
  final int depense;

  /// Les rentrées attendues qui ne viendront pas (clé : origine, identifiant et date de l'attente).
  final Set<String> rentreesPerdues;

  /// Compter aussi l'épargne pour tenir.
  final bool avecEpargne;

  CoupDur copyWith({int? retard, int? depense, Set<String>? rentreesPerdues, bool? avecEpargne}) => CoupDur(
        retard: retard ?? this.retard,
        depense: depense ?? this.depense,
        rentreesPerdues: rentreesPerdues ?? this.rentreesPerdues,
        avecEpargne: avecEpargne ?? this.avecEpargne,
      );
}

String cleAttendu(Attendu a) => '${a.origine.name}|${a.id}|${a.date.toIso8601String()}';

/// Une prolongation jour par jour, d'aujourd'hui au jour où la paie arrive.
class Simulation {
  const Simulation({required this.jours, required this.argent, required this.paie, required this.rythme, required this.base, required this.depart});

  final List<DateTime> jours;

  /// L'argent au soir de chaque jour.
  final List<int> argent;

  /// Le jour où le salaire arrive, retard compris.
  final DateTime paie;

  /// La dépense de tous les jours, par jour, sur laquelle repose le calcul.
  final int rythme;
  final String base;
  final int depart;

  /// Le dernier soir encore au-dessus de zéro, quand l'argent manque avant la paie ; null si l'on tient.
  DateTime? get tientJusqua {
    final i = argent.indexWhere((v) => v < 0);
    return i < 0 ? null : (i == 0 ? null : jours[i - 1]);
  }

  /// L'argent manque dès ce soir.
  bool get desAujourdhui => argent.isNotEmpty && argent.first < 0;
  bool get tient => argent.every((v) => v >= 0);

  /// Ce qui resterait la veille de la paie ; négatif s'il manque.
  int get marge => argent.isEmpty ? depart : argent.last;
  int get plusBas => argent.isEmpty ? depart : argent.reduce(math.min);
}

/// La dépense de tous les jours, par jour : la moyenne des 30 derniers jours vécus, sans loyer ni factures.
(int, int) rythmeRecent(Donnees d, DateTime maintenant) {
  final livre = Livre.de(d);
  final auj = jour(maintenant);
  final premier = premiereDonnee(d) ?? auj;
  final debut = [plusJours(auj, -30), premier].reduce((a, b) => a.isAfter(b) ? a : b);
  final jours = ecartJours(debut, auj);
  if (jours <= 0) return (0, 0);
  var total = 0;
  for (final o in livre.entre(debut, auj)) {
    if (livre.estEpargne(o.compteId)) continue;
    depenseParCalebasse(o, (id, v) {
      final g = livre.calebasses[id]?.genre;
      if (g != Genre.chargeFixe && g != Genre.epargne) total += v;
    });
  }
  return (math.max(0, total) ~/ jours, jours);
}

Simulation? simulerCoupDur(Donnees d, DateTime maintenant, CoupDur c) {
  final bilan = calculerBilan(d, maintenant);
  if (bilan == null) return null;
  final livre = Livre.de(d);
  final auj = jour(maintenant);
  final prevue = bilan.paieEnRetard ? plusJours(auj, 1) : bilan.prochainePaie;
  final paie = plusJours(prevue, c.retard);
  final (rythme, vecus) = rythmeRecent(d, maintenant);
  final parJour = <DateTime, int>{};
  void ajouter(DateTime j, int v) => parJour[jour(j)] = (parJour[jour(j)] ?? 0) + v;

  var chargesPrevues = 0;
  for (final a in attendus(d, maintenant, plusJours(paie, -1))) {
    // Le salaire de la paie attendue, c'est la paie elle-même : il n'arrive qu'à la fin.
    if (a.origine == OrigineAttendu.salaire) continue;
    if (a.entrant && c.rentreesPerdues.contains(cleAttendu(a))) continue;
    // Une attente en retard compte pour aujourd'hui.
    final quand = a.date.isBefore(auj) ? auj : a.date;
    ajouter(quand, a.entrant ? a.montant : -a.montant);
    if (!a.entrant && livre.calebasses[a.calebasseId]?.genre == Genre.chargeFixe) chargesPrevues += a.montant;
  }
  // Les charges fixes pas encore payées et qui ne sont pas des échéances connues : elles partent aujourd'hui.
  final charges = math.max(0, bilan.aPayer - chargesPrevues);
  ajouter(auj, rythme - charges - c.depense - math.max<int>(0, rythme - bilan.quotidienDepenseAujourdhui));

  final depart = livre.courant + (c.avecEpargne ? livre.epargne : 0);
  var argent = depart;
  final jours = <DateTime>[], valeurs = <int>[];
  for (var j = auj; j.isBefore(paie); j = plusJours(j, 1)) {
    argent += (parJour[j] ?? 0) - rythme;
    jours.add(j);
    valeurs.add(argent);
  }
  final base = [
    vecus <= 0
        ? 'Sans dépense notée ces derniers jours, le calcul ne compte que ce qui est prévu.'
        : 'Au rythme de ${fcfa(rythme)} par jour, ta moyenne des $vecus derniers jours sans loyer ni factures.',
    'Avec ce qui est prévu dans «\u00A0Ce qui arrive\u00A0»${charges > 0 ? ' et ${fcfa(charges)} de charges pas encore payées' : ''}.',
    if (c.avecEpargne) 'Ton épargne compte aussi.',
  ].join(' ');
  return Simulation(jours: jours, argent: valeurs, paie: paie, rythme: rythme, base: base, depart: depart);
}

/// Les rentrées attendues avant la paie : celles qu'un coup dur peut faire manquer.
List<Attendu> rentreesAttendues(Donnees d, DateTime maintenant, DateTime jusqua) =>
    [for (final a in attendus(d, maintenant, jusqua)) if (a.entrant && a.origine != OrigineAttendu.salaire) a];
