/// Mises en forme françaises : « 185 000 F », « mercredi 10 décembre », « +15 % ».
library;

import 'package:intl/intl.dart';

/// Espace insécable, séparateur des milliers en français. (L'espace fine U+202F manque
/// dans Fraunces et Manrope : elle disparaîtrait ou serait prise dans une autre police.)
const fine = ' ';

String milliers(int valeur) {
  final chiffres = valeur.abs().toString();
  final morceaux = <String>[];
  for (var fin = chiffres.length; fin > 0; fin -= 3) {
    morceaux.insert(0, chiffres.substring(fin - 3 < 0 ? 0 : fin - 3, fin));
  }
  return (valeur < 0 ? '−' : '') + morceaux.join(fine);
}

String fcfa(int valeur) => '${milliers(valeur)}${fine}F';
String fcfaSigne(int valeur) => '${valeur > 0 ? '+' : ''}${fcfa(valeur)}';

/// « 185 k », « 1,2 M » : pour les axes des graphiques seulement.
String abrege(int valeur) {
  final a = valeur.abs();
  final signe = valeur < 0 ? '−' : '';
  if (a >= 1000000) {
    final dixiemes = (a / 100000).round();
    return '$signe${dixiemes ~/ 10}${dixiemes % 10 == 0 ? '' : ',${dixiemes % 10}'}${fine}M';
  }
  return a >= 1000 ? '$signe${(a / 1000).round()}${fine}k' : '$signe$a';
}

/// Des points de base en pourcentage : 1550 → « 15,5 % ». Une décimale, seulement si elle dit quelque chose.
String pourcent(int pointsDeBase) {
  final dixiemes = (pointsDeBase.abs() / 10).round();
  final decimale = dixiemes % 10;
  return '${pointsDeBase < 0 ? '−' : ''}${dixiemes ~/ 10}${decimale == 0 ? '' : ',$decimale'}$fine%';
}

/// Arrondi à l'unité, avec son signe : « +15 % ».
String pourcentSigne(int pointsDeBase) {
  final v = (pointsDeBase / 100).round();
  return '${v > 0 ? '+' : v < 0 ? '−' : ''}${v.abs()}$fine%';
}

/// « 7 % de plus qu’avant », « comme avant ».
String parRapportAAvant(int pointsDeBase) {
  final v = (pointsDeBase / 100).round();
  return v == 0 ? 'comme avant' : '${v.abs()}$fine% de ${v > 0 ? 'plus' : 'moins'} qu’avant';
}

/// « d’Awa », « d’Yves », mais « de Salif », « de Yacouba », « de Ouassim » : y et ou suivis d'une voyelle ne s'élident pas.
String deQui(String prenom) {
  const voyelle = '[aeiouàâäéèêëîïôöùûü]';
  final elide = RegExp('^(?!ou$voyelle)($voyelle|y(?!$voyelle))', caseSensitive: false).hasMatch(prenom);
  return elide ? 'd’$prenom' : 'de $prenom';
}

/// En français, le premier du mois s'écrit « 1er ».
String quantieme(DateTime d) => d.day == 1 ? '1er' : '${d.day}';

String dateLongue(DateTime d) => '${DateFormat('EEEE', 'fr').format(d)} ${dateCourte(d)}';
String dateCourte(DateTime d) => '${quantieme(d)} ${DateFormat('MMMM', 'fr').format(d)}';
String dateAvecAnnee(DateTime d) => '${quantieme(d)} ${moisEtAnnee(d)}';
String jourEtMois(DateTime d) => '${quantieme(d)} ${moisCourt(d)}';
String moisEtAnnee(DateTime d) => DateFormat('MMMM y', 'fr').format(d);
String moisCourt(DateTime d) => DateFormat('MMM', 'fr').format(d);
String heure(DateTime d) => DateFormat('HH:mm', 'fr').format(d);
String dateChiffres(DateTime d) => DateFormat('dd/MM/y', 'fr').format(d);

String pluriel(int n, String singulier, [String? pluriel]) => n <= 1 ? singulier : (pluriel ?? '${singulier}s');

String majuscule(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
