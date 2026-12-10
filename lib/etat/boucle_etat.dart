/// L'état de l'application : les données, le bilan du mois et toutes les actions qui les changent.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../domaine/calculs.dart';
import '../domaine/depart.dart';
import '../domaine/modeles.dart';
import '../donnees/depot.dart';

class BoucleEtat extends ChangeNotifier {
  BoucleEtat(this._depot, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Depot _depot;
  final DateTime Function() _horloge;
  Donnees _donnees = const Donnees();
  bool _pret = false;
  int _compteur = 0;

  Donnees get donnees => _donnees;
  bool get pret => _pret;
  bool get configure => _donnees.configure;
  Reglages? get reglages => _donnees.reglages;
  DateTime get maintenant => _horloge();
  Bilan? get bilan => calculerBilan(_donnees, maintenant);

  Calebasse? calebasse(String? id) {
    for (final c in _donnees.calebasses) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> demarrer() async {
    _donnees = await _depot.charger();
    _pret = true;
    notifyListeners();
  }

  Future<void> _changer(Donnees nouvelles) async {
    _donnees = nouvelles;
    notifyListeners();
    await _depot.enregistrer(nouvelles);
  }

  String _id(String prefixe) => '$prefixe${maintenant.microsecondsSinceEpoch.toRadixString(36)}${(_compteur++).toRadixString(36)}';

  /// Premier lancement : le salaire, le jour de paie, les calebasses retenues.
  /// Premier réglage. Si la paie n'est pas tombée aujourd'hui, `resteAujourdhui` (ce qui reste de la
  /// dernière paie) ouvre un cycle de départ à partir d'aujourd'hui, réparti comme les calebasses.
  Future<void> configurer({
    required int salaire,
    required int jourDePaie,
    String prenom = '',
    required List<Calebasse> calebasses,
    int? resteAujourdhui,
  }) async {
    final paie = dernierePaie(maintenant, jourDePaie);
    final depart = resteAujourdhui != null && jour(maintenant) != paie;
    final cycle = depart
        ? Cycle(
            id: _id('c'),
            debut: jour(maintenant),
            salaire: resteAujourdhui,
            repartition: _sansReliquat(proposerRepartition(calebasses, resteAujourdhui), calebasses, resteAujourdhui),
            depart: true,
          )
        : Cycle(id: _id('c'), debut: paie, salaire: salaire, repartition: {for (final c in calebasses) c.id: c.prevu});
    await _changer(Donnees(
      reglages: Reglages(salaireHabituel: salaire, jourDePaie: jourDePaie, prenom: prenom.trim()),
      calebasses: calebasses,
      cycles: [cycle],
    ));
  }

  /// L'arrondi à 500 F laisse un reliquat : il va à la plus grosse calebasse du quotidien.
  static Map<String, int> _sansReliquat(Map<String, int> repartition, List<Calebasse> calebasses, int total) {
    final reliquat = total - repartition.values.fold<int>(0, (a, b) => a + b);
    if (reliquat <= 0 || calebasses.isEmpty) return repartition;
    final quotidien = calebasses.where((c) => c.genre == Genre.quotidien).toList();
    final cible = (quotidien.isEmpty ? calebasses : quotidien).reduce((a, b) => (repartition[b.id] ?? 0) > (repartition[a.id] ?? 0) ? b : a);
    return {...repartition, cible.id: (repartition[cible.id] ?? 0) + reliquat};
  }

  Future<void> chargerExemple() => _changer(exempleAwa(maintenant));

  Future<Operation> ajouterDepense({required int montant, required String calebasseId, String note = '', DateTime? date}) async {
    final o = Operation(
      id: _id('o'),
      type: TypeOperation.depense,
      montant: montant,
      date: date ?? maintenant,
      calebasseId: calebasseId,
      note: note.trim(),
    );
    await _changer(_donnees.copyWith(operations: [o, ..._donnees.operations]));
    return o;
  }

  Future<void> ajouterRevenu({required int montant, String note = ''}) async {
    final o = Operation(id: _id('o'), type: TypeOperation.revenu, montant: montant, date: maintenant, note: note.trim());
    await _changer(_donnees.copyWith(operations: [o, ..._donnees.operations]));
  }

  Future<void> supprimerOperation(String id) =>
      _changer(_donnees.copyWith(operations: [for (final o in _donnees.operations) if (o.id != id) o]));

  Future<void> restaurerOperation(Operation o) {
    final liste = [o, ..._donnees.operations]..sort((a, b) => b.date.compareTo(a.date));
    return _changer(_donnees.copyWith(operations: liste));
  }

  /// Le salaire est tombé : un nouveau cycle commence aujourd'hui avec sa répartition.
  Future<void> declarerPaie({required int salaire, required Map<String, int> repartition}) async {
    final cycle = Cycle(id: _id('c'), debut: jour(maintenant), salaire: salaire, repartition: repartition);
    final cycles = [for (final c in _donnees.cycles) if (jour(c.debut) != jour(maintenant)) c, cycle];
    await _changer(_donnees.copyWith(
      cycles: cycles,
      reglages: _donnees.reglages?.copyWith(salaireHabituel: salaire),
      calebasses: [for (final c in _donnees.calebasses) c.copyWith(prevu: repartition[c.id] ?? c.prevu)],
    ));
  }

  /// Déplace de l'argent d'une calebasse à une autre pour le cycle en cours (null : l'argent non réparti).
  Future<void> deplacer({String? de, required String vers, required int montant}) async {
    final cycle = cycleEnCours(_donnees, maintenant);
    if (cycle == null || montant <= 0) return;
    final repartition = Map<String, int>.of(cycle.repartition);
    if (de != null) repartition[de] = math.max(0, (repartition[de] ?? 0) - montant);
    repartition[vers] = (repartition[vers] ?? 0) + montant;
    await _changer(_donnees.copyWith(cycles: [for (final c in _donnees.cycles) c.id == cycle.id ? c.copyWith(repartition: repartition) : c]));
  }

  Future<void> modifierReglages(Reglages reglages) => _changer(_donnees.copyWith(reglages: reglages));

  Future<void> enregistrerCalebasse(Calebasse c) async {
    final existe = _donnees.calebasses.any((x) => x.id == c.id);
    await _changer(_donnees.copyWith(
      calebasses: existe ? [for (final x in _donnees.calebasses) x.id == c.id ? c : x] : [..._donnees.calebasses, c],
    ));
  }

  Future<void> retirerCalebasse(String id) async {
    await _changer(_donnees.copyWith(
      calebasses: [for (final c in _donnees.calebasses) if (c.id != id) c],
      cycles: [for (final c in _donnees.cycles) c.copyWith(repartition: Map.of(c.repartition)..remove(id))],
    ));
  }

  String nouvelIdentifiant() => _id('k');

  String exporter() => const JsonEncoder.withIndent('  ').convert(_donnees.versJson());

  Future<void> toutEffacer() async {
    await _depot.effacer();
    _donnees = const Donnees();
    notifyListeners();
  }
}

/// Rend l'état accessible à toute l'application, et reconstruit ce qui l'écoute à chaque changement.
class PorteeBoucle extends InheritedNotifier<BoucleEtat> {
  const PorteeBoucle({super.key, required BoucleEtat etat, required super.child}) : super(notifier: etat);

  static BoucleEtat de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PorteeBoucle>()!.notifier!;

  static BoucleEtat lire(BuildContext context) => context.getInheritedWidgetOfExactType<PorteeBoucle>()!.notifier!;
}
