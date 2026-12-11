/// Passer d'une chose à l'autre : chaque fiche de Boucle montre ce à quoi elle est reliée, et les notes qui en parlent.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../domaine/liens.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'calebasses.dart';
import 'carnet.dart';
import 'comptes.dart';
import 'dettes.dart';
import 'fiches.dart';
import 'objectifs.dart';
import 'operations.dart';
import 'tontines.dart';

void ouvrirLien(BuildContext context, Lien l) {
  final d = PorteeBoucle.lire(context).donnees;
  if (nomDuLien(d, l) == null) return;
  switch (l.cible) {
    case CibleLien.calebasse:
      ouvrirDetailCalebasse(context, l.id);
    case CibleLien.compte:
      ouvrirDetailCompte(context, l.id);
    case CibleLien.operation:
      ouvrirDetail(context, l.id);
    case CibleLien.objectif:
      ouvrirObjectif(context, existant: d.objectifs.firstWhere((x) => x.id == l.id));
    case CibleLien.dette:
      ouvrirDetailDette(context, l.id);
    case CibleLien.tontine:
      ouvrirDetailTontine(context, l.id);
    case CibleLien.echeance:
      ouvrirEcheance(context, existante: d.echeances.firstWhere((x) => x.id == l.id));
    case CibleLien.fiche:
      ouvrirDetailFiche(context, l.id);
  }
}

/// Ce que cette chose touche, et le carnet à son sujet.
class BlocLiens extends StatelessWidget {
  const BlocLiens(this.lien, {super.key, this.marge = 20, this.sansOperations = false});

  final Lien lien;
  final double marge;

  /// Quand la page liste déjà les opérations.
  final bool sansOperations;

  @override
  Widget build(BuildContext context) {
    final d = PorteeBoucle.de(context).donnees;
    final p = context.palette;
    final relies = [for (final l in relations(d, lien)) if (!sansOperations || l.cible != CibleLien.operation) l];
    final notes = notesLiees(d, lien);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(marge, 20, marge, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (relies.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 4), child: Text('Relié à', style: manrope(13.5, graisse: 680, couleur: p.texteDoux))),
              for (final l in relies)
                ActionChip(avatar: Icon(iconeDuLien(d, l), size: 18, color: p.sombre ? p.miel : p.mielProfond), label: Text(nomDuLien(d, l)!), onPressed: () => ouvrirLien(context, l)),
              ActionChip(avatar: Icon(Icons.edit_note_rounded, size: 18, color: p.texteDoux), label: const Text('Écrire une note'), onPressed: () => ouvrirNote(context, liens: [lien])),
            ],
          ),
        ),
        if (notes.isNotEmpty) ...[
          if (marge > 0) const TitreSection('Dans ton carnet') else const SizedBox(height: 8),
          for (final n in notes.take(4)) LigneNote(n, marge: marge),
          if (notes.length > 4) Padding(padding: const EdgeInsets.only(left: 12), child: TextButton(onPressed: () => ouvrirCarnet(context), child: const Text('Tout le carnet'))),
        ],
      ],
    );
  }
}
