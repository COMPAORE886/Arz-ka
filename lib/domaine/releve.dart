/// Lire le relevé d'une banque ou d'un tableur : un texte CSV, dans l'un des formats courants en français.
/// Ce qui ne se comprend pas est refusé ligne par ligne, avec la raison : rien n'est deviné.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'calculs.dart';
import 'format.dart';
import 'modeles.dart';
import 'nom.dart';
import 'recherche.dart';
import 'regles.dart';
import 'verifications.dart';

/// Une ligne comprise. [montant] est positif quand l'argent entre, négatif quand il sort.
class LigneReleve {
  const LigneReleve(this.numero, this.date, this.libelle, this.montant);

  /// Sa place dans le fichier, pour la retrouver.
  final int numero;
  final DateTime date;
  final String libelle;
  final int montant;
}

class Releve {
  const Releve(this.lignes, this.refus);
  final List<LigneReleve> lignes;

  /// Les lignes non comprises : leur numéro et la raison.
  final List<(int, String)> refus;
}

enum EtatLigne {
  nouvelle(''),
  dejaNotee('ressemble à une opération déjà notée'),
  tropTot('déjà comptée dans le solde de départ'),
  future('pas encore arrivée');

  const EtatLigne(this.raison);
  final String raison;
}

const lignesMaxReleve = 5000;

Releve lireReleve(List<int> octets) {
  final lignes = _decouper(_texte(octets));
  // Les banques écrivent souvent leur nom et le numéro de compte avant les titres des colonnes.
  _Colonnes? colonnes;
  var titres = 0;
  for (; titres < math.min(lignes.length, 20); titres++) {
    colonnes = _Colonnes.de(lignes[titres].$2);
    if (colonnes != null) break;
  }
  if (colonnes == null) {
    throw const Refus('$nomApp ne trouve pas les titres des colonnes. Il faut une colonne «\u00A0Date\u00A0», et une colonne «\u00A0Montant\u00A0» ou deux colonnes «\u00A0Débit\u00A0» et «\u00A0Crédit\u00A0».');
  }
  if (lignes[titres].$2.any((c) => plat(c) == 'effet sur les comptes')) {
    throw const Refus('Ce fichier vient $deApp. Pour retrouver tes données sur un autre téléphone, utilise plutôt une sauvegarde.');
  }
  final suite = [for (final l in lignes.skip(titres + 1)) if (l.$2.any((c) => c.trim().isNotEmpty)) l];
  if (suite.length > lignesMaxReleve) throw const Refus('Ce fichier a plus de $lignesMaxReleve lignes. Découpe-le, par année par exemple.');
  final lues = <LigneReleve>[];
  final refus = <(int, String)>[];
  for (final (numero, cellules) in suite) {
    try {
      final l = colonnes.lire(numero, cellules);
      if (l != null) lues.add(l);
    } on FormatException catch (e) {
      refus.add((numero, e.message));
    }
  }
  if (lues.isEmpty) throw Refus(refus.isEmpty ? 'Ce fichier ne contient aucune opération.' : 'Aucune ligne n’a pu être lue. La ligne ${refus.first.$1}\u00A0: ${refus.first.$2}.');
  return Releve(lues, refus);
}

/// Pour chaque ligne, ce qu'Arzèka en sait déjà. Deux dépenses identiques le même jour comptent pour deux ;
/// une banque enregistre parfois un paiement un ou deux jours plus tard.
List<EtatLigne> comparerReleve(List<LigneReleve> lignes, Donnees d, Compte compte, DateTime maintenant) {
  final premier = premierJour(d);
  final debut = premier == null || compte.ouvertLe.isAfter(premier) ? jour(compte.ouvertLe) : premier;
  final demain = plusJours(maintenant, 1);
  final connues = <(DateTime, int), int>{};
  for (final o in d.operations) {
    surLesComptes(o, (id, v) {
      if (id == compte.id) connues.update((jour(o.date), v), (n) => n + 1, ifAbsent: () => 1);
    });
  }
  bool prendre(DateTime le, int montant) {
    final n = connues[(le, montant)] ?? 0;
    if (n > 0) connues[(le, montant)] = n - 1;
    return n > 0;
  }

  final etats = <EtatLigne?>[
    for (final l in lignes)
      if (!l.date.isBefore(demain)) EtatLigne.future else if (l.date.isBefore(debut)) EtatLigne.tropTot else if (prendre(jour(l.date), l.montant)) EtatLigne.dejaNotee else null,
  ];
  return [
    for (final (i, l) in lignes.indexed)
      etats[i] ?? (const [-1, 1, -2, 2].any((n) => prendre(plusJours(l.date, n), l.montant)) ? EtatLigne.dejaNotee : EtatLigne.nouvelle),
  ];
}

/// La calebasse habituelle de chaque libellé, d'après les dépenses passées.
Map<String, String> calebassesParLibelle(Donnees d) {
  final ouvertes = {for (final c in d.calebasses) if (!c.archivee) c.id};
  return {
    for (final o in d.operations.reversed)
      if (o.type == TypeOperation.depense && o.note.isNotEmpty && ouvertes.contains(o.calebasseId)) plat(o.note): o.calebasseId!,
  };
}

String _texte(List<int> octets) {
  final o = octets.length >= 3 && octets[0] == 0xEF && octets[1] == 0xBB && octets[2] == 0xBF ? octets.sublist(3) : octets;
  if (o.contains(0)) throw const Refus('Ce n’est pas un fichier CSV. Dans Excel, choisis «\u00A0Enregistrer sous\u00A0», puis «\u00A0CSV\u00A0».');
  try {
    return utf8.decode(o);
  } on FormatException {
    return latin1.decode(o); // Les vieux tableurs français.
  }
}

/// Le texte en lignes numérotées et en cellules, guillemets compris.
List<(int, List<String>)> _decouper(String texte) {
  final debut = texte.split('\n').take(20).join('\n');
  int combien(String s) => s.allMatches(debut).length;
  final separateur = [';', '\t', ','].reduce((a, b) => combien(b) > combien(a) ? b : a);
  final lignes = <(int, List<String>)>[];
  var cellules = <String>[];
  final b = StringBuffer();
  var entreGuillemets = false;
  var numero = 1, debutLigne = 1;
  void finirCellule() {
    cellules.add(b.toString().trim());
    b.clear();
  }

  for (var i = 0; i < texte.length; i++) {
    final c = texte[i];
    if (c == '\n') numero++;
    if (entreGuillemets) {
      if (c != '"') {
        b.write(c);
      } else if (i + 1 < texte.length && texte[i + 1] == '"') {
        b.write('"');
        i++;
      } else {
        entreGuillemets = false;
      }
    } else if (c == '"' && b.isEmpty) {
      entreGuillemets = true;
    } else if (c == separateur) {
      finirCellule();
    } else if (c == '\n') {
      finirCellule();
      lignes.add((debutLigne, cellules));
      cellules = [];
      debutLigne = numero;
    } else if (c != '\r') {
      b.write(c);
    }
  }
  if (b.isNotEmpty || cellules.isNotEmpty) {
    finirCellule();
    lignes.add((debutLigne, cellules));
  }
  return lignes;
}

class _Colonnes {
  const _Colonnes(this.date, this.libelle, this.montant, this.debit, this.credit);
  final int date;
  final int libelle;
  final int montant;
  final int debit;
  final int credit;

  static _Colonnes? de(List<String> titres) {
    final noms = [for (final t in titres) plat(t)];
    int trouver(List<String> mots, {String? sauf}) {
      for (final mot in mots) {
        final i = noms.indexWhere((n) => n.contains(mot) && (sauf == null || !n.contains(sauf)));
        if (i >= 0) return i;
      }
      return -1;
    }

    var date = trouver(const ['date'], sauf: 'valeur');
    if (date < 0) date = trouver(const ['date']);
    final debit = trouver(const ['debit', 'retrait']), credit = trouver(const ['credit', 'versement', 'depot']);
    final montant = trouver(const ['montant', 'amount', 'somme']);
    if (date < 0 || montant < 0 && (debit < 0 || credit < 0)) return null;
    return _Colonnes(date, trouver(const ['libelle', 'description', 'designation', 'motif', 'detail', 'intitule', 'note', 'operation'], sauf: 'date'), montant, debit, credit);
  }

  /// Null pour une ligne sans mouvement (un total, un report).
  LigneReleve? lire(int numero, List<String> cellules) {
    String cellule(int i) => i >= 0 && i < cellules.length ? cellules[i] : '';
    final deux = debit >= 0 && credit >= 0;
    final brut = deux ? '${cellule(debit)}${cellule(credit)}' : cellule(montant);
    if (brut.isEmpty && cellule(date).isEmpty) return null;
    final le = _date(cellule(date));
    final somme = deux ? (_montant(cellule(credit)) ?? 0).abs() - (_montant(cellule(debit)) ?? 0).abs() : (_montant(cellule(montant)) ?? 0);
    if (somme == 0) return null;
    // L'apostrophe qui désarme les formules ne fait pas partie du libellé.
    final libelle = cellule(this.libelle).replaceAll(RegExp(r'\s+'), ' ').replaceFirst(RegExp(r"^'(?=\s*[=+\-@])"), '');
    return LigneReleve(numero, le, libelle.length > 120 ? libelle.substring(0, 120) : libelle, somme);
  }
}

/// « 03/12/2026 », « 3-12-26 », « 2026-12-03 », avec ou sans heure. Sans heure, on range l'opération à midi.
DateTime _date(String s) {
  final fr = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4}|\d{2})\b').firstMatch(s);
  final iso = RegExp(r'^(\d{4})[/.\-](\d{1,2})[/.\-](\d{1,2})').firstMatch(s);
  if (fr == null && iso == null) throw FormatException(s.isEmpty ? 'sans date' : 'date «\u00A0$s\u00A0» incomprise');
  int n(Match m, int i) => int.parse(m[i]!);
  final (a, m, j) = iso != null ? (n(iso, 1), n(iso, 2), n(iso, 3)) : (n(fr!, 3), n(fr, 2), n(fr, 1));
  final heure = RegExp(r'\b([01]?\d|2[0-3]):([0-5]\d)').firstMatch(s);
  final d = DateTime(a < 100 ? 2000 + a : a, m, j, heure == null ? 12 : n(heure, 1), heure == null ? 0 : n(heure, 2));
  if (d.month != m || d.day != j) throw FormatException('date «\u00A0$s\u00A0» impossible');
  return d;
}

/// « -1 500 F », « 1.500,00 », « (1500) ». Le franc CFA n'a pas de centimes : une ligne qui en contient est refusée.
int? _montant(String brut) {
  var s = brut.replaceAll(RegExp(r'\s| | |FCFA|XOF|CFA|F', caseSensitive: false), '').replaceAll('−', '-');
  if (s.isEmpty || s == '-') return null;
  final negatif = s.startsWith('-') || s.endsWith('-') || s.startsWith('(') && s.endsWith(')');
  s = s.replaceAll(RegExp(r'^[-+(]|[-)]$'), '');
  final decimales = RegExp(r'[.,](\d{1,2})$').firstMatch(s);
  if (decimales != null) {
    if (int.parse(decimales[1]!) != 0) throw FormatException('«\u00A0$brut\u00A0» a des centimes');
    s = s.substring(0, decimales.start);
  }
  if (!RegExp(r'^\d+$|^\d{1,3}([.,]\d{3})+$').hasMatch(s)) throw FormatException('montant «\u00A0$brut\u00A0» incompris');
  final v = int.parse(s.replaceAll(RegExp('[.,]'), ''));
  if (v > 1000000000) throw FormatException('«\u00A0${fcfa(v)}\u00A0» est trop grand');
  return negatif ? -v : v;
}
