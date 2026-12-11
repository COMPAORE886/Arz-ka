/// L'état de l'application : les données, le bilan du mois et toutes les actions qui les changent.
/// Chaque action s'écrit en une seule fois dans la base ; si l'écriture échoue, l'écran revient en arrière et le dit.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/exemple.dart';
import '../domaine/modeles.dart';
import '../domaine/paie.dart';
import '../domaine/recherche.dart';
import '../domaine/regles.dart';
import '../domaine/releve.dart';
import '../domaine/verifications.dart';
import '../donnees/depot.dart';

export '../domaine/verifications.dart' show Refus;

part 'actions_notes.dart';
part 'actions_plan.dart';

/// La base a refusé d'écrire (mémoire pleine, fichier abîmé). L'alerte a déjà été montrée.
class EcritureImpossible implements Exception {
  const EcritureImpossible();
}

/// Ce qu'une suppression a emporté, pour pouvoir l'annuler.
class Corbeille {
  const Corbeille(this.operations, this.pieces, this.contenus);
  final List<Operation> operations;
  final List<Piece> pieces;
  final Map<String, Uint8List> contenus;
}

/// Un fichier choisi sur le téléphone, pas encore enregistré.
class FichierJoint {
  const FichierJoint(this.nom, this.typeMime, this.octets);
  final String nom;
  final String typeMime;
  final Uint8List octets;
}

class BoucleEtat extends ChangeNotifier {
  BoucleEtat(this._ouvrir, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Future<Depot> Function() _ouvrir;
  final DateTime Function() _horloge;
  Depot _depot = DepotMemoire();
  Donnees _donnees = const Donnees();
  (Depot, Donnees)? _enAttente;
  bool _pret = false;
  DonneesIllisibles? _panne;
  int _compteur = 0;
  bool _revele = false;
  (Donnees, DateTime, Bilan?)? _bilan;

  /// Un problème à dire tout de suite, quel que soit l'écran affiché.
  final ValueNotifier<String?> alerte = ValueNotifier(null);

  Donnees get donnees => _donnees;
  Livre get livre => Livre.de(_donnees);
  bool get pret => _pret;
  bool get configure => _donnees.configure;

  /// Les données existent mais ne se lisent pas : l'écran de secours prend la main.
  DonneesIllisibles? get panne => _panne;

  /// On visite l'exemple d'Awa : rien de ce qu'on y fait ne touche aux vraies données.
  bool get enVisite => _enAttente != null;
  Reglages? get reglages => _donnees.reglages;
  DateTime get maintenant => _horloge();

  /// Mode discret : les montants sont cachés, sauf si l'on vient de demander à les voir.
  bool get masque => (reglages?.discret ?? false) && !_revele;

  void montrer(bool visible) {
    if (_revele == visible) return;
    _revele = visible;
    notifyListeners();
  }

  /// Au retour dans l'application, le jour a pu changer : tout ce qui en dépend se recalcule.
  void reveiller() => notifyListeners();

  Bilan? get bilan {
    final aujourdhui = jour(maintenant);
    final b = _bilan;
    if (b != null && identical(b.$1, _donnees) && b.$2 == aujourdhui) return b.$3;
    final neuf = calculerBilan(_donnees, maintenant);
    _bilan = (_donnees, aujourdhui, neuf);
    return neuf;
  }

  Calebasse? calebasse(String? id) => livre.calebasses[id];
  Compte? compte(String? id) => livre.comptes[id];
  int solde(String compteId) => livre.soldes[compteId] ?? 0;

  List<Calebasse> get calebassesActives => [for (final c in _donnees.calebasses) if (!c.archivee) c]..sort((a, b) => a.ordre.compareTo(b.ordre));
  List<Compte> get comptesActifs => [for (final c in _donnees.comptes) if (!c.archive) c]..sort((a, b) => a.ordre.compareTo(b.ordre));
  List<Compte> get comptesCourants => [for (final c in comptesActifs) if (!c.estEpargne) c];

  /// Le compte proposé d'office : celui de la dernière opération courante, sinon le premier.
  String get compteHabituel {
    final courants = {for (final c in comptesCourants) c.id};
    return _donnees.operations.where((o) => o.estDepense && courants.contains(o.compteId)).firstOrNull?.compteId ?? comptesCourants.first.id;
  }

  Future<void> demarrer([Future<Depot> Function()? ouvrir]) async {
    _panne = null;
    try {
      _depot = await (ouvrir ?? _ouvrir)();
      _donnees = await _depot.charger();
      _pret = true;
    } on DonneesIllisibles catch (e) {
      _panne = e;
    }
    notifyListeners();
  }

  /// Après une panne : met l'ancien fichier de côté et ouvre une base vide.
  Future<void> repartirDeZero() => demarrer(_panne!.repartirDeZero);

  Future<void> _changer(Donnees nouvelles, {Map<String, Uint8List> contenus = const {}}) async {
    final avant = _donnees;
    if (identical(avant, nouvelles)) return;
    _donnees = nouvelles;
    notifyListeners();
    try {
      await _depot.enregistrer(avant, nouvelles, contenus: contenus);
    } on Object {
      if (identical(_donnees, nouvelles)) _donnees = avant;
      notifyListeners();
      alerte.value = 'L’enregistrement a échoué\u00A0: rien n’a été changé. Vérifie qu’il reste de la place sur ton téléphone.';
      throw const EcritureImpossible();
    }
  }

  String _id(String prefixe) => '$prefixe${maintenant.microsecondsSinceEpoch.toRadixString(36)}${(_compteur++).toRadixString(36)}';
  String nouvelIdentifiant([String prefixe = 'k']) => _id(prefixe);

  // ————— Premier lancement —————

  /// Si la paie n'est pas tombée aujourd'hui, [resteAujourdhui] (ce qui reste de la dernière) ouvre un cycle
  /// de départ à partir d'aujourd'hui. Le jour de paie, on part du salaire entier.
  Future<void> configurer({
    required int salaire,
    required int jourDePaie,
    String prenom = '',
    required List<Calebasse> calebasses,
    int? resteAujourdhui,
    TypeCompte compte = TypeCompte.especes,
  }) async {
    final paie = dernierePaie(maintenant, jourDePaie);
    final depart = resteAujourdhui != null && jour(maintenant) != paie;
    final debut = depart ? jour(maintenant) : paie;
    final argent = depart ? resteAujourdhui : 0;
    final premier = Compte(id: _id('k'), nom: compte == TypeCompte.especes ? 'Mon argent' : compte.libelle, type: compte, soldeInitial: argent, ouvertLe: debut);
    await _changer(Donnees(
      reglages: Reglages(salaireHabituel: salaire, jourDePaie: jourDePaie, prenom: prenom.trim()),
      comptes: [premier],
      calebasses: calebasses,
      cycles: [
        Cycle(
          id: _id('c'),
          debut: debut,
          apport: argent,
          depart: depart,
          repartition: depart
              ? sansReliquat(proposerRepartition(calebasses, argent), calebasses, argent)
              : {for (final c in calebasses) c.id: c.prevu},
        ),
      ],
      operations: [
        if (!depart)
          Operation(
            id: _id('o'),
            type: TypeOperation.salaire,
            montant: salaire,
            date: jour(maintenant) == paie ? maintenant : DateTime(paie.year, paie.month, paie.day, 8),
            compteId: premier.id,
            note: 'Salaire',
          ),
      ],
    ));
  }

  // ————— Visite de l'exemple —————

  void visiter() {
    if (enVisite) return;
    _enAttente = (_depot, _donnees);
    _donnees = exempleAwa(maintenant);
    _depot = DepotMemoire(_donnees);
    notifyListeners();
  }

  void quitterVisite() {
    final (depot, donnees) = _enAttente!;
    _enAttente = null;
    _depot = depot;
    _donnees = donnees;
    notifyListeners();
  }

  // ————— Opérations —————

  /// Ajoute l'opération, ou remplace celle qui porte le même identifiant.
  Future<Operation> enregistrerOperation(Operation o, {List<FichierJoint> joints = const []}) async {
    final avant = _donnees.operations.where((x) => x.id == o.id).firstOrNull;
    verifierOperation(_donnees, o, maintenant, avant: avant);
    final (d, mise) = _versEpargne(_donnees, o);
    final contenus = <String, Uint8List>{};
    final pieces = [
      for (final f in joints) _piece(f, contenus, operationId: mise.id),
    ];
    await _changer(_avecOperations(d.copyWith(pieces: pieces.isEmpty ? null : [...d.pieces, ...pieces]), [mise]), contenus: contenus);
    return mise;
  }

  Future<Operation> noterDepense({
    required int montant,
    String? calebasseId,
    Map<String, int> parts = const {},
    String? compteId,
    String note = '',
    DateTime? date,
  }) =>
      enregistrerOperation(Operation(
        id: _id('o'),
        type: TypeOperation.depense,
        montant: montant,
        date: date ?? maintenant,
        compteId: compteId ?? compteHabituel,
        calebasseId: parts.isEmpty ? calebasseId : null,
        parts: parts,
        note: note.trim(),
      ));

  Future<Operation> noterRevenu({required int montant, String? compteId, String note = '', DateTime? date}) => enregistrerOperation(Operation(
        id: _id('o'),
        type: TypeOperation.revenu,
        montant: montant,
        date: date ?? maintenant,
        compteId: compteId ?? compteHabituel,
        note: note.trim(),
      ));

  /// Efface l'opération, et ses remboursements avec elle.
  Future<Corbeille> supprimerOperation(String id) async {
    final partent = [for (final o in _donnees.operations) if (o.id == id || o.origineId == id) o];
    final ids = {for (final o in partent) o.id};
    final pieces = [for (final p in _donnees.pieces) if (ids.contains(p.operationId)) p];
    final contenus = <String, Uint8List>{
      for (final p in pieces) p.id: ?await _depot.contenu(p.id),
    };
    await _changer(_reporter(
      _donnees.copyWith(
        operations: [for (final o in _donnees.operations) if (!ids.contains(o.id)) o],
        pieces: pieces.isEmpty ? null : [for (final p in _donnees.pieces) if (!ids.contains(p.operationId)) p],
      ),
      partent,
    ));
    return Corbeille(partent, pieces, contenus);
  }

  Future<void> restaurer(Corbeille c) => _changer(
        _avecOperations(c.pieces.isEmpty ? _donnees : _donnees.copyWith(pieces: [..._donnees.pieces, ...c.pieces]), c.operations),
        contenus: c.contenus,
      );

  /// Ajoute en une fois les lignes choisies d'un relevé. Une dépense déjà vue retrouve sa calebasse ; les autres
  /// restent sans calebasse, à ranger ensuite. Rend les identifiants créés, pour pouvoir tout annuler.
  Future<Set<String>> importerReleve(String compteId, List<LigneReleve> lignes) async {
    final habitudes = calebassesParLibelle(_donnees);
    final ops = [
      for (final l in lignes)
        Operation(
          id: _id('o'),
          type: l.montant < 0 ? TypeOperation.depense : TypeOperation.revenu,
          montant: l.montant.abs(),
          date: l.date,
          compteId: compteId,
          calebasseId: l.montant < 0 ? habitudes[plat(l.libelle)] : null,
          note: l.libelle,
        ),
    ];
    for (final o in ops) {
      verifierOperation(_donnees, o, maintenant);
    }
    await _changer(_avecOperations(_donnees, ops));
    return {for (final o in ops) o.id};
  }

  Future<void> annulerImport(Set<String> ids) => _changer(_reporter(
        _donnees.copyWith(operations: [for (final o in _donnees.operations) if (!ids.contains(o.id)) o]),
        _donnees.operations.where((o) => ids.contains(o.id)),
      ));

  /// Range des opérations à leur place dans le temps, à la place de celles qui portent le même identifiant.
  Donnees _avecOperations(Donnees d, List<Operation> nouvelles) {
    final ids = {for (final o in nouvelles) o.id};
    final anciennes = [for (final o in d.operations) if (ids.contains(o.id)) o];
    final ops = anciennes.isEmpty ? [...d.operations] : [for (final o in d.operations) if (!ids.contains(o.id)) o];
    for (final o in nouvelles) {
      var bas = 0, haut = ops.length;
      while (bas < haut) {
        final milieu = (bas + haut) >> 1;
        ops[milieu].date.isAfter(o.date) ? bas = milieu + 1 : haut = milieu;
      }
      ops.insert(bas, o);
    }
    return _reporter(d.copyWith(operations: ops), [...nouvelles, ...anciennes]);
  }

  /// Toucher à un mois passé change ce qu'il a laissé aux suivants.
  Donnees _reporter(Donnees d, Iterable<Operation> touchees) {
    if (d.cycles.length < 2) return d;
    final dernier = d.cycles.map((c) => jour(c.debut)).reduce((a, b) => a.isAfter(b) ? a : b);
    if (!touchees.any((o) => o.date.isBefore(dernier))) return d;
    final reports = {for (final c in reporterLesRestes(d)) c.id: c};
    return d.copyWith(cycles: [for (final c in d.cycles) reports[c.id]!.apport == c.apport ? c : reports[c.id]!]);
  }

  /// Remplir une calebasse d'épargne, c'est déplacer l'argent vers le compte d'épargne, pas le dépenser.
  (Donnees, Operation) _versEpargne(Donnees d, Operation o) {
    if (o.type != TypeOperation.depense || livre.calebasses[o.calebasseId]?.genre != Genre.epargne || livre.estEpargne(o.compteId)) return (d, o);
    var cible = d.comptes.where((c) => c.estEpargne && !c.archive).firstOrNull;
    if (cible == null) {
      cible = Compte(id: _id('k'), nom: 'Mon épargne', type: TypeCompte.epargne, ouvertLe: jour(maintenant), ordre: d.comptes.length);
      d = d.copyWith(comptes: [...d.comptes, cible]);
    }
    return (d, o.copyWith(type: TypeOperation.transfert, versCompteId: () => cible!.id));
  }

  // ————— Pièces jointes —————

  Piece _piece(FichierJoint f, Map<String, Uint8List> contenus, {String? operationId, String? ficheId}) {
    final p = Piece(id: _id('p'), nom: f.nom, typeMime: f.typeMime, taille: f.octets.length, operationId: operationId, ficheId: ficheId);
    contenus[p.id] = f.octets;
    return p;
  }

  Future<void> joindre(FichierJoint f, {String? operationId, String? ficheId}) {
    final contenus = <String, Uint8List>{};
    final p = _piece(f, contenus, operationId: operationId, ficheId: ficheId);
    return _changer(_donnees.copyWith(pieces: [..._donnees.pieces, p]), contenus: contenus);
  }

  Future<void> retirerPiece(String id) => _changer(_donnees.copyWith(pieces: [for (final p in _donnees.pieces) if (p.id != id) p]));

  Future<Uint8List?> contenu(String pieceId) => _depot.contenu(pieceId);

  Future<Map<String, Uint8List>> tousLesContenus() async => {
        for (final p in _donnees.pieces) p.id: ?await _depot.contenu(p.id),
      };

  // ————— Paie et calebasses —————

  /// Le salaire est tombé le [date] : un nouveau mois commence ce jour-là, avec ce qui restait de l'ancien.
  /// Déclarer deux fois la même paie le même jour corrige la première au lieu de l'ajouter.
  Future<void> declarerPaie({required int montant, required Map<String, int> repartition, String? compteId, String? ficheId, DateTime? date}) async {
    final le = jour(date ?? maintenant);
    final enCours = cycleEnCours(_donnees, maintenant)!;
    final memeJour = jour(enCours.debut) == le;
    if (le.isBefore(jour(enCours.debut))) throw const Refus('Ce jour fait partie d’un mois déjà terminé.');
    final dejaNotee = !memeJour
        ? null
        : _donnees.operations.where((o) => o.type == TypeOperation.salaire && o.ficheId == ficheId && jour(o.date) == le).firstOrNull;
    final o = Operation(
      id: dejaNotee?.id ?? _id('o'),
      type: TypeOperation.salaire,
      montant: montant,
      date: le == jour(maintenant) ? maintenant : DateTime(le.year, le.month, le.day, 8),
      compteId: compteId ?? compteHabituel,
      note: 'Salaire',
      ficheId: ficheId,
    );
    verifierOperation(_donnees, o, maintenant);
    final cycle = Cycle(
      id: memeJour ? enCours.id : _id('c'),
      debut: le,
      apport: memeJour ? enCours.apport : resteDuCycle(_donnees, enCours, le),
      repartition: repartition,
    );
    final avecPaie = _avecOperations(
      _donnees.copyWith(cycles: memeJour ? [for (final c in _donnees.cycles) c.id == cycle.id ? cycle : c] : [..._donnees.cycles, cycle]),
      [o],
    );
    final fiche = _donnees.fiches.where((f) => f.id == ficheId).firstOrNull;
    // Un salaire payé en partie n'est pas une nouvelle habitude : les montants prévus restent ceux d'avant.
    final complet = fiche == null || SuiviFiche(fiche, Livre.de(avecPaie)).reste == 0;
    await _changer(_avecFichesSuivantes(avecPaie.copyWith(
      reglages: complet ? _donnees.reglages!.copyWith(salaireHabituel: fiche == null ? montant : SuiviFiche(fiche, livre).net) : null,
      calebasses: complet ? [for (final c in _donnees.calebasses) c.archivee ? c : c.copyWith(prevu: repartition[c.id] ?? c.prevu)] : null,
    )));
  }

  /// Un complément de salaire, sans commencer de nouveau mois.
  Future<void> encaisserSalaire({required int montant, String? compteId, String? ficheId, DateTime? date, String note = 'Salaire'}) =>
      enregistrerOperation(Operation(
        id: _id('o'),
        type: TypeOperation.salaire,
        montant: montant,
        date: date ?? maintenant,
        compteId: compteId ?? compteHabituel,
        note: note,
        ficheId: ficheId,
      ));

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
    await _changerRepartition(cycle, repartition);
  }

  Future<void> repartirLeMois(Map<String, int> repartition) async {
    final cycle = cycleEnCours(_donnees, maintenant);
    if (cycle != null) await _changerRepartition(cycle, repartition);
  }

  Future<void> _changerRepartition(Cycle cycle, Map<String, int> repartition) =>
      _changer(_donnees.copyWith(cycles: [for (final c in _donnees.cycles) c.id == cycle.id ? c.copyWith(repartition: repartition) : c]));

  Future<void> modifierReglages(Reglages reglages) => _changer(_donnees.copyWith(reglages: reglages));

  Future<void> enregistrerCalebasse(Calebasse c) => _changer(_donnees.copyWith(calebasses: _avec(_donnees.calebasses, c, (x) => x.id)));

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
    ));
  }

  Future<void> ressortirCalebasse(String id) => enregistrerCalebasse(calebasse(id)!.copyWith(archivee: false));

  // ————— Comptes —————

  /// [depuis] : le compte où cet argent était déjà compté (il en sort) ; null s'il est nouveau pour Boucle.
  Future<void> ajouterCompte({required String nom, required TypeCompte type, required int solde, String? depuis}) async {
    final c = Compte(
      id: _id('k'),
      nom: nom.trim(),
      type: type,
      // L'épargne vit hors des calebasses : son solde de départ ne change rien au mois en cours.
      soldeInitial: type == TypeCompte.epargne && depuis == null ? solde : 0,
      ouvertLe: jour(maintenant),
      ordre: _donnees.comptes.length,
    );
    final avec = _donnees.copyWith(comptes: [..._donnees.comptes, c]);
    final mouvement = solde <= 0 || (depuis == null && type == TypeCompte.epargne)
        ? null
        : depuis == null
            ? Operation(id: _id('o'), type: TypeOperation.ajustement, montant: solde, date: maintenant, compteId: c.id, entrant: true, note: 'Solde de départ')
            : Operation(id: _id('o'), type: TypeOperation.transfert, montant: solde, date: maintenant, compteId: depuis, versCompteId: c.id, note: 'Solde de départ');
    await _changer(mouvement == null ? avec : _avecOperations(avec, [mouvement]));
  }

  Future<void> modifierCompte(Compte c) async {
    if (compte(c.id)!.estEpargne != c.estEpargne) {
      throw const Refus('Un compte d’épargne et un compte de tous les jours ne se comptent pas pareil\u00A0: crée un nouveau compte et transfère l’argent.');
    }
    await _changer(_donnees.copyWith(comptes: _avec(_donnees.comptes, c, (x) => x.id)));
  }

  Future<void> archiverCompte(String id, {bool archive = true}) async {
    final c = compte(id)!;
    if (archive) {
      if (solde(id) != 0) throw const Refus('Ce compte n’est pas vide. Transfère d’abord son argent vers un autre.');
      if (!c.estEpargne && comptesCourants.length == 1) throw const Refus('Il te faut au moins un compte de tous les jours.');
    }
    await _changer(_donnees.copyWith(comptes: _avec(_donnees.comptes, c.copyWith(archive: archive), (x) => x.id)));
  }

  /// Le vrai solde est [reel] : l'écart devient une dépense oubliée (avec [calebasseId]) ou une correction visible.
  Future<void> rapprocher(String compteId, int reel, {String? calebasseId}) async {
    final ecart = reel - solde(compteId);
    if (ecart == 0) return;
    final oubli = ecart < 0 && calebasseId != null;
    await enregistrerOperation(Operation(
      id: _id('o'),
      type: oubli ? TypeOperation.depense : TypeOperation.ajustement,
      montant: ecart.abs(),
      date: maintenant,
      compteId: compteId,
      entrant: ecart > 0,
      calebasseId: oubli ? calebasseId : null,
      note: oubli ? 'Dépenses oubliées' : 'Correction du solde',
    ));
  }

  // ————— Toutes les données —————

  /// Restaure une sauvegarde : tout est remplacé, ou rien ne change.
  Future<void> remplacerTout(Donnees donnees, Map<String, Uint8List> contenus) async {
    await _depot.remplacer(donnees, contenus);
    _donnees = await _depot.charger();
    notifyListeners();
  }

  Future<void> toutEffacer() async {
    await _depot.effacer();
    _donnees = const Donnees();
    notifyListeners();
  }

  /// La liste, avec [x] à la place de celui qui porte le même identifiant, ou à la fin.
  static List<T> _avec<T>(List<T> liste, T x, String Function(T) id) =>
      liste.any((y) => id(y) == id(x)) ? [for (final y in liste) id(y) == id(x) ? x : y] : [...liste, x];
}

/// Rend l'état accessible à toute l'application, et reconstruit ce qui l'écoute à chaque changement.
class PorteeBoucle extends InheritedNotifier<BoucleEtat> {
  const PorteeBoucle({super.key, required BoucleEtat etat, required super.child}) : super(notifier: etat);

  static BoucleEtat de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PorteeBoucle>()!.notifier!;

  static BoucleEtat lire(BuildContext context) => context.getInheritedWidgetOfExactType<PorteeBoucle>()!.notifier!;
}
