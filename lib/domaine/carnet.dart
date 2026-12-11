/// Le carnet : des notes datées, qui peuvent annoncer de l'argent et se relier à tout le reste de Boucle.
library;

import 'plan.dart';

enum GenreNote {
  note('Note', 'Un prix, une idée, une décision.'),
  rappel('À faire', 'Un geste à ne pas oublier ce jour-là.'),
  depense('Dépense prévue', 'Elle compte dans ce qui arrive et dans ton calendrier.'),
  rentree('Argent attendu', 'Il compte dans ce qui arrive, jamais avant d’être reçu.'),
  travail('Au travail', 'Heures en plus, absence, prime promise\u00A0: à retrouver sur ton bulletin.');

  const GenreNote(this.libelle, this.explication);
  final String libelle;
  final String explication;

  bool get argent => this == depense || this == rentree;
}

/// Les choses de Boucle qu'un lien peut désigner.
enum CibleLien { calebasse, compte, operation, objectif, dette, tontine, echeance, fiche }

/// Un lien vers une chose de Boucle. Si elle disparaît, le lien ne montre plus rien, et revient avec elle.
class Lien {
  const Lien(this.cible, this.id);
  final CibleLien cible;
  final String id;

  String get cle => '${cible.name}:$id';

  static Lien? depuisCle(String cle) {
    final i = cle.indexOf(':');
    final cible = i < 0 ? null : CibleLien.values.where((c) => c.name == cle.substring(0, i)).firstOrNull;
    return cible == null ? null : Lien(cible, cle.substring(i + 1));
  }

  @override
  bool operator ==(Object other) => other is Lien && other.cible == cible && other.id == id;

  @override
  int get hashCode => Object.hash(cible, id);

  @override
  String toString() => cle;
}

class NoteFinanciere {
  const NoteFinanciere({
    required this.id,
    required this.date,
    required this.genre,
    required this.texte,
    required this.creeLe,
    this.montant,
    this.faite = false,
    this.liens = const [],
    this.operationId,
  });

  final String id;

  /// Le jour concerné, passé ou à venir.
  final DateTime date;
  final GenreNote genre;
  final String texte;
  final int? montant;

  /// Cochée à la main, ou abandonnée.
  final bool faite;
  final List<Lien> liens;

  /// L'opération née de cette note quand l'argent a vraiment bougé. Effacée, elle rend la note à ce qui arrive.
  final String? operationId;
  final DateTime creeLe;

  /// Cette note annonce-t-elle un mouvement d'argent ?
  bool get prevoit => genre.argent && montant != null;
  String? idDe(CibleLien cible) => liens.where((l) => l.cible == cible).firstOrNull?.id;

  NoteFinanciere copyWith({DateTime? date, GenreNote? genre, String? texte, int? Function()? montant, bool? faite, List<Lien>? liens, String? Function()? operationId}) =>
      NoteFinanciere(
        id: id,
        date: date ?? this.date,
        genre: genre ?? this.genre,
        texte: texte ?? this.texte,
        creeLe: creeLe,
        montant: montant == null ? this.montant : montant(),
        faite: faite ?? this.faite,
        liens: liens ?? this.liens,
        operationId: operationId == null ? this.operationId : operationId(),
      );

  Map<String, Object?> versJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'genre': genre.name,
        'texte': texte,
        'montant': montant,
        'faite': faite,
        'liens': [for (final l in liens) l.cle],
        'operation': operationId,
        'cree_le': creeLe.toIso8601String(),
      };

  factory NoteFinanciere.depuisJson(Map<String, Object?> j) => NoteFinanciere(
        id: j['id'] as String,
        date: DateTime.parse(j['date'] as String),
        genre: GenreNote.values.byName(j['genre'] as String),
        texte: j['texte'] as String,
        montant: j['montant'] as int?,
        faite: vrai(j['faite']),
        liens: [for (final l in listeJson(j['liens'])) ?Lien.depuisCle(l as String)],
        operationId: j['operation'] as String?,
        creeLe: DateTime.parse(j['cree_le'] as String),
      );
}
