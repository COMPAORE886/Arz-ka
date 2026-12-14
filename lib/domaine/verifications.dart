/// Ce qu'Arzèka refuse d'enregistrer, et la phrase qui l'explique.
library;

import 'calculs.dart';
import 'engagements.dart';
import 'format.dart';
import 'modeles.dart';
import 'nom.dart';
import 'regles.dart';

/// Une action refusée pour une raison que l'on peut dire à l'écran.
class Refus implements Exception {
  const Refus(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Le premier jour qu'Arzèka connaît : avant lui, les soldes de départ ont déjà tout compté.
DateTime? premierJour(Donnees d) => d.cycles.isEmpty ? null : d.cycles.map((c) => jour(c.debut)).reduce((a, b) => a.isBefore(b) ? a : b);

/// Lève un [Refus] si l'opération fausserait les comptes. [avant] est sa version précédente, quand on la modifie.
void verifierOperation(Donnees d, Operation o, DateTime maintenant, {Operation? avant}) {
  final livre = Livre.de(d);
  if (o.montant <= 0) throw const Refus('Le montant doit être plus grand que zéro.');
  if (!livre.comptes.containsKey(o.compteId)) throw const Refus('Ce compte n’existe plus.');
  if (!o.date.isBefore(plusJours(maintenant, 1))) {
    throw const Refus('Cette date n’est pas encore arrivée. Note-la plutôt dans «\u00A0Ce qui arrive\u00A0».');
  }
  final debut = premierJour(d);
  if (debut != null && o.date.isBefore(debut)) {
    throw Refus('$nomApp connaît ton argent depuis le ${dateAvecAnnee(debut)}\u00A0: avant, tout est déjà compté dans tes soldes de départ.');
  }
  if (o.type == TypeOperation.transfert && (o.versCompteId == null || o.versCompteId == o.compteId)) {
    throw const Refus('Choisis deux comptes différents.');
  }
  if (o.parts.isNotEmpty && o.parts.values.fold<int>(0, (a, b) => a + b) != o.montant) {
    throw const Refus('Les parts doivent faire exactement le montant de la dépense.');
  }
  if (o.sousPointId case final point?) {
    if (o.parts.isNotEmpty || livre.sousPoints[point]?.calebasseId != o.calebasseId) throw const Refus('Ce sous-point n’est pas dans cette calebasse.');
  }
  if (o.origineId case final origine?) {
    final depense = d.operations.where((x) => x.id == origine).firstOrNull;
    final deja = (livre.rembourseParOperation[origine] ?? 0) - (avant?.montant ?? 0);
    if (depense != null && deja + o.montant > depense.montant) {
      throw Refus('Cette dépense était de ${fcfa(depense.montant)}\u00A0: il ne reste que ${fcfa(depense.montant - deja)} à rembourser.');
    }
  }
  if (o.type == TypeOperation.dette) {
    final dette = d.dettes.where((x) => x.id == o.detteId).firstOrNull;
    if (dette == null) throw const Refus('Cette dette n’existe plus.');
    final rend = (dette.sens == SensDette.onMeDoit) == o.entrant;
    final deja = avant == null || !rend ? 0 : principalDe(avant);
    final reste = SuiviDette(dette, livre).reste + deja;
    if (rend && principalDe(o) > reste) throw Refus('Il ne reste que ${fcfa(reste)} à rendre, hors intérêts.');
  }
}
