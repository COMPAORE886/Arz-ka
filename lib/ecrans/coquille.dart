/// La coquille : les quatre onglets, la barre gluante et le bouton « + » qui note une dépense.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/barre_gluante.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'accueil.dart';
import 'analyses.dart';
import 'operations.dart';
import 'plan.dart';
import 'saisie.dart';

class Coquille extends StatefulWidget {
  const Coquille({super.key});

  @override
  State<Coquille> createState() => CoquilleState();
}

class CoquilleState extends State<Coquille> {
  static const _ecrans = [Accueil(), EcranOperations(), EcranPlan(), EcranAnalyses()];

  int _indice = 0;

  /// Un onglet se construit la première fois qu'on l'ouvre, puis garde sa place dans la page.
  final Set<int> _ouverts = {0};

  /// La coquille affichée, pour y revenir depuis une page posée par-dessus.
  static CoquilleState? enVue;

  static CoquilleState? de(BuildContext context) => context.findAncestorStateOfType<CoquilleState>();

  @override
  void initState() {
    super.initState();
    enVue = this;
  }

  @override
  void dispose() {
    if (enVue == this) enVue = null;
    super.dispose();
  }

  void aller(int indice) => setState(() {
        _indice = indice;
        _ouverts.add(indice);
      });

  @override
  Widget build(BuildContext context) {
    final bas = MediaQuery.paddingOf(context).bottom;
    final enVisite = PorteeBoucle.de(context).enVisite;
    Widget corps = IndexedStack(
      index: _indice,
      children: [
        for (final (i, e) in _ecrans.indexed)
          if (_ouverts.contains(i)) TickerMode(enabled: i == _indice, child: e) else const SizedBox.shrink(),
      ],
    );
    if (enVisite) {
      corps = Column(children: [
        const _BandeVisite(),
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: corps)),
      ]);
    }
    final cote = MediaQuery.sizeOf(context).width < 350 ? 8.0 : 16.0;
    return PopScope(
      // « Retour » ramène d'abord à « Mon mois », puis quitte.
      canPop: _indice == 0,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) aller(0);
      },
      child: Scaffold(
        extendBody: true,
        body: corps,
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(cote, 0, cote, bas > 0 ? bas : 14),
          child: BarreGluante(
            indice: _indice,
            surChoix: aller,
            surAjout: () => ouvrirSaisie(context),
            onglets: const [
              OngletBarre(Icons.wb_twilight_outlined, Icons.wb_twilight_rounded, 'Mon mois'),
              OngletBarre(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Opérations'),
              OngletBarre(Icons.water_drop_outlined, Icons.water_drop_rounded, 'Plan'),
              OngletBarre(Icons.insights_outlined, Icons.insights_rounded, 'Analyses'),
            ],
          ),
        ),
      ),
    );
  }
}

class _BandeVisite extends StatelessWidget {
  const _BandeVisite();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.miel,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 8, 2),
          child: Row(
            children: [
              Expanded(child: Text('Tu visites l’exemple d’Awa.', style: manrope(13.5, graisse: 680, couleur: const Color(0xFF2B1A0E)))),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF2B1A0E), textStyle: manrope(14, graisse: 800)),
                onPressed: () => PorteeBoucle.lire(context).quitterVisite(),
                child: const Text('Quitter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
