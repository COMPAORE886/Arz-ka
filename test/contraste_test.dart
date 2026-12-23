/// Chaque texte se lit et chaque repère se voit, dans les trois thèmes (WCAG 2.2 : 4,5 pour le texte, 3 pour le reste).
library;

import 'dart:math' as math;

import 'package:arzeka/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contraste(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  for (final (nom, p) in [('clair', Palette.clair), ('nuit', Palette.nuit), ('noir', Palette.noir)]) {
    test('thème $nom', () {
      final fonds = {'fond': p.fond, 'surface': p.surface, 'surface relevée': p.surfaceRelevee};
      final textes = {'texte': p.texte, 'texte doux': p.texteDoux, 'bissap': p.bissap, 'piment': p.piment, 'néré': p.nere};
      final fautes = <String>[
        for (final f in fonds.entries)
          for (final t in textes.entries)
            if (contraste(t.value, f.value) < 4.5) '${t.key} sur ${f.key} : ${contraste(t.value, f.value).toStringAsFixed(2)}',
        if (contraste(p.surBissap, p.bissapPlein) < 4.5) 'texte sur bissap : ${contraste(p.surBissap, p.bissapPlein).toStringAsFixed(2)}',
        if (contraste(construireTheme(p).colorScheme.onError, p.piment) < 4.5) 'texte sur piment',
        if (construireTheme(p).snackBarTheme case final b)
          for (final (c, n) in [(b.contentTextStyle!.color!, 'message'), (b.actionTextColor!, '« Annuler »')])
            if (contraste(c, b.backgroundColor!) < 4.5) '$n du bandeau : ${contraste(c, b.backgroundColor!).toStringAsFixed(2)}',
        for (final f in [p.fond, p.surface])
          if (contraste(p.bissapPlein, f) < 3) 'bouton sur son fond : ${contraste(p.bissapPlein, f).toStringAsFixed(2)}',
        for (final f in fonds.entries)
          for (final (c, n) in [(p.serieMiel, 'miel'), (p.serieIndigo, 'indigo'), (p.serieNere, 'néré'), (p.serieBissap, 'bissap'), (p.serieMauve, 'mauve')])
            if (f.key != 'surface relevée' && contraste(c, f.value) < 3) 'série $n sur ${f.key} : ${contraste(c, f.value).toStringAsFixed(2)}',
        // La bande des onglets et la barre du bas : ce qui s'y lit, et le bouton « + ».
        for (final (c, n) in [(p.pourBande.texte, 'texte'), (p.pourBande.texteDoux, 'texte doux'), (p.pourBande.miel, 'miel'), (p.pourBande.piment, 'piment'), (p.pourBande.bissap, 'bissap')])
          if (contraste(c, p.bande) < 4.5) '$n sur la bande : ${contraste(c, p.bande).toStringAsFixed(2)}',
        if (contraste(p.bande, p.pourBande.miel) < 4.5) '« + » sur miel : ${contraste(p.bande, p.pourBande.miel).toStringAsFixed(2)}',
      ];
      expect(fautes.join('\n'), isEmpty);
    });
  }
}
