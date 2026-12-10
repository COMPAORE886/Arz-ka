import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'donnees/depot.dart';
import 'etat/boucle_etat.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  // Bord à bord : l'application passe sous la barre d'état et au-dessus de la barre de gestes.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final etat = BoucleEtat(DepotTelephone());
  runApp(BoucleApp(etat: etat));
  await etat.demarrer();
}
