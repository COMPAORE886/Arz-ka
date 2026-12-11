/// La barre d'onglets : une pastille de bissap qui coule d'un onglet à l'autre, comme une goutte.
/// D'après « Gooey Nav » de React Bits (David Haz, licence MIT + Commons Clause), refait en Flutter :
/// deux gouttes floutées puis seuillées se rejoignent pendant le trajet (effet « metaball »).
library;

import 'dart:math' as math;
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

  /// Les bords arrondis et la place du « + » : le reste se partage en quatre, deux onglets de chaque côté.
  static const double _bord = 6;
  static double _milieu(double largeur) => math.max(70, largeur * 0.24);
  static double _place(double largeur) => (largeur - 2 * _bord - _milieu(largeur)) / 4;

  /// Centre horizontal d'un onglet dans une barre de cette largeur.
  static double _centre(int i, double largeur) => _bord + _place(largeur) * (i + 0.5) + (i > 1 ? _milieu(largeur) : 0);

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
                              final de = _centre(_depart, c.maxWidth), vers = _centre(widget.indice, c.maxWidth);
                              final xTete = de + (vers - de) * tete;
                              final xQueue = de + (vers - de) * queue;
                              return Stack(children: [
                                _goutte(xQueue, 15, p.bissapPlein),
                                _goutte(xTete, 16.5, p.bissapPlein),
                              ]);
                            },
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _bord),
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.onglets.length; i++) ...[
                            if (i == 2) SizedBox(width: _milieu(c.maxWidth)),
                            Expanded(child: _onglet(context, i, c.maxWidth < 330 ? 10 : 11.5)),
                          ],
                        ],
                      ),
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

  Widget _onglet(BuildContext context, int i, double taille) {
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
                  style: manrope(taille, graisse: actif ? 780 : 600, couleur: actif ? p.bissap : p.texteDoux),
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
                colors: [Color.lerp(p.bissapPlein, Colors.white, 0.12)!, p.bissapPlein],
              ),
              boxShadow: [BoxShadow(color: p.bissapPlein.withValues(alpha: 0.38), blurRadius: 20, offset: const Offset(0, 8))],
              border: Border.all(color: p.fond, width: 4),
            ),
            child: Icon(Icons.add_rounded, size: 32, color: p.surBissap),
          ),
        ),
      ),
    );
  }
}
