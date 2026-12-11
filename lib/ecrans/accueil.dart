/// « Mon mois » : le chiffre du jour, l'arc de lune jusqu'à la paie, la projection, les calebasses du quotidien.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/arc_lune.dart';
import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/elements.dart';
import '../composants/icones.dart';
import '../composants/jauge.dart';
import '../composants/montant.dart';
import '../domaine/analyses.dart' show Duree, Periode;
import '../domaine/calculs.dart';
import '../domaine/depenses.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'calebasses.dart';
import 'calendrier.dart';
import 'comptes.dart';
import 'conseiller.dart';
import 'coquille.dart';
import 'depenses.dart';
import 'objectifs.dart';
import 'operations.dart';
import 'paie.dart';
import 'reglages.dart';
import 'sauvegarde.dart';
import 'suivi.dart';

class Accueil extends StatelessWidget {
  const Accueil({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final bilan = etat.bilan;
    final p = context.palette;
    if (bilan == null) return const SizedBox.shrink();
    final prenom = etat.reglages?.prenom ?? '';
    final depasse = bilan.disponibleAujourdhui < 0;

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prenom.isEmpty ? 'Bonjour' : 'Bonjour $prenom', style: manrope(22, graisse: 780, couleur: p.texte, espacement: -0.4)),
                        Text(majuscule(dateLongue(bilan.aujourdhui)), style: manrope(14, graisse: 550, couleur: p.texteDoux)),
                      ],
                    ),
                  ),
                  if (etat.reglages?.discret ?? false)
                    IconButton(
                      tooltip: etat.masque ? 'Montrer les montants' : 'Cacher les montants',
                      icon: Icon(etat.masque ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: p.texteDoux),
                      onPressed: () => etat.montrer(etat.masque),
                    ),
                  IconButton(
                    tooltip: 'Réglages',
                    icon: Icon(Icons.tune_rounded, color: p.texteDoux),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranReglages())),
                  ),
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
                      ? 'Ta part du jour (${context.f(bilan.partDuJour)}) est dépassée. Demain, elle sera recalculée sur ce qui reste.'
                      : 'Ta part du jour est de ${context.f(bilan.partDuJour)} pour tenir jusqu’à la paie du ${dateCourte(bilan.prochainePaie)}.',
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
            texte: 'Le ${dateCourte(bilan.prochainePaie)} est passé\u00A0: ton salaire est tombé\u00A0?',
            action: 'Déclarer',
            surAction: () => ouvrirPaie(context),
          )),
        if (!bilan.paieEnRetard && bilan.nonReparti > 0)
          _marge(Bandeau(
            icone: Icons.water_drop_rounded,
            texte: '${context.f(bilan.nonReparti)} ne sont dans aucune calebasse.',
            action: 'Répartir',
            surAction: () => ouvrirCalebasses(context),
          ))
        else if (!bilan.paieEnRetard && sauvegardeARappeler(etat))
          _marge(Bandeau(
            icone: Icons.shield_moon_rounded,
            texte: etat.reglages!.derniereSauvegarde == null
                ? 'Si ton téléphone se perd, tes données aussi. Une sauvegarde prend une minute.'
                : 'Ta dernière sauvegarde date du ${dateCourte(etat.reglages!.derniereSauvegarde!)}.',
            action: 'Sauvegarder',
            surAction: () => ouvrirSauvegarde(context),
          )),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Row(
              children: [
                Expanded(child: _Chiffre(titre: 'Reste du mois', valeur: bilan.resteDuMois, detail: 'sur ${context.f(bilan.entrees)}${bilan.cycle.depart ? ' au départ' : ''}')),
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
        for (final m in etat.reglages!.modules) ..._module(context, etat, bilan, m),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  static Widget _marge(Widget enfant) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: enfant));

  List<Widget> _module(BuildContext context, BoucleEtat etat, Bilan bilan, ModuleAccueil m) {
    final p = context.palette;
    switch (m) {
      case ModuleAccueil.conseiller:
        return const [SliverToBoxAdapter(child: ConseilDuMoment())];
      case ModuleAccueil.semaine:
        return [
          SliverToBoxAdapter(child: TitreSection('Ma semaine', action: 'Calendrier', surAction: () => CoquilleState.de(context)?.aller(Onglet.calendrier, jour: bilan.aujourdhui))),
          const SliverToBoxAdapter(child: MaSemaine()),
        ];
      case ModuleAccueil.depenses:
        final mois = Depenses(etat.donnees, Periode.de(Duree.cycle, etat.donnees, etat.maintenant), etat.maintenant);
        if (mois.total <= 0) return const [];
        return [
          SliverToBoxAdapter(
            child: TitreSection('Où part l’argent', action: 'Détail', surAction: () => CoquilleState.de(context)?.aller(Onglet.depenses, vue: VueSuivi.depenses)),
          ),
          SliverToBoxAdapter(child: ApercuDepenses(mois)),
        ];
      case ModuleAccueil.aVenir:
        final liste = attendus(etat.donnees, etat.maintenant, plusJours(bilan.aujourdhui, 10));
        if (liste.isEmpty) return const [];
        return [
          SliverToBoxAdapter(child: TitreSection('Ce qui arrive', action: 'Tout voir', surAction: () => ouvrirAVenir(context))),
          SliverList.list(children: [for (final a in liste.take(4)) LigneAttendu(a)]),
        ];
      case ModuleAccueil.calebasses:
        final quotidien = bilan.calebasses.where((e) => e.calebasse.genre == Genre.quotidien && !e.calebasse.archivee).toList();
        return [
          SliverToBoxAdapter(child: TitreSection('Calebasses du quotidien', action: 'Toutes', surAction: () => ouvrirCalebasses(context))),
          if (quotidien.isEmpty)
            const SliverToBoxAdapter(child: Vide('Aucune calebasse du quotidien\u00A0: sans elle, pas de chiffre du jour.'))
          else
            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.textScalerOf(context).scale(186).clamp(186, 250),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: quotidien.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) => _PetiteCalebasse(etat: quotidien[i]),
                ),
              ),
            ),
        ];
      case ModuleAccueil.comptes:
        // Un seul compte : son solde est déjà le « reste du mois ».
        if (etat.comptesActifs.length < 2) return const [];
        return [
          SliverToBoxAdapter(
            child: TitreSection('Mes comptes', action: 'Gérer', surAction: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranComptes()))),
          ),
          SliverList.list(children: [
            for (final c in etat.comptesActifs)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                child: Row(
                  children: [
                    Icon(iconeDe(c.type.icone), size: 21, color: p.sombre ? p.miel : p.mielProfond),
                    const SizedBox(width: 12),
                    Expanded(child: Text(c.nom, style: manrope(15, graisse: 620, couleur: p.texte))),
                    Text(context.f(etat.solde(c.id)), style: fraunces(17, couleur: etat.solde(c.id) < 0 ? p.piment : p.texte)),
                  ],
                ),
              ),
          ]),
        ];
      case ModuleAccueil.objectifs:
        final objectifs = [for (final o in etat.donnees.objectifs) if (!o.clos) SuiviObjectif(o, etat.livre)];
        if (objectifs.isEmpty) return const [];
        return [
          SliverToBoxAdapter(child: TitreSection('Mes objectifs', action: 'Voir', surAction: () => ouvrirObjectifs(context))),
          SliverList.list(children: [
            for (final o in objectifs.take(3))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DeuxBouts(
                      Text(o.objectif.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
                      Text('${context.f(o.alloue)} sur ${context.f(o.objectif.cible)}', style: manrope(13, graisse: 600, couleur: p.texteDoux)),
                    ),
                    const SizedBox(height: 7),
                    Jauge(o.avancement),
                  ],
                ),
              ),
          ]),
        ];
      case ModuleAccueil.dernieres:
        final recentes = etat.donnees.operations.take(5).toList();
        return [
          SliverToBoxAdapter(
            child: TitreSection('Dernières opérations', action: recentes.isEmpty ? null : 'Tout voir', surAction: () => CoquilleState.de(context)?.aller(Onglet.depenses, vue: VueSuivi.operations)),
          ),
          if (recentes.isEmpty)
            const SliverToBoxAdapter(child: Vide('Rien de noté pour l’instant. Le bouton «\u00A0+\u00A0» note une dépense en deux gestes.'))
          else
            SliverList.list(children: [for (final o in recentes) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id))]),
        ];
    }
  }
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
      texte = 'C’est le début du mois\u00A0: la projection arrivera avec tes premières dépenses.';
      alerte = false;
    } else if (manque != null) {
      texte = 'Au rythme de la semaine (${context.f(moyenne.round())} par jour), le quotidien serait vide le ${dateCourte(manque)}. '
          'Pour tenir, vise ${context.f(bilan.partDuJour)} par jour.';
      alerte = true;
    } else {
      texte = 'Au rythme de la semaine (${context.f(moyenne.round())} par jour), il te restera environ ${context.f(solde)} '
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
  const _PetiteCalebasse({required this.etat});

  final EtatCalebasse etat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: '${etat.calebasse.nom}\u00A0: reste ${context.dit(etat.reste)} sur ${context.dit(etat.prevu)}',
      child: SizedBox(
        width: 140,
        child: Carte(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          surAppui: () => ouvrirDetailCalebasse(context, etat.calebasse.id),
          child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: CalebasseLiquide(niveau: etat.niveau, alerte: etat.enAlerte, taille: 104)),
              const Spacer(),
              Text(etat.calebasse.nom, style: manrope(13.5, graisse: 700, couleur: p.texte), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(
                etat.reste <= 0 ? 'Vide' : 'Reste ${context.f(etat.reste)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: manrope(12.5, graisse: 600, couleur: etat.enAlerte ? p.piment : p.texteDoux),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
