/// Le cercle d'une tontine : une main par tour. Les tours passés sont pleins, le mien porte un cauri.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'cauri.dart';

class CercleTontine extends StatelessWidget {
  const CercleTontine({super.key, required this.parts, required this.tour, required this.monTour, this.taille = 180, this.centre});

  final int parts;

  /// Le tour en cours, de 1 à parts ; parts + 1 quand tout est passé.
  final int tour;
  final int monTour;
  final double taille;
  final Widget? centre;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tailleCauri = taille * 0.15;
    final angle = _angle(monTour, parts);
    final rayon = taille / 2 - tailleCauri * 0.75;
    return Semantics(
      label: tour > parts ? 'Tontine terminée, $parts tours' : 'Tour $tour sur $parts. Ton tour est le $monTour',
      child: SizedBox.square(
        dimension: taille,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: context.calme ? Duration.zero : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) => CustomPaint(size: Size.square(taille), painter: _Peintre(p, parts, tour, monTour, tailleCauri, t)),
            ),
            Transform.translate(
              offset: Offset(math.cos(angle) * rayon, math.sin(angle) * rayon),
              child: Cauri(taille: tailleCauri, angle: angle + math.pi / 2),
            ),
            if (centre != null) SizedBox(width: taille * 0.58, child: centre),
          ],
        ),
      ),
    );
  }
}

double _angle(int tour, int parts) => -math.pi / 2 + (tour - 1) * 2 * math.pi / parts;

class _Peintre extends CustomPainter {
  _Peintre(this.p, this.parts, this.tour, this.monTour, this.cauri, this.t);

  final Palette p;
  final int parts;
  final int tour;
  final int monTour;
  final double cauri;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final rayon = size.width / 2 - cauri * 0.75;
    canvas.drawCircle(
      centre,
      rayon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = p.filet,
    );
    // Le chemin déjà parcouru par la cagnotte.
    final fait = (math.min(tour, parts + 1) - 1) / parts;
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: rayon),
      -math.pi / 2,
      2 * math.pi * fait * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4
        ..color = p.mielProfond,
    );
    final gros = math.min(cauri * 0.34, math.pi * rayon / parts * 0.7);
    for (var i = 1; i <= parts; i++) {
      if (i == monTour) continue;
      final o = centre + Offset(math.cos(_angle(i, parts)), math.sin(_angle(i, parts))) * rayon;
      final passe = i < tour;
      canvas.drawCircle(o, gros + 2, Paint()..color = p.surface);
      canvas.drawCircle(
        o,
        gros,
        Paint()
          ..style = passe ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = passe ? p.mielProfond : (i == tour ? p.bissap : p.pyrogravure.withValues(alpha: 0.55)),
      );
      if (i == tour) canvas.drawCircle(o, gros * 0.5, Paint()..color = p.bissap);
    }
  }

  @override
  bool shouldRepaint(_Peintre a) => a.t != t || a.p != p || a.tour != tour || a.parts != parts || a.monTour != monTour;
}
