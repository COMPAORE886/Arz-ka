import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'donnees/fichiers.dart';
import 'donnees/nuage.dart';
import 'donnees/ouverture.dart';
import 'etat/etat_app.dart';
import 'securite/verrou.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  // Bord à bord : l'application passe sous la barre d'état et au-dessus de la barre de gestes.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Effets, polices et motifs'], await rootBundle.loadString('THIRD_PARTY_NOTICES.md'));
  });

  final coffre = ouvrirCoffre();
  final verrou = Verrou(coffre);
  try {
    await verrou.demarrer();
  } on Exception {
    // Le coffre du téléphone ne répond pas. La clé de la base s'y trouve aussi : rien ne s'ouvrira,
    // et l'écran de secours l'expliquera.
  }
  final etat = EtatApp(() => ouvrirDepot(coffre));
  final copie = !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? CopieChiffree(coffre, NuageAndroid()) : null;
  runApp(Application(etat: etat, verrou: verrou, fichiers: FichiersTelephone(verrou), copie: copie));
  await etat.demarrer();
  await copie?.charger();
}
