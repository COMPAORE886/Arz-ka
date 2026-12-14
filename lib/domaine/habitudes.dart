/// Les dépenses qui reviennent souvent, proposées à la saisie.
library;

import 'calculs.dart';
import 'modeles.dart';
import 'regles.dart';

class Habitude {
  const Habitude(this.note, this.montant, this.calebasseId, this.sousPointId, this.compteId, this.fois);
  final String note;
  final int montant;
  final String calebasseId;
  final String? sousPointId;
  final String compteId;
  final int fois;
}

/// Même note, même calebasse, même montant, au moins trois fois en trois mois. Les plus fréquentes d'abord.
List<Habitude> habitudes(Donnees d, DateTime maintenant, {int nombre = 5}) {
  final livre = Livre.de(d);
  final vues = <(String, int, String), Habitude>{};
  for (final o in livre.entre(plusJours(maintenant, -90), plusJours(maintenant, 1))) {
    final calebasse = livre.calebasses[o.calebasseId];
    if (!o.estDepense || o.note.isEmpty || calebasse == null || calebasse.archivee || (livre.comptes[o.compteId]?.archive ?? true)) continue;
    final cle = (o.note.toLowerCase(), o.montant, calebasse.id);
    final h = vues[cle];
    // La première rencontrée est la plus récente : on garde son compte et son sous-point.
    final point = h != null ? h.sousPointId : (livre.sousPoints[o.sousPointId]?.archive ?? true ? null : o.sousPointId);
    vues[cle] = Habitude(h?.note ?? o.note, o.montant, calebasse.id, point, h?.compteId ?? o.compteId, (h?.fois ?? 0) + 1);
  }
  return ([for (final h in vues.values) if (h.fois >= 3) h]..sort((a, b) => b.fois.compareTo(a.fois))).take(nombre).toList();
}
