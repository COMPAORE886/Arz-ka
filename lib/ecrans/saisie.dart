/// Noter une dépense : le montant au pavé, la calebasse d'un geste, et c'est enregistré.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/clavier.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';

Future<void> ouvrirSaisie(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FeuilleSaisie(),
    );

class FeuilleSaisie extends StatefulWidget {
  const FeuilleSaisie({super.key});

  @override
  State<FeuilleSaisie> createState() => _FeuilleSaisieState();
}

class _FeuilleSaisieState extends State<FeuilleSaisie> {
  int _montant = 0;
  String? _calebasse;
  final _note = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_calebasse != null) return;
    final etat = PorteeBoucle.lire(context);
    // La dernière calebasse utilisée, sinon la première du quotidien.
    final derniere = etat.donnees.operations.where((o) => o.estDepense && o.calebasseId != null).firstOrNull?.calebasseId;
    _calebasse = etat.calebasse(derniere)?.id ??
        etat.donnees.calebasses.where((c) => c.genre == Genre.quotidien).firstOrNull?.id ??
        etat.donnees.calebasses.firstOrNull?.id;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final etat = PorteeBoucle.lire(context);
    final messager = ScaffoldMessenger.of(context);
    final calebasse = etat.calebasse(_calebasse);
    HapticFeedback.mediumImpact();
    final o = await etat.ajouterDepense(montant: _montant, calebasseId: _calebasse!, note: _note.text);
    if (!mounted) return;
    Navigator.of(context).pop();
    messager.showSnackBar(SnackBar(
      content: Text('Noté : ${fcfa(o.montant)}, ${calebasse?.nom ?? ''}'),
      action: SnackBarAction(label: 'Annuler', onPressed: () => etat.supprimerOperation(o.id)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final bilan = etat.bilan;
    final calebasses = [...etat.donnees.calebasses]..sort((a, b) {
        final ga = a.genre == Genre.quotidien ? 0 : 1, gb = b.genre == Genre.quotidien ? 0 : 1;
        return ga != gb ? ga.compareTo(gb) : a.ordre.compareTo(b.ordre);
      });
    final choisie = bilan?.calebasses.where((e) => e.calebasse.id == _calebasse).firstOrNull;
    final resteApres = choisie == null ? null : choisie.reste - _montant;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Noter une dépense', style: manrope(20, graisse: 760, couleur: p.texte), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Center(child: Montant(_montant, taille: 54, couleur: _montant == 0 ? p.texteDoux : p.texte)),
            const SizedBox(height: 4),
            Text(
              resteApres == null
                  ? ' '
                  : resteApres < 0
                      ? '${choisie!.calebasse.nom} : il manquera ${fcfa(-resteApres)}'
                      : '${choisie!.calebasse.nom} : il restera ${fcfa(resteApres)}',
              textAlign: TextAlign.center,
              style: manrope(13.5, graisse: 600, couleur: (resteApres ?? 0) < 0 ? p.piment : p.texteDoux),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: calebasses.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final c = calebasses[i];
                  final actif = c.id == _calebasse;
                  return ChoiceChip(
                    selected: actif,
                    showCheckmark: false,
                    avatar: Icon(iconeDe(c.icone), size: 18, color: actif ? p.surBissap : p.texteDoux),
                    label: Text(c.nom),
                    labelStyle: manrope(14, graisse: 650, couleur: actif ? p.surBissap : p.texte),
                    selectedColor: p.bissap,
                    backgroundColor: p.surfaceRelevee,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _calebasse = c.id);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Note (facultatif) : riz gras, essence…', prefixIcon: Icon(Icons.edit_note_rounded)),
            ),
            const SizedBox(height: 14),
            ClavierMontant(valeur: _montant, surChangement: (v) => setState(() => _montant = v)),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _montant > 0 && _calebasse != null ? _enregistrer : null,
              child: Text(_montant > 0 ? 'Noter ${fcfa(_montant)}' : 'Saisis un montant'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un montant au pavé, dans une feuille : pour le salaire, un revenu, un déplacement d'argent.
Future<int?> demanderMontant(BuildContext context, {required String titre, int initial = 0, String bouton = 'Valider', int? maximum}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      var valeur = initial;
      return StatefulBuilder(
        builder: (context, setState) {
          final p = context.palette;
          final trop = maximum != null && valeur > maximum;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(titre, style: manrope(19, graisse: 760, couleur: p.texte), textAlign: TextAlign.center),
                const SizedBox(height: 14),
                Center(child: Montant(valeur, taille: 50, couleur: trop ? p.piment : p.texte)),
                if (maximum != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Au plus ${fcfa(maximum)}', textAlign: TextAlign.center, style: manrope(13, couleur: trop ? p.piment : p.texteDoux)),
                  ),
                const SizedBox(height: 16),
                ClavierMontant(valeur: valeur, surChangement: (v) => setState(() => valeur = v)),
                const SizedBox(height: 14),
                FilledButton(onPressed: valeur > 0 && !trop ? () => Navigator.pop(context, valeur) : null, child: Text(bouton)),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Les calebasses rangées par genre, pour les listes.
Map<Genre, List<EtatCalebasse>> parGenre(Iterable<EtatCalebasse> etats) {
  final groupes = <Genre, List<EtatCalebasse>>{};
  for (final g in Genre.values) {
    final liste = etats.where((e) => e.calebasse.genre == g).toList();
    if (liste.isNotEmpty) groupes[g] = liste;
  }
  return groupes;
}
