/// La pluie de cauris, le jour de la paie : des cauris tombent, rebondissent et s'entassent dans une calebasse.
/// Création pour Arzèka : un petit moteur physique (gravité, rebond amorti, frottement) dessiné image par image.
/// Rien ne tombe si le téléphone demande de réduire les animations.
library;

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'cauri.dart';

void lancerPluieDeCauris(BuildContext context, {int nombre = 36}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final calque = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entree;
  entree = OverlayEntry(builder: (_) => _Pluie(nombre: nombre, surFin: () => entree.remove()));
  calque.insert(entree);
}

class _Cauri {
  _Cauri(this.x, this.y, this.vx, this.vy, this.angle, this.vAngle, this.r);

  double x, y, vx, vy, angle, vAngle;
  final double r;
  bool pose = false;
}

class _Pluie extends StatefulWidget {
  const _Pluie({required this.nombre, required this.surFin});

  final int nombre;
  final VoidCallback surFin;

  @override
  State<_Pluie> createState() => _PluieState();
}

class _PluieState extends State<_Pluie> with SingleTickerProviderStateMixin {
  late final Ticker _horloge = createTicker(_image);
  final _cauris = <_Cauri>[];
  final _hasard = math.Random();
  Duration _avant = Duration.zero;
  double _temps = 0;
  Size _taille = Size.zero;

  static const _duree = 3.2;

  @override
  void initState() {
    super.initState();
    _horloge.start();
  }

  @override
  void dispose() {
    _horloge.dispose();
    super.dispose();
  }

  void _semer(Size taille) {
    for (var i = 0; i < widget.nombre; i++) {
      _cauris.add(_Cauri(
        taille.width * (0.22 + _hasard.nextDouble() * 0.56),
        -40 - _hasard.nextDouble() * taille.height * 0.7,
        (_hasard.nextDouble() - 0.5) * 120,
        _hasard.nextDouble() * 120,
        _hasard.nextDouble() * math.pi * 2,
        (_hasard.nextDouble() - 0.5) * 9,
        9 + _hasard.nextDouble() * 5,
      ));
    }
  }

  /// Le fond de la calebasse, à la hauteur x (une demi-ellipse posée en bas de l'écran).
  double _fond(double x, Rect bol) {
    final u = (x - bol.center.dx) / (bol.width / 2);
    if (u.abs() >= 1) return double.infinity;
    return bol.top + bol.height * math.sqrt(1 - u * u);
  }

  Rect _bol(Size s) => Rect.fromLTWH(s.width * 0.14, s.height * 0.72, s.width * 0.72, s.height * 0.2);

  void _image(Duration ecoule) {
    final dt = math.min(0.033, (ecoule - _avant).inMicroseconds / 1e6);
    _avant = ecoule;
    _temps += dt;
    if (_taille == Size.zero) return;
    final bol = _bol(_taille);
    for (final c in _cauris) {
      if (c.pose) continue;
      c.vy += 1900 * dt;
      c.x += c.vx * dt;
      c.y += c.vy * dt;
      c.angle += c.vAngle * dt;
      // Les cauris déjà posés relèvent le fond : ils s'entassent.
      final tas = _cauris.where((o) => o.pose && (o.x - c.x).abs() < c.r * 1.6).length * c.r * 0.55;
      final fond = _fond(c.x, bol) - c.r - tas;
      if (c.y >= fond) {
        c.y = fond;
        if (c.vy.abs() < 140) {
          c.pose = true;
        } else {
          c.vy *= -0.34;
          c.vx = c.vx * 0.6 + (c.x < bol.center.dx ? 30 : -30);
          c.vAngle *= 0.5;
        }
      }
    }
    if (_temps > _duree) {
      _horloge.stop();
      widget.surFin();
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        if (_taille == Size.zero) {
          _taille = c.biggest;
          _semer(_taille);
        }
        final fondu = _temps < _duree - 0.6 ? 1.0 : ((_duree - _temps) / 0.6).clamp(0.0, 1.0);
        return CustomPaint(size: c.biggest, painter: _PeintrePluie(_cauris, _bol(_taille), p, fondu, math.min(1, _temps / 0.35)));
      }),
    );
  }
}

class _PeintrePluie extends CustomPainter {
  _PeintrePluie(this.cauris, this.bol, this.palette, this.opacite, this.apparition);

  final List<_Cauri> cauris;
  final Rect bol;
  final Palette palette;
  final double opacite;
  final double apparition;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.fond.withValues(alpha: 0.55 * opacite * apparition));
    final ovale = Rect.fromLTRB(bol.left, bol.top - bol.height, bol.right, bol.bottom);
    final forme = Path()
      ..moveTo(bol.right, bol.top)
      ..arcTo(ovale, 0, math.pi, false)
      ..close();
    canvas.drawPath(forme, Paint()..color = palette.miel.withValues(alpha: 0.9 * opacite * apparition));
    for (final c in cauris) {
      dessinerCauri(canvas, Offset(c.x, c.y), c.r, palette, angle: c.angle, opacite: opacite);
    }
    canvas.drawPath(
      forme,
      Paint()
        ..color = palette.pyrogravure.withValues(alpha: opacite * apparition)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(bol.center.dx, bol.top), width: bol.width, height: bol.height * 0.22),
      Paint()
        ..color = palette.pyrogravure.withValues(alpha: opacite * apparition)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_PeintrePluie ancien) => true;
}
