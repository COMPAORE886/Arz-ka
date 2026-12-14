/// Où part l'argent : l'anneau à ouvrir, la vitesse, les mois, les budgets, les jours, les heures, et ce qui revient.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../composants/selecteur.dart';
import '../domaine/analyses.dart';
import '../domaine/calculs.dart';
import '../domaine/depenses.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'conseiller.dart';
import 'coquille.dart';
import 'mes_mois.dart';
import 'operations.dart';
import 'rapports.dart';
import 'saisie.dart';
import 'suivi.dart';

extension CouleursDesGenres on Palette {
  Color duGenre(Genre g) => switch (g) {
        Genre.chargeFixe => serieIndigo,
        Genre.quotidien => serieMiel,
        Genre.engagement => serieBissap,
        Genre.imprevu => serieMauve,
        Genre.epargne => serieNere,
      };
}

const nomsDesGenres = {
  Genre.chargeFixe: 'Charges fixes',
  Genre.quotidien: 'Quotidien',
  Genre.engagement: 'Engagements',
  Genre.imprevu: 'Imprévus',
  Genre.epargne: 'Épargne',
};

/// Les cinq calebasses qui ont le plus coûté sur un an ont leur couleur ; elle les suit d'un graphique à l'autre.
Map<String?, Color> couleursDesCalebasses(Donnees d, DateTime maintenant, Palette p) {
  final an = Depenses(d, Periode(DateTime(maintenant.year - 1, maintenant.month + 1), plusJours(maintenant, 1)), maintenant);
  final series = [p.serieIndigo, p.serieMiel, p.serieBissap, p.serieMauve, p.serieNere];
  final grandes = [for (final e in an.calebassesTriees) if (e.key != null) e.key!].take(series.length).toList();
  // Dans l'ordre où la personne a rangé ses calebasses : un mois plus cher ne change pas les couleurs.
  final rangees = [for (final c in [...d.calebasses]..sort((a, b) => a.ordre.compareTo(b.ordre))) if (grandes.contains(c.id)) c.id];
  return {for (final (i, id) in rangees.indexed) id: series[i]};
}

enum _Par {
  genres('Familles'),
  calebasses('Calebasses'),
  comptes('Comptes');

  const _Par(this.libelle);
  final String libelle;
}

class EcranDepenses extends StatefulWidget {
  const EcranDepenses({super.key, this.selecteur});
  final Widget? selecteur;

  @override
  State<EcranDepenses> createState() => _EcranDepensesState();
}

/// Tout ce que l'écran montre, calculé une fois par changement de période, de filtre ou de données.
class _Vue {
  _Vue(this.d, this.maintenant, this.duree, this.recul, this.libre, FiltreDepenses filtre) {
    periode = libre ?? periodeReculee(duree, d, maintenant, recul) ?? Periode.de(duree, d, maintenant);
    ici = Depenses(d, periode, maintenant, filtre: filtre);
    final debuts = [for (final c in d.cycles) jour(c.debut), if (d.operations.isNotEmpty) jour(d.operations.last.date)];
    premiere = debuts.isEmpty ? null : debuts.reduce((a, b) => a.isBefore(b) ? a : b);
    final pre = periode.precedente(libre == null ? duree : null, d, maintenant);
    // Comparer avec un temps où Arzèka n'existait pas donnerait un faux progrès.
    final passee = premiere == null || premiere!.isAfter(pre.debut) ? null : Depenses(d, pre, maintenant, filtre: filtre);
    avant = passee == null || passee.nombre == 0 ? null : passee;

    final fin = periode.dernierJour.isAfter(maintenant) ? maintenant : periode.dernierJour;
    final voulus = libre == null && duree.nombreDeMois >= 3 ? math.min(12, duree.nombreDeMois) : 6;
    final connus = premiere == null ? 1 : (fin.year - premiere!.year) * 12 + fin.month - premiere!.month + 1;
    final n = math.max(1, math.min(voulus, connus));
    long = Depenses(d, Periode(DateTime(fin.year, fin.month - n + 1), DateTime(fin.year, fin.month + 1)), maintenant, filtre: filtre);

    // Les jours et les heures se jugent sur du temps : au moins un mois, sinon les 90 derniers jours.
    final assez = ici.joursVecus >= 28;
    final debut90 = plusJours(maintenant, -89);
    final rythme = assez ? periode : Periode(premiere != null && premiere!.isAfter(debut90) ? premiere! : debut90, plusJours(maintenant, 1));
    jours = Depenses(d, rythme, maintenant, filtre: FiltreDepenses(compteId: filtre.compteId, genre: filtre.genre, sansFixes: filtre.genre == null));
    cycles = cyclesVecus(d, maintenant);
    revient = recurrentes(d, maintenant);
  }

  final Donnees d;
  final DateTime maintenant;
  final Duree duree;
  final int recul;
  final Periode? libre;
  late final Periode periode;
  late final Depenses ici;
  late final Depenses? avant;
  late final Depenses long;
  late final Depenses jours;
  late final List<CycleVecu> cycles;
  late final List<Recurrente> revient;
  late final DateTime? premiere;

  /// La moyenne des mois complets de [long] ; null s'il n'y en a pas deux.
  int? get moyenneDesMois {
    final finis = [
      for (final e in long.parMois.entries)
        if (DateTime(e.key.year, e.key.month + 1).isBefore(plusJours(maintenant, 1)) && (premiere == null || !premiere!.isAfter(e.key))) e.value.values.fold(0, (s, v) => s + v),
    ];
    return finis.length < 2 ? null : finis.fold(0, (s, v) => s + v) ~/ finis.length;
  }

  /// La dépense moyenne de chaque jour de la semaine, du lundi au dimanche.
  List<int> get semaine {
    final p = jours.periode.jusqua(maintenant);
    final fois = List.filled(8, 0);
    for (var i = 0; i < p.jours; i++) {
      fois[plusJours(p.debut, i).weekday]++;
    }
    return [for (var j = 1; j <= 7; j++) fois[j] == 0 ? 0 : jours.parSemaine[j] ~/ fois[j]];
  }
}

class _Part {
  const _Part(this.nom, this.valeur, this.couleur, this.icone, {this.ouvrir, this.suite = false});
  final String nom;
  final int valeur;
  final Color couleur;
  final IconData icone;
  final VoidCallback? ouvrir;

  /// Ouvre un autre anneau, pas une liste.
  final bool suite;
}

class _EcranDepensesState extends State<EcranDepenses> {
  Duree _duree = Duree.cycle;
  int _recul = 0;
  Periode? _libre;
  FiltreDepenses _filtre = const FiltreDepenses();
  _Par _par = _Par.genres;
  Genre? _genre;

  /// La calebasse ouverte dans l'anneau, quand elle a des sous-points.
  String? _dans;
  int? _part, _jourCumul, _moisEmpile, _ligneChaleur, _jourSemaine, _heure;
  bool _parOperation = false;
  (Donnees, DateTime, Duree, int, Periode?, FiltreDepenses, _Vue)? _cache;

  void _changer(VoidCallback c) => setState(() {
        c();
        _part = _jourCumul = _moisEmpile = _ligneChaleur = _jourSemaine = _heure = null;
        _genre = null;
        _dans = null;
      });

  _Vue _calculer(EtatApp etat) {
    final auj = jour(etat.maintenant);
    final c = _cache;
    if (c != null && identical(c.$1, etat.donnees) && c.$2 == auj && c.$3 == _duree && c.$4 == _recul && c.$5 == _libre && c.$6 == _filtre) return c.$7;
    final v = _Vue(etat.donnees, etat.maintenant, _duree, _recul, _libre, _filtre);
    _cache = (etat.donnees, auj, _duree, _recul, _libre, _filtre, v);
    return v;
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final v = _calculer(etat);
    final couleurs = couleursDesCalebasses(etat.donnees, etat.maintenant, p);
    final rien = v.ici.nombre == 0 && v.ici.total == 0;
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
              child: Row(children: [
                Expanded(child: Semantics(header: true, child: Text('Dépenses', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6)))),
                IconButton(tooltip: 'Mes mois, année par année', icon: Icon(Icons.calendar_view_month_rounded, color: p.texteDoux), onPressed: () => ouvrirMesMois(context)),
                IconButton(
                  tooltip: 'Exporter ces dépenses',
                  icon: Icon(Icons.ios_share_rounded, color: p.texteDoux),
                  onPressed: v.ici.grosses.isEmpty ? null : () => exporterOperations(context, [for (final (o, _) in v.ici.grosses) o]..sort((a, b) => b.date.compareTo(a.date))),
                ),
              ]),
            ),
          ),
        ),
        if (widget.selecteur != null) SliverToBoxAdapter(child: widget.selecteur),
        SliverToBoxAdapter(child: _durees()),
        SliverToBoxAdapter(child: _filtres(context, etat)),
        SliverToBoxAdapter(child: _entete(context, etat, v)),
        if (rien)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Vide(
                _filtre.vide ? 'Rien de dépensé sur cette période.' : 'Rien ne correspond à ces filtres sur cette période.',
                action: _filtre.vide ? 'Noter une dépense' : null,
                surAction: () => ouvrirSaisie(context),
              ),
            ),
          )
        else ...[
          ..._anneau(context, etat, v, couleurs),
          ..._vitesse(context, v),
          ..._change(context, etat, v),
        ],
        ..._mois(context, etat, v, couleurs),
        ..._budgets(context, etat, v),
        if (!rien) ...[
          ..._rythme(context, v),
          ..._pese(context, etat, v),
          ..._petites(context, v),
        ],
        ..._revient(context, etat, v),
        if (!rien) ..._etiquettes(context, v),
        _marge(
          Bandeau(icone: Icons.lightbulb_outline_rounded, texte: 'Le conseiller lit ces chiffres et te dit par quoi commencer.', action: 'Voir', surAction: () => ouvrirConseiller(context)),
          haut: 26,
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 140)),
      ],
    );
  }

  Widget _marge(Widget enfant, {double haut = 0}) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(20, haut, 20, 0), child: enfant));
  Widget _titre(String t, {String? action, VoidCallback? surAction}) => SliverToBoxAdapter(child: TitreSection(t, action: action, surAction: surAction));
  Widget _sous(BuildContext context, String t) => Text(t, style: manrope(12.5, couleur: context.palette.texteDoux, hauteur: 1.45));

  // ————— Quand, et quoi —————

  Widget _durees() => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ChoixPuces<Duree?>(
          valeurs: const [...Duree.values, null],
          choisie: _libre == null ? _duree : null,
          libelle: (d) => d?.libelle ?? 'Dates au choix',
          defile: true,
          marges: const EdgeInsets.symmetric(horizontal: 20),
          surChoix: (d) => d == null
              ? _choisirDates()
              : _changer(() {
                  _duree = d;
                  _recul = 0;
                  _libre = null;
                }),
        ),
      );

  Future<void> _choisirDates() async {
    final etat = PorteeEtat.lire(context);
    final v = _calculer(etat);
    final auj = jour(etat.maintenant);
    final choix = await showDateRangePicker(
      context: context,
      firstDate: v.premiere ?? plusMois(auj, -1),
      lastDate: auj,
      initialDateRange: _libre == null ? null : DateTimeRange(start: _libre!.debut, end: _libre!.dernierJour),
      helpText: 'De quand à quand\u00A0?',
      saveText: 'Voir',
    );
    if (choix != null && mounted) _changer(() => _libre = Periode(jour(choix.start), plusJours(choix.end, 1)));
  }

  Widget _filtres(BuildContext context, EtatApp etat) {
    final p = context.palette;
    final compte = etat.compte(_filtre.compteId);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(children: [
        FilterChip(
          label: const Text('Sans loyer ni factures'),
          selected: _filtre.sansFixes,
          labelStyle: manrope(14, graisse: 650, couleur: _filtre.sansFixes ? p.surBissap : p.texte),
          onSelected: (oui) => _changer(() => _filtre = FiltreDepenses(compteId: _filtre.compteId, sansFixes: oui)),
        ),
        if (etat.donnees.comptes.length > 1) ...[
          const SizedBox(width: 8),
          InputChip(
            avatar: Icon(iconeDe(compte?.type.icone ?? 'portefeuille'), size: 18, color: p.texteDoux),
            label: Text(compte?.nom ?? 'Tous les comptes'),
            onPressed: () async {
              final c = await choisirDans<Compte?>(context,
                  titre: 'Payé avec quel compte\u00A0?', valeurs: [null, ...etat.donnees.comptes], libelle: (c) => c?.nom ?? 'Tous les comptes', icone: (c) => c?.type.icone ?? 'portefeuille');
              // Fermer la feuille sans choisir rend aussi null : on garde alors le compte en cours.
              if (c != null && mounted) _changer(() => _filtre = FiltreDepenses(compteId: c.id, sansFixes: _filtre.sansFixes));
            },
            onDeleted: compte == null ? null : () => _changer(() => _filtre = FiltreDepenses(sansFixes: _filtre.sansFixes)),
            deleteButtonTooltipMessage: 'Tous les comptes',
          ),
        ],
      ]),
    );
  }

  Widget _entete(BuildContext context, EtatApp etat, _Vue v) {
    final p = context.palette;
    final x = v.ici;
    final enCours = v.periode.enCours(etat.maintenant);
    final precedente = _libre != null ? null : periodeReculee(_duree, etat.donnees, etat.maintenant, _recul + 1);
    final reculable = precedente != null && v.premiere != null && precedente.fin.isAfter(v.premiere!);
    final change = v.avant == null ? null : variation(v.avant!.total, x.total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(children: [
        Row(children: [
          IconButton(tooltip: 'Période précédente', onPressed: reculable ? () => _changer(() => _recul++) : null, icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(
            child: Text(
              majuscule(v.periode.jusqua(etat.maintenant).libelle),
              textAlign: TextAlign.center,
              style: manrope(13.5, graisse: 620, couleur: p.texteDoux),
            ),
          ),
          IconButton(tooltip: 'Période suivante', onPressed: _libre == null && _recul > 0 ? () => _changer(() => _recul--) : null, icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Montant(x.total, taille: 54, graisse: 640)),
            const SizedBox(height: 4),
            Text(
              change == null
                  ? (enCours ? 'La période n’est pas finie.' : 'Tout ce qui est sorti.')
                  : '${majuscule(parRapportAAvant(change))}, au même moment (${context.f(v.avant!.total)}).',
              textAlign: TextAlign.center,
              style: manrope(13.5, graisse: 560, couleur: p.texteDoux, hauteur: 1.4),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _Petit(context.f(x.parJourVecu), 'par jour')),
              Expanded(child: _Petit('${x.joursSansDepense}', pluriel(x.joursSansDepense, 'jour sans dépense', 'jours sans dépense'))),
              Expanded(child: _Petit('${x.nombre}', pluriel(x.nombre, 'dépense'))),
            ]),
          ]),
        ),
      ]),
    );
  }

  // ————— L'anneau —————

  final _hautDeLAnneau = GlobalKey();

  /// On entre dans une famille ou dans une calebasse : l'anneau change, il revient donc sous les yeux si la page avait défilé.
  void _entrer({Genre? genre, String? calebasse}) {
    setState(() {
      _genre = genre ?? _genre;
      _dans = calebasse;
      _part = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final titre = _hautDeLAnneau.currentContext;
      if (titre == null || !mounted) return;
      final media = MediaQuery.of(context);
      if ((titre.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy >= media.padding.top) return;
      Scrollable.ensureVisible(titre, alignment: media.padding.top / media.size.height, duration: context.calme ? Duration.zero : const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    });
  }

  void _operations(String titre, {String? calebasseId, String? sousPointId, String? compteId, String texte = ''}) {
    final v = _cache!.$7;
    ouvrirOperations(
      context,
      Filtre(
        texte: texte,
        calebasseId: calebasseId,
        sousPointId: sousPointId,
        compteId: compteId ?? _filtre.compteId,
        types: const {TypeOperation.depense, TypeOperation.remboursement, TypeOperation.transfert, TypeOperation.dette},
        debut: v.periode.debut,
        fin: v.periode.fin,
      ),
      titre: titre,
    );
  }

  List<_Part> _parts(EtatApp etat, Depenses x, Map<String?, Color> couleurs, Palette p) {
    Color autre(int i) => Color.lerp(p.texteDoux, p.surface, i.isEven ? 0.25 : 0.5)!;
    List<_Part> desCalebasses(Iterable<MapEntry<String?, int>> liste) => [
          for (final (i, e) in liste.indexed)
            _Part(
              etat.calebasse(e.key)?.nom ?? 'Sans calebasse',
              e.value,
              couleurs[e.key] ?? autre(i),
              iconeDe(etat.calebasse(e.key)?.icone ?? 'autre'),
              suite: _precisee(etat, x, e.key),
              ouvrir: e.key == null
                  ? null
                  : _precisee(etat, x, e.key)
                      ? () => _entrer(calebasse: e.key)
                      : () => _operations(etat.calebasse(e.key)?.nom ?? 'Opérations', calebasseId: e.key),
            ),
        ];
    if (_dans case final id?) return _partsDuDedans(etat, x, id, p);
    switch (_par) {
      case _Par.genres when _genre != null:
        return desCalebasses(x.calebassesTriees.where((e) => (etat.calebasse(e.key)?.genre ?? Genre.imprevu) == _genre));
      case _Par.genres:
        final tri = [for (final e in x.parGenre.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
        const icones = {Genre.chargeFixe: 'maison', Genre.quotidien: 'panier', Genre.engagement: 'cercle', Genre.imprevu: 'autre', Genre.epargne: 'cauri'};
        return [
          for (final e in tri)
            _Part(nomsDesGenres[e.key]!, e.value, p.duGenre(e.key), iconeDe(icones[e.key]!), suite: true, ouvrir: () => _entrer(genre: e.key)),
        ];
      case _Par.calebasses:
        return desCalebasses(x.calebassesTriees);
      case _Par.comptes:
        final tri = [for (final e in x.parCompte.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
        final series = [p.serieIndigo, p.serieMiel, p.serieBissap, p.serieMauve, p.serieNere];
        return [
          for (final e in tri)
            () {
              final rang = etat.donnees.comptes.indexWhere((c) => c.id == e.key);
              return _Part(etat.compte(e.key)?.nom ?? 'Compte', e.value, rang < 0 || rang >= series.length ? autre(rang) : series[rang], iconeDe(etat.compte(e.key)?.type.icone ?? 'autre'),
                  ouvrir: () => _operations(etat.compte(e.key)?.nom ?? 'Opérations', compteId: e.key));
            }(),
        ];
    }
  }

  static bool _precisee(EtatApp etat, Depenses x, String? calebasseId) =>
      etat.donnees.sousPoints.any((s) => s.calebasseId == calebasseId && (x.parSousPoint[s.id] ?? 0) > 0);

  /// Les sous-points d'une calebasse, du plus coûteux au moins coûteux, puis ce qui n'a pas été précisé.
  List<_Part> _partsDuDedans(EtatApp etat, Depenses x, String id, Palette p) {
    final icone = iconeDe(etat.calebasse(id)?.icone ?? 'autre');
    final series = [p.serieIndigo, p.serieMiel, p.serieBissap, p.serieMauve, p.serieNere];
    final points = [for (final s in etat.donnees.sousPoints) if (s.calebasseId == id) s]..sort((a, b) => a.ordre.compareTo(b.ordre));
    final parts = [
      for (final (i, s) in points.indexed)
        if ((x.parSousPoint[s.id] ?? 0) > 0)
          _Part(s.nom, x.parSousPoint[s.id]!, i < series.length ? series[i] : Color.lerp(p.texteDoux, p.surface, i.isEven ? 0.25 : 0.5)!, icone,
              ouvrir: () => _operations(s.nom, calebasseId: id, sousPointId: s.id)),
    ]..sort((a, b) => b.valeur.compareTo(a.valeur));
    final reste = (x.parCalebasse[id] ?? 0) - points.fold<int>(0, (s, y) => s + (x.parSousPoint[y.id] ?? 0));
    return [
      ...parts,
      if (reste > 0) _Part('Sans précision', reste, p.filet, icone, ouvrir: () => _operations(etat.calebasse(id)!.nom, calebasseId: id)),
    ];
  }

  List<Widget> _anneau(BuildContext context, EtatApp etat, _Vue v, Map<String?, Color> couleurs) {
    final p = context.palette;
    final toutes = _parts(etat, v.ici, couleurs, p);
    final total = math.max(1, toutes.fold(0, (s, x) => s + x.valeur));
    // Plus de sept parts ne se distinguent plus : les plus petites se regroupent dans l'anneau, pas dans la liste.
    final vues = toutes.length <= 7 ? toutes : [...toutes.take(6), _Part('Les autres', toutes.skip(6).fold(0, (s, x) => s + x.valeur), p.filet, Icons.more_horiz_rounded)];
    final choisie = _part == null || _part! >= vues.length ? null : vues[_part!];
    String part(int valeur) => '${(valeur * 100 / total).round()}$fine%';
    return [
      SliverToBoxAdapter(child: KeyedSubtree(key: _hautDeLAnneau, child: const TitreSection('Où c’est parti'))),
      _marge(SelecteurDoux<_Par>(
        valeurs: _Par.values,
        choisie: _par,
        libelle: (x) => x.libelle,
        surChoix: (x) => setState(() {
          _par = x;
          _part = null;
          _genre = null;
          _dans = null;
        }),
      )),
      if (_genre != null || _dans != null)
        _marge(
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: Icon(Icons.arrow_back_rounded, size: 18, color: p.texteDoux),
              label: Text(_dans == null
                  ? '${nomsDesGenres[_genre]}\u00A0: toutes les familles'
                  : '${etat.calebasse(_dans)!.nom}\u00A0: ${_genre == null ? 'toutes les calebasses' : 'retour'}'),
              onPressed: () => setState(() {
                if (_dans == null) _genre = null;
                _dans = null;
                _part = null;
              }),
            ),
          ),
          haut: 8,
        ),
      _marge(
        Center(
          child: Anneau(
            parts: [for (final x in vues) PartAnneau(x.nom, x.valeur, x.couleur)],
            description: 'Répartition des dépenses\u00A0: ${[for (final x in vues) '${x.nom} ${(x.valeur * 100 / total).round()} pour cent'].join(', ')}.',
            choisi: _part,
            surChoix: (i) {
              // Toucher deux fois la même part l'ouvre.
              if (i != null && i == _part) return vues[i].ouvrir?.call();
              setState(() => _part = i);
            },
            centre: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(choisie?.nom ?? etat.calebasse(_dans)?.nom ?? (_genre == null ? 'Dépensé' : nomsDesGenres[_genre]!), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: manrope(13, graisse: 660, couleur: p.texteDoux, hauteur: 1.2)),
              const SizedBox(height: 2),
              FittedBox(child: Text(context.f(choisie?.valeur ?? (_genre == null && _dans == null ? v.ici.total : total)), style: fraunces(27, couleur: p.texte))),
              Text(choisie == null ? 'Touche une part' : part(choisie.valeur), textAlign: TextAlign.center, style: manrope(12.5, graisse: 620, couleur: p.texteDoux)),
            ]),
          ),
        ),
        haut: 18,
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 10)),
      SliverList.list(children: [
        for (final (i, x) in toutes.indexed)
          InkWell(
            onTap: x.ouvrir,
            child: Container(
              color: i == _part && choisie == x ? p.texte.withValues(alpha: 0.05) : null,
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.fromLTRB(20, 7, 12, 7),
              child: Row(children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: x.couleur, borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 12),
                Icon(x.icone, size: 19, color: p.texteDoux),
                const SizedBox(width: 10),
                Expanded(
                  child: DeuxBouts(
                    Text(x.nom, style: manrope(14.5, graisse: 640, couleur: p.texte)),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: context.f(x.valeur), style: fraunces(16, couleur: p.texte)),
                      TextSpan(text: '  ${part(x.valeur)}', style: manrope(12.5, graisse: 600, couleur: p.texteDoux)),
                    ])),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(x.ouvrir == null ? null : (x.suite ? Icons.donut_small_rounded : Icons.chevron_right_rounded), size: 20, color: p.texteDoux),
              ]),
            ),
          ),
      ]),
    ];
  }

  // ————— À quelle vitesse —————

  List<Widget> _vitesse(BuildContext context, _Vue v) {
    final p = context.palette;
    final x = v.ici;
    if (v.periode.jours < 5 || x.cumul.length < 2) return const [];
    final i = _jourCumul == null ? x.cumul.length - 1 : math.min(_jourCumul!, x.cumul.length - 1);
    final avant = v.avant?.cumul;
    final alors = avant == null || i >= avant.length ? null : avant[i];
    final date = plusJours(v.periode.debut, i);
    final ecart = alors == null ? null : x.cumul[i] - alors;
    return [
      _titre('À quelle vitesse ça part'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(10, 14, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (avant != null) ...[
            Padding(padding: const EdgeInsets.only(left: 8), child: Legende([(p.serieMiel, 'Cette période'), (p.texteDoux, 'La précédente, en pointillés')])),
            const SizedBox(height: 10),
          ],
          CourbeCumul(ici: x.cumul, avant: avant, periode: v.periode, choisi: _jourCumul, surChoix: (i) => setState(() => _jourCumul = i)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
            child: Text(
              'Au ${dateCourte(date)}\u00A0: ${context.f(x.cumul[i])} dépensés'
              '${ecart == null ? '.' : ecart == 0 ? ', comme la fois d’avant.' : ', ${context.f(ecart.abs())} de ${ecart > 0 ? 'plus' : 'moins'} que la fois d’avant.'}',
              style: manrope(13.5, graisse: 620, couleur: p.texte, hauteur: 1.4),
            ),
          ),
        ]),
      )),
    ];
  }

  // ————— Ce qui a changé —————

  List<Widget> _change(BuildContext context, EtatApp etat, _Vue v) {
    final avant = v.avant;
    if (avant == null) return const [];
    final p = context.palette;
    final ecarts = [
      for (final id in {...v.ici.parCalebasse.keys, ...avant.parCalebasse.keys}) (id, (v.ici.parCalebasse[id] ?? 0) - (avant.parCalebasse[id] ?? 0)),
    ].where((e) => e.$2.abs() >= 500).toList()
      ..sort((a, b) => b.$2.abs().compareTo(a.$2.abs()));
    if (ecarts.isEmpty) return const [];
    final maximum = ecarts.first.$2.abs();
    return [
      _titre('Ce qui a changé'),
      _marge(_sous(context, 'À côté de la même durée, ${avant.periode.libelle}.')),
      const SliverToBoxAdapter(child: SizedBox(height: 6)),
      SliverList.list(children: [
        for (final (id, e) in ecarts.take(5))
          Semantics(
            label: '${etat.calebasse(id)?.nom ?? 'Sans calebasse'}\u00A0: ${context.dit(e.abs())} de ${e > 0 ? 'plus' : 'moins'}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
              child: Row(children: [
                Expanded(flex: 5, child: Text(etat.calebasse(id)?.nom ?? 'Sans calebasse', maxLines: 2, overflow: TextOverflow.ellipsis, style: manrope(14, graisse: 630, couleur: p.texte))),
                // Le trait du milieu : à gauche ce qui a baissé, à droite ce qui a monté.
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 16,
                    child: Row(children: [
                      for (final cote in const [-1, 1])
                        Expanded(
                          child: Container(
                            alignment: cote < 0 ? Alignment.centerRight : Alignment.centerLeft,
                            decoration: BoxDecoration(border: cote > 0 ? Border(left: BorderSide(color: p.texteDoux.withValues(alpha: 0.6))) : null),
                            child: e.sign != cote
                                ? null
                                : FractionallySizedBox(
                                    widthFactor: math.max(0.05, e.abs() / maximum),
                                    child: Container(height: 10, decoration: BoxDecoration(color: e > 0 ? p.serieMiel : p.serieNere, borderRadius: BorderRadius.circular(4))),
                                  ),
                          ),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(flex: 4, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(context.fSigne(e), style: fraunces(15, couleur: p.texte)))),
              ]),
            ),
          ),
      ]),
    ];
  }

  // ————— Mois après mois —————

  List<Widget> _mois(BuildContext context, EtatApp etat, _Vue v, Map<String?, Color> couleurs) {
    final mois = v.long.parMois.keys.toList();
    if (mois.length < 2 || v.long.total <= 0) {
      return [_marge(Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => ouvrirMesMois(context), icon: const Icon(Icons.calendar_view_month_rounded), label: const Text('Mes mois, année par année'))), haut: 14)];
    }
    final p = context.palette;
    final totaux = [for (final m in mois) v.long.parMois[m]!.values.fold(0, (s, x) => s + x)];
    int somme(String? id, DateTime m) => v.long.parMois[m]![id] ?? 0;
    final connues = [for (final id in couleurs.keys) if (mois.any((m) => somme(id, m) > 0)) id];
    final couches = [
      for (final id in connues) Couche(etat.calebasse(id)?.nom ?? '', couleurs[id]!, [for (final m in mois) somme(id, m)]),
      Couche('Le reste', Color.lerp(p.texteDoux, p.surface, 0.5)!, [for (final (i, m) in mois.indexed) totaux[i] - connues.fold(0, (s, id) => s + math.max(0, somme(id, m)))]),
    ].where((c) => c.valeurs.any((x) => x > 0)).toList();
    final moyenne = v.moyenneDesMois;
    final i = _moisEmpile == null || _moisEmpile! >= mois.length ? null : _moisEmpile;
    final chaleur = mois.length <= 6 ? mois : mois.sublist(mois.length - 6);
    final lignes = v.long.calebassesTriees.take(10).toList();
    final ligne = _ligneChaleur == null || _ligneChaleur! >= lignes.length ? null : lignes[_ligneChaleur!];
    return [
      _titre('Mois après mois', action: 'Tous mes mois', surAction: () => ouvrirMesMois(context)),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(10, 14, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          BarresEmpilees(mois: mois, couches: couches, moyenne: moyenne, choisi: i, surChoix: (x) => x == _moisEmpile ? ouvrirUnMois(context, mois[x]) : setState(() => _moisEmpile = x)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
            child: Text(
              i != null
                  ? '${majuscule(moisEtAnnee(mois[i]))}\u00A0: ${context.f(totaux[i])}${moyenne == null ? '' : ', ${context.f((totaux[i] - moyenne).abs())} de ${totaux[i] >= moyenne ? 'plus' : 'moins'} que ta moyenne'}. Touche-le encore pour l’ouvrir.'
                  : moyenne == null
                      ? 'Touche un mois pour lire ses chiffres.'
                      : 'En moyenne ${context.f(moyenne)} par mois complet, le trait en pointillés. Touche un mois.',
              style: manrope(13.5, graisse: i == null ? 520 : 630, couleur: i == null ? p.texteDoux : p.texte, hauteur: 1.4),
            ),
          ),
          Padding(padding: const EdgeInsets.only(left: 8), child: Legende([for (final c in couches) (c.couleur, c.nom)])),
        ]),
      )),
      _titre('Chaque calebasse, mois par mois'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TableauChaleur(
            mois: chaleur,
            lignes: [for (final e in lignes) (etat.calebasse(e.key)?.nom ?? 'Sans calebasse', iconeDe(etat.calebasse(e.key)?.icone ?? 'autre'), [for (final m in chaleur) somme(e.key, m)])],
            choisie: _ligneChaleur,
            surChoix: (x) => setState(() => _ligneChaleur = x == _ligneChaleur ? null : x),
          ),
          const SizedBox(height: 8),
          if (ligne == null)
            _sous(context, 'Plus la case est colorée, plus le mois a coûté cher par rapport à ton habitude. Touche une ligne.')
          else
            () {
              final valeurs = [for (final m in chaleur) somme(ligne.key, m)];
              final haut = valeurs.reduce(math.max), quand = chaleur[valeurs.indexOf(haut)];
              return Text(
                '${etat.calebasse(ligne.key)?.nom ?? 'Sans calebasse'}\u00A0: le mois le plus cher est ${moisEtAnnee(quand)}, avec ${context.f(haut)}.',
                style: manrope(13.5, graisse: 630, couleur: p.texte, hauteur: 1.4),
              );
            }(),
        ]),
      )),
    ];
  }

  // ————— Les budgets —————

  List<Widget> _budgets(BuildContext context, EtatApp etat, _Vue v) {
    if (v.cycles.length < 2) return const [];
    final suivies = [
      for (final c in [...etat.donnees.calebasses]..sort((a, b) => a.ordre.compareTo(b.ordre)))
        if (!c.archivee && c.genre != Genre.epargne && v.cycles.where((x) => (x.calebasses[c.id]?.prevu ?? 0) > 0).length >= 2) c,
    ];
    if (suivies.isEmpty) return const [];
    return [
      _titre('Prévu et dépensé, paie après paie'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TableauBudgets(
            mois: [for (final c in v.cycles) c.cycle.debut],
            lignes: [
              for (final c in suivies) (c.nom, iconeDe(c.icone), [for (final x in v.cycles) x.calebasses[c.id] ?? (prevu: 0, depense: 0)]),
            ],
            surAppui: (i) => _operations(suivies[i].nom, calebasseId: suivies[i].id),
          ),
          const SizedBox(height: 6),
          _sous(context, 'Une barre par paie. Le trait est ce que tu avais prévu\u00A0: un mois qui le dépasse de plus de 2$fine% est en rouge.'),
        ]),
      )),
    ];
  }

  // ————— Les jours et les heures —————

  List<Widget> _rythme(BuildContext context, _Vue v) {
    final p = context.palette;
    final x = v.jours;
    if (x.joursVecus < 14 || x.total <= 0) return const [];
    final semaine = v.semaine;
    final cher = semaine.indexOf(semaine.reduce(math.max));
    final j = _jourSemaine ?? cher;
    final heures = x.parHeure;
    final totalHeures = heures.fold(0, (s, h) => s + h);
    final pointe = heures.indexOf(heures.reduce(math.max));
    final h = _heure ?? pointe;
    final base = x.periode.jusqua(v.maintenant).libelle;
    return [
      _titre('Tes jours et tes heures'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RythmeSemaine(semaine, choisi: _jourSemaine, surChoix: (i) => setState(() => _jourSemaine = i)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              _jourSemaine == null ? 'Le ${RythmeSemaine.jours[j]} te coûte le plus\u00A0: ${context.f(semaine[j])} en moyenne.' : 'Le ${RythmeSemaine.jours[j]}\u00A0: ${context.f(semaine[j])} en moyenne.',
              style: manrope(13.5, graisse: 630, couleur: p.texte, hauteur: 1.4),
            ),
          ),
        ]),
      )),
      if (totalHeures > 0)
        _marge(
          Carte(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
            child: Column(children: [
              HorlogeDepenses(
                heures,
                choisi: _heure,
                surChoix: (i) => setState(() => _heure = i),
                centre: Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(child: Text('$h\u00A0h', style: fraunces(25, couleur: p.texte))),
                  FittedBox(child: Text('${(heures[h] * 100 / totalHeures).round()}$fine%', style: manrope(13, graisse: 640, couleur: p.texteDoux))),
                ]),
              ),
              const SizedBox(height: 10),
              Text(
                'Entre $h\u00A0h et ${(h + 1) % 24}\u00A0h partent ${context.f(heures[h])}, d’après l’heure où tu notes.',
                textAlign: TextAlign.center,
                style: manrope(13.5, graisse: 630, couleur: p.texte, hauteur: 1.4),
              ),
            ]),
          ),
          haut: 12,
        ),
      _marge(_sous(context, 'Calculé $base, sans loyer ni factures.'), haut: 8),
    ];
  }

  // ————— Ce qui pèse —————

  List<Widget> _pese(BuildContext context, EtatApp etat, _Vue v) {
    final x = v.ici;
    if (x.libelles.length < 2 && x.grosses.length < 2) return const [];
    final mots = !_parOperation && x.libelles.isNotEmpty;
    return [
      _titre('Ce qui pèse le plus'),
      _marge(SelecteurDoux<bool>(valeurs: const [false, true], choisie: !mots, libelle: (o) => o ? 'Une par une' : 'Par libellé', surChoix: (o) => setState(() => _parOperation = o))),
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
      SliverList.list(children: [
        if (mots)
          for (final l in x.libelles.take(6))
            BarreClassee(
              nom: l.nom,
              icone: iconeDe(etat.calebasse(l.calebasseId)?.icone ?? 'autre'),
              valeur: l.total,
              maximum: x.libelles.first.total,
              detail: '${l.fois} fois',
              surAppui: () => _operations(l.nom, texte: l.nom),
            )
        else
          for (final (o, _) in x.grosses.take(6)) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
      ]),
    ];
  }

  // ————— Les petites dépenses —————

  List<Widget> _petites(BuildContext context, _Vue v) {
    final p = context.palette;
    final x = v.ici;
    if (x.nombreDePetites < 3) return const [];
    final parAn = x.joursVecus < 14 ? null : x.petites * 365 ~/ x.joursVecus;
    return [
      _titre('Les petites dépenses'),
      _marge(Carte(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _TasDePieces(math.min(12, x.nombreDePetites)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x.nombreDePetites} fois ${fcfa(petiteDepense)} ou moins', style: manrope(14.5, graisse: 680, couleur: p.texte)),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(context.f(x.petites), style: fraunces(26, couleur: p.texte))),
              const SizedBox(height: 4),
              _sous(context, parAn == null ? 'Elles s’oublient vite, mais elles s’additionnent.' : 'À ce rythme, ${context.f(parAn)} en un an.'),
            ]),
          ),
        ]),
      )),
    ];
  }

  // ————— Ce qui revient —————

  List<Widget> _revient(BuildContext context, EtatApp etat, _Vue v) {
    if (v.revient.isEmpty) return const [];
    final p = context.palette;
    return [
      _titre('Ce qui revient'),
      _marge(_sous(context, 'Même libellé, même somme à peu près, à intervalles réguliers. Une échéance te le rappellera et comptera dans ton calendrier.')),
      SliverList.list(children: [
        for (final r in v.revient.take(5))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
            child: Row(children: [
              PastilleIcone(etat.calebasse(r.calebasseId)?.icone ?? 'calendrier'),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.libelle, style: manrope(15, graisse: 660, couleur: p.texte)),
                  Text('${context.f(r.montant)}, ${r.rythme.libelle.toLowerCase()} · ${r.fois} fois déjà', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.35)),
                ]),
              ),
              TextButton(
                onPressed: () => ouvrirEcheance(context, libelle: r.libelle, montant: r.montant, debut: r.prochaine, rythme: r.rythme, calebasseId: r.calebasseId),
                child: const Text('Prévoir'),
              ),
            ]),
          ),
      ]),
    ];
  }

  // ————— Les étiquettes —————

  List<Widget> _etiquettes(BuildContext context, _Vue v) {
    final tri = [for (final e in v.ici.parEtiquette.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
    if (tri.isEmpty) return const [];
    return [
      _titre('Tes étiquettes'),
      _marge(Wrap(spacing: 8, runSpacing: 4, children: [
        for (final e in tri.take(12)) ActionChip(label: Text('#${e.key}  ${context.f(e.value)}'), onPressed: () => _operations('#${e.key}', texte: '#${e.key}')),
      ])),
    ];
  }
}

class _Petit extends StatelessWidget {
  const _Petit(this.valeur, this.nom);
  final String valeur;
  final String nom;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      FittedBox(fit: BoxFit.scaleDown, child: Text(valeur, style: fraunces(21, couleur: p.texte))),
      const SizedBox(height: 2),
      Text(nom, textAlign: TextAlign.center, style: manrope(12, graisse: 560, couleur: p.texteDoux, hauteur: 1.25)),
    ]);
  }
}

/// Des pièces empilées : une par petite dépense, douze au plus.
class _TasDePieces extends StatelessWidget {
  const _TasDePieces(this.nombre);
  final int nombre;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: const Size(64, 74), painter: _PeintrePieces(context.palette, nombre)));
}

class _PeintrePieces extends CustomPainter {
  _PeintrePieces(this.p, this.nombre);
  final Palette p;
  final int nombre;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < nombre; i++) {
      final pile = i % 2, rang = i ~/ 2;
      final c = Offset(size.width * (pile == 0 ? 0.3 : 0.7), size.height - 10 - rang * 9.0 - (pile == 1 ? 3 : 0));
      final tranche = Rect.fromCenter(center: c, width: 30, height: 13);
      canvas.drawOval(tranche.shift(const Offset(0, 4)), Paint()..color = p.mielProfond);
      canvas.drawOval(tranche, Paint()..color = p.miel);
      canvas.drawOval(
        tranche.deflate(3),
        Paint()
          ..color = p.mielProfond.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintrePieces a) => a.p != p || a.nombre != nombre;
}

/// Le petit anneau de « Mon mois » : où est parti l'argent depuis la paie.
class ApercuDepenses extends StatelessWidget {
  const ApercuDepenses(this.mois, {super.key});
  final Depenses mois;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tri = [for (final e in mois.parGenre.entries) if (e.value > 0) e]..sort((a, b) => b.value.compareTo(a.value));
    final total = tri.fold(0, (s, e) => s + e.value);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Carte(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        surAppui: () => CoquilleState.de(context)?.aller(Onglet.depenses, vue: VueSuivi.depenses),
        child: Row(children: [
          ExcludeSemantics(
            child: Anneau(
              parts: [for (final e in tri) PartAnneau(nomsDesGenres[e.key]!, e.value, p.duGenre(e.key))],
              description: 'Répartition des dépenses',
              taille: 112,
              epaisseur: 17,
              centre: SizedBox(width: 62, child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.masque ? montantCache : abrege(total), style: fraunces(20, graisse: 640, couleur: p.texte)))),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final e in tri.take(4))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 4, right: 8), decoration: BoxDecoration(color: p.duGenre(e.key), borderRadius: BorderRadius.circular(3))),
                    Expanded(
                      child: DeuxBouts(
                        Text(nomsDesGenres[e.key]!, style: manrope(13, graisse: 620, couleur: p.texte)),
                        Text('${(e.value * 100 / total).round()}$fine%', style: manrope(13, graisse: 700, couleur: p.texteDoux)),
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
