/// Un choix entre deux, trois ou quatre vues : une pastille claire glisse sous le mot choisi.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class SelecteurDoux<T> extends StatelessWidget {
  const SelecteurDoux({super.key, required this.valeurs, required this.choisie, required this.libelle, required this.surChoix});

  final List<T> valeurs;
  final T choisie;
  final String Function(T) libelle;
  final ValueChanged<T> surChoix;

  static const double hauteur = 48;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rang = valeurs.indexOf(choisie);
    return Container(
      height: hauteur,
      decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(hauteur / 2)),
      child: LayoutBuilder(
        builder: (context, c) {
          final largeur = c.maxWidth / valeurs.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: context.calme ? Duration.zero : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: largeur * rang + 4,
                width: largeur - 8,
                top: 4,
                bottom: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.sombre ? p.filet : p.surface,
                    borderRadius: BorderRadius.circular(hauteur / 2),
                    boxShadow: [if (!p.sombre) BoxShadow(color: p.pyrogravure.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final v in valeurs)
                    Expanded(
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: v == choisie,
                        inMutuallyExclusiveGroup: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(hauteur / 2),
                          onTap: () {
                            if (v == choisie) return;
                            HapticFeedback.selectionClick();
                            surChoix(v);
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(libelle(v), maxLines: 1, style: manrope(14, graisse: v == choisie ? 740 : 620, couleur: v == choisie ? p.texte : p.texteDoux)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
