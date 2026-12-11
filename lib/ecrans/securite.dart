/// Les réglages de sécurité : le code, l'empreinte, l'aperçu de l'application. Et ce que tout cela protège vraiment.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/pave_code.dart';
import '../domaine/nom.dart';
import '../donnees/fichiers.dart';
import '../securite/verrou.dart';
import '../theme/theme.dart';

void ouvrirSecurite(BuildContext context) {
  final verrou = Services.de(context).verrou;
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranSecurite(verrou: verrou)));
}

/// Redemande le code avant un geste grave. Sans code choisi, il n'y a rien à demander.
Future<bool> demanderCode(BuildContext context, String titre) async {
  final verrou = Services.de(context).verrou;
  if (!verrou.actif) return true;
  return await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _Verification(verrou, titre))) ?? false;
}

class EcranSecurite extends StatelessWidget {
  const EcranSecurite({super.key, required this.verrou});
  final Verrou verrou;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: verrou,
        builder: (context, _) {
          final p = context.palette;
          return Scaffold(
            appBar: AppBar(title: const Text('Sécurité')),
            body: ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  value: verrou.actif,
                  onChanged: (v) => v ? _definir(context) : _retirer(context),
                  title: Text('Demander un code', style: manrope(15.5, graisse: 660, couleur: p.texte)),
                  subtitle: Text('À l’ouverture $deApp et quand tu y reviens.', style: manrope(13, couleur: p.texteDoux)),
                ),
                if (verrou.actif) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text('Changer le code', style: manrope(15.5, graisse: 660, couleur: p.texte)),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
                    onTap: () async {
                      if (await demanderCode(context, 'Ton code actuel') && context.mounted) await _definir(context);
                    },
                  ),
                  FutureBuilder<bool>(
                    future: verrou.biometriePossible(),
                    builder: (context, s) {
                      final possible = s.data ?? false;
                      return SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        value: verrou.parBiometrie,
                        onChanged: !possible
                            ? null
                            : (v) async {
                                // On n'active l'empreinte qu'après l'avoir vue marcher.
                                if (!v || await verrou.enChoisissant(() => verrou.confirmerParBiometrie('Ouvrir $nomApp avec ton empreinte ou ton visage'))) await verrou.regler(biometrie: v);
                              },
                        title: Text('Empreinte ou visage', style: manrope(15.5, graisse: 660, couleur: p.texte)),
                        subtitle: Text(possible || s.data == null ? 'Le code marche toujours.' : 'Aucune empreinte enregistrée sur ce téléphone.', style: manrope(13, couleur: p.texteDoux)),
                      );
                    },
                  ),
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    value: verrou.masquer,
                    onChanged: (v) => verrou.regler(masquer: v),
                    title: Text('Cacher l’aperçu', style: manrope(15.5, graisse: 660, couleur: p.texte)),
                    subtitle: Text('Rien à lire dans les applications récentes. Sur Android, bloque aussi les captures d’écran.', style: manrope(13, couleur: p.texteDoux)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EtiquetteChamp('Quand tu quittes $nomApp, redemander le code'),
                        ChoixPuces<DelaiVerrou>(valeurs: DelaiVerrou.values, choisie: verrou.delai, libelle: (d) => d.libelle, surChoix: (d) => verrou.regler(delai: d)),
                      ],
                    ),
                  ),
                ],
                const TitreSection('Ce que ça protège, et ce que ça ne protège pas'),
                for (final (icone, texte) in const [
                  (Icons.lock_rounded, 'Tes données sont toujours chiffrées sur le téléphone, avec ou sans code. La clé est gardée dans le coffre du système.'),
                  (Icons.pin_rounded, 'Le code empêche d’ouvrir $nomApp à qui tient ton téléphone déverrouillé. Il ne remplace pas le verrou du téléphone lui-même.'),
                  (Icons.hourglass_bottom_rounded, 'Après cinq essais manqués, il faut attendre de plus en plus longtemps. Rien n’est jamais effacé tout seul.'),
                  (Icons.wifi_off_rounded, '$nomApp n’a pas accès à Internet\u00A0: elle ne peut rien envoyer.'),
                ])
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icone, size: 20, color: p.texteDoux),
                        const SizedBox(width: 12),
                        Expanded(child: Text(texte, style: manrope(14, couleur: p.texte, hauteur: 1.45))),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );

  Future<void> _definir(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _NouveauCode(verrou)));

  Future<void> _retirer(BuildContext context) async {
    if (await demanderCode(context, 'Ton code, pour l’enlever')) await verrou.retirer();
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.titre, required this.message, this.alerte = false, required this.enfant});
  final String titre;
  final String message;
  final bool alerte;
  final Widget enfant;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(children: [
              Text(titre, textAlign: TextAlign.center, style: manrope(24, graisse: 800, couleur: p.texte, espacement: -0.4)),
              const SizedBox(height: 8),
              Semantics(liveRegion: true, child: Text(message, textAlign: TextAlign.center, style: manrope(14.5, graisse: alerte ? 650 : 500, couleur: alerte ? p.piment : p.texteDoux, hauteur: 1.45))),
              const SizedBox(height: 18),
              enfant,
            ]),
          ),
        ),
      ),
    );
  }
}

class _Verification extends StatefulWidget {
  const _Verification(this.verrou, this.titre);
  final Verrou verrou;
  final String titre;

  @override
  State<_Verification> createState() => _VerificationState();
}

class _VerificationState extends State<_Verification> {
  String? _erreur;

  @override
  Widget build(BuildContext context) => _Page(
        titre: widget.titre,
        message: _erreur ?? 'Pour être sûr que c’est bien toi.',
        alerte: _erreur != null,
        enfant: PaveCode(
          longueur: widget.verrou.longueur,
          surCode: (code) async {
            final nav = Navigator.of(context);
            final r = await widget.verrou.verifier(code);
            if (r == Essai.bon) return nav.pop(true);
            if (mounted) setState(() => _erreur = r == Essai.bloque ? 'Trop d’essais. Attends un peu avant de recommencer.' : 'Ce n’est pas le bon code.');
          },
        ),
      );
}

class _NouveauCode extends StatefulWidget {
  const _NouveauCode(this.verrou);
  final Verrou verrou;

  @override
  State<_NouveauCode> createState() => _NouveauCodeState();
}

class _NouveauCodeState extends State<_NouveauCode> {
  int _longueur = 6;
  String? _premier;
  String? _erreur;

  Future<void> _recevoir(String code) async {
    if (_premier == null) {
      setState(() {
        final facile = Verrou.codeFacile(code);
        _erreur = facile ? 'Trop facile à deviner. Choisis-en un autre.' : null;
        _premier = facile ? null : code;
      });
      return;
    }
    if (code != _premier) {
      setState(() {
        _premier = null;
        _erreur = 'Les deux codes sont différents. Recommence.';
      });
      return;
    }
    final nav = Navigator.of(context);
    await widget.verrou.definir(code);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) => _Page(
        titre: _premier == null ? 'Choisis un code' : 'Encore une fois',
        message: _erreur ?? (_premier == null ? 'Évite ton année de naissance. Si tu l’oublies, il faudra tout effacer\u00A0: fais une sauvegarde.' : 'Pour vérifier que tu l’as bien en tête.'),
        alerte: _erreur != null,
        enfant: Column(children: [
          PaveCode(key: ValueKey((_longueur, _premier == null)), longueur: _longueur, surCode: _recevoir),
          if (_premier == null) ...[
            const SizedBox(height: 12),
            SegmentedButton<int>(
              segments: const [ButtonSegment(value: 6, label: Text('6 chiffres')), ButtonSegment(value: 4, label: Text('4 chiffres'))],
              selected: {_longueur},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _longueur = s.first),
            ),
          ],
        ]),
      );
}
