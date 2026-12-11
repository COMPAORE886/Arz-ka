/// Le pavé numérique de Boucle : grandes touches, « 00 » et « 000 » pour aller vite, « + » pour additionner
/// (le taxi et le marché d'un coup), vibration à chaque appui.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domaine/format.dart';
import '../theme/theme.dart';

class ClavierMontant extends StatefulWidget {
  const ClavierMontant({super.key, required this.valeur, required this.surChangement, this.maximum = 999999999, this.hauteurTouche = 54});

  final int valeur;
  final ValueChanged<int> surChangement;
  final int maximum;
  final double hauteurTouche;

  @override
  State<ClavierMontant> createState() => _ClavierMontantState();
}

class _ClavierMontantState extends State<ClavierMontant> {
  /// Ce qui est déjà additionné ; la valeur affichée est cette somme plus ce qu'on est en train de taper.
  int _somme = 0;
  late int _saisie = widget.valeur;
  bool _addition = false;

  @override
  void didUpdateWidget(ClavierMontant ancien) {
    super.didUpdateWidget(ancien);
    if (widget.valeur != _somme + _saisie) {
      _somme = 0;
      _saisie = widget.valeur;
      _addition = false;
    }
  }

  void _publier(int saisie) {
    if (_somme + saisie > widget.maximum) return;
    setState(() => _saisie = saisie);
    widget.surChangement(_somme + saisie);
  }

  void _appui(String touche) {
    HapticFeedback.selectionClick();
    switch (touche) {
      case '+':
        if (_saisie == 0) return;
        setState(() {
          _somme += _saisie;
          _saisie = 0;
          _addition = true;
        });
      case '⌫' when _saisie == 0 && _addition:
        setState(() {
          _saisie = _somme;
          _somme = 0;
          _addition = false;
        });
      case '⌫':
        _publier(_saisie ~/ 10);
      default:
        _publier(int.parse('$_saisie$touche'));
    }
  }

  void _toutEffacer() {
    HapticFeedback.mediumImpact();
    setState(() {
      _somme = 0;
      _addition = false;
    });
    _publier(0);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget touche(String t, {double lignes = 1}) => SizedBox(
          height: widget.hauteurTouche * lignes + 8 * (lignes - 1),
          child: _Touche(touche: t, surAppui: () => _appui(t), surAppuiLong: t == '⌫' ? _toutEffacer : null),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_addition)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${fcfa(_somme)} + ${_saisie == 0 ? '…' : fcfa(_saisie)}', style: manrope(14, graisse: 650, couleur: p.texteDoux)),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  for (final (i, ligne) in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['00', '0', '000']].indexed)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                      child: Row(
                        children: [
                          for (final t in ligne) Expanded(child: Padding(padding: const EdgeInsets.only(right: 8), child: touche(t))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Column(children: [touche('⌫', lignes: 2), const SizedBox(height: 8), touche('+', lignes: 2)]),
            ),
          ],
        ),
      ],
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
    final chiffre = int.tryParse(touche) != null;
    return Semantics(
      button: true,
      label: switch (touche) {
        '⌫' => 'Effacer le dernier chiffre, appui long pour tout effacer',
        '+' => 'Ajouter un autre montant',
        _ => touche,
      },
      child: Material(
        color: chiffre ? p.surfaceRelevee : p.miel.withValues(alpha: p.sombre ? 0.16 : 0.2),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: surAppui,
          onLongPress: surAppuiLong,
          child: ExcludeSemantics(
            child: Center(
              child: switch (touche) {
                '⌫' => Icon(Icons.backspace_rounded, color: p.texte, size: 25),
                '+' => Icon(Icons.add_rounded, color: p.texte, size: 30),
                _ => FittedBox(fit: BoxFit.scaleDown, child: Text(touche, style: fraunces(touche.length > 1 ? 22 : 29, graisse: 560, couleur: p.texte))),
              },
            ),
          ),
        ),
      ),
    );
  }
}
