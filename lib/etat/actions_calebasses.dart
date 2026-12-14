part of 'etat_app.dart';

/// Les calebasses et leurs sous-points : les créer, les remplir, les ranger.
extension ActionsCalebasses on EtatApp {
  List<SousPoint> sousPointsDe(String? calebasseId) => livre.sousPointsDe(calebasseId);

  /// Déplace de l'argent d'une calebasse à une autre pour le mois en cours (null : l'argent non réparti).
  Future<void> deplacer({String? de, required String vers, required int montant}) async {
    final cycle = cycleEnCours(_donnees, maintenant);
    if (cycle == null || montant <= 0) return;
    final repartition = Map<String, int>.of(cycle.repartition);
    if (de != null) {
      if ((repartition[de] ?? 0) < montant) throw const Refus('Cette calebasse n’a pas reçu autant ce mois-ci.');
      repartition[de] = repartition[de]! - montant;
    }
    repartition[vers] = (repartition[vers] ?? 0) + montant;
    await _changer(_avecRepartition(_donnees, cycle, repartition));
  }

  Future<void> repartirLeMois(Map<String, int> repartition) async {
    final cycle = cycleEnCours(_donnees, maintenant);
    if (cycle != null) await _changer(_avecRepartition(_donnees, cycle, repartition));
  }

  Donnees _avecRepartition(Donnees d, Cycle cycle, Map<String, int> repartition) =>
      d.copyWith(cycles: [for (final c in d.cycles) c.id == cycle.id ? c.copyWith(repartition: repartition) : c]);

  /// Enregistre la calebasse. [sousPoints], s'il est donné, devient la liste de ses sous-points en service : celui qui
  /// n'y est plus se range s'il a servi, et disparaît sinon. [ceMois] est ce qu'elle contient pour le mois en cours.
  Future<void> enregistrerCalebasse(Calebasse c, {List<SousPoint>? sousPoints, int? ceMois}) {
    var d = _donnees.copyWith(calebasses: EtatApp._avec(_donnees.calebasses, c, (x) => x.id));
    if (sousPoints != null) {
      if (sousPoints.any((x) => x.calebasseId != c.id || x.nom.trim().isEmpty)) throw const Refus('Donne un nom à chaque sous-point.');
      final gardes = {for (final x in sousPoints) x.id: x};
      final servis = {for (final o in d.operations) ?o.sousPointId};
      d = d.copyWith(sousPoints: [
        for (final x in d.sousPoints)
          if (x.calebasseId != c.id)
            x
          else if (gardes.remove(x.id) case final garde?)
            garde
          else if (servis.contains(x.id))
            x.copyWith(archive: true),
        ...gardes.values,
      ]);
    }
    final cycle = ceMois == null ? null : cycleEnCours(d, maintenant);
    if (cycle != null) d = _avecRepartition(d, cycle, {...cycle.repartition, c.id: ceMois!});
    return _changer(d);
  }

  /// Une calebasse qui a servi se range sans disparaître : les anciennes dépenses gardent son nom.
  /// Ce qu'elle contenait encore ce mois-ci redevient de l'argent à répartir.
  Future<void> retirerCalebasse(String id) async {
    final d = _donnees;
    final servi = d.operations.any((o) => o.calebasseId == id || o.parts.containsKey(id)) ||
        d.echeances.any((e) => e.calebasseId == id) ||
        d.dettes.any((x) => x.calebasseId == id) ||
        d.tontines.any((t) => t.calebasseId == id);
    final etat = bilan?.calebasses.where((e) => e.calebasse.id == id).firstOrNull;
    final enCours = cycleEnCours(d, maintenant);
    final cycles = [
      for (final c in d.cycles)
        if (!c.repartition.containsKey(id))
          c
        else if (!servi)
          c.copyWith(repartition: Map.of(c.repartition)..remove(id))
        else if (c.id == enCours?.id && etat != null)
          c.copyWith(repartition: {...c.repartition, id: etat.depense.clamp(0, math.max(0, etat.prevu))})
        else
          c,
    ];
    await _changer(d.copyWith(
      cycles: cycles,
      calebasses: servi
          ? [for (final c in d.calebasses) c.id == id ? c.copyWith(archivee: true) : c]
          : [for (final c in d.calebasses) if (c.id != id) c],
      sousPoints: servi ? null : [for (final x in d.sousPoints) if (x.calebasseId != id) x],
    ));
  }

  Future<void> ressortirCalebasse(String id) => enregistrerCalebasse(calebasse(id)!.copyWith(archivee: false));
}
