/// Le jour de paie : déclarer le salaire reçu, le répartir dans les calebasses, et voir tomber les cauris.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/clavier.dart';
import '../composants/curseur_elastique.dart';
import '../composants/elements.dart';
import '../composants/montant.dart';
import '../composants/pluie_cauris.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'coquille.dart';

/// Ouvre la paie ; une fois validée, on revient sur « Mon mois » pour voir le nouveau mois.
Future<void> ouvrirPaie(BuildContext context) async {
  final coquille = CoquilleState.de(context);
  final validee = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EcranPaie()));
  if (validee == true) coquille?.aller(0);
}

class EcranPaie extends StatefulWidget {
  const EcranPaie({super.key});

  @override
  State<EcranPaie> createState() => _EcranPaieState();
}

class _EcranPaieState extends State<EcranPaie> {
  int _etape = 0;
  late int _salaire = PorteeBoucle.lire(context).reglages?.salaireHabituel ?? 0;
  Map<String, int> _repartition = {};

  void _proposer() {
    final etat = PorteeBoucle.lire(context);
    final habituel = {for (final c in etat.donnees.calebasses) c.id: c.prevu};
    final total = habituel.values.fold(0, (a, b) => a + b);
    // Comme le mois dernier si ça tient dans le salaire ; sinon ramené au salaire.
    _repartition = total <= _salaire ? habituel : proposerRepartition(etat.donnees.calebasses, _salaire);
  }

  Future<void> _valider() async {
    final etat = PorteeBoucle.lire(context);
    final navigateur = Navigator.of(context);
    HapticFeedback.heavyImpact();
    await etat.declarerPaie(salaire: _salaire, repartition: _repartition);
    if (!mounted) return;
    lancerPluieDeCauris(context);
    navigateur.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.fond,
        surfaceTintColor: Colors.transparent,
        title: Text(_etape == 0 ? 'Jour de paie' : 'Répartir ${fcfa(_salaire)}', style: manrope(18, graisse: 760, couleur: p.texte)),
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _etape == 0 ? Navigator.pop(context) : setState(() => _etape = 0),
        ),
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: _etape == 0 ? _montant(context) : _repartir(context),
        ),
      ),
    );
  }

  Widget _montant(BuildContext context) {
    final p = context.palette;
    return Padding(
      key: const ValueKey('montant'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Combien as-tu reçu ?', style: manrope(26, graisse: 800, couleur: p.texte, espacement: -0.5)),
          const SizedBox(height: 6),
          Text('Le salaire net qui est arrivé sur ton compte ou ton Mobile Money.', style: manrope(15, couleur: p.texteDoux, hauteur: 1.4)),
          const Spacer(),
          Center(child: Montant(_salaire, taille: 58)),
          const Spacer(),
          ClavierMontant(valeur: _salaire, surChangement: (v) => setState(() => _salaire = v)),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _salaire > 0
                ? () => setState(() {
                      _proposer();
                      _etape = 1;
                    })
                : null,
            child: const Text('Répartir dans les calebasses'),
          ),
        ],
      ),
    );
  }

  Widget _repartir(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final calebasses = [...etat.donnees.calebasses]..sort((a, b) => a.ordre.compareTo(b.ordre));
    final reparti = _repartition.values.fold(0, (a, b) => a + b);
    final reste = _salaire - reparti;
    return Column(
      key: const ValueKey('repartir'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Bandeau(
            icone: reste < 0 ? Icons.warning_amber_rounded : Icons.water_drop_rounded,
            alerte: reste < 0,
            texte: reste == 0
                ? 'Chaque franc a sa calebasse.'
                : reste > 0
                    ? '${fcfa(reste)} restent à placer.'
                    : 'Tu as réparti ${fcfa(-reste)} de trop.',
            action: 'Proposer',
            surAction: () => setState(_proposer),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            itemCount: calebasses.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, i) {
              final c = calebasses[i];
              final valeur = _repartition[c.id] ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PastilleIcone(c.icone, taille: 34),
                      const SizedBox(width: 10),
                      Expanded(child: Text(c.nom, style: manrope(15, graisse: 680, couleur: p.texte))),
                      Text(fcfa(valeur), style: fraunces(18, couleur: p.texte)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  CurseurElastique(
                    valeur: valeur,
                    maximum: _salaire,
                    libelle: c.nom,
                    surChangement: (v) => setState(() => _repartition = {..._repartition, c.id: v}),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: FilledButton(
            onPressed: reste >= 0 ? _valider : null,
            child: Text(reste >= 0 ? 'Valider ma paie' : 'Réduis une calebasse'),
          ),
        ),
      ],
    );
  }
}
