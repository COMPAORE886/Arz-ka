/// Tout ce qu'on peut noter, d'un appui long sur « + » ou depuis un jour du calendrier.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/formulaire.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'carnet.dart';
import 'dictee.dart';
import 'saisie.dart';

/// [date] : le jour touché dans le calendrier. Une dépense ne se note pas dans l'avenir : elle se prévoit.
Future<void> ouvrirAjout(BuildContext context, {DateTime? date}) async {
  final etat = PorteeEtat.lire(context);
  final auj = jour(etat.maintenant);
  final futur = date != null && jour(date).isAfter(auj);
  final passe = date != null && jour(date).isBefore(auj);
  final choix = await ouvrirFeuille<_Ajout>(context, (context) {
    final p = context.palette;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(date == null ? 'Que veux-tu noter\u00A0?' : majuscule(dateLongue(date)), style: manrope(19, graisse: 760, couleur: p.texte)),
        ),
        for (final a in _Ajout.values)
          if (!(futur && a.vecu) && !(passe && a == _Ajout.echeance) && !(date != null && a == _Ajout.voix))
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
              leading: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: p.miel.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                child: Icon(a.icone, color: p.sombre ? p.miel : p.mielProfond),
              ),
              title: Text(a.titre, style: manrope(15.5, graisse: 680, couleur: p.texte)),
              subtitle: Text(a.detail, style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.35)),
              onTap: () => Navigator.pop(context, a),
            ),
      ],
    );
  });
  if (choix == null || !context.mounted) return;
  switch (choix) {
    case _Ajout.voix:
      await ouvrirDictee(context);
    case _Ajout.depense:
      await ouvrirSaisie(context, date: date);
    case _Ajout.rentree:
      await ouvrirSaisie(context, type: TypeOperation.revenu, date: date);
    case _Ajout.note:
      await ouvrirNote(context, date: date);
    case _Ajout.echeance:
      await ouvrirEcheance(context, debut: date);
  }
}

enum _Ajout {
  voix(Icons.mic_rounded, 'À la voix', 'Dis-le\u00A0: «\u00A0deux mille au marché et mille de crédit\u00A0».', vecu: true),
  depense(Icons.shopping_basket_rounded, 'Une dépense', 'Elle sort d’une calebasse et d’un compte.', vecu: true),
  rentree(Icons.savings_rounded, 'De l’argent reçu', 'Un petit travail, un cadeau, une vente.', vecu: true),
  note(Icons.edit_note_rounded, 'Une note dans le carnet', 'Un prix, une idée, une dépense prévue, des heures en plus.'),
  echeance(Icons.event_repeat_rounded, 'Une échéance', 'Ce qui revient\u00A0: facture, abonnement, frais d’école.');

  const _Ajout(this.icone, this.titre, this.detail, {this.vecu = false});
  final IconData icone;
  final String titre;
  final String detail;
  final bool vecu;
}
