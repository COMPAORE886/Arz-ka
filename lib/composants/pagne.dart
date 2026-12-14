/// Le pagne de l'année : douze bandes étroites cousues côte à côte, comme le Faso Dan Fani tissé au Burkina,
/// une bande par mois et une case par jour. La couleur dit ce que la journée a coûté, sans jamais dire combien.
/// Le tissage se fait sous les yeux, bande après bande, la navette passant d'un bord à l'autre :
/// idée tirée du métier simulé de « Perpetua » (Davison, Pernin et Andrus) et de « Infinite Loom » (Codrops, 2024).
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domaine/calculs.dart';
import '../theme/theme.dart';

/// Les fils du pagne : écru pour les jours qu'Arzèka n'a pas connus, indigo pour les jours sans dépense,
/// puis quatre teintes chaudes de plus en plus profondes.
const fils = [Color(0xFFEDE3CF), Color(0xFF2E3A6B), Color(0xFFF2C14E), Color(0xFFE08A2E), Color(0xFFB8432F), Color(0xFF6E1E2A)];

class Pagne extends StatefulWidget {
  const Pagne({super.key, required this.annee, required this.parJour, required this.connusDepuis, required this.connusJusqua, this.anime = true});

  final int annee;
  final Map<DateTime, int> parJour;
  final DateTime connusDepuis;

  /// Le premier jour que le pagne ne connaît pas encore (non compris).
  final DateTime connusJusqua;
  final bool anime;

  /// Le fil de chaque jour : 0 inconnu, 1 sans dépense, 2 à 5 selon le quart de l'année où tombe la journée.
  static List<List<int>> trame(int annee, Map<DateTime, int> parJour, DateTime depuis, DateTime jusqua) {
    final valeurs = [for (final v in parJour.values) if (v > 0) v]..sort();
    final bornes = valeurs.isEmpty ? const <int>[] : [for (final q in [1, 2, 3]) valeurs[(valeurs.length - 1) * q ~/ 4]];
    return [
      for (var m = 1; m <= 12; m++)
        [
          for (var j = 1; j <= joursDansLeMois(annee, m); j++)
            () {
              final d = DateTime(annee, m, j);
              if (d.isBefore(depuis) || !d.isBefore(jusqua)) return 0;
              final v = parJour[d] ?? 0;
              return v <= 0 ? 1 : 2 + bornes.where((b) => v > b).length;
            }(),
        ],
    ];
  }

  @override
  State<Pagne> createState() => _PagneState();
}

class _PagneState extends State<Pagne> with SingleTickerProviderStateMixin {
  late final AnimationController _metier = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));
  late List<List<int>> _trame = Pagne.trame(widget.annee, widget.parJour, widget.connusDepuis, widget.connusJusqua);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.anime || MediaQuery.disableAnimationsOf(context)) {
      _metier.value = 1;
    } else if (_metier.value == 0) {
      _metier.forward();
    }
  }

  @override
  void didUpdateWidget(Pagne ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.annee != widget.annee || !identical(ancien.parJour, widget.parJour)) {
      _trame = Pagne.trame(widget.annee, widget.parJour, widget.connusDepuis, widget.connusJusqua);
    }
  }

  @override
  void dispose() {
    _metier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 12 / 13.5,
        child: AnimatedBuilder(
          animation: _metier,
          builder: (context, _) => CustomPaint(painter: _PeintrePagne(_trame, _metier.value, context.palette, widget.annee)),
        ),
      );
}

class _PeintrePagne extends CustomPainter {
  _PeintrePagne(this.trame, this.avancement, this.p, this.annee);
  final List<List<int>> trame;
  final double avancement;
  final Palette p;
  final int annee;

  @override
  void paint(Canvas canvas, Size size) {
    const couture = 2.0;
    final largeur = (size.width - couture * 11) / 12;
    final hauteur = size.height / 31;
    // Chaque bande se tisse à son tour ; elles se chevauchent un peu, comme plusieurs tisserands à l'ouvrage.
    for (var m = 0; m < 12; m++) {
      final debut = m / 14, part = ((avancement - debut) / (3 / 14)).clamp(0.0, 1.0);
      final x = m * (largeur + couture);
      final jours = trame[m];
      // La chaîne : les fils tendus de la bande, visibles avant la trame.
      final chaine = Paint()
        ..color = fils[0].withValues(alpha: 0.55)
        ..strokeWidth = 0.8;
      for (var f = 1; f < 6; f++) {
        final fx = x + largeur * f / 6;
        canvas.drawLine(Offset(fx, 0), Offset(fx, hauteur * jours.length), chaine);
      }
      final tisses = (jours.length * part).floor();
      for (var j = 0; j < tisses; j++) {
        _case(canvas, Rect.fromLTWH(x, j * hauteur, largeur, hauteur + 0.4), jours[j], m, j);
      }
      // La navette, au bord du dernier rang tissé.
      if (part > 0 && part < 1) {
        final y = tisses * hauteur + hauteur / 2;
        final aller = tisses.isEven;
        final avance = (jours.length * part) - tisses;
        final nx = aller ? x + largeur * avance : x + largeur * (1 - avance);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(nx, y), width: largeur * 0.55, height: hauteur * 0.6), Radius.circular(hauteur)), Paint()..color = const Color(0xFF7A4A24));
      }
    }
    // Les coutures entre les bandes, au fil écru.
    final fil = Paint()
      ..color = fils[0]
      ..strokeWidth = couture;
    for (var m = 1; m < 12; m++) {
      final x = m * (largeur + couture) - couture / 2;
      final h = math.min(trame[m - 1].length, trame[m].length) * hauteur * ((avancement - m / 14) / (3 / 14)).clamp(0.0, 1.0);
      for (var y = 0.0; y < h; y += 6) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(h, y + 3.5)), fil);
      }
    }
  }

  /// Une case : la couleur du jour, croisée de fils comme une toile.
  void _case(Canvas canvas, Rect r, int teinte, int mois, int jour) {
    canvas.drawRect(r, Paint()..color = fils[teinte]);
    // Toile : la trame passe dessus, dessous, dessus… d'un rang à l'autre.
    final ombre = Paint()..color = const Color(0xFF000000).withValues(alpha: teinte == 0 ? 0.04 : 0.12);
    const pas = 4.0;
    for (var i = 0; i * pas < r.width; i++) {
      if ((i + jour).isEven) canvas.drawRect(Rect.fromLTWH(r.left + i * pas, r.top, pas / 2, r.height), ombre);
    }
    // Un liseré clair chaque début de semaine, comme les motifs qui rythment les bandes.
    if (DateTime(annee, mois + 1, jour + 1).weekday == DateTime.monday) {
      canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width, 1), Paint()..color = const Color(0xFFFFFDF8).withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(_PeintrePagne a) => a.avancement != avancement || !identical(a.trame, trame) || a.p != p;
}
