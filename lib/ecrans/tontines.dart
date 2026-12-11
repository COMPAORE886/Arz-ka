/// Les tontines : où en est le cercle, ce que j'ai mis, quand vient mon tour.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/cercle_tontine.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'liens.dart';
import 'operations.dart';

void ouvrirTontines(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranTontines()));

const _rythmes = [Rythme.hebdomadaire, Rythme.quinzaine, Rythme.mensuel, Rythme.trimestriel];

class EcranTontines extends StatelessWidget {
  const EcranTontines({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final ouvertes = [for (final t in etat.donnees.tontines) if (!t.close) SuiviTontine(t, etat.livre)];
    final closes = [for (final t in etat.donnees.tontines) if (t.close) t];
    return Scaffold(
      appBar: AppBar(title: const Text('Mes tontines')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          if (ouvertes.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                '$nomApp suit ta place dans le cercle\u00A0: ce que tu as mis, les cotisations qui arrivent et le jour de ta cagnotte. Les autres membres n’y figurent pas.',
                style: manrope(14.5, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ),
          for (final s in ouvertes) Padding(padding: const EdgeInsets.only(bottom: 14), child: _CarteTontine(s)),
          OutlinedButton.icon(
            onPressed: () => ouvrirFeuille<void>(context, (_) => const _FormulaireTontine()),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajouter une tontine'),
          ),
          if (closes.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Closes', style: manrope(14, graisse: 680, couleur: p.texteDoux)),
            for (final t in closes)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.groups_rounded, color: p.texteDoux),
                title: Text(t.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
                subtitle: Text('${t.parts} tours de ${context.f(t.cotisation)}', style: manrope(13, couleur: p.texteDoux)),
                onTap: () => ouvrirDetailTontine(context, t.id),
              ),
          ],
        ],
      ),
    );
  }
}

class _CarteTontine extends StatelessWidget {
  const _CarteTontine(this.suivi);
  final SuiviTontine suivi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = suivi.tontine;
    final maintenant = PorteeEtat.de(context).maintenant;
    final tour = suivi.tourEnCours(maintenant);
    return Carte(
      surAppui: () => ouvrirDetailTontine(context, t.id),
      child: Row(
        children: [
          CercleTontine(parts: t.parts, tour: tour, monTour: t.monTour, taille: 96),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.nom, style: manrope(16, graisse: 720, couleur: p.texte)),
                const SizedBox(height: 4),
                Text(
                  '${context.f(t.cotisation)} ${t.rythme.libelle.toLowerCase()}\n${_phraseDuTour(suivi, maintenant)}',
                  style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _phraseDuTour(SuiviTontine s, DateTime maintenant) {
  if (s.aRecu) return 'Tu as eu ta cagnotte.';
  final jours = ecartJours(maintenant, s.monTour);
  if (jours < 0) return 'Ton tour était le ${dateCourte(s.monTour)}.';
  if (jours == 0) return 'C’est ton tour aujourd’hui.';
  return 'Ton tour\u00A0: le ${s.monTour.year == maintenant.year ? dateCourte(s.monTour) : dateAvecAnnee(s.monTour)}.';
}

void ouvrirDetailTontine(BuildContext context, String id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _DetailTontine(id)));

class _DetailTontine extends StatelessWidget {
  const _DetailTontine(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final t = etat.donnees.tontines.where((x) => x.id == id).firstOrNull;
    if (t == null) return const Scaffold();
    final s = SuiviTontine(t, etat.livre);
    final tour = s.tourEnCours(etat.maintenant);
    final finie = tour > t.parts;
    final suite = [for (final a in attendus(etat.donnees, etat.maintenant, plusMois(etat.maintenant, 2))) if (a.id == id) a];
    final mouvements = [for (final o in etat.donnees.operations) if (o.tontineId == id) o];
    return Scaffold(
      appBar: AppBar(
        title: Text(t.nom),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Autres actions',
            onSelected: (v) => _action(context, etat, t, v, mouvements.isNotEmpty),
            itemBuilder: (_) => [
              if (mouvements.isEmpty) const PopupMenuItem(value: 'modifier', child: Text('Modifier')),
              const PopupMenuItem(value: 'recommencer', child: Text('Recommencer un cercle')),
              PopupMenuItem(value: 'clore', child: Text(t.close ? 'Rouvrir' : 'Clore')),
              const PopupMenuItem(value: 'supprimer', child: Text('Supprimer')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          const SizedBox(height: 8),
          Center(
            child: CercleTontine(
              parts: t.parts,
              tour: tour,
              monTour: t.monTour,
              taille: 244,
              centre: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(finie ? 'Cercle fini' : 'Tour $tour sur ${t.parts}', textAlign: TextAlign.center, style: manrope(14, graisse: 680, couleur: p.texteDoux)),
                  const SizedBox(height: 4),
                  FittedBox(child: Text(context.f(t.cagnotte), style: fraunces(28, couleur: p.texte))),
                  Text('la cagnotte', style: manrope(12.5, couleur: p.texteDoux)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              children: [
                Text(_phraseDuTour(s, etat.maintenant), textAlign: TextAlign.center, style: manrope(16, graisse: 700, couleur: p.texte)),
                const SizedBox(height: 6),
                Text(
                  'Tu as mis ${context.f(s.cotise)}${s.aRecu ? ' et reçu ${context.f(s.recu)}' : ''}. '
                  '${s.position > 0 ? 'Le cercle te doit ${context.f(s.position)}.' : s.position < 0 ? 'Il te reste ${context.f(-s.position)} à rendre au cercle.' : ''}',
                  textAlign: TextAlign.center,
                  style: manrope(14, couleur: p.texteDoux, hauteur: 1.45),
                ),
              ],
            ),
          ),
          if (suite.isNotEmpty) ...[
            const TitreSection('À faire'),
            for (final a in suite) LigneAttendu(a),
          ],
          const TitreSection('Tous les tours'),
          for (var i = 1; i <= t.parts; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 34, child: Text('$i', style: fraunces(16, couleur: i == t.monTour ? p.bissap : p.texteDoux))),
                  Expanded(
                    child: Text(
                      '${dateAvecAnnee(s.date(i))}${i == t.monTour ? ', ton tour' : ''}',
                      style: manrope(14.5, graisse: i == t.monTour ? 720 : 560, couleur: p.texte),
                    ),
                  ),
                  Text(s.cotisationFaite(i) ? 'payé' : (i < tour ? 'pas noté' : ''), style: manrope(13, graisse: 620, couleur: s.cotisationFaite(i) ? p.nere : p.texteDoux)),
                ],
              ),
            ),
          if (mouvements.isNotEmpty) ...[
            const TitreSection('Ce qui a bougé'),
            for (final o in mouvements) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
          ],
          BlocLiens(Lien(CibleLien.tontine, id), sansOperations: true),
        ],
      ),
    );
  }

  Future<void> _action(BuildContext context, EtatApp etat, Tontine t, String action, bool servie) async {
    final nav = Navigator.of(context);
    switch (action) {
      case 'modifier':
        await ouvrirFeuille<void>(context, (_) => _FormulaireTontine(modele: t, existante: true));
      case 'recommencer':
        await ouvrirFeuille<void>(context, (_) => _FormulaireTontine(modele: t));
      case 'clore':
        if (t.close || await confirmer(context, titre: 'Clore «\u00A0${t.nom}\u00A0»\u00A0?', texte: 'Plus de rappels. Ce que tu as mis et reçu reste dans l’histoire.', oui: 'Clore')) {
          if (context.mounted) await agir(context, () => etat.enregistrerTontine(t.copyWith(close: !t.close)));
        }
      case 'supprimer':
        if (await confirmer(context, titre: 'Supprimer «\u00A0${t.nom}\u00A0»\u00A0?', texte: 'La tontine disparaît $deApp.', oui: 'Supprimer', danger: true) &&
            context.mounted &&
            await agir(context, () => etat.supprimerTontine(t.id))) {
          nav.pop();
        }
    }
  }
}

class _FormulaireTontine extends StatefulWidget {
  const _FormulaireTontine({this.modele, this.existante = false});
  final Tontine? modele;
  final bool existante;

  @override
  State<_FormulaireTontine> createState() => _FormulaireTontineState();
}

class _FormulaireTontineState extends State<_FormulaireTontine> {
  late final Tontine? _t = widget.modele;
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final _nom = TextEditingController(text: _t?.nom ?? '');
  late int _cotisation = _t?.cotisation ?? 0;
  late Rythme _rythme = _t?.rythme ?? Rythme.mensuel;
  late int _parts = _t?.parts ?? 10;
  late int _monTour = _t?.monTour ?? 1;
  late DateTime _debut = widget.existante ? _t!.debut : plusJours(_etat.maintenant, 1);

  /// Null : Arzèka propose d'après les tours déjà passés.
  late int? _mis = widget.existante ? _t!.dejaMis : null;
  late bool? _recue = widget.existante ? _t!.dejaRecu > 0 : null;

  bool get _commencee => _debut.isBefore(jour(_etat.maintenant));
  int get _toursPasses => [for (var i = 0; i < _parts; i++) if (dateDuTour(_debut, _rythme, i).isBefore(jour(_etat.maintenant))) i].length;
  int get _dejaMis => _commencee ? (_mis ?? _toursPasses * _cotisation) : 0;
  bool get _dejaRecue => _commencee && (_recue ?? _monTour <= _toursPasses);
  late final String? _calebasse = _t?.calebasseId ??
      (_etat.calebassesActives.where((c) => c.icone == 'cercle').firstOrNull ?? _etat.calebassesActives.where((c) => c.genre == Genre.engagement).firstOrNull)?.id;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Future<void> _nombre(String titre, int actuel, int maximum, ValueChanged<int> surChoix) async {
    final texte = await ouvrirFeuille<int>(
      context,
      (context) => SafeArea(
        child: GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var i = maximum == 52 ? 2 : 1; i <= maximum; i++)
              Semantics(
                button: true,
                selected: i == actuel,
                label: '$titre $i',
                child: Material(
                  color: i == actuel ? context.palette.bissapPlein : context.palette.surfaceRelevee,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(context, i),
                    child: ExcludeSemantics(child: Center(child: Text('$i', style: fraunces(17, couleur: i == actuel ? context.palette.surBissap : context.palette.texte)))),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (texte != null) setState(() => surChoix(texte));
  }

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    final fin = dateDuTour(_debut, _rythme, _parts - 1);
    return FeuilleFormulaire(
      titre: widget.existante ? 'Modifier la tontine' : 'Nouvelle tontine',
      sousTitre: _cotisation == 0
          ? null
          : 'Ta cagnotte\u00A0: ${fcfa(_cotisation * _parts)}, le ${dateAvecAnnee(dateDuTour(_debut, _rythme, _monTour - 1))}. Dernier tour le ${dateAvecAnnee(fin)}.',
      bouton: 'Enregistrer',
      surValider: _cotisation <= 0 || _nom.text.trim().isEmpty
          ? null
          : () async {
              final t = Tontine(
                id: widget.existante ? _t!.id : _etat.nouvelIdentifiant('t'),
                nom: _nom.text.trim(),
                cotisation: _cotisation,
                rythme: _rythme,
                debut: jour(_debut),
                parts: _parts,
                monTour: _monTour,
                dejaMis: _dejaMis,
                dejaRecu: _dejaRecue ? _cotisation * _parts : 0,
                calebasseId: _calebasse,
              );
              if (await agir(context, () => _etat.enregistrerTontine(t))) nav.pop();
            },
      children: [
        TextField(
          controller: _nom,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nom', hintText: 'Tontine du bureau, des femmes du quartier…'),
        ),
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Ce que tu mets à chaque tour',
          aide: 'Si tu as deux mains, mets le double.',
          valeur: fcfa(_cotisation),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Cotisation', initial: _cotisation);
            if (v != null) setState(() => _cotisation = v);
          },
        ),
        const EtiquetteChamp('Rythme'),
        ChoixPuces<Rythme>(valeurs: _rythmes, choisie: _rythme, libelle: (r) => r.libelle, surChoix: (r) => setState(() => _rythme = r)),
        LigneChamp(
          icone: Icons.groups_rounded,
          titre: 'Nombre de tours',
          aide: 'Autant que de mains dans le cercle.',
          valeur: '$_parts',
          surAppui: () => _nombre('Tours', _parts, 52, (v) {
            _parts = v;
            if (_monTour > v) _monTour = v;
          }),
        ),
        LigneChamp(icone: Icons.star_rounded, titre: 'Ton tour', valeur: _monTour == 1 ? 'Le 1er' : 'Le ${_monTour}e', surAppui: () => _nombre('Le tour', _monTour, _parts, (v) => _monTour = v)),
        LigneChamp(
          icone: Icons.event_rounded,
          titre: 'Premier tour',
          aide: 'Si la tontine a déjà commencé, mets sa vraie date.',
          valeur: dateAvecAnnee(_debut),
          surAppui: () async {
            final n = _etat.maintenant;
            final d = await demanderDate(context, initiale: _debut, premiere: DateTime(n.year - 4), derniere: DateTime(n.year + 2));
            if (d != null) setState(() => _debut = d);
          },
        ),
        if (_commencee) ...[
          LigneChamp(
            icone: Icons.history_rounded,
            titre: 'Déjà mis avant $nomApp',
            aide: '$_toursPasses ${pluriel(_toursPasses, 'tour passé', 'tours passés')}.',
            valeur: fcfa(_dejaMis),
            montant: true,
            surAppui: () async {
              final v = await demanderMontant(context, titre: 'Ce que tu as déjà mis', initial: _dejaMis, zeroPossible: true);
              if (v != null) setState(() => _mis = v);
            },
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            value: _dejaRecue,
            onChanged: (v) => setState(() => _recue = v),
            title: Text('J’ai déjà eu ma cagnotte', style: manrope(15, graisse: 620, couleur: context.palette.texte)),
          ),
        ],
      ],
    );
  }
}
