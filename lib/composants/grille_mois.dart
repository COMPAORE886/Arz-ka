/// La grille d'un mois : chaque jour porte ce qu'il a coûté, ce qui est prévu, les notes et la paie.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domaine/calendrier.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../theme/theme.dart';
import 'argent.dart';
import 'cauri.dart';
import 'graphiques.dart';

class GrilleMois extends StatelessWidget {
  const GrilleMois({super.key, required this.mois, required this.aujourdhui, required this.semaine, required this.choisi, required this.surChoix});

  final MoisVu mois;
  final DateTime aujourdhui;

  /// Les jours où l'on travaille, de 1 (lundi) à 7 (dimanche).
  final Set<int> semaine;
  final DateTime choisi;
  final ValueChanged<DateTime> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bornes = CalendrierCauris.paliers(mois.jours.map((j) => j.depense));
    final decalage = mois.periode.debut.weekday - 1;
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final lignes = (decalage + mois.jours.length + 6) ~/ 7;
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(children: [
            for (final (i, j) in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'].indexed)
              Expanded(
                child: Center(
                  child: Text(j, textScaler: echelle, style: manrope(11.5, graisse: 700, couleur: semaine.contains(i + 1) ? p.texte : p.texteDoux.withValues(alpha: 0.8))),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        for (var l = 0; l < lignes; l++)
          Row(children: [
            for (var c = 0; c < 7; c++)
              Expanded(
                child: l * 7 + c < decalage || l * 7 + c - decalage >= mois.jours.length
                    ? const SizedBox(height: 52)
                    : _Jour(
                        mois.jours[l * 7 + c - decalage],
                        premier: l * 7 + c == decalage,
                        palier: CalendrierCauris.palier(mois.jours[l * 7 + c - decalage].depense, bornes),
                        aujourdhui: aujourdhui,
                        choisi: choisi,
                        travaille: semaine.contains(c + 1),
                        echelle: echelle,
                        surChoix: surChoix,
                      ),
              ),
          ]),
      ],
    );
  }
}

/// Sept jours d'affilée, dessinés comme dans le mois.
class BandeSemaine extends StatelessWidget {
  const BandeSemaine({super.key, required this.semaine, required this.aujourdhui, required this.travail, required this.surChoix});

  final MoisVu semaine;
  final DateTime aujourdhui;
  final Set<int> travail;
  final ValueChanged<DateTime> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bornes = CalendrierCauris.paliers(semaine.jours.map((j) => j.depense));
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Row(children: [
      for (final j in semaine.jours)
        Expanded(
          child: Column(children: [
            ExcludeSemantics(
              child: Text(const ['L', 'M', 'M', 'J', 'V', 'S', 'D'][j.date.weekday - 1], textScaler: echelle, style: manrope(11.5, graisse: 700, couleur: travail.contains(j.date.weekday) ? p.texte : p.texteDoux)),
            ),
            const SizedBox(height: 4),
            _Jour(j, premier: false, palier: CalendrierCauris.palier(j.depense, bornes), aujourdhui: aujourdhui, choisi: DateTime(0), travaille: travail.contains(j.date.weekday), echelle: echelle, surChoix: surChoix),
          ]),
        ),
    ]);
  }
}

class _Jour extends StatelessWidget {
  const _Jour(this.j, {required this.premier, required this.palier, required this.aujourdhui, required this.choisi, required this.travaille, required this.echelle, required this.surChoix});

  final JourVu j;
  final bool premier;
  final int palier;
  final DateTime aujourdhui;
  final DateTime choisi;
  final bool travaille;
  final TextScaler echelle;
  final ValueChanged<DateTime> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ceJour = j.date == aujourdhui, vise = j.date == choisi;
    final retard = j.attendus.any((a) => a.enRetard(aujourdhui)) || j.notes.any((n) => n.prevoit && !n.faite && n.operationId == null && j.date.isBefore(aujourdhui));
    final sort = j.attendus.any((a) => !a.entrant) || j.notes.any((n) => n.prevoit && n.genre == GenreNote.depense && !n.faite && n.operationId == null);
    final entre = j.entree > 0 || j.attendus.any((a) => a.entrant) || j.notes.any((n) => n.prevoit && n.genre == GenreNote.rentree && !n.faite && n.operationId == null);
    final teinte = palier < 0 ? null : p.miel.withValues(alpha: (p.sombre ? const [0.10, 0.19, 0.29, 0.42] : const [0.14, 0.27, 0.42, 0.62])[palier]);
    final dit = [
      dateLongue(j.date),
      if (ceJour) 'aujourd’hui',
      if (j.paie) 'jour de paie',
      if (j.depense > 0) '${context.dit(j.depense)} dépensés',
      if (j.entree > 0) '${context.dit(j.entree)} reçus',
      if (j.attendus.isNotEmpty) '${j.attendus.length} ${pluriel(j.attendus.length, 'échéance')}',
      if (retard) 'en retard',
      if (j.notes.isNotEmpty) '${j.notes.length} ${pluriel(j.notes.length, 'note')}',
    ].join(', ');
    return Semantics(
      container: true,
      button: true,
      selected: vise,
      label: dit,
      excludeSemantics: true,
      onTap: () => surChoix(j.date),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          HapticFeedback.selectionClick();
          surChoix(j.date);
        },
        child: AnimatedContainer(
          duration: context.calme ? Duration.zero : const Duration(milliseconds: 180),
          height: 48,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: teinte,
            borderRadius: BorderRadius.circular(14),
            border: vise ? Border.all(color: p.bissap, width: 2) : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (j.paie) const Positioned(right: 3, top: 2, child: Cauri(taille: 9, angle: 0.35)),
              Align(
                alignment: const Alignment(0, -0.28),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: ceJour ? BoxDecoration(color: p.bissapPlein, shape: BoxShape.circle) : null,
                  child: Text(
                    '${j.date.day}',
                    textScaler: echelle,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: manrope(14, graisse: ceJour || j.paie ? 800 : 620, couleur: ceJour ? p.surBissap : travaille || vise ? p.texte : p.texteDoux),
                  ),
                ),
              ),
              if (!premier && j.date.day == 1)
                Positioned(top: 0, left: 4, child: Text(moisCourt(j.date), textScaler: TextScaler.noScaling, style: manrope(8.5, graisse: 750, couleur: p.texteDoux))),
              Positioned(
                bottom: 5,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (retard) MarqueDuJour.retard(p) else if (sort) MarqueDuJour.sortie(p),
                  if (entre) MarqueDuJour.entree(p),
                  if (j.notes.isNotEmpty) MarqueDuJour.note(p),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les petites marques d'un jour. Chacune a sa forme : la couleur n'est jamais seule à parler.
class MarqueDuJour extends StatelessWidget {
  const MarqueDuJour._(this.couleur, this.largeur, this.rayon, {this.creuse = false, this.tourne = false});
  factory MarqueDuJour.sortie(Palette p) => MarqueDuJour._(p.bissap, 7, 7, creuse: true);
  factory MarqueDuJour.retard(Palette p) => MarqueDuJour._(p.piment, 6.5, 1, tourne: true);
  factory MarqueDuJour.entree(Palette p) => MarqueDuJour._(p.nere, 7, 7);
  factory MarqueDuJour.note(Palette p) => MarqueDuJour._(p.serieIndigo, 11, 3);

  final Color couleur;
  final double largeur;
  final double rayon;
  final bool creuse;
  final bool tourne;

  @override
  Widget build(BuildContext context) {
    final forme = Container(
      width: largeur,
      height: largeur == 11 ? 3.5 : largeur,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: creuse ? null : couleur, borderRadius: BorderRadius.circular(rayon), border: creuse ? Border.all(color: couleur, width: 1.8) : null),
    );
    return tourne ? Transform.rotate(angle: 0.785, child: forme) : forme;
  }
}

class LegendeDuMois extends StatelessWidget {
  const LegendeDuMois({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget mot(Widget marque, String nom) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 16, child: Center(child: marque)),
          const SizedBox(width: 4),
          Flexible(child: Text(nom, style: manrope(12, graisse: 600, couleur: p.texteDoux))),
        ]);
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        mot(const Cauri(taille: 9, angle: 0.35), 'Paie'),
        mot(MarqueDuJour.sortie(p), 'À payer'),
        mot(MarqueDuJour.retard(p), 'En retard'),
        mot(MarqueDuJour.entree(p), 'Argent qui entre'),
        mot(MarqueDuJour.note(p), 'Note'),
        mot(Container(width: 13, height: 13, decoration: BoxDecoration(color: p.miel.withValues(alpha: p.sombre ? 0.42 : 0.62), borderRadius: BorderRadius.circular(4))), 'Plus coloré, plus dépensé'),
      ],
    );
  }
}
