import 'coffre.dart';
import 'depot.dart';

/// Le web ne sert qu'à regarder les écrans pendant le développement : rien n'y est gardé.
Future<Depot> ouvrirDepot(Coffre coffre) async => DepotMemoire();

Coffre ouvrirCoffre() => CoffreMemoire();
