/// Les calebasses : ce qui reste dans chaque poste, l'argent à répartir, déplacer de l'argent.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/jauge.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'editeur_calebasse.dart';
import 'liens.dart';
import 'operations.dart';
import 'saisie.dart';

void ouvrirCalebasses(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranCalebasses()));

Future<void> ouvrirDetailCalebasse(BuildContext context, String id) => ouvrirFeuille<void>(context, (_) => _DetailCalebasse(id: id));

class EcranCalebasses extends StatelessWidget {
  const EcranCalebasses({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final bilan = etat.bilan;
    final p = context.palette;
    if (bilan == null) return const SizedBox.shrink();
    final groupes = _parGenre(bilan.calebasses);
    final rangees = [for (final c in etat.donnees.calebasses) if (c.archivee) c];
    return Scaffold(
      appBar: AppBar(title: const Text('Mes calebasses')),
      body: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ce qui reste dans chaque poste jusqu’à la paie du ${dateCourte(bilan.prochainePaie)}.',
                    style: manrope(15, couleur: p.texteDoux, hauteur: 1.4),
                  ),
                  const SizedBox(height: 14),
                  const Frise(),
                ],
              ),
            ),
          ),
        if (bilan.nonReparti != 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Bandeau(
                icone: bilan.nonReparti > 0 ? Icons.water_drop_rounded : Icons.warning_amber_rounded,
                alerte: bilan.nonReparti < 0,
                texte: bilan.nonReparti > 0
                    ? '${context.f(bilan.nonReparti)} attendent une calebasse.'
                    : 'Tes calebasses dépassent ce que tu as reçu de ${context.f(-bilan.nonReparti)}.',
                action: bilan.nonReparti > 0 ? 'Répartir' : null,
                surAction: () => _repartir(context, bilan.nonReparti),
              ),
            ),
          ),
        for (final entree in groupes.entries) ...[
          SliverToBoxAdapter(child: TitreSection(entree.key.libelle)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // La carte grandit avec la taille du texte choisie sur le téléphone, jusqu'à un plafond.
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(214).clamp(214, 290),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _CarteCalebasse(etat: entree.value[i]),
                childCount: entree.value.length,
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: OutlinedButton.icon(
              onPressed: () => modifierCalebasse(context, null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajouter une calebasse'),
            ),
          ),
        ),
        if (rangees.isNotEmpty) const SliverToBoxAdapter(child: TitreSection('Rangées')),
        SliverList.list(children: [
          for (final c in rangees)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(iconeDe(c.icone), color: p.texteDoux),
              title: Text(c.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
              trailing: TextButton(onPressed: () => agir(context, () => etat.ressortirCalebasse(c.id)), child: const Text('Ressortir')),
            ),
        ]),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
      ),
    );
  }

  static Map<Genre, List<EtatCalebasse>> _parGenre(Iterable<EtatCalebasse> etats) => {
        for (final g in Genre.values)
          if (etats.any((e) => e.calebasse.genre == g && !e.calebasse.archivee)) g: [for (final e in etats) if (e.calebasse.genre == g && !e.calebasse.archivee) e],
      };

  Future<void> _repartir(BuildContext context, int disponible) async {
    final etat = PorteeEtat.lire(context);
    final vers = await choisirCalebasse(context, titre: 'Dans quelle calebasse\u00A0?');
    if (vers == null || !context.mounted) return;
    final montant = await demanderMontant(context, titre: 'Combien mettre dans ${vers.nom}\u00A0?', initial: disponible, maximum: disponible);
    if (montant == null) return;
    if (context.mounted) await agir(context, () => etat.deplacer(vers: vers.id, montant: montant));
  }
}

class _CarteCalebasse extends StatelessWidget {
  const _CarteCalebasse({required this.etat});

  final EtatCalebasse etat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = etat.calebasse;
    final points = etat.sousPoints.where((x) => !x.point!.archive).length;
    return Semantics(
      button: true,
      label: '${c.nom}\u00A0: reste ${context.dit(etat.reste)} sur ${context.dit(etat.prevu)}${points == 0 ? '' : ', $points ${pluriel(points, 'sous-point')}'}',
      child: Carte(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        surAppui: () => ouvrirDetailCalebasse(context, c.id),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(iconeDe(c.icone), size: 18, color: p.texteDoux),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(c.nom, style: manrope(14, graisse: 720, couleur: p.texte), maxLines: 1),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: CalebasseLiquide(niveau: etat.niveau, alerte: etat.enAlerte, taille: 128)),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  etat.reste == 0 && etat.prevu > 0 ? etat.motVide : context.f(etat.reste),
                  style: fraunces(21, graisse: 620, couleur: etat.enAlerte ? p.piment : p.texte),
                ),
              ),
              Text('sur ${context.f(etat.prevu)}${points == 0 ? '' : ' · $points dedans'}', style: manrope(12, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailCalebasse extends StatelessWidget {
  const _DetailCalebasse({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final bilan = etat.bilan!;
    final e = bilan.calebasses.where((x) => x.calebasse.id == id).firstOrNull;
    if (e == null) return const SizedBox(height: 120);
    final operations = [for (final o in etat.livre.entre(jour(bilan.cycle.debut), plusJours(bilan.aujourdhui, 1))) if (o.calebasseId == id || o.parts.containsKey(id)) o];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.95,
      builder: (context, defilement) => ListView(
        controller: defilement,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                CalebasseLiquide(niveau: e.niveau, taille: 92, alerte: e.enAlerte),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.calebasse.nom, style: manrope(21, graisse: 780, couleur: p.texte)),
                      const SizedBox(height: 4),
                      Text('${e.calebasse.genre.libelle} · prévu ${context.f(e.prevu)}', style: manrope(13.5, couleur: p.texteDoux)),
                      const SizedBox(height: 6),
                      Text(
                        e.reste < 0 ? 'Dépassée de ${context.f(-e.reste)}' : 'Reste ${context.f(e.reste)}',
                        style: fraunces(22, couleur: e.reste < 0 ? p.piment : p.texte),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _deplacer(context, e),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: const Text('Déplacer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => modifierCalebasse(context, e.calebasse),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Modifier'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(e.calebasse.genre.explication, style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
          ),
          _Dedans(e),
          TitreSection(operations.isEmpty ? 'Aucune dépense ce mois-ci' : 'Ce mois-ci'),
          for (final o in operations) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: TextButton(onPressed: () => ouvrirOperations(context, Filtre(calebasseId: id), titre: e.calebasse.nom), child: const Text('Toute son histoire')),
          ),
          BlocLiens(Lien(CibleLien.calebasse, id)),
        ],
      ),
    );
  }

  Future<void> _deplacer(BuildContext context, EtatCalebasse source) async {
    final etat = PorteeEtat.lire(context);
    final vers = await choisirCalebasse(context, titre: 'Mettre l’argent de ${source.calebasse.nom} dans…', sauf: source.calebasse.id);
    if (vers == null || !context.mounted) return;
    if (source.reste <= 0) return dire(context, 'Cette calebasse est vide\u00A0: il n’y a rien à déplacer.');
    final montant = await demanderMontant(
      context,
      titre: 'Combien déplacer vers ${vers.nom}\u00A0?',
      maximum: source.reste,
      bouton: 'Déplacer',
    );
    if (montant == null) return;
    HapticFeedback.mediumImpact();
    if (context.mounted) await agir(context, () => etat.deplacer(de: source.calebasse.id, vers: vers.id, montant: montant));
  }
}

/// Ce que contient la calebasse : une petite calebasse par sous-point, et ce qui n'est pas encore précisé.
class _Dedans extends StatelessWidget {
  const _Dedans(this.etat);
  final EtatCalebasse etat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = etat.calebasse;
    final prevu = PorteeEtat.de(context).sousPointsDe(c.id).fold(0, (s, x) => s + x.prevu);
    final reduits = prevu > etat.prevu && etat.prevu > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitreSection('Dans cette calebasse', action: etat.sousPoints.isEmpty ? null : 'Ranger', surAction: () => modifierCalebasse(context, c)),
        if (etat.sousPoints.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Range l’intérieur en sous-points\u00A0: 20${fine}000${fine}F pour l’essence, 50${fine}000${fine}F pour la nourriture. Tu sauras ce qui reste pour chacun.',
                  style: manrope(14, couleur: p.texteDoux, hauteur: 1.45),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => modifierCalebasse(context, c, ajouter: true),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Ajouter un sous-point'),
                ),
              ],
            ),
          ),
        if (reduits)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Ses sous-points font ${context.f(prevu)}, elle a reçu ${context.f(etat.prevu)} ce mois-ci\u00A0: chacun est réduit en proportion.',
              style: manrope(13, couleur: p.texteDoux, hauteur: 1.4),
            ),
          ),
        for (final x in [...etat.sousPoints, ?etat.nonPrecise]) _LigneSousPoint(c, x),
      ],
    );
  }
}

class _LigneSousPoint extends StatelessWidget {
  const _LigneSousPoint(this.calebasse, this.etat);
  final Calebasse calebasse;
  final EtatSousPoint etat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final point = etat.point;
    final depasse = etat.reste < 0;
    final nom = point?.nom ?? 'Pas précisé';
    final detail = etat.prevu == 0
        ? (etat.depense == 0 ? 'Rien de prévu, rien de dépensé' : '${context.f(etat.depense)} dépensés, sans montant prévu')
        : '${context.f(etat.depense)} dépensés sur ${context.f(etat.prevu)}';
    return InkWell(
      onTap: point == null ? null : () => ouvrirOperations(context, Filtre(calebasseId: calebasse.id, sousPointId: point.id), titre: nom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Row(
          children: [
            ExcludeSemantics(child: CalebasseLiquide(niveau: etat.niveau, alerte: depasse && etat.prevu > 0, taille: 50)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DeuxBouts(
                    Text(nom, style: manrope(15.5, graisse: 680, couleur: point == null ? p.texteDoux : p.texte)),
                    Text(
                      etat.prevu == 0
                          ? ''
                          : depasse
                              ? '${context.f(-etat.reste)} de trop'
                              : 'Reste ${context.f(etat.reste)}',
                      style: fraunces(16, graisse: 600, couleur: depasse ? p.piment : p.texte),
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (etat.prevu > 0) Jauge(etat.niveau, hauteur: 6, couleur: depasse ? p.piment : null),
                  const SizedBox(height: 4),
                  Text(detail, style: manrope(12.5, couleur: p.texteDoux)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<Calebasse?> choisirCalebasse(BuildContext context, {required String titre, String? sauf}) => choisirDans<Calebasse>(
      context,
      titre: titre,
      valeurs: [for (final c in PorteeEtat.lire(context).calebassesActives) if (c.id != sauf) c],
      libelle: (c) => c.nom,
      icone: (c) => c.icone,
      detail: (c) => c.genre.libelle,
    );

