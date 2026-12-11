/// La fiche de paie : brut, retenues, net, ce qui est reçu et ce qu'on attend encore.
/// Boucle n'applique aucun barème d'impôt : les retenues sont celles que la personne recopie de son bulletin.
library;

import 'dart:math' as math;

import 'modeles.dart';
import 'regles.dart';

/// Les rubriques proposées à la saisie. Les montants restent à remplir.
const rubriquesGains = [
  'Salaire de base',
  'Indemnité de logement',
  'Indemnité de transport',
  'Indemnité de responsabilité',
  'Indemnité de fonction',
  'Indemnité de mission',
  'Prime d’ancienneté',
  'Prime exceptionnelle',
  'Heures supplémentaires',
  'Commissions',
  'Treizième mois',
  'Rappel de salaire',
  'Allocations familiales',
];
const rubriquesRetenues = [
  'Impôt (IUTS)',
  'Cotisation CNSS',
  'Cotisation CARFO',
  'Assurance santé',
  'Avance sur salaire',
  'Remboursement de prêt',
  'Cotisation syndicale',
  'Autre retenue',
];

/// [montant] × [pointsDeBase] ÷ 10 000, arrondi au franc le plus proche.
int appliquerTaux(int montant, int pointsDeBase) => (montant * pointsDeBase + 5000) ~/ 10000;

class CalculPaie {
  CalculPaie(this.rubriques) {
    final base = rubriques.where((r) => r.salaireDeBase && r.mode == ModeRubrique.montant).fold(0, (s, r) => s + r.valeur);
    // Un gain en pourcentage porte toujours sur le salaire de base : sur le brut, il se compterait lui-même.
    for (final r in rubriques.where((r) => r.nature == Nature.gain)) {
      montants[r] = r.mode == ModeRubrique.montant ? r.valeur : appliquerTaux(base, r.valeur);
      brut += montants[r]!;
    }
    for (final r in rubriques.where((r) => r.nature == Nature.retenue)) {
      montants[r] = r.mode == ModeRubrique.montant ? r.valeur : appliquerTaux(r.surQuoi == BaseTaux.brut ? brut : base, r.valeur);
      retenues += montants[r]!;
    }
  }

  final List<Rubrique> rubriques;
  final Map<Rubrique, int> montants = Map.identity();
  int brut = 0;
  int retenues = 0;
  int get net => brut - retenues;
}

enum EtatFiche {
  attendue('Attendue'),
  partielle('Reçue en partie'),
  recue('Reçue'),
  soldee('Close');

  const EtatFiche(this.libelle);
  final String libelle;
}

class SuiviFiche {
  SuiviFiche(this.fiche, Livre livre)
      : calcul = CalculPaie(fiche.rubriques),
        recu = livre.recuParFiche[fiche.id] ?? 0;

  final Fiche fiche;
  final CalculPaie calcul;
  final int recu;

  /// Le net du bulletin s'il est connu, sinon le net calculé.
  int get net => fiche.netDeclare ?? calcul.net;

  /// Net du bulletin moins net calculé : un écart mérite d'être vérifié. Null sans rubrique ou sans net déclaré.
  int? get ecartDeclare => fiche.netDeclare == null || fiche.rubriques.isEmpty ? null : fiche.netDeclare! - calcul.net;
  int get reste => fiche.soldee ? 0 : math.max(0, net - recu);
  EtatFiche get etat => fiche.soldee
      ? EtatFiche.soldee
      : recu <= 0
          ? EtatFiche.attendue
          : reste > 0
              ? EtatFiche.partielle
              : EtatFiche.recue;
}

/// La fiche d'un mois, copiée du modèle : seules les rubriques mensuelles suivent.
Fiche ficheDuMois(ModelePaie m, {required String id, required DateTime mois, required DateTime prevueLe}) => Fiche(
      id: id,
      modeleId: m.id,
      employeur: m.employeur,
      mois: DateTime(mois.year, mois.month),
      prevueLe: prevueLe,
      rubriques: [for (final r in m.rubriques) if (r.mensuelle) r],
    );
