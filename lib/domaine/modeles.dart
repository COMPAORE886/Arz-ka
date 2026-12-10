/// Les données de Boucle : calebasses, opérations, cycles de paie et réglages.
/// Tous les montants sont des francs CFA entiers (le franc n'a pas de centimes en pratique).
library;

enum Genre {
  chargeFixe('Charge fixe', 'Payée une fois dans le mois : réservée, elle ne compte pas dans le chiffre du jour.'),
  quotidien('Quotidien', 'Les dépenses de tous les jours : elles font le chiffre du jour.'),
  engagement('Engagement', 'Ce que tu as promis : famille, tontine.'),
  imprevu('Imprévu', 'Mis de côté pour ce qu’on ne prévoit pas : santé, cérémonies.'),
  epargne('Épargne', 'Ce que tu gardes pour plus tard.');

  const Genre(this.libelle, this.explication);
  final String libelle;
  final String explication;
}

class Calebasse {
  const Calebasse({required this.id, required this.nom, required this.icone, required this.genre, required this.prevu, required this.ordre});

  final String id;
  final String nom;
  final String icone;
  final Genre genre;

  /// Montant prévu chaque mois, proposé le jour de la paie.
  final int prevu;
  final int ordre;

  Calebasse copyWith({String? nom, String? icone, Genre? genre, int? prevu, int? ordre}) => Calebasse(
        id: id,
        nom: nom ?? this.nom,
        icone: icone ?? this.icone,
        genre: genre ?? this.genre,
        prevu: prevu ?? this.prevu,
        ordre: ordre ?? this.ordre,
      );

  Map<String, Object?> versJson() => {'id': id, 'nom': nom, 'icone': icone, 'genre': genre.name, 'prevu': prevu, 'ordre': ordre};

  factory Calebasse.depuisJson(Map<String, Object?> j) => Calebasse(
        id: j['id'] as String,
        nom: j['nom'] as String,
        icone: j['icone'] as String,
        genre: Genre.values.byName(j['genre'] as String),
        prevu: j['prevu'] as int,
        ordre: j['ordre'] as int,
      );
}

enum TypeOperation { depense, revenu }

class Operation {
  const Operation({required this.id, required this.type, required this.montant, required this.date, this.calebasseId, this.note = ''});

  final String id;
  final TypeOperation type;
  final int montant;
  final DateTime date;
  final String? calebasseId;
  final String note;

  bool get estDepense => type == TypeOperation.depense;

  Map<String, Object?> versJson() => {
        'id': id,
        'type': type.name,
        'montant': montant,
        'date': date.toIso8601String(),
        'calebasse': calebasseId,
        'note': note,
      };

  factory Operation.depuisJson(Map<String, Object?> j) => Operation(
        id: j['id'] as String,
        type: TypeOperation.values.byName(j['type'] as String),
        montant: j['montant'] as int,
        date: DateTime.parse(j['date'] as String),
        calebasseId: j['calebasse'] as String?,
        note: (j['note'] as String?) ?? '',
      );
}

/// Une période de paie : du jour où le salaire tombe au suivant.
class Cycle {
  const Cycle({required this.id, required this.debut, required this.salaire, required this.repartition, this.depart = false});

  final String id;
  final DateTime debut;

  /// Le salaire reçu, ou pour un cycle de départ ce qui restait de la dernière paie.
  final int salaire;

  /// Premier cycle commencé entre deux paies, le jour où l'on a installé Boucle.
  final bool depart;

  /// Ce que chaque calebasse a reçu pour ce cycle (identifiant → francs).
  final Map<String, int> repartition;

  int get reparti => repartition.values.fold(0, (a, b) => a + b);

  Cycle copyWith({Map<String, int>? repartition, int? salaire}) =>
      Cycle(id: id, debut: debut, salaire: salaire ?? this.salaire, repartition: repartition ?? this.repartition, depart: depart);

  Map<String, Object?> versJson() => {
        'id': id,
        'debut': debut.toIso8601String(),
        'salaire': salaire,
        'repartition': repartition,
        if (depart) 'depart': true,
      };

  factory Cycle.depuisJson(Map<String, Object?> j) => Cycle(
        id: j['id'] as String,
        debut: DateTime.parse(j['debut'] as String),
        salaire: j['salaire'] as int,
        repartition: (j['repartition'] as Map).map((k, v) => MapEntry(k as String, v as int)),
        depart: j['depart'] == true,
      );
}

enum ChoixTheme { systeme, clair, sombre }

class Reglages {
  const Reglages({required this.salaireHabituel, required this.jourDePaie, this.prenom = '', this.theme = ChoixTheme.systeme});

  final int salaireHabituel;

  /// Jour du mois où le salaire tombe (1 à 31 ; un 31 devient le dernier jour des mois courts).
  final int jourDePaie;
  final String prenom;
  final ChoixTheme theme;

  Reglages copyWith({int? salaireHabituel, int? jourDePaie, String? prenom, ChoixTheme? theme}) => Reglages(
        salaireHabituel: salaireHabituel ?? this.salaireHabituel,
        jourDePaie: jourDePaie ?? this.jourDePaie,
        prenom: prenom ?? this.prenom,
        theme: theme ?? this.theme,
      );

  Map<String, Object?> versJson() => {'salaire': salaireHabituel, 'jour': jourDePaie, 'prenom': prenom, 'theme': theme.name};

  factory Reglages.depuisJson(Map<String, Object?> j) => Reglages(
        salaireHabituel: j['salaire'] as int,
        jourDePaie: j['jour'] as int,
        prenom: (j['prenom'] as String?) ?? '',
        theme: ChoixTheme.values.byName((j['theme'] as String?) ?? 'systeme'),
      );
}

class Donnees {
  const Donnees({this.reglages, this.calebasses = const [], this.cycles = const [], this.operations = const []});

  final Reglages? reglages;
  final List<Calebasse> calebasses;
  final List<Cycle> cycles;
  final List<Operation> operations;

  bool get configure => reglages != null && cycles.isNotEmpty;

  Donnees copyWith({Reglages? reglages, List<Calebasse>? calebasses, List<Cycle>? cycles, List<Operation>? operations}) => Donnees(
        reglages: reglages ?? this.reglages,
        calebasses: calebasses ?? this.calebasses,
        cycles: cycles ?? this.cycles,
        operations: operations ?? this.operations,
      );

  static const int version = 1;

  Map<String, Object?> versJson() => {
        'version': version,
        'reglages': reglages?.versJson(),
        'calebasses': [for (final c in calebasses) c.versJson()],
        'cycles': [for (final c in cycles) c.versJson()],
        'operations': [for (final o in operations) o.versJson()],
      };

  factory Donnees.depuisJson(Map<String, Object?> j) => Donnees(
        reglages: j['reglages'] == null ? null : Reglages.depuisJson((j['reglages'] as Map).cast<String, Object?>()),
        calebasses: [for (final c in (j['calebasses'] as List? ?? const [])) Calebasse.depuisJson((c as Map).cast<String, Object?>())],
        cycles: [for (final c in (j['cycles'] as List? ?? const [])) Cycle.depuisJson((c as Map).cast<String, Object?>())],
        operations: [for (final o in (j['operations'] as List? ?? const [])) Operation.depuisJson((o as Map).cast<String, Object?>())],
      );
}
