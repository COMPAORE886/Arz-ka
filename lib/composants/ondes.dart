/// Les ondes de la voix : à chaque élan de la voix, un cercle gravé de calebasse quitte le micro et s'éloigne en
/// s'effaçant, en zigzag ou en points, comme les frises pyrogravées.
/// Idée reprise de raVe (github.com/ajm13/raVe) : les anneaux d'avant s'éloignent du centre. Rien ne bouge quand
/// le téléphone demande de réduire les animations : un seul anneau dit alors la force de la voix.
library;

import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class OndesGravees extends StatefulWidget {
  const OndesGravees({super.key, required this.niveau, required this.actif, required this.surAppui, this.taille = 220, this.libelle = 'Parler'});

  /// La force de la voix, de 0 à 1.
  final double niveau;

  /// Le micro écoute.
  final bool actif;
  final VoidCallback surAppui;
  final double taille;
  final String libelle;

  @override
  State<OndesGravees> createState() => _OndesGraveesState();
}

class _Onde {
  _Onde(this.ne, this.force, this.motif);
  final Duration ne;
  final double force;

  /// 0 : zigzag, 1 : points.
  final int motif;
}

class _OndesGraveesState extends State<OndesGravees> with SingleTickerProviderStateMixin {
  static const _vie = Duration(milliseconds: 1700);
  late final Ticker _horloge = createTicker(_battre);
  final _ondes = <_Onde>[];
  Duration _maintenant = Duration.zero, _derniere = Duration.zero;
  int _compte = 0;

  void _battre(Duration t) {
    _maintenant = t;
    _ondes.removeWhere((o) => t - o.ne > _vie);
    // Une voix assez forte lance une onde, pas plus de sept par seconde.
    if (widget.actif && widget.niveau > 0.18 && t - _derniere > const Duration(milliseconds: 140)) {
      _ondes.add(_Onde(t, widget.niveau, _compte++ % 2));
      _derniere = t;
    }
    if (!widget.actif && _ondes.isEmpty) _horloge.stop();
    setState(() {});
  }

  @override
  void didUpdateWidget(OndesGravees ancien) {
    super.didUpdateWidget(ancien);
    if (widget.actif && !_horloge.isActive && !MediaQuery.disableAnimationsOf(context)) _horloge.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _horloge.isActive) _horloge.stop();
  }

  @override
  void dispose() {
    _horloge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final calme = MediaQuery.disableAnimationsOf(context);
    final centre = widget.taille * 0.36;
    return Semantics(
      button: true,
      label: widget.actif ? 'Arrêter d’écouter' : widget.libelle,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.taille,
        child: CustomPaint(
          painter: _PeintreOndes(p, [
            for (final o in _ondes) ((_maintenant - o.ne).inMicroseconds / _vie.inMicroseconds, o.force, o.motif),
          ], calme && widget.actif ? widget.niveau : null),
          child: Center(
            child: AnimatedScale(
              scale: widget.actif ? 1 + widget.niveau * 0.08 : 1,
              duration: const Duration(milliseconds: 90),
              child: Material(
                color: widget.actif ? p.bissapPlein : p.mielProfond,
                shape: const CircleBorder(),
                elevation: 0,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.surAppui,
                  child: SizedBox.square(
                    dimension: centre,
                    child: Icon(widget.actif ? Icons.stop_rounded : Icons.mic_rounded, size: centre * 0.44, color: widget.actif ? p.surBissap : const Color(0xFFFFFDF8)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PeintreOndes extends CustomPainter {
  _PeintreOndes(this.p, this.ondes, this.niveauCalme);
  final Palette p;

  /// (âge de 0 à 1, force, motif) pour chaque onde.
  final List<(double, double, int)> ondes;

  /// Sans animation : la force de la voix, en un anneau fixe.
  final double? niveauCalme;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final depart = size.width * 0.18, arrivee = size.width * 0.5 - 4;
    // Le bord du couvercle : un rang de points immobile.
    final point = Paint()..color = p.pyrogravure.withValues(alpha: 0.35);
    for (var i = 0; i < 36; i++) {
      final a = i * 2 * math.pi / 36;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (depart + 8), 1.3, point);
    }
    if (niveauCalme case final n?) {
      _cercle(canvas, c, depart + 14 + n * (arrivee - depart - 14), 0.25 + n * 0.6, n, 0);
      return;
    }
    for (final (age, force, motif) in ondes) {
      final t = Curves.easeOutCubic.transform(age.clamp(0.0, 1.0));
      _cercle(canvas, c, depart + 10 + t * (arrivee - depart - 10), (1 - age) * (0.35 + force * 0.6), force, motif);
    }
  }

  void _cercle(Canvas canvas, Offset c, double r, double opacite, double force, int motif) {
    final couleur = Color.lerp(p.mielProfond, p.bissap, force * 0.7)!.withValues(alpha: opacite.clamp(0.0, 1.0));
    if (motif == 1) {
      final dents = (r / 4).round();
      final pinceau = Paint()..color = couleur;
      for (var i = 0; i < dents; i++) {
        final a = i * 2 * math.pi / dents;
        canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r, 1.2 + force * 1.6, pinceau);
      }
      return;
    }
    // Un zigzag refermé sur lui-même, plus haut quand la voix est forte.
    final dents = math.max(24, (r / 3.2).round());
    final haut = 2.5 + force * 6;
    final chemin = Path();
    for (var i = 0; i <= dents * 2; i++) {
      final a = i * math.pi / dents;
      final rr = r + (i.isEven ? -haut / 2 : haut / 2);
      final o = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? chemin.moveTo(o.dx, o.dy) : chemin.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      chemin,
      Paint()
        ..color = couleur
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 + force
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PeintreOndes a) => true;
}
