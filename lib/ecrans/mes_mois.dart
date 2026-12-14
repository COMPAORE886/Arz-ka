/// « Mes mois » : chaque année en douze cases, chaque mois en détail, et les années côte à côte.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../composants/pagne.dart';
import '../domaine/analyses.dart';
import '../domaine/annees.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'annee_images.dart';
import 'depenses.dart' show couleursDesCalebasses;
import 'machine.dart';
import 'operations.dart';
import 'rapports.dart';

void ouvrirMesMois(BuildContext context, {int? annee}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranMesMois(annee: annee)));

void ouvrirUnMois(BuildContext context, DateTime mois) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranUnMois(mois: DateTime(mois.year, mois.month))));

class EcranMesMois extends StatefulWidget {
  const EcranMesMois({super.key, this.annee});
  final int? annee;

  @override
  State<EcranMesMois> createState() => _EcranMesMoisState();
}

class _EcranMesMoisState extends State<EcranMesMois> {
  late int _annee = widget.annee ?? PorteeEtat.lire(context).maintenant.year;
  (Donnees, int, AnneeVue, ({int avant, int ici, int? variation})?, List<(int, int)>)? _cache;

  (AnneeVue, ({int avant, int ici, int? variation})?, List<(int, int)>) _calculer(EtatApp etat) {
    final c = _cache;
    if (c != null && identical(c.$1, etat.donnees) && c.$2 == _annee) return (c.$3, c.$4, c.$5);
    final d = etat.donnees, maintenant = etat.maintenant;
    final vue = AnneeVue(d, _annee, maintenant);
    final annees = anneesConnues(d, maintenant);
    final totaux = [for (final a in annees) (a, a == _annee ? vue.depense : Synthese(d, Periode(DateTime(a), DateTime(a + 1)), maintenant).depenses)];
    final comparaison = comparerAnnees(d, _annee, maintenant);
    _cache = (d, _annee, vue, comparaison, totaux);
    return (vue, comparaison, totaux);
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final (v, comparaison, totaux) = _calculer(etat);
    final enCours = _annee == etat.maintenant.year;
    final cher = v.plusCher, leger = v.plusLeger;
    return Scaffold(
      appBar: AppBar(title: const Text('Mes mois')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          if (totaux.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: ChoixPuces<int>(
                defile: true,
                marges: const EdgeInsets.symmetric(horizontal: 20),
                valeurs: [for (final (a, _) in totaux.reversed) a],
                choisie: _annee,
                libelle: (a) => '$a',
                surChoix: (a) => setState(() => _annee = a),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(enCours ? 'Dépensé depuis le 1er janvier' : 'Dépensé en $_annee', style: manrope(14, graisse: 650, couleur: p.texteDoux)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(v.depense, taille: 46, graisse: 640)),
                const SizedBox(height: 2),
                Text(
                  switch (comparaison) {
                    (avant: final a, ici: _, variation: final x?) => '${majuscule(parRapportAAvant(x))} : ${context.f(a)} en ${_annee - 1}${enCours ? ' à la même date' : ''}.',
                    _ => enCours ? 'L’année n’est pas finie.' : 'Tout ce qui est sorti cette année-là.',
                  },
                  style: manrope(13.5, graisse: 560, couleur: p.texteDoux, hauteur: 1.4),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _Chiffre(context.f(v.revenus), 'reçus')),
                  Expanded(child: _Chiffre(context.f(v.garde.abs()), v.garde >= 0 ? 'gardés' : 'de plus que reçu', alerte: v.garde < 0)),
                  Expanded(child: _Chiffre(v.moyenne == null ? '—' : context.f(v.moyenne!), 'par mois complet')),
                ]),
              ],
            ),
          ),
          if (v.depenses.nombre > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Carte(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                surAppui: () => ouvrirAnneeEnImages(context, _annee),
                child: Row(children: [
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 54,
                      child: Pagne(annee: _annee, parJour: v.depenses.parJour, connusDepuis: v.premiere ?? DateTime(_annee), connusJusqua: plusJours(jour(etat.maintenant), 1), anime: false),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Ton année $_annee en images', style: manrope(16.5, graisse: 740, couleur: p.texte)),
                      const SizedBox(height: 2),
                      Text('Tes mois tenus, ta calebasse de l’année, et le pagne tissé de tes jours.', style: manrope(13, couleur: p.texteDoux, hauteur: 1.35)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: p.texteDoux),
                ]),
              ),
            ),
          const TitreSection('Mois par mois'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _Douze(v, maintenant: etat.maintenant),
          ),
          if (cher != null && leger != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                'Le plus cher\u00A0: ${moisEtAnnee(cher.mois)}, ${context.f(cher.depenses)}. Le plus léger\u00A0: ${moisEtAnnee(leger.mois)}, ${context.f(leger.depenses)}. '
                'Sur ${v.complets.length} mois complets.',
                style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ),
          ..._calebasses(context, etat, v),
          if (totaux.length > 1) ..._annees(context, totaux, etat.maintenant.year),
        ],
      ),
    );
  }

  List<Widget> _calebasses(BuildContext context, EtatApp etat, AnneeVue v) {
    final liste = v.depenses.calebassesTriees;
    if (liste.isEmpty) return const [];
    final total = math.max(1, liste.fold(0, (s, e) => s + e.value));
    return [
      TitreSection('Où est parti l’argent en $_annee'),
      for (final e in liste.take(12))
        BarreClassee(
          nom: etat.calebasse(e.key)?.nom ?? 'Sans calebasse',
          icone: iconeDe(etat.calebasse(e.key)?.icone ?? 'autre'),
          valeur: e.value,
          maximum: liste.first.value,
          detail: '${(e.value * 100 / total).round()}$fine%${_dedans(etat, v, e.key)}',
          surAppui: e.key == null
              ? null
              : () => ouvrirOperations(context, Filtre(calebasseId: e.key, debut: DateTime(_annee), fin: DateTime(_annee + 1)), titre: '${etat.calebasse(e.key)!.nom}, $_annee'),
        ),
    ];
  }

  /// « , dont Essence 42 000 F » : le sous-point qui a le plus coûté dans la calebasse.
  String _dedans(EtatApp etat, AnneeVue v, String? id) {
    final points = [for (final x in etat.donnees.sousPoints) if (x.calebasseId == id && (v.depenses.parSousPoint[x.id] ?? 0) > 0) x];
    if (points.isEmpty) return '';
    final gros = points.reduce((a, b) => v.depenses.parSousPoint[b.id]! > v.depenses.parSousPoint[a.id]! ? b : a);
    return ', dont ${gros.nom} ${context.f(v.depenses.parSousPoint[gros.id]!)}';
  }

  List<Widget> _annees(BuildContext context, List<(int, int)> totaux, int cetteAnnee) {
    final p = context.palette;
    final haut = math.max(1, totaux.fold(0, (m, x) => math.max(m, x.$2)));
    return [
      const TitreSection('Année après année'),
      for (final (a, total) in totaux.reversed)
        Semantics(
          button: true,
          selected: a == _annee,
          label: '$a${a == cetteAnnee ? ', en cours' : ''}\u00A0: ${context.dit(total)}',
          excludeSemantics: true,
          child: InkWell(
            onTap: () => setState(() => _annee = a),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 9, 20, 9),
              child: Row(children: [
                SizedBox(width: 64, child: Text(a == cetteAnnee ? '$a*' : '$a', style: manrope(15, graisse: a == _annee ? 800 : 640, couleur: p.texte))),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: math.max(0.02, total / haut),
                      child: Container(height: 12, decoration: BoxDecoration(color: a == _annee ? p.mielProfond : p.miel.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(4))),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(width: 104, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(context.f(total), style: fraunces(16, couleur: p.texte)))),
              ]),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Text('* L’année en cours n’est pas finie. Une année commencée avec Arzèka en cours de route paraît plus légère.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4)),
      ),
    ];
  }
}

class _Chiffre extends StatelessWidget {
  const _Chiffre(this.valeur, this.nom, {this.alerte = false});
  final String valeur;
  final String nom;
  final bool alerte;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FittedBox(fit: BoxFit.scaleDown, child: Text(valeur, style: fraunces(19, couleur: alerte ? p.piment : p.texte))),
      Text(nom, style: manrope(12, graisse: 560, couleur: p.texteDoux, hauteur: 1.25)),
    ]);
  }
}

/// Les douze mois en trois colonnes. Plus la case est chaude, plus le mois a coûté par rapport au plus cher.
class _Douze extends StatelessWidget {
  const _Douze(this.vue, {required this.maintenant});
  final AnneeVue vue;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context) {
    final haut = math.max(1, vue.plusGrosMois);
    final colonnes = MediaQuery.textScalerOf(context).scale(10) > 15 ? 2 : 3;
    return LayoutBuilder(builder: (context, c) {
      const ecart = 8.0;
      final largeur = (c.maxWidth - ecart * (colonnes - 1)) / colonnes;
      return Wrap(
        spacing: ecart,
        runSpacing: ecart,
        children: [
          for (var i = 0; i < 12; i++) SizedBox(width: largeur, child: _Case(DateTime(vue.annee, i + 1), vue.mois[i], haut, maintenant)),
        ],
      );
    });
  }
}

class _Case extends StatelessWidget {
  const _Case(this.mois, this.chiffres, this.haut, this.maintenant);
  final DateTime mois;
  final MoisDeSynthese? chiffres;
  final int haut;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = chiffres;
    final actuel = mois.year == maintenant.year && mois.month == maintenant.month;
    final part = m == null ? 0.0 : (m.depenses / haut).clamp(0.0, 1.0);
    final nom = majuscule(moisCourt(mois));
    return Semantics(
      button: m != null,
      label: '${majuscule(moisEtAnnee(mois))}\u00A0: ${m == null ? 'pas de données' : context.dit(m.depenses)}${actuel ? ', en cours' : ''}',
      excludeSemantics: true,
      child: Material(
        color: m == null ? Colors.transparent : Color.lerp(p.surface, p.miel, 0.08 + part * (p.sombre ? 0.32 : 0.42)),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: m == null ? null : () => ouvrirUnMois(context, mois),
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: actuel ? p.bissap : p.filet, width: actuel ? 1.6 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: manrope(13, graisse: 720, couleur: m == null ? p.texteDoux.withValues(alpha: 0.6) : p.texte)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(m == null ? '—' : context.f(m.depenses), style: fraunces(17, graisse: 600, couleur: m == null ? p.texteDoux.withValues(alpha: 0.6) : p.texte)),
                ),
                const SizedBox(height: 8),
                // Le trait du bas : la part du mois le plus cher de l'année.
                Container(
                  height: 4,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(color: p.pyrogravure.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(2)),
                  child: FractionallySizedBox(
                    widthFactor: part,
                    child: Container(decoration: BoxDecoration(color: p.mielProfond, borderRadius: BorderRadius.circular(2))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ————— Un mois —————

class EcranUnMois extends StatefulWidget {
  const EcranUnMois({super.key, required this.mois});
  final DateTime mois;

  @override
  State<EcranUnMois> createState() => _EcranUnMoisState();
}

class _EcranUnMoisState extends State<EcranUnMois> {
  late DateTime _mois = widget.mois;
  DateTime? _jour;
  String? _ouverte;
  (Donnees, DateTime, MoisVu)? _cache;

  MoisVu _calculer(EtatApp etat) {
    final c = _cache;
    if (c != null && identical(c.$1, etat.donnees) && c.$2 == _mois) return c.$3;
    final v = MoisVu(etat.donnees, _mois, etat.maintenant);
    _cache = (etat.donnees, _mois, v);
    return v;
  }

  void _aller(int n) => setState(() {
        _mois = DateTime(_mois.year, _mois.month + n);
        _jour = null;
        _ouverte = null;
      });

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final v = _calculer(etat);
    final premiere = premiereDonnee(etat.donnees);
    final avant = premiere != null && DateTime(_mois.year, _mois.month).isAfter(DateTime(premiere.year, premiere.month));
    final apres = DateTime(_mois.year, _mois.month).isBefore(DateTime(etat.maintenant.year, etat.maintenant.month));
    final precedent = DateTime(_mois.year, _mois.month - 1);
    final x = v.variationAvant;
    final enCours = v.periode.enCours(etat.maintenant);
    final operations = [for (final (o, _) in v.ici.grosses) o]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(
        title: Text(majuscule(moisEtAnnee(_mois))),
        actions: [
          IconButton(tooltip: 'Mois précédent', onPressed: avant ? () => _aller(-1) : null, icon: const Icon(Icons.chevron_left_rounded)),
          IconButton(tooltip: 'Mois suivant', onPressed: apres ? () => _aller(1) : null, icon: const Icon(Icons.chevron_right_rounded)),
          IconButton(tooltip: 'Exporter ce mois', onPressed: operations.isEmpty ? null : () => exporterOperations(context, operations), icon: const Icon(Icons.ios_share_rounded)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(enCours ? 'Dépensé jusqu’ici' : 'Dépensé ce mois-là', style: manrope(14, graisse: 650, couleur: p.texteDoux)),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(v.ici.total, taille: 46, graisse: 640)),
              const SizedBox(height: 2),
              Text(
                x == null
                    ? (v.avant == null ? 'Arzèka ne connaît pas le mois d’avant en entier.' : 'Rien de dépensé le mois d’avant à ce moment-là.')
                    : '${majuscule(parRapportAAvant(x))} : ${context.f(v.avant!.total)} en ${moisEtAnnee(precedent)}${enCours ? ' au même jour' : ''}.',
                style: manrope(13.5, graisse: 560, couleur: p.texteDoux, hauteur: 1.4),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _Chiffre(context.f(v.synthese.revenus), 'reçus')),
                Expanded(child: _Chiffre(context.f(v.synthese.excedent.abs()), v.synthese.excedent >= 0 ? 'gardés' : 'de plus que reçu', alerte: v.synthese.excedent < 0)),
                Expanded(child: _Chiffre('${v.ici.nombre}', pluriel(v.ici.nombre, 'dépense'))),
              ]),
            ]),
          ),
          if (v.ici.total > 0) ..._calebasses(context, etat, v),
          ..._jours(context, etat, v),
          if (operations.isNotEmpty) ...[
            const TitreSection('Les plus grosses'),
            for (final (o, _) in v.ici.grosses.take(5)) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: TextButton(
                onPressed: () => ouvrirOperations(context, Filtre(debut: v.periode.debut, fin: v.periode.fin), titre: majuscule(moisEtAnnee(_mois))),
                child: const Text('Toutes les opérations du mois'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: OutlinedButton.icon(
                onPressed: () => ouvrirMachine(context, periode: v.periode),
                icon: const Icon(Icons.history_rounded),
                label: const Text('Rejouer ce mois sans certaines dépenses'),
              ),
            ),
          ],
          if (v.ici.total == 0 && operations.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 18), child: Vide('Rien de dépensé ce mois-là.')),
        ],
      ),
    );
  }

  List<Widget> _calebasses(BuildContext context, EtatApp etat, MoisVu v) {
    final p = context.palette;
    final couleurs = couleursDesCalebasses(etat.donnees, etat.maintenant, p);
    final liste = v.ici.calebassesTriees;
    final total = math.max(1, v.ici.total);
    Color couleur(int i, String? id) => couleurs[id] ?? Color.lerp(p.texteDoux, p.surface, i.isEven ? 0.25 : 0.5)!;
    String part(int x) => '${(x * 100 / total).round()}$fine%';
    return [
      const TitreSection('Où c’est parti'),
      Center(
        child: Anneau(
          parts: [for (final (i, e) in liste.indexed) PartAnneau(etat.calebasse(e.key)?.nom ?? 'Sans calebasse', e.value, couleur(i, e.key))],
          description: 'Dépenses du mois\u00A0: ${[for (final e in liste) '${etat.calebasse(e.key)?.nom ?? 'Sans calebasse'} ${part(e.value)}'].join(', ')}.',
          taille: 208,
          epaisseur: 26,
          centre: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${liste.length} ${pluriel(liste.length, 'calebasse')}', style: manrope(12.5, graisse: 640, couleur: p.texteDoux)),
            FittedBox(child: Text(context.f(v.ici.total), style: fraunces(24, couleur: p.texte))),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      for (final (i, e) in liste.indexed) ...[
        InkWell(
          onTap: () => setState(() => _ouverte = _ouverte == e.key ? null : e.key),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
            child: Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: couleur(i, e.key), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 12),
              Icon(iconeDe(etat.calebasse(e.key)?.icone ?? 'autre'), size: 19, color: p.texteDoux),
              const SizedBox(width: 10),
              Expanded(
                child: DeuxBouts(
                  Text(etat.calebasse(e.key)?.nom ?? 'Sans calebasse', style: manrope(14.5, graisse: 640, couleur: p.texte)),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: context.f(e.value), style: fraunces(16, couleur: p.texte)),
                    TextSpan(text: '  ${part(e.value)}', style: manrope(12.5, graisse: 600, couleur: p.texteDoux)),
                  ])),
                ),
              ),
              Icon(_ouverte == e.key ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.texteDoux),
            ]),
          ),
        ),
        if (_ouverte == e.key) ..._interieur(context, etat, v, e.key, e.value),
      ],
    ];
  }

  /// Ce qu'une calebasse contient ce mois-là : ses sous-points, puis la liste de ses opérations.
  List<Widget> _interieur(BuildContext context, EtatApp etat, MoisVu v, String? id, int total) {
    final p = context.palette;
    final points = [for (final x in etat.donnees.sousPoints) if (x.calebasseId == id && (v.ici.parSousPoint[x.id] ?? 0) > 0) x]
      ..sort((a, b) => v.ici.parSousPoint[b.id]!.compareTo(v.ici.parSousPoint[a.id]!));
    final reste = total - points.fold<int>(0, (s, x) => s + v.ici.parSousPoint[x.id]!);
    final nom = etat.calebasse(id)?.nom ?? 'Sans calebasse';
    Widget ligne(String titre, int montant, Filtre filtre) => InkWell(
          onTap: () => ouvrirOperations(context, filtre, titre: titre),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(60, 6, 20, 6),
            child: DeuxBouts(
              Text(titre, style: manrope(14, graisse: 600, couleur: p.texte)),
              Text(context.f(montant), style: fraunces(15, couleur: p.texteDoux)),
            ),
          ),
        );
    final base = Filtre(calebasseId: id, debut: v.periode.debut, fin: v.periode.fin);
    return [
      for (final x in points) ligne(x.nom, v.ici.parSousPoint[x.id]!, base.copyWith(sousPointId: () => x.id)),
      if (points.isNotEmpty && reste > 0) ligne('Sans précision', reste, base),
      Padding(
        padding: const EdgeInsets.only(left: 48),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: id == null ? null : () => ouvrirOperations(context, base, titre: '$nom, ${moisEtAnnee(_mois)}'), child: const Text('Ses opérations')),
        ),
      ),
    ];
  }

  List<Widget> _jours(BuildContext context, EtatApp etat, MoisVu v) {
    final p = context.palette;
    if (v.ici.parJour.isEmpty) return const [];
    final choisi = _jour;
    return [
      const TitreSection('Jour après jour'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Carte(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(children: [
            CalendrierCauris(mois: _mois, parJour: v.ici.parJour, aujourdhui: jour(etat.maintenant), choisi: choisi, surChoix: (d) => setState(() => _jour = d)),
            const SizedBox(height: 6),
            const EchelleCauris(),
            const SizedBox(height: 4),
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
              Text('${v.ici.joursSansDepense} ${pluriel(v.ici.joursSansDepense, 'jour')} sans dépense. Touche un cauri.', style: manrope(12.5, couleur: p.texteDoux)),
          ]),
        ),
      ),
    ];
  }
}
