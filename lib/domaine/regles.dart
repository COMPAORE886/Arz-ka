/// Ce que chaque opération fait à l'argent. C'est le seul endroit où cette question reçoit une réponse
/// (docs/FINANCIAL_RULES.md en donne la version écrite, test/acceptation_test.dart les cas chiffrés).
library;

import 'modeles.dart';

/// Revenu économique : ce qui enrichit. Un emprunt, un transfert ou une cagnotte n'en sont pas.
int revenuDe(Operation o) => switch (o.type) {
      TypeOperation.revenu || TypeOperation.salaire => o.montant,
      TypeOperation.dette when o.entrant => o.interets,
      _ => 0,
    };

/// Dépense de consommation : ce qui appauvrit. Un remboursement la diminue ; le capital d'une dette n'en est pas une.
int depenseDe(Operation o) => switch (o.type) {
      TypeOperation.depense => o.montant,
      TypeOperation.transfert => o.frais,
      TypeOperation.remboursement => -o.montant,
      TypeOperation.dette when !o.entrant => o.interets,
      _ => 0,
    };

/// Le capital d'une opération de dette, sans ses intérêts.
int principalDe(Operation o) => o.montant - o.interets;

/// Les variations de trésorerie, compte par compte.
void surLesComptes(Operation o, void Function(String compteId, int variation) f) {
  switch (o.type) {
    case TypeOperation.depense:
      f(o.compteId, -o.montant);
    case TypeOperation.revenu || TypeOperation.salaire || TypeOperation.remboursement:
      f(o.compteId, o.montant);
    case TypeOperation.transfert:
      f(o.compteId, -o.montant - o.frais);
      f(o.versCompteId!, o.montant);
    case TypeOperation.ajustement || TypeOperation.dette || TypeOperation.tontine:
      f(o.compteId, o.entrant ? o.montant : -o.montant);
  }
}

/// La dépense de consommation, rangée par calebasse (null : sans calebasse). Leur somme vaut [depenseDe].
void depenseParCalebasse(Operation o, void Function(String? calebasseId, int montant) f) {
  if (o.parts.isNotEmpty && o.type == TypeOperation.depense) {
    o.parts.forEach(f);
    return;
  }
  final montant = depenseDe(o);
  if (montant != 0) f(o.calebasseId, montant);
}

/// Ce que l'opération prend aux calebasses du mois. Différent de la dépense : mettre 15 000 F de côté ou
/// rembourser une dette vide une calebasse sans être une consommation. L'argent d'un compte d'épargne est
/// hors des calebasses : le dépenser n'en vide aucune.
void sortieDesCalebasses(Operation o, bool Function(String compteId) estEpargne, void Function(String? calebasseId, int montant) f) {
  switch (o.type) {
    case TypeOperation.depense:
      if (estEpargne(o.compteId)) return;
      if (o.parts.isNotEmpty) {
        o.parts.forEach(f);
      } else {
        f(o.calebasseId, o.montant);
      }
    case TypeOperation.transfert:
      if (estEpargne(o.compteId)) return;
      final sortie = (estEpargne(o.versCompteId!) ? o.montant : 0) + o.frais;
      if (sortie != 0) f(o.calebasseId, sortie);
    case TypeOperation.remboursement:
      if (!estEpargne(o.compteId)) f(o.calebasseId, -o.montant);
    case TypeOperation.dette || TypeOperation.tontine:
      if (!o.entrant && !estEpargne(o.compteId)) f(o.calebasseId, o.montant);
    case TypeOperation.revenu || TypeOperation.salaire || TypeOperation.ajustement:
      return;
  }
}

/// L'argent qui arrive et attend d'être réparti entre les calebasses.
int entreeDuMois(Operation o, bool Function(String compteId) estEpargne) {
  if (o.type == TypeOperation.transfert) return estEpargne(o.compteId) && !estEpargne(o.versCompteId!) ? o.montant : 0;
  if (estEpargne(o.compteId)) return 0;
  return switch (o.type) {
    TypeOperation.revenu || TypeOperation.salaire => o.montant,
    TypeOperation.ajustement => o.entrant ? o.montant : -o.montant,
    TypeOperation.dette || TypeOperation.tontine when o.entrant => o.montant,
    _ => 0,
  };
}

/// Ce que l'opération ajoute à l'épargne placée (négatif : on en reprend).
int versEpargne(Operation o, bool Function(String compteId) estEpargne) {
  if (o.type != TypeOperation.transfert) return 0;
  final depart = estEpargne(o.compteId), arrivee = estEpargne(o.versCompteId!);
  return depart == arrivee ? 0 : (arrivee ? o.montant : -o.montant);
}

String cleEcheance(String id, DateTime date) => '$id|${date.year}-${date.month}-${date.day}';

/// Les totaux tirés de toutes les opérations, calculés une fois par version des données.
class Livre {
  Livre._(this.donnees) {
    final d = donnees;
    for (final c in d.comptes) {
      soldes[c.id] = c.soldeInitial;
      if (c.estEpargne) _epargnes.add(c.id);
    }
    void ajouter(Map<String, int> m, String cle, int v) => m[cle] = (m[cle] ?? 0) + v;
    for (final o in d.operations) {
      surLesComptes(o, (id, v) => ajouter(soldes, id, v));
      if (o.ficheId != null) ajouter(recuParFiche, o.ficheId!, o.montant);
      if (o.origineId != null) ajouter(rembourseParOperation, o.origineId!, o.montant);
      if (o.detteId != null) _dette(o);
      if (o.tontineId != null) ajouter(o.entrant ? recuParTontine : cotiseParTontine, o.tontineId!, o.montant);
      if (o.echeanceDate != null) {
        echeancesFaites.add(cleEcheance((o.echeanceId ?? o.tontineId ?? o.detteId)!, o.echeanceDate!));
      }
    }
    for (final a in d.allocations) {
      ajouter(alloueParObjectif, a.objectifId, a.montant);
    }
  }

  static final _connus = Expando<Livre>('livre');

  /// Le livre de ces données ; recalculé seulement quand elles changent.
  factory Livre.de(Donnees d) => _connus[d] ??= Livre._(d);

  final Donnees donnees;
  final Set<String> _epargnes = {};
  final Map<String, int> soldes = {};
  final Map<String, int> recuParFiche = {};
  final Map<String, int> rembourseParOperation = {};

  /// Capital déjà rendu, par dette ; et intérêts payés ou reçus.
  final Map<String, int> principalParDette = {};
  final Map<String, int> interetsParDette = {};
  final Map<String, int> cotiseParTontine = {};
  final Map<String, int> recuParTontine = {};
  final Map<String, int> alloueParObjectif = {};
  final Set<String> echeancesFaites = {};

  late final Map<String, SensDette> _sens = {for (final x in donnees.dettes) x.id: x.sens};
  late final Map<String, Calebasse> calebasses = {for (final c in donnees.calebasses) c.id: c};
  late final Map<String, SousPoint> sousPoints = {for (final x in donnees.sousPoints) x.id: x};
  late final Map<String, Compte> comptes = {for (final c in donnees.comptes) c.id: c};

  /// Les sous-points en service d'une calebasse, dans l'ordre où ils ont été rangés.
  List<SousPoint> sousPointsDe(String? calebasseId) =>
      [for (final x in donnees.sousPoints) if (x.calebasseId == calebasseId && !x.archive) x]..sort((a, b) => a.ordre.compareTo(b.ordre));

  /// « Argent de poche · Essence », ou le seul nom de la calebasse.
  String? nomDuPoste(String? calebasseId, String? sousPointId) {
    final nom = calebasses[calebasseId]?.nom, point = sousPoints[sousPointId]?.nom;
    return nom == null || point == null ? nom : '$nom · $point';
  }

  /// Les notes dont l'argent a bougé : leur opération existe toujours.
  late final Set<String> notesPayees = () {
    final parOperation = {for (final n in donnees.notes) ?n.operationId: n.id};
    return parOperation.isEmpty ? const <String>{} : {for (final o in donnees.operations) ?parOperation[o.id]};
  }();

  /// Une note qui n'attend plus rien : cochée, ou devenue une vraie opération.
  bool reglee(NoteFinanciere n) => n.faite || notesPayees.contains(n.id);

  void _dette(Operation o) {
    final id = o.detteId!;
    // Rendre de l'argent : il sort pour une dette, il rentre pour une créance. L'inverse est le prêt lui-même.
    final rend = (_sens[id] == SensDette.onMeDoit) == o.entrant;
    if (!rend) return;
    principalParDette[id] = (principalParDette[id] ?? 0) + principalDe(o);
    interetsParDette[id] = (interetsParDette[id] ?? 0) + o.interets;
  }

  bool estEpargne(String compteId) => _epargnes.contains(compteId);

  /// L'argent réellement détenu, tous comptes confondus.
  late final int tresorerie = soldes.values.fold(0, (a, b) => a + b);
  late final int epargne = _epargnes.fold(0, (s, id) => s + soldes[id]!);

  /// L'argent hors épargne, celui des calebasses.
  int get courant => tresorerie - epargne;

  /// L'argent étiqueté pour des objectifs encore ouverts.
  late final int alloue = donnees.objectifs.where((o) => !o.clos).fold(0, (s, o) => s + (alloueParObjectif[o.id] ?? 0));

  /// Les opérations de [debut] compris à [fin] non compris, de la plus récente à la plus ancienne.
  Iterable<Operation> entre(DateTime debut, DateTime fin) {
    final ops = donnees.operations;
    final de = _premier(ops, fin), a = _premier(ops, debut);
    return ops.getRange(de, a);
  }

  /// Rang de la première opération antérieure à [date], dans une liste de la plus récente à la plus ancienne.
  static int _premier(List<Operation> ops, DateTime date) {
    var bas = 0, haut = ops.length;
    while (bas < haut) {
      final milieu = (bas + haut) >> 1;
      if (ops[milieu].date.isBefore(date)) {
        haut = milieu;
      } else {
        bas = milieu + 1;
      }
    }
    return bas;
  }
}
