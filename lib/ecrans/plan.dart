/// Le Plan : tout ce qui se prépare. Chaque porte dit déjà l'essentiel avant qu'on l'ouvre.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/cercle_tontine.dart';
import '../composants/dossier.dart';
import '../composants/elements.dart';
import '../composants/graphiques.dart' show FleurSante;
import '../composants/jauge.dart';
import '../domaine/calculs.dart';
import '../domaine/conseiller.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/nom.dart';
import '../domaine/paie.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'calebasses.dart';
import 'conseiller.dart';
import 'dettes.dart';
import 'et_si.dart';
import 'fiches.dart';
import 'machine.dart';
import 'objectifs.dart';
import 'tontines.dart';

class EcranPlan extends StatelessWidget {
  const EcranPlan({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final bilan = etat.bilan!;
    final d = etat.donnees;
    final avantPaie = [for (final a in attendus(d, etat.maintenant, plusJours(bilan.prochainePaie, -1))) if (!a.entrant) a];
    final prochain = attendus(d, etat.maintenant, plusJours(bilan.aujourdhui, 60)).firstOrNull;
    final objectifs = [for (final o in d.objectifs) if (!o.clos) SuiviObjectif(o, etat.livre)];
    final patrimoine = Patrimoine(d);
    final sante = Sante.de(d, etat.maintenant, f: context.f);
    final conseil = conseils(d, etat.maintenant, f: context.f).firstOrNull;
    final tontine = [for (final t in d.tontines) if (!t.close) SuiviTontine(t, etat.livre)].firstOrNull;
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
              child: Semantics(header: true, child: Text('Mon plan', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6))),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.list(children: [
            _Porte(
              titre: 'Ton conseiller',
              texte: conseil?.titre ?? 'Rien ne presse. Pose-lui une question\u00A0: il répond avec tes chiffres.',
              surAppui: () => ouvrirConseiller(context),
              dessin: FleurSante(
                [for (final a in sante.appuis) a.points],
                taille: 60,
                centre: ExcludeSemantics(child: Text(sante.total == null ? '…' : '${sante.total}', textScaler: TextScaler.noScaling, style: fraunces(16, graisse: 660, couleur: p.texte))),
              ),
            ),
            const SizedBox(height: 12),
            _Calebasses(bilan),
            const SizedBox(height: 12),
            const _Fiches(),
            const SizedBox(height: 12),
            _Porte(
              titre: 'Ce qui arrive',
              texte: prochain == null
                  ? 'Factures, abonnements, frais d’école\u00A0: $nomApp te prévient ici.'
                  : avantPaie.isEmpty
                      ? 'Rien à sortir avant la paie. Ensuite\u00A0: ${prochain.libelle}, le ${dateCourte(prochain.date)}.'
                      : '${context.f(avantPaie.fold(0, (s, a) => s + a.montant))} à sortir avant la paie, en ${avantPaie.length} ${pluriel(avantPaie.length, 'fois', 'fois')}.',
              surAppui: () => ouvrirAVenir(context),
              dessin: const PastilleIcone('calendrier', taille: 52),
            ),
            const SizedBox(height: 12),
            _Porte(
              titre: 'Objectifs',
              texte: objectifs.isEmpty ? 'Une moto, un terrain, un matelas pour les coups durs.' : objectifs.first.objectif.nom,
              surAppui: () => ouvrirObjectifs(context),
              dessin: const PastilleIcone('cauri', taille: 52),
              suite: objectifs.isEmpty
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Jauge(objectifs.first.avancement),
                        const SizedBox(height: 6),
                        Text(
                          '${context.f(objectifs.first.alloue)} sur ${context.f(objectifs.first.objectif.cible)}${objectifs.length > 1 ? ', et ${objectifs.length - 1} ${pluriel(objectifs.length - 1, 'autre')}' : ''}',
                          style: manrope(12.5, graisse: 600, couleur: p.texteDoux),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _Porte(
              titre: 'Dettes et prêts',
              texte: patrimoine.jeDois == 0 && patrimoine.onMeDoit == 0
                  ? (d.dettes.isEmpty ? 'Ce que tu dois, ce qu’on te doit.' : 'Plus aucune dette.')
                  : [if (patrimoine.jeDois > 0) 'Tu dois ${context.f(patrimoine.jeDois)}', if (patrimoine.onMeDoit > 0) 'on te doit ${context.f(patrimoine.onMeDoit)}'].join(', ').phrase,
              surAppui: () => ouvrirDettes(context),
              dessin: const PastilleIcone('dette', taille: 52),
            ),
            const SizedBox(height: 12),
            _Porte(
              titre: 'Tontines',
              texte: tontine == null ? 'Tes cotisations et le jour de ta cagnotte.' : '${tontine.tontine.nom}. ${tontine.aRecu ? 'Tu as eu ta cagnotte.' : 'Ton tour\u00A0: le ${dateCourte(tontine.monTour)}.'}',
              surAppui: () => ouvrirTontines(context),
              dessin: tontine == null
                  ? const PastilleIcone('cercle', taille: 52)
                  : CercleTontine(parts: tontine.tontine.parts, tour: tontine.tourEnCours(etat.maintenant), monTour: tontine.tontine.monTour, taille: 62),
            ),
            const SizedBox(height: 12),
            _Porte(
              titre: 'La machine à remonter le mois',
              texte: resumeCoupDur(d, etat.maintenant),
              surAppui: () => ouvrirMachine(context, coupDur: true),
              dessin: const PastilleIcone('machine', taille: 52),
            ),
            const SizedBox(height: 12),
            _Porte(
              titre: 'Et si…',
              texte: 'Un loyer plus cher, une moto, un salaire perdu\u00A0: essaie avant de décider.',
              surAppui: () => ouvrirEtSi(context),
              dessin: const PastilleIcone('essai', taille: 52),
            ),
            const SizedBox(height: 130),
          ]),
        ),
      ],
    );
  }
}

extension on String {
  String get phrase => '${majuscule(this)}.';
}

/// Les calebasses du mois, toutes ensemble : le niveau se voit avant de se lire.
class _Calebasses extends StatelessWidget {
  const _Calebasses(this.bilan);
  final Bilan bilan;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final vues = [for (final e in bilan.calebasses) if (!e.calebasse.archivee && e.prevu > 0) e];
    final reste = vues.fold(0, (s, e) => s + (e.reste > 0 ? e.reste : 0));
    return Carte(
      surAppui: () => ouvrirCalebasses(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('Mes calebasses', style: manrope(18, graisse: 760, couleur: p.texte))),
            Icon(Icons.chevron_right_rounded, color: p.texteDoux),
          ]),
          const SizedBox(height: 2),
          Text(
            bilan.nonReparti > 0 ? '${context.f(reste)} dedans, ${context.f(bilan.nonReparti)} à répartir' : '${context.f(reste)} dedans jusqu’à la paie',
            style: manrope(13.5, graisse: 600, couleur: p.texteDoux),
          ),
          if (vues.isNotEmpty) ...[
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, c) {
                  const taille = 46.0, ecart = 8.0;
                  final place = ((c.maxWidth + ecart) / (taille + ecart)).floor();
                  final montrees = vues.take(place).toList();
                  return Row(children: [
                    for (final (i, e) in montrees.indexed)
                      Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : ecart), child: CalebasseLiquide(niveau: e.niveau, alerte: e.enAlerte, taille: taille)),
                  ]);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// La pochette s'entrouvre sous le doigt, puis la liste s'ouvre.
class _Fiches extends StatefulWidget {
  const _Fiches();

  @override
  State<_Fiches> createState() => _FichesState();
}

class _FichesState extends State<_Fiches> {
  bool _ouverte = false;

  Future<void> _ouvrir() async {
    setState(() => _ouverte = true);
    if (!context.calme) await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    ouvrirFiches(context);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) setState(() => _ouverte = false);
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final suivis = [for (final f in etat.donnees.fiches) SuiviFiche(f, etat.livre)]..sort((a, b) => a.fiche.mois.compareTo(b.fiche.mois));
    final manque = suivis.where((s) => s.etat == EtatFiche.partielle).firstOrNull;
    final prochaine = suivis.where((s) => s.etat == EtatFiche.attendue).firstOrNull;
    final texte = suivis.isEmpty
        ? 'Recopie ton bulletin une fois\u00A0: $nomApp suit ton brut, tes retenues et ton net.'
        : manque != null
            ? 'Il manque ${context.f(manque.reste)} sur ${moisEtAnnee(manque.fiche.mois)}.'
            : prochaine != null
                ? '${context.f(prochaine.net)} attendus le ${dateCourte(prochaine.fiche.prevueLe)}.'
                : '${suivis.length} ${pluriel(suivis.length, 'fiche')}, tout est reçu.';
    return Carte(
      surAppui: _ouvrir,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fiches de paie', style: manrope(18, graisse: 760, couleur: p.texte)),
                const SizedBox(height: 4),
                Text(texte, style: manrope(13.5, graisse: 600, couleur: manque == null ? p.texteDoux : p.piment, hauteur: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Dossier(ouvert: _ouverte, taille: 84),
        ],
      ),
    );
  }
}

class _Porte extends StatelessWidget {
  const _Porte({required this.titre, required this.texte, required this.surAppui, required this.dessin, this.suite});

  final String titre;
  final String texte;
  final VoidCallback surAppui;
  final Widget dessin;
  final Widget? suite;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Carte(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      surAppui: surAppui,
      child: Row(
        children: [
          SizedBox(width: 62, child: Center(child: dessin)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: manrope(16.5, graisse: 740, couleur: p.texte)),
                const SizedBox(height: 2),
                Text(texte, style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4)),
                if (suite != null) ...[const SizedBox(height: 8), suite!],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.texteDoux),
        ],
      ),
    );
  }
}
