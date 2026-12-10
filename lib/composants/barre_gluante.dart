/// La barre d'onglets : une pastille de bissap qui coule d'un onglet à l'autre, comme une goutte.
/// D'après « Gooey Nav » de React Bits (David Haz, licence MIT + Commons Clause), refait en Flutter :
/// deux gouttes floutées puis seuillées se rejoignent pendant le trajet (effet « metaball »).
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'verre.dart';

class OngletBarre {
  const OngletBarre(this.icone, this.iconeActive, this.libelle);

  final IconData icone;
  final IconData iconeActive;
  final String libelle;
}

class BarreGluante extends StatefulWidget {
  const BarreGluante({super.key, required this.onglets, required this.indice, required this.surChoix, required this.surAjout});

  /// Quatre onglets ; le bouton « + » se place au milieu.
  final List<OngletBarre> onglets;
  final int indice;
  final ValueChanged<int> surChoix;
  final VoidCallback surAjout;

  @override
  State<BarreGluante> createState() => _BarreGluanteState();
}

class _BarreGluanteState extends State<BarreGluante> with SingleTickerProviderStateMixin {
  late final AnimationController _trajet = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late int _depart = widget.indice;

  @override
  void didUpdateWidget(BarreGluante ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.indice != widget.indice) {
      _depart = ancien.indice;
      if (MediaQuery.disableAnimationsOf(context)) {
        _trajet.value = 1;
      } else {
        _trajet.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _trajet.dispose();
    super.dispose();
  }

  /// Centre horizontal (de 0 à 1) d'un onglet : deux à gauche du « + », deux à droite.
  double _centre(int i) => const [1 / 11, 3 / 11, 8 / 11, 10 / 11][i];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Verre(
              rayon: 30,
              child: LayoutBuilder(
                builder: (context, c) => Stack(
                  children: [
                    // Les gouttes : floutées, puis le canal alpha est seuillé pour qu'elles fusionnent.
                    Positioned.fill(
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.matrix([
                          1, 0, 0, 0, 0, //
                          0, 1, 0, 0, 0, //
                          0, 0, 1, 0, 0, //
                          0, 0, 0, 22, -9 * 255,
                        ]),
                        child: ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                          child: AnimatedBuilder(
                            animation: _trajet,
                            builder: (context, _) {
                              final t = _trajet.isAnimating || _trajet.value > 0 ? _trajet.value : 1.0;
                              final tete = Curves.easeOutCubic.transform(t);
                              final queue = Curves.easeInOutCubic.transform((t * 1.25 - 0.25).clamp(0.0, 1.0));
                              final de = _centre(_depart), vers = _centre(widget.indice);
                              final xTete = (de + (vers - de) * tete) * c.maxWidth;
                              final xQueue = (de + (vers - de) * queue) * c.maxWidth;
                              return Stack(children: [
                                _goutte(xQueue, 15, p.bissap),
                                _goutte(xTete, 16.5, p.bissap),
                              ]);
                            },
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < widget.onglets.length; i++) ...[
                          if (i == 2) const Spacer(flex: 3),
                          Expanded(flex: 2, child: _onglet(context, i)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: -14,
            child: Center(child: _BoutonAjout(surAjout: widget.surAjout)),
          ),
        ],
      ),
    );
  }

  /// Une goutte en pilule derrière l'icône de l'onglet (le libellé reste dessous, hors de la goutte).
  Widget _goutte(double x, double rayon, Color couleur) => Positioned(
        left: x - rayon * 1.8,
        top: _centreIcone - rayon,
        child: Container(
          width: rayon * 3.6,
          height: rayon * 2,
          decoration: BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(rayon)),
        ),
      );

  /// Hauteur du centre des icônes dans la barre de 76 points.
  static const double _centreIcone = 28;

  Widget _onglet(BuildContext context, int i) {
    final p = context.palette;
    final actif = i == widget.indice;
    final o = widget.onglets[i];
    return Semantics(
      selected: actif,
      button: true,
      label: o.libelle,
      child: InkResponse(
        onTap: () {
          HapticFeedback.selectionClick();
          widget.surChoix(i);
        },
        radius: 36,
        child: Column(
          children: [
            const SizedBox(height: _centreIcone - 12.5),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Icon(actif ? o.iconeActive : o.icone, key: ValueKey(actif), size: 25, color: actif ? p.surBissap : p.texteDoux),
            ),
            const SizedBox(height: 7),
            ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  o.libelle,
                  style: manrope(11.5, graisse: actif ? 780 : 600, couleur: actif ? p.bissap : p.texteDoux),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoutonAjout extends StatefulWidget {
  const _BoutonAjout({required this.surAjout});

  final VoidCallback surAjout;

  @override
  State<_BoutonAjout> createState() => _BoutonAjoutState();
}

class _BoutonAjoutState extends State<_BoutonAjout> {
  bool _appuye = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Noter une dépense',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _appuye = true),
        onTapCancel: () => setState(() => _appuye = false),
        onTapUp: (_) {
          setState(() => _appuye = false);
          HapticFeedback.mediumImpact();
          widget.surAjout();
        },
        child: AnimatedScale(
          scale: _appuye ? 0.9 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(p.bissap, Colors.white, 0.12)!, p.bissap],
              ),
              boxShadow: [BoxShadow(color: p.bissap.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 8))],
              border: Border.all(color: p.fond, width: 4),
            ),
            child: Icon(Icons.add_rounded, size: 32, color: p.sombre ? const Color(0xFF2A0A17) : Colors.white),
          ),
        ),
      ),
    );
  }
}
