/// Le calendrier : le mois de paie et le mois civil, avec les dépenses, ce qui arrive, les notes, et l'argent de chaque soir.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/grille_mois.dart';
import '../composants/selecteur.dart';
import '../domaine/analyses.dart';
import '../domaine/calculs.dart';
import '../domaine/calendrier.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/verifications.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'ajouter.dart';
import 'carnet.dart';
import 'coquille.dart';
import 'mes_mois.dart';
import 'operations.dart';
import 'saisie.dart';

class EcranCalendrier extends StatefulWidget {
  const EcranCalendrier({super.key, this.jourDemande});

  /// Un jour à montrer, demandé depuis une autre page.
  final ValueNotifier<DateTime?>? jourDemande;

  @override
  State<EcranCalendrier> createState() => _EcranCalendrierState();
}

class _EcranCalendrierState extends State<EcranCalendrier> {
  bool _civil = false;
  int _decalage = 0;
  DateTime? _choisi;
  bool _versAvant = true;
  (Donnees, DateTime, bool, int, MoisVu)? _vu;

  @override
  void initState() {
    super.initState();
    _choisi = widget.jourDemande?.value;
    widget.jourDemande?.addListener(_demande);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_choisi != null && _vu == null) _placer(_choisi!);
  }

  @override
  void dispose() {
    widget.jourDemande?.removeListener(_demande);
    super.dispose();
  }

  void _demande() {
    final j = widget.jourDemande!.value;
    if (j != null && mounted) setState(() => _placer(j));
  }

  /// Affiche le mois qui contient ce jour.
  void _placer(DateTime j) {
    final etat = PorteeEtat.lire(context);
    _choisi = jour(j);
    if (!_civil) {
      for (var i = 0; i > -600; i--) {
        final m = moisDePaie(etat.donnees, etat.maintenant, i);
        if (m == null) break;
        if (m.contient(j)) {
          _decalage = i;
          return;
        }
      }
      for (var i = 1; i < 60; i++) {
        if (moisDePaie(etat.donnees, etat.maintenant, i)?.contient(j) ?? false) {
          _decalage = i;
          return;
        }
      }
      _civil = true;
    }
    _decalage = (j.year - etat.maintenant.year) * 12 + j.month - etat.maintenant.month;
  }

  void _aller(int n) => setState(() {
        _versAvant = n > 0;
        _decalage += n;
        _choisi = null;
      });

  MoisVu _calculer(EtatApp etat, Periode periode) {
    final auj = jour(etat.maintenant);
    final v = _vu;
    if (v != null && identical(v.$1, etat.donnees) && v.$2 == auj && v.$3 == _civil && v.$4 == _decalage) return v.$5;
    final m = MoisVu.de(etat.donnees, etat.maintenant, periode);
    _vu = (etat.donnees, auj, _civil, _decalage, m);
    return m;
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final auj = jour(etat.maintenant);
    final periode = _civil ? moisCivil(etat.maintenant, _decalage) : moisDePaie(etat.donnees, etat.maintenant, _decalage);
    if (periode == null) return const SizedBox.shrink();
    final m = _calculer(etat, periode);
    final choisi = _choisi != null && periode.contient(_choisi!) ? _choisi! : (periode.contient(auj) ? auj : periode.debut);
    final premier = premierJour(etat.donnees);
    final avant = _civil
        ? premier != null && !moisCivil(etat.maintenant, _decalage - 1).fin.isBefore(premier)
        : moisDePaie(etat.donnees, etat.maintenant, _decalage - 1) != null;
    final apres = _decalage < 24;
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
              child: Row(children: [
                Expanded(child: Semantics(header: true, child: Text('Calendrier', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6)))),
                if (!periode.contient(auj) || choisi != auj)
                  IconButton(
                    tooltip: 'Revenir à aujourd’hui',
                    icon: Icon(Icons.today_rounded, color: p.texteDoux),
                    onPressed: () => setState(() {
                      _versAvant = _decalage < 0;
                      _decalage = 0;
                      _choisi = auj;
                    }),
                  ),
                IconButton(tooltip: 'Mes mois, année par année', icon: Icon(Icons.calendar_view_month_rounded, color: p.texteDoux), onPressed: () => ouvrirMesMois(context)),
                IconButton(tooltip: 'Mon carnet', icon: Icon(Icons.menu_book_rounded, color: p.texteDoux), onPressed: () => ouvrirCarnet(context)),
              ]),
            ),
          ),
        ),
        _marge(
          SelecteurDoux<bool>(
            valeurs: const [false, true],
            choisie: _civil,
            libelle: (c) => c ? 'Mois civil' : 'Mois de paie',
            surChoix: (c) => setState(() {
              final j = choisi;
              _civil = c;
              _placer(j);
            }),
          ),
          haut: 10,
        ),
        SliverToBoxAdapter(child: _tete(context, etat, m, avant, apres)),
        SliverToBoxAdapter(
          child: GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -250 && apres) _aller(1);
              if (v > 250 && avant) _aller(-1);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Carte(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                child: Column(children: [
                  AnimatedSwitcher(
                    duration: context.calme ? Duration.zero : const Duration(milliseconds: 300),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (enfant, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: Offset(_versAvant ? 0.08 : -0.08, 0), end: Offset.zero).animate(a), child: enfant),
                    ),
                    layoutBuilder: (ici, _) => ici ?? const SizedBox.shrink(),
                    child: GrilleMois(
                      key: ValueKey((periode.debut, _civil)),
                      mois: m,
                      aujourdhui: auj,
                      semaine: etat.reglages!.joursDeTravail,
                      choisi: choisi,
                      surChoix: (j) => setState(() => _choisi = j),
                    ),
                  ),
                  const Padding(padding: EdgeInsets.fromLTRB(8, 10, 8, 2), child: SizedBox(width: double.infinity, child: LegendeDuMois())),
                ]),
              ),
            ),
          ),
        ),
        ..._jour(context, etat, m.le(choisi)!, auj),
        ..._ruban(context, m, choisi),
        ..._travail(context, etat, m, auj),
        ..._carnet(context, etat, auj),
        const SliverToBoxAdapter(child: SizedBox(height: 140)),
      ],
    );
  }

  Widget _marge(Widget enfant, {double haut = 0}) => SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(20, haut, 20, 0), child: enfant));
  Widget _titre(String t, {String? action, VoidCallback? surAction}) => SliverToBoxAdapter(child: TitreSection(t, action: action, surAction: surAction));

  Widget _tete(BuildContext context, EtatApp etat, MoisVu m, bool avant, bool apres) {
    final p = context.palette;
    final pe = m.periode;
    final titre = _civil ? majuscule(moisEtAnnee(pe.debut)) : 'Du ${jourEtMois(pe.debut)} au ${jourEtMois(pe.dernierJour)}${pe.dernierJour.year == etat.maintenant.year ? '' : ' ${pe.dernierJour.year}'}';
    final futur = pe.debut.isAfter(jour(etat.maintenant));
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: Row(children: [
        IconButton(tooltip: 'Mois précédent', onPressed: avant ? () => _aller(-1) : null, icon: const Icon(Icons.chevron_left_rounded)),
        Expanded(
          child: Column(children: [
            Text(titre, textAlign: TextAlign.center, style: manrope(16, graisse: 740, couleur: p.texte)),
            Text(
              futur ? 'À venir' : '${context.f(m.depenses)} dépensés · ${context.f(m.entrees)} reçus',
              textAlign: TextAlign.center,
              style: manrope(12.5, graisse: 560, couleur: p.texteDoux),
            ),
          ]),
        ),
        IconButton(tooltip: 'Mois suivant', onPressed: apres ? () => _aller(1) : null, icon: const Icon(Icons.chevron_right_rounded)),
      ]),
    );
  }

  // ————— Le jour touché —————

  List<Widget> _jour(BuildContext context, EtatApp etat, JourVu j, DateTime auj) {
    final p = context.palette;
    final futur = j.date.isAfter(auj);
    final phrases = [
      if (j.paie) futur || j.entree == 0 ? 'Jour de paie' : 'Ta paie est tombée',
      if (!futur && j.depense > 0) '${context.f(j.depense)} dépensés',
      if (!futur && j.entree > 0) '${context.f(j.entree)} reçus',
      if (!futur && j.depense <= 0 && j.entree == 0 && j.solde != null) 'rien dépensé',
      if (j.solde != null) futur ? 'environ ${context.f(j.solde!)} au soir' : '${context.f(j.solde!)} au soir',
    ];
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 12, 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${majuscule(dateLongue(j.date))}${j.date == auj ? ', aujourd’hui' : ''}', style: manrope(18, graisse: 760, couleur: p.texte, espacement: -0.2)),
                  const SizedBox(height: 2),
                  Text(
                    phrases.isEmpty ? (futur ? 'Rien de prévu ce jour-là.' : '$nomApp ne connaît pas ce jour.') : majuscule('${phrases.join(', ')}.'),
                    style: manrope(13.5, graisse: 540, couleur: p.texteDoux, hauteur: 1.4),
                  ),
                ]),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Noter pour ce jour',
              style: IconButton.styleFrom(backgroundColor: p.bissap.withValues(alpha: p.sombre ? 0.2 : 0.1), foregroundColor: p.bissap),
              icon: const Icon(Icons.add_rounded),
              onPressed: () => ouvrirAjout(context, date: j.date),
            ),
          ]),
        ),
      ),
      SliverList.list(children: [
        for (final a in j.attendus) LigneAttendu(a),
        for (final n in j.notes) LigneNote(n, avecDate: false),
        for (final o in j.operations) LigneOperation(operation: o, surAppui: () => ouvrirDetail(context, o.id)),
      ]),
      _marge(
        Wrap(spacing: 8, runSpacing: 4, children: [
          ActionChip(avatar: Icon(Icons.edit_note_rounded, size: 18, color: p.texteDoux), label: const Text('Écrire une note'), onPressed: () => ouvrirNote(context, date: j.date)),
          if (!futur)
            ActionChip(avatar: Icon(Icons.shopping_basket_rounded, size: 18, color: p.texteDoux), label: const Text('Une dépense'), onPressed: () => ouvrirSaisie(context, date: j.date))
          else
            ActionChip(
              avatar: Icon(Icons.north_east_rounded, size: 18, color: p.texteDoux),
              label: const Text('Prévoir une dépense'),
              onPressed: () => ouvrirNote(context, date: j.date, genre: GenreNote.depense),
            ),
        ]),
        haut: 10,
      ),
    ];
  }

  // ————— L'argent, soir après soir —————

  List<Widget> _ruban(BuildContext context, MoisVu m, DateTime choisi) {
    final p = context.palette;
    final points = [for (final j in m.jours) if (j.solde != null) PointArgent(j.date, j.solde!, prevu: j.prevu)];
    if (points.length < 3) return const [];
    final veille = m.veille;
    return [
      _titre('L’argent, soir après soir'),
      _marge(Carte(
        padding: const EdgeInsets.fromLTRB(10, 14, 12, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RubanDuMois(points, periode: m.periode, choisi: points.any((x) => x.date == choisi) ? choisi : null, surChoix: (j) => setState(() => _choisi = j)),
          const SizedBox(height: 10),
          if (veille != null) ...[
            _phrase(
              context,
              m.sousZero != null
                  ? 'À ce rythme, tes comptes passeraient sous zéro le ${dateCourte(m.sousZero!)}.'
                  : 'À ce rythme, il te resterait environ ${context.f(veille.solde!)} la veille de la paie.',
              alerte: m.sousZero != null,
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                'En pointillés\u00A0: ${context.f(m.parJour!)} par jour comme cette dernière semaine, et chaque échéance à sa date. L’argent attendu n’est pas compté tant qu’il n’est pas là.'
                '${m.sansDate > 0 ? ' ${context.f(m.sansDate)} de charges n’ont pas de date\u00A0: la courbe ne les voit pas.' : ''}',
                style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ),
            if (m.sansDate > 0)
              TextButton(onPressed: () => ouvrirEcheance(context), child: const Text('Dater une charge')),
          ] else
            _phrase(context, 'Comptes courants seulement, sans ton épargne.', alerte: false),
        ]),
      )),
    ];
  }

  Widget _phrase(BuildContext context, String texte, {required bool alerte}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (alerte) ...[Icon(Icons.error_outline_rounded, size: 19, color: p.piment), const SizedBox(width: 8)],
        Expanded(child: Text(texte, style: manrope(14, graisse: 640, couleur: alerte ? p.piment : p.texte, hauteur: 1.4))),
      ]),
    );
  }

  // ————— Le mois de travail —————

  List<Widget> _travail(BuildContext context, EtatApp etat, MoisVu m, DateTime auj) {
    final p = context.palette;
    final r = etat.reglages!;
    final semaine = r.joursDeTravail;
    final ouvres = joursOuvres(m.periode, semaine);
    final demain = plusJours(auj, 1);
    final faits = joursOuvres(Periode(m.periode.debut, m.periode.fin.isBefore(demain) ? m.periode.fin : (m.periode.debut.isAfter(demain) ? m.periode.debut : demain)), semaine);
    final paie = m.jours.where((j) => j.paie && !j.date.isBefore(auj)).firstOrNull?.date ?? (m.periode.fin.isAfter(auj) && !_civil ? m.periode.fin : null);
    final heures = [for (final j in m.jours) for (final n in j.notes) if (n.genre == GenreNote.travail) n];
    final weekend = paie != null && paie.weekday >= 6;
    final veilleOuvree = paie == null ? null : plusJours(paie, -(paie.weekday - 5));
    final lundi = paie == null ? null : plusJours(paie, 8 - paie.weekday);
    return [
      _titre('Ton mois de travail', action: 'Mes jours', surAction: () => choisirJoursDeTravail(context)),
      _marge(Carte(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: _Chiffre('$ouvres', pluriel(ouvres, 'jour travaillé', 'jours travaillés'))),
            Expanded(child: _Chiffre('${ouvres - faits}', 'encore devant toi')),
            if (ouvres > 0 && r.salaireHabituel > 0) Expanded(flex: 2, child: _Chiffre(context.f(r.salaireHabituel ~/ ouvres), 'pour un jour de travail')),
          ]),
          if (ouvres > 0) ...[
            const SizedBox(height: 14),
            _Avancement(faits: faits, total: ouvres),
          ],
          const SizedBox(height: 12),
          Text(
            '${semaineEnMots(semaine)} Les jours fériés ne sont pas retirés\u00A0: note-les dans ton carnet.',
            style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.45),
          ),
          if (weekend) ...[
            const SizedBox(height: 12),
            Bandeau(
              icone: Icons.event_busy_rounded,
              texte: 'La paie du ${dateCourte(paie)} tombe un ${paie.weekday == 6 ? 'samedi' : 'dimanche'}. Elle peut arriver dès le ${dateCourte(veilleOuvree!)} ou seulement le ${dateCourte(lundi!)}\u00A0: garde de quoi tenir jusque-là.',
            ),
          ],
        ]),
      )),
      if (heures.isNotEmpty) ...[
        _marge(Text('À vérifier sur ton bulletin', style: manrope(14, graisse: 700, couleur: p.texteDoux)), haut: 18),
        SliverList.list(children: [for (final n in heures) LigneNote(n)]),
      ] else
        _marge(
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: Icon(Icons.work_outline_rounded, size: 18, color: p.texteDoux),
              label: const Text('Noter des heures ou une absence'),
              onPressed: () => ouvrirNote(context, date: _choisi, genre: GenreNote.travail),
            ),
          ),
          haut: 10,
        ),
    ];
  }

  // ————— Le carnet —————

  List<Widget> _carnet(BuildContext context, EtatApp etat, DateTime auj) {
    final prochaines = [
      for (final n in etat.donnees.notes)
        if (!etat.livre.reglee(n) && !n.date.isBefore(auj)) n,
    ]..sort((a, b) => a.date.compareTo(b.date));
    return [
      _titre('Dans ton carnet', action: 'Ouvrir', surAction: () => ouvrirCarnet(context)),
      if (prochaines.isEmpty)
        const SliverToBoxAdapter(child: Vide('Rien à venir. Écris une note comme tu parles\u00A0: $nomApp y lit le jour et la somme.'))
      else
        SliverList.list(children: [for (final n in prochaines.take(4)) LigneNote(n)]),
    ];
  }
}

class _Chiffre extends StatelessWidget {
  const _Chiffre(this.valeur, this.nom);
  final String valeur;
  final String nom;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(valeur, style: fraunces(26, couleur: p.texte))),
        Text(nom, style: manrope(12, graisse: 580, couleur: p.texteDoux, hauteur: 1.3)),
      ]),
    );
  }
}

/// Un trait par jour travaillé : plein quand il est derrière soi.
class _Avancement extends StatelessWidget {
  const _Avancement({required this.faits, required this.total});
  final int faits;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ExcludeSemantics(
      child: Row(children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: Container(
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(color: i < faits ? p.serieMiel : p.surfaceRelevee, borderRadius: BorderRadius.circular(4)),
            ),
          ),
      ]),
    );
  }
}

/// « Du lundi au vendredi. »
String semaineEnMots(Set<int> s) {
  if (s.isEmpty) return 'Choisis les jours où tu travailles.';
  final tri = s.toList()..sort();
  final noms = [for (final j in tri) RythmeSemaine.jours[j - 1]];
  final suite = tri.length > 2 && tri.last - tri.first == tri.length - 1;
  return suite ? 'Du ${noms.first} au ${noms.last}.' : 'Le ${noms.join(', ')}.';
}

Future<void> choisirJoursDeTravail(BuildContext context) async {
  final etat = PorteeEtat.lire(context);
  var choix = {...etat.reglages!.joursDeTravail};
  final nouveaux = await ouvrirFeuille<Set<int>>(
    context,
    (context) => StatefulBuilder(
      builder: (context, changer) => FeuilleFormulaire(
        titre: 'Quels jours travailles-tu\u00A0?',
        sousTitre: '$nomApp compte tes jours travaillés dans le mois, et ce que vaut un jour de travail.',
        bouton: 'Enregistrer',
        surValider: () => Navigator.pop(context, choix),
        children: [
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final (i, nom) in RythmeSemaine.jours.indexed)
              FilterChip(
                label: Text(majuscule(nom)),
                selected: choix.contains(i + 1),
                labelStyle: manrope(14, graisse: 650, couleur: choix.contains(i + 1) ? context.palette.surBissap : context.palette.texte),
                onSelected: (oui) => changer(() => choix = oui ? {...choix, i + 1} : ({...choix}..remove(i + 1))),
              ),
          ]),
        ],
      ),
    ),
  );
  if (nouveaux != null && context.mounted) await agir(context, () => etat.modifierReglages(etat.reglages!.copyWith(joursDeTravail: nouveaux)));
}

/// La semaine en cours, pour « Mon mois » : on touche un jour, le calendrier s'ouvre dessus.
class MaSemaine extends StatelessWidget {
  const MaSemaine({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final auj = jour(etat.maintenant);
    final lundi = plusJours(auj, 1 - auj.weekday);
    final m = MoisVu.de(etat.donnees, etat.maintenant, Periode(lundi, plusJours(lundi, 7)));
    final reste = [for (final j in m.jours) if (!j.date.isBefore(auj)) ...j.attendus.where((a) => !a.entrant)];
    final notes = [for (final j in m.jours) if (!j.date.isBefore(auj)) ...j.notes.where((n) => !etat.livre.reglee(n))];
    void aller(DateTime j) => CoquilleState.de(context)?.aller(Onglet.calendrier, jour: j);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Carte(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          BandeSemaine(semaine: m, aujourdhui: auj, travail: etat.reglages!.joursDeTravail, surChoix: aller),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(
              [
                '${context.f(m.depenses)} dépensés depuis lundi',
                if (reste.isNotEmpty) '${context.f(reste.fold(0, (s, a) => s + a.montant))} à payer d’ici dimanche',
                if (notes.isNotEmpty) '${notes.length} ${pluriel(notes.length, 'note')} à suivre',
              ].join(' · '),
              style: manrope(13, graisse: 570, couleur: p.texteDoux, hauteur: 1.45),
            ),
          ),
        ]),
      ),
    );
  }
}
