/// Lit les données de Boucle 1.0 (un seul salaire par mois, pas de comptes) et les traduit dans le modèle actuel.
library;

import 'calculs.dart';
import 'modeles.dart';

const compteParDefaut = 'argent';
const compteEpargneParDefaut = 'epargne-compte';

/// [j] est le JSON écrit par la version 1. Rien n'est perdu : chaque opération garde son identifiant et sa date.
Donnees donneesDepuisV1(Map<String, Object?> j) {
  Map<String, Object?> objet(Object? v) => (v as Map).cast<String, Object?>();
  final ancien = objet(j['reglages']);
  final reglages = Reglages(
    salaireHabituel: ancien['salaire'] as int,
    jourDePaie: ancien['jour'] as int,
    prenom: (ancien['prenom'] as String?) ?? '',
    theme: ChoixTheme.values.byName((ancien['theme'] as String?) ?? 'systeme'),
  );
  final calebasses = [for (final c in j['calebasses'] as List) Calebasse.depuisJson(objet(c))];
  final connues = {for (final c in calebasses) c.id};
  final epargne = {for (final c in calebasses) if (c.genre == Genre.epargne) c.id};

  // La version 1 effaçait une calebasse retirée : ses dépenses pointaient vers un nom disparu. On lui en rend un.
  final anciennes = [for (final o in j['operations'] as List) objet(o)];
  for (final o in anciennes) {
    final id = o['calebasse'] as String?;
    if (id == null || !connues.add(id)) continue;
    calebasses.add(Calebasse(id: id, nom: 'Calebasse retirée', icone: 'cauri', genre: Genre.quotidien, prevu: 0, ordre: calebasses.length, archivee: true));
  }

  final cycles = [for (final c in j['cycles'] as List) objet(c)]..sort((a, b) => (a['debut'] as String).compareTo(b['debut'] as String));
  final ouverture = DateTime.parse(cycles.first['debut'] as String);
  final depart = cycles.first['depart'] == true;

  final operations = <Operation>[
    for (final o in anciennes)
      _operation(o, versEpargne: epargne.contains(o['calebasse'])),
    for (final c in cycles)
      if (c['depart'] != true && (c['salaire'] as int) > 0)
        Operation(
          id: 'paie-${c['id']}',
          type: TypeOperation.salaire,
          montant: c['salaire'] as int,
          date: DateTime.parse(c['debut'] as String),
          compteId: compteParDefaut,
          note: 'Salaire',
        ),
  ]..sort((a, b) => b.date.compareTo(a.date));

  final donnees = Donnees(
    reglages: reglages,
    comptes: [
      Compte(
        id: compteParDefaut,
        nom: 'Mon argent',
        type: TypeCompte.especes,
        soldeInitial: depart ? cycles.first['salaire'] as int : 0,
        ouvertLe: ouverture,
      ),
      if (operations.any((o) => o.type == TypeOperation.transfert))
        Compte(id: compteEpargneParDefaut, nom: 'Mon épargne', type: TypeCompte.epargne, ouvertLe: ouverture, ordre: 1),
    ],
    calebasses: calebasses,
    operations: operations,
    cycles: [
      for (final c in cycles)
        Cycle(
          id: c['id'] as String,
          debut: DateTime.parse(c['debut'] as String),
          apport: c['depart'] == true ? c['salaire'] as int : 0,
          depart: c['depart'] == true,
          // Une calebasse disparue ne peut plus recevoir d'argent : sa part redevient non répartie.
          repartition: {for (final e in francsParCle(c['repartition']).entries) if (connues.contains(e.key)) e.key: e.value},
        ),
    ],
  );
  return donnees.copyWith(cycles: reporterLesRestes(donnees));
}

Operation _operation(Map<String, Object?> o, {required bool versEpargne}) {
  final depense = o['type'] == 'depense';
  return Operation(
    id: o['id'] as String,
    // Remplir la calebasse « Épargne » était noté comme une dépense : c'est un transfert vers l'épargne.
    type: !depense ? TypeOperation.revenu : (versEpargne ? TypeOperation.transfert : TypeOperation.depense),
    montant: o['montant'] as int,
    date: DateTime.parse(o['date'] as String),
    compteId: compteParDefaut,
    versCompteId: depense && versEpargne ? compteEpargneParDefaut : null,
    calebasseId: o['calebasse'] as String?,
    note: (o['note'] as String?) ?? '',
  );
}
