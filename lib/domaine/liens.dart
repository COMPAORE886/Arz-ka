/// Les fils entre les choses de Boucle : une calebasse et ses échéances, une dette et ses paiements, une note et ce qu'elle cite.
library;

import 'calculs.dart';
import 'engagements.dart';
import 'format.dart';
import 'modeles.dart';
import 'recherche.dart';

/// Le nom d'une chose liée ; null si elle n'existe plus.
String? nomDuLien(Donnees d, Lien l) {
  T? chercher<T>(List<T> liste, String Function(T) id) => liste.where((x) => id(x) == l.id).firstOrNull;
  switch (l.cible) {
    case CibleLien.calebasse:
      return chercher(d.calebasses, (x) => x.id)?.nom;
    case CibleLien.compte:
      return chercher(d.comptes, (x) => x.id)?.nom;
    case CibleLien.objectif:
      return chercher(d.objectifs, (x) => x.id)?.nom;
    case CibleLien.tontine:
      return chercher(d.tontines, (x) => x.id)?.nom;
    case CibleLien.echeance:
      return chercher(d.echeances, (x) => x.id)?.libelle;
    case CibleLien.dette:
      final x = chercher(d.dettes, (x) => x.id);
      return x == null ? null : (x.sens == SensDette.jeDois ? 'Dette\u00A0: ${x.avec}' : '${x.avec} te doit');
    case CibleLien.fiche:
      final x = chercher(d.fiches, (x) => x.id);
      return x == null ? null : 'Paie de ${moisEtAnnee(x.mois)}';
    case CibleLien.operation:
      final o = chercher(d.operations, (x) => x.id);
      if (o == null) return null;
      final nom = o.note.isNotEmpty ? o.note : d.calebasses.where((c) => c.id == o.calebasseId).firstOrNull?.nom ?? o.type.libelle;
      return '$nom, ${jourEtMois(o.date)}';
  }
}

/// Les notes qui citent cette chose, la plus récente d'abord. Une opération retrouve aussi la note qui l'annonçait.
List<NoteFinanciere> notesLiees(Donnees d, Lien l) => [
      for (final n in d.notes)
        if (n.liens.contains(l) || (l.cible == CibleLien.operation && n.operationId == l.id)) n,
    ]..sort((a, b) => b.date.compareTo(a.date));

/// Ce à quoi cette chose est reliée, dans un sens comme dans l'autre. Deux choses citées par la même note le sont aussi.
List<Lien> relations(Donnees d, Lien l) {
  final trouves = <Lien>{};
  void relier(Lien a, CibleLien cible, String? id) {
    if (id == null) return;
    final b = Lien(cible, id);
    if (a == l) trouves.add(b);
    if (b == l) trouves.add(a);
  }

  for (final e in d.echeances.where((e) => e.active || l == Lien(CibleLien.echeance, e.id))) {
    relier(Lien(CibleLien.echeance, e.id), CibleLien.calebasse, e.calebasseId);
    relier(Lien(CibleLien.echeance, e.id), CibleLien.compte, e.compteId);
  }
  for (final x in d.dettes.where((x) => !x.close || l == Lien(CibleLien.dette, x.id))) {
    relier(Lien(CibleLien.dette, x.id), CibleLien.calebasse, x.calebasseId);
  }
  for (final t in d.tontines.where((t) => !t.close || l == Lien(CibleLien.tontine, t.id))) {
    relier(Lien(CibleLien.tontine, t.id), CibleLien.calebasse, t.calebasseId);
  }
  // Une calebasse ou un compte a déjà la liste de ses opérations : ne pas la redoubler ici.
  if (l.cible == CibleLien.operation) {
    for (final o in d.operations) {
      if (o.origineId == l.id) trouves.add(Lien(CibleLien.operation, o.id));
      if (o.id != l.id) continue;
      final moi = Lien(CibleLien.operation, o.id);
      relier(moi, CibleLien.calebasse, o.calebasseId);
      for (final id in o.parts.keys) {
        relier(moi, CibleLien.calebasse, id);
      }
      relier(moi, CibleLien.dette, o.detteId);
      relier(moi, CibleLien.tontine, o.tontineId);
      relier(moi, CibleLien.echeance, o.echeanceId);
      relier(moi, CibleLien.fiche, o.ficheId);
      relier(moi, CibleLien.operation, o.origineId);
    }
  } else if (l.cible != CibleLien.calebasse && l.cible != CibleLien.compte) {
    var vues = 0;
    for (final o in d.operations) {
      final sienne = switch (l.cible) {
        CibleLien.dette => o.detteId,
        CibleLien.tontine => o.tontineId,
        CibleLien.echeance => o.echeanceId,
        CibleLien.fiche => o.ficheId,
        _ => null,
      };
      if (sienne != l.id) continue;
      trouves.add(Lien(CibleLien.operation, o.id));
      if (++vues == 3) break;
    }
  }
  for (final n in notesLiees(d, l)) {
    trouves.addAll(n.liens);
  }
  return [for (final x in trouves) if (x != l && nomDuLien(d, x) != null) x]..sort((a, b) => a.cible.index.compareTo(b.cible.index));
}

/// Ce qu'on est en train de noter était-il déjà attendu ? Même sens, dix jours d'écart au plus, un montant voisin,
/// et la même calebasse ou le même mot. Le plus proche en date l'emporte. Boucle pose la question, il ne décide pas.
Attendu? rapprocher(Donnees d, DateTime maintenant, {required int montant, required bool entrant, required DateTime date, String? calebasseId, String texte = ''}) {
  if (montant <= 0) return null;
  final mots = plat(texte).split(RegExp(r'[^a-z0-9]+')).where((m) => m.length >= 3).toSet();
  Attendu? meilleur;
  for (final a in attendus(d, maintenant, plusJours(maintenant, 10))) {
    if (a.entrant != entrant || ecartJours(a.date, date).abs() > 10) continue;
    if (a.origine != OrigineAttendu.echeance && a.origine != OrigineAttendu.note) continue;
    // Une note reliée à une dette ou à une tontine doit passer par sa confirmation : elle fait bouger cette dette.
    if (a.origine == OrigineAttendu.note) {
      final n = d.notes.firstWhere((x) => x.id == a.id);
      if (n.idDe(CibleLien.dette) != null || n.idDe(CibleLien.tontine) != null) continue;
    }
    if ((a.montant - montant).abs() * 5 > a.montant) continue;
    final memeMot = plat(a.libelle).split(RegExp(r'[^a-z0-9]+')).any(mots.contains);
    final memeCalebasse = !entrant && calebasseId != null && a.calebasseId == calebasseId;
    if (!memeMot && !memeCalebasse) continue;
    if (meilleur == null || ecartJours(a.date, date).abs() < ecartJours(meilleur.date, date).abs()) meilleur = a;
  }
  return meilleur;
}
