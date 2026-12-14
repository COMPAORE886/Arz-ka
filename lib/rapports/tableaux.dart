/// Les données d'Arzèka mises en tableaux, pour les exports.
library;

import '../domaine/analyses.dart';
import '../domaine/modeles.dart';
import '../domaine/paie.dart';
import '../domaine/regles.dart';
import 'tableur.dart';

/// Une ligne par opération. La colonne « Effet sur les comptes » se somme : on y retrouve l'évolution des soldes.
Feuille tableauOperations(Donnees d, Iterable<Operation> operations) {
  final livre = Livre.de(d);
  String calebasse(String? id) => livre.calebasses[id]?.nom ?? '';
  return Feuille(
    'Opérations',
    const [('Date', 12), ('Type', 16), ('Libellé', 34), ('Calebasse', 24), ('Sous-point', 18), ('Compte', 18), ('Vers', 18), ('Montant', 13), ('Frais', 10), ('Intérêts', 10), ('Effet sur les comptes', 20)],
    [
      for (final o in operations)
        [
          o.date,
          o.type.libelle,
          o.note,
          o.parts.isEmpty ? calebasse(o.calebasseId) : [for (final e in o.parts.entries) '${calebasse(e.key)} ${e.value}'].join(', '),
          livre.sousPoints[o.sousPointId]?.nom ?? '',
          livre.comptes[o.compteId]?.nom ?? '',
          livre.comptes[o.versCompteId]?.nom ?? '',
          o.montant,
          o.frais,
          o.interets,
          _effet(o),
        ],
    ],
  );
}

int _effet(Operation o) {
  var total = 0;
  surLesComptes(o, (_, v) => total += v);
  return total;
}

Feuille tableauMois(Synthese s) => Feuille(
      'Mois par mois',
      const [('Mois', 12), ('Revenus', 14), ('Dépenses', 14), ('Excédent', 14), ('Mis en épargne', 16), ('Argent en fin de mois', 20)],
      [
        for (final m in s.parMois) [m.mois, m.revenus, m.depenses, m.excedent, m.epargne, m.tresorerieFin],
      ],
    );

Feuille tableauCalebasses(Donnees d, Synthese s) => Feuille(
      'Calebasses',
      const [('Calebasse', 26), ('Genre', 16), ('Dépensé', 14)],
      [
        for (final e in s.parCalebasse.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          [Livre.de(d).calebasses[e.key]?.nom ?? 'Sans calebasse', Livre.de(d).calebasses[e.key]?.genre.libelle ?? '', e.value],
      ],
    );

Feuille tableauPaies(Donnees d) {
  final livre = Livre.de(d);
  return Feuille(
    'Fiches de paie',
    const [('Mois', 12), ('Employeur', 26), ('Brut', 14), ('Retenues', 14), ('Net', 14), ('Reçu', 14), ('État', 16)],
    [
      for (final f in [...d.fiches]..sort((a, b) => b.mois.compareTo(a.mois)))
        if (SuiviFiche(f, livre) case final s) [f.mois, f.employeur, s.calcul.brut, s.calcul.retenues, s.net, s.recu, s.etat.libelle],
    ],
  );
}

Feuille tableauComptes(Donnees d) => Feuille(
      'Comptes',
      const [('Compte', 26), ('Type', 20), ('Solde', 14)],
      [for (final c in d.comptes) [c.nom, c.type.libelle, Livre.de(d).soldes[c.id]!]],
    );
