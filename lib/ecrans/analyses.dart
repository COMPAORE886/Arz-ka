/// Analyses : ce qui est resté, où c'est parti, ce qui change, et de quoi le vérifier.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../domaine/analyses.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'operations.dart';
import 'rapports.dart';

class EcranAnalyses extends StatefulWidget {
  const EcranAnalyses({super.key, this.selecteur});

  final Widget? selecteur;

  @override
  State<EcranAnalyses> createState() => _EcranAnalysesState();
}

/// Les chiffres d'une durée, calculés une fois.
class _Vue {
  _Vue(this.donnees, this.duree, this.aujourdhui, DateTime maintenant)
      : periode = Periode.de(duree, donnees, maintenant),
        observations = observer(donnees, duree, maintenant) {
    ici = Synthese(donnees, periode, maintenant);
    precedente = periode.precedente(duree, donnees, maintenant);
    final avant = Synthese(donnees, precedente, maintenant);
    final connue = avant.premiereDonnee;
    // Comparer avec un temps où Arzèka n'existait pas donnerait un faux progrès.
    this.avant = avant.nombre > 0 && connue != null && !connue.isAfter(precedente.debut) ? avant : null;
  }

  final Donnees donnees;
  final Duree duree;
  final DateTime aujourdhui;
  final Periode periode;
  final List<Observation> observations;
  late final Synthese ici;
  late final Periode precedente;
  late final Synthese? avant;
}

/// Un mois, ou un trimestre quand il y a trop de mois pour l'écran.
class _Tranche {
  _Tranche(this.mois);
  final List<MoisDeSynthese> mois;

  int get revenus => mois.fold(0, (s, m) => s + m.revenus);
  int get depenses => mois.fold(0, (s, m) => s + m.depenses);
  int get excedent => revenus - depenses;
  String get etiquette => mois.length == 1 || mois.first.mois.month == mois.last.mois.month
      ? moisCourt(mois.first.mois)
      : 'T${(mois.first.mois.month + 2) ~/ 3} ${(mois.first.mois.year % 100).toString().padLeft(2, '0')}';
  String get nom => mois.length == 1 ? majuscule(moisEtAnnee(mois.first.mois)) : 'De ${moisEtAnnee(mois.first.mois)} à ${moisEtAnnee(mois.last.mois)}';

  static List<_Tranche> de(List<MoisDeSynthese> mois) {
    if (mois.length <= 14) return [for (final m in mois) _Tranche([m])];
    final t = <_Tranche>[];
    int rang(DateTime d) => d.year * 4 + (d.month - 1) ~/ 3;
    for (final m in mois) {
      if (t.isEmpty || rang(t.last.mois.last.mois) != rang(m.mois)) {
        t.add(_Tranche([m]));
      } else {
        t.last.mois.add(m);
      }
    }
    return t;
  }
}

class _EcranAnalysesState extends State<EcranAnalyses> {
  Duree _duree = Duree.cycle;
  _Vue? _vue;
  int? _tranche;
  int? _point;
  DateTime? _moisCalendrier;
  DateTime? _jour;
  bool _enTableau = false;
  bool _toutes = false;

  void _choisir(Duree d) => setState(() {
        _duree = d;
        _tranche = _point = null;
        _moisCalendrier = _jour = null;
        _toutes = false;
      });

  _Vue _calculer(EtatApp etat) {
    final aujourdhui = jour(etat.maintenant);
    final v = _vue;
    if (v != null && identical(v.donnees, etat.donnees) && v.duree == _duree && v.aujourdhui == aujourdhui) return v;
    return _vue = _Vue(etat.donnees, _duree, aujourdhui, etat.maintenant);
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final v = _calculer(etat);
    final s = v.ici;
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
              child: Row(children: [
                Expanded(child: Semantics(header: true, child: Text('Bilan', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6)))),
                IconButton(tooltip: 'Rapports et exports', icon: Icon(Icons.ios_share_rounded, color: p.texteDoux), onPressed: () => ouvrirRapports(context)),
              ]),
            ),
          ),
        ),
        if (widget.selecteur != null) SliverToBoxAdapter(child: widget.selecteur),
        SliverToBoxAdapter(
          child: ChoixPuces<Duree>(valeurs: Duree.values, choisie: _duree, libelle: (d) => d.libelle, surChoix: _choisir, defile: true, marges: const EdgeInsets.symmetric(horizontal: 20)),
        ),
        SliverToBoxAdapter(child: _entete(context, v)),
        if (s.nombre == 0)
          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 18), child: Vide('Aucune opération sur cette période. Choisis-en une plus longue, ou note tes premières dépenses.')))
        else ...[
          ..._riviere(context, etat, v),
          ..._remarques(context, v),
          ..._mois(context, v),
          ..._calendrier(context, v),
          ..._parCalebasse(context, etat, v),
        ],
        ..._patrimoine(context, etat),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  Widget _marge(Widget enfant, {double haut = 0}) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(20, haut, 20, 0), child: enfant));
  Widget _titre(String t, {String? action, VoidCallback? surAction}) => SliverToBoxAdapter(child: TitreSection(t, action: action, surAction: surAction));

  // ————— Ce qui est resté —————

  Widget _entete(BuildContext context, _Vue v) {
    final p = context.palette;
    final s = v.ici;
    final enCours = v.periode.enCours(PorteeEtat.de(context).maintenant);
    final connue = s.premiereDonnee;
    final partielle = connue != null && connue.isAfter(v.periode.debut);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.excedent >= 0 ? 'Gagné moins dépensé' : 'Dépensé de plus que gagné', style: manrope(13.5, graisse: 650, couleur: p.texteDoux)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Montant(s.excedent, taille: 50, signe: true, couleur: s.excedent < 0 && !enCours ? p.piment : p.texte)),
          const SizedBox(height: 4),
          Text(
            [
              majuscule(v.periode.jusqua(PorteeEtat.de(context).maintenant).libelle),
              if (enCours) 'pas encore terminé',
              if (partielle) '$nomApp connaît ton argent depuis le ${dateAvecAnnee(connue)}',
            ].join(' · '),
            style: manrope(13, couleur: p.texteDoux, hauteur: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _Flux('Revenus', s.revenus, v.avant?.revenus, p.serieIndigo)),
              const SizedBox(width: 12),
              Expanded(child: _Flux('Dépenses', s.depenses, v.avant?.depenses, p.serieMiel)),
            ],
          ),
          if (v.avant != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Comparé ${v.precedente.libelle}, la même durée.', style: manrope(12.5, couleur: p.texteDoux)),
            ),
        ],
      ),
    );
  }

  // ————— Où c'est parti —————

  List<Widget> _riviere(BuildContext context, EtatApp etat, _Vue v) {
    final p = context.palette;
    final s = v.ici;
    final genres = s.parGenre(etat.livre);
    final couleurs = {Genre.chargeFixe: p.serieIndigo, Genre.quotidien: p.serieMiel, Genre.engagement: p.serieBissap, Genre.imprevu: p.serieMauve};
    const noms = {Genre.chargeFixe: 'Charges fixes', Genre.quotidien: 'Quotidien', Genre.engagement: 'Engagements', Genre.imprevu: 'Imprévus'};
    final bras = [
      for (final g in couleurs.keys)
        if ((genres[g] ?? 0) + (g == Genre.imprevu ? genres[Genre.epargne] ?? 0 : 0) > 0)
          Bras(noms[g]!, genres[g]! + (g == Genre.imprevu ? genres[Genre.epargne] ?? 0 : 0), couleurs[g]!),
      if (s.excedent > 0) Bras('Gardé', s.excedent, p.serieNere),
    ];
    if (bras.isEmpty) return const [];
    final sources = [
      if (s.salaires > 0) Bras('Salaire', s.salaires, p.pyrogravure),
      if (s.revenus > s.salaires) Bras('Autres revenus', s.revenus - s.salaires, p.texteDoux),
      if (s.excedent < 0) Bras('Argent d’avant', -s.excedent, p.pyrogravure.withValues(alpha: 0.5)),
    ];
    return [
      _titre(s.revenus > 0 ? 'La rivière du salaire' : 'Où c’est parti'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sources.length > 1 || s.revenus == 0) ...[Legende([for (final x in sources) (x.couleur, x.nom)]), const SizedBox(height: 12)],
            RiviereSalaire(sources: sources, bras: bras),
            if (s.excedent > 0) ...[
              const SizedBox(height: 10),
              Text(
                s.epargnePlacee > 0
                    ? '«\u00A0Gardé\u00A0»\u00A0: ce que tu n’as pas consommé, dont ${context.f(s.epargnePlacee)} mis en épargne. La tontine et le capital d’une dette rendue en font partie.'
                    : '«\u00A0Gardé\u00A0»\u00A0: ce que tu n’as pas consommé. La tontine et le capital d’une dette rendue en font partie.',
                style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4),
              ),
            ],
          ],
        ),
      )),
    ];
  }

  // ————— Ce qu'Arzèka remarque —————

  List<Widget> _remarques(BuildContext context, _Vue v) {
    if (v.observations.isEmpty) return const [];
    final vues = _toutes ? v.observations : v.observations.take(3);
    return [
      _titre('Ce $queApp remarque', action: _toutes || v.observations.length <= 3 ? null : 'Tout voir', surAction: () => setState(() => _toutes = true)),
      SliverList.list(children: [for (final o in vues) _LigneObservation(o, v.periode)]),
    ];
  }

  // ————— Mois par mois —————

  List<Widget> _mois(BuildContext context, _Vue v) {
    final p = context.palette;
    final mois = v.ici.parMois;
    if (mois.length < 2) return const [];
    final tranches = _Tranche.de(mois);
    final choisie = _tranche == null || _tranche! >= tranches.length ? null : tranches[_tranche!];
    final point = _point == null || _point! >= mois.length ? null : mois[_point!];
    final enCours = mois.last.mois.year == v.aujourdhui.year && mois.last.mois.month == v.aujourdhui.month;
    return [
      _titre(tranches.length == mois.length ? 'Mois par mois' : 'Trimestre par trimestre',
          action: _enTableau ? 'En dessin' : 'En tableau', surAction: () => setState(() => _enTableau = !_enTableau)),
      if (_enTableau)
        _marge(_Tableau(mois))
      else ...[
        _marge(Carte(
          padding: const EdgeInsets.fromLTRB(10, 14, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(left: 8), child: Legende([(p.serieIndigo, 'Revenus'), (p.serieMiel, 'Dépenses')])),
              const SizedBox(height: 10),
              BarresParMois(
                etiquettes: [for (final t in tranches) t.etiquette],
                entrees: [for (final t in tranches) t.revenus],
                sorties: [for (final t in tranches) t.depenses],
                choisi: _tranche,
                surChoix: (i) => setState(() => _tranche = i),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Text(
                  choisie == null
                      ? 'Touche une barre pour lire ses chiffres.${enCours ? ' Le dernier mois n’est pas fini.' : ''}'
                      : '${choisie.nom}\u00A0: ${context.f(choisie.revenus)} gagnés, ${context.f(choisie.depenses)} dépensés, ${context.fSigne(choisie.excedent)}.',
                  style: manrope(13.5, graisse: choisie == null ? 500 : 620, couleur: choisie == null ? p.texteDoux : p.texte, hauteur: 1.4),
                ),
              ),
            ],
          ),
        )),
        _marge(haut: 12, Carte(
          padding: const EdgeInsets.fromLTRB(10, 14, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(left: 8), child: Text('L’argent sur tes comptes, en fin de mois', style: manrope(13.5, graisse: 680, couleur: p.texte))),
              const SizedBox(height: 8),
              LigneArgent([for (final m in mois) PointArgent(m.mois, m.tresorerieFin)], choisi: _point, surChoix: (i) => setState(() => _point = i)),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                child: Text(
                  point == null ? 'Épargne comprise, dettes non déduites.' : '${majuscule(moisEtAnnee(point.mois))}\u00A0: ${context.f(point.tresorerieFin)}.',
                  style: manrope(13.5, graisse: point == null ? 500 : 620, couleur: point == null ? p.texteDoux : p.texte),
                ),
              ),
            ],
          ),
        )),
      ],
    ];
  }

  // ————— Jour après jour —————

  List<Widget> _calendrier(BuildContext context, _Vue v) {
    final p = context.palette;
    if (v.ici.parJour.isEmpty) return const [];
    final premier = DateTime(v.periode.debut.year, v.periode.debut.month), dernier = DateTime(v.aujourdhui.year, v.aujourdhui.month);
    final mois = _moisCalendrier ?? dernier;
    final choisi = _jour;
    final total = v.ici.parJour.entries.where((e) => e.key.year == mois.year && e.key.month == mois.month).fold(0, (s, e) => s + e.value);
    void aller(int n) => setState(() {
          _moisCalendrier = DateTime(mois.year, mois.month + n);
          _jour = null;
        });
    return [
      _titre('Jour après jour'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
        child: Column(
          children: [
            Row(children: [
              IconButton(tooltip: 'Mois précédent', onPressed: mois.isAfter(premier) ? () => aller(-1) : null, icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                child: Column(children: [
                  Text(majuscule(moisEtAnnee(mois)), textAlign: TextAlign.center, style: manrope(14.5, graisse: 700, couleur: p.texte)),
                  Text('${context.f(total)} dépensés', style: manrope(12.5, couleur: p.texteDoux)),
                ]),
              ),
              IconButton(tooltip: 'Mois suivant', onPressed: mois.isBefore(dernier) ? () => aller(1) : null, icon: const Icon(Icons.chevron_right_rounded)),
            ]),
            CalendrierCauris(mois: mois, parJour: v.ici.parJour, aujourdhui: v.aujourdhui, choisi: choisi, surChoix: (d) => setState(() => _jour = d)),
            const SizedBox(height: 6),
            const EchelleCauris(),
            if (choisi != null)
              Row(children: [
                Expanded(
                  child: Text('${majuscule(dateLongue(choisi))}\u00A0: ${(v.ici.parJour[choisi] ?? 0) <= 0 ? 'rien dépensé' : context.f(v.ici.parJour[choisi]!)}.',
                      style: manrope(13.5, graisse: 620, couleur: p.texte)),
                ),
                if ((v.ici.parJour[choisi] ?? 0) > 0)
                  TextButton(onPressed: () => ouvrirOperations(context, Filtre(debut: choisi, fin: plusJours(choisi, 1)), titre: majuscule(dateLongue(choisi))), child: const Text('Voir')),
              ])
            else
              Text('Chaque cauri est une journée. Touche-en un.', style: manrope(12.5, couleur: p.texteDoux)),
          ],
        ),
      )),
    ];
  }

  // ————— Par calebasse —————

  List<Widget> _parCalebasse(BuildContext context, EtatApp etat, _Vue v) {
    final tri = [for (final e in v.ici.parCalebasse.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
    if (tri.isEmpty) return const [];
    return [
      _titre('Par calebasse'),
      SliverList.list(children: [
        for (final e in tri)
          BarreClassee(
            nom: etat.calebasse(e.key)?.nom ?? 'Sans calebasse',
            icone: iconeDe(etat.calebasse(e.key)?.icone ?? 'autre'),
            valeur: e.value,
            maximum: tri.first.value,
            detail: v.ici.depenses <= 0 ? null : '${(e.value * 100 / v.ici.depenses).round()}$fine%',
            surAppui: e.key == null ? null : () => ouvrirOperations(context, Filtre(calebasseId: e.key, debut: v.periode.debut, fin: v.periode.fin), titre: etat.calebasse(e.key)?.nom ?? 'Opérations'),
          ),
      ]),
    ];
  }

  // ————— Ce que tu possèdes —————

  List<Widget> _patrimoine(BuildContext context, EtatApp etat) {
    final p = context.palette;
    final x = Patrimoine(etat.donnees);
    final lignes = [
      ('Sur tes comptes', x.comptes),
      if (x.onMeDoit > 0) ('On te doit', x.onMeDoit),
      if (x.tontines != 0) (x.tontines > 0 ? 'Dans les tontines' : 'À rendre aux tontines', x.tontines),
      if (x.jeDois > 0) ('Tu dois', -x.jeDois),
    ];
    return [
      _titre('Ce que tu possèdes aujourd’hui'),
      _marge(Carte(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (nom, valeur) in lignes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: DeuxBouts(
                  Text(nom, style: manrope(14.5, couleur: p.texte)),
                  Text(context.f(valeur), style: fraunces(16, couleur: p.texte)),
                ),
              ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Frise(hauteur: 9)),
            DeuxBouts(
              Text('En tout', style: manrope(15.5, graisse: 750, couleur: p.texte)),
              Text(context.f(x.net), style: fraunces(22, couleur: x.net < 0 ? p.piment : p.texte)),
            ),
            if (lignes.length == 1) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Ajoute tes dettes, tes prêts et tes tontines dans le Plan pour un total complet.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4))),
          ],
        ),
      )),
    ];
  }
}

class _Flux extends StatelessWidget {
  const _Flux(this.titre, this.valeur, this.avant, this.couleur);
  final String titre;
  final int valeur;
  final int? avant;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = avant == null ? null : variation(avant!, valeur);
    return Carte(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Legende([(couleur, titre)]),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(context.f(valeur), style: fraunces(23, couleur: p.texte))),
          if (v != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(parRapportAAvant(v), style: manrope(12, graisse: 600, couleur: p.texteDoux))),
        ],
      ),
    );
  }
}

class _LigneObservation extends StatelessWidget {
  const _LigneObservation(this.o, this.periode);
  final Observation o;
  final Periode periode;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icone, couleur) = switch (o.ton) {
      Ton.attention => (Icons.error_outline_rounded, p.piment),
      Ton.bien => (Icons.eco_rounded, p.nere),
      Ton.info => (Icons.lightbulb_outline_rounded, p.sombre ? p.miel : p.mielProfond),
    };
    // Une observation cite des montants : en mode discret, seul son titre sans chiffre resterait lisible.
    if (context.masque) return Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 6), child: Text(montantCache, style: manrope(15, couleur: p.texteDoux)));
    return InkWell(
      onTap: o.calebasseId == null
          ? null
          : () => ouvrirOperations(context, Filtre(calebasseId: o.calebasseId, debut: periode.debut, fin: periode.fin), titre: PorteeEtat.lire(context).calebasse(o.calebasseId)?.nom ?? 'Opérations'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, size: 22, color: couleur),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.titre, style: manrope(15, graisse: 680, couleur: p.texte, hauteur: 1.3)),
                  const SizedBox(height: 2),
                  Text(o.base, style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
                ],
              ),
            ),
            if (o.calebasseId != null) Icon(Icons.chevron_right_rounded, color: p.texteDoux),
          ],
        ),
      ),
    );
  }
}

class _Tableau extends StatelessWidget {
  const _Tableau(this.mois);
  final List<MoisDeSynthese> mois;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tete = manrope(12, graisse: 700, couleur: p.texteDoux);
    Widget cellule(String t, TextStyle style, {bool droite = true}) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), child: Text(t, textAlign: droite ? TextAlign.end : TextAlign.start, style: style));
    return Carte(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: math.max(0, c.maxWidth)),
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder(horizontalInside: BorderSide(color: p.filet)),
              children: [
                TableRow(children: [cellule('Mois', tete, droite: false), cellule('Gagné', tete), cellule('Dépensé', tete), cellule('Écart', tete), cellule('Sur les comptes', tete)]),
                for (final m in mois.reversed)
                  TableRow(children: [
                    cellule(majuscule(moisEtAnnee(m.mois)), manrope(13.5, graisse: 620, couleur: p.texte), droite: false),
                    for (final v in [m.revenus, m.depenses]) cellule(context.f(v), fraunces(14, couleur: p.texte)),
                    cellule(context.fSigne(m.excedent), fraunces(14, couleur: m.excedent < 0 ? p.piment : p.texte)),
                    cellule(context.f(m.tresorerieFin), fraunces(14, couleur: p.texte)),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
