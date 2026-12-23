/// Un choix entre deux, trois ou quatre vues : un trait gravé glisse sous le mot choisi.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'rebord.dart';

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
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.filet, width: 1.5))),
      child: LayoutBuilder(
        builder: (context, c) {
          final largeur = c.maxWidth / valeurs.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: context.calme ? Duration.zero : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                left: largeur * rang + largeur * 0.18,
                width: largeur * 0.64,
                bottom: 0,
                height: 5,
                child: const ClipRRect(borderRadius: BorderRadius.vertical(top: Radius.circular(3)), child: Rebord(epaisseur: 5)),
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
                          borderRadius: BorderRadius.circular(12),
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
                                child: Text(libelle(v), maxLines: 1, style: manrope(14.5, graisse: v == choisie ? 780 : 600, couleur: v == choisie ? p.texte : p.texteDoux)),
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
