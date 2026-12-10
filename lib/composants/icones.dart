import 'package:material_ui/material_ui.dart';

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

IconData iconeDe(String cle) => iconesCalebasses[cle] ?? Icons.category_rounded;
