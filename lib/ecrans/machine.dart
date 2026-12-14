/// La machine à remonter le mois : rejouer un mois passé sans certaines dépenses, ou essayer un coup dur à partir
/// d'aujourd'hui. Rien de ce qu'on fait ici ne change les vraies données.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/montant.dart';
import '../composants/selecteur.dart';
import '../domaine/analyses.dart';
import '../domaine/calculs.dart';
import '../domaine/calendrier.dart';
import '../domaine/format.dart';
import '../domaine/machine.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'operations.dart';

/// [periode] : un mois précis à rejouer ; [coupDur] : ouvrir directement l'essai d'un coup dur.
void ouvrirMachine(BuildContext context, {Periode? periode, bool coupDur = false}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranMachine(periode: periode, coupDur: coupDur)));

class EcranMachine extends StatefulWidget {
  const EcranMachine({super.key, this.periode, this.coupDur = false});
  final Periode? periode;
  final bool coupDur;

  @override
  State<EcranMachine> createState() => _EcranMachineState();
}

class _EcranMachineState extends State<EcranMachine> {
  late bool _coupDur = widget.coupDur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('La machine à remonter le mois')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              _coupDur
                  ? 'Une paie en retard, une maladie, une moto en panne\u00A0: jusqu’à quel jour tu tiens, à partir de ce que tu as aujourd’hui.'
                  : 'Reprends un mois avec ses vrais chiffres, et retire ce que tu veux\u00A0: tu vois ce qui serait resté.',
              style: manrope(14.5, couleur: p.texteDoux, hauteur: 1.45),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SelecteurDoux<bool>(valeurs: const [false, true], choisie: _coupDur, libelle: (c) => c ? 'Un coup dur' : 'Rejouer un mois', surChoix: (c) => setState(() => _coupDur = c)),
          ),
          if (_coupDur) const _CoupDur() else _Rejouer(periode: widget.periode),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text('Rien de ce que tu fais ici ne change tes vrais comptes.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4)),
          ),
        ],
      ),
    );
  }
}

// ————— Rejouer un mois —————

class _Rejouer extends StatefulWidget {
  const _Rejouer({this.periode});
  final Periode? periode;

  @override
  State<_Rejouer> createState() => _RejouerState();
}

class _RejouerState extends State<_Rejouer> {
  late Periode? _periode = widget.periode;
  final Set<Levier> _leviers = {};
  int? _jour;
  (Donnees, Periode, Set<Levier>, Rejeu)? _cache;

  Rejeu _rejouer(EtatApp etat, Periode periode) {
    final c = _cache;
    if (c != null && identical(c.$1, etat.donnees) && c.$2.debut == periode.debut && c.$2.fin == periode.fin && c.$3.length == _leviers.length && c.$3.containsAll(_leviers)) return c.$4;
    final r = Rejeu(etat.donnees, periode, etat.maintenant, {..._leviers});
    _cache = (etat.donnees, periode, {..._leviers}, r);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final d = etat.donnees;
    final livre = etat.livre;
    final mois = [for (var i = 0; i >= -5; i--) ?moisDePaie(d, etat.maintenant, i)];
    final periode = _periode ?? (mois.length > 1 ? mois[1] : mois.firstOrNull);
    if (periode == null) return const Padding(padding: EdgeInsets.only(top: 20), child: Vide('Il faut au moins un mois noté pour le rejouer.'));
    final r = _rejouer(etat, periode);
    if (r.jours.isEmpty) return const Padding(padding: EdgeInsets.only(top: 20), child: Vide('Ce mois n’a pas encore commencé.'));
    final proposes = leviersProposes(d, periode, etat.maintenant);
    final i = _jour == null || _jour! >= r.jours.length ? r.jours.length - 1 : _jour!;
    final haut = math.max(1, r.rejoue.reduce(math.max));
    final enCours = periode.enCours(etat.maintenant);
    final phrase = _leviers.isEmpty
        ? 'Choisis ce que tu retires, plus bas.'
        : '${majuscule([for (final l in _leviers) l.nom(livre)].join(', '))}, tu aurais ${enCours ? 'aujourd’hui' : 'fini le mois avec'} ${context.f(r.garde)} de plus\u00A0: '
            '${context.f(r.rejoue.last)} au lieu de ${context.f(r.reel.last)}.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ChoixPuces<Periode>(
            defile: true,
            marges: const EdgeInsets.symmetric(horizontal: 20),
            valeurs: [...mois, if (widget.periode != null && !mois.any((m) => m.debut == widget.periode!.debut)) widget.periode!],
            choisie: [...mois, ?widget.periode].where((m) => m.debut == periode.debut && m.fin == periode.fin).firstOrNull,
            libelle: (m) => m.enCours(etat.maintenant) ? 'Ce mois-ci' : (m.debut.day == 1 && m.fin.day == 1 ? majuscule(moisEtAnnee(m.debut)) : 'Paie du ${jourEtMois(m.debut)}'),
            surChoix: (m) => setState(() {
              _periode = m;
              _leviers.clear();
              _jour = null;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            // La calebasse du soir choisi : elle se remplit quand on remonte le temps.
            ExcludeSemantics(child: CalebasseLiquide(niveau: (r.rejoue[i] / haut).clamp(0.0, 1.0), alerte: r.rejoue[i] < 0, taille: 92)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Le soir du ${dateCourte(r.jours[i])}', style: manrope(13.5, graisse: 650, couleur: p.texteDoux)),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(r.rejoue[i], taille: 34, couleur: r.rejoue[i] < 0 ? p.piment : p.texte)),
                if (_leviers.isNotEmpty) Text('pour de vrai\u00A0: ${context.f(r.reel[i])}', style: manrope(13, couleur: p.texteDoux)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Semantics(liveRegion: true, child: Text(phrase, style: manrope(15, graisse: 650, couleur: p.texte, hauteur: 1.4))),
        ),
        if (_leviers.isNotEmpty && r.manqueReel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(
              r.manqueRejoue == null
                  ? 'Tu n’aurais pas été à court\u00A0: pour de vrai, l’argent a manqué le ${dateCourte(r.manqueReel!)}.'
                  : 'L’argent aurait manqué le ${dateCourte(r.manqueRejoue!)} au lieu du ${dateCourte(r.manqueReel!)}.',
              style: manrope(13.5, graisse: 600, couleur: p.texteDoux, hauteur: 1.4),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Carte(
            padding: const EdgeInsets.fromLTRB(8, 14, 12, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Legende([(p.texteDoux, 'Pour de vrai'), (p.bissap, _leviers.isEmpty ? 'Rejoué' : 'Sans ce que tu as retiré')]),
              ),
              const SizedBox(height: 8),
              DeuxCourbes(
                jours: r.jours,
                reel: _leviers.isEmpty ? null : r.reel,
                autre: r.rejoue,
                choisi: _jour,
                surChoix: (x) => setState(() => _jour = x),
                description: 'L’argent de tous les jours, soir après soir, ${periode.jusqua(etat.maintenant).libelle}. Glisse le doigt pour remonter les jours.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: Text('Glisse le doigt sur les jours\u00A0: la calebasse se remplit quand tu remontes le temps.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.35)),
              ),
            ]),
          ),
        ),
        const TitreSection('Et si, ce mois-là…'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final l in proposes)
              FilterChip(
                label: Text(l.nom(livre)),
                selected: _leviers.contains(l),
                labelStyle: manrope(14, graisse: 650, couleur: _leviers.contains(l) ? p.surBissap : p.texte),
                onSelected: (oui) => setState(() => oui ? _leviers.add(l) : _leviers.remove(l)),
              ),
          ]),
        ),
        if (r.retirees.isNotEmpty) ...[
          TitreSection('Ce qui aurait été gardé', action: 'Tout voir', surAction: () => ouvrirOperations(context, _filtre(periode), titre: majuscule(periode.libelle))),
          for (final (o, part) in r.retirees.take(4))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(children: [
                Expanded(child: LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id))),
                if (part < o.montant) Text('dont ${context.f(part)}', style: manrope(12.5, couleur: p.texteDoux)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('${r.retirees.length} ${pluriel(r.retirees.length, 'dépense')} retirée${r.retirees.length > 1 ? 's' : ''}, ${context.f(r.garde)} en tout.', style: manrope(13, couleur: p.texteDoux)),
          ),
        ],
      ],
    );
  }

  static Filtre _filtre(Periode p) => Filtre(debut: p.debut, fin: p.fin, types: const {TypeOperation.depense});
}

// ————— Un coup dur —————

class _CoupDur extends StatefulWidget {
  const _CoupDur();

  @override
  State<_CoupDur> createState() => _CoupDurState();
}

class _CoupDurState extends State<_CoupDur> {
  CoupDur _c = const CoupDur(retard: 15);
  int? _jour;

  static const _idees = [
    ('Paie en retard de 15 jours', CoupDur(retard: 15)),
    ('Une maladie', CoupDur(depense: 25000)),
    ('La moto en panne', CoupDur(depense: 40000)),
    ('Les deux à la fois', CoupDur(retard: 15, depense: 40000)),
  ];

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final d = etat.donnees;
    final s = simulerCoupDur(d, etat.maintenant, _c);
    if (s == null) return const SizedBox.shrink();
    final avecEpargne = _c.avecEpargne || etat.livre.epargne <= 0 ? null : simulerCoupDur(d, etat.maintenant, _c.copyWith(avecEpargne: true));
    final rentrees = rentreesAttendues(d, etat.maintenant, plusJours(s.paie, -1));
    final jusqua = s.tientJusqua;
    final titre = s.tient
        ? 'Tu tiens jusqu’à la paie'
        : s.desAujourdhui
            ? 'L’argent manque dès aujourd’hui'
            : 'Tu tiens jusqu’au ${dateLongue(jusqua!)}';
    final detail = s.tient
        ? 'Le ${dateCourte(s.paie)}, il te resterait ${context.f(s.marge)}. Le jour le plus serré\u00A0: ${context.f(s.plusBas)}.'
        : 'Il manquerait ${context.f(-s.plusBas)} avant la paie du ${dateCourte(s.paie)}.';
    final i = _jour == null || _jour! >= s.jours.length ? null : _jour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ChoixPuces<CoupDur>(
            defile: true,
            marges: const EdgeInsets.symmetric(horizontal: 20),
            valeurs: [for (final (_, c) in _idees) c],
            choisie: _idees.where((x) => x.$2.retard == _c.retard && x.$2.depense == _c.depense).firstOrNull?.$2,
            libelle: (c) => _idees.firstWhere((x) => identical(x.$2, c)).$1,
            surChoix: (c) => setState(() {
              _c = c.copyWith(rentreesPerdues: _c.rentreesPerdues, avecEpargne: _c.avecEpargne);
              _jour = null;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Semantics(
            liveRegion: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titre, style: fraunces(28, graisse: 620, couleur: s.tient ? p.texte : p.piment)),
              const SizedBox(height: 4),
              Text(detail, style: manrope(14.5, graisse: 620, couleur: p.texte, hauteur: 1.4)),
              if (avecEpargne != null && !s.tient)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    avecEpargne.tient
                        ? 'Avec ton épargne (${context.f(etat.livre.epargne)}), tu tiendrais jusqu’à la paie.'
                        : 'Même avec ton épargne, l’argent manquerait le ${dateCourte(plusJours(avecEpargne.tientJusqua ?? etat.maintenant, 1))}.',
                    style: manrope(13.5, graisse: 600, couleur: p.texteDoux, hauteur: 1.4),
                  ),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Carte(
            padding: const EdgeInsets.fromLTRB(8, 14, 12, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              DeuxCourbes(
                jours: s.jours,
                autre: s.argent,
                estimee: true,
                choisi: i,
                surChoix: (x) => setState(() => _jour = x),
                description: 'L’argent prévu soir après soir jusqu’à la paie du ${dateCourte(s.paie)}. ${s.base}',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                child: Text(
                  i == null ? 'En pointillés\u00A0: une estimation. ${s.base}' : 'Le soir du ${dateCourte(s.jours[i])}\u00A0: ${context.f(s.argent[i])}.',
                  style: manrope(12.5, couleur: i == null ? p.texteDoux : p.texte, hauteur: 1.4),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Curseur('La paie arrive en retard', _c.retard, 0, 30, 1, _c.retard == 0 ? 'À l’heure' : '${_c.retard} ${pluriel(_c.retard, 'jour')}', (v) => setState(() => _c = _c.copyWith(retard: v))),
            LigneChamp(
              icone: Icons.medical_services_rounded,
              titre: 'Une dépense imprévue, aujourd’hui',
              valeur: _c.depense == 0 ? 'Aucune' : fcfa(_c.depense),
              surAppui: () async {
                final v = await demanderMontant(context, titre: 'Combien d’un coup\u00A0?', initial: _c.depense, zeroPossible: true);
                if (v != null) setState(() => _c = _c.copyWith(depense: v));
              },
            ),
            if (rentrees.isNotEmpty) ...[
              const EtiquetteChamp('Une rentrée qui ne vient pas'),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final a in rentrees)
                  FilterChip(
                    label: Text('${a.libelle}, ${context.f(a.montant)}'),
                    selected: _c.rentreesPerdues.contains(cleAttendu(a)),
                    onSelected: (oui) => setState(() => _c = _c.copyWith(rentreesPerdues: oui ? {..._c.rentreesPerdues, cleAttendu(a)} : ({..._c.rentreesPerdues}..remove(cleAttendu(a))))),
                  ),
              ]),
            ],
            if (etat.livre.epargne > 0)
              SwitchListTile(
                contentPadding: const EdgeInsets.only(top: 6),
                value: _c.avecEpargne,
                onChanged: (v) => setState(() => _c = _c.copyWith(avecEpargne: v)),
                title: Text('Compter aussi mon épargne', style: manrope(15, graisse: 640, couleur: p.texte)),
                subtitle: Text('${context.f(etat.livre.epargne)} mis de côté.', style: manrope(12.5, couleur: p.texteDoux)),
              ),
          ]),
        ),
      ],
    );
  }
}

/// Pour les autres écrans : la phrase courte du coup dur le plus courant, une paie en retard de quinze jours.
String resumeCoupDur(Donnees d, DateTime maintenant) {
  final s = simulerCoupDur(d, maintenant, const CoupDur(retard: 15));
  if (s == null) return 'Une paie en retard, une maladie\u00A0: jusqu’à quand tu tiens.';
  return s.tient ? 'Paie en retard de 15 jours\u00A0: tu tiens.' : 'Paie en retard de 15 jours\u00A0: tu tiens jusqu’au ${dateCourte(s.tientJusqua ?? jour(maintenant))}.';
}
