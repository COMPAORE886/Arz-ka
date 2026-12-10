/// Du verre dépoli qui laisse deviner ce qui passe dessous.
/// D'après « Glass Surface » de React Bits (David Haz, licence MIT + Commons Clause), refait en Flutter :
/// flou d'arrière-plan, voile de la couleur de surface et liseré clair qui accroche la lumière.
library;

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class Verre extends StatelessWidget {
  const Verre({super.key, required this.child, this.rayon = 28, this.flou = 22, this.opacite = 0.72});

  final Widget child;
  final double rayon;
  final double flou;
  final double opacite;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final forme = BorderRadius.circular(rayon);
    return ClipRRect(
      borderRadius: forme,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: flou, sigmaY: flou),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: forme,
            color: p.surface.withValues(alpha: opacite),
            border: Border.all(color: (p.sombre ? Colors.white : p.pyrogravure).withValues(alpha: p.sombre ? 0.09 : 0.1)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: p.sombre ? 0.06 : 0.35), Colors.white.withValues(alpha: 0)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
