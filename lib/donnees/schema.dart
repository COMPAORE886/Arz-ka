/// Les tables de la base. Une migration livrée ne se modifie plus : on en ajoute une nouvelle à la suite.
/// Les montants sont des entiers, les dates du texte ISO 8601 à l'heure locale (leur ordre est celui du temps).
library;

import '../domaine/modeles.dart';

/// La migration n° i fait passer la base de la version i à i + 1 (PRAGMA user_version).
const migrations = [
  '''
CREATE TABLE reglages (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  devise TEXT NOT NULL DEFAULT 'XOF',
  contenu TEXT NOT NULL CHECK (json_valid(contenu))
) STRICT;

CREATE TABLE comptes (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL CHECK (nom <> ''),
  type TEXT NOT NULL,
  solde_initial INTEGER NOT NULL,
  ouvert_le TEXT NOT NULL,
  ordre INTEGER NOT NULL,
  archive INTEGER NOT NULL CHECK (archive IN (0, 1))
) STRICT;

CREATE TABLE calebasses (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL CHECK (nom <> ''),
  icone TEXT NOT NULL,
  genre TEXT NOT NULL,
  prevu INTEGER NOT NULL CHECK (prevu >= 0),
  ordre INTEGER NOT NULL,
  archivee INTEGER NOT NULL CHECK (archivee IN (0, 1))
) STRICT;

CREATE TABLE cycles (
  id TEXT PRIMARY KEY,
  debut TEXT NOT NULL,
  apport INTEGER NOT NULL,
  depart INTEGER NOT NULL CHECK (depart IN (0, 1))
) STRICT;

CREATE TABLE repartitions (
  cycle TEXT NOT NULL REFERENCES cycles (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  calebasse TEXT NOT NULL REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  montant INTEGER NOT NULL CHECK (montant >= 0),
  PRIMARY KEY (cycle, calebasse)
) STRICT, WITHOUT ROWID;

CREATE TABLE modeles (
  id TEXT PRIMARY KEY,
  employeur TEXT NOT NULL,
  rubriques TEXT NOT NULL CHECK (json_valid(rubriques)),
  actif INTEGER NOT NULL CHECK (actif IN (0, 1))
) STRICT;

CREATE TABLE fiches (
  id TEXT PRIMARY KEY,
  modele TEXT REFERENCES modeles (id) ON DELETE SET NULL DEFERRABLE INITIALLY DEFERRED,
  employeur TEXT NOT NULL,
  mois TEXT NOT NULL,
  prevue_le TEXT NOT NULL,
  rubriques TEXT NOT NULL CHECK (json_valid(rubriques)),
  net_declare INTEGER CHECK (net_declare >= 0),
  soldee INTEGER NOT NULL CHECK (soldee IN (0, 1))
) STRICT;

CREATE TABLE echeances (
  id TEXT PRIMARY KEY,
  libelle TEXT NOT NULL,
  montant INTEGER NOT NULL CHECK (montant > 0),
  rythme TEXT NOT NULL,
  debut TEXT NOT NULL,
  fin TEXT,
  revenu INTEGER NOT NULL CHECK (revenu IN (0, 1)),
  calebasse TEXT REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  compte TEXT REFERENCES comptes (id) DEFERRABLE INITIALLY DEFERRED,
  ignorees TEXT NOT NULL CHECK (json_valid(ignorees)),
  active INTEGER NOT NULL CHECK (active IN (0, 1))
) STRICT;

CREATE TABLE objectifs (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL,
  icone TEXT NOT NULL,
  cible INTEGER NOT NULL CHECK (cible > 0),
  cree_le TEXT NOT NULL,
  pour TEXT,
  priorite INTEGER NOT NULL,
  clos INTEGER NOT NULL CHECK (clos IN (0, 1))
) STRICT;

CREATE TABLE allocations (
  id TEXT PRIMARY KEY,
  objectif TEXT NOT NULL REFERENCES objectifs (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  montant INTEGER NOT NULL CHECK (montant <> 0),
  date TEXT NOT NULL
) STRICT;

CREATE TABLE dettes (
  id TEXT PRIMARY KEY,
  avec TEXT NOT NULL,
  sens TEXT NOT NULL CHECK (sens IN ('jeDois', 'onMeDoit')),
  capital INTEGER NOT NULL CHECK (capital > 0),
  debut TEXT NOT NULL,
  taux INTEGER NOT NULL CHECK (taux >= 0),
  mensualite INTEGER CHECK (mensualite > 0),
  premiere_echeance TEXT,
  calebasse TEXT REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  note TEXT NOT NULL,
  close INTEGER NOT NULL CHECK (close IN (0, 1))
) STRICT;

CREATE TABLE tontines (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL,
  cotisation INTEGER NOT NULL CHECK (cotisation > 0),
  rythme TEXT NOT NULL,
  debut TEXT NOT NULL,
  parts INTEGER NOT NULL CHECK (parts >= 2),
  mon_tour INTEGER NOT NULL CHECK (mon_tour BETWEEN 1 AND parts),
  deja_mis INTEGER NOT NULL CHECK (deja_mis >= 0),
  deja_recu INTEGER NOT NULL CHECK (deja_recu >= 0),
  calebasse TEXT REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  close INTEGER NOT NULL CHECK (close IN (0, 1))
) STRICT;

CREATE TABLE operations (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL,
  montant INTEGER NOT NULL CHECK (montant > 0),
  date TEXT NOT NULL,
  compte TEXT NOT NULL REFERENCES comptes (id) DEFERRABLE INITIALLY DEFERRED,
  vers_compte TEXT REFERENCES comptes (id) DEFERRABLE INITIALLY DEFERRED,
  frais INTEGER NOT NULL CHECK (frais >= 0),
  interets INTEGER NOT NULL CHECK (interets BETWEEN 0 AND montant),
  entrant INTEGER NOT NULL CHECK (entrant IN (0, 1)),
  calebasse TEXT REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  note TEXT NOT NULL,
  fiche TEXT REFERENCES fiches (id) DEFERRABLE INITIALLY DEFERRED,
  dette TEXT REFERENCES dettes (id) DEFERRABLE INITIALLY DEFERRED,
  tontine TEXT REFERENCES tontines (id) DEFERRABLE INITIALLY DEFERRED,
  origine TEXT REFERENCES operations (id) DEFERRABLE INITIALLY DEFERRED,
  echeance TEXT REFERENCES echeances (id) DEFERRABLE INITIALLY DEFERRED,
  echeance_date TEXT,
  CHECK ((type = 'transfert') = (vers_compte IS NOT NULL)),
  CHECK (vers_compte IS NULL OR vers_compte <> compte),
  CHECK (type <> 'dette' OR dette IS NOT NULL),
  CHECK (type <> 'tontine' OR tontine IS NOT NULL)
) STRICT;

CREATE INDEX operations_par_date ON operations (date DESC);

-- Une échéance, un tour de tontine ou une mensualité ne se confirme qu'une fois.
CREATE UNIQUE INDEX echeance_unique ON operations (COALESCE(echeance, tontine, dette), echeance_date) WHERE echeance_date IS NOT NULL;

CREATE TABLE ventilations (
  operation TEXT NOT NULL REFERENCES operations (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  calebasse TEXT NOT NULL REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  montant INTEGER NOT NULL CHECK (montant > 0),
  PRIMARY KEY (operation, calebasse)
) STRICT, WITHOUT ROWID;

CREATE TABLE scenarios (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL,
  mois INTEGER NOT NULL CHECK (mois BETWEEN 1 AND 60),
  salaire INTEGER NOT NULL,
  depenses INTEGER NOT NULL,
  inflation INTEGER NOT NULL,
  charge_en_plus INTEGER NOT NULL,
  achat INTEGER NOT NULL,
  achat_mois INTEGER NOT NULL
) STRICT;

CREATE TABLE pieces (
  id TEXT PRIMARY KEY,
  nom TEXT NOT NULL,
  type_mime TEXT NOT NULL,
  taille INTEGER NOT NULL,
  operation TEXT REFERENCES operations (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  fiche TEXT REFERENCES fiches (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED
) STRICT;

CREATE TABLE contenus (
  piece TEXT PRIMARY KEY REFERENCES pieces (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  octets BLOB NOT NULL
) STRICT;
''',
  // 1.2 : le carnet. Les liens et l'opération née d'une note restent écrits même si leur cible s'efface :
  // « Annuler » la ramène, et le lien avec elle.
  '''
CREATE TABLE notes (
  id TEXT PRIMARY KEY,
  date TEXT NOT NULL,
  genre TEXT NOT NULL,
  texte TEXT NOT NULL CHECK (texte <> ''),
  montant INTEGER CHECK (montant > 0),
  faite INTEGER NOT NULL CHECK (faite IN (0, 1)),
  liens TEXT NOT NULL CHECK (json_valid(liens)),
  operation TEXT,
  cree_le TEXT NOT NULL
) STRICT;

CREATE INDEX notes_par_date ON notes (date);
''',
  // 1.3 : les sous-points d'une calebasse.
  '''
CREATE TABLE sous_points (
  id TEXT PRIMARY KEY,
  calebasse TEXT NOT NULL REFERENCES calebasses (id) DEFERRABLE INITIALLY DEFERRED,
  nom TEXT NOT NULL CHECK (nom <> ''),
  prevu INTEGER NOT NULL CHECK (prevu >= 0),
  ordre INTEGER NOT NULL,
  archive INTEGER NOT NULL CHECK (archive IN (0, 1))
) STRICT;

ALTER TABLE operations ADD COLUMN sous_point TEXT REFERENCES sous_points (id) DEFERRABLE INITIALLY DEFERRED;
''',
];

/// Le lien entre une liste de [Donnees] et sa table : les colonnes portent le nom des clés JSON.
class TableDe<T> {
  const TableDe(this.nom, this.colonnes, this.liste, this.id, this.versJson, this.depuisJson, {this.enfants, this.parts});

  final String nom;
  final List<String> colonnes;
  final List<T> Function(Donnees) liste;
  final String Function(T) id;
  final Map<String, Object?> Function(T) versJson;
  final T Function(Map<String, Object?>) depuisJson;

  /// Table des montants par calebasse : (nom, colonne parente, clé JSON).
  final (String, String, String)? enfants;
  final Map<String, int> Function(T)? parts;
}

final List<TableDe<Object?>> tables = [
  _t<Compte>('comptes', ['id', 'nom', 'type', 'solde_initial', 'ouvert_le', 'ordre', 'archive'], (d) => d.comptes, (x) => x.id, (x) => x.versJson(), Compte.depuisJson),
  _t<Calebasse>('calebasses', ['id', 'nom', 'icone', 'genre', 'prevu', 'ordre', 'archivee'], (d) => d.calebasses, (x) => x.id, (x) => x.versJson(), Calebasse.depuisJson),
  _t<SousPoint>('sous_points', ['id', 'calebasse', 'nom', 'prevu', 'ordre', 'archive'], (d) => d.sousPoints, (x) => x.id, (x) => x.versJson(), SousPoint.depuisJson),
  _t<Cycle>('cycles', ['id', 'debut', 'apport', 'depart'], (d) => d.cycles, (x) => x.id, (x) => x.versJson(), Cycle.depuisJson,
      enfants: ('repartitions', 'cycle', 'repartition'), parts: (x) => x.repartition),
  _t<ModelePaie>('modeles', ['id', 'employeur', 'rubriques', 'actif'], (d) => d.modeles, (x) => x.id, (x) => x.versJson(), ModelePaie.depuisJson),
  _t<Fiche>('fiches', ['id', 'modele', 'employeur', 'mois', 'prevue_le', 'rubriques', 'net_declare', 'soldee'], (d) => d.fiches, (x) => x.id, (x) => x.versJson(), Fiche.depuisJson),
  _t<Echeance>('echeances', ['id', 'libelle', 'montant', 'rythme', 'debut', 'fin', 'revenu', 'calebasse', 'compte', 'ignorees', 'active'], (d) => d.echeances, (x) => x.id,
      (x) => x.versJson(), Echeance.depuisJson),
  _t<Objectif>('objectifs', ['id', 'nom', 'icone', 'cible', 'cree_le', 'pour', 'priorite', 'clos'], (d) => d.objectifs, (x) => x.id, (x) => x.versJson(), Objectif.depuisJson),
  _t<Allocation>('allocations', ['id', 'objectif', 'montant', 'date'], (d) => d.allocations, (x) => x.id, (x) => x.versJson(), Allocation.depuisJson),
  _t<Dette>('dettes', ['id', 'avec', 'sens', 'capital', 'debut', 'taux', 'mensualite', 'premiere_echeance', 'calebasse', 'note', 'close'], (d) => d.dettes, (x) => x.id,
      (x) => x.versJson(), Dette.depuisJson),
  _t<Tontine>('tontines', ['id', 'nom', 'cotisation', 'rythme', 'debut', 'parts', 'mon_tour', 'deja_mis', 'deja_recu', 'calebasse', 'close'], (d) => d.tontines, (x) => x.id, (x) => x.versJson(),
      Tontine.depuisJson),
  _t<Operation>(
      'operations',
      [
        'id', 'type', 'montant', 'date', 'compte', 'vers_compte', 'frais', 'interets', 'entrant', 'calebasse', //
        'note', 'fiche', 'dette', 'tontine', 'origine', 'echeance', 'echeance_date',
        // « sous_point » est ajouté par ALTER TABLE : il arrive en dernière colonne, l'ordre de cette liste le suit.
        'sous_point',
      ],
      (d) => d.operations,
      (x) => x.id,
      (x) => x.versJson(),
      Operation.depuisJson,
      enfants: ('ventilations', 'operation', 'parts'),
      parts: (x) => x.parts),
  _t<Scenario>('scenarios', ['id', 'nom', 'mois', 'salaire', 'depenses', 'inflation', 'charge_en_plus', 'achat', 'achat_mois'], (d) => d.scenarios, (x) => x.id, (x) => x.versJson(),
      Scenario.depuisJson),
  _t<Piece>('pieces', ['id', 'nom', 'type_mime', 'taille', 'operation', 'fiche'], (d) => d.pieces, (x) => x.id, (x) => x.versJson(), Piece.depuisJson),
  _t<NoteFinanciere>('notes', ['id', 'date', 'genre', 'texte', 'montant', 'faite', 'liens', 'operation', 'cree_le'], (d) => d.notes, (x) => x.id, (x) => x.versJson(),
      NoteFinanciere.depuisJson),
];

TableDe<Object?> _t<T>(
  String nom,
  List<String> colonnes,
  List<T> Function(Donnees) liste,
  String Function(T) id,
  Map<String, Object?> Function(T) versJson,
  T Function(Map<String, Object?>) depuisJson, {
  (String, String, String)? enfants,
  Map<String, int> Function(T)? parts,
}) =>
    TableDe<Object?>(nom, colonnes, liste, (x) => id(x as T), (x) => versJson(x as T), depuisJson,
        enfants: enfants, parts: parts == null ? null : (x) => parts(x as T));
