/// Ce qui se prépare : fiches de paie, échéances, objectifs, dettes, tontines, scénarios, pièces jointes.
library;

import 'dart:convert';

/// SQLite range les vrais et faux en 1 et 0 ; la sauvegarde, en true et false.
bool vrai(Object? v) => v == true || v == 1;

DateTime? dateOuNull(Object? v) => v == null ? null : DateTime.parse(v as String);

Map<String, int> francsParCle(Object? v) => {for (final e in (v as Map? ?? const {}).entries) e.key as String: e.value as int};

/// Une liste, rangée en texte JSON par SQLite et telle quelle par la sauvegarde.
List<Object?> listeJson(Object? v) => v == null ? const [] : (v is String ? jsonDecode(v) as List : v as List);

enum Nature { gain, retenue }

enum ModeRubrique { montant, taux }

/// Sur quoi porte un pourcentage : le salaire de base, ou le brut (tous les gains).
enum BaseTaux { base, brut }

/// Une ligne de fiche de paie.
class Rubrique {
  const Rubrique({
    required this.libelle,
    required this.nature,
    required this.valeur,
    this.mode = ModeRubrique.montant,
    this.surQuoi = BaseTaux.base,
    this.salaireDeBase = false,
    this.mensuelle = true,
  });

  final String libelle;
  final Nature nature;
  final ModeRubrique mode;

  /// En francs, ou en points de base pour un taux (5,50 % = 550).
  final int valeur;
  final BaseTaux surQuoi;

  /// Cette ligne est-elle le salaire de base, sur lequel portent certains taux ?
  final bool salaireDeBase;

  /// Reprise chaque mois, ou seulement cette fois (prime exceptionnelle, rappel, avance).
  final bool mensuelle;

  Map<String, Object?> versJson() => {
        'libelle': libelle,
        'nature': nature.name,
        'mode': mode.name,
        'valeur': valeur,
        'sur': surQuoi.name,
        'base': salaireDeBase,
        'mensuelle': mensuelle,
      };

  factory Rubrique.depuisJson(Map<String, Object?> j) => Rubrique(
        libelle: j['libelle'] as String,
        nature: Nature.values.byName(j['nature'] as String),
        mode: ModeRubrique.values.byName(j['mode'] as String),
        valeur: j['valeur'] as int,
        surQuoi: BaseTaux.values.byName(j['sur'] as String),
        salaireDeBase: vrai(j['base']),
        mensuelle: vrai(j['mensuelle']),
      );

  static List<Rubrique> lire(Object? v) => [for (final r in listeJson(v)) Rubrique.depuisJson((r as Map).cast<String, Object?>())];
}

/// Le modèle d'un employeur : ce qui se répète d'un mois à l'autre.
class ModelePaie {
  const ModelePaie({required this.id, required this.employeur, required this.rubriques, this.actif = true});

  final String id;
  final String employeur;
  final List<Rubrique> rubriques;
  final bool actif;

  ModelePaie copyWith({String? employeur, List<Rubrique>? rubriques, bool? actif}) =>
      ModelePaie(id: id, employeur: employeur ?? this.employeur, rubriques: rubriques ?? this.rubriques, actif: actif ?? this.actif);

  Map<String, Object?> versJson() =>
      {'id': id, 'employeur': employeur, 'rubriques': [for (final r in rubriques) r.versJson()], 'actif': actif};

  factory ModelePaie.depuisJson(Map<String, Object?> j) => ModelePaie(
        id: j['id'] as String,
        employeur: j['employeur'] as String,
        rubriques: Rubrique.lire(j['rubriques']),
        actif: vrai(j['actif']),
      );
}

/// La fiche de paie d'un mois. Elle possède sa propre copie des rubriques : changer le modèle ne la change pas.
class Fiche {
  const Fiche({
    required this.id,
    this.modeleId,
    required this.employeur,
    required this.mois,
    required this.prevueLe,
    required this.rubriques,
    this.netDeclare,
    this.soldee = false,
  });

  final String id;
  final String? modeleId;
  final String employeur;

  /// Premier jour du mois payé.
  final DateTime mois;
  final DateTime prevueLe;
  final List<Rubrique> rubriques;

  /// Le net écrit sur le bulletin, quand il diffère du net calculé (ou qu'on ne connaît que lui).
  final int? netDeclare;

  /// Close à la main : on n'attend plus le reste.
  final bool soldee;

  Fiche copyWith({String? employeur, DateTime? mois, DateTime? prevueLe, List<Rubrique>? rubriques, int? Function()? netDeclare, bool? soldee}) =>
      Fiche(
        id: id,
        modeleId: modeleId,
        employeur: employeur ?? this.employeur,
        mois: mois ?? this.mois,
        prevueLe: prevueLe ?? this.prevueLe,
        rubriques: rubriques ?? this.rubriques,
        netDeclare: netDeclare == null ? this.netDeclare : netDeclare(),
        soldee: soldee ?? this.soldee,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'modele': modeleId,
        'employeur': employeur,
        'mois': mois.toIso8601String(),
        'prevue_le': prevueLe.toIso8601String(),
        'rubriques': [for (final r in rubriques) r.versJson()],
        'net_declare': netDeclare,
        'soldee': soldee,
      };

  factory Fiche.depuisJson(Map<String, Object?> j) => Fiche(
        id: j['id'] as String,
        modeleId: j['modele'] as String?,
        employeur: j['employeur'] as String,
        mois: DateTime.parse(j['mois'] as String),
        prevueLe: DateTime.parse(j['prevue_le'] as String),
        rubriques: Rubrique.lire(j['rubriques']),
        netDeclare: j['net_declare'] as int?,
        soldee: vrai(j['soldee']),
      );
}

enum Rythme {
  unique('Une seule fois'),
  hebdomadaire('Chaque semaine'),
  quinzaine('Toutes les deux semaines'),
  mensuel('Chaque mois'),
  trimestriel('Tous les trois mois'),
  annuel('Chaque année');

  const Rythme(this.libelle);
  final String libelle;
}

/// Une dépense ou un revenu attendu. Il ne touche à rien tant qu'on ne l'a pas confirmé.
class Echeance {
  const Echeance({
    required this.id,
    required this.libelle,
    required this.montant,
    required this.rythme,
    required this.debut,
    this.fin,
    this.revenu = false,
    this.calebasseId,
    this.compteId,
    this.ignorees = const [],
    this.active = true,
  });

  final String id;
  final String libelle;
  final int montant;
  final Rythme rythme;
  final DateTime debut;
  final DateTime? fin;
  final bool revenu;
  final String? calebasseId;
  final String? compteId;

  /// Les dates que l'on a choisi de sauter.
  final List<DateTime> ignorees;
  final bool active;

  Echeance copyWith({List<DateTime>? ignorees, bool? active}) => Echeance(
        id: id,
        libelle: libelle,
        montant: montant,
        rythme: rythme,
        debut: debut,
        fin: fin,
        revenu: revenu,
        calebasseId: calebasseId,
        compteId: compteId,
        ignorees: ignorees ?? this.ignorees,
        active: active ?? this.active,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'libelle': libelle,
        'montant': montant,
        'rythme': rythme.name,
        'debut': debut.toIso8601String(),
        'fin': fin?.toIso8601String(),
        'revenu': revenu,
        'calebasse': calebasseId,
        'compte': compteId,
        'ignorees': [for (final d in ignorees) d.toIso8601String()],
        'active': active,
      };

  factory Echeance.depuisJson(Map<String, Object?> j) => Echeance(
        id: j['id'] as String,
        libelle: j['libelle'] as String,
        montant: j['montant'] as int,
        rythme: Rythme.values.byName(j['rythme'] as String),
        debut: DateTime.parse(j['debut'] as String),
        fin: dateOuNull(j['fin']),
        revenu: vrai(j['revenu']),
        calebasseId: j['calebasse'] as String?,
        compteId: j['compte'] as String?,
        ignorees: [for (final d in listeJson(j['ignorees'])) DateTime.parse(d as String)],
        active: vrai(j['active']),
      );
}

/// Un projet pour lequel on met de l'argent de côté.
class Objectif {
  const Objectif({
    required this.id,
    required this.nom,
    required this.icone,
    required this.cible,
    required this.creeLe,
    this.pour,
    this.priorite = 0,
    this.clos = false,
  });

  final String id;
  final String nom;
  final String icone;
  final int cible;
  final DateTime creeLe;

  /// La date visée, s'il y en a une.
  final DateTime? pour;
  final int priorite;
  final bool clos;

  Objectif copyWith({bool? clos}) =>
      Objectif(id: id, nom: nom, icone: icone, cible: cible, creeLe: creeLe, pour: pour, priorite: priorite, clos: clos ?? this.clos);

  Map<String, Object?> versJson() => {
        'id': id,
        'nom': nom,
        'icone': icone,
        'cible': cible,
        'cree_le': creeLe.toIso8601String(),
        'pour': pour?.toIso8601String(),
        'priorite': priorite,
        'clos': clos,
      };

  factory Objectif.depuisJson(Map<String, Object?> j) => Objectif(
        id: j['id'] as String,
        nom: j['nom'] as String,
        icone: j['icone'] as String,
        cible: j['cible'] as int,
        creeLe: DateTime.parse(j['cree_le'] as String),
        pour: dateOuNull(j['pour']),
        priorite: j['priorite'] as int,
        clos: vrai(j['clos']),
      );
}

/// De l'argent réservé à un objectif. C'est une étiquette posée sur l'argent : il ne change pas de compte.
class Allocation {
  const Allocation({required this.id, required this.objectifId, required this.montant, required this.date});

  final String id;
  final String objectifId;

  /// Positif quand on réserve, négatif quand on reprend.
  final int montant;
  final DateTime date;

  Map<String, Object?> versJson() => {'id': id, 'objectif': objectifId, 'montant': montant, 'date': date.toIso8601String()};

  factory Allocation.depuisJson(Map<String, Object?> j) => Allocation(
        id: j['id'] as String,
        objectifId: j['objectif'] as String,
        montant: j['montant'] as int,
        date: DateTime.parse(j['date'] as String),
      );
}

enum SensDette {
  jeDois('Je dois'),
  onMeDoit('On me doit');

  const SensDette(this.libelle);
  final String libelle;
}

class Dette {
  const Dette({
    required this.id,
    required this.avec,
    required this.sens,
    required this.capital,
    required this.debut,
    this.tauxAnnuel = 0,
    this.mensualite,
    this.premiereEcheance,
    this.calebasseId,
    this.note = '',
    this.close = false,
  });

  final String id;

  /// La personne, la banque ou la caisse.
  final String avec;
  final SensDette sens;

  /// Ce qui a été prêté, ou ce qui restait dû quand on l'a notée dans Boucle.
  final int capital;
  final DateTime debut;

  /// Taux annuel en points de base (8,50 % = 850). Zéro : sans intérêt.
  final int tauxAnnuel;
  final int? mensualite;
  final DateTime? premiereEcheance;
  final String? calebasseId;
  final String note;

  /// Abandonnée ou soldée à la main.
  final bool close;

  Dette copyWith({bool? close}) => Dette(
        id: id,
        avec: avec,
        sens: sens,
        capital: capital,
        debut: debut,
        tauxAnnuel: tauxAnnuel,
        mensualite: mensualite,
        premiereEcheance: premiereEcheance,
        calebasseId: calebasseId,
        note: note,
        close: close ?? this.close,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'avec': avec,
        'sens': sens.name,
        'capital': capital,
        'debut': debut.toIso8601String(),
        'taux': tauxAnnuel,
        'mensualite': mensualite,
        'premiere_echeance': premiereEcheance?.toIso8601String(),
        'calebasse': calebasseId,
        'note': note,
        'close': close,
      };

  factory Dette.depuisJson(Map<String, Object?> j) => Dette(
        id: j['id'] as String,
        avec: j['avec'] as String,
        sens: SensDette.values.byName(j['sens'] as String),
        capital: j['capital'] as int,
        debut: DateTime.parse(j['debut'] as String),
        tauxAnnuel: j['taux'] as int,
        mensualite: j['mensualite'] as int?,
        premiereEcheance: dateOuNull(j['premiere_echeance']),
        calebasseId: j['calebasse'] as String?,
        note: j['note'] as String,
        close: vrai(j['close']),
      );
}

class Tontine {
  const Tontine({
    required this.id,
    required this.nom,
    required this.cotisation,
    required this.rythme,
    required this.debut,
    required this.parts,
    required this.monTour,
    this.dejaMis = 0,
    this.dejaRecu = 0,
    this.calebasseId,
    this.close = false,
  });

  final String id;
  final String nom;

  /// Ce que l'on met à chaque tour.
  final int cotisation;
  final Rythme rythme;
  final DateTime debut;

  /// Nombre de mains : autant de tours avant que tout le monde ait reçu.
  final int parts;

  /// Le rang de mon tour, de 1 à [parts].
  final int monTour;

  /// Ce qui était déjà mis et reçu avant que la tontine soit notée dans Boucle : aucun compte n'en garde trace.
  final int dejaMis;
  final int dejaRecu;
  final String? calebasseId;
  final bool close;

  int get cagnotte => cotisation * parts;

  Tontine copyWith({bool? close}) => Tontine(
        id: id,
        nom: nom,
        cotisation: cotisation,
        rythme: rythme,
        debut: debut,
        parts: parts,
        monTour: monTour,
        dejaMis: dejaMis,
        dejaRecu: dejaRecu,
        calebasseId: calebasseId,
        close: close ?? this.close,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'nom': nom,
        'cotisation': cotisation,
        'rythme': rythme.name,
        'debut': debut.toIso8601String(),
        'parts': parts,
        'mon_tour': monTour,
        'deja_mis': dejaMis,
        'deja_recu': dejaRecu,
        'calebasse': calebasseId,
        'close': close,
      };

  factory Tontine.depuisJson(Map<String, Object?> j) => Tontine(
        id: j['id'] as String,
        nom: j['nom'] as String,
        cotisation: j['cotisation'] as int,
        rythme: Rythme.values.byName(j['rythme'] as String),
        debut: DateTime.parse(j['debut'] as String),
        parts: j['parts'] as int,
        monTour: j['mon_tour'] as int,
        dejaMis: (j['deja_mis'] as int?) ?? 0,
        dejaRecu: (j['deja_recu'] as int?) ?? 0,
        calebasseId: j['calebasse'] as String?,
        close: vrai(j['close']),
      );
}

/// Les hypothèses d'un « et si… ». Un scénario ne change jamais les vraies données.
class Scenario {
  const Scenario({
    required this.id,
    required this.nom,
    this.mois = 12,
    this.salaire = 0,
    this.depenses = 0,
    this.inflation = 0,
    this.chargeEnPlus = 0,
    this.achat = 0,
    this.achatMois = 1,
  });

  final String id;
  final String nom;

  /// Durée de la projection.
  final int mois;

  /// Variations en points de base (−10 % = −1000). Un salaire perdu vaut −10000.
  final int salaire;
  final int depenses;

  /// Hausse des prix par an, en points de base.
  final int inflation;

  /// Nouvelle charge chaque mois, en francs (loyer plus cher, mensualité, personne à charge).
  final int chargeEnPlus;

  /// Achat payé d'un coup, au mois [achatMois].
  final int achat;
  final int achatMois;

  Scenario copyWith({String? nom, int? mois, int? salaire, int? depenses, int? inflation, int? chargeEnPlus, int? achat, int? achatMois}) =>
      Scenario(
        id: id,
        nom: nom ?? this.nom,
        mois: mois ?? this.mois,
        salaire: salaire ?? this.salaire,
        depenses: depenses ?? this.depenses,
        inflation: inflation ?? this.inflation,
        chargeEnPlus: chargeEnPlus ?? this.chargeEnPlus,
        achat: achat ?? this.achat,
        achatMois: achatMois ?? this.achatMois,
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'nom': nom,
        'mois': mois,
        'salaire': salaire,
        'depenses': depenses,
        'inflation': inflation,
        'charge_en_plus': chargeEnPlus,
        'achat': achat,
        'achat_mois': achatMois,
      };

  factory Scenario.depuisJson(Map<String, Object?> j) => Scenario(
        id: j['id'] as String,
        nom: j['nom'] as String,
        mois: j['mois'] as int,
        salaire: j['salaire'] as int,
        depenses: j['depenses'] as int,
        inflation: j['inflation'] as int,
        chargeEnPlus: j['charge_en_plus'] as int,
        achat: j['achat'] as int,
        achatMois: j['achat_mois'] as int,
      );
}

/// Un reçu ou un bulletin joint. Ici, seulement sa fiche : son contenu reste dans la base chiffrée.
class Piece {
  const Piece({required this.id, required this.nom, required this.typeMime, required this.taille, this.operationId, this.ficheId});

  final String id;
  final String nom;
  final String typeMime;
  final int taille;
  final String? operationId;
  final String? ficheId;

  bool get estImage => typeMime.startsWith('image/');

  Map<String, Object?> versJson() =>
      {'id': id, 'nom': nom, 'type_mime': typeMime, 'taille': taille, 'operation': operationId, 'fiche': ficheId};

  factory Piece.depuisJson(Map<String, Object?> j) => Piece(
        id: j['id'] as String,
        nom: j['nom'] as String,
        typeMime: j['type_mime'] as String,
        taille: j['taille'] as int,
        operationId: j['operation'] as String?,
        ficheId: j['fiche'] as String?,
      );
}
