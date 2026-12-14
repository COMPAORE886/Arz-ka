import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Les icônes des calebasses, par clé (gardée dans les données) : Material Symbols arrondis.
const iconesCalebasses = <String, IconData>{
  'maison': Icons.home_rounded,
  'eclair': Icons.bolt_rounded,
  'panier': Icons.shopping_basket_rounded,
  'moto': Icons.two_wheeler_rounded,
  'telephone': Icons.smartphone_rounded,
  'cafe': Icons.local_cafe_rounded,
  'famille': Icons.family_restroom_rounded,
  'cercle': Icons.groups_rounded,
  'sante': Icons.medical_services_rounded,
  'fete': Icons.celebration_rounded,
  'cauri': Icons.savings_rounded,
  'ecole': Icons.school_rounded,
  'habits': Icons.checkroom_rounded,
  'cadeau': Icons.card_giftcard_rounded,
  'dette': Icons.handshake_rounded,
  'autre': Icons.category_rounded,
};

/// Les icônes des comptes et du Plan, rangées à part : on ne les propose pas pour une calebasse.
const _autresIcones = <String, IconData>{
  'billet': Icons.payments_rounded,
  'banque': Icons.account_balance_rounded,
  'portefeuille': Icons.account_balance_wallet_rounded,
  'calendrier': Icons.event_note_rounded,
  'essai': Icons.alt_route_rounded,
  'machine': Icons.history_rounded,
};

IconData iconeDe(String cle) => iconesCalebasses[cle] ?? _autresIcones[cle] ?? Icons.category_rounded;

const _nomsIcones = {
  'maison': 'maison', 'eclair': 'éclair', 'panier': 'panier', 'moto': 'moto', 'telephone': 'téléphone', 'cafe': 'café', 'famille': 'famille', 'cercle': 'groupe',
  'sante': 'santé', 'fete': 'fête', 'cauri': 'tirelire', 'ecole': 'école', 'habits': 'habits', 'cadeau': 'cadeau', 'dette': 'poignée de main', 'autre': 'formes',
};

/// Toutes les icônes, une seule choisie.
class ChoixIcone extends StatelessWidget {
  const ChoixIcone({super.key, required this.choisie, required this.surChoix});

  final String choisie;
  final ValueChanged<String> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in iconesCalebasses.entries)
          Semantics(
            selected: e.key == choisie,
            button: true,
            label: 'Icône ${_nomsIcones[e.key]}',
            child: InkResponse(
              onTap: () => surChoix(e.key),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: e.key == choisie ? p.bissapPlein : p.surfaceRelevee, borderRadius: BorderRadius.circular(14)),
                child: Icon(e.value, color: e.key == choisie ? p.surBissap : p.texteDoux),
              ),
            ),
          ),
      ],
    );
  }
}
