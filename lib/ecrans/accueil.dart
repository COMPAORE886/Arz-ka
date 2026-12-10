/// « Mon mois » : le chiffre du jour, l'arc de lune jusqu'à la paie, la projection, les calebasses du quotidien.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/arc_lune.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/cauri.dart';
import '../composants/elements.dart';
import '../composants/montant.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'coquille.dart';
import 'paie.dart';

class Accueil extends StatelessWidget {
  const Accueil({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final bilan = etat.bilan;
    final p = context.palette;
    if (bilan == null) return const SizedBox.shrink();
    final prenom = etat.reglages?.prenom ?? '';
    final recentes = etat.donnees.operations.take(5).toList();
    final quotidien = bilan.calebasses.where((e) => e.calebasse.genre == Genre.quotidien).toList();
    final depasse = bilan.disponibleAujourdhui < 0;

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prenom.isEmpty ? 'Bonjour' : 'Bonjour $prenom', style: manrope(22, graisse: 780, couleur: p.texte, espacement: -0.4)),
                        Text(_majuscule(dateLongue(bilan.aujourdhui)), style: manrope(14, graisse: 550, couleur: p.texteDoux)),
                      ],
                    ),
                  ),
                  const Cauri(taille: 26, angle: 0.35),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('À DÉPENSER AUJOURD’HUI', style: manrope(12.5, graisse: 750, couleur: p.texteDoux, espacement: 1.4)),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Montant(bilan.disponibleAujourdhui, taille: 68, graisse: 640, couleur: depasse ? p.piment : p.texte),
                ),
                const SizedBox(height: 10),
                Text(
                  depasse
                      ? 'Ta part du jour (${fcfa(bilan.partDuJour)}) est dépassée. Demain, elle sera recalculée sur ce qui reste.'
                      : 'Ta part du jour est de ${fcfa(bilan.partDuJour)} pour tenir jusqu’à la paie du ${dateCourte(bilan.prochainePaie)}.',
                  style: manrope(15, graisse: 500, couleur: p.texteDoux, hauteur: 1.45),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 22, 14, 0),
            child: Column(
              children: [
                ArcLune(joursDuCycle: bilan.joursDuCycle, joursEcoules: bilan.joursEcoules),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text('${bilan.cycle.depart ? 'Départ le' : 'Paie du'} ${jourEtMois(bilan.cycle.debut)}', style: manrope(12, graisse: 600, couleur: p.texteDoux)),
                      ),
                      Expanded(
                        child: Text(
                          bilan.paieEnRetard
                              ? 'Paie attendue'
                              : 'Encore ${bilan.joursRestants} ${pluriel(bilan.joursRestants, 'jour')}',
                          textAlign: TextAlign.center,
                          style: manrope(13, graisse: 750, couleur: p.texte),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Paie le ${jourEtMois(bilan.prochainePaie)}',
                          textAlign: TextAlign.end,
                          style: manrope(12, graisse: 600, couleur: p.texteDoux),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (bilan.paieEnRetard)
          _marge(Bandeau(
            icone: Icons.savings_rounded,
            texte: 'Le ${dateCourte(bilan.prochainePaie)} est passé : ton salaire est tombé ?',
            action: 'Déclarer',
            surAction: () => ouvrirPaie(context),
          )),
        if (!bilan.paieEnRetard && bilan.nonReparti > 0)
          _marge(Bandeau(
            icone: Icons.water_drop_rounded,
            texte: '${fcfa(bilan.nonReparti)} ne sont dans aucune calebasse.',
            action: 'Répartir',
            surAction: () => CoquilleState.de(context)?.aller(1),
          )),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Row(
              children: [
                Expanded(child: _Chiffre(titre: 'Reste du mois', valeur: bilan.resteDuMois, detail: 'sur ${fcfa(bilan.revenus)} ${bilan.cycle.depart ? 'au départ' : 'reçus'}')),
                const SizedBox(width: 12),
                Expanded(
                  child: _Chiffre(
                    titre: 'Charges à payer',
                    valeur: bilan.aPayer,
                    detail: bilan.aPayer == 0 ? 'tout est réglé' : 'loyer, factures…',
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: _Projection(bilan: bilan))),
        const SliverToBoxAdapter(child: TitreSection('Calebasses du quotidien')),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 186,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: quotidien.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _PetiteCalebasse(etat: quotidien[i], joursRestants: bilan.joursRestants),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: TitreSection('Dernières dépenses', action: 'Tout voir', surAction: () => CoquilleState.de(context)?.aller(2)),
        ),
        if (recentes.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('Rien de noté pour l’instant. Le bouton « + » note une dépense en deux gestes.', style: manrope(14.5, couleur: p.texteDoux)),
            ),
          )
        else
          SliverList.list(children: [for (final o in recentes) LigneOperation(operation: o, calebasse: etat.calebasse(o.calebasseId), avecDate: true)]),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  static Widget _marge(Widget enfant) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: enfant));

  static String _majuscule(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Chiffre extends StatelessWidget {
  const _Chiffre({required this.titre, required this.valeur, required this.detail});

  final String titre;
  final int valeur;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Carte(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre, style: manrope(13, graisse: 650, couleur: p.texteDoux)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(valeur, taille: 26, graisse: 600)),
          const SizedBox(height: 4),
          Text(detail, style: manrope(12, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _Projection extends StatelessWidget {
  const _Projection({required this.bilan});

  final Bilan bilan;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final moyenne = bilan.moyenne7Jours;
    final solde = bilan.soldeProjete;
    final manque = bilan.jourDeManque;
    final String texte;
    final bool alerte;
    if (moyenne == null || solde == null) {
      texte = 'C’est le début du mois : la projection arrivera avec tes premières dépenses.';
      alerte = false;
    } else if (manque != null) {
      texte = 'Au rythme de la semaine (${fcfa(moyenne.round())} par jour), le quotidien serait vide le ${dateCourte(manque)}. '
          'Pour tenir, vise ${fcfa(bilan.partDuJour)} par jour.';
      alerte = true;
    } else {
      texte = 'Au rythme de la semaine (${fcfa(moyenne.round())} par jour), il te restera environ ${fcfa(solde)} '
          'au quotidien le jour de paie.';
      alerte = false;
    }
    return Carte(
      couleur: alerte ? p.piment.withValues(alpha: p.sombre ? 0.14 : 0.08) : null,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(alerte ? Icons.trending_down_rounded : Icons.auto_graph_rounded, color: alerte ? p.piment : p.nere),
          const SizedBox(width: 12),
          Expanded(child: Text(texte, style: manrope(14, graisse: 550, couleur: p.texte, hauteur: 1.42))),
        ],
      ),
    );
  }
}

class _PetiteCalebasse extends StatelessWidget {
  const _PetiteCalebasse({required this.etat, required this.joursRestants});

  final EtatCalebasse etat;
  final int joursRestants;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final presqueVide = etat.niveau < 0.15;
    return Semantics(
      label: '${etat.calebasse.nom} : reste ${etat.reste} francs sur ${etat.prevu}',
      child: Container(
        width: 140,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: p.filet)),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: CalebasseLiquide(niveau: etat.niveau, alerte: presqueVide, taille: 104)),
              const Spacer(),
              Text(etat.calebasse.nom, style: manrope(13.5, graisse: 700, couleur: p.texte), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                etat.reste <= 0 ? 'Vide' : 'Reste ${fcfa(etat.reste)}',
                style: manrope(12.5, graisse: 600, couleur: presqueVide ? p.piment : p.texteDoux),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
