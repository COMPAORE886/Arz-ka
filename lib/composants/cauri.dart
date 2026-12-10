/// Le cauri dessiné : la monnaie de coquillage d'Afrique de l'Ouest, jeton et icône de Boucle.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Dessine un cauri de demi-largeur `r`, centré en `centre`, tourné de `angle` (radians).
void dessinerCauri(Canvas canvas, Offset centre, double r, Palette p, {double angle = 0, double opacite = 1}) {
  canvas.save();
  canvas.translate(centre.dx, centre.dy);
  canvas.rotate(angle);
  final corps = Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2.7);
  canvas.drawOval(
    corps.shift(Offset(r * 0.12, r * 0.18)),
    Paint()..color = Colors.black.withValues(alpha: 0.18 * opacite),
  );
  canvas.drawOval(
    corps,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: [Color.fromRGBO(253, 249, 240, opacite), Color.fromRGBO(226, 211, 182, opacite)],
      ).createShader(corps),
  );
  canvas.drawOval(
    corps,
    Paint()
      ..color = p.pyrogravure.withValues(alpha: 0.45 * opacite)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, r * 0.08),
  );
  // Les dents : de courtes crêtes dans la coque, de part et d'autre de la fente.
  final dents = Paint()
    ..color = const Color(0xFFB89C70).withValues(alpha: 0.8 * opacite)
    ..strokeWidth = math.max(0.7, r * 0.09)
    ..strokeCap = StrokeCap.round;
  for (var i = -4; i <= 4; i++) {
    final y = i * r * 0.2;
    final demi = r * 0.08 * (1 - (y / (r * 1.05)) * (y / (r * 1.05)));
    canvas.drawLine(Offset(-demi - r * 0.04, y), Offset(-demi - r * 0.3, y), dents);
    canvas.drawLine(Offset(demi + r * 0.04, y), Offset(demi + r * 0.3, y), dents);
  }
  // La fente : une amande sombre, effilée aux deux bouts.
  final fente = Path()
    ..moveTo(0, -r * 1.05)
    ..quadraticBezierTo(r * 0.16, 0, 0, r * 1.05)
    ..quadraticBezierTo(-r * 0.16, 0, 0, -r * 1.05)
    ..close();
  canvas.drawPath(fente, Paint()..color = const Color(0xFF4A2E17).withValues(alpha: 0.9 * opacite));
  canvas.restore();
}

class Cauri extends StatelessWidget {
  const Cauri({super.key, this.taille = 24, this.angle = 0});

  final double taille;
  final double angle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CustomPaint(
      size: Size(taille, taille * 1.4),
      painter: _PeintreCauri(p, angle),
    );
  }
}

class _PeintreCauri extends CustomPainter {
  _PeintreCauri(this.palette, this.angle);

  final Palette palette;
  final double angle;

  @override
  void paint(Canvas canvas, Size size) => dessinerCauri(canvas, size.center(Offset.zero), size.width / 2.3, palette, angle: angle);

  @override
  bool shouldRepaint(_PeintreCauri ancien) => ancien.palette != palette || ancien.angle != angle;
}
