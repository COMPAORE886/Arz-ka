/// L'écran du code, posé par-dessus toute l'application.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../composants/cauri.dart';
import '../composants/formulaire.dart';
import '../composants/pave_code.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../securite/verrou.dart';
import '../theme/theme.dart';

/// Ce qui couvre Arzèka quand on la quitte : rien à lire dans l'aperçu des applications.
class Voile extends StatelessWidget {
  const Voile({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(color: context.palette.fond, child: const Center(child: Cauri(taille: 44)));
}

class EcranVerrou extends StatefulWidget {
  const EcranVerrou({super.key, required this.verrou});
  final Verrou verrou;

  @override
  State<EcranVerrou> createState() => _EcranVerrouState();
}

class _EcranVerrouState extends State<EcranVerrou> {
  Verrou get _v => widget.verrou;
  String? _message;
  Timer? _horloge;

  @override
  void initState() {
    super.initState();
    _compter();
    if (_v.parBiometrie) WidgetsBinding.instance.addPostFrameCallback((_) => _v.ouvrirParBiometrie());
  }

  @override
  void dispose() {
    _horloge?.cancel();
    super.dispose();
  }

  void _compter() {
    if (_horloge != null || _v.attente == Duration.zero) return;
    _horloge = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_v.attente == Duration.zero) {
        t.cancel();
        _horloge = null;
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _essayer(String code) async {
    final r = await _v.ouvrir(code);
    if (!mounted || r == Essai.bon) return;
    setState(() => _message = 'Ce n’est pas le bon code.');
    _compter();
  }

  Future<void> _oublie() async {
    final etat = PorteeEtat.lire(context);
    final oui = await confirmer(
      context,
      titre: 'Code oublié',
      texte: 'Personne ne peut retrouver ton code, $nomApp non plus. La seule issue\u00A0: tout effacer de ce téléphone, puis rouvrir ta dernière sauvegarde, si tu en as une et son mot de passe.',
      oui: 'Tout effacer',
      danger: true,
    );
    if (!oui || !mounted) return;
    if (!await confirmer(context, titre: 'Vraiment tout effacer\u00A0?', texte: 'Tes opérations, tes fiches et tes reçus disparaîtront de ce téléphone pour toujours.', oui: 'Oui, effacer', danger: true)) return;
    if (etat.enVisite) etat.quitterVisite();
    await etat.toutEffacer();
    await _v.retirer();
  }

  String _duree(Duration d) => d.inSeconds < 60 ? '${d.inSeconds + 1} s' : '${d.inMinutes + 1} min';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final attente = _v.attente;
    final bloque = attente > Duration.zero;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(nomApp, style: fraunces(40, graisse: 700, couleur: p.texte)),
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    bloque ? 'Trop d’essais. Réessaie dans ${_duree(attente)}.' : _message ?? 'Ton code',
                    textAlign: TextAlign.center,
                    style: manrope(15.5, graisse: 620, couleur: bloque || _message != null ? p.piment : p.texteDoux),
                  ),
                ),
                const SizedBox(height: 18),
                PaveCode(longueur: _v.longueur, actif: !bloque, surCode: _essayer, surBiometrie: _v.parBiometrie ? _v.ouvrirParBiometrie : null),
                const SizedBox(height: 10),
                TextButton(onPressed: _oublie, child: const Text('Code oublié\u00A0?')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
