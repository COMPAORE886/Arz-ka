/// La calebasse qui se remplit : un bol pyrogravé dont le contenu ondule et suit le montant.
/// Les motifs brûlés ne bougent jamais ; seule la surface du liquide vit. Rien ne bouge si
/// le téléphone demande de réduire les animations.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class CalebasseLiquide extends StatefulWidget {
  const CalebasseLiquide({super.key, required this.niveau, this.alerte = false, this.taille = 96});

  /// De 0 (vide) à 1 (pleine).
  final double niveau;

  /// La calebasse est vide ou presque : son bord passe au rouge piment.
  final bool alerte;
  final double taille;

  @override
  State<CalebasseLiquide> createState() => _CalebasseLiquideState();
}

class _CalebasseLiquideState extends State<CalebasseLiquide> with SingleTickerProviderStateMixin {
  late final AnimationController _vague = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _vague.stop();
    } else if (!_vague.isAnimating) {
      _vague.repeat();
    }
  }

  @override
  void dispose() {
    _vague.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final calme = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.niveau.clamp(0.0, 1.0)),
        duration: calme ? Duration.zero : const Duration(milliseconds: 1100),
        curve: Curves.easeOutBack,
        builder: (context, niveau, _) => AnimatedBuilder(
          animation: _vague,
          builder: (context, _) => CustomPaint(
            size: Size(widget.taille, widget.taille * 0.78),
            painter: PeintreCalebasse(niveau: niveau, phase: _vague.value * 2 * math.pi, palette: p, alerte: widget.alerte),
          ),
        ),
      ),
    );
  }
}

class PeintreCalebasse extends CustomPainter {
  PeintreCalebasse({required this.niveau, required this.phase, required this.palette, this.alerte = false});

  final double niveau;
  final double phase;
  final Palette palette;
  final bool alerte;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final x0 = w * 0.04, x1 = w * 0.96;
    final bord = h * 0.2;
    final profondeur = h - bord - 1.5;
    final ovale = Rect.fromLTRB(x0, bord - profondeur, x1, bord + profondeur);
    final bol = Path()
      ..moveTo(x1, bord)
      ..arcTo(ovale, 0, math.pi, false)
      ..close();

    // Le bol, vu en coupe : l'intérieur sombre et chaud.
    canvas.drawPath(bol, Paint()..color = palette.surfaceRelevee);

    // Le contenu : du miel dont la surface ondule.
    final hautLiquide = bord + (1 - niveau) * profondeur;
    if (niveau > 0.002) {
      canvas.save();
      canvas.clipPath(bol);
      final amplitude = math.min(3.2, h * 0.04) * (niveau < 0.98 ? 1 : 0.4);
      final liquide = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 2) {
        liquide.lineTo(x, hautLiquide + math.sin(phase + x / w * 2 * math.pi * 1.3) * amplitude);
      }
      liquide
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        liquide,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [palette.miel, palette.mielProfond],
          ).createShader(Rect.fromLTRB(0, hautLiquide, w, h)),
      );
      // Un reflet sur la crête.
      final reflet = Path();
      for (var x = w * 0.18; x <= w * 0.5; x += 2) {
        final y = hautLiquide + 2.5 + math.sin(phase + x / w * 2 * math.pi * 1.3) * amplitude;
        x == w * 0.18 ? reflet.moveTo(x, y) : reflet.lineTo(x, y);
      }
      canvas.drawPath(
        reflet,
        Paint()
          ..color = Colors.white.withValues(alpha: palette.sombre ? 0.25 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // Les motifs pyrogravés, immobiles : un zigzag sous le bord, une rangée de points, des losanges.
    canvas.save();
    canvas.clipPath(bol);
    final trait = Paint()
      ..color = palette.pyrogravure.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, w * 0.012)
      ..strokeJoin = StrokeJoin.round;
    final y1 = bord + profondeur * 0.16;
    final pas = w / 14;
    final zigzag = Path()..moveTo(0, y1);
    for (var i = 0; i <= 14; i++) {
      zigzag.lineTo(i * pas + pas / 2, i.isEven ? y1 + pas * 0.55 : y1);
    }
    canvas.drawPath(zigzag, trait);
    canvas.drawLine(Offset(0, y1 - pas * 0.35), Offset(w, y1 - pas * 0.35), trait);
    final point = Paint()..color = palette.pyrogravure.withValues(alpha: 0.5);
    final y2 = bord + profondeur * 0.5;
    for (var i = 1; i < 10; i++) {
      canvas.drawCircle(Offset(w * i / 10, y2), math.max(1, w * 0.012), point);
    }
    final y3 = bord + profondeur * 0.72;
    for (var i = 1; i < 6; i++) {
      final c = Offset(w * i / 6, y3);
      final r = w * 0.035;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - r, c.dy)
          ..close(),
        trait,
      );
    }
    canvas.restore();

    // Le contour et l'ouverture de la calebasse.
    final contour = Paint()
      ..color = alerte ? palette.piment : palette.pyrogravure.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, w * 0.022);
    canvas.drawPath(bol, contour);
    canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, bord), width: x1 - x0, height: h * 0.1), contour);
  }

  @override
  bool shouldRepaint(PeintreCalebasse ancien) =>
      ancien.niveau != niveau || ancien.phase != phase || ancien.palette != palette || ancien.alerte != alerte;
}
