/// L'arc de lune : le mois comme une lune qui décroît jusqu'à la paie. Chaque point est un jour ;
/// la lune est aujourd'hui, le cauri au bout est le jour de paie.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'cauri.dart';

class ArcLune extends StatelessWidget {
  const ArcLune({super.key, required this.joursDuCycle, required this.joursEcoules});

  final int joursDuCycle;
  final int joursEcoules;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, contraintes) {
        final w = contraintes.maxWidth;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: joursEcoules.toDouble()),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 1400),
          curve: Curves.easeOutCubic,
          builder: (context, ecoules, _) => CustomPaint(
            size: Size(w, w * 0.34),
            painter: _PeintreArc(total: math.max(1, joursDuCycle), ecoules: ecoules, palette: p),
          ),
        );
      },
    );
  }
}

class _PeintreArc extends CustomPainter {
  _PeintreArc({required this.total, required this.ecoules, required this.palette});

  final int total;
  final double ecoules;
  final Palette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rayonX = w / 2 - 22;
    final rayonY = h - 18;
    final centre = Offset(w / 2, h - 4);
    Offset sur(double t) {
      final a = math.pi + math.pi * t;
      return Offset(centre.dx + rayonX * math.cos(a), centre.dy + rayonY * math.sin(a));
    }

    final ovale = Rect.fromCenter(center: centre, width: rayonX * 2, height: rayonY * 2);
    canvas.drawArc(
      ovale,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = palette.filet
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    final t = (ecoules + 0.5) / total;
    canvas.drawArc(
      ovale,
      math.pi,
      math.pi * t.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = SweepGradient(
          center: Alignment.bottomCenter,
          startAngle: math.pi,
          endAngle: 2 * math.pi,
          colors: [palette.mielProfond, palette.miel],
        ).createShader(ovale)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i <= total; i++) {
      final passe = i <= ecoules;
      canvas.drawCircle(sur(i / total), passe ? 1.6 : 2.2, Paint()..color = passe ? palette.surface : palette.texteDoux.withValues(alpha: 0.45));
    }

    // Le cauri du jour de paie, au bout de l'arc.
    final fin = sur(1);
    dessinerCauri(canvas, fin, 9, palette, angle: -0.3);

    // La lune d'aujourd'hui : elle décroît à mesure que la paie approche.
    final ici = sur(t.clamp(0.0, 1.0));
    final r = 12.0;
    canvas.drawCircle(ici, r + 6, Paint()..color = palette.miel.withValues(alpha: 0.18));
    canvas.drawCircle(ici, r, Paint()..color = palette.miel);
    final restant = (1 - t).clamp(0.08, 1.0);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: ici, radius: r)));
    canvas.drawCircle(ici.translate(-2 * r * restant, 0), r, Paint()..color = palette.fond);
    canvas.restore();
    canvas.drawCircle(
      ici,
      r,
      Paint()
        ..color = palette.mielProfond
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_PeintreArc ancien) => ancien.ecoules != ecoules || ancien.total != total || ancien.palette != palette;
}
