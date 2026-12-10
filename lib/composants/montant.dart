/// Un montant en Fraunces, qui glisse doucement quand il change.
library;

import 'package:material_ui/material_ui.dart';

import '../domaine/format.dart';
import '../theme/theme.dart';

class Montant extends StatelessWidget {
  const Montant(this.valeur, {super.key, this.taille = 40, this.couleur, this.graisse = 620, this.unite = true});

  final int valeur;
  final double taille;
  final Color? couleur;
  final double graisse;
  final bool unite;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final couleurTexte = couleur ?? p.texte;
    final calme = MediaQuery.disableAnimationsOf(context);
    final texte = Text.rich(
      TextSpan(children: [
        TextSpan(text: milliers(valeur), style: fraunces(taille, graisse: graisse, couleur: couleurTexte)),
        if (unite) TextSpan(text: '${fine}F', style: fraunces(taille * 0.55, graisse: graisse - 80, couleur: couleurTexte.withValues(alpha: 0.75))),
      ]),
      key: ValueKey(valeur),
      maxLines: 1,
      semanticsLabel: '${milliers(valeur).replaceAll(fine, ' ')} francs',
    );
    if (calme) return texte;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (enfant, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(animation),
          child: enfant,
        ),
      ),
      layoutBuilder: (actuel, anciens) => Stack(alignment: Alignment.centerLeft, children: [...anciens, ?actuel]),
      child: texte,
    );
  }
}
