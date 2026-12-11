part of 'boucle_etat.dart';

/// Le carnet et le conseiller.
extension ActionsNotes on BoucleEtat {
  Future<void> enregistrerNote(NoteFinanciere n) async {
    if (n.texte.trim().isEmpty) throw const Refus('Écris au moins un mot.');
    await _changer(_donnees.copyWith(notes: BoucleEtat._avec(_donnees.notes, n, (x) => x.id)));
  }

  Future<void> cocherNote(String id, bool faite) => enregistrerNote(_donnees.notes.firstWhere((x) => x.id == id).copyWith(faite: faite));

  /// Efface la note. L'argent qu'elle annonçait et qui a bougé reste noté.
  Future<NoteFinanciere> supprimerNote(String id) async {
    final n = _donnees.notes.firstWhere((x) => x.id == id);
    await _changer(_donnees.copyWith(notes: [for (final x in _donnees.notes) if (x.id != id) x]));
    return n;
  }

  /// L'opération déjà notée était celle que cette attente annonçait : on les relie, sans la compter deux fois.
  Future<void> relierOperation(String operationId, Attendu a) async {
    final o = _donnees.operations.firstWhere((x) => x.id == operationId);
    if (a.origine == OrigineAttendu.note) {
      return enregistrerNote(_donnees.notes.firstWhere((x) => x.id == a.id).copyWith(operationId: () => o.id));
    }
    await enregistrerOperation(o.copyWith(echeanceId: () => a.id, echeanceDate: () => a.date));
  }

  /// Range un conseil pour trente jours. Il reviendra si sa raison existe toujours.
  Future<void> rangerConseil(String cle, {bool revenir = false}) {
    final auj = jour(maintenant), r = reglages!;
    return modifierReglages(r.copyWith(conseilsRanges: {
      // Les rangements périmés ne s'accumulent pas.
      for (final e in r.conseilsRanges.entries) if (e.value.isAfter(auj) && e.key != cle) e.key: e.value,
      if (!revenir) cle: plusJours(auj, 30),
    }));
  }
}
