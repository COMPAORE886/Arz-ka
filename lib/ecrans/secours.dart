/// Les données sont là, mais Arzèka n'arrive pas à les lire : on l'explique, et on ne supprime rien.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/cauri.dart';
import '../composants/formulaire.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';

class EcranSecours extends StatelessWidget {
  const EcranSecours({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Cauri(taille: 46, angle: 0.5)),
                const SizedBox(height: 22),
                Text('Tes données ne s’ouvrent pas', textAlign: TextAlign.center, style: manrope(25, graisse: 800, couleur: p.texte, espacement: -0.4)),
                const SizedBox(height: 10),
                Text(
                  'Le fichier est toujours sur ton téléphone, et $nomApp n’y a pas touché. Réessaie d’abord\u00A0: il suffit parfois de redémarrer le téléphone.',
                  textAlign: TextAlign.center,
                  style: manrope(15, couleur: p.texte, hauteur: 1.5),
                ),
                const SizedBox(height: 10),
                Text(etat.panne!.raison, textAlign: TextAlign.center, style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
                const SizedBox(height: 26),
                FilledButton(onPressed: etat.demarrer, child: const Text('Réessayer')),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final oui = await confirmer(
                      context,
                      titre: 'Continuer avec une base vide\u00A0?',
                      texte: 'L’ancien fichier est mis de côté, sans être effacé. Tu pourras ensuite ouvrir ta dernière sauvegarde, ou tout recommencer.',
                      oui: 'Continuer',
                    );
                    if (oui) await etat.repartirDeZero();
                  },
                  child: const Text('Repartir d’une base vide'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
