/// L'onglet « Dépenses » : où part l'argent, la liste des opérations et le bilan, sous le même toit.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/selecteur.dart';
import 'analyses.dart';
import 'coquille.dart';
import 'depenses.dart';
import 'operations.dart';

enum VueSuivi {
  depenses('Dépenses'),
  operations('Opérations'),
  bilan('Bilan');

  const VueSuivi(this.libelle);
  final String libelle;
}

class EcranSuivi extends StatefulWidget {
  const EcranSuivi({super.key, required this.vue});

  /// La coquille la garde : on peut arriver droit sur « Opérations » depuis « Mon mois ».
  final ValueNotifier<VueSuivi> vue;

  @override
  State<EcranSuivi> createState() => _EcranSuiviState();
}

class _EcranSuiviState extends State<EcranSuivi> {
  final Set<VueSuivi> _ouvertes = {};

  static const _pages = [EcranDepenses(selecteur: ChoixDeVue()), EcranOperations(selecteur: ChoixDeVue()), EcranAnalyses(selecteur: ChoixDeVue())];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.vue,
        builder: (context, vue, _) {
          _ouvertes.add(vue);
          return IndexedStack(
            index: vue.index,
            children: [
              for (final v in VueSuivi.values)
                if (_ouvertes.contains(v)) TickerMode(enabled: v == vue, child: _pages[v.index]) else const SizedBox.shrink(),
            ],
          );
        },
      );
}

class ChoixDeVue extends StatelessWidget {
  const ChoixDeVue({super.key});

  @override
  Widget build(BuildContext context) {
    final vue = CoquilleState.de(context)?.vueSuivi;
    if (vue == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: ValueListenableBuilder(
        valueListenable: vue,
        builder: (context, v, _) => SelecteurDoux<VueSuivi>(valeurs: VueSuivi.values, choisie: v, libelle: (x) => x.libelle, surChoix: (x) => vue.value = x),
      ),
    );
  }
}
