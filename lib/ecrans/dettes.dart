/// Ce que je dois et ce qu'on me doit : le reste, les intérêts, l'échéancier et les remboursements.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/jauge.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'liens.dart';
import 'operations.dart';

void ouvrirDettes(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranDettes()));

class EcranDettes extends StatelessWidget {
  const EcranDettes({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final suivis = [for (final d in etat.donnees.dettes) SuiviDette(d, etat.livre)];
    final patrimoine = Patrimoine(etat.donnees);
    List<SuiviDette> ouvertes(SensDette sens) => [for (final s in suivis) if (s.dette.sens == sens && !s.finie) s];
    final finies = [for (final s in suivis) if (s.finie) s];
    return Scaffold(
      appBar: AppBar(title: const Text('Dettes et prêts')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Row(
            children: [
              Expanded(child: _Total('Je dois', patrimoine.jeDois, p.piment)),
              const SizedBox(width: 12),
              Expanded(child: _Total('On me doit', patrimoine.onMeDoit, p.nere)),
            ],
          ),
          const SizedBox(height: 14),
          if (suivis.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                'Note ici un crédit à la banque, une avance d’un ami ou l’argent que tu as prêté. Un emprunt n’est pas un revenu, et le rembourser n’est pas une dépense\u00A0: $nomApp les compte à part.',
                style: manrope(14.5, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ),
          for (final sens in SensDette.values)
            if (ouvertes(sens).isNotEmpty) ...[
              Padding(padding: const EdgeInsets.only(top: 8, bottom: 10), child: Text(sens.libelle, style: manrope(17, graisse: 750, couleur: p.texte))),
              for (final s in ouvertes(sens)) Padding(padding: const EdgeInsets.only(bottom: 12), child: _CarteDette(s)),
            ],
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => ouvrirFeuille<void>(context, (_) => const _FormulaireDette()),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajouter une dette ou un prêt'),
          ),
          if (finies.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Terminées', style: manrope(14, graisse: 680, couleur: p.texteDoux)),
            for (final s in finies)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.check_circle_rounded, color: p.nere),
                title: Text(s.dette.avec, style: manrope(15, graisse: 620, couleur: p.texte)),
                subtitle: Text('${s.dette.sens.libelle} · ${context.f(s.dette.capital)}', style: manrope(13, couleur: p.texteDoux)),
                onTap: () => ouvrirDetailDette(context, s.dette.id),
              ),
          ],
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.titre, this.valeur, this.couleur);
  final String titre;
  final int valeur;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Carte(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: couleur, shape: BoxShape.circle)),
            const SizedBox(width: 7),
            Expanded(child: Text(titre, style: manrope(13, graisse: 650, couleur: p.texteDoux))),
          ]),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(context.f(valeur), style: fraunces(25, couleur: p.texte))),
        ],
      ),
    );
  }
}

class _CarteDette extends StatelessWidget {
  const _CarteDette(this.suivi);
  final SuiviDette suivi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = suivi.dette;
    final suite = suivi.aVenir(PorteeEtat.de(context).maintenant);
    return Carte(
      surAppui: () => ouvrirDetailDette(context, d.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DeuxBouts(
            Text(d.avec, style: manrope(16, graisse: 720, couleur: p.texte)),
            Text(context.f(suivi.reste), style: fraunces(21, couleur: p.texte)),
          ),
          const SizedBox(height: 10),
          Jauge(suivi.avancement, couleur: d.sens == SensDette.onMeDoit ? p.nere : null),
          const SizedBox(height: 8),
          Text(
            [
              '${context.f(suivi.rendu)} rendus sur ${context.f(d.capital)}',
              if (suite.isNotEmpty) 'prochaine échéance le ${dateCourte(suite.first.date)}\u00A0: ${context.f(suite.first.montant)}',
              if (d.tauxAnnuel > 0) '${lireTaux(d.tauxAnnuel)}$fine% par an',
            ].join(' · '),
            style: manrope(13, couleur: p.texteDoux, hauteur: 1.4),
          ),
        ],
      ),
    );
  }
}

void ouvrirDetailDette(BuildContext context, String id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _DetailDette(id)));

class _DetailDette extends StatelessWidget {
  const _DetailDette(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final d = etat.donnees.dettes.where((x) => x.id == id).firstOrNull;
    if (d == null) return const Scaffold();
    final s = SuiviDette(d, etat.livre);
    final suite = s.aVenir(etat.maintenant);
    final interetsAVenir = suite.fold(0, (t, l) => t + l.interets);
    final jeDois = d.sens == SensDette.jeDois;
    final mouvements = [for (final o in etat.donnees.operations) if (o.detteId == id) o];
    return Scaffold(
      appBar: AppBar(
        title: Text(d.avec),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Autres actions',
            onSelected: (v) => _action(context, etat, d, v),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'modifier', child: Text('Modifier')),
              PopupMenuItem(value: 'clore', child: Text(d.close ? 'Rouvrir' : 'Clore sans rembourser')),
              const PopupMenuItem(value: 'supprimer', child: Text('Supprimer')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.finie ? (d.close ? 'Close' : 'Entièrement remboursée') : (jeDois ? 'Il te reste à rendre' : 'On doit encore te rendre'), style: manrope(14, graisse: 650, couleur: p.texteDoux)),
                const SizedBox(height: 4),
                Text(context.f(s.reste), style: fraunces(44, couleur: p.texte)),
                const SizedBox(height: 14),
                Jauge(s.avancement, hauteur: 12, couleur: jeDois ? null : p.nere),
                const SizedBox(height: 10),
                Text(
                  '${context.f(s.rendu)} rendus sur ${context.f(d.capital)}${s.interets > 0 ? ', plus ${context.f(s.interets)} d’intérêts' : ''}.',
                  style: manrope(14, couleur: p.texteDoux, hauteur: 1.45),
                ),
                if (d.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(d.note, style: manrope(14, couleur: p.texte, hauteur: 1.45))),
                if (!s.finie) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ouvrirFeuille<void>(context, (_) => _Remboursement(d, suite.firstOrNull)),
                    child: Text(jeDois ? 'Noter un remboursement' : 'On m’a remboursé'),
                  ),
                ],
              ],
            ),
          ),
          if (!s.finie && suite.length > 1) ...[
            const TitreSection('La suite, si rien ne change'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Encore ${suite.length} versements, jusqu’en ${moisEtAnnee(suite.last.date)}${interetsAVenir > 0 ? ', dont ${context.f(interetsAVenir)} d’intérêts' : ''}.',
                style: manrope(14.5, couleur: p.texte, hauteur: 1.45),
              ),
            ),
            if (interetsAVenir > 0 && d.mensualite != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: _PlusVite(s)),
            const SizedBox(height: 8),
            for (final l in suite.take(6)) _LignePret(l),
            if (suite.length > 6)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: TextButton(
                    onPressed: () => ouvrirFeuille<void>(
                      context,
                      (_) => ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [const TitreSection('Tout l’échéancier'), for (final l in suite) _LignePret(l)],
                      ),
                    ),
                    child: Text('Voir les ${suite.length} versements'),
                  ),
                ),
              ),
            if (d.tauxAnnuel > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text('Calcul indicatif, au taux annuel divisé par douze. L’échéancier de ta banque fait foi.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4)),
              ),
          ],
          if (mouvements.isNotEmpty) ...[
            const TitreSection('Ce qui a bougé'),
            for (final o in mouvements) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
          ],
          BlocLiens(Lien(CibleLien.dette, id), sansOperations: true),
        ],
      ),
    );
  }

  Future<void> _action(BuildContext context, EtatApp etat, Dette d, String action) async {
    final nav = Navigator.of(context);
    switch (action) {
      case 'modifier':
        await ouvrirFeuille<void>(context, (_) => _FormulaireDette(existante: d));
      case 'clore':
        if (d.close ||
            await confirmer(context, titre: 'Clore cette dette\u00A0?', texte: 'Elle ne comptera plus dans ce que tu dois ou ce qu’on te doit. Aucun argent ne bouge, et ses mouvements restent dans l’histoire.', oui: 'Clore')) {
          if (context.mounted) await agir(context, () => etat.modifierDette(d.copyWith(close: !d.close)));
        }
      case 'supprimer':
        if (await confirmer(context, titre: 'Supprimer «\u00A0${d.avec}\u00A0»\u00A0?', texte: 'La dette disparaît $deApp.', oui: 'Supprimer', danger: true) &&
            context.mounted &&
            await agir(context, () => etat.supprimerDette(d.id))) {
          nav.pop();
        }
    }
  }
}

class _LignePret extends StatelessWidget {
  const _LignePret(this.ligne);
  final LigneEcheancier ligne;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dateAvecAnnee(ligne.date), style: manrope(14.5, graisse: 620, couleur: p.texte)),
                Text(
                  [if (ligne.interets > 0) 'intérêts ${context.f(ligne.interets)}', ligne.resteApres == 0 ? 'dernier versement' : 'il restera ${context.f(ligne.resteApres)}'].join(' · '),
                  style: manrope(12.5, couleur: p.texteDoux),
                ),
              ],
            ),
          ),
          Text(context.f(ligne.montant), style: fraunces(16, couleur: p.texte)),
        ],
      ),
    );
  }
}

/// « Et si je remboursais un peu plus ? » : le temps et les intérêts gagnés.
class _PlusVite extends StatelessWidget {
  const _PlusVite(this.suivi);
  final SuiviDette suivi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = suivi.dette;
    // Un dixième de plus, arrondi aux 500 F supérieurs : une somme que l'on peut vraiment ajouter.
    final plus = ((d.mensualite! ~/ 10) / 500).ceil() * 500;
    List<LigneEcheancier> avec(int m) => echeancier(capital: suivi.reste, tauxAnnuel: d.tauxAnnuel, mensualite: m, premiere: d.premiereEcheance!);
    int interets(List<LigneEcheancier> l) => l.fold(0, (t, x) => t + x.interets);
    final ici = avec(d.mensualite!), la = avec(d.mensualite! + plus);
    final mois = ici.length - la.length, gagne = interets(ici) - interets(la);
    if (mois <= 0 || gagne <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: p.nere.withValues(alpha: p.sombre ? 0.16 : 0.1), borderRadius: BorderRadius.circular(16)),
      child: Text(
        'Avec ${context.f(plus)} de plus par mois, tu finirais $mois mois plus tôt et tu paierais ${context.f(gagne)} d’intérêts en moins. Demande d’abord à ta banque si un remboursement anticipé est gratuit.',
        style: manrope(14, graisse: 550, couleur: p.texte, hauteur: 1.45),
      ),
    );
  }
}

class _Remboursement extends StatefulWidget {
  const _Remboursement(this.dette, this.prochaine);
  final Dette dette;
  final LigneEcheancier? prochaine;

  @override
  State<_Remboursement> createState() => _RemboursementState();
}

class _RemboursementState extends State<_Remboursement> {
  late final Dette _d = widget.dette;
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final SuiviDette _s = SuiviDette(_d, _etat.livre);
  late int _montant = widget.prochaine?.montant ?? _s.reste;
  late int _interets = _s.interetsProposes;
  late String _compte = _etat.compteHabituel;

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    final jeDois = _d.sens == SensDette.jeDois;
    final principal = _montant - _interets;
    final trop = principal > _s.reste;
    final prochaine = widget.prochaine;
    final attendu = prochaine == null
        ? null
        : Attendu(origine: OrigineAttendu.dette, id: _d.id, libelle: jeDois ? 'Rembourser ${_d.avec}' : '${_d.avec} te rembourse', date: prochaine.date, montant: prochaine.montant, entrant: !jeDois, calebasseId: _d.calebasseId);
    return FeuilleFormulaire(
      titre: jeDois ? 'Remboursement à ${_d.avec}' : '${_d.avec} rembourse',
      sousTitre: trop ? 'C’est ${fcfa(principal - _s.reste)} de plus que ce qui reste. Vérifie le montant ou la part d’intérêts.' : 'Après ce versement, il restera ${fcfa(_s.reste - principal)}.',
      bouton: 'Enregistrer ${fcfa(_montant)}',
      surValider: trop || principal < 0
          ? null
          : () async {
              HapticFeedback.mediumImpact();
              // Le versement du mois se note comme l'échéance attendue : elle ne sera plus rappelée.
              if (await agir(
                context,
                () => attendu != null && !attendu.date.isAfter(plusJours(_etat.maintenant, 20))
                    ? _etat.confirmer(attendu, montant: _montant, compteId: _compte, interets: _interets)
                    : _etat.rembourser(_d, montant: _montant, interets: _interets, compteId: _compte),
              )) {
                nav.pop();
              }
            },
      children: [
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Montant versé',
          valeur: fcfa(_montant),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Montant versé', initial: _montant);
            if (v != null) setState(() => _montant = v);
          },
        ),
        if (_d.tauxAnnuel > 0 || _interets > 0)
          LigneChamp(
            icone: Icons.percent_rounded,
            titre: 'Dont intérêts et frais',
            aide: 'C’est la seule part qui compte comme une dépense.',
            valeur: fcfa(_interets),
            montant: true,
            surAppui: () async {
              final v = await demanderMontant(context, titre: 'Intérêts et frais', initial: _interets, maximum: _montant, zeroPossible: true);
              if (v != null) setState(() => _interets = v);
            },
          ),
        if (_etat.comptesActifs.length > 1) ...[
          EtiquetteChamp(jeDois ? 'Payé avec' : 'Reçu sur'),
          ChoixPuces<Compte>(valeurs: _etat.comptesActifs, choisie: _etat.compte(_compte), libelle: (c) => c.nom, icone: (c) => c.type.icone, surChoix: (c) => setState(() => _compte = c.id)),
        ],
      ],
    );
  }
}

class _FormulaireDette extends StatefulWidget {
  const _FormulaireDette({this.existante});
  final Dette? existante;

  @override
  State<_FormulaireDette> createState() => _FormulaireDetteState();
}

class _FormulaireDetteState extends State<_FormulaireDette> {
  late final Dette? _x = widget.existante;
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final _avec = TextEditingController(text: _x?.avec ?? '');
  late final _note = TextEditingController(text: _x?.note ?? '');
  late SensDette _sens = _x?.sens ?? SensDette.jeDois;
  late int _capital = _x?.capital ?? 0;
  late int _taux = _x?.tauxAnnuel ?? 0;
  late int _mensualite = _x?.mensualite ?? 0;
  late DateTime? _premiere = _x?.premiereEcheance;
  late String? _calebasse = _x?.calebasseId ?? _etat.calebassesActives.where((c) => c.genre == Genre.engagement).firstOrNull?.id;

  /// L'argent arrive-t-il maintenant ? Sinon la dette existait avant d'être notée ici.
  bool _maintenant = false;
  late String _compte = _etat.compteHabituel;

  @override
  void dispose() {
    _avec.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Le capital ne se change plus quand de l'argent a déjà bougé : les restes passés deviendraient faux.
  late final bool _fige = _x != null && _etat.donnees.operations.any((o) => o.detteId == _x.id);

  bool get _jamaisRemboursee =>
      _mensualite > 0 && _premiere != null && _capital > 0 && echeancier(capital: _capital, tauxAnnuel: _taux, mensualite: _mensualite, premiere: _premiere!).isEmpty;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final nav = Navigator.of(context);
    final jeDois = _sens == SensDette.jeDois;
    return FeuilleFormulaire(
      titre: _x == null ? 'Dette ou prêt' : 'Modifier',
      bouton: 'Enregistrer',
      surValider: _capital <= 0 || _avec.text.trim().isEmpty || _jamaisRemboursee
          ? null
          : () async {
              final x = Dette(
                id: _x?.id ?? _etat.nouvelIdentifiant('d'),
                avec: _avec.text.trim(),
                sens: _sens,
                capital: _capital,
                debut: _x?.debut ?? jour(_etat.maintenant),
                tauxAnnuel: _taux,
                mensualite: _mensualite > 0 ? _mensualite : null,
                premiereEcheance: _mensualite > 0 ? (_premiere ?? plusMois(_etat.maintenant, 1)) : null,
                calebasseId: jeDois ? _calebasse : null,
                note: _note.text.trim(),
                close: _x?.close ?? false,
              );
              if (await agir(context, () => _x == null ? _etat.ajouterDette(x, compteId: _maintenant ? _compte : null) : _etat.modifierDette(x))) nav.pop();
            },
      children: [
        if (!_fige)
          SegmentedButton<SensDette>(
            segments: [for (final s in SensDette.values) ButtonSegment(value: s, label: Text(s.libelle))],
            selected: {_sens},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _sens = s.first),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _avec,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: jeDois ? 'À qui\u00A0?' : 'Qui\u00A0?', hintText: jeDois ? 'La banque, la Caisse populaire, Issa…' : 'Issa, ma sœur…'),
        ),
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: _maintenant ? 'Montant' : 'Ce qui reste dû',
          aide: _fige ? 'Figé\u00A0: de l’argent a déjà bougé.' : null,
          valeur: fcfa(_capital),
          montant: true,
          surAppui: _fige
              ? null
              : () async {
                  final v = await demanderMontant(context, titre: 'Montant', initial: _capital);
                  if (v != null) setState(() => _capital = v);
                },
        ),
        if (_x == null) ...[
          const EtiquetteChamp('L’argent bouge quand\u00A0?'),
          ChoixPuces<bool>(
            valeurs: const [false, true],
            choisie: _maintenant,
            libelle: (v) => v ? (jeDois ? 'Je le reçois maintenant' : 'Je le donne maintenant') : 'C’était avant',
            surChoix: (v) => setState(() => _maintenant = v),
          ),
          if (_maintenant && _etat.comptesActifs.length > 1) ...[
            EtiquetteChamp(jeDois ? 'Reçu sur' : 'Pris sur'),
            ChoixPuces<Compte>(valeurs: _etat.comptesActifs, choisie: _etat.compte(_compte), libelle: (c) => c.nom, icone: (c) => c.type.icone, surChoix: (c) => setState(() => _compte = c.id)),
          ],
        ],
        const EtiquetteChamp('Remboursement, si c’est convenu'),
        LigneChamp(
          icone: Icons.event_repeat_rounded,
          titre: 'Chaque mois',
          valeur: _mensualite == 0 ? 'Non fixé' : fcfa(_mensualite),
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Versement de chaque mois', initial: _mensualite, zeroPossible: true);
            if (v != null) setState(() => _mensualite = v);
          },
        ),
        if (_mensualite > 0)
          LigneChamp(
            icone: Icons.event_rounded,
            titre: 'Prochain versement',
            valeur: dateAvecAnnee(_premiere ?? plusMois(_etat.maintenant, 1)),
            surAppui: () async {
              final n = _etat.maintenant;
              final d = await demanderDate(context, initiale: _premiere ?? plusMois(n, 1), premiere: plusJours(n, -joursDeRetard), derniere: DateTime(n.year + 5));
              if (d != null) setState(() => _premiere = d);
            },
          ),
        LigneChamp(
          icone: Icons.percent_rounded,
          titre: 'Taux par an',
          valeur: _taux == 0 ? 'Sans intérêt' : '${lireTaux(_taux)}$fine%',
          surAppui: () async {
            final v = await demanderTaux(context, titre: 'Taux annuel, en %', initial: _taux);
            if (v != null) setState(() => _taux = v);
          },
        ),
        if (_jamaisRemboursee)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('À ce taux, ce versement ne couvre pas les intérêts\u00A0: la dette ne finirait jamais. Vérifie ton contrat.', style: manrope(13.5, graisse: 620, couleur: p.piment, hauteur: 1.4)),
          ),
        if (jeDois) ...[
          const EtiquetteChamp('Dans quelle calebasse\u00A0?'),
          ChoixPuces<Calebasse>(
            valeurs: [for (final c in _etat.calebassesActives) if (c.genre != Genre.epargne) c],
            choisie: _etat.calebasse(_calebasse),
            libelle: (c) => c.nom,
            icone: (c) => c.icone,
            surChoix: (c) => setState(() => _calebasse = c.id),
          ),
        ],
        const SizedBox(height: 14),
        TextField(controller: _note, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Note (facultatif)')),
      ],
    );
  }
}
