/// Le jour de paie : dire ce qui est arrivé, le répartir dans les calebasses, et voir tomber les cauris.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/clavier.dart';
import '../composants/curseur_elastique.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/montant.dart';
import '../composants/pluie_cauris.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/paie.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'coquille.dart';

/// Ouvre la paie ; une fois validée, on revient sur « Mon mois » pour voir le nouveau mois.
/// Sans [ficheId], on propose la fiche attendue autour d'aujourd'hui, s'il y en a une.
Future<void> ouvrirPaie(BuildContext context, {String? ficheId}) async {
  final etat = PorteeEtat.lire(context);
  final nav = Navigator.of(context);
  final fiche = ficheId ?? _ficheAttendue(etat)?.id;
  final validee = await nav.push<bool>(MaterialPageRoute(builder: (_) => EcranPaie(ficheId: fiche)));
  if (validee != true) return;
  nav.popUntil((r) => r.isFirst);
  CoquilleState.enVue?.aller(Onglet.mois);
  final suivi = etat.donnees.fiches.where((f) => f.id == fiche).map((f) => SuiviFiche(f, etat.livre)).firstOrNull;
  if (suivi != null && suivi.reste > 0 && nav.mounted) annoncer(nav.context, 'Paie notée. Il manque encore ${fcfa(suivi.reste)} sur ta fiche.');
}

Fiche? _ficheAttendue(EtatApp etat) {
  int ecart(Fiche f) => ecartJours(f.prevueLe, etat.maintenant).abs();
  final attendues = [
    for (final f in etat.donnees.fiches)
      if (ecart(f) <= 15 && SuiviFiche(f, etat.livre).reste > 0) f,
  ]..sort((a, b) => ecart(a).compareTo(ecart(b)));
  return attendues.firstOrNull;
}

class EcranPaie extends StatefulWidget {
  const EcranPaie({super.key, this.ficheId});
  final String? ficheId;

  @override
  State<EcranPaie> createState() => _EcranPaieState();
}

class _EcranPaieState extends State<EcranPaie> {
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final SuiviFiche? _fiche =
      _etat.donnees.fiches.where((f) => f.id == widget.ficheId).map((f) => SuiviFiche(f, _etat.livre)).firstOrNull;
  late final Cycle _enCours = cycleEnCours(_etat.donnees, _etat.maintenant)!;

  int _etape = 0;
  late int _montant = _fiche?.reste ?? _etat.reglages!.salaireHabituel;
  late DateTime _date = _etat.maintenant;
  late String _compte = _compteDuSalaire();

  /// Le reste d'un salaire ou un deuxième employeur complète le mois : il n'en commence pas un autre.
  late bool _nouveauMois = (_fiche?.recu ?? 0) == 0 && (_enCours.depart || ecartJours(_enCours.debut, _date) == 0 || ecartJours(_enCours.debut, _date) > 14);
  Map<String, int> _repartition = {};

  String _compteDuSalaire() {
    final dernier = _etat.donnees.operations.where((o) => o.type == TypeOperation.salaire).firstOrNull?.compteId;
    return _etat.comptesCourants.any((c) => c.id == dernier) ? dernier! : _etat.compteHabituel;
  }

  /// Ce que le mois d'avant laisse au nouveau. Négatif s'il a fini à découvert.
  int get _report => ecartJours(_enCours.debut, _date) == 0 ? _enCours.apport : resteDuCycle(_etat.donnees, _enCours, jour(_date));
  int get _total => _montant + _report;

  void _proposer() {
    final calebasses = _etat.calebassesActives;
    final habituel = {for (final c in calebasses) c.id: c.prevu};
    final somme = habituel.values.fold(0, (a, b) => a + b);
    // Comme le mois dernier si ça tient dans l'argent reçu ; sinon ramené à ce qu'il y a.
    _repartition = somme <= _total ? habituel : proposerRepartition(calebasses, _total < 0 ? 0 : _total);
  }

  Future<void> _valider() async {
    final nav = Navigator.of(context);
    final fait = await agir(
      context,
      () => _nouveauMois
          ? _etat.declarerPaie(montant: _montant, repartition: _repartition, compteId: _compte, ficheId: _fiche?.fiche.id, date: _date)
          : _etat.encaisserSalaire(montant: _montant, compteId: _compte, ficheId: _fiche?.fiche.id, date: _date),
    );
    if (!fait || !mounted) return;
    HapticFeedback.heavyImpact();
    lancerPluieDeCauris(context);
    nav.pop(true);
  }

  Future<void> _choisirDate() async {
    final d = await demanderDate(context, initiale: _date, premiere: _enCours.debut, derniere: _etat.maintenant, aide: 'Quand est-il arrivé\u00A0?');
    if (d != null) setState(() => _date = ecartJours(d, _etat.maintenant) == 0 ? _etat.maintenant : DateTime(d.year, d.month, d.day, 8));
  }

  Future<void> _choisirCompte() async {
    final c = await ouvrirFeuille<String>(
      context,
      (context) => FeuilleFormulaire(titre: 'Sur quel compte\u00A0?', children: [
        for (final c in _etat.comptesCourants)
          LigneChamp(icone: Icons.account_balance_wallet_rounded, titre: c.nom, valeur: c.type.libelle, surAppui: () => Navigator.pop(context, c.id)),
      ]),
    );
    if (c != null) setState(() => _compte = c);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _etape == 0,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) setState(() => _etape = 0);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_etape == 0 ? 'Jour de paie' : 'Répartir ${fcfa(_total)}')),
        body: SafeArea(
          top: false,
          child: AnimatedSwitcher(
            duration: context.calme ? Duration.zero : const Duration(milliseconds: 280),
            child: _etape == 0 ? _recu(context) : _repartir(context),
          ),
        ),
      ),
    );
  }

  Widget _recu(BuildContext context) {
    final p = context.palette;
    final fiche = _fiche;
    final manque = fiche == null ? 0 : fiche.reste - _montant;
    return Column(
      key: const ValueKey('montant'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            children: [
              Text('Combien as-tu reçu\u00A0?', style: manrope(25, graisse: 800, couleur: p.texte, espacement: -0.5)),
              const SizedBox(height: 4),
              Text(
                fiche == null
                    ? 'Le salaire net qui est arrivé, sur ton compte ou en main propre.'
                    : fiche.recu > 0
                        ? '${fiche.fiche.employeur}\u00A0: ${fcfa(fiche.recu)} déjà reçus sur ${fcfa(fiche.net)}.'
                        : '${fiche.fiche.employeur}, ${moisEtAnnee(fiche.fiche.mois)}\u00A0: ${fcfa(fiche.net)} attendus.',
                style: manrope(14.5, couleur: p.texteDoux, hauteur: 1.4),
              ),
              const SizedBox(height: 18),
              Center(child: FittedBox(child: Montant(_montant, taille: 56, toujoursVisible: true))),
              if (manque > 0 && _montant > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Il manquerait encore ${fcfa(manque)}.', textAlign: TextAlign.center, style: manrope(13.5, graisse: 620, couleur: p.piment)),
                ),
              const SizedBox(height: 14),
              LigneChamp(icone: Icons.event_rounded, titre: 'Arrivé le', valeur: jourFamilier(_date, _etat.maintenant), surAppui: _choisirDate),
              if (_etat.comptesCourants.length > 1)
                LigneChamp(icone: Icons.account_balance_wallet_rounded, titre: 'Sur', valeur: _etat.compte(_compte)!.nom, surAppui: _choisirCompte),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                value: _nouveauMois,
                onChanged: (v) => setState(() => _nouveauMois = v),
                title: Text('Commencer un nouveau mois', style: manrope(15, graisse: 640, couleur: p.texte)),
                subtitle: Text(
                  _nouveauMois ? 'Les calebasses se remplissent de nouveau.' : 'L’argent s’ajoute au mois en cours, sans toucher aux calebasses.',
                  style: manrope(12.5, couleur: p.texteDoux),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClavierMontant(valeur: _montant, surChangement: (v) => setState(() => _montant = v)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _montant <= 0
                    ? null
                    : _nouveauMois
                        ? () => setState(() {
                              _proposer();
                              _etape = 1;
                            })
                        : _valider,
                child: Text(_nouveauMois ? 'Répartir dans les calebasses' : 'Ajouter à mon mois'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _repartir(BuildContext context) {
    final p = context.palette;
    final calebasses = _etat.calebassesActives;
    final reparti = _repartition.values.fold(0, (a, b) => a + b);
    final reste = _total - reparti;
    return Column(
      key: const ValueKey('repartir'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_report != 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _report > 0
                        ? '${fcfa(_montant)} de salaire, et ${fcfa(_report)} qui te restaient.'
                        : '${fcfa(_montant)} de salaire, moins ${fcfa(-_report)} de découvert à combler.',
                    style: manrope(14, couleur: p.texteDoux, hauteur: 1.4),
                  ),
                ),
              Semantics(
                liveRegion: true,
                child: Bandeau(
                  icone: reste < 0 ? Icons.warning_amber_rounded : Icons.water_drop_rounded,
                  alerte: reste < 0,
                  texte: reste == 0
                      ? 'Chaque franc a sa calebasse.'
                      : reste > 0
                          ? '${fcfa(reste)} restent à placer.'
                          : 'Tu as réparti ${fcfa(-reste)} de trop.',
                  action: 'Proposer',
                  surAction: () => setState(_proposer),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            itemCount: calebasses.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, i) {
              final c = calebasses[i];
              final valeur = _repartition[c.id] ?? 0;
              final points = _etat.sousPointsDe(c.id);
              final parts = partsDesSousPoints(points, valeur);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final v = await demanderMontant(context, titre: c.nom, initial: valeur, zeroPossible: true);
                      if (v != null) setState(() => _repartition = {..._repartition, c.id: v});
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          PastilleIcone(c.icone, taille: 34),
                          const SizedBox(width: 10),
                          Expanded(child: Text(c.nom, style: manrope(15, graisse: 680, couleur: p.texte))),
                          Text(fcfa(valeur), style: fraunces(18, couleur: p.texte)),
                          const SizedBox(width: 6),
                          Icon(Icons.edit_rounded, size: 16, color: p.texteDoux),
                        ],
                      ),
                    ),
                  ),
                  if (points.any((x) => parts[x.id]! > 0))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(44, 0, 0, 4),
                      child: Text([for (final x in points) if (parts[x.id]! > 0) '${x.nom} ${fcfa(parts[x.id]!)}'].join(', '), style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.35)),
                    ),
                  CurseurElastique(
                    valeur: valeur,
                    maximum: _total > 0 ? _total : 1,
                    libelle: c.nom,
                    surChangement: (v) => setState(() => _repartition = {..._repartition, c.id: v}),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          // Un mois commencé à découvert se valide quand même : il n'y a rien à répartir, et Arzèka le dira.
          child: FilledButton(
            onPressed: reste >= 0 || reparti == 0 ? _valider : null,
            child: Text(reste >= 0 || reparti == 0 ? 'Valider ma paie' : 'Réduis une calebasse'),
          ),
        ),
      ],
    );
  }
}
