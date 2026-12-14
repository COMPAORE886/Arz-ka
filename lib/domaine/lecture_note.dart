/// Lire une note comme un ami attentif : un montant, un jour, une calebasse, une personne.
/// Des règles écrites, pas une intelligence artificielle. Arzèka propose, la personne décide.
library;

import 'dates.dart';
import 'modeles.dart';
import 'recherche.dart';
import 'releve.dart';

class LectureNote {
  const LectureNote({this.montant, this.date, this.genre, this.liens = const []});
  final int? montant;
  final DateTime? date;
  final GenreNote? genre;
  final List<Lien> liens;
}

const _semaine = {'lundi': 1, 'mardi': 2, 'mercredi': 3, 'jeudi': 4, 'vendredi': 5, 'samedi': 6, 'dimanche': 7};
const _mois = {
  'janvier': 1, 'fevrier': 2, 'mars': 3, 'avril': 4, 'mai': 5, 'juin': 6, //
  'juillet': 7, 'aout': 8, 'septembre': 9, 'octobre': 10, 'novembre': 11, 'decembre': 12,
};

LectureNote lireNote(String texte, Donnees d, DateTime maintenant) {
  final t = plat(texte).replaceAll('\u00A0', ' ');
  final date = _lireDate(t, d, maintenant);
  final montant = _lireMontant(t);
  return LectureNote(montant: montant, date: date, genre: _lireGenre(t, montant), liens: _lireLiens(t, d));
}

/// « 25 000 », « 25.000 F », « 25 mille », « 1,5 million ». Un petit nombre seul (un jour, une heure, une quantité) n'en est pas un.
int? _lireMontant(String t) {
  // Les dates et les heures partent d'abord : leurs chiffres ne sont pas de l'argent.
  final sansDates = t
      .replaceAll(RegExp(r'\b\d{1,2}[/.-]\d{1,2}([/.-]\d{2,4})?\b'), ' ')
      .replaceAll(RegExp('\\b\\d{1,2}(er)? (${_mois.keys.join('|')})( \\d{4})?\\b'), ' ')
      .replaceAll(RegExp(r'\b\d{1,2} ?h(eures?)?( ?\d{2})?\b'), ' ')
      .replaceAll(RegExp(r'\ble \d{1,2}(er)?\b'), ' ');
  final forme = RegExp(r'(?<![\d,.])(\d{1,3}(?:[ .]\d{3})+|\d+)(?:[,.](\d{1,2}))? ?(millions?|mille|k|f|fcfa|cfa|francs?)?(?![a-z\d])');
  int? meilleur;
  for (final m in forme.allMatches(sansDates)) {
    final entier = int.parse(m[1]!.replaceAll(RegExp(r'[ .]'), ''));
    final unite = m[3] ?? '';
    final facteur = unite.startsWith('million') ? 1000000 : (unite == 'mille' || unite == 'k' ? 1000 : 1);
    final decimales = m[2] == null ? 0 : int.parse(m[2]!.padRight(2, '0'));
    final valeur = entier * facteur + decimales * facteur ~/ 100;
    final annee = unite.isEmpty && m[1]!.length == 4 && entier >= 2000 && entier < 2100;
    if (annee || valeur > 999999999 || (unite.isEmpty && (valeur < 100 || m[1]!.length >= 8))) continue;
    if (meilleur == null || valeur > meilleur) meilleur = valeur;
  }
  return meilleur == 0 ? null : meilleur;
}

DateTime? _lireDate(String t, Donnees d, DateTime maintenant) {
  final auj = jour(maintenant);
  DateTime? valide(int annee, int mois, int leJour) => mois < 1 || mois > 12 || leJour < 1 || leJour > joursDansLeMois(annee, mois) ? null : DateTime(annee, mois, leJour);
  bool mot(String m) => RegExp('\\b$m\\b').hasMatch(t);

  final chiffres = RegExp(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b').firstMatch(t);
  if (chiffres != null) {
    final an = chiffres[3] == null ? null : int.parse(chiffres[3]!);
    final annee = an == null ? auj.year : (an < 100 ? 2000 + an : an);
    final x = valide(annee, int.parse(chiffres[2]!), int.parse(chiffres[1]!));
    if (x != null) return an == null && ecartJours(x, auj) > 60 ? DateTime(annee + 1, x.month, x.day) : x;
  }
  final enLettres = RegExp('\\b(\\d{1,2})(?:er)? (${_mois.keys.join('|')})(?: (\\d{4}))?\\b').firstMatch(t);
  if (enLettres != null) {
    final annee = enLettres[3] == null ? auj.year : int.parse(enLettres[3]!);
    final x = valide(annee, _mois[enLettres[2]]!, int.parse(enLettres[1]!));
    if (x != null) return enLettres[3] == null && ecartJours(x, auj) > 60 ? DateTime(annee + 1, x.month, x.day) : x;
  }
  if (mot('apres-demain') || mot('apres demain')) return plusJours(auj, 2);
  if (mot('demain')) return plusJours(auj, 1);
  if (mot('avant-hier')) return plusJours(auj, -2);
  if (mot('hier')) return plusJours(auj, -1);
  if (mot("aujourd'hui")) return auj;
  final dans = RegExp(r'\bdans (un|une|deux|trois|\d{1,2}) (jours?|semaines?|mois)\b').firstMatch(t);
  if (dans != null) {
    final n = const {'un': 1, 'une': 1, 'deux': 2, 'trois': 3}[dans[1]] ?? int.parse(dans[1]!);
    return dans[2] == 'mois' ? plusMois(auj, n) : plusJours(auj, dans[2]!.startsWith('semaine') ? 7 * n : n);
  }
  if (mot('fin du mois')) return DateTime(auj.year, auj.month + 1, 0);
  final paie = d.reglages?.jourDePaie;
  if (paie != null && RegExp(r'\b(a la|jour de|prochaine|apres la) paie\b').hasMatch(t)) return paieSuivante(auj, paie);
  for (final e in _semaine.entries) {
    if (!mot(e.key)) continue;
    if (RegExp('\\b${e.key} (dernier|passe)\\b').hasMatch(t)) return plusJours(auj, -((auj.weekday - e.value - 1) % 7 + 1));
    return plusJours(auj, (e.value - auj.weekday - 1) % 7 + 1);
  }
  final le = RegExp(r'\ble (\d{1,2})(?:er)?\b').firstMatch(t);
  if (le != null) {
    final q = int.parse(le[1]!);
    if (q < 1 || q > 31) return null;
    final ceMois = valide(auj.year, auj.month, q);
    if (ceMois != null && !ceMois.isBefore(auj)) return ceMois;
    return plusMois(DateTime(auj.year, auj.month), 1, quantieme: q);
  }
  return null;
}

GenreNote? _lireGenre(String t, int? montant) {
  bool un(String mots) => RegExp('\\b($mots)\\b').hasMatch(t);
  if (un('heures? sup|heures? supplementaires?|absence|absente?|conge|conges|bulletin|fiche de paie|prime|pointage|chef|employeur|astreinte|garde de nuit')) return GenreNote.travail;
  if (montant != null) {
    if (un("recevoir|rendre|rend|rendra|me doit|rembourser?a?|toucher|encaisser|cagnotte|vendre|va m'envoyer|verser?a?")) return GenreNote.rentree;
    return GenreNote.depense;
  }
  if (un('appeler|rappeler|demander|verifier|penser|passer|aller|chercher|comparer|payer|acheter|envoyer|negocier')) return GenreNote.rappel;
  return null;
}

List<Lien> _lireLiens(String t, Donnees d) {
  final liens = <Lien>{};

  /// Le nom entier, ou à défaut un de ses mots assez long pour ne pas se tromper (« Caisse populaire » pour « la caisse »).
  bool evoque(String nom) => cite(t, nom) || plat(nom).split(RegExp(r'[^a-z0-9]+')).any((m) => m.length >= 4 && !_motsVides.contains(m) && cite(t, m));

  for (final o in d.objectifs.where((o) => !o.clos)) {
    if (evoque(o.nom)) liens.add(Lien(CibleLien.objectif, o.id));
  }
  for (final x in d.dettes.where((x) => !x.close)) {
    if (evoque(x.avec)) liens.add(Lien(CibleLien.dette, x.id));
  }
  for (final x in d.tontines.where((x) => !x.close)) {
    if (evoque(x.nom)) liens.add(Lien(CibleLien.tontine, x.id));
  }
  for (final e in d.echeances.where((e) => e.active)) {
    if (evoque(e.libelle)) liens.add(Lien(CibleLien.echeance, e.id));
  }
  final ouvertes = d.calebasses.where((c) => !c.archivee);
  final calebasse = ouvertes.where((c) => evoque(c.nom)).firstOrNull?.id ??
      // « Essence » est un sous-point : la calebasse est celle qui le contient.
      d.sousPoints.where((x) => !x.archive && ouvertes.any((c) => c.id == x.calebasseId) && evoque(x.nom)).firstOrNull?.calebasseId ??
      // « Du riz chez Issa » : déjà dépensé sous ce libellé, donc dans cette calebasse.
      calebassesParLibelle(d).entries.where((e) => e.key.length >= 4 && cite(t, e.key)).firstOrNull?.value;
  if (calebasse != null) liens.add(Lien(CibleLien.calebasse, calebasse));
  return liens.toList();
}

/// Des mots trop courants pour désigner à eux seuls une dette, un objectif ou une calebasse.
const _motsVides = {
  ...{'pour', 'avec', 'sans', 'chez', 'dans', 'mois', 'jour', 'jours', 'tous', 'tout', 'cote', 'mise', 'part', 'frais', 'petit', 'petite', 'grand', 'grande'},
  ...{'tontine', 'dette', 'argent', 'compte', 'payer', 'maison', 'facture', 'chaque', 'nouvelle', 'nouveau', 'neuf', 'neuve', 'achat', 'fonds', 'autre', 'autres'},
};
