/// La barre du bas : une pilule pleine et douce, où seul l'onglet ouvert dit son nom.
/// Une teinte de bissap très légère glisse d'un onglet à l'autre ; le bouton « + » se pose à côté.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class OngletBarre {
  const OngletBarre(this.icone, this.iconeActive, this.libelle);

  final IconData icone;
  final IconData iconeActive;
  final String libelle;
}

class BarreDouce extends StatelessWidget {
  const BarreDouce({super.key, required this.onglets, required this.indice, required this.surChoix, required this.surAjout, required this.surPlus});

  final List<OngletBarre> onglets;
  final int indice;
  final ValueChanged<int> surChoix;
  final VoidCallback surAjout;

  /// Appui long sur « + » : tout ce qu'on peut noter.
  final VoidCallback surPlus;

  static const double hauteur = 62;
  static const double _marge = 6;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ombre = BoxShadow(
      color: (p.sombre ? Colors.black : p.pyrogravure).withValues(alpha: p.sombre ? 0.45 : 0.13),
      blurRadius: 30,
      offset: const Offset(0, 10),
    );
    return Row(
      children: [
        Expanded(
          child: Container(
            height: hauteur,
            decoration: BoxDecoration(
              color: p.sombre ? p.surfaceRelevee : p.surface,
              borderRadius: BorderRadius.circular(hauteur / 2),
              boxShadow: [ombre],
            ),
            child: LayoutBuilder(builder: (context, c) => _rang(context, c.maxWidth - 2 * _marge)),
          ),
        ),
        const SizedBox(width: 10),
        _BoutonAjout(surAjout: surAjout, surPlus: surPlus, ombre: ombre),
      ],
    );
  }

  Widget _rang(BuildContext context, double largeur) {
    final p = context.palette;
    final style = manrope(13, graisse: 760, couleur: p.bissap);
    final echelle = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final nom = TextPainter(text: TextSpan(text: onglets[indice].libelle, style: style), textDirection: TextDirection.ltr, textScaler: echelle)..layout();
    final n = onglets.length;
    final voulu = 14 + 23 + 7 + nom.width.ceilToDouble() + 16;
    nom.dispose();
    // Le nom n'apparaît que s'il laisse aux autres onglets de quoi être touchés sans viser.
    final nomme = (largeur - voulu) / (n - 1) >= 44;
    final actif = nomme ? voulu : largeur / n;
    final autre = nomme ? (largeur - voulu) / (n - 1) : largeur / n;
    double gauche(int i) => _marge + i * autre + (i > indice ? actif - autre : 0);
    final duree = context.calme ? Duration.zero : const Duration(milliseconds: 420);
    const courbe = Cubic(0.3, 1.05, 0.4, 1);
    return Stack(
      children: [
        AnimatedPositioned(
          duration: duree,
          curve: courbe,
          left: gauche(indice),
          width: actif,
          top: _marge,
          bottom: _marge,
          child: DecoratedBox(
            decoration: BoxDecoration(color: p.bissap.withValues(alpha: p.sombre ? 0.2 : 0.1), borderRadius: BorderRadius.circular(hauteur / 2)),
          ),
        ),
        for (final (i, o) in onglets.indexed)
          AnimatedPositioned(
            duration: duree,
            curve: courbe,
            left: gauche(i),
            width: i == indice ? actif : autre,
            top: 0,
            bottom: 0,
            child: Semantics(
              container: true,
              selected: i == indice,
              button: true,
              label: o.libelle,
              child: InkResponse(
                onTap: () {
                  HapticFeedback.selectionClick();
                  surChoix(i);
                },
                radius: 34,
                highlightColor: Colors.transparent,
                child: ClipRect(
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: double.infinity,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedSwitcher(
                          duration: duree * 0.5,
                          child: Icon(i == indice ? o.iconeActive : o.icone, key: ValueKey(i == indice), size: 23, color: i == indice ? p.bissap : p.texteDoux),
                        ),
                        if (i == indice && nomme) ...[
                          const SizedBox(width: 7),
                          ExcludeSemantics(
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(o.libelle),
                              tween: Tween(begin: context.calme ? 1 : 0, end: 1),
                              duration: duree,
                              builder: (context, t, enfant) => Opacity(opacity: ((t - 0.3) / 0.7).clamp(0, 1), child: enfant),
                              child: Text(o.libelle, style: style, textScaler: echelle, maxLines: 1, softWrap: false),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BoutonAjout extends StatefulWidget {
  const _BoutonAjout({required this.surAjout, required this.surPlus, required this.ombre});

  final VoidCallback surAjout;
  final VoidCallback surPlus;
  final BoxShadow ombre;

  @override
  State<_BoutonAjout> createState() => _BoutonAjoutState();
}

class _BoutonAjoutState extends State<_BoutonAjout> {
  bool _appuye = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      label: 'Noter une dépense',
      onLongPressHint: 'noter autre chose',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _appuye = true),
        onTapCancel: () => setState(() => _appuye = false),
        onTapUp: (_) => setState(() => _appuye = false),
        onTap: () {
          HapticFeedback.mediumImpact();
          widget.surAjout();
        },
        onLongPress: () {
          HapticFeedback.heavyImpact();
          setState(() => _appuye = false);
          widget.surPlus();
        },
        child: AnimatedScale(
          scale: _appuye ? 0.92 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Container(
            width: BarreDouce.hauteur,
            height: BarreDouce.hauteur,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.bissapPlein, boxShadow: [widget.ombre]),
            child: Icon(Icons.add_rounded, size: 28, color: p.surBissap),
          ),
        ),
      ),
    );
  }
}
