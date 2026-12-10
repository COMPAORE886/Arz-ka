/// Un curseur élastique : tiré au-delà de ses bornes, il s'étire en résistant, puis revient comme un ressort.
/// D'après « Elastic Slider » de React Bits (David Haz, licence MIT + Commons Clause), refait en Flutter.
library;

import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class CurseurElastique extends StatefulWidget {
  const CurseurElastique({
    super.key,
    required this.valeur,
    required this.maximum,
    required this.surChangement,
    this.pas = 500,
    this.libelle = '',
  });

  final int valeur;
  final int maximum;
  final int pas;
  final ValueChanged<int> surChangement;
  final String libelle;

  @override
  State<CurseurElastique> createState() => _CurseurElastiqueState();
}

class _CurseurElastiqueState extends State<CurseurElastique> with SingleTickerProviderStateMixin {
  late final AnimationController _ressort = AnimationController.unbounded(vsync: this);
  double _debord = 0;
  bool _tire = false;

  @override
  void initState() {
    super.initState();
    _ressort.addListener(() => setState(() => _debord = _ressort.value));
  }

  @override
  void dispose() {
    _ressort.dispose();
    super.dispose();
  }

  /// Plus on tire, plus ça résiste (élastique amorti).
  double _elastique(double d) => d.sign * 46 * (1 - math.exp(-d.abs() / 90));

  void _suivre(double x, double largeur) {
    final brut = x / largeur * widget.maximum;
    final borne = brut.clamp(0, widget.maximum.toDouble());
    final valeur = ((borne / widget.pas).round() * widget.pas).clamp(0, widget.maximum);
    final debord = x < 0 ? x : (x > largeur ? x - largeur : 0.0);
    setState(() {
      _tire = true;
      _debord = MediaQuery.disableAnimationsOf(context) ? 0 : _elastique(debord);
    });
    if (valeur != widget.valeur) {
      if ((valeur ~/ 5000) != (widget.valeur ~/ 5000)) HapticFeedback.selectionClick();
      widget.surChangement(valeur.toInt());
    }
  }

  void _relacher() {
    setState(() => _tire = false);
    if (_debord == 0) return;
    _ressort.value = _debord;
    _ressort.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 16), _debord, 0, 0));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final part = widget.maximum <= 0 ? 0.0 : (widget.valeur / widget.maximum).clamp(0.0, 1.0);
    return Semantics(
      slider: true,
      label: widget.libelle,
      value: '${widget.valeur} francs',
      increasedValue: '${math.min(widget.maximum, widget.valeur + widget.pas)} francs',
      decreasedValue: '${math.max(0, widget.valeur - widget.pas)} francs',
      onIncrease: () => widget.surChangement(math.min(widget.maximum, widget.valeur + widget.pas)),
      onDecrease: () => widget.surChangement(math.max(0, widget.valeur - widget.pas)),
      child: LayoutBuilder(
        builder: (context, c) {
          final largeur = c.maxWidth;
          final etirement = 1 + _debord.abs() / largeur;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) => _suivre(d.localPosition.dx, largeur),
            onHorizontalDragUpdate: (d) => _suivre(d.localPosition.dx, largeur),
            onHorizontalDragEnd: (_) => _relacher(),
            onTapDown: (d) => _suivre(d.localPosition.dx, largeur),
            onTapUp: (_) => _relacher(),
            child: SizedBox(
              height: 40,
              child: Transform(
                alignment: _debord < 0 ? Alignment.centerRight : Alignment.centerLeft,
                transform: Matrix4.diagonal3Values(etirement, _tire || _debord != 0 ? 1 - (etirement - 1) * 0.9 : 1, 1),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 12,
                      decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(8)),
                    ),
                    FractionallySizedBox(
                      widthFactor: part,
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [p.mielProfond, p.miel]),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (part * largeur - 13).clamp(0.0, largeur - 26),
                      child: AnimatedScale(
                        scale: _tire ? 1.18 : 1,
                        duration: const Duration(milliseconds: 160),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.surface,
                            border: Border.all(color: p.mielProfond, width: 3),
                            boxShadow: [BoxShadow(color: p.pyrogravure.withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3))],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
