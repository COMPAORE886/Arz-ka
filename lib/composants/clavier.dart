/// Le pavé numérique de Boucle : grandes touches, « 000 » pour aller vite, vibration à chaque appui.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class ClavierMontant extends StatelessWidget {
  const ClavierMontant({super.key, required this.valeur, required this.surChangement, this.maximum = 99999999});

  final int valeur;
  final ValueChanged<int> surChangement;
  final int maximum;

  void _appui(String touche) {
    HapticFeedback.selectionClick();
    var texte = valeur == 0 ? '' : valeur.toString();
    if (touche == '⌫') {
      texte = texte.isEmpty ? '' : texte.substring(0, texte.length - 1);
    } else {
      texte = '$texte$touche';
    }
    final nouveau = int.tryParse(texte) ?? 0;
    surChangement(nouveau > maximum ? valeur : nouveau);
  }

  @override
  Widget build(BuildContext context) {
    const touches = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '000', '0', '⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.9,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [for (final t in touches) _Touche(touche: t, surAppui: () => _appui(t), surAppuiLong: t == '⌫' ? () => surChangement(0) : null)],
    );
  }
}

class _Touche extends StatelessWidget {
  const _Touche({required this.touche, required this.surAppui, this.surAppuiLong});

  final String touche;
  final VoidCallback surAppui;
  final VoidCallback? surAppuiLong;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final effacer = touche == '⌫';
    return Semantics(
      button: true,
      label: effacer ? 'Effacer le dernier chiffre (appui long : tout effacer)' : touche,
      child: Material(
        color: effacer ? Colors.transparent : p.surfaceRelevee,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: surAppui,
          onLongPress: surAppuiLong,
          child: ExcludeSemantics(
            child: Center(
              child: effacer
                  ? Icon(Icons.backspace_rounded, color: p.texteDoux, size: 26)
                  : Text(touche, style: fraunces(touche.length > 1 ? 24 : 30, graisse: 560, couleur: p.texte)),
            ),
          ),
        ),
      ),
    );
  }
}
