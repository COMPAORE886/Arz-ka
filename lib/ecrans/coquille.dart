/// La coquille : les quatre onglets, la barre douce et le bouton « + » qui note une dépense.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/barre_douce.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'accueil.dart';
import 'ajouter.dart';
import 'calendrier.dart';
import 'plan.dart';
import 'saisie.dart';
import 'suivi.dart';

enum Onglet { mois, calendrier, depenses, plan }

class Coquille extends StatefulWidget {
  const Coquille({super.key});

  @override
  State<Coquille> createState() => CoquilleState();
}

class CoquilleState extends State<Coquille> {
  /// Ce que montre l'onglet « Dépenses » : l'analyse, les opérations ou le bilan.
  final vueSuivi = ValueNotifier(VueSuivi.depenses);

  /// Le jour que l'onglet « Calendrier » doit montrer, quand on y arrive d'ailleurs.
  final jourDemande = ValueNotifier<DateTime?>(null);

  late final _ecrans = [const Accueil(), EcranCalendrier(jourDemande: jourDemande), EcranSuivi(vue: vueSuivi), const EcranPlan()];

  Onglet _onglet = Onglet.mois;

  /// Un onglet se construit la première fois qu'on l'ouvre, puis garde sa place dans la page.
  final Set<Onglet> _ouverts = {Onglet.mois};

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
    vueSuivi.dispose();
    jourDemande.dispose();
    super.dispose();
  }

  void aller(Onglet onglet, {VueSuivi? vue, DateTime? jour}) => setState(() {
        if (vue != null) vueSuivi.value = vue;
        if (jour != null) jourDemande.value = jour;
        _onglet = onglet;
        _ouverts.add(onglet);
      });

  /// Depuis une page posée par-dessus : on la referme, puis on change d'onglet.
  static void rejoindre(BuildContext context, Onglet onglet, {VueSuivi? vue, DateTime? jour}) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    enVue?.aller(onglet, vue: vue, jour: jour);
  }

  @override
  Widget build(BuildContext context) {
    final bas = MediaQuery.paddingOf(context).bottom;
    final fond = context.palette.fond;
    final enVisite = PorteeBoucle.de(context).enVisite;
    Widget corps = IndexedStack(
      index: _onglet.index,
      children: [
        for (final o in Onglet.values)
          if (_ouverts.contains(o)) TickerMode(enabled: o == _onglet, child: _ecrans[o.index]) else const SizedBox.shrink(),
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
      canPop: _onglet == Onglet.mois,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) aller(Onglet.mois);
      },
      child: Scaffold(
        extendBody: true,
        body: corps,
        bottomNavigationBar: Stack(
          children: [
            // La page s'éteint doucement sous la barre, sans la couper d'un trait.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.55, 1], colors: [for (final a in const [0.0, 0.82, 1.0]) fond.withValues(alpha: a)]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(cote, 26, cote, bas > 0 ? bas : 14),
              child: BarreDouce(
                indice: _onglet.index,
                surChoix: (i) => aller(Onglet.values[i]),
                surAjout: () => ouvrirSaisie(context),
                surPlus: () => ouvrirAjout(context),
                onglets: const [
                  OngletBarre(Icons.wb_twilight_outlined, Icons.wb_twilight_rounded, 'Mon mois'),
                  OngletBarre(Icons.calendar_today_outlined, Icons.calendar_today_rounded, 'Calendrier'),
                  OngletBarre(Icons.donut_large_outlined, Icons.donut_large_rounded, 'Dépenses'),
                  OngletBarre(Icons.water_drop_outlined, Icons.water_drop_rounded, 'Plan'),
                ],
              ),
            ),
          ],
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
