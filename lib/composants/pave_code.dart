/// Le pavé du code secret : chaque chiffre tapé pose un cauri.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'cauri.dart';

class PaveCode extends StatefulWidget {
  const PaveCode({super.key, required this.longueur, required this.surCode, this.actif = true, this.surBiometrie});

  final int longueur;

  /// Appelé quand le code est complet ; le pavé se vide ensuite.
  final Future<void> Function(String code) surCode;
  final bool actif;
  final VoidCallback? surBiometrie;

  @override
  State<PaveCode> createState() => _PaveCodeState();
}

class _PaveCodeState extends State<PaveCode> {
  String _code = '';
  bool _occupe = false;

  bool get _libre => widget.actif && !_occupe;

  Future<void> _taper(String chiffre) async {
    if (!_libre || _code.length >= widget.longueur) return;
    HapticFeedback.selectionClick();
    setState(() => _code += chiffre);
    if (_code.length < widget.longueur) return;
    setState(() => _occupe = true);
    await widget.surCode(_code);
    if (mounted) {
      setState(() {
        _code = '';
        _occupe = false;
      });
    }
  }

  void _effacer() {
    if (_libre && _code.isNotEmpty) setState(() => _code = _code.substring(0, _code.length - 1));
  }

  /// Un clavier branché au téléphone fonctionne aussi.
  KeyEventResult _touche(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _effacer();
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c == null || !RegExp(r'^\d$').hasMatch(c)) return KeyEventResult.ignored;
    _taper(c);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget touche(Widget enfant, String lu, VoidCallback? surAppui, {bool fond = true}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Semantics(
              button: true,
              label: lu,
              excludeSemantics: true,
              child: Material(
                color: fond ? p.surfaceRelevee : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(borderRadius: BorderRadius.circular(22), onTap: surAppui, child: SizedBox(height: 62, child: Center(child: enfant))),
              ),
            ),
          ),
        );
    Widget chiffre(int i) => touche(Text('$i', style: fraunces(27, couleur: _libre ? p.texte : p.texteDoux)), '$i', _libre ? () => _taper('$i') : null);
    return Focus(
      autofocus: true,
      onKeyEvent: _touche,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            label: '${_code.length} chiffres sur ${widget.longueur}',
            child: SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.longueur; i++)
                    SizedBox(
                      width: 40,
                      child: Center(
                        child: AnimatedScale(
                          scale: i < _code.length ? 1 : 0.28,
                          duration: context.calme ? Duration.zero : const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          child: i < _code.length
                              ? Cauri(taille: 25, angle: (i.isEven ? -1 : 1) * 0.22)
                              : Container(width: 34, height: 34, decoration: BoxDecoration(color: p.pyrogravure.withValues(alpha: 0.45), shape: BoxShape.circle)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Column(children: [
              for (var l = 0; l < 3; l++) Row(children: [for (var c = 1; c <= 3; c++) chiffre(l * 3 + c)]),
              Row(children: [
                widget.surBiometrie == null
                    ? const Expanded(child: SizedBox(height: 62))
                    : touche(Icon(Icons.fingerprint_rounded, size: 30, color: p.bissap), 'Empreinte ou visage', widget.surBiometrie, fond: false),
                chiffre(0),
                touche(Icon(Icons.backspace_outlined, size: 23, color: p.texteDoux), 'Effacer un chiffre', _libre ? _effacer : null, fond: false),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}
