/// L'historique du mois : les dépenses jour par jour, un balayage pour en effacer une (avec « Annuler »).
library;

import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../composants/montant.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'saisie.dart';

class Historique extends StatefulWidget {
  const Historique({super.key});

  @override
  State<Historique> createState() => _HistoriqueState();
}

class _HistoriqueState extends State<Historique> {
  String? _filtre;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final bilan = etat.bilan;
    if (bilan == null) return const SizedBox.shrink();
    final duCycle = etat.donnees.operations.where((o) => !jour(o.date).isBefore(jour(bilan.cycle.debut))).toList();
    final visibles = _filtre == null ? duCycle : duCycle.where((o) => o.calebasseId == _filtre).toList();
    final parJour = <DateTime, List<Operation>>{};
    for (final o in visibles) {
      parJour.putIfAbsent(jour(o.date), () => []).add(o);
    }
    final utilisees = {for (final o in duCycle) if (o.calebasseId != null) o.calebasseId!};
    final total = visibles.where((o) => o.estDepense).fold(0, (s, o) => s + o.montant);

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Historique', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6)),
                  const SizedBox(height: 10),
                  Text('Dépensé depuis ${bilan.cycle.depart ? 'le' : 'la paie du'} ${dateCourte(bilan.cycle.debut)}', style: manrope(14, couleur: p.texteDoux)),
                  const SizedBox(height: 4),
                  Montant(total, taille: 40),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              children: [
                _puce('Tout', _filtre == null, () => setState(() => _filtre = null)),
                for (final c in etat.donnees.calebasses.where((c) => utilisees.contains(c.id)))
                  _puce(c.nom, _filtre == c.id, () => setState(() => _filtre = c.id)),
              ],
            ),
          ),
        ),
        if (parJour.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Rien pour l’instant ce mois-ci.', style: manrope(15, couleur: p.texteDoux)),
            ),
          ),
        for (final entree in parJour.entries) ...[
          SliverToBoxAdapter(child: _EnteteJour(date: entree.key, aujourdhui: bilan.aujourdhui, operations: entree.value)),
          SliverList.list(
            children: [
              for (final o in entree.value)
                Dismissible(
                  key: ValueKey(o.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    color: p.piment.withValues(alpha: 0.14),
                    child: Icon(Icons.delete_outline_rounded, color: p.piment),
                  ),
                  onDismissed: (_) {
                    etat.supprimerOperation(o.id);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Effacé : ${fcfa(o.montant)}'),
                      action: SnackBarAction(label: 'Annuler', onPressed: () => etat.restaurerOperation(o)),
                    ));
                  },
                  child: LigneOperation(operation: o, calebasse: etat.calebasse(o.calebasseId)),
                ),
            ],
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: OutlinedButton.icon(
              onPressed: () async {
                final montant = await demanderMontant(context, titre: 'Un revenu en plus du salaire ?', bouton: 'Ajouter le revenu');
                if (montant != null) await etat.ajouterRevenu(montant: montant, note: 'Revenu en plus');
              },
              icon: const Icon(Icons.add_card_rounded),
              label: const Text('Noter un revenu (prime, petit boulot)'),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  Widget _puce(String libelle, bool actif, VoidCallback surAppui) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(libelle),
        selected: actif,
        showCheckmark: false,
        selectedColor: p.bissap,
        backgroundColor: p.surfaceRelevee,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: manrope(13.5, graisse: 650, couleur: actif ? p.surBissap : p.texte),
        onSelected: (_) => surAppui(),
      ),
    );
  }
}

class _EnteteJour extends StatelessWidget {
  const _EnteteJour({required this.date, required this.aujourdhui, required this.operations});

  final DateTime date;
  final DateTime aujourdhui;
  final List<Operation> operations;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ecart = ecartJours(date, aujourdhui);
    final titre = ecart == 0 ? 'Aujourd’hui' : ecart == 1 ? 'Hier' : dateLongue(date);
    final total = operations.where((o) => o.estDepense).fold(0, (s, o) => s + o.montant);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(titre[0].toUpperCase() + titre.substring(1), style: manrope(14, graisse: 750, couleur: p.texteDoux)),
            ),
          ),
          Text(fcfa(total), style: fraunces(15, graisse: 560, couleur: p.texteDoux)),
        ],
      ),
    );
  }
}
