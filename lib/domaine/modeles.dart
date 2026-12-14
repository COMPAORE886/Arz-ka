/// Les données d'Arzèka : comptes, calebasses, opérations, cycles de paie et réglages.
/// Tous les montants sont des francs CFA entiers (le franc n'a pas de centimes en pratique).
/// Les dates sont celles du téléphone au moment de l'opération, sans conversion de fuseau.
library;

import 'carnet.dart';
import 'plan.dart';

export 'carnet.dart';
export 'plan.dart';

enum Genre {
  chargeFixe('Charge fixe', 'Payée une fois dans le mois\u00A0: réservée, elle ne compte pas dans le chiffre du jour.'),
  quotidien('Quotidien', 'Les dépenses de tous les jours\u00A0: elles font le chiffre du jour.'),
  engagement('Engagement', 'Ce que tu as promis\u00A0: famille, tontine, dettes.'),
  imprevu('Imprévu', 'Mis de côté pour ce qu’on ne prévoit pas\u00A0: santé, cérémonies.'),
  epargne('Épargne', 'Ce que tu gardes pour plus tard.');

  const Genre(this.libelle, this.explication);
  final String libelle;
  final String explication;
}

class Calebasse {
  const Calebasse({
    required this.id,
    required this.nom,
    required this.icone,
    required this.genre,
    required this.prevu,
    required this.ordre,
    this.archivee = false,
  });

  final String id;
  final String nom;
  final String icone;
  final Genre genre;

  /// Montant prévu chaque mois, proposé le jour de la paie.
  final int prevu;
  final int ordre;

  /// Rangée : elle ne reçoit plus rien, mais ses anciennes dépenses gardent son nom.
  final bool archivee;

  Calebasse copyWith({String? nom, String? icone, Genre? genre, int? prevu, int? ordre, bool? archivee}) => Calebasse(
        id: id,
        nom: nom ?? this.nom,
        icone: icone ?? this.icone,
        genre: genre ?? this.genre,
        prevu: prevu ?? this.prevu,
        ordre: ordre ?? this.ordre,
        archivee: archivee ?? this.archivee,
      );

  Map<String, Object?> versJson() =>
      {'id': id, 'nom': nom, 'icone': icone, 'genre': genre.name, 'prevu': prevu, 'ordre': ordre, 'archivee': archivee};

  factory Calebasse.depuisJson(Map<String, Object?> j) => Calebasse(
        id: j['id'] as String,
        nom: j['nom'] as String,
        icone: j['icone'] as String,
        genre: Genre.values.byName(j['genre'] as String),
        prevu: j['prevu'] as int,
        ordre: j['ordre'] as int,
        archivee: vrai(j['archivee']),
      );
}

/// Un sous-point d'une calebasse : « Essence » et « Nourriture » dans « Argent de poche ».
class SousPoint {
  const SousPoint({required this.id, required this.calebasseId, required this.nom, this.prevu = 0, this.ordre = 0, this.archive = false});

  final String id;
  final String calebasseId;
  final String nom;

  /// Sa part du montant prévu de la calebasse ; zéro quand il sert seulement à classer.
  final int prevu;
  final int ordre;

  /// Retiré, mais ses anciennes dépenses gardent son nom.
  final bool archive;

  SousPoint copyWith({String? nom, int? prevu, int? ordre, bool? archive}) =>
      SousPoint(id: id, calebasseId: calebasseId, nom: nom ?? this.nom, prevu: prevu ?? this.prevu, ordre: ordre ?? this.ordre, archive: archive ?? this.archive);

  Map<String, Object?> versJson() => {'id': id, 'calebasse': calebasseId, 'nom': nom, 'prevu': prevu, 'ordre': ordre, 'archive': archive};

  factory SousPoint.depuisJson(Map<String, Object?> j) => SousPoint(
        id: j['id'] as String,
        calebasseId: j['calebasse'] as String,
        nom: j['nom'] as String,
        prevu: j['prevu'] as int,
        ordre: j['ordre'] as int,
        archive: vrai(j['archive']),
      );
}

enum TypeCompte {
  especes('Espèces', 'billet'),
  orangeMoney('Orange Money', 'telephone'),
  moovMoney('Moov Money', 'telephone'),
  autreMobile('Autre Mobile Money', 'telephone'),
  banque('Banque', 'banque'),
  epargne('Épargne', 'cauri'),
  autre('Autre', 'portefeuille');

  const TypeCompte(this.libelle, this.icone);
  final String libelle;
  final String icone;
}

/// Un endroit où se trouve l'argent.
class Compte {
  const Compte({required this.id, required this.nom, required this.type, this.soldeInitial = 0, required this.ouvertLe, this.ordre = 0, this.archive = false});

  final String id;
  final String nom;
  final TypeCompte type;

  /// Ce qu'il y avait dessus quand on l'a ajouté à Arzèka.
  final int soldeInitial;
  final DateTime ouvertLe;
  final int ordre;
  final bool archive;

  /// L'argent d'un compte d'épargne reste hors des calebasses et du chiffre du jour.
  bool get estEpargne => type == TypeCompte.epargne;

  Compte copyWith({String? nom, TypeCompte? type, int? soldeInitial, int? ordre, bool? archive}) => Compte(
        id: id,
        nom: nom ?? this.nom,
        type: type ?? this.type,
        soldeInitial: soldeInitial ?? this.soldeInitial,
        ouvertLe: ouvertLe,
        ordre: ordre ?? this.ordre,
        archive: archive ?? this.archive,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'nom': nom,
        'type': type.name,
        'solde_initial': soldeInitial,
        'ouvert_le': ouvertLe.toIso8601String(),
        'ordre': ordre,
        'archive': archive,
      };

  factory Compte.depuisJson(Map<String, Object?> j) => Compte(
        id: j['id'] as String,
        nom: j['nom'] as String,
        type: TypeCompte.values.byName(j['type'] as String),
        soldeInitial: j['solde_initial'] as int,
        ouvertLe: DateTime.parse(j['ouvert_le'] as String),
        ordre: j['ordre'] as int,
        archive: vrai(j['archive']),
      );
}

/// Ce que fait chaque type d'opération est écrit dans regles.dart, et nulle part ailleurs.
enum TypeOperation {
  depense('Dépense'),
  revenu('Revenu'),
  salaire('Salaire'),
  transfert('Transfert'),
  remboursement('Remboursement'),
  ajustement('Ajustement'),
  dette('Dette'),
  tontine('Tontine');

  const TypeOperation(this.libelle);
  final String libelle;
}

class Operation {
  const Operation({
    required this.id,
    required this.type,
    required this.montant,
    required this.date,
    required this.compteId,
    this.versCompteId,
    this.frais = 0,
    this.interets = 0,
    this.entrant = false,
    this.calebasseId,
    this.sousPointId,
    this.parts = const {},
    this.note = '',
    this.ficheId,
    this.detteId,
    this.tontineId,
    this.origineId,
    this.echeanceId,
    this.echeanceDate,
  });

  final String id;
  final TypeOperation type;

  /// Toujours positif : le sens vient du type, et de [entrant] pour un ajustement, une dette ou une tontine.
  final int montant;
  final DateTime date;
  final String compteId;

  /// Compte d'arrivée d'un transfert.
  final String? versCompteId;

  /// Frais d'un transfert, payés en plus par le compte de départ.
  final int frais;

  /// Part d'intérêts et de frais comprise dans le montant d'un remboursement de dette.
  final int interets;

  /// L'argent arrive-t-il (vrai) ou part-il (faux) ? Utile aux ajustements, dettes et tontines.
  final bool entrant;
  final String? calebasseId;

  /// Le sous-point de cette calebasse, quand on l'a précisé. Une dépense partagée n'en a pas.
  final String? sousPointId;

  /// Dépense partagée entre plusieurs calebasses (identifiant → francs) ; leur somme vaut le montant.
  final Map<String, int> parts;
  final String note;
  final String? ficheId;
  final String? detteId;
  final String? tontineId;

  /// La dépense d'origine d'un remboursement.
  final String? origineId;

  /// L'échéance confirmée par cette opération, et sa date : une même échéance ne se confirme qu'une fois.
  final String? echeanceId;
  final DateTime? echeanceDate;

  bool get estDepense => type == TypeOperation.depense;

  /// Les mots précédés de « # » dans la note servent d'étiquettes.
  Iterable<String> get etiquettes => RegExp(r'#([\p{L}\d_-]+)', unicode: true).allMatches(note).map((m) => m[1]!.toLowerCase());

  Operation copyWith({
    String? id,
    TypeOperation? type,
    int? montant,
    DateTime? date,
    String? compteId,
    int? frais,
    int? interets,
    Map<String, int>? parts,
    String? note,
    String? Function()? calebasseId,
    String? Function()? sousPointId,
    String? Function()? versCompteId,
    String? Function()? echeanceId,
    DateTime? Function()? echeanceDate,
  }) =>
      Operation(
        id: id ?? this.id,
        type: type ?? this.type,
        montant: montant ?? this.montant,
        date: date ?? this.date,
        compteId: compteId ?? this.compteId,
        versCompteId: versCompteId == null ? this.versCompteId : versCompteId(),
        frais: frais ?? this.frais,
        interets: interets ?? this.interets,
        entrant: entrant,
        calebasseId: calebasseId == null ? this.calebasseId : calebasseId(),
        // Un sous-point ne suit pas une opération qui change de calebasse.
        sousPointId: sousPointId != null ? sousPointId() : (calebasseId == null || calebasseId() == this.calebasseId ? this.sousPointId : null),
        parts: parts ?? this.parts,
        note: note ?? this.note,
        ficheId: ficheId,
        detteId: detteId,
        tontineId: tontineId,
        origineId: origineId,
        echeanceId: echeanceId == null ? this.echeanceId : echeanceId(),
        echeanceDate: echeanceDate == null ? this.echeanceDate : echeanceDate(),
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'type': type.name,
        'montant': montant,
        'date': date.toIso8601String(),
        'compte': compteId,
        'vers_compte': versCompteId,
        'frais': frais,
        'interets': interets,
        'entrant': entrant,
        'calebasse': calebasseId,
        'sous_point': sousPointId,
        'parts': parts,
        'note': note,
        'fiche': ficheId,
        'dette': detteId,
        'tontine': tontineId,
        'origine': origineId,
        'echeance': echeanceId,
        'echeance_date': echeanceDate?.toIso8601String(),
      };

  factory Operation.depuisJson(Map<String, Object?> j) => Operation(
        id: j['id'] as String,
        type: TypeOperation.values.byName(j['type'] as String),
        montant: j['montant'] as int,
        date: DateTime.parse(j['date'] as String),
        compteId: j['compte'] as String,
        versCompteId: j['vers_compte'] as String?,
        frais: j['frais'] as int,
        interets: j['interets'] as int,
        entrant: vrai(j['entrant']),
        calebasseId: j['calebasse'] as String?,
        sousPointId: j['sous_point'] as String?,
        parts: francsParCle(j['parts']),
        note: j['note'] as String,
        ficheId: j['fiche'] as String?,
        detteId: j['dette'] as String?,
        tontineId: j['tontine'] as String?,
        origineId: j['origine'] as String?,
        echeanceId: j['echeance'] as String?,
        echeanceDate: dateOuNull(j['echeance_date']),
      );
}

/// Une période de paie : du jour où le salaire tombe au suivant.
class Cycle {
  const Cycle({required this.id, required this.debut, required this.apport, required this.repartition, this.depart = false});

  final String id;
  final DateTime debut;

  /// Ce qui restait du cycle d'avant (ou ce qu'on avait en poche au premier lancement).
  /// Négatif si le mois précédent s'est terminé à découvert. Le salaire, lui, est une opération.
  final int apport;

  /// Premier cycle commencé entre deux paies, le jour où l'on a installé Arzèka.
  final bool depart;

  /// Ce que chaque calebasse a reçu pour ce cycle (identifiant → francs).
  final Map<String, int> repartition;

  int get reparti => repartition.values.fold(0, (a, b) => a + b);

  Cycle copyWith({Map<String, int>? repartition, int? apport}) =>
      Cycle(id: id, debut: debut, apport: apport ?? this.apport, repartition: repartition ?? this.repartition, depart: depart);

  Map<String, Object?> versJson() =>
      {'id': id, 'debut': debut.toIso8601String(), 'apport': apport, 'depart': depart, 'repartition': repartition};

  factory Cycle.depuisJson(Map<String, Object?> j) => Cycle(
        id: j['id'] as String,
        debut: DateTime.parse(j['debut'] as String),
        apport: j['apport'] as int,
        depart: vrai(j['depart']),
        repartition: francsParCle(j['repartition']),
      );
}

enum ChoixTheme {
  systeme('Comme le téléphone'),
  clair('Clair'),
  sombre('Sombre'),
  noir('Noir profond');

  const ChoixTheme(this.libelle);
  final String libelle;
}

/// Les blocs de l'accueil que l'on peut masquer et ranger. Le chiffre du jour, lui, reste toujours en tête.
enum ModuleAccueil {
  conseiller('Le conseil du moment'),
  semaine('Ma semaine'),
  aVenir('Ce qui arrive'),
  calebasses('Les calebasses'),
  depenses('Où part l’argent'),
  comptes('Mes comptes'),
  objectifs('Mes objectifs'),
  dernieres('Dernières opérations');

  const ModuleAccueil(this.libelle);
  final String libelle;
}

class Reglages {
  const Reglages({
    required this.salaireHabituel,
    required this.jourDePaie,
    this.prenom = '',
    this.theme = ChoixTheme.systeme,
    this.discret = false,
    this.modules = ModuleAccueil.values,
    this.derniereSauvegarde,
    this.conseilsRanges = const {},
    this.joursDeTravail = const {1, 2, 3, 4, 5},
    this.voixDuTelephone = false,
  });

  final int salaireHabituel;

  /// Jour du mois où le salaire tombe (1 à 31 ; un 31 devient le dernier jour des mois courts).
  final int jourDePaie;
  final String prenom;
  final ChoixTheme theme;

  /// Mode discret : les montants sont masqués tant qu'on ne les demande pas.
  final bool discret;

  /// Les blocs visibles de l'accueil, dans l'ordre voulu.
  final List<ModuleAccueil> modules;
  final DateTime? derniereSauvegarde;

  /// Les conseils mis de côté, et le jour où ils pourront revenir.
  final Map<String, DateTime> conseilsRanges;

  /// Les jours travaillés, de 1 (lundi) à 7 (dimanche).
  final Set<int> joursDeTravail;

  /// La personne accepte le service vocal du téléphone, qui peut passer par Internet, quand l'écoute hors connexion manque.
  final bool voixDuTelephone;

  Reglages copyWith({
    int? salaireHabituel,
    int? jourDePaie,
    String? prenom,
    ChoixTheme? theme,
    bool? discret,
    List<ModuleAccueil>? modules,
    DateTime? derniereSauvegarde,
    Map<String, DateTime>? conseilsRanges,
    Set<int>? joursDeTravail,
    bool? voixDuTelephone,
  }) =>
      Reglages(
        salaireHabituel: salaireHabituel ?? this.salaireHabituel,
        jourDePaie: jourDePaie ?? this.jourDePaie,
        prenom: prenom ?? this.prenom,
        theme: theme ?? this.theme,
        discret: discret ?? this.discret,
        modules: modules ?? this.modules,
        derniereSauvegarde: derniereSauvegarde ?? this.derniereSauvegarde,
        conseilsRanges: conseilsRanges ?? this.conseilsRanges,
        joursDeTravail: joursDeTravail ?? this.joursDeTravail,
        voixDuTelephone: voixDuTelephone ?? this.voixDuTelephone,
      );

  Map<String, Object?> versJson() => {
        'salaire': salaireHabituel,
        'jour': jourDePaie,
        'prenom': prenom,
        'theme': theme.name,
        'discret': discret,
        'modules': [for (final m in modules) m.name],
        // Les blocs qui existaient à ce moment : un bloc arrivé depuis se montre de lui-même une première fois.
        'modules_connus': [for (final m in ModuleAccueil.values) m.name],
        'derniere_sauvegarde': derniereSauvegarde?.toIso8601String(),
        'conseils_ranges': {for (final e in conseilsRanges.entries) e.key: e.value.toIso8601String()},
        'jours_de_travail': [...joursDeTravail]..sort(),
        'voix_du_telephone': voixDuTelephone,
      };

  factory Reglages.depuisJson(Map<String, Object?> j) => Reglages(
        salaireHabituel: j['salaire'] as int,
        jourDePaie: j['jour'] as int,
        prenom: (j['prenom'] as String?) ?? '',
        theme: ChoixTheme.values.byName((j['theme'] as String?) ?? 'systeme'),
        discret: vrai(j['discret']),
        modules: _modules(j['modules'] as List?, j['modules_connus'] as List?),
        derniereSauvegarde: dateOuNull(j['derniere_sauvegarde']),
        conseilsRanges: {for (final e in (j['conseils_ranges'] as Map? ?? const {}).entries) e.key as String: DateTime.parse(e.value as String)},
        joursDeTravail: {...(j['jours_de_travail'] as List? ?? const [1, 2, 3, 4, 5]).cast<int>()},
        voixDuTelephone: vrai(j['voix_du_telephone']),
      );

  /// Les blocs de la version 1.1, la dernière à ne pas écrire ceux qu'elle connaissait.
  static const _avant12 = ['aVenir', 'calebasses', 'comptes', 'objectifs', 'dernieres'];

  static List<ModuleAccueil> _modules(List<Object?>? choisis, List<Object?>? connus) {
    if (choisis == null) return ModuleAccueil.values;
    final liste = [for (final m in ModuleAccueil.values) if (choisis.contains(m.name)) m]..sort((a, b) => choisis.indexOf(a.name).compareTo(choisis.indexOf(b.name)));
    // Chaque nouveau bloc prend sa place d'origine, devant le premier bloc déjà choisi qui le suit.
    for (final m in ModuleAccueil.values) {
      if ((connus ?? _avant12).contains(m.name)) continue;
      final place = liste.indexWhere((x) => x.index > m.index);
      liste.insert(place < 0 ? liste.length : place, m);
    }
    return liste;
  }
}

/// Tout ce qu'Arzèka connaît, à un instant donné. Immuable : chaque action en produit une nouvelle version.
class Donnees {
  const Donnees({
    this.reglages,
    this.comptes = const [],
    this.calebasses = const [],
    this.sousPoints = const [],
    this.cycles = const [],
    this.operations = const [],
    this.modeles = const [],
    this.fiches = const [],
    this.echeances = const [],
    this.objectifs = const [],
    this.allocations = const [],
    this.dettes = const [],
    this.tontines = const [],
    this.scenarios = const [],
    this.pieces = const [],
    this.notes = const [],
  });

  final Reglages? reglages;
  final List<Compte> comptes;
  final List<Calebasse> calebasses;
  final List<SousPoint> sousPoints;
  final List<Cycle> cycles;

  /// De la plus récente à la plus ancienne.
  final List<Operation> operations;
  final List<ModelePaie> modeles;
  final List<Fiche> fiches;
  final List<Echeance> echeances;
  final List<Objectif> objectifs;
  final List<Allocation> allocations;
  final List<Dette> dettes;
  final List<Tontine> tontines;
  final List<Scenario> scenarios;
  final List<Piece> pieces;

  /// Le carnet, dans l'ordre où les notes ont été écrites.
  final List<NoteFinanciere> notes;

  bool get configure => reglages != null && cycles.isNotEmpty && comptes.isNotEmpty;

  Donnees copyWith({
    Reglages? reglages,
    List<Compte>? comptes,
    List<Calebasse>? calebasses,
    List<SousPoint>? sousPoints,
    List<Cycle>? cycles,
    List<Operation>? operations,
    List<ModelePaie>? modeles,
    List<Fiche>? fiches,
    List<Echeance>? echeances,
    List<Objectif>? objectifs,
    List<Allocation>? allocations,
    List<Dette>? dettes,
    List<Tontine>? tontines,
    List<Scenario>? scenarios,
    List<Piece>? pieces,
    List<NoteFinanciere>? notes,
  }) =>
      Donnees(
        reglages: reglages ?? this.reglages,
        comptes: comptes ?? this.comptes,
        calebasses: calebasses ?? this.calebasses,
        sousPoints: sousPoints ?? this.sousPoints,
        cycles: cycles ?? this.cycles,
        operations: operations ?? this.operations,
        modeles: modeles ?? this.modeles,
        fiches: fiches ?? this.fiches,
        echeances: echeances ?? this.echeances,
        objectifs: objectifs ?? this.objectifs,
        allocations: allocations ?? this.allocations,
        dettes: dettes ?? this.dettes,
        tontines: tontines ?? this.tontines,
        scenarios: scenarios ?? this.scenarios,
        pieces: pieces ?? this.pieces,
        notes: notes ?? this.notes,
      );

  /// Version du format de sauvegarde. La version 1 se lit avec migration_v1.dart ; la 3 ajoute les sous-points
  /// (une application plus ancienne refuse alors le fichier, au lieu de les perdre sans rien dire).
  static const int version = 3;

  Map<String, Object?> versJson() => {
        'version': version,
        'devise': 'XOF',
        'reglages': reglages?.versJson(),
        'comptes': [for (final x in comptes) x.versJson()],
        'calebasses': [for (final x in calebasses) x.versJson()],
        'sous_points': [for (final x in sousPoints) x.versJson()],
        'cycles': [for (final x in cycles) x.versJson()],
        'operations': [for (final x in operations) x.versJson()],
        'modeles': [for (final x in modeles) x.versJson()],
        'fiches': [for (final x in fiches) x.versJson()],
        'echeances': [for (final x in echeances) x.versJson()],
        'objectifs': [for (final x in objectifs) x.versJson()],
        'allocations': [for (final x in allocations) x.versJson()],
        'dettes': [for (final x in dettes) x.versJson()],
        'tontines': [for (final x in tontines) x.versJson()],
        'scenarios': [for (final x in scenarios) x.versJson()],
        'pieces': [for (final x in pieces) x.versJson()],
        'notes': [for (final x in notes) x.versJson()],
      };

  factory Donnees.depuisJson(Map<String, Object?> j) {
    List<T> liste<T>(String cle, T Function(Map<String, Object?>) lire) =>
        [for (final x in (j[cle] as List? ?? const [])) lire((x as Map).cast<String, Object?>())];
    return Donnees(
      reglages: j['reglages'] == null ? null : Reglages.depuisJson((j['reglages'] as Map).cast<String, Object?>()),
      comptes: liste('comptes', Compte.depuisJson),
      calebasses: liste('calebasses', Calebasse.depuisJson),
      sousPoints: liste('sous_points', SousPoint.depuisJson),
      cycles: liste('cycles', Cycle.depuisJson),
      operations: liste('operations', Operation.depuisJson),
      modeles: liste('modeles', ModelePaie.depuisJson),
      fiches: liste('fiches', Fiche.depuisJson),
      echeances: liste('echeances', Echeance.depuisJson),
      objectifs: liste('objectifs', Objectif.depuisJson),
      allocations: liste('allocations', Allocation.depuisJson),
      dettes: liste('dettes', Dette.depuisJson),
      tontines: liste('tontines', Tontine.depuisJson),
      scenarios: liste('scenarios', Scenario.depuisJson),
      pieces: liste('pieces', Piece.depuisJson),
      notes: liste('notes', NoteFinanciere.depuisJson),
    );
  }
}
