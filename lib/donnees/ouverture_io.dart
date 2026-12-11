import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'coffre.dart';
import 'depot.dart';
import 'depot_sqlite.dart';

Future<Depot> ouvrirDepot(Coffre coffre) async =>
    DepotSqlite.ouvrir((await getApplicationSupportDirectory()).path, coffre, anciennes: const _Version1());

Coffre ouvrirCoffre() => CoffreTelephone();

/// Arzèka 1.0 rangeait tout en JSON dans les préférences de l'application.
class _Version1 implements AnciennesDonnees {
  const _Version1();

  static const _cle = 'boucle.donnees';

  @override
  Future<String?> lire() async => (await SharedPreferences.getInstance()).getString(_cle);

  @override
  Future<void> oublier() async => (await SharedPreferences.getInstance()).remove(_cle);
}
