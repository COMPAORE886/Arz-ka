/// Mises en forme françaises : « 185 000 F », « mercredi 10 décembre ».
library;

import 'package:intl/intl.dart';

/// Espace insécable, séparateur des milliers en français. (L'espace fine U+202F manque
/// dans Fraunces et Manrope : elle disparaîtrait ou serait prise dans une autre police.)
const fine = '\u00A0';

String milliers(int valeur) {
  final chiffres = valeur.abs().toString();
  final morceaux = <String>[];
  for (var fin = chiffres.length; fin > 0; fin -= 3) {
    morceaux.insert(0, chiffres.substring(fin - 3 < 0 ? 0 : fin - 3, fin));
  }
  return (valeur < 0 ? '−' : '') + morceaux.join(fine);
}

String fcfa(int valeur) => '${milliers(valeur)}${fine}F';

String dateLongue(DateTime d) => DateFormat('EEEE d MMMM', 'fr').format(d);
String dateCourte(DateTime d) => DateFormat('d MMMM', 'fr').format(d);
String jourEtMois(DateTime d) => DateFormat('d MMM', 'fr').format(d);
String heure(DateTime d) => DateFormat('HH:mm', 'fr').format(d);

String pluriel(int n, String singulier, [String? pluriel]) => n <= 1 ? singulier : (pluriel ?? '${singulier}s');
