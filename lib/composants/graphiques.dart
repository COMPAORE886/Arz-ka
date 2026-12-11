/// Les graphiques de Boucle, dessinés à la main : barres par mois, ligne d'argent, calendrier de cauris,
/// rivière du salaire, cascade du bulletin. Un toucher donne la valeur ; les mêmes chiffres existent en texte.
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domaine/analyses.dart' show Periode;
import '../domaine/dates.dart';
import '../domaine/depenses.dart' show aSuffi;
import '../domaine/format.dart';
import '../theme/theme.dart';
import 'elements.dart';
import 'argent.dart';

part 'graphiques_depenses.dart';

/// Des graduations rondes qui couvrent [bas, haut], zéro compris.
List<int> graduations(int bas, int haut, {int nombre = 4}) {
  if (haut <= bas) haut = bas + 1;
  final brut = (haut - bas) / nombre;
  final puissance = math.pow(10, (math.log(brut) / math.ln10).floor()).toDouble();
  final pas = math.max(1, ([1, 2, 2.5, 5, 10].firstWhere((f) => f * puissance >= brut) * puissance).round());
  final debut = (bas / pas).floor() * pas;
  return [for (var v = debut; v < haut + pas; v += pas) v];
}

void _ecrire(Canvas canvas, String texte, Offset o, TextStyle style, {double largeur = 200, Alignment ancre = Alignment.centerLeft, TextScaler echelle = TextScaler.noScaling}) {
  final t = TextPainter(text: TextSpan(text: texte, style: style), textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…', textScaler: echelle)..layout(maxWidth: math.max(0, largeur));
  t.paint(canvas, o - Offset((ancre.x + 1) / 2 * t.width, (ancre.y + 1) / 2 * t.height));
}

class Legende extends StatelessWidget {
  const Legende(this.entrees, {super.key});
  final List<(Color, String)> entrees;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          for (final (couleur, nom) in entrees)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 6),
              Flexible(child: Text(nom, style: manrope(12.5, graisse: 620, couleur: context.palette.texteDoux))),
            ]),
        ],
      );
}

/// Le cadre commun : un dessin qui se lève à l'ouverture, un rang choisi au doigt, une phrase pour les lecteurs d'écran.
class _Toile extends StatefulWidget {
  const _Toile({required this.hauteur, required this.description, required this.rang, required this.nombre, required this.choisi, required this.surChoix, required this.peindre});

  final double hauteur;
  final String description;

  /// Le rang sous le doigt, selon l'abscisse et la largeur.
  final int Function(Offset position, Size taille) rang;
  final int nombre;
  final int? choisi;
  final ValueChanged<int>? surChoix;
  final CustomPainter Function(double avancement, TextScaler echelle) peindre;

  @override
  State<_Toile> createState() => _ToileState();
}

class _ToileState extends State<_Toile> {
  void _toucher(Offset o, Size taille) {
    final r = widget.rang(o, taille);
    if (r < 0 || r >= widget.nombre || r == widget.choisi) return;
    HapticFeedback.selectionClick();
    widget.surChoix?.call(r);
  }

  @override
  Widget build(BuildContext context) {
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    return Semantics(
      label: widget.description,
      image: true,
      child: LayoutBuilder(
        builder: (context, c) {
          final taille = Size(c.maxWidth, widget.hauteur);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: widget.surChoix == null ? null : (d) => _toucher(d.localPosition, taille),
            onHorizontalDragUpdate: widget.surChoix == null ? null : (d) => _toucher(d.localPosition, taille),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: context.calme ? Duration.zero : const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => CustomPaint(size: taille, painter: widget.peindre(t, echelle)),
            ),
          );
        },
      ),
    );
  }
}

abstract class _Peintre extends CustomPainter {
  _Peintre(this.p, this.t, this.echelle, this.cle);
  final Palette p;
  final double t;
  final TextScaler echelle;

  /// Ce qui fait changer le dessin, en plus de l'avancement et des couleurs.
  final Object? cle;

  TextStyle get doux => manrope(11, graisse: 600, couleur: p.texteDoux);

  void axe(Canvas canvas, Size size, List<int> crans, double Function(num) y, double gauche, {bool masque = false}) {
    final trait = Paint()
      ..color = p.filet
      ..strokeWidth = 1;
    for (final v in crans) {
      canvas.drawLine(Offset(gauche, y(v)), Offset(size.width, y(v)), trait);
      if (!masque) _ecrire(canvas, abrege(v), Offset(gauche - 6, y(v)), doux, ancre: Alignment.centerRight, echelle: echelle);
    }
  }

  @override
  bool shouldRepaint(_Peintre a) => a.t != t || a.p != p || a.cle != cle || a.echelle != echelle;
}

// ————— Barres par mois —————

class BarresParMois extends StatelessWidget {
  const BarresParMois({super.key, required this.etiquettes, required this.entrees, required this.sorties, this.choisi, this.surChoix});

  final List<String> etiquettes;
  final List<int> entrees;
  final List<int> sorties;
  final int? choisi;
  final ValueChanged<int>? surChoix;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: 196,
      nombre: etiquettes.length,
      choisi: choisi,
      surChoix: surChoix,
      description: 'Barres\u00A0: revenus et dépenses sur ${etiquettes.length} périodes. Les chiffres sont dans le tableau.',
      rang: (o, s) => ((o.dx - _PeintreBarres.gauche) / ((s.width - _PeintreBarres.gauche) / etiquettes.length)).floor(),
      peindre: (t, e) => _PeintreBarres(context.palette, t, e, etiquettes, entrees, sorties, choisi, masque),
    );
  }
}

class _PeintreBarres extends _Peintre {
  _PeintreBarres(Palette p, double t, TextScaler e, this.etiquettes, this.entrees, this.sorties, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll(entrees), Object.hashAll(sorties), choisi, masque));
  static const gauche = 44.0;

  final List<String> etiquettes;
  final List<int> entrees;
  final List<int> sorties;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    final crans = graduations(0, [...entrees, ...sorties, 1].reduce(math.max), nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 8) * v / crans.last;
    axe(canvas, size, crans, y, gauche, masque: masque);
    final pas = (size.width - gauche) / etiquettes.length;
    final largeur = math.max(2.0, math.min(14.0, (pas - 6) / 2));
    for (var i = 0; i < etiquettes.length; i++) {
      final centre = gauche + pas * (i + 0.5);
      if (i == choisi) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTRB(centre - pas / 2 + 1, 0, centre + pas / 2 - 1, size.height), const Radius.circular(10)),
          Paint()..color = p.texte.withValues(alpha: 0.07),
        );
      }
      void barre(int v, double x, Color couleur) {
        if (v <= 0) return;
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(x, y(v * t), x + largeur, bas), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
          Paint()..color = couleur,
        );
      }

      barre(entrees[i], centre - largeur - 1, p.serieIndigo);
      barre(sorties[i], centre + 1, p.serieMiel);
      final saut = (38 / pas).ceil();
      if ((etiquettes.length - 1 - i) % saut == 0) {
        _ecrire(canvas, etiquettes[i], Offset(centre, size.height - 8), i == choisi ? doux.copyWith(color: p.texte) : doux, ancre: Alignment.center, echelle: echelle);
      }
    }
  }
}

// ————— Ligne d'argent —————

class PointArgent {
  const PointArgent(this.date, this.valeur, {this.prevu = false});
  final DateTime date;
  final int valeur;
  final bool prevu;
}

/// L'argent au fil des mois. Ce qui est prévu est en pointillés : ce n'est pas arrivé.
class LigneArgent extends StatelessWidget {
  const LigneArgent(this.points, {super.key, this.choisi, this.surChoix, this.hauteur = 176, this.titre = 'Argent détenu'});

  final List<PointArgent> points;
  final int? choisi;
  final ValueChanged<int>? surChoix;
  final double hauteur;
  final String titre;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    return _Toile(
      hauteur: hauteur,
      nombre: points.length,
      choisi: choisi,
      surChoix: surChoix,
      description: points.isEmpty
          ? titre
          : '$titre\u00A0: de ${context.dit(points.first.valeur)} en ${moisEtAnnee(points.first.date)} à ${context.dit(points.last.valeur)} en ${moisEtAnnee(points.last.date)}.',
      rang: (o, s) => points.length < 2 ? 0 : ((o.dx - _PeintreLigne.gauche) / ((s.width - _PeintreLigne.gauche - _PeintreLigne.droite) / (points.length - 1))).round().clamp(0, points.length - 1),
      peindre: (t, e) => _PeintreLigne(context.palette, t, e, points, choisi, masque),
    );
  }
}

class _PeintreLigne extends _Peintre {
  _PeintreLigne(Palette p, double t, TextScaler e, this.points, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll([for (final x in points) (x.valeur, x.date, x.prevu)]), choisi, masque));
  static const gauche = 44.0, droite = 12.0;

  final List<PointArgent> points;
  final int? choisi;
  final bool masque;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final valeurs = [for (final x in points) x.valeur];
    final mini = math.min(0, valeurs.reduce(math.min)), maxi = math.max(1, valeurs.reduce(math.max));
    final crans = graduations(mini, maxi, nombre: 3);
    final bas = size.height - 22;
    double y(num v) => bas - (bas - 10) * (v - crans.first) / (crans.last - crans.first);
    double x(int i) => points.length == 1 ? (gauche + size.width) / 2 : gauche + (size.width - gauche - droite) * i / (points.length - 1);
    axe(canvas, size, crans, y, gauche, masque: masque);
    if (mini < 0) {
      // Sous zéro : la zone à éviter, nommée et pas seulement colorée.
      canvas.drawRect(Rect.fromLTRB(gauche, y(0), size.width, bas), Paint()..color = p.piment.withValues(alpha: 0.09));
      _ecrire(canvas, 'sous zéro', Offset(gauche + 6, y(0) + 10), doux, echelle: echelle);
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, gauche + (size.width - gauche) * t, size.height));
    final reels = points.indexWhere((x) => x.prevu);
    final dernierReel = reels < 0 ? points.length - 1 : math.max(0, reels - 1);
    final ligne = Path();
    for (var i = 0; i <= dernierReel; i++) {
      i == 0 ? ligne.moveTo(x(i), y(valeurs[i])) : ligne.lineTo(x(i), y(valeurs[i]));
    }
    final aire = Path.from(ligne)
      ..lineTo(x(dernierReel), y(math.max(0, crans.first)))
      ..lineTo(x(0), y(math.max(0, crans.first)))
      ..close();
    canvas.drawPath(aire, Paint()..color = p.serieIndigo.withValues(alpha: 0.1));
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = p.serieIndigo;
    canvas.drawPath(ligne, trait);
    if (reels >= 0) {
      final prevue = Path()..moveTo(x(dernierReel), y(valeurs[dernierReel]));
      for (var i = dernierReel + 1; i < points.length; i++) {
        prevue.lineTo(x(i), y(valeurs[i]));
      }
      for (final m in prevue.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 9) {
          canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), trait);
        }
      }
    }
    canvas.restore();
    void point(int i) {
      final o = Offset(x(i), y(valeurs[i]));
      canvas.drawCircle(o, 6.5, Paint()..color = p.surface);
      canvas.drawCircle(o, 4.5, Paint()..color = p.serieIndigo);
    }

    if (choisi != null && choisi! < points.length) {
      canvas.drawLine(Offset(x(choisi!), 4), Offset(x(choisi!), bas), Paint()..color = p.texte.withValues(alpha: 0.35));
      point(choisi!);
    } else if (t > 0.98) {
      point(points.length - 1);
    }
    final saut = math.max(1, (points.length * 38 / (size.width - gauche)).ceil());
    for (var i = points.length - 1; i >= 0; i -= saut) {
      final d = points[i].date;
      // Dès qu'on dépasse un an, « janvier » ne suffit plus.
      final texte = points.length > 18 ? "${d.month}/${(d.year % 100).toString().padLeft(2, '0')}" : moisCourt(d);
      _ecrire(canvas, texte, Offset(x(i), size.height - 8), doux, ancre: i == points.length - 1 ? Alignment.centerRight : Alignment.center, echelle: echelle);
    }
  }
}

// ————— Calendrier de cauris —————

/// Un mois de dépenses, jour par jour. Plus le cauri est gros et foncé, plus la journée a coûté.
class CalendrierCauris extends StatelessWidget {
  const CalendrierCauris({super.key, required this.mois, required this.parJour, required this.aujourdhui, this.choisi, this.surChoix});

  final DateTime mois;
  final Map<DateTime, int> parJour;
  final DateTime aujourdhui;
  final DateTime? choisi;
  final ValueChanged<DateTime>? surChoix;

  /// Les bornes des quatre paliers : les quartiles des jours où l'on a dépensé.
  static List<int> paliers(Iterable<int> valeurs) {
    final v = valeurs.where((x) => x > 0).toList()..sort();
    return v.isEmpty ? const [] : [for (final q in [1, 2, 3]) v[(v.length - 1) * q ~/ 4]];
  }

  static int palier(int valeur, List<int> bornes) => valeur <= 0 ? -1 : bornes.where((b) => valeur > b).length;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final jours = joursDansLeMois(mois.year, mois.month);
    final decalage = DateTime(mois.year, mois.month).weekday - 1;
    final bornes = paliers(parJour.entries.where((e) => e.key.year == mois.year && e.key.month == mois.month).map((e) => e.value));
    return Column(
      children: [
        Row(children: [
          for (final j in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
            Expanded(child: ExcludeSemantics(child: Center(child: Text(j, style: manrope(11.5, graisse: 680, couleur: p.texteDoux))))),
        ]),
        const SizedBox(height: 4),
        for (var s = 0; s * 7 < decalage + jours; s++)
          Row(children: [
            for (var c = 0; c < 7; c++)
              Expanded(child: s * 7 + c < decalage || s * 7 + c >= decalage + jours ? const SizedBox(height: 48) : _jour(context, DateTime(mois.year, mois.month, s * 7 + c - decalage + 1), bornes)),
          ]),
      ],
    );
  }

  Widget _jour(BuildContext context, DateTime d, List<int> bornes) {
    final p = context.palette;
    final v = parJour[d] ?? 0;
    final palier = CalendrierCauris.palier(v, bornes);
    final futur = d.isAfter(aujourdhui);
    final actif = d == choisi;
    return Semantics(
      button: !futur,
      selected: actif,
      label: '${dateCourte(d)}, ${futur ? 'à venir' : v <= 0 ? 'rien dépensé' : context.dit(v)}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: futur || surChoix == null ? null : () => surChoix!(d),
        radius: 26,
        child: SizedBox(
          height: 48,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: actif ? p.bissap.withValues(alpha: 0.14) : null,
              border: d == aujourdhui ? Border.all(color: p.bissap, width: 1.5) : null,
            ),
            child: CustomPaint(painter: _PeintreJour(p, palier, futur), child: Align(alignment: const Alignment(0, 0.98), child: Text('${d.day}', style: manrope(10.5, graisse: 650, couleur: futur ? p.texteDoux.withValues(alpha: 0.55) : p.texteDoux)))),
          ),
        ),
      ),
    );
  }
}

class _PeintreJour extends CustomPainter {
  _PeintreJour(this.p, this.palier, this.futur);
  final Palette p;
  final int palier;
  final bool futur;

  @override
  void paint(Canvas canvas, Size size) {
    final o = Offset(size.width / 2, size.height * 0.4);
    if (palier < 0) {
      canvas.drawCircle(o, futur ? 1.6 : 2.6, Paint()..color = p.pyrogravure.withValues(alpha: futur ? 0.25 : 0.5));
      return;
    }
    final r = const [5.0, 7.0, 9.0, 11.0][palier];
    final corps = Rect.fromCenter(center: o, width: r * 2, height: r * 2.5);
    canvas.drawOval(corps, Paint()..color = p.rampe[palier]);
    // La fente du cauri, et ses dents.
    final clair = p.sombre ? (palier == 3) : (palier == 0);
    final trait = Paint()
      ..color = (clair ? const Color(0xFF2B1A0E) : const Color(0xFFFDF9F0)).withValues(alpha: 0.75)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(o - Offset(0, r * 0.8), o + Offset(0, r * 0.8), trait);
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(o + Offset(-r * 0.28, i * r * 0.5), o + Offset(r * 0.28, i * r * 0.5), trait..strokeWidth = 0.9);
    }
  }

  @override
  bool shouldRepaint(_PeintreJour a) => a.palier != palier || a.p != p || a.futur != futur;
}

// ————— La rivière du salaire —————

class Bras {
  const Bras(this.nom, this.valeur, this.couleur);
  final String nom;
  final int valeur;
  final Color couleur;
}

/// Ce qui est entré se partage en bras de rivière, chacun aussi large que sa part.
/// Principe du diagramme de Sankey (d3-sankey, BSD-3), redessiné pour un téléphone tenu debout.
class RiviereSalaire extends StatelessWidget {
  const RiviereSalaire({super.key, required this.sources, required this.bras, this.choisi, this.surChoix});

  final List<Bras> sources;
  final List<Bras> bras;
  final int? choisi;
  final ValueChanged<int>? surChoix;

  @override
  Widget build(BuildContext context) {
    final masque = context.masque;
    final hauteur = math.max(230.0, bras.length * 46.0 + 20);
    final total = bras.fold(0, (s, b) => s + b.valeur);
    return _Toile(
      hauteur: hauteur,
      nombre: bras.length,
      choisi: choisi,
      surChoix: surChoix,
      description: 'Où va l’argent\u00A0: ${[for (final b in bras) '${b.nom} ${total == 0 ? 0 : (b.valeur * 100 / total).round()} pour cent'].join(', ')}.',
      rang: (o, s) {
        final rangs = _PeintreRiviere.disposer(bras, s.height);
        // La ligne de texte fait partie de la cible : un bras fin se touche quand même.
        var meilleur = -1;
        var ecart = double.infinity;
        for (final (i, r) in rangs.indexed) {
          final d = (o.dy - r.center.dy).abs();
          if (d < ecart) {
            ecart = d;
            meilleur = i;
          }
        }
        return meilleur;
      },
      peindre: (t, e) => _PeintreRiviere(context.palette, t, e, sources, bras, choisi, masque),
    );
  }
}

class _PeintreRiviere extends _Peintre {
  _PeintreRiviere(Palette p, double t, TextScaler e, this.sources, this.bras, this.choisi, this.masque)
      : super(p, t, e, (Object.hashAll([for (final b in [...sources, ...bras]) (b.nom, b.valeur)]), choisi, masque));

  final List<Bras> sources;
  final List<Bras> bras;
  final int? choisi;
  final bool masque;

  static const _ecart = 10.0, _minimum = 5.0, _noeud = 11.0;

  /// Les arrivées, de haut en bas : au moins 5 points chacune, et la place d'écrire son nom.
  static List<Rect> disposer(List<Bras> bras, double hauteur) {
    final total = math.max(1, bras.fold(0, (s, b) => s + b.valeur));
    const ligne = 36.0;
    final libre = hauteur - bras.length * ligne;
    var y = 0.0;
    return [
      for (final b in bras)
        () {
          final place = ligne + libre * b.valeur / total;
          final epaisseur = math.max(_minimum, place - _ecart);
          final r = Rect.fromLTWH(0, y + (place - epaisseur) / 2, 0, epaisseur);
          y += place;
          return r;
        }(),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (bras.isEmpty) return;
    final arrivees = disposer(bras, size.height);
    final xSource = 0.0, xArrivee = size.width * 0.42;
    final totalBras = math.max(1, bras.fold(0, (s, b) => s + b.valeur));
    // Le salaire à gauche, d'un seul bloc : ses bras partent dans l'ordre des arrivées, sans se croiser.
    final hautSource = size.height * 0.62, debut = (size.height - hautSource) / 2;
    var y = debut;
    for (final (i, b) in bras.indexed) {
      final h = hautSource * b.valeur / totalBras;
      final a = arrivees[i];
      final milieu = (xSource + _noeud + xArrivee) / 2;
      final eau = Path()
        ..moveTo(xSource + _noeud, y)
        ..cubicTo(milieu, y, milieu, a.top, xArrivee, a.top)
        ..lineTo(xArrivee, a.bottom)
        ..cubicTo(milieu, a.bottom, milieu, y + h, xSource + _noeud, y + h)
        ..close();
      final vif = choisi == null || choisi == i;
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, _noeud + (xArrivee - _noeud) * t + 1, size.height));
      canvas.drawPath(
        eau,
        Paint()
          ..shader = LinearGradient(colors: [p.pyrogravure.withValues(alpha: vif ? 0.3 : 0.1), b.couleur.withValues(alpha: vif ? 0.62 : 0.2)])
              .createShader(Rect.fromLTRB(xSource, 0, xArrivee, 1)),
      );
      canvas.restore();
      if (t > 0.9) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(Rect.fromLTRB(xArrivee, a.top, xArrivee + _noeud * 0.7, a.bottom), topRight: const Radius.circular(4), bottomRight: const Radius.circular(4)),
          Paint()..color = b.couleur.withValues(alpha: vif ? 1 : 0.4),
        );
      }
      final xTexte = xArrivee + _noeud + 6;
      final fort = manrope(13, graisse: choisi == i ? 800 : 680, couleur: p.texte);
      _ecrire(canvas, b.nom, Offset(xTexte, a.center.dy - 8), fort, largeur: size.width - xTexte, echelle: echelle);
      final part = '${(b.valeur * 100 / totalBras).round()}$fine%';
      _ecrire(canvas, masque ? part : '${fcfa(b.valeur)} · $part', Offset(xTexte, a.center.dy + 8), doux.copyWith(fontSize: 11.5), largeur: size.width - xTexte, echelle: echelle);
      y += h;
    }
    // La source, coupée selon d'où vient l'argent.
    final totalSources = math.max(1, sources.fold(0, (s, b) => s + b.valeur));
    var haut = debut;
    for (final s in sources) {
      final h = hautSource * s.valeur / totalSources;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(xSource, haut, xSource + _noeud, math.max(haut + 2, haut + h - 2)), const Radius.circular(4)), Paint()..color = s.couleur);
      haut += h;
    }
  }
}

// ————— La cascade du bulletin —————

class Marche {
  const Marche(this.nom, this.valeur, {this.total = false});
  final String nom;

  /// Positif : un gain ; négatif : une retenue.
  final int valeur;
  final bool total;
}

/// Du salaire de base au net : chaque ligne part d'où la précédente s'est arrêtée.
class Cascade extends StatelessWidget {
  const Cascade(this.marches, {super.key});
  final List<Marche> marches;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var courant = 0, maximum = 1;
    final bornes = <(int, int)>[];
    for (final m in marches) {
      final debut = m.total ? 0 : courant;
      courant = m.total ? m.valeur : courant + m.valeur;
      bornes.add((math.min(debut, courant), math.max(debut, courant)));
      maximum = math.max(maximum, math.max(debut, courant));
    }
    return Column(
      children: [
        for (final (i, m) in marches.indexed)
          Semantics(
            label: '${m.nom}\u00A0: ${m.valeur < 0 ? 'moins ' : ''}${context.dit(m.valeur.abs())}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(m.nom, style: manrope(14, graisse: m.total ? 760 : 560, couleur: p.texte))),
                      const SizedBox(width: 8),
                      Text(m.total ? context.f(m.valeur) : context.fSigne(m.valeur), style: fraunces(m.total ? 18 : 15.5, couleur: p.texte)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: m.total ? 10 : 7,
                    child: LayoutBuilder(builder: (context, c) {
                      final (a, b) = bornes[i];
                      return Stack(children: [
                        Positioned(
                          left: c.maxWidth * math.max(0, a) / maximum,
                          width: math.max(2, c.maxWidth * (b - math.max(0, a)) / maximum),
                          top: 0,
                          bottom: 0,
                          child: DecoratedBox(decoration: BoxDecoration(color: m.total ? p.serieIndigo : m.valeur < 0 ? p.serieBissap : p.serieMiel, borderRadius: BorderRadius.circular(4))),
                        ),
                      ]);
                    }),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Une petite barre horizontale pour classer des sommes entre elles.
class BarreClassee extends StatelessWidget {
  const BarreClassee({super.key, required this.nom, required this.valeur, required this.maximum, this.detail, this.icone, this.surAppui});

  final String nom;
  final int valeur;
  final int maximum;
  final String? detail;
  final IconData? icone;
  final VoidCallback? surAppui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: surAppui,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          children: [
            Row(children: [
              if (icone != null) ...[Icon(icone, size: 19, color: p.texteDoux), const SizedBox(width: 10)],
              Expanded(
                child: DeuxBouts(
                  Text(nom, style: manrope(14.5, graisse: 640, couleur: p.texte)),
                  Text.rich(TextSpan(children: [
                    if (detail != null) TextSpan(text: '$detail   ', style: manrope(12.5, graisse: 620, couleur: p.texteDoux)),
                    TextSpan(text: context.f(valeur), style: fraunces(16, couleur: p.texte)),
                  ])),
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: maximum <= 0 ? 0.0 : math.max(0.006, valeur / maximum).clamp(0.0, 1.0).toDouble(),
                child: Container(height: 7, decoration: BoxDecoration(color: p.serieMiel, borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un cauri en légende du calendrier, pour chaque palier.
class EchelleCauris extends StatelessWidget {
  const EchelleCauris({super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('moins', style: manrope(11.5, couleur: context.palette.texteDoux)),
          for (var i = 0; i < 4; i++) SizedBox(width: 28, height: 30, child: CustomPaint(painter: _PeintreJour(context.palette, i, false))),
          Text('plus', style: manrope(11.5, couleur: context.palette.texteDoux)),
        ],
      );
}
