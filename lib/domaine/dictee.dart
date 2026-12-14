/// Noter à la voix : « deux mille cinq cents au marché et trois mille d'essence hier ».
/// Des règles écrites, sans intelligence artificielle et sans réseau. Arzèka montre ce qu'il a compris ; la personne valide.
library;

import 'calculs.dart';
import 'lecture_note.dart';
import 'modeles.dart';
import 'recherche.dart';
import 'releve.dart';
import 'verifications.dart';

const _unites = {
  'zero': 0, 'un': 1, 'une': 1, 'deux': 2, 'trois': 3, 'quatre': 4, 'cinq': 5, 'six': 6, 'sept': 7, 'huit': 8, 'neuf': 9, //
  'dix': 10, 'onze': 11, 'douze': 12, 'treize': 13, 'quatorze': 14, 'quinze': 15, 'seize': 16,
  'vingt': 20, 'vingts': 20, 'trente': 30, 'quarante': 40, 'cinquante': 50, 'soixante': 60,
  // On les entend aussi, d'un pays francophone à l'autre.
  'septante': 70, 'huitante': 80, 'octante': 80, 'nonante': 90,
};
const _multiples = {'cent': 100, 'cents': 100, 'mille': 1000, 'milles': 1000, 'million': 1000000, 'millions': 1000000};

/// La valeur d'une suite de mots : « deux mille cinq cents » vaut 2 500, « quatre-vingt-dix » 90.
int? valeurEnLettres(String mots) {
  final liste = plat(mots).split(RegExp(r'[\s-]+')).where((m) => m.isNotEmpty && m != 'et').toList();
  if (liste.isEmpty) return null;
  var total = 0, courant = 0;
  String? avant;
  for (final m in liste) {
    if (_unites[m] case final v?) {
      // « quatre-vingt » : quatre fois vingt.
      courant = (v == 20 && avant == 'quatre') ? courant - 4 + 80 : courant + v;
    } else if (_multiples[m] case final x?) {
      if (x == 100) {
        courant = (courant == 0 ? 1 : courant) * 100;
      } else {
        total += (courant == 0 ? 1 : courant) * x;
        courant = 0;
      }
    } else {
      return null;
    }
    avant = m;
  }
  return total + courant;
}

final _mot = '(?:${[..._unites.keys, ..._multiples.keys].join('|')})';

/// Une suite de nombres écrits en lettres, liés par des espaces ou des traits d'union. « Et » ne lie que
/// « vingt et un » ou « soixante et onze » : « trois mille et deux mille » restent deux sommes.
final _suite = RegExp(
  '(?<![\\p{L}])$_mot(?:(?:[\\s-]+|(?<=(?:vingt|trente|quarante|cinquante|soixante))\\s+et\\s+(?=(?:un|une|onze)(?![\\p{L}])))$_mot)*(?![\\p{L}])',
  unicode: true,
  caseSensitive: false,
);

/// Remplace les nombres dits en lettres par leurs chiffres. « Un » seul reste un mot : « un pain » n'est pas une somme.
String chiffresDesMots(String texte) => texte.replaceAllMapped(_suite, (m) {
      final mots = m[0]!;
      if (RegExp(r'^(un|une)$', caseSensitive: false).hasMatch(mots.trim())) return mots;
      final v = valeurEnLettres(mots);
      return v == null ? mots : '$v';
    });

enum EtatLigne { prete, sansMontant, futur, tropTot }

/// Une ligne comprise dans ce qui a été dit.
class LigneDictee {
  const LigneDictee({
    required this.texte,
    required this.libelle,
    this.montant,
    required this.date,
    this.revenu = false,
    this.calebasseId,
    this.sousPointId,
    this.compteId,
    this.etat = EtatLigne.prete,
  });

  /// Le morceau de phrase d'où elle vient, tel qu'il a été entendu.
  final String texte;
  final String libelle;
  final int? montant;
  final DateTime date;
  final bool revenu;
  final String? calebasseId;
  final String? sousPointId;
  final String? compteId;
  final EtatLigne etat;

  bool get prete => etat == EtatLigne.prete && montant != null && (revenu || calebasseId != null);

  /// [date] doit déjà être un jour permis (vécu, et connu d'Arzèka) : la feuille ne propose que ceux-là.
  LigneDictee copyWith({String? libelle, int? montant, DateTime? date, bool? revenu, String? Function()? calebasseId, String? Function()? sousPointId, String? Function()? compteId}) => LigneDictee(
        texte: texte,
        libelle: libelle ?? this.libelle,
        montant: montant ?? this.montant,
        date: date ?? this.date,
        revenu: revenu ?? this.revenu,
        calebasseId: calebasseId == null ? this.calebasseId : calebasseId(),
        sousPointId: sousPointId == null ? this.sousPointId : sousPointId(),
        compteId: compteId == null ? this.compteId : compteId(),
        etat: (montant ?? this.montant) == null
            ? EtatLigne.sansMontant
            : date != null || etat == EtatLigne.sansMontant
                ? EtatLigne.prete
                : etat,
      );
}

/// Des bornes de mot qui connaissent les lettres accentuées (« \\b » s'arrête aux lettres sans accent).
const _avant = r"(?<![\p{L}\d])", _apres = r"(?![\p{L}\d])";

final _revenus = RegExp(
  "$_avant(recu|reçu|recue|reçue|gagne|gagné|touche|touché|vendu|encaisse|encaissé|on m'a (donne|donné|envoye|envoyé|rendu|rembourse|remboursé|paye|payé))$_apres",
  caseSensitive: false,
  unicode: true,
);

/// Les mots qui disent l'action et non la chose : ils ne font pas le libellé.
final _bavardage = RegExp(
  "$_avant(j'?ai|j|ai|depense|dépensé|depensee|dépensée|paye|payé|payee|payée|achete|acheté|achetee|achetée|mis|donne|donné|pris|recu|reçu|recue|reçue|gagne|gagné|touche|touché|vendu|encaisse|encaissé|on m'a|m'a|envoye|envoyé|rendu|rembourse|remboursé|"
  r"francs?|fcfa|cfa|f|hier|avant-hier|avant hier|aujourd'hui|ce matin|ce soir|cet apres-midi|cet après-midi|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|dernier|passe|passé|"
  "avec|par|sur|en|orange money|moov money|orange|moov|especes|espèces|cash|liquide|la banque|banque)$_apres",
  caseSensitive: false,
  unicode: true,
);

/// Les petits mots qui restent au début ou à la fin d'un libellé : « au », « de », « d' ».
final _petitsMots = RegExp(
  "^(?:(?:pour|de|du|des|au|aux|a|à|la|le|les|un|une|mon|ma|mes|et|puis)(?:\\s+|\$)|d'|l')+|(?:\\s+(?:pour|de|du|des|au|aux|a|à|la|le|les|et|puis|d'|l'))+\$",
  caseSensitive: false,
);

/// Lit ce qui a été dit et en fait des lignes à vérifier. Une phrase peut contenir plusieurs dépenses : « et », « puis »,
/// une virgule ou un point les séparent. Un morceau sans somme rejoint le suivant : « pain et lait, mille ».
List<LigneDictee> lireDictee(String dit, Donnees d, DateTime maintenant) {
  // « 2000 » dit à voix haute est une somme, pas une année : on l'écrit « 2 000 » avant de lire.
  final texte = chiffresDesMots(dit.toLowerCase().replaceAll('’', "'"))
      .replaceAllMapped(RegExp(r'(?<![\d.,])\d{4,9}(?![\d.,])'), (m) => m[0]!.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ')).replaceAll('\u00A0', ' ');
  final morceaux = texte.split(RegExp(r'\s*(?:[,;.!?]|\bet\b|\bpuis\b|\bensuite\b)\s*')).map((m) => m.trim()).where((m) => m.isNotEmpty).toList();
  // Les morceaux sans somme se collent à celui qui suit (ou au dernier, s'ils sont à la fin).
  final groupes = <String>[];
  var enAttente = '';
  for (final m in morceaux) {
    final avec = enAttente.isEmpty ? m : '$enAttente et $m';
    if (lireNote(m, d, maintenant).montant == null) {
      enAttente = avec;
    } else {
      groupes.add(avec);
      enAttente = '';
    }
  }
  if (enAttente.isNotEmpty) groupes.isEmpty ? groupes.add(enAttente) : groupes[groupes.length - 1] = '${groupes.last} et $enAttente';

  final auj = jour(maintenant), debut = premierJour(d);
  final habitudes = calebassesParLibelle(d);
  return [
    for (final g in groupes)
      () {
        final lu = lireNote(g, d, maintenant);
        final revenu = _revenus.hasMatch(g);
        final libelle = _libelle(g);
        final cle = plat(libelle).trim();
        final calebasse = revenu
            ? null
            : lu.liens.where((l) => l.cible == CibleLien.calebasse).firstOrNull?.id ??
                habitudes[cle] ??
                // « Essence » : une dépense déjà notée « Essence pour la moto » dit où la ranger.
                (cle.length < 4 ? null : habitudes.entries.where((e) => cite(e.key, cle)).firstOrNull?.value);
        final date = lu.date ?? auj;
        return LigneDictee(
          texte: g,
          libelle: libelle,
          montant: lu.montant,
          date: date,
          revenu: revenu,
          calebasseId: calebasse,
          sousPointId: revenu ? null : sousPointDevine(d, calebasse, libelle)?.id,
          compteId: _compte(d, g),
          etat: date.isAfter(auj)
              ? EtatLigne.futur
              : debut != null && date.isBefore(debut)
                  ? EtatLigne.tropTot
                  : lu.montant == null
                      ? EtatLigne.sansMontant
                      : EtatLigne.prete,
        );
      }(),
  ];
}

String _libelle(String morceau) {
  var t = morceau
      .replaceAll(RegExp(r"(?<![\p{L}\d])\d[\d\s.]*(?:,\d+)?\s*(?:millions?|mille|k)?(?![\p{L}\d])", caseSensitive: false, unicode: true), ' ')
      .replaceAll(RegExp(r"\ble \d{1,2}(er)?\b"), ' ')
      .replaceAll(_bavardage, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  for (var i = 0; i < 3; i++) {
    t = t.replaceAll(_petitsMots, '').trim();
  }
  return t.isEmpty ? '' : t[0].toUpperCase() + t.substring(1);
}

/// Le compte cité : par son nom, ou par sa sorte (« Orange Money », « en espèces », « à la banque »).
String? _compte(Donnees d, String morceau) {
  final t = plat(morceau);
  final actifs = [for (final c in d.comptes) if (!c.archive && !c.estEpargne) c];
  final parNom = actifs.where((c) => cite(t, c.nom)).firstOrNull;
  if (parNom != null) return parNom.id;
  final type = RegExp(r'\borange\b').hasMatch(t)
      ? TypeCompte.orangeMoney
      : RegExp(r'\bmoov\b').hasMatch(t)
          ? TypeCompte.moovMoney
          : RegExp(r'\b(especes|cash|liquide)\b').hasMatch(t)
              ? TypeCompte.especes
              : RegExp(r'\bbanque\b').hasMatch(t)
                  ? TypeCompte.banque
                  : null;
  return type == null ? null : actifs.where((c) => c.type == type).firstOrNull?.id;
}
