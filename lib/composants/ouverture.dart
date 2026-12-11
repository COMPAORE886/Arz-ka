/// L'ouverture d'Arzèka : un cauri trace un anneau de miel dans l'espace, la boucle se ferme,
/// le nom apparaît, puis l'anneau s'élargit en fenêtre sur l'application. Moins de deux secondes.
/// Principe pris à l'ouverture du site Loopsii (Stas Bondar et Oleksandr Burdin, racontée sur Codrops) :
/// le cercle du logo est lui-même le décor d'entrée. Tout est redessiné ici.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domaine/nom.dart';
import '../theme/theme.dart';
import 'cauri.dart';

/// La même couleur que l'écran de lancement d'Android : aucun éclair entre les deux.
const couleurOuverture = Color(0xFF2A0A18);

class Ouverture extends StatefulWidget {
  const Ouverture({super.key, required this.prete, required this.surFin});

  /// Les données sont lues : l'anneau peut s'ouvrir.
  final bool prete;
  final VoidCallback surFin;

  @override
  State<Ouverture> createState() => _OuvertureState();
}

class _OuvertureState extends State<Ouverture> with SingleTickerProviderStateMixin {
  static const _duree = Duration(milliseconds: 1750);

  /// Le moment où tout est dit : on n'attend ici que si les données ne sont pas encore lues.
  static const _palier = 0.73;

  late final AnimationController _temps = AnimationController(vsync: this, duration: _duree);
  bool _partie = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_partie) return;
    _partie = true;
    if (context.calme) {
      scheduleMicrotask(_finir);
    } else {
      _temps.animateTo(_palier).whenComplete(_ouvrir);
    }
  }

  @override
  void didUpdateWidget(Ouverture ancien) {
    super.didUpdateWidget(ancien);
    if (widget.prete && !ancien.prete && !_temps.isAnimating) _ouvrir();
  }

  void _ouvrir() {
    if (!mounted || !widget.prete || _temps.value < _palier) return;
    _temps.forward().whenComplete(_finir);
  }

  void _finir() {
    if (mounted) widget.surFin();
  }

  /// Toucher l'écran : droit à l'application.
  void _passer() {
    if (!widget.prete || _temps.value >= _palier) return;
    _temps.value = _palier;
    _ouvrir();
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.calme) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent, systemNavigationBarContrastEnforced: false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _passer,
          child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: PeintreOuverture(_temps))),
        ),
      ),
    );
  }
}

class PeintreOuverture extends CustomPainter {
  PeintreOuverture(this.temps) : super(repaint: temps);

  final Animation<double> temps;

  static const _miel = Color(0xFFE9B44C), _mielClair = Color(0xFFFFE3A3), _mielProfond = Color(0xFF9C5F16);

  /// L'avancement d'un geste qui va de [de] à [a] dans le temps total.
  static double _part(double t, double de, double a, [Curve courbe = Curves.linear]) => courbe.transform(((t - de) / (a - de)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final t = temps.value;
    final centre = Offset(size.width / 2, size.height * 0.46);
    final rayon = math.min(size.width, size.height) * 0.23;
    final trace = _part(t, 0.02, 0.5, const Cubic(0.5, 0.02, 0.22, 1));
    final redresse = _part(t, 0.22, 0.6, Curves.easeInOutCubic);
    final ferme = _part(t, 0.47, 0.78, Curves.easeOutQuad);
    final fenetre = _part(t, 0.75, 1, const Cubic(0.7, 0, 0.5, 1));

    // Le plus loin qu'un coin de l'écran puisse être du centre : la fenêtre doit le dépasser.
    final portee = math.sqrt(math.pow(size.width / 2, 2) + math.pow(math.max(centre.dy, size.height - centre.dy), 2));
    final grand = rayon + (portee * 1.06 - rayon) * fenetre;

    // Le fond de bissap, percé par la fenêtre qui grandit.
    final ecran = Offset.zero & size;
    final fond = Path()..addRect(ecran);
    if (fenetre > 0) {
      fond
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: centre, radius: grand * _part(t, 0.75, 0.86, Curves.easeOut)));
    }
    final lueur = _part(t, 0, 0.35, Curves.easeOut);
    canvas.drawPath(
      fond,
      Paint()
        ..shader = RadialGradient(
          colors: [Color.lerp(couleurOuverture, const Color(0xFF74183D), lueur)!, Color.lerp(couleurOuverture, const Color(0xFF4A0F29), lueur)!, couleurOuverture],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: portee)),
    );

    // La boucle se ferme : une lueur, deux ondes et une gerbe de miel.
    if (ferme > 0 && ferme < 1) {
      final reste = 1 - ferme;
      canvas.drawCircle(
        centre,
        rayon * (1.5 + ferme),
        Paint()
          ..shader = RadialGradient(
            colors: [_miel.withValues(alpha: 0), _mielClair.withValues(alpha: 0.42 * reste), _miel.withValues(alpha: 0)],
            stops: const [0.28, 0.56, 1],
          ).createShader(Rect.fromCircle(center: centre, radius: rayon * (1.5 + ferme))),
      );
      for (final (retard, force) in const [(0.0, 0.75), (0.22, 0.45)]) {
        final o = _part(ferme, retard, 1);
        if (o <= 0) continue;
        canvas.drawCircle(
          centre,
          rayon * (1 + o * 1.05),
          Paint()
            ..color = _mielClair.withValues(alpha: force * (1 - o))
            ..style = PaintingStyle.stroke
            ..strokeWidth = rayon * 0.075 * (1 - o * 0.8),
        );
      }
      for (var i = 0; i < 28; i++) {
        final angle = i / 28 * 2 * math.pi + 0.35 * math.sin(i * 7.0);
        final elan = 0.55 + 0.75 * ((i * 5) % 9) / 9;
        final la = Offset(math.cos(angle), math.sin(angle));
        // Un grain file puis se pose : sa traîne raccourcit avec lui.
        canvas.drawLine(
          centre + la * rayon * (1.04 + math.max(0, ferme - 0.16 * reste) * elan),
          centre + la * rayon * (1.06 + ferme * elan),
          Paint()
            ..color = (i.isEven ? _mielClair : _miel).withValues(alpha: math.min(1, reste * 1.7))
            ..strokeCap = StrokeCap.round
            ..strokeWidth = rayon * (0.026 + 0.03 * ((i * 3) % 4) / 4) * (0.35 + 0.65 * reste),
        );
      }
    }

    _anneau(canvas, centre, grand, rayon, trace, redresse, fenetre, _part(t, 0.56, 0.82, Curves.easeInOut));

    // Le nom monte dans l'anneau, lettre après lettre, et s'efface quand la fenêtre s'ouvre.
    const nom = nomApp;
    final lettres = [
      for (final l in nom.split('')) TextPainter(text: TextSpan(text: l, style: fraunces(rayon * 0.44, graisse: 620, couleur: const Color(0xFFFFF4E2))), textDirection: TextDirection.ltr)..layout(),
    ];
    var x = centre.dx - lettres.fold(0.0, (s, l) => s + l.width) / 2;
    for (final (i, l) in lettres.indexed) {
      final monte = _part(t, 0.4 + i * 0.026, 0.62 + i * 0.026, Curves.easeOutBack);
      final vue = _part(t, 0.4 + i * 0.026, 0.52 + i * 0.026) * (1 - _part(t, 0.75, 0.84));
      if (vue > 0) {
        canvas.saveLayer(Rect.fromLTWH(x - 4, centre.dy - rayon, l.width + 8, rayon * 2), Paint()..color = Colors.white.withValues(alpha: vue));
        l.paint(canvas, Offset(x, centre.dy - l.height / 2 + rayon * 0.3 * (1 - monte)));
        canvas.restore();
      }
      x += l.width;
      l.dispose();
    }
  }

  /// L'anneau vu dans l'espace : couché au départ, il se redresse face à nous pendant qu'il se trace.
  void _anneau(Canvas canvas, Offset centre, double grand, double rayon, double trace, double redresse, double fenetre, double eclat) {
    if (trace <= 0) return;
    final penche = (1 - redresse) * 1.22;
    final roulis = (1 - redresse) * -0.5;
    const brins = 84;
    Offset place(double angle, double cosP) => Offset(math.cos(angle), math.sin(angle) * cosP);
    double profondeur(double angle) => math.sin(angle) * math.sin(penche);
    final cosP = math.cos(penche);
    const depart = -math.pi / 2;
    final tete = depart + trace * 2 * math.pi;
    final epaisseur = rayon * 0.13 * (1 - fenetre * 0.35);
    final eteint = 1 - _part(fenetre, 0.72, 1);

    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(roulis);
    final pinceau = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    if (redresse < 1) {
      final visibles = (brins * trace).ceil();
      // Les brins du fond d'abord : ceux de devant passent par-dessus.
      final ordre = [for (var i = 0; i < visibles; i++) i]..sort((a, b) => profondeur(depart + a / brins * 2 * math.pi).compareTo(profondeur(depart + b / brins * 2 * math.pi)));
      for (final i in ordre) {
        final a = depart + i / brins * 2 * math.pi;
        final b = math.min(tete, depart + (i + 1) / brins * 2 * math.pi);
        final z = profondeur((a + b) / 2);
        final loupe = 1 / (1 - z * 0.28);
        pinceau
          ..color = Color.lerp(_mielProfond, _miel, ((z + 1) / 2 + 0.15).clamp(0, 1))!
          ..strokeWidth = epaisseur * loupe;
        canvas.drawLine(place(a, cosP) * grand * loupe, place(b, cosP) * grand * loupe, pinceau);
      }
    } else {
      final cadre = Rect.fromCircle(center: Offset.zero, radius: grand);
      // Le métal prend ses reflets peu à peu, sans saut au moment où l'anneau nous fait face.
      final mat = Color.lerp(_mielProfond, _miel, 0.65)!, poli = math.min(1.0, eclat * 5);
      pinceau
        ..strokeWidth = epaisseur
        ..shader = SweepGradient(
          colors: [
            for (final c in const [_miel, _mielProfond, _miel, _mielClair, _miel]) Color.lerp(mat, c, poli)!.withValues(alpha: eteint),
          ],
          transform: const GradientRotation(0.2),
        ).createShader(cadre);
      canvas.drawArc(cadre, depart, math.min(trace, 0.9999) * 2 * math.pi, false, pinceau);
      // Un éclat fait le tour de l'anneau fermé, comme une lumière sur du métal.
      if (eclat > 0 && eclat < 1) {
        final ou = depart + eclat * 2 * math.pi;
        for (final (demi, force) in const [(0.5, 0.35), (0.3, 0.5), (0.12, 0.9)]) {
          canvas.drawArc(
            cadre,
            ou - demi,
            demi * 2,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = epaisseur * 0.5
              ..color = const Color(0xFFFFF8E6).withValues(alpha: force * math.sin(eclat * math.pi)),
          );
        }
      }
    }
    // Le cauri mène le trait, plus gros quand il passe devant nous.
    if (eteint > 0) {
      final loupe = 1 / (1 - profondeur(tete) * 0.28);
      dessinerCauri(canvas, place(tete, cosP) * grand * loupe, rayon * 0.15 * loupe * (1 + fenetre * 0.6), Palette.clair, angle: tete + math.pi, opacite: eteint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PeintreOuverture ancien) => false;
}
