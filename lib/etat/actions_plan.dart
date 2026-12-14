part of 'etat_app.dart';

/// Ce qui se prépare : fiches de paie, échéances, objectifs, dettes, tontines, scénarios.
extension ActionsPlan on EtatApp {
  // ————— Fiches de paie —————

  Future<void> enregistrerFiche(Fiche f) => _changer(_donnees.copyWith(fiches: EtatApp._avec(_donnees.fiches, f, (x) => x.id)));

  Future<void> supprimerFiche(String id) {
    if (_donnees.operations.any((o) => o.ficheId == id)) {
      throw const Refus('Un salaire a déjà été reçu pour cette fiche. Efface d’abord ce salaire dans tes opérations.');
    }
    return _changer(_donnees.copyWith(
      fiches: [for (final f in _donnees.fiches) if (f.id != id) f],
      pieces: [for (final p in _donnees.pieces) if (p.ficheId != id) p],
    ));
  }

  /// Le modèle sert aux fiches à venir. Celles qui existent gardent leurs lignes.
  Future<void> enregistrerModele(ModelePaie m) =>
      _changer(_avecFichesSuivantes(_donnees.copyWith(modeles: EtatApp._avec(_donnees.modeles, m, (x) => x.id))));

  /// Prépare la fiche de la prochaine paie de chaque employeur actif, si elle manque.
  Donnees _avecFichesSuivantes(Donnees d) {
    final prochaine = calculerBilan(d, maintenant)?.prochainePaie;
    if (prochaine == null) return d;
    final nouvelles = [
      for (final m in d.modeles)
        if (m.actif && !d.fiches.any((f) => f.modeleId == m.id && !jour(f.prevueLe).isBefore(prochaine)))
          ficheDuMois(m, id: _id('f'), mois: prochaine, prevueLe: prochaine),
    ];
    return nouvelles.isEmpty ? d : d.copyWith(fiches: [...d.fiches, ...nouvelles]);
  }

  // ————— Échéances —————

  Future<void> enregistrerEcheance(Echeance e) => _changer(_donnees.copyWith(echeances: EtatApp._avec(_donnees.echeances, e, (x) => x.id)));

  /// Une échéance déjà confirmée une fois s'arrête, sans disparaître de l'histoire.
  Future<void> supprimerEcheance(String id) {
    final servi = _donnees.operations.any((o) => o.echeanceId == id);
    return _changer(_donnees.copyWith(echeances: [
      for (final e in _donnees.echeances)
        if (e.id != id) e else if (servi) e.copyWith(active: false),
    ]));
  }

  /// L'attendu est arrivé : il devient une vraie opération, une seule fois pour cette date.
  Future<void> confirmer(Attendu a, {int? montant, String? compteId, int? interets}) async {
    final somme = montant ?? a.montant;
    final e = _donnees.echeances.where((x) => x.id == a.id).firstOrNull;
    final n = a.origine == OrigineAttendu.note ? _donnees.notes.firstWhere((x) => x.id == a.id) : null;
    // Une note reliée à une dette ou à une tontine fait bouger cette dette ou cette tontine, pas une dépense ordinaire.
    final dette = _donnees.dettes
        .where((x) => n == null ? x.id == a.id : x.id == n.idDe(CibleLien.dette) && !x.close && (x.sens == SensDette.onMeDoit) == a.entrant)
        .firstOrNull;
    final tontine = _donnees.tontines.where((x) => n == null ? x.id == a.id : dette == null && x.id == n.idDe(CibleLien.tontine) && !x.close).firstOrNull;
    final propose = e?.compteId != null && !(compte(e!.compteId)?.archive ?? true) ? e.compteId! : compteHabituel;
    if (a.origine == OrigineAttendu.salaire) return encaisserSalaire(montant: somme, compteId: compteId, ficheId: a.id);
    final o = Operation(
      id: _id('o'),
      type: switch (a.origine) {
        OrigineAttendu.dette => TypeOperation.dette,
        OrigineAttendu.tontine || OrigineAttendu.cagnotte => TypeOperation.tontine,
        OrigineAttendu.note when dette != null => TypeOperation.dette,
        OrigineAttendu.note when tontine != null => TypeOperation.tontine,
        _ => a.entrant ? TypeOperation.revenu : TypeOperation.depense,
      },
      montant: somme,
      date: maintenant,
      compteId: compteId ?? propose,
      entrant: a.entrant,
      interets: dette == null ? 0 : math.min(somme, interets ?? SuiviDette(dette, livre).interetsProposes),
      calebasseId: a.entrant ? null : (a.calebasseId ?? dette?.calebasseId ?? tontine?.calebasseId),
      sousPointId: a.entrant ? null : sousPointDevine(_donnees, a.calebasseId, a.libelle)?.id,
      note: a.libelle,
      echeanceId: e?.id,
      detteId: dette?.id,
      tontineId: tontine?.id,
      // La cagnotte tombe le même jour qu'une cotisation : seule la cotisation porte la date du tour.
      // Une note garde elle-même la trace de son opération.
      echeanceDate: a.origine == OrigineAttendu.cagnotte || a.origine == OrigineAttendu.note ? null : a.date,
    );
    if (n == null) {
      await enregistrerOperation(o);
      return;
    }
    verifierOperation(_donnees, o, maintenant);
    final (d, mise) = _versEpargne(_donnees, o);
    await _changer(_avecOperations(d.copyWith(notes: EtatApp._avec(d.notes, n.copyWith(operationId: () => mise.id), (x) => x.id)), [mise]));
  }

  Future<void> sauter(Attendu a) {
    final e = _donnees.echeances.firstWhere((x) => x.id == a.id);
    return enregistrerEcheance(e.copyWith(ignorees: [...e.ignorees, a.date]));
  }

  // ————— Objectifs —————

  Future<void> enregistrerObjectif(Objectif o) => _changer(_donnees.copyWith(objectifs: EtatApp._avec(_donnees.objectifs, o, (x) => x.id)));

  Future<void> supprimerObjectif(String id) => _changer(_donnees.copyWith(
        objectifs: [for (final o in _donnees.objectifs) if (o.id != id) o],
        allocations: [for (final a in _donnees.allocations) if (a.objectifId != id) a],
      ));

  /// Réserve [montant] pour un objectif (négatif : on en reprend). L'argent ne change pas de compte.
  Future<void> reserver(String objectifId, int montant) {
    final deja = livre.alloueParObjectif[objectifId] ?? 0;
    if (montant < 0 && deja + montant < 0) throw const Refus('Tu ne peux pas reprendre plus que ce que tu as réservé.');
    final libre = livre.tresorerie - livre.alloue;
    if (montant > 0 && montant > libre) {
      throw const Refus('Tu n’as pas autant d’argent libre\u00A0: le reste est déjà réservé à tes objectifs.');
    }
    return _changer(_donnees.copyWith(allocations: [
      ..._donnees.allocations,
      Allocation(id: _id('a'), objectifId: objectifId, montant: montant, date: maintenant),
    ]));
  }

  // ————— Dettes et créances —————

  /// [compteId] : l'argent bouge maintenant, sur ce compte ; null s'il avait déjà bougé avant Arzèka.
  Future<void> ajouterDette(Dette x, {String? compteId}) {
    final avec = _donnees.copyWith(dettes: [..._donnees.dettes, x]);
    if (compteId == null) return _changer(avec);
    final recu = x.sens == SensDette.jeDois;
    return _changer(_avecOperations(avec, [
      Operation(
        id: _id('o'),
        type: TypeOperation.dette,
        montant: x.capital,
        date: maintenant,
        compteId: compteId,
        entrant: recu,
        detteId: x.id,
        calebasseId: recu ? null : x.calebasseId,
        note: recu ? 'Emprunt à ${x.avec}' : 'Prêt à ${x.avec}',
      ),
    ]));
  }

  Future<void> modifierDette(Dette x) => _changer(_donnees.copyWith(dettes: EtatApp._avec(_donnees.dettes, x, (y) => y.id)));

  Future<void> rembourser(Dette x, {required int montant, int interets = 0, String? compteId}) => enregistrerOperation(Operation(
        id: _id('o'),
        type: TypeOperation.dette,
        montant: montant,
        interets: interets,
        date: maintenant,
        compteId: compteId ?? compteHabituel,
        entrant: x.sens == SensDette.onMeDoit,
        detteId: x.id,
        calebasseId: x.sens == SensDette.jeDois ? x.calebasseId : null,
        note: x.sens == SensDette.jeDois ? 'Remboursement à ${x.avec}' : '${x.avec} a remboursé',
      ));

  Future<void> supprimerDette(String id) {
    if (_donnees.operations.any((o) => o.detteId == id)) {
      throw const Refus('De l’argent a déjà bougé pour cette dette. Tu peux la clore\u00A0: elle restera dans l’histoire.');
    }
    return _changer(_donnees.copyWith(dettes: [for (final x in _donnees.dettes) if (x.id != id) x]));
  }

  // ————— Tontines —————

  Future<void> enregistrerTontine(Tontine t) => _changer(_donnees.copyWith(tontines: EtatApp._avec(_donnees.tontines, t, (x) => x.id)));

  Future<void> supprimerTontine(String id) {
    if (_donnees.operations.any((o) => o.tontineId == id)) {
      throw const Refus('Tu as déjà cotisé ou reçu. Tu peux clore la tontine\u00A0: elle restera dans l’histoire.');
    }
    return _changer(_donnees.copyWith(tontines: [for (final t in _donnees.tontines) if (t.id != id) t]));
  }

  // ————— Scénarios —————

  Future<void> enregistrerScenario(Scenario s) => _changer(_donnees.copyWith(scenarios: EtatApp._avec(_donnees.scenarios, s, (x) => x.id)));

  Future<void> supprimerScenario(String id) => _changer(_donnees.copyWith(scenarios: [for (final s in _donnees.scenarios) if (s.id != id) s]));
}
