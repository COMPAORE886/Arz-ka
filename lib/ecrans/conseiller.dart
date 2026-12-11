/// Le conseiller : où tu en es en cinq appuis, par quoi commencer, et des réponses à tes questions.
/// Des règles écrites, calculées sur le téléphone : ni intelligence artificielle, ni conseil de placement.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/montant.dart';
import '../domaine/analyses.dart';
import '../domaine/calculs.dart';
import '../domaine/conseiller.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/questions.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'calebasses.dart';
import 'carnet.dart';
import 'coquille.dart';
import 'dettes.dart';
import 'fiches.dart';
import 'objectifs.dart';
import 'saisie.dart';
import 'sauvegarde.dart';
import 'suivi.dart';
import 'tontines.dart';

void ouvrirConseiller(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranConseiller()));

class EcranConseiller extends StatefulWidget {
  const EcranConseiller({super.key});

  @override
  State<EcranConseiller> createState() => _EcranConseillerState();
}

class _EcranConseillerState extends State<EcranConseiller> {
  Question? _ouvert;
  bool _tous = false;

  /// Rejouer six mois de notes prend du temps : on ne le refait que si les données changent.
  (Donnees, DateTime, bool, Sante, List<(DateTime, int)>)? _cache;

  (Sante, List<(DateTime, int)>) _calculer(EtatApp etat, bool masque) {
    final auj = jour(etat.maintenant), c = _cache;
    if (c != null && identical(c.$1, etat.donnees) && c.$2 == auj && c.$3 == masque) return (c.$4, c.$5);
    final sante = Sante.de(etat.donnees, etat.maintenant, f: context.f);
    final points = chemin(etat.donnees, etat.maintenant);
    _cache = (etat.donnees, auj, masque, sante, points);
    return (sante, points);
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final (sante, points) = _calculer(etat, context.masque);
    final tous = conseils(etat.donnees, etat.maintenant, f: context.f, tous: true);
    final actifs = conseils(etat.donnees, etat.maintenant, f: context.f);
    final ranges = tous.length - actifs.length;
    final cles = {for (final c in actifs) c.cle};
    final total = sante.total;
    return Scaffold(
      appBar: AppBar(title: const Text('Ton conseiller')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Column(children: [
              Semantics(
                label: total == null ? 'Pas encore de note' : 'Ta note\u00A0: $total sur 100',
                child: FleurSante(
                  [for (final a in sante.appuis) a.points],
                  taille: 232,
                  centre: ExcludeSemantics(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(total == null ? '…' : '$total', textScaler: TextScaler.noScaling, style: fraunces(50, graisse: 640, couleur: p.texte, hauteur: 1)),
                      Text('sur 100', textScaler: TextScaler.noScaling, style: manrope(12.5, graisse: 620, couleur: p.texteDoux)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(sante.mot, textAlign: TextAlign.center, style: manrope(23, graisse: 790, couleur: p.texte, espacement: -0.4)),
              const SizedBox(height: 4),
              Text(
                total == null
                    ? '$nomApp te connaît trop peu pour une note juste. Continue de noter\u00A0: elle arrive avec ton premier mois complet.'
                    : 'Cinq appuis de vingt points. Touche-les pour voir comment ils se comptent.',
                textAlign: TextAlign.center,
                style: manrope(14, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          for (final a in sante.appuis)
            _LigneAppui(a, ouvert: _ouvert == a.question, surAppui: () => setState(() => _ouvert = _ouvert == a.question ? null : a.question)),
          if (points.length >= 2) ...[
            const TitreSection('Ton chemin'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Carte(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  LigneSante(points),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Text('La même note, recalculée la veille de chaque paie avec ce $queApp savait ce jour-là.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.45)),
                  ),
                ]),
              ),
            ),
          ],
          const TitreSection('Par quoi commencer'),
          if (actifs.isEmpty) Vide(ranges == 0 ? 'Rien à signaler. Continue comme ça, je regarde tes chiffres à chaque ouverture.' : 'Plus rien pour aujourd’hui.'),
          for (final c in _tous ? tous : actifs) _CarteConseil(c, key: ValueKey(c.cle), range: !cles.contains(c.cle)),
          if (ranges > 0)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _tous = !_tous),
                  child: Text(_tous ? 'Cacher ceux que j’ai rangés' : 'Revoir ${ranges == 1 ? 'celui que j’ai rangé' : 'les $ranges que j’ai rangés'}'),
                ),
              ),
            ),
          const TitreSection('Pose ta question'),
          for (final (icone, titre, detail, ouvrir) in <(IconData, String, String, void Function(BuildContext))>[
            (Icons.shopping_bag_rounded, 'Est-ce que je peux me l’offrir\u00A0?', 'Le vrai prix, une fois payé ce qui est promis', _demanderAchat),
            (Icons.event_available_rounded, 'Quand pourrai-je me l’offrir\u00A0?', 'La date, selon ce que tu mets de côté', _demanderQuand),
            (Icons.savings_rounded, 'Combien mettre de côté\u00A0?', 'Ce que même ton mois le plus serré laissait', _direMise),
            (Icons.handshake_rounded, 'Par quelle dette commencer\u00A0?', 'Celle qui te coûte le plus cher', _direDettes),
            (Icons.local_cafe_rounded, 'Combien me coûte cette habitude\u00A0?', 'Par mois, par an, et si tu la réduis', _direHabitude),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: p.miel.withValues(alpha: p.sombre ? 0.18 : 0.22), borderRadius: BorderRadius.circular(15)),
                child: Icon(icone, size: 22, color: p.sombre ? p.miel : p.mielProfond),
              ),
              title: Text(titre, style: manrope(15.5, graisse: 670, couleur: p.texte)),
              subtitle: Text(detail, style: manrope(13, couleur: p.texteDoux, hauteur: 1.35)),
              trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
              onTap: () => ouvrir(context),
            ),
          const TitreSection('Des repères simples'),
          for (final (titre, texte) in _reperes)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '$titre  ', style: manrope(14.5, graisse: 730, couleur: p.texte)),
                TextSpan(text: texte),
              ], style: manrope(14, couleur: p.texteDoux, hauteur: 1.5))),
            ),
          const Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 14), child: Frise()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Ce conseiller suit des règles écrites, calculées sur ton téléphone. Ce n’est pas une intelligence artificielle, et il ne conseille aucun placement. Pour un crédit ou un contrat, parle aussi à quelqu’un du métier.',
              style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

const _reperes = [
  ('Paie-toi d’abord.', 'Ce que tu mets de côté le jour de la paie ne manque à personne. Ce qu’on garde pour la fin du mois n’arrive jamais.'),
  ('Le matelas avant le projet.', 'Un mois de dépenses d’avance évite d’emprunter à la première panne. Le projet vient juste après.'),
  ('La dette chère en premier.', 'Continue les mensualités de toutes, et mets le petit plus sur celle qui a le taux le plus haut.'),
  ('Un prix se lit en jours de travail.', 'Avant d’acheter, demande-toi si l’objet vaut les jours qu’il te coûte.'),
];

// ————— Les appuis —————

class _LigneAppui extends StatelessWidget {
  const _LigneAppui(this.appui, {required this.ouvert, required this.surAppui});
  final Appui appui;
  final bool ouvert;
  final VoidCallback surAppui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final points = appui.points;
    final couleur = points == null ? p.filet : p.serieBissap;
    final regle = !ouvert
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Comment ça compte\u00A0: ${appui.regle}', style: manrope(13, graisse: 560, couleur: p.texte, hauteur: 1.45)),
          );
    return Semantics(
      button: true,
      expanded: ouvert,
      child: InkWell(
        onTap: surAppui,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 14, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DeuxBouts(
                  Text(appui.question.libelle, style: manrope(15, graisse: 690, couleur: p.texte)),
                  Text(points == null ? 'pas encore' : '$points sur 20', style: manrope(13, graisse: 660, couleur: p.texteDoux)),
                ),
                const SizedBox(height: 7),
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 7,
                      child: Stack(children: [
                        Positioned.fill(child: ColoredBox(color: p.surfaceRelevee)),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: (points ?? 0) / 20),
                          duration: context.calme ? Duration.zero : const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, t, _) => FractionallySizedBox(widthFactor: t, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(4)))),
                        ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(appui.phrase, style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4)),
                // Sans animation, pas d'AnimatedSize : avec une durée nulle, il se modifie pendant sa propre mise en page.
                if (context.calme) regle else AnimatedSize(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, alignment: Alignment.topLeft, child: regle),
              ]),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: ouvert ? 0.5 : 0,
              duration: context.calme ? Duration.zero : const Duration(milliseconds: 260),
              child: Icon(Icons.expand_more_rounded, color: p.texteDoux),
            ),
          ]),
        ),
      ),
    );
  }
}

// ————— Les conseils —————

(IconData, Color) _visageDuTon(Palette p, Ton ton) => switch (ton) {
      Ton.attention => (Icons.error_outline_rounded, p.piment),
      Ton.bien => (Icons.thumb_up_alt_rounded, p.nere),
      Ton.info => (Icons.lightbulb_outline_rounded, p.sombre ? p.miel : p.mielProfond),
    };

/// Ouvre ce que le conseil propose, déjà rempli.
Future<void> suivreConseil(BuildContext context, Conseil c) async {
  final etat = PorteeEtat.lire(context);
  switch (c.geste) {
    case null:
      return;
    case Geste.voirCalebasses:
      ouvrirCalebasses(context);
    case Geste.ajusterCalebasse:
      final x = etat.calebasse(c.id);
      if (x == null) return;
      final avant = x.prevu;
      if (await agir(context, () => etat.enregistrerCalebasse(x.copyWith(prevu: c.montant))) && context.mounted) {
        annoncer(context, '«\u00A0${x.nom}\u00A0»\u00A0: ${context.f(c.montant!)} à partir de la prochaine paie.', action: 'Annuler', surAction: () => etat.enregistrerCalebasse(x.copyWith(prevu: avant)));
      }
    case Geste.voirAVenir:
      ouvrirAVenir(context);
    case Geste.voirCalendrier:
      CoquilleState.rejoindre(context, Onglet.calendrier, jour: c.date);
    case Geste.creerEcheance:
      await ouvrirEcheance(context, libelle: c.libelle, montant: c.montant, debut: c.date, rythme: c.rythme, calebasseId: c.id);
    case Geste.creerObjectif:
      await ouvrirObjectif(context, nom: c.libelle, cible: c.montant, pour: c.date);
    case Geste.voirObjectifs:
      ouvrirObjectifs(context);
    case Geste.voirDettes:
      ouvrirDettes(context);
    case Geste.voirTontines:
      ouvrirTontines(context);
    case Geste.voirDepenses:
      CoquilleState.rejoindre(context, Onglet.depenses, vue: VueSuivi.depenses);
    case Geste.voirFiche:
      await ouvrirDetailFiche(context, c.id!);
    case Geste.sauvegarder:
      ouvrirSauvegarde(context);
  }
}

class _CarteConseil extends StatelessWidget {
  const _CarteConseil(this.conseil, {super.key, required this.range});
  final Conseil conseil;

  /// Mis de côté par la personne : on le montre en retrait, avec de quoi le reprendre.
  final bool range;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final c = conseil;
    final (icone, couleur) = _visageDuTon(p, c.ton);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Carte(
        couleur: c.ton == Ton.attention && !range ? Color.alphaBlend(p.piment.withValues(alpha: p.sombre ? 0.12 : 0.06), p.surface) : null,
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icone, color: range ? p.texteDoux : couleur, size: 23),
            const SizedBox(width: 12),
            Expanded(child: Text(c.titre, style: manrope(16, graisse: 740, couleur: range ? p.texteDoux : p.texte, hauteur: 1.3, espacement: -0.1))),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(35, 6, 4, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!range) ...[
                Text(c.pourquoi, style: manrope(14, couleur: p.texte, hauteur: 1.48)),
                const SizedBox(height: 8),
              ],
              Text(c.base, style: manrope(12.5, graisse: 560, couleur: p.texteDoux, hauteur: 1.4)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 22, top: 4),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (c.bouton != null && !range) TextButton(onPressed: () => suivreConseil(context, c), child: Text(c.bouton!, style: const TextStyle(fontWeight: FontWeight.w700))),
              TextButton(
                onPressed: () async {
                  await etat.rangerConseil(c.cle, revenir: range);
                  if (!range && context.mounted) {
                    annoncer(context, 'Rangé pour trente jours.', action: 'Annuler', surAction: () => etat.rangerConseil(c.cle, revenir: true));
                  }
                },
                child: Text(range ? 'Le reprendre' : 'Plus tard', style: TextStyle(color: p.texteDoux)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Le premier conseil et la note, pour « Mon mois ».
class ConseilDuMoment extends StatelessWidget {
  const ConseilDuMoment({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final sante = Sante.de(etat.donnees, etat.maintenant, f: context.f);
    final tous = conseils(etat.donnees, etat.maintenant, f: context.f);
    // L'accueil affiche déjà ces deux-là dans ses bandeaux.
    final c = tous.where((c) => c.cle != 'non-reparti' && c.cle != 'sauvegarde').firstOrNull;
    final total = sante.total;
    if (c == null && total == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Carte(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 10),
        surAppui: () => ouvrirConseiller(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Semantics(
              label: total == null ? null : 'Ta note\u00A0: $total sur 100',
              child: FleurSante(
                [for (final a in sante.appuis) a.points],
                taille: 74,
                centre: ExcludeSemantics(child: Text(total == null ? '…' : '$total', textScaler: TextScaler.noScaling, style: fraunces(20, graisse: 660, couleur: p.texte))),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c != null
                    ? 'Le conseil du moment'
                    : tous.isEmpty
                    ? 'Rien ne presse'
                    : 'Où tu en es', style: manrope(12.5, graisse: 680, couleur: p.texteDoux)),
                const SizedBox(height: 3),
                Text(c?.titre ?? sante.mot, style: manrope(16, graisse: 740, couleur: c?.ton == Ton.attention ? p.piment : p.texte, hauteur: 1.3, espacement: -0.1)),
              ]),
            ),
          ]),
          Wrap(children: [
            if (c != null && c.bouton != null) TextButton(onPressed: () => suivreConseil(context, c), child: Text(c.bouton!, style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => ouvrirConseiller(context), child: Text('Ouvrir le conseiller', style: TextStyle(color: p.texteDoux))),
          ]),
        ]),
      ),
    );
  }
}

// ————— Les questions —————

/// La réponse : un mot franc, le chiffre, ce qu'il veut dire, et d'après quoi.
class _Reponse extends StatelessWidget {
  const _Reponse({required this.question, required this.titre, this.ton = Ton.info, this.valeur, this.milieu = const [], required this.phrases, required this.base, this.gestes = const []});

  final String question;
  final String titre;
  final Ton ton;
  final int? valeur;
  final List<Widget> milieu;
  final List<String> phrases;
  final String base;
  final List<(String, VoidCallback)> gestes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icone, couleur) = _visageDuTon(p, ton);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(question, style: manrope(14, graisse: 640, couleur: p.texteDoux)),
        const SizedBox(height: 10),
        if (valeur != null) FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(valeur!, taille: 44)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icone, color: couleur)),
          const SizedBox(width: 10),
          Expanded(child: Semantics(header: true, liveRegion: true, child: Text(titre, style: manrope(20, graisse: 770, couleur: p.texte, hauteur: 1.25, espacement: -0.3)))),
        ]),
        ...milieu,
        for (final t in phrases) Padding(padding: const EdgeInsets.only(top: 10), child: Text(t, style: manrope(14.5, couleur: p.texte, hauteur: 1.5))),
        const SizedBox(height: 14),
        Text(base, style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.45)),
        for (final (i, (nom, faire)) in gestes.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 18 : 8),
            child: i == 0 ? FilledButton(onPressed: faire, child: Text(nom, textAlign: TextAlign.center)) : OutlinedButton(onPressed: faire, child: Text(nom, textAlign: TextAlign.center)),
          ),
      ]),
    );
  }
}

String _enJours(int dixiemes) => '${enDixiemes(dixiemes)} ${dixiemes < 20 ? 'jour' : 'jours'} de travail';

Future<void> _demanderAchat(BuildContext context) async {
  final prix = await demanderMontant(context, titre: 'Ça coûte combien\u00A0?', bouton: 'Voir la réponse');
  if (prix == null || !context.mounted) return;
  final page = context;
  await ouvrirFeuille<void>(context, (context) {
    final etat = PorteeEtat.de(context);
    final a = avisAchat(etat.donnees, etat.maintenant, prix);
    final paie = dateCourte(a.paie), libre = math.max(0, a.libre);
    void fermerPuis(VoidCallback f) {
      Navigator.pop(context);
      f();
    }

    final plusTard = [
      ('En faire un objectif', () => fermerPuis(() => ouvrirObjectif(page, cible: prix))),
      ('Y repenser le jour de la paie', () => fermerPuis(() => ouvrirNote(page, date: a.paie, genre: GenreNote.depense))),
    ];
    return _Reponse(
      question: 'Est-ce que je peux me l’offrir\u00A0?',
      valeur: prix,
      ton: switch (a.avis) { Avis.oui => Ton.bien, Avis.prudence => Ton.info, Avis.attendre => Ton.attention },
      titre: switch (a.avis) { Avis.oui => 'Oui, sans toucher au reste.', Avis.prudence => 'Oui, en te serrant un peu.', Avis.attendre => 'Mieux vaut attendre la paie.' },
      phrases: [
        switch (a.avis) {
          Avis.oui => 'Une fois payé tout ce qui est promis avant le $paie, tu as ${context.f(libre)} de libre. Il t’en resterait ${context.f(libre - prix)}.',
          Avis.prudence => '${libre == 0 ? 'Rien n’est vraiment libre' : 'Seuls ${context.f(libre)} sont libres'} avant le $paie\u00A0: le reste viendrait de ton quotidien. Ta part du jour passerait de ${context.f(a.partAvant)} à ${context.f(a.partApres)}.',
          Avis.attendre => '${libre == 0 ? 'Tout ton argent est déjà promis' : 'Tu n’as que ${context.f(libre)} de libre'} avant le $paie. L’acheter maintenant prendrait sur le loyer, les factures ou la nourriture.',
        },
        if (a.dixiemesDeJour != null && a.dixiemesDeJour! > 0) 'Ce prix, c’est ${_enJours(a.dixiemesDeJour!)}.',
      ],
      base: 'Libre\u00A0: tes comptes courants, moins ce que gardent tes calebasses, les échéances d’avant la paie et l’argent réservé à tes objectifs.',
      gestes: a.avis == Avis.attendre ? plusTard : [('Noter cette dépense', () => fermerPuis(() => ouvrirSaisie(page))), plusTard.first],
    );
  });
}

Future<void> _demanderQuand(BuildContext context) async {
  final prix = await demanderMontant(context, titre: 'La somme à réunir', bouton: 'Voir la date');
  if (prix == null || !context.mounted) return;
  await ouvrirFeuille<void>(context, (_) => _Quand(prix, context));
}

class _Quand extends StatefulWidget {
  const _Quand(this.prix, this.page);
  final int prix;
  final BuildContext page;

  @override
  State<_Quand> createState() => _QuandState();
}

class _QuandState extends State<_Quand> {
  late final _etat = PorteeEtat.lire(context);
  late final _mise = miseDeCote(_etat.donnees, _etat.maintenant);
  late final int _pas = widget.prix >= 200000 ? 5000 : widget.prix >= 20000 ? 1000 : 500;
  late final int _max = math.max(_pas * 2, (widget.prix + _pas - 1) ~/ _pas * _pas);
  late int _parMois = _arrondir(math.max(_mise?.proposee ?? 0, widget.prix ~/ 12));

  int _arrondir(int v) => (v ~/ _pas * _pas).clamp(_pas, _max);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = moisPourReunir(widget.prix, _parMois)!;
    final date = plusMois(_etat.maintenant, n);
    final serre = _mise != null && _parMois > _mise.proposee;
    final jours = enJoursDeTravail(_etat.donnees, _etat.maintenant, widget.prix);
    return _Reponse(
      question: 'Quand pourrai-je me l’offrir\u00A0?',
      valeur: widget.prix,
      ton: serre ? Ton.info : Ton.bien,
      titre: 'En ${moisEtAnnee(date)}, dans $n mois.',
      milieu: [
        Curseur('De côté chaque mois', _parMois, _pas, _max, _pas, context.f(_parMois), (v) => setState(() => _parMois = _arrondir(v))),
        ExcludeSemantics(
          // Une graine par mois : on voit le temps raccourcir quand on met un peu plus.
          child: Wrap(spacing: 4, runSpacing: 4, children: [
            for (var i = 0; i < math.min(n, 60); i++) Container(width: 10, height: 10, decoration: BoxDecoration(color: i == n - 1 ? p.bissapPlein : p.serieMiel, borderRadius: BorderRadius.circular(5))),
          ]),
        ),
      ],
      phrases: [
        if (_mise != null && _mise.proposee > 0)
          serre
              ? 'C’est plus que ${context.f(_mise.proposee)}, ce que ton mois le plus serré laissait. Faisable, mais pas tous les mois.'
              : 'Même ton mois le plus serré laissait ${context.f(_mise.proposee)}\u00A0: tu peux tenir cette date.',
        if (jours != null && jours > 0) 'Ce prix, c’est ${_enJours(jours)}.',
      ],
      base: _mise == null ? 'Avec deux mois complets dans $nomApp, je pourrai te dire si cette somme est tenable.' : 'D’après tes ${_mise.nombreDeMois} derniers mois civils complets.',
      gestes: [
        ('Créer l’objectif', () {
          Navigator.pop(context);
          ouvrirObjectif(widget.page, cible: widget.prix, pour: date);
        }),
      ],
    );
  }
}

Future<void> _direMise(BuildContext context) => ouvrirFeuille<void>(context, (feuille) {
      final etat = PorteeEtat.de(feuille);
      const question = 'Combien mettre de côté\u00A0?';
      final m = miseDeCote(etat.donnees, etat.maintenant);
      if (m == null) {
        return const _Reponse(question: question, titre: 'Encore un peu de patience.', phrases: ['Il me faut deux mois civils complets pour répondre avec tes vrais chiffres.'], base: 'En attendant, même une petite somme le jour de la paie est un bon début.');
      }
      final rouge = m.serre.excedent <= 0;
      void objectif() {
        Navigator.pop(feuille);
        ouvrirObjectif(context, nom: 'Coup dur', cible: (m.depenses + 4999) ~/ 5000 * 5000, icone: 'cauri');
      }

      if (m.proposee <= 0) {
        return _Reponse(
          question: question,
          ton: Ton.attention,
          titre: 'Rien que je puisse promettre.',
          phrases: ['Tes mois finissent presque à zéro. Avant de mettre de côté, cherche la calebasse qui déborde\u00A0: c’est là que se trouve la place.'],
          base: 'D’après tes ${m.nombreDeMois} derniers mois civils complets.',
          gestes: [('Voir mes dépenses', () => CoquilleState.rejoindre(feuille, Onglet.depenses, vue: VueSuivi.depenses))],
        );
      }
      final mois = moisPourReunir(m.depenses, m.proposee)!;
      return _Reponse(
        question: question,
        valeur: m.proposee,
        ton: Ton.bien,
        titre: 'Par mois, dès le jour de la paie.',
        phrases: [
          rouge
              ? 'En ${moisEtAnnee(m.serre.mois)}, tu as dépensé plus que tu n’as reçu. Je vise donc bas\u00A0: le quart de ce que laisse un mois ordinaire.'
              : 'Même ${moisEtAnnee(m.serre.mois)}, ton mois le plus serré, laissait ${feuille.f(m.serre.excedent)}.',
          'En un an, cela fait ${feuille.f(m.proposee * 12)}. Et en $mois mois, tu as un mois entier de dépenses d’avance.',
        ],
        base: 'D’après tes ${m.nombreDeMois} derniers mois civils complets\u00A0: ce que tu as reçu moins ce que tu as dépensé.',
        gestes: [('Créer l’objectif «\u00A0Coup dur\u00A0»', objectif)],
      );
    });

Future<void> _direDettes(BuildContext context) => ouvrirFeuille<void>(context, (feuille) {
      final etat = PorteeEtat.de(feuille);
      final p = feuille.palette;
      const question = 'Par quelle dette commencer\u00A0?';
      final ordre = ordreDesDettes(etat.donnees);
      if (ordre.isEmpty) {
        return const _Reponse(question: question, ton: Ton.bien, titre: 'Aucune\u00A0: tu ne dois rien.', phrases: ['C’est l’un de tes meilleurs appuis.'], base: 'D’après les dettes notées dans $nomApp.');
      }
      final premiere = ordre.first, chere = premiere.dette.tauxAnnuel > 0;
      final seule = ordre.length == 1;
      return _Reponse(
        question: question,
        titre: seule ? '${premiere.dette.avec}\u00A0: c’est ta seule dette.' : 'Par ${premiere.dette.avec}.',
        milieu: [
          const SizedBox(height: 10),
          for (final (i, s) in ordre.take(6).indexed)
            InkWell(
              onTap: () {
                Navigator.pop(feuille);
                ouvrirDetailDette(context, s.dette.id);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  SizedBox(width: 30, child: Text('${i + 1}', style: fraunces(22, couleur: i == 0 ? p.bissap : p.texteDoux))),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.dette.avec, style: manrope(15, graisse: 670, couleur: p.texte)),
                      Text(s.dette.tauxAnnuel > 0 ? '${pourcent(s.dette.tauxAnnuel)} d’intérêts par an' : 'Sans intérêts', style: manrope(12.5, couleur: p.texteDoux)),
                    ]),
                  ),
                  Text(feuille.f(s.reste), style: fraunces(16, couleur: p.texte)),
                ]),
              ),
            ),
        ],
        phrases: [
          if (!seule) chere ? 'C’est elle qui te coûte le plus cher chaque mois. Continue les mensualités des autres, et mets tout ce que tu as en plus sur celle-ci.' : 'Aucune ne te coûte d’intérêts. Finis d’abord la plus petite\u00A0: une dette de moins, et de la place pour la suivante.',
          if (chere) 'Avant de payer en avance, demande si c’est accepté et s’il y a des frais.',
        ],
        base: 'Du taux le plus haut au plus bas\u00A0; à taux égal, la plus petite d’abord.',
        gestes: [
          ('Ouvrir cette dette', () {
            Navigator.pop(feuille);
            ouvrirDetailDette(context, premiere.dette.id);
          }),
        ],
      );
    });

Future<void> _direHabitude(BuildContext context) => ouvrirFeuille<void>(context, (_) => _Habitude(context));

class _Habitude extends StatefulWidget {
  const _Habitude(this.page);
  final BuildContext page;

  @override
  State<_Habitude> createState() => _HabitudeState();
}

class _HabitudeState extends State<_Habitude> {
  late final _etat = PorteeEtat.lire(context);
  late final _siennes = habitudesChiffrees(_etat.donnees, _etat.maintenant).take(8).toList();
  late Habitude? _choisie = _siennes.firstOrNull;
  late int _prix = _choisie?.prix ?? 500;
  late int _fois = _choisie?.foisParSemaine ?? 5;

  @override
  Widget build(BuildContext context) {
    final cout = coutHabitude(_prix, _fois);
    final h = _choisie;
    final gain = h == null ? 0 : coutHabitude(h.prix, h.foisParSemaine).parAn - cout.parAn;
    final jours = enJoursDeTravail(_etat.donnees, _etat.maintenant, cout.parAn);
    return _Reponse(
      question: 'Combien me coûte cette habitude\u00A0?',
      valeur: cout.parAn,
      titre: 'Par an, soit ${context.f(cout.parMois)} par mois.',
      milieu: [
        if (_siennes.isNotEmpty) ...[
          const SizedBox(height: 10),
          ChoixPuces<Habitude?>(
            valeurs: [..._siennes, null],
            choisie: h,
            libelle: (x) => x?.nom ?? 'Autre chose',
            surChoix: (x) => setState(() {
              _choisie = x;
              if (x == null) return;
              _prix = x.prix;
              _fois = x.foisParSemaine;
            }),
          ),
        ],
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Le prix, à chaque fois',
          valeur: context.f(_prix),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Le prix, à chaque fois', initial: _prix);
            if (v != null) setState(() => _prix = v);
          },
        ),
        Curseur('Par semaine', _fois, 1, math.max(14, h?.foisParSemaine ?? 0), 1, '$_fois fois', (v) => setState(() => _fois = v)),
      ],
      phrases: [
        if (gain > 0) 'Au lieu de ${h!.foisParSemaine} fois par semaine, tu garderais ${context.f(gain)} par an.',
        if (jours != null && jours > 0) 'Une année de cette habitude, c’est ${_enJours(jours)}. À toi de voir si elle les vaut.',
      ],
      base: h == null ? 'Une année compte cinquante-deux semaines.' : 'Prix moyen et rythme d’après tes 90 derniers jours\u00A0; une année compte cinquante-deux semaines.',
      gestes: [
        if (gain > 0)
          ('Mettre cette différence sur un objectif', () {
            Navigator.pop(context);
            ouvrirObjectif(widget.page, cible: gain, pour: plusMois(_etat.maintenant, 12));
          }),
      ],
    );
  }
}
