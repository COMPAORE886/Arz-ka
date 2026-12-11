/// La calebasse qui se remplit : une coque douce, sans contour, où le miel se devine à travers la paroi.
/// Le rang de points ne bouge jamais ; seule la surface du liquide respire. Rien ne bouge si
/// le téléphone demande de réduire les animations.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class CalebasseLiquide extends StatefulWidget {
  const CalebasseLiquide({super.key, required this.niveau, this.alerte = false, this.taille = 96});

  /// De 0 (vide) à 1 (pleine).
  final double niveau;

  /// La calebasse est vide ou presque : la coque et le fond rougissent doucement.
  final bool alerte;
  final double taille;

  @override
  State<CalebasseLiquide> createState() => _CalebasseLiquideState();
}

class _CalebasseLiquideState extends State<CalebasseLiquide> with SingleTickerProviderStateMixin {
  late final AnimationController _vague = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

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
        curve: Curves.easeOutCubic,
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

  /// Demi-largeur de la calebasse, de l'ouverture (0) au fond (1), pour un ventre de 1.
  static double _galbe(double t) {
    const ventre = 0.36;
    if (t <= ventre) return math.sqrt(1 - math.pow((ventre - t) / 0.72, 2));
    return math.pow(1 - math.pow((t - ventre) / (1 - ventre), 2.35), 1 / 2.35).toDouble();
  }

  static Path _panse(double cx, double haut, double bas, double demi) {
    const pas = 26;
    final chemin = Path()..moveTo(cx - demi * _galbe(0), haut);
    for (var i = 1; i <= pas; i++) {
      // Plus de points vers le fond, là où la courbe tourne vite.
      final t = math.sin(i / pas * math.pi / 2);
      chemin.lineTo(cx - demi * _galbe(t), haut + (bas - haut) * t);
    }
    for (var i = pas - 1; i >= 0; i--) {
      final t = math.sin(i / pas * math.pi / 2);
      chemin.lineTo(cx + demi * _galbe(t), haut + (bas - haut) * t);
    }
    return chemin..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, cx = w / 2;
    final haut = h * 0.2, bas = h * 0.95, demi = w * 0.46;
    final paroi = w * 0.035;
    final sombre = palette.sombre;
    Color ton(Color vers, double t) => Color.lerp(palette.surface, vers, t)!;

    // Une ombre posée au sol, sans flou : un simple dégradé qui s'éteint.
    final sol = Rect.fromCenter(center: Offset(cx, bas), width: w * 0.72, height: h * 0.1);
    canvas.drawOval(
      sol,
      Paint()..shader = RadialGradient(colors: [Colors.black.withValues(alpha: sombre ? 0.34 : 0.13), Colors.transparent]).createShader(sol),
    );

    // La coque, d'une seule matière douce, éclairée par la gauche. Aucun trait de contour.
    final panse = _panse(cx, haut, bas, demi);
    final cadre = panse.getBounds();
    final argile = alerte ? Color.lerp(palette.miel, palette.piment, 0.45)! : palette.miel;
    canvas.drawPath(
      panse,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.5),
          radius: 1.15,
          colors: [ton(argile, sombre ? 0.34 : 0.24), ton(argile, sombre ? 0.2 : 0.46), ton(Color.lerp(argile, palette.pyrogravure, sombre ? 0 : 0.4)!, sombre ? 0.13 : 0.56)],
          stops: const [0, 0.62, 1],
        ).createShader(cadre),
    );

    // L'ouverture, vue d'un peu au-dessus.
    final ouverture = Rect.fromCenter(center: Offset(cx, haut), width: demi * 2 * _galbe(0), height: h * 0.2);
    canvas.drawOval(ouverture, Paint()..color = ton(argile, sombre ? 0.42 : 0.2));
    final dedans = ouverture.deflate(paroi * 0.62);
    canvas.drawOval(
      dedans,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ton(palette.pyrogravure, sombre ? 0.02 : 0.4), ton(argile, sombre ? 0.1 : 0.34)],
        ).createShader(dedans),
    );

    // Le contenu se voit à travers la coque, comme la lumière dans une calebasse fine.
    if (niveau > 0.002) {
      final hautDedans = haut + h * 0.03, basDedans = bas - paroi * 1.5;
      final t = 1 - niveau.clamp(0.0, 1.04);
      final y = hautDedans + (basDedans - hautDedans) * t;
      final demiDedans = (demi - paroi * 1.5) * _galbe(t.clamp(0.0, 0.999));
      final aplat = math.max(h * 0.012, h * 0.085 * demiDedans / demi);
      final clair = alerte ? Color.lerp(palette.piment, palette.miel, 0.35)! : palette.miel;
      final profond = alerte ? palette.piment : palette.mielProfond;
      canvas.save();
      canvas.clipPath(_panse(cx, hautDedans - h * 0.06, basDedans, demi - paroi * 1.5));
      final souffle = math.min(2.2, h * 0.026);
      final corps = Path()..moveTo(0, h);
      for (var i = 0; i <= 24; i++) {
        final u = i / 24;
        corps.lineTo(w * u, y + math.sin(phase + u * 2 * math.pi) * souffle);
      }
      corps
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        corps,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(clair, Colors.white, sombre ? 0 : 0.1)!, profond],
          ).createShader(Rect.fromLTRB(0, y, w, math.max(y + 1, bas))),
      );
      // La surface : un ovale plus clair qui se penche à peine.
      canvas.translate(cx, y);
      canvas.rotate(math.sin(phase) * 0.018);
      final nappe = Rect.fromCenter(center: Offset.zero, width: demiDedans * 2, height: aplat * 2);
      canvas.drawOval(nappe, Paint()..color = Color.lerp(clair, Colors.white, sombre ? 0.2 : 0.42)!);
      canvas.restore();
    }

    // Un seul rang de points brûlés, à peine là, qui suit le galbe.
    final point = Paint()..color = palette.pyrogravure.withValues(alpha: sombre ? 0.26 : 0.24);
    const rang = 0.47;
    for (var i = -4; i <= 4; i++) {
      final angle = i / 4.6 * math.pi / 2;
      final x = cx + demi * 0.95 * math.sin(angle);
      canvas.drawCircle(Offset(x, haut + (bas - haut) * rang + h * 0.06 * math.cos(angle)), math.max(0.8, w * 0.012) * (0.55 + 0.45 * math.cos(angle)), point);
    }

    // La lumière glisse sur le flanc gauche, et le bord de devant s'éclaire.
    final reflet = Rect.fromCenter(center: Offset(cx - demi * 0.56, haut + (bas - haut) * 0.4), width: w * 0.13, height: h * 0.4);
    canvas.save();
    canvas.translate(reflet.center.dx, reflet.center.dy);
    canvas.rotate(0.22);
    canvas.translate(-reflet.center.dx, -reflet.center.dy);
    canvas.drawOval(
      reflet,
      Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: sombre ? 0.16 : 0.5), Colors.white.withValues(alpha: 0)]).createShader(reflet),
    );
    canvas.restore();
    canvas.drawArc(
      ouverture.deflate(paroi * 0.3),
      0.12 * math.pi,
      0.76 * math.pi,
      false,
      Paint()
        ..color = Color.lerp(argile, Colors.white, sombre ? 0.35 : 0.7)!.withValues(alpha: sombre ? 0.6 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = paroi * 0.62,
    );
  }

  @override
  bool shouldRepaint(PeintreCalebasse ancien) =>
      ancien.niveau != niveau || ancien.phase != phase || ancien.palette != palette || ancien.alerte != alerte;
}
