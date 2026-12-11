/// Écrire un montant à l'écran en respectant le mode discret.
library;

import 'package:flutter/widgets.dart';

import '../domaine/format.dart';
import '../etat/boucle_etat.dart';

const montantCache = '• • •';

extension ArgentDuContexte on BuildContext {
  bool get masque => dependOnInheritedWidgetOfExactType<PorteeBoucle>()?.notifier?.masque ?? false;

  /// « 185 000 F », ou trois points quand les montants sont cachés.
  String f(int valeur) => masque ? montantCache : fcfa(valeur);
  String fSigne(int valeur) => masque ? montantCache : fcfaSigne(valeur);

  /// Pour les lecteurs d'écran.
  String dit(int valeur) => masque ? 'montant caché' : '${milliers(valeur).replaceAll(fine, ' ').replaceAll('−', 'moins ')} francs';
}
