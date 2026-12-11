/// Une barre qui se remplit : objectifs, dettes, tontines.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class Jauge extends StatelessWidget {
  const Jauge(this.part, {super.key, this.couleur, this.hauteur = 9});

  /// De 0 à 1.
  final double part;
  final Color? couleur;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: '${(part * 100).round()} pour cent',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: part.clamp(0.0, 1.0)),
        duration: context.calme ? Duration.zero : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Container(
          height: hauteur,
          decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(hauteur)),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            child: Container(decoration: BoxDecoration(color: couleur ?? p.mielProfond, borderRadius: BorderRadius.circular(hauteur))),
          ),
        ),
      ),
    );
  }
}
