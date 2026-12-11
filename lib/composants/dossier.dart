/// Une pochette de cuir d'où sortent les bulletins. D'après l'effet « Folder » de React Bits (David Haz),
/// réécrit pour Flutter : géométrie et ressort, sans reprise de code.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class Dossier extends StatefulWidget {
  const Dossier({super.key, this.ouvert = false, this.taille = 92});

  final bool ouvert;

  /// Largeur de la pochette fermée.
  final double taille;

  @override
  State<Dossier> createState() => _DossierState();
}

class _DossierState extends State<Dossier> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController.unbounded(vsync: this, duration: const Duration(milliseconds: 420), value: widget.ouvert ? 1 : 0);

  @override
  void didUpdateWidget(Dossier ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.ouvert == widget.ouvert) return;
    if (context.calme) {
      _anim.value = widget.ouvert ? 1 : 0;
    } else {
      _anim.animateTo(widget.ouvert ? 1 : 0, curve: widget.ouvert ? Curves.easeOutBack : Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) => CustomPaint(size: Size(widget.taille * 1.3, widget.taille * 1.15), painter: _Peintre(context.palette, _anim.value)),
        ),
      );
}

class _Peintre extends CustomPainter {
  _Peintre(this.p, this.t);
  final Palette p;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final l = size.width / 1.3, h = l * 0.8;
    final cuir = p.bissapPlein, fonce = Color.lerp(cuir, Colors.black, 0.32)!;
    canvas.translate((size.width - l) / 2, size.height - h - 2);
    // Le dos et son onglet.
    canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(0, -h * 0.12, l * 0.36, h * 0.2), topLeft: Radius.circular(l * 0.06), topRight: Radius.circular(l * 0.06)), Paint()..color = fonce);
    canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(0, 0, l, h), topRight: Radius.circular(l * 0.1), bottomLeft: Radius.circular(l * 0.1), bottomRight: Radius.circular(l * 0.1)), Paint()..color = fonce);
    // Trois bulletins : ils montent et s'écartent en éventail.
    const eventail = [(-0.26, -0.3, -0.24), (0.26, -0.3, 0.24), (0.0, -0.46, 0.05)];
    const largeurs = [0.7, 0.8, 0.9], hauteurs = [0.8, 0.7, 0.6];
    for (final (i, (dx, dy, angle)) in eventail.indexed) {
      final pl = l * (largeurs[i] + (0.78 - largeurs[i]) * t), ph = h * (hauteurs[i] + (0.8 - hauteurs[i]) * t);
      canvas.save();
      canvas.translate(l / 2 + dx * l * t, h * 0.94 - ph / 2 + dy * h * t);
      canvas.rotate(angle * t);
      final feuille = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: pl, height: ph), Radius.circular(l * 0.06));
      canvas.drawRRect(feuille, Paint()..color = Color.lerp(const Color(0xFFFFFDF8), const Color(0xFFE6DCCB), (2 - i) * 0.35)!);
      final trait = Paint()
        ..color = const Color(0xFF6E4421).withValues(alpha: 0.4)
        ..strokeWidth = math.max(1, l * 0.018)
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 3; k++) {
        final y = -ph * 0.32 + k * ph * 0.16;
        canvas.drawLine(Offset(-pl * 0.34, y), Offset(pl * (k == 2 ? 0.05 : 0.34), y), trait);
      }
      canvas.restore();
    }
    // Les deux pans du devant : fermés, ils ne font qu'un ; ouverts, ils basculent chacun de son côté.
    for (final sens in const [1.0, -1.0]) {
      canvas.save();
      canvas.translate(l / 2, h);
      canvas.transform((Matrix4.identity()
            ..setEntry(0, 1, -sens * math.tan(0.26) * t)
            ..setEntry(1, 1, 1 - 0.4 * t))
          .storage);
      canvas.translate(-l / 2, -h);
      final devant = RRect.fromRectAndRadius(Rect.fromLTWH(0, h * 0.08 * (1 - t), l, h * (0.92 + 0.08 * t)), Radius.circular(l * 0.09));
      canvas.drawRRect(devant, Paint()..color = cuir);
      if (sens < 0) {
        // Un rang de points pyrogravés au bas du cuir.
        final point = Paint()..color = p.surBissap.withValues(alpha: 0.5);
        for (var x = l * 0.14; x < l * 0.9; x += l * 0.09) {
          canvas.drawCircle(Offset(x, h * 0.86), l * 0.013, point);
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Peintre a) => a.t != t || a.p != p;
}
