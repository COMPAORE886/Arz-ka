/// Dettes, créances, tontines et objectifs : où l'on en est, et ce qui vient.
library;

import 'dart:math' as math;

import 'dates.dart';
import 'modeles.dart';
import 'paie.dart';
import 'regles.dart';

/// Au-delà, une échéance oubliée n'est plus rappelée.
const joursDeRetard = 45;

/// Une ligne de l'échéancier d'un prêt.
class LigneEcheancier {
  const LigneEcheancier(this.date, this.montant, this.interets, this.resteApres);
  final DateTime date;
  final int montant;
  final int interets;
  final int resteApres;
  int get principal => montant - interets;
}

/// Intérêts d'un mois sur un capital restant dû, arrondis au franc le plus proche (taux annuel ÷ 12).
int interetsDuMois(int capital, int tauxAnnuel) => (capital * tauxAnnuel + 60000) ~/ 120000;

/// Échéancier à mensualités constantes. La dernière est ajustée pour finir à zéro.
/// Vide si la mensualité ne couvre pas les intérêts : le prêt ne se rembourserait jamais.
List<LigneEcheancier> echeancier({required int capital, required int tauxAnnuel, required int mensualite, required DateTime premiere}) {
  final lignes = <LigneEcheancier>[];
  var reste = capital;
  for (var i = 0; reste > 0; i++) {
    final interets = interetsDuMois(reste, tauxAnnuel);
    if (mensualite <= interets || i >= 600) return const [];
    final montant = math.min(mensualite, reste + interets);
    reste -= montant - interets;
    lignes.add(LigneEcheancier(plusMois(premiere, i), montant, interets, reste));
  }
  return lignes;
}

/// La plus petite mensualité entière qui rembourse [capital] en [mois] échéances (recherche par moitiés, en entiers).
int mensualitePour({required int capital, required int tauxAnnuel, required int mois}) {
  if (capital <= 0 || mois <= 0) return 0;
  bool suffit(int m) {
    var reste = capital;
    for (var i = 0; i < mois && reste > 0; i++) {
      final interets = interetsDuMois(reste, tauxAnnuel);
      if (m <= interets) return false;
      reste -= math.min(m, reste + interets) - interets;
    }
    return reste <= 0;
  }

  var bas = capital ~/ mois, haut = capital + interetsDuMois(capital, tauxAnnuel) + 1;
  while (bas < haut) {
    final milieu = (bas + haut) ~/ 2;
    if (suffit(milieu)) {
      haut = milieu;
    } else {
      bas = milieu + 1;
    }
  }
  return haut;
}

class SuiviDette {
  SuiviDette(this.dette, this._livre)
      : rendu = _livre.principalParDette[dette.id] ?? 0,
        interets = _livre.interetsParDette[dette.id] ?? 0;

  final Dette dette;
  final Livre _livre;
  final int rendu;
  final int interets;

  int get reste => dette.close ? 0 : math.max(0, dette.capital - rendu);
  double get avancement => dette.capital <= 0 ? 1 : (rendu / dette.capital).clamp(0.0, 1.0);
  bool get finie => dette.close || reste == 0;

  /// Les échéances qui restent. La première est la plus ancienne pas encore payée, retard compris.
  List<LigneEcheancier> aVenir(DateTime aujourdhui) {
    final m = dette.mensualite, p = dette.premiereEcheance;
    if (m == null || m <= 0 || p == null || finie) return const [];
    final tropVieux = plusJours(aujourdhui, -joursDeRetard);
    var i = 0;
    while (plusMois(p, i).isBefore(tropVieux) || _livre.echeancesFaites.contains(cleEcheance(dette.id, plusMois(p, i)))) {
      i++;
    }
    return [
      for (final l in echeancier(capital: reste, tauxAnnuel: dette.tauxAnnuel, mensualite: m, premiere: p))
        LigneEcheancier(plusMois(l.date, i), l.montant, l.interets, l.resteApres),
    ];
  }

  /// Les intérêts du prochain versement, proposés à la saisie.
  int get interetsProposes => interetsDuMois(reste, dette.tauxAnnuel);
}

class SuiviTontine {
  SuiviTontine(this.tontine, this._livre)
      : cotise = tontine.dejaMis + (_livre.cotiseParTontine[tontine.id] ?? 0),
        recu = tontine.dejaRecu + (_livre.recuParTontine[tontine.id] ?? 0);

  final Tontine tontine;
  final Livre _livre;
  final int cotise;
  final int recu;

  /// Cotisé moins reçu. Positif : le groupe me doit. Négatif : j'ai eu mon tour, je dois encore cotiser.
  int get position => tontine.close ? 0 : cotise - recu;
  DateTime date(int tour) => dateDuTour(tontine.debut, tontine.rythme, tour - 1);
  DateTime get monTour => date(tontine.monTour);
  DateTime get dernierTour => date(tontine.parts);

  /// Le tour en cours ou à venir, de 1 à parts ; parts + 1 quand tout est passé.
  int tourEnCours(DateTime aujourdhui) {
    for (var t = 1; t <= tontine.parts; t++) {
      if (!date(t).isBefore(jour(aujourdhui))) return t;
    }
    return tontine.parts + 1;
  }

  /// Les tours payés avant Boucle comptent comme faits, dans l'ordre.
  bool cotisationFaite(int tour) => tour * tontine.cotisation <= tontine.dejaMis || _livre.echeancesFaites.contains(cleEcheance(tontine.id, date(tour)));
  bool get aRecu => recu > 0;
}

class SuiviObjectif {
  SuiviObjectif(this.objectif, Livre livre)
      : alloue = livre.alloueParObjectif[objectif.id] ?? 0,
        _allocations = [for (final a in livre.donnees.allocations) if (a.objectifId == objectif.id) a];

  final Objectif objectif;
  final int alloue;
  final List<Allocation> _allocations;

  int get reste => math.max(0, objectif.cible - alloue);
  double get avancement => objectif.cible <= 0 ? 0 : (alloue / objectif.cible).clamp(0.0, 1.0);
  bool get atteint => alloue >= objectif.cible;

  /// L'effort mensuel pour tenir la date visée, arrondi au franc supérieur ; null sans date.
  int? effortMensuel(DateTime aujourdhui) {
    final pour = objectif.pour;
    if (pour == null || atteint) return null;
    final mois = math.max(1, (pour.year - aujourdhui.year) * 12 + pour.month - aujourdhui.month);
    return (reste + mois - 1) ~/ mois;
  }

  /// Ce qui a été mis de côté chaque mois, en moyenne, sur les 90 derniers jours ; null si rien à mesurer.
  int? rythme(DateTime aujourdhui) {
    final age = math.min(90, ecartJours(objectif.creeLe, aujourdhui));
    if (age < 14) return null;
    final debut = plusJours(aujourdhui, -age);
    final total = _allocations.where((a) => !a.date.isBefore(debut)).fold(0, (s, a) => s + a.montant);
    return total <= 0 ? null : total * 30 ~/ age;
  }

  /// Le nombre de mois pour y arriver à ce rythme ; null si le rythme est inconnu.
  int? moisRestants(DateTime aujourdhui) {
    final r = rythme(aujourdhui);
    return r == null || r <= 0 ? null : (reste + r - 1) ~/ r;
  }
}

enum OrigineAttendu { echeance, dette, tontine, cagnotte, salaire, note }

/// Un mouvement attendu, qui n'a encore touché à rien.
class Attendu {
  const Attendu({required this.origine, required this.id, required this.libelle, required this.date, required this.montant, required this.entrant, this.calebasseId});

  final OrigineAttendu origine;
  final String id;
  final String libelle;
  final DateTime date;
  final int montant;
  final bool entrant;
  final String? calebasseId;

  /// La chose de Boucle d'où vient cette attente ; null pour une note, qui a son propre écran.
  Lien? get lien => switch (origine) {
        OrigineAttendu.echeance => Lien(CibleLien.echeance, id),
        OrigineAttendu.dette => Lien(CibleLien.dette, id),
        OrigineAttendu.tontine || OrigineAttendu.cagnotte => Lien(CibleLien.tontine, id),
        OrigineAttendu.salaire => Lien(CibleLien.fiche, id),
        OrigineAttendu.note => null,
      };

  bool enRetard(DateTime aujourdhui) => date.isBefore(jour(aujourdhui));
}

/// Tout ce qui est attendu jusqu'à [fin], retards compris.
List<Attendu> attendus(Donnees d, DateTime maintenant, DateTime fin) {
  final livre = Livre.de(d);
  final aujourdhui = jour(maintenant);
  final depuis = plusJours(aujourdhui, -joursDeRetard);
  bool fait(String id, DateTime date) => livre.echeancesFaites.contains(cleEcheance(id, date));
  final liste = <Attendu>[];

  for (final e in d.echeances.where((e) => e.active)) {
    for (final date in datesDuRythme(e.debut, e.rythme, depuis, fin, fin: e.fin)) {
      if (fait(e.id, date) || e.ignorees.any((i) => jour(i) == date)) continue;
      liste.add(Attendu(origine: OrigineAttendu.echeance, id: e.id, libelle: e.libelle, date: date, montant: e.montant, entrant: e.revenu, calebasseId: e.calebasseId));
    }
  }
  for (final x in d.dettes) {
    final suivi = SuiviDette(x, livre);
    for (final l in suivi.aVenir(aujourdhui)) {
      if (l.date.isAfter(fin)) break;
      liste.add(Attendu(
        origine: OrigineAttendu.dette,
        id: x.id,
        libelle: x.sens == SensDette.jeDois ? 'Rembourser ${x.avec}' : '${x.avec} te rembourse',
        date: l.date,
        montant: l.montant,
        entrant: x.sens == SensDette.onMeDoit,
        calebasseId: x.calebasseId,
      ));
    }
  }
  for (final t in d.tontines.where((t) => !t.close)) {
    final suivi = SuiviTontine(t, livre);
    for (var tour = 1; tour <= t.parts; tour++) {
      final date = suivi.date(tour);
      if (date.isAfter(fin)) break;
      if (date.isBefore(depuis)) continue;
      if (!suivi.cotisationFaite(tour)) {
        liste.add(Attendu(origine: OrigineAttendu.tontine, id: t.id, libelle: t.nom, date: date, montant: t.cotisation, entrant: false, calebasseId: t.calebasseId));
      }
      if (tour == t.monTour && !suivi.aRecu) {
        liste.add(Attendu(origine: OrigineAttendu.cagnotte, id: t.id, libelle: 'Ton tour\u00A0: ${t.nom}', date: date, montant: t.cagnotte, entrant: true));
      }
    }
  }
  for (final f in d.fiches) {
    final suivi = SuiviFiche(f, livre);
    if (suivi.reste <= 0 || f.prevueLe.isAfter(fin)) continue;
    liste.add(Attendu(origine: OrigineAttendu.salaire, id: f.id, libelle: 'Salaire, ${f.employeur}', date: jour(f.prevueLe), montant: suivi.reste, entrant: true));
  }
  for (final n in d.notes) {
    if (!n.prevoit || livre.reglee(n) || n.date.isAfter(fin) || n.date.isBefore(depuis)) continue;
    liste.add(Attendu(
      origine: OrigineAttendu.note,
      id: n.id,
      libelle: n.texte,
      date: jour(n.date),
      montant: n.montant!,
      entrant: n.genre == GenreNote.rentree,
      calebasseId: n.idDe(CibleLien.calebasse),
    ));
  }
  return liste..sort((a, b) => a.date.compareTo(b.date));
}

/// Ce que l'on possède moins ce que l'on doit.
class Patrimoine {
  Patrimoine(Donnees d) : this._(d, Livre.de(d));
  Patrimoine._(Donnees d, Livre livre)
      : comptes = livre.tresorerie,
        onMeDoit = _somme(d, livre, SensDette.onMeDoit),
        jeDois = _somme(d, livre, SensDette.jeDois),
        tontines = d.tontines.fold(0, (s, t) => s + SuiviTontine(t, livre).position);

  static int _somme(Donnees d, Livre livre, SensDette sens) =>
      d.dettes.where((x) => x.sens == sens).fold(0, (s, x) => s + SuiviDette(x, livre).reste);

  final int comptes;
  final int onMeDoit;
  final int jeDois;
  final int tontines;
  int get net => comptes + onMeDoit + tontines - jeDois;
}
