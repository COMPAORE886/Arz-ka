/// Comprendre plusieurs mois d'un coup : périodes, totaux, comparaisons, observations, projections.
/// Tout se calcule sur le téléphone, avec des règles que l'on peut relire. Aucune prévision n'est une promesse.
library;

import 'dart:math' as math;

import 'calculs.dart';
import 'engagements.dart';
import 'format.dart';
import 'modeles.dart';
import 'paie.dart';
import 'regles.dart';

enum Duree {
  cycle('Depuis la paie', 0),
  semaine('7 jours', 0),
  mois('Ce mois', 1),
  trimestre('3 mois', 3),
  semestre('6 mois', 6),
  neufMois('9 mois', 9),
  an('1 an', 12),
  deuxAns('2 ans', 24),
  troisAns('3 ans', 36),
  cinqAns('5 ans', 60);

  const Duree(this.libelle, this.nombreDeMois);
  final String libelle;
  final int nombreDeMois;
}

/// Du jour [debut] compris au jour [fin] non compris.
class Periode {
  const Periode(this.debut, this.fin);

  final DateTime debut;
  final DateTime fin;

  factory Periode.de(Duree duree, Donnees d, DateTime maintenant) {
    final demain = plusJours(maintenant, 1);
    return switch (duree) {
      Duree.cycle => Periode(jour(cycleEnCours(d, maintenant)?.debut ?? maintenant), demain),
      Duree.semaine => Periode(plusJours(maintenant, -6), demain),
      // Mois civils entiers, celui en cours compris.
      _ => Periode(DateTime(maintenant.year, maintenant.month - duree.nombreDeMois + 1), DateTime(maintenant.year, maintenant.month + 1)),
    };
  }

  int get jours => ecartJours(debut, fin);
  DateTime get dernierJour => plusJours(fin, -1);
  bool contient(DateTime d) => !d.isBefore(debut) && d.isBefore(fin);

  /// La partie déjà vécue.
  Periode jusqua(DateTime maintenant) {
    final demain = plusJours(maintenant, 1);
    return fin.isAfter(demain) ? Periode(debut, demain.isAfter(debut) ? demain : debut) : this;
  }

  bool enCours(DateTime maintenant) => fin.isAfter(plusJours(maintenant, 1));

  /// La période d'avant, coupée au même nombre de jours vécus : dix jours se comparent à dix jours.
  Periode precedente(Duree? duree, Donnees d, DateTime maintenant) {
    final vecus = jusqua(maintenant).jours;
    if (duree == Duree.cycle) {
      Cycle? avant;
      for (final c in d.cycles) {
        if (jour(c.debut).isBefore(debut) && (avant == null || c.debut.isAfter(avant.debut))) avant = c;
      }
      if (avant == null) return Periode(plusJours(debut, -vecus), debut);
      final fin = plusJours(avant.debut, vecus);
      return Periode(jour(avant.debut), fin.isAfter(debut) ? debut : fin);
    }
    if (duree == null || duree.nombreDeMois == 0) return Periode(plusJours(debut, -jours), plusJours(debut, -jours + vecus));
    final avant = plusMois(debut, -duree.nombreDeMois);
    final coupee = plusJours(avant, vecus);
    return Periode(avant, !enCours(maintenant) || coupee.isAfter(debut) ? debut : coupee);
  }

  String get libelle {
    if (jours <= 1) return 'le ${dateAvecAnnee(debut)}';
    return 'du ${debut.year == dernierJour.year ? dateCourte(debut) : dateAvecAnnee(debut)} au ${dateAvecAnnee(dernierJour)}';
  }
}

class MoisDeSynthese {
  MoisDeSynthese(this.mois);
  final DateTime mois;
  int revenus = 0;
  int depenses = 0;
  int epargne = 0;
  int tresorerieFin = 0;
  int get excedent => revenus - depenses;
}

/// Les totaux d'une période.
class Synthese {
  Synthese(Donnees d, this.periode, DateTime maintenant) {
    final livre = Livre.de(d);
    final mois = <DateTime, MoisDeSynthese>{};
    for (var m = DateTime(periode.debut.year, periode.debut.month); m.isBefore(periode.fin); m = DateTime(m.year, m.month + 1)) {
      if (!m.isAfter(maintenant)) mois[m] = MoisDeSynthese(m);
    }
    // Les opérations se suivent : le jour et le mois ne se recalculent que lorsqu'ils changent.
    var leJour = periode.fin, lendemain = periode.fin;
    MoisDeSynthese? leMois;
    for (final o in livre.entre(periode.debut, periode.fin)) {
      if (o.date.isBefore(leJour) || !o.date.isBefore(lendemain)) {
        leJour = jour(o.date);
        lendemain = plusJours(leJour, 1);
        leMois = mois[DateTime(leJour.year, leJour.month)];
      }
      nombre++;
      final revenu = revenuDe(o), depense = depenseDe(o), epargne = versEpargne(o, livre.estEpargne);
      revenus += revenu;
      depenses += depense;
      epargnePlacee += epargne;
      if (o.type == TypeOperation.salaire) salaires += o.montant;
      if (o.type == TypeOperation.transfert) frais += o.frais;
      depenseParCalebasse(o, (id, montant) => parCalebasse[id] = (parCalebasse[id] ?? 0) + montant);
      if (depense != 0) parJour[leJour] = (parJour[leJour] ?? 0) + depense;
      leMois
        ?..revenus += revenu
        ..depenses += depense
        ..epargne += epargne;
    }
    parMois = mois.values.toList();
    // La trésorerie à la fin de chaque mois, en remontant depuis les soldes d'aujourd'hui.
    var solde = livre.tresorerie;
    var i = 0;
    final ops = d.operations;
    for (final m in parMois.reversed) {
      final fin = DateTime(m.mois.year, m.mois.month + 1);
      while (i < ops.length && !ops[i].date.isBefore(fin)) {
        surLesComptes(ops[i], (_, v) => solde -= v);
        i++;
      }
      m.tresorerieFin = solde;
    }
    premiereDonnee = [
      for (final c in d.cycles) jour(c.debut),
      if (ops.isNotEmpty) jour(ops.last.date),
    ].fold(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    incomplete = periode.enCours(maintenant) || (premiereDonnee != null && premiereDonnee!.isAfter(periode.debut));
  }

  final Periode periode;
  int nombre = 0;
  int revenus = 0;
  int salaires = 0;
  int depenses = 0;
  int frais = 0;
  int epargnePlacee = 0;
  final Map<String?, int> parCalebasse = {};
  final Map<DateTime, int> parJour = {};
  late final List<MoisDeSynthese> parMois;
  late final DateTime? premiereDonnee;

  /// La période n'est pas finie, ou Boucle ne la connaît pas depuis le début.
  late final bool incomplete;

  /// Revenus moins dépenses. Ce n'est ni le solde des comptes, ni l'épargne déjà placée.
  int get excedent => revenus - depenses;

  /// Excédent sur revenus, en points de base ; null sans revenu.
  int? get tauxEpargne => revenus <= 0 ? null : excedent * 10000 ~/ revenus;

  Map<Genre, int> parGenre(Livre livre) {
    final m = <Genre, int>{};
    parCalebasse.forEach((id, v) {
      final g = livre.calebasses[id]?.genre ?? Genre.imprevu;
      m[g] = (m[g] ?? 0) + v;
    });
    return m;
  }
}

/// Écart de [avant] à [apres] en points de base ; null si la base est nulle ou négative : un pourcentage tromperait.
int? variation(int avant, int apres) => avant <= 0 ? null : ((apres - avant) * 10000 / avant).round();

enum Ton { info, bien, attention }

/// Une phrase tirée des chiffres, avec la base qui permet de la vérifier.
class Observation {
  const Observation(this.ton, this.titre, this.base, {this.calebasseId});
  final Ton ton;
  final String titre;
  final String base;
  final String? calebasseId;
}

List<Observation> observer(Donnees d, Duree duree, DateTime maintenant) {
  final livre = Livre.de(d);
  final periode = Periode.de(duree, d, maintenant);
  final avant = periode.precedente(duree, d, maintenant);
  final ici = Synthese(d, periode, maintenant), la = Synthese(d, avant, maintenant);
  final vecue = periode.jusqua(maintenant);
  final liste = <Observation>[];
  // Sous trois jours, un pourcentage ne dit que le hasard d'une journée.
  final comparable = vecue.jours >= 3 && la.nombre > 0 && la.premiereDonnee != null && !la.premiereDonnee!.isAfter(avant.debut);

  if (comparable) {
    final ecarts = <(String, int, int)>[];
    for (final id in {...ici.parCalebasse.keys, ...la.parCalebasse.keys}) {
      if (id == null) continue;
      final a = la.parCalebasse[id] ?? 0, b = ici.parCalebasse[id] ?? 0;
      if ((b - a).abs() >= 2000) ecarts.add((id, a, b));
    }
    ecarts.sort((x, y) => (y.$3 - y.$2).abs().compareTo((x.$3 - x.$2).abs()));
    for (final (id, a, b) in ecarts.take(3)) {
      final nom = livre.calebasses[id]?.nom ?? 'Autre';
      final v = variation(a, b);
      if (v != null && v.abs() < 1000) continue;
      liste.add(Observation(
        b > a ? Ton.info : Ton.bien,
        v == null ? '$nom\u00A0: ${fcfa(b)}, rien la fois d’avant' : '$nom\u00A0: ${pourcentSigne(v)}',
        '${fcfa(b)} ${vecue.libelle}, contre ${fcfa(a)} ${avant.libelle}.',
        calebasseId: id,
      ));
    }
  }

  final bilan = calculerBilan(d, maintenant);
  final manque = bilan?.jourDeManque;
  if (bilan != null && manque != null && manque.isBefore(bilan.prochainePaie)) {
    liste.insert(
      0,
      Observation(Ton.attention, 'Le quotidien pourrait être vide le ${dateCourte(manque)}',
          'Au rythme de ${fcfa(bilan.moyenne7Jours!.round())} par jour sur les 7 derniers jours\u00A0; il reste ${fcfa(bilan.resteQuotidien)} et la paie est le ${dateCourte(bilan.prochainePaie)}.'),
    );
  }

  final taux = ici.tauxEpargne;
  if (taux != null && duree.nombreDeMois >= 3) {
    liste.add(Observation(taux >= 0 ? Ton.bien : Ton.attention,
        taux >= 0 ? 'Tu gardes ${pourcent(taux)} de ce que tu gagnes' : 'Tu dépenses plus que tu ne gagnes',
        '${fcfa(ici.revenus)} de revenus et ${fcfa(ici.depenses)} de dépenses ${vecue.libelle}.'));
  }

  if (ici.frais >= 500) {
    liste.add(Observation(Ton.info, 'Les frais de transfert\u00A0: ${fcfa(ici.frais)}', 'Total des frais notés ${vecue.libelle}.'));
  }

  final complets = moisComplets(d, maintenant, 11);
  if (complets.length >= 3) {
    final tri = [...complets]..sort((a, b) => a.depenses.compareTo(b.depenses));
    if (tri.last.depenses > tri.first.depenses) {
      liste.add(Observation(Ton.info, 'Ton mois le plus cher\u00A0: ${moisEtAnnee(tri.last.mois)}',
          '${fcfa(tri.last.depenses)} de dépenses, contre ${fcfa(tri.first.depenses)} en ${moisEtAnnee(tri.first.mois)}, le plus léger. Sur ${complets.length} mois complets.'));
    }
  }

  final cher = jourLePlusCher(d, maintenant);
  if (cher != null) {
    liste.add(Observation(Ton.info, 'Le ${joursDeLaSemaine[cher.jour]} est ton jour le plus cher',
        '${fcfa(cher.moyenne)} en moyenne pour le quotidien, contre ${fcfa(cher.tousLesJours)} tous jours confondus, sur $_semainesRegardees semaines.'));
  }

  for (final o in d.objectifs.where((o) => !o.clos)) {
    final suivi = SuiviObjectif(o, livre);
    final m = suivi.moisRestants(maintenant);
    if (suivi.atteint || m == null) continue;
    liste.add(Observation(Ton.bien, '«\u00A0${o.nom}\u00A0» dans $m mois environ',
        'À ${fcfa(suivi.rythme(maintenant)!)} par mois, ta moyenne des trois derniers mois\u00A0; il manque ${fcfa(suivi.reste)}.'));
  }

  final paies = [...d.fiches]..sort((a, b) => a.mois.compareTo(b.mois));
  if (paies.length >= 2) {
    final derniere = SuiviFiche(paies.last, livre);
    final ancienne = paies.where((f) => !f.mois.isAfter(plusMois(paies.last.mois, -11)) && f.employeur == paies.last.employeur).lastOrNull;
    if (ancienne != null) {
      final net = SuiviFiche(ancienne, livre).net;
      final v = variation(net, derniere.net);
      if (v != null && v != 0) {
        liste.add(Observation(v > 0 ? Ton.bien : Ton.attention, 'Ton salaire net\u00A0: ${pourcentSigne(v)} en un an',
            '${fcfa(derniere.net)} en ${moisEtAnnee(paies.last.mois)}, contre ${fcfa(net)} en ${moisEtAnnee(ancienne.mois)}.'));
      }
    }
  }
  return liste;
}

/// Les [nombre] derniers mois civils finis que Boucle connaît en entier, du plus ancien au plus récent.
List<MoisDeSynthese> moisComplets(Donnees d, DateTime maintenant, int nombre) {
  final s = Synthese(d, Periode(DateTime(maintenant.year, maintenant.month - nombre), DateTime(maintenant.year, maintenant.month)), maintenant);
  final premiere = s.premiereDonnee;
  return [for (final m in s.parMois) if (premiere != null && !premiere.isAfter(m.mois)) m];
}

const joursDeLaSemaine = ['', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _semainesRegardees = 12;

/// Le jour où le quotidien coûte nettement plus (un quart de plus que la moyenne) ; null si aucun ne se détache.
({int jour, int moyenne, int tousLesJours})? jourLePlusCher(Donnees d, DateTime maintenant) {
  const semaines = _semainesRegardees;
  final periode = Periode(plusJours(maintenant, -7 * semaines), jour(maintenant));
  final s = Synthese(d, periode, maintenant);
  if (s.premiereDonnee == null || s.premiereDonnee!.isAfter(periode.debut)) return null;
  // Les charges fixes tombent n'importe quel jour : on ne regarde que le quotidien.
  final livre = Livre.de(d);
  final totaux = List.filled(8, 0);
  for (final o in livre.entre(periode.debut, periode.fin)) {
    depenseParCalebasse(o, (id, montant) {
      if (livre.calebasses[id]?.genre == Genre.quotidien) totaux[o.date.weekday] += montant;
    });
  }
  final total = totaux.fold(0, (a, b) => a + b);
  var pire = 1;
  for (var j = 2; j <= 7; j++) {
    if (totaux[j] > totaux[pire]) pire = j;
  }
  if (total == 0 || totaux[pire] * 7 < total * 1.25) return null;
  return (jour: pire, moyenne: totaux[pire] ~/ semaines, tousLesJours: total ~/ (7 * semaines));
}

/// Un mois d'une projection.
class MoisProjete {
  const MoisProjete(this.mois, this.entrees, this.sorties, this.tresorerie);
  final DateTime mois;
  final int entrees;
  final int sorties;
  final int tresorerie;
}

class Projection {
  const Projection({required this.mois, required this.depart, required this.base, required this.revenuMensuel, required this.depenseMensuelle});
  final List<MoisProjete> mois;
  final int depart;

  /// Sur quoi reposent les chiffres, en une phrase.
  final String base;
  final int revenuMensuel;
  final int depenseMensuelle;

  DateTime? get premierMoisSousZero => mois.where((m) => m.tresorerie < 0).firstOrNull?.mois;
  int get arrivee => mois.isEmpty ? depart : mois.last.tresorerie;
}

/// Prolonge la trésorerie mois par mois. Revenus et dépenses partent de la moyenne des six derniers mois complets,
/// à défaut du salaire habituel et des montants prévus. Les remboursements de dettes suivent leur échéancier.
Projection projeter(Donnees d, Scenario s, DateTime maintenant) {
  final livre = Livre.de(d);
  final r = d.reglages!;
  final complets = moisComplets(d, maintenant, 6);
  final int revenu, depense;
  final String base;
  if (complets.isEmpty) {
    revenu = r.salaireHabituel;
    depense = d.calebasses.where((c) => !c.archivee && c.genre != Genre.epargne).fold(0, (t, c) => t + c.prevu);
    base = 'Ton salaire habituel et les montants prévus de tes calebasses, faute d’un mois complet.';
  } else {
    revenu = complets.fold(0, (t, m) => t + m.revenus) ~/ complets.length;
    depense = complets.fold(0, (t, m) => t + m.depenses) ~/ complets.length;
    base = 'La moyenne de ${complets.length == 1 ? 'ton dernier mois complet' : 'tes ${complets.length} derniers mois complets'}.';
  }
  final fin = plusMois(DateTime(maintenant.year, maintenant.month), s.mois + 1);
  final dettes = <DateTime, int>{};
  for (final x in d.dettes) {
    for (final l in SuiviDette(x, livre).aVenir(maintenant)) {
      if (!l.date.isBefore(fin)) break;
      final m = DateTime(l.date.year, l.date.month);
      dettes[m] = (dettes[m] ?? 0) + (x.sens == SensDette.jeDois ? l.montant : -l.montant);
    }
  }
  var tresorerie = livre.tresorerie;
  final mois = <MoisProjete>[];
  for (var k = 1; k <= s.mois; k++) {
    final m = DateTime(maintenant.year, maintenant.month + k);
    final entrees = math.max(0, revenu + _part(revenu, s.salaire));
    final change = math.max(0, depense + _part(depense, s.depenses));
    // Inflation répartie régulièrement sur les mois : au mois k, taux annuel × k ÷ 12.
    final sorties = change + (change * s.inflation * k) ~/ 120000 + s.chargeEnPlus + (k == s.achatMois ? s.achat : 0) + (dettes[m] ?? 0);
    tresorerie += entrees - sorties;
    mois.add(MoisProjete(m, entrees, sorties, tresorerie));
  }
  return Projection(mois: mois, depart: livre.tresorerie, base: base, revenuMensuel: revenu, depenseMensuelle: depense);
}

int _part(int montant, int pointsDeBase) => (montant * pointsDeBase / 10000).round();
