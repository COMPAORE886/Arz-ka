/// La coquille : les quatre onglets, la barre gluante et le bouton « + » qui note une dépense.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/barre_gluante.dart';
import 'accueil.dart';
import 'calebasses.dart';
import 'historique.dart';
import 'reglages.dart';
import 'saisie.dart';

class Coquille extends StatefulWidget {
  const Coquille({super.key});

  @override
  State<Coquille> createState() => CoquilleState();
}

class CoquilleState extends State<Coquille> {
  int _indice = 0;

  void aller(int indice) => setState(() => _indice = indice);

  static CoquilleState? de(BuildContext context) => context.findAncestorStateOfType<CoquilleState>();

  @override
  Widget build(BuildContext context) {
    final bas = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _indice,
        children: const [Accueil(), EcranCalebasses(), Historique(), EcranReglages()],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bas > 0 ? bas : 14),
        child: BarreGluante(
          indice: _indice,
          surChoix: aller,
          surAjout: () => ouvrirSaisie(context),
          onglets: const [
            OngletBarre(Icons.wb_twilight_outlined, Icons.wb_twilight_rounded, 'Mon mois'),
            OngletBarre(Icons.water_drop_outlined, Icons.water_drop_rounded, 'Calebasses'),
            OngletBarre(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Historique'),
            OngletBarre(Icons.tune_outlined, Icons.tune_rounded, 'Réglages'),
          ],
        ),
      ),
    );
  }
}
