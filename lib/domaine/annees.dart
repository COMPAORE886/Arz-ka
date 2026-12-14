/// Les dépenses mois par mois et année par année : ce que montre « Mes mois ».
/// Tout passe par [Synthese] et [Depenses] : les totaux sont ceux du reste de l'application.
library;

import 'analyses.dart';
import 'calculs.dart';
import 'depenses.dart';
import 'modeles.dart';

/// Le premier jour qu'Arzèka connaît : le premier mois de paie, ou la plus ancienne opération.
DateTime? premiereDonnee(Donnees d) {
  final jours = [for (final c in d.cycles) jour(c.debut), if (d.operations.isNotEmpty) jour(d.operations.last.date)];
  return jours.isEmpty ? null : jours.reduce((a, b) => a.isBefore(b) ? a : b);
}

/// Les années qu'Arzèka connaît, de la plus ancienne à celle d'aujourd'hui.
List<int> anneesConnues(Donnees d, DateTime maintenant) {
  final premiere = premiereDonnee(d);
  return [for (var a = premiere?.year ?? maintenant.year; a <= maintenant.year; a++) a];
}

/// Une année, ses douze mois et ses calebasses.
class AnneeVue {
  AnneeVue(Donnees d, this.annee, DateTime maintenant)
      : premiere = premiereDonnee(d),
        synthese = Synthese(d, Periode(DateTime(annee), DateTime(annee + 1)), maintenant),
        depenses = Depenses(d, Periode(DateTime(annee), DateTime(annee + 1)), maintenant) {
    final parMois = {for (final m in synthese.parMois) m.mois: m};
    final premierMois = premiere == null ? null : DateTime(premiere!.year, premiere!.month);
    mois = [
      for (var m = 1; m <= 12; m++)
        if (premierMois == null || DateTime(annee, m).isBefore(premierMois)) null else parMois[DateTime(annee, m)],
    ];
    final ceMois = DateTime(maintenant.year, maintenant.month);
    complets = [
      for (final m in mois)
        if (m != null && m.mois.isBefore(ceMois) && !premiere!.isAfter(m.mois)) m,
    ];
  }

  final int annee;
  final DateTime? premiere;
  final Synthese synthese;
  final Depenses depenses;

  /// Les douze mois, de janvier à décembre ; null pour un mois à venir ou d'avant Arzèka.
  late final List<MoisDeSynthese?> mois;

  /// Les mois finis qu'Arzèka connaît depuis leur premier jour : eux seuls se comparent.
  late final List<MoisDeSynthese> complets;

  int get depense => synthese.depenses;
  int get revenus => synthese.revenus;

  /// Ce que l'année a laissé : ce qui est entré moins ce qui est sorti.
  int get garde => synthese.excedent;

  /// Le mois vécu qui a coûté le plus, pour donner l'échelle des cases.
  int get plusGrosMois => mois.fold(0, (m, x) => x == null || x.depenses < m ? m : x.depenses);

  MoisDeSynthese? get plusCher => complets.length < 2 ? null : complets.reduce((a, b) => b.depenses > a.depenses ? b : a);
  MoisDeSynthese? get plusLeger => complets.length < 2 ? null : complets.reduce((a, b) => b.depenses < a.depenses ? b : a);

  /// La moyenne des mois complets ; null sous deux mois.
  int? get moyenne => complets.length < 2 ? null : complets.fold(0, (s, m) => s + m.depenses) ~/ complets.length;
}

/// Une année et la précédente, au même jour de l'année. Null quand Arzèka ne connaît pas l'année d'avant depuis
/// son 1er janvier : une année à moitié connue donnerait un faux progrès.
({int avant, int ici, int? variation})? comparerAnnees(Donnees d, int annee, DateTime maintenant) {
  final premiere = premiereDonnee(d);
  if (premiere == null || premiere.isAfter(DateTime(annee - 1))) return null;
  final ici = Periode(DateTime(annee), DateTime(annee + 1)).jusqua(maintenant);
  if (ici.jours <= 0) return null;
  final fin = plusJours(DateTime(annee - 1), ici.jours);
  final avant = Periode(DateTime(annee - 1), fin.isAfter(DateTime(annee)) ? DateTime(annee) : fin);
  final a = Synthese(d, avant, maintenant).depenses, b = Synthese(d, ici, maintenant).depenses;
  return (avant: a, ici: b, variation: variation(a, b));
}

/// Un mois civil : son total, ses calebasses, ses jours, et le mois d'avant au même moment.
class MoisVu {
  MoisVu(Donnees d, this.mois, DateTime maintenant)
      : periode = Periode(DateTime(mois.year, mois.month), DateTime(mois.year, mois.month + 1)),
        ici = Depenses(d, Periode(DateTime(mois.year, mois.month), DateTime(mois.year, mois.month + 1)), maintenant),
        synthese = Synthese(d, Periode(DateTime(mois.year, mois.month), DateTime(mois.year, mois.month + 1)), maintenant) {
    final p = periode.precedente(Duree.mois, d, maintenant);
    final premiere = premiereDonnee(d);
    // Comparer avec un temps où Arzèka n'existait pas donnerait un faux progrès.
    avant = premiere == null || premiere.isAfter(p.debut) ? null : Depenses(d, p, maintenant);
  }

  final DateTime mois;
  final Periode periode;
  final Depenses ici;
  final Synthese synthese;

  /// Le mois d'avant, coupé au même nombre de jours si celui-ci n'est pas fini.
  late final Depenses? avant;

  int? get variationAvant => avant == null ? null : variation(avant!.total, ici.total);
}
