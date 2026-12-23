/// La bande d'Arzèka : l'intérieur teint en bissap profond qui ouvre chaque onglet, et le rebord gravé qui la borde,
/// comme le bord d'une calebasse pyrogravée. Tout est immobile : le motif accompagne, il ne s'agite pas.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// La calebasse et ses traits brûlés : le fond clair de la coque, les traits et les points du pyrograveur.
const _coque = Color(0xFFE8C98E), _brule = Color(0xFF5A3418);

/// Le rebord gravé d'une calebasse : une bande claire où le pyrograveur a brûlé des losanges et des points,
/// entre deux traits. Horizontal sous une bande, vertical au bord d'un bandeau. Toujours immobile.
class Rebord extends StatelessWidget {
  const Rebord({super.key, this.epaisseur = 13, this.vertical = false});

  final double epaisseur;
  final bool vertical;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: vertical ? epaisseur : double.infinity,
          height: vertical ? null : epaisseur,
          child: const CustomPaint(painter: _PeintreRebord()),
        ),
      );
}

class _PeintreRebord extends CustomPainter {
  const _PeintreRebord();

  @override
  void paint(Canvas canvas, Size size) {
    final vertical = size.height > size.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (vertical) {
      // Le même motif, couché sur le côté.
      canvas.translate(size.width, 0);
      canvas.rotate(1.5707963267948966);
      size = Size(size.height, size.width);
    }
    final l = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = _coque);
    final trait = Paint()
      ..color = _brule
      ..strokeWidth = h < 7 ? 0.8 : 1.1;
    final plein = Paint()..color = _brule.withValues(alpha: 0.85);
    if (h >= 7) {
      canvas.drawLine(Offset(0, 0.8), Offset(l, 0.8), trait);
      canvas.drawLine(Offset(0, h - 0.8), Offset(l, h - 0.8), trait);
    }
    // Des losanges brûlés, et un point entre chacun.
    final haut = h >= 7 ? 2.2 : 0.6, bas = h - haut, pas = h * 1.9;
    for (var x = pas / 2; x < l + pas; x += pas) {
      final losange = Path()
        ..moveTo(x, haut)
        ..lineTo(x + h * 0.42, h / 2)
        ..lineTo(x, bas)
        ..lineTo(x - h * 0.42, h / 2)
        ..close();
      canvas.drawPath(losange, plein);
      canvas.drawCircle(Offset(x + pas / 2, h / 2), h < 7 ? 0.8 : 1.2, plein);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PeintreRebord a) => false;
}

/// La bande qui ouvre un onglet : teinte profonde, titre en Fraunces, actions claires, rebord gravé en dessous.
/// Ce qui est posé dedans ([enfant]) prend les couleurs de la bande, sans rien avoir à savoir.
class EnTeteBande extends StatelessWidget {
  const EnTeteBande({super.key, this.titre, this.surTitre, this.sousTitre, this.actions = const [], this.enfant});

  final String? titre;

  /// Une ligne courte au-dessus du titre : « Bonjour Awa ».
  final String? surTitre;
  final String? sousTitre;
  final List<Widget> actions;
  final Widget? enfant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final b = p.pourBande;
    final haut = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Theme(
        data: theme.copyWith(
          extensions: [b],
          iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: b.texteDoux, disabledForegroundColor: b.texteDoux.withValues(alpha: 0.4))),
          textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: b.miel, textStyle: manrope(15, graisse: 720))),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            // Un peu plus clair en haut, comme une étoffe éclairée par le haut.
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(p.bande, b.texte, 0.06)!, p.bande]),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: haut),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 6, enfant == null ? 18 : 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (surTitre != null) Text(surTitre!, style: manrope(15, graisse: 720, couleur: b.texte)),
                            if (titre != null) Semantics(header: true, child: Text(titre!, style: fraunces(32, graisse: 600, couleur: b.texte, hauteur: 1.1))),
                            if (sousTitre != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sousTitre!, style: manrope(13.5, graisse: 550, couleur: b.texteDoux))),
                          ],
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              if (enfant != null) Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: enfant),
              const Rebord(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un petit morceau de rebord gravé, au-dessus d'un titre de section.
class Etiquette extends StatelessWidget {
  const Etiquette({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(width: 34, height: 7, child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(3)), child: Rebord(epaisseur: 7)));
}
