/// Ce qui arrive : factures, mensualités, tontines, salaire. Rien ne touche à l'argent avant d'être confirmé.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'liens.dart';
import 'paie.dart';

void ouvrirAVenir(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranAVenir()));

/// Une échéance à créer, avec ce qu'Arzèka sait déjà, ou [existante] à modifier.
Future<void> ouvrirEcheance(BuildContext context, {Echeance? existante, String? libelle, int? montant, DateTime? debut, Rythme? rythme, String? calebasseId}) => ouvrirFeuille<void>(
      context,
      (_) => _FormulaireEcheance(existante: existante, libelle: libelle, montant: montant, debut: debut, rythme: rythme, calebasseId: calebasseId),
    );

class EcranAVenir extends StatelessWidget {
  const EcranAVenir({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final bilan = etat.bilan!;
    final tout = attendus(etat.donnees, etat.maintenant, plusJours(bilan.aujourdhui, 60));
    final avantPaie = [for (final a in tout) if (a.date.isBefore(bilan.prochainePaie) && !a.entrant) a];
    final groupes = <String, List<Attendu>>{};
    for (final a in tout) {
      final dans = ecartJours(bilan.aujourdhui, a.date);
      final titre = dans < 0 ? 'En retard' : dans == 0 ? 'Aujourd’hui' : dans <= 7 ? 'Dans la semaine' : 'Plus tard';
      (groupes[titre] ??= []).add(a);
    }
    final regulieres = [for (final e in etat.donnees.echeances) if (e.active) e];
    return Scaffold(
      appBar: AppBar(title: const Text('Ce qui arrive')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ouvrirEcheance(context),
        backgroundColor: p.bissapPlein,
        foregroundColor: p.surBissap,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Échéance'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(
              avantPaie.isEmpty
                  ? 'Rien à sortir avant la paie du ${dateCourte(bilan.prochainePaie)}.'
                  : 'Avant la paie du ${dateCourte(bilan.prochainePaie)}, ${context.f(avantPaie.fold(0, (s, a) => s + a.montant))} doivent encore sortir.',
              style: manrope(15.5, graisse: 600, couleur: p.texte, hauteur: 1.45),
            ),
          ),
          if (tout.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Vide('Ajoute ce qui revient\u00A0: facture, abonnement, frais d’école. $nomApp te le rappelle ici et attend ta confirmation.'),
            ),
          for (final g in groupes.entries) ...[
            TitreSection(g.key),
            for (final a in g.value) LigneAttendu(a),
          ],
          if (regulieres.isNotEmpty) ...[
            const TitreSection('Tes échéances régulières'),
            for (final e in regulieres)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(e.libelle, style: manrope(15, graisse: 650, couleur: p.texte)),
                subtitle: Text('${e.rythme.libelle}${e.fin == null ? '' : ', jusqu’au ${dateAvecAnnee(e.fin!)}'}', style: manrope(12.5, couleur: p.texteDoux)),
                trailing: Text(context.f(e.montant), style: fraunces(16, couleur: p.texte)),
                onTap: () => ouvrirEcheance(context, existante: e),
              ),
          ],
        ],
      ),
    );
  }
}

/// Un mouvement attendu : sa date, ce que c'est, et le geste pour dire « c'est fait ».
class LigneAttendu extends StatelessWidget {
  const LigneAttendu(this.attendu, {super.key});
  final Attendu attendu;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maintenant = PorteeEtat.de(context).maintenant;
    final retard = ecartJours(attendu.date, maintenant);
    final enRetard = retard > 0;
    final montant = Text(
      context.masque ? montantCache : '${attendu.entrant ? '+' : '−'}${fcfa(attendu.montant)}',
      style: fraunces(16.5, couleur: attendu.entrant ? p.nere : p.texte),
    );
    return InkWell(
      onTap: () => confirmerAttendu(context, attendu),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
        child: Row(
          children: [
            Container(
              width: 46 * (context.grandTexte ? 1.6 : 1),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: enRetard ? p.piment.withValues(alpha: 0.13) : p.surfaceRelevee,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text('${attendu.date.day}', style: fraunces(20, couleur: enRetard ? p.piment : p.texte)),
                  Text(moisCourt(attendu.date), style: manrope(11, graisse: 650, couleur: p.texteDoux)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(attendu.libelle, maxLines: 2, overflow: TextOverflow.ellipsis, style: manrope(15, graisse: 650, couleur: p.texte)),
                  Text(
                    enRetard ? 'En retard de $retard ${pluriel(retard, 'jour')}' : jourFamilier(attendu.date, maintenant),
                    style: manrope(12.5, graisse: enRetard ? 650 : 500, couleur: enRetard ? p.piment : p.texteDoux),
                  ),
                  if (context.grandTexte) Padding(padding: const EdgeInsets.only(top: 4), child: montant),
                ],
              ),
            ),
            if (!context.grandTexte) ...[const SizedBox(width: 8), montant],
            IconButton(
              tooltip: 'Confirmer ${attendu.libelle}',
              icon: Icon(Icons.check_circle_outline_rounded, color: p.bissap),
              onPressed: () => confirmerAttendu(context, attendu),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> confirmerAttendu(BuildContext context, Attendu a) async {
  // Le salaire a son propre écran : il ouvre souvent un nouveau mois.
  if (a.origine == OrigineAttendu.salaire) return ouvrirPaie(context, ficheId: a.id);
  await ouvrirFeuille<void>(context, (_) => _Confirmation(a));
}

class _Confirmation extends StatefulWidget {
  const _Confirmation(this.attendu);
  final Attendu attendu;

  @override
  State<_Confirmation> createState() => _ConfirmationState();
}

class _ConfirmationState extends State<_Confirmation> {
  late final Attendu _a = widget.attendu;
  late int _montant = _a.montant;
  late final EtatApp _etat = PorteeEtat.lire(context);
  late String _compte = _proposer();
  late int _interets = _interetsProposes();

  String _proposer() {
    final id = _etat.donnees.echeances.where((e) => e.id == _a.id).firstOrNull?.compteId;
    return _etat.compte(id)?.archive == false ? id! : _etat.compteHabituel;
  }

  Dette? get _dette => _etat.donnees.dettes.where((d) => d.id == _a.id).firstOrNull;
  int _interetsProposes() => _dette == null ? 0 : SuiviDette(_dette!, _etat.livre).interetsProposes;

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return FeuilleFormulaire(
      titre: _a.libelle,
      sousTitre: 'Attendu\u00A0: ${jourFamilier(_a.date, _etat.maintenant).toLowerCase()}. Confirme, et $nomApp le note à la date d’aujourd’hui.',
      bouton: _a.entrant ? 'J’ai reçu ${fcfa(_montant)}' : 'J’ai payé ${fcfa(_montant)}',
      surValider: () async {
        HapticFeedback.mediumImpact();
        if (await agir(context, () => _etat.confirmer(_a, montant: _montant, compteId: _compte, interets: _interets))) nav.pop();
      },
      retirer: _a.origine == OrigineAttendu.echeance ? 'Sauter cette fois' : null,
      surRetirer: () async {
        if (await agir(context, () => _etat.sauter(_a))) nav.pop();
      },
      children: [
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Montant',
          valeur: fcfa(_montant),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Le vrai montant', initial: _montant);
            if (v != null) setState(() => _montant = v);
          },
        ),
        if (_dette != null && _dette!.tauxAnnuel > 0)
          LigneChamp(
            icone: Icons.percent_rounded,
            titre: 'Dont intérêts',
            aide: 'Proposé d’après le taux. Recopie ton échéancier s’il dit autre chose.',
            valeur: fcfa(_interets),
            montant: true,
            surAppui: () async {
              final v = await demanderMontant(context, titre: 'Part d’intérêts', initial: _interets, maximum: _montant, zeroPossible: true);
              if (v != null) setState(() => _interets = v);
            },
          ),
        if (_etat.comptesActifs.length > 1) ...[
          EtiquetteChamp(_a.entrant ? 'Reçu sur' : 'Payé avec'),
          ChoixPuces<Compte>(valeurs: _etat.comptesActifs, choisie: _etat.compte(_compte), libelle: (c) => c.nom, icone: (c) => c.type.icone, surChoix: (c) => setState(() => _compte = c.id)),
        ],
      ],
    );
  }
}

class _FormulaireEcheance extends StatefulWidget {
  const _FormulaireEcheance({this.existante, this.libelle, this.montant, this.debut, this.rythme, this.calebasseId});
  final Echeance? existante;
  final String? libelle;
  final int? montant;
  final DateTime? debut;
  final Rythme? rythme;
  final String? calebasseId;

  @override
  State<_FormulaireEcheance> createState() => _FormulaireEcheanceState();
}

class _FormulaireEcheanceState extends State<_FormulaireEcheance> {
  late final Echeance? _e = widget.existante;
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final _libelle = TextEditingController(text: _e?.libelle ?? widget.libelle ?? '');
  late int _montant = _e?.montant ?? widget.montant ?? 0;
  late Rythme _rythme = _e?.rythme ?? widget.rythme ?? Rythme.mensuel;
  late DateTime _debut = _e?.debut ?? widget.debut ?? plusJours(_etat.maintenant, 1);
  late DateTime? _fin = _e?.fin;
  late bool _revenu = _e?.revenu ?? false;
  late String? _calebasse = _e?.calebasseId ?? widget.calebasseId ?? _etat.calebassesActives.firstOrNull?.id;

  @override
  void dispose() {
    _libelle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nav = Navigator.of(context);
    return FeuilleFormulaire(
      titre: _e == null ? 'Nouvelle échéance' : 'Modifier ${_e.libelle}',
      sousTitre: _e == null ? 'Elle attendra ta confirmation à chaque date\u00A0: rien ne part tout seul.' : null,
      bouton: 'Enregistrer',
      surValider: _montant <= 0 || _libelle.text.trim().isEmpty
          ? null
          : () async {
              final e = Echeance(
                id: _e?.id ?? _etat.nouvelIdentifiant('e'),
                libelle: _libelle.text.trim(),
                montant: _montant,
                rythme: _rythme,
                debut: jour(_debut),
                fin: _rythme == Rythme.unique ? null : _fin,
                revenu: _revenu,
                calebasseId: _revenu ? null : _calebasse,
                compteId: _e?.compteId,
                ignorees: _e?.ignorees ?? const [],
              );
              if (await agir(context, () => _etat.enregistrerEcheance(e))) nav.pop();
            },
      retirer: _e == null ? null : 'Arrêter cette échéance',
      surRetirer: () async {
        if (await agir(context, () => _etat.supprimerEcheance(_e!.id))) nav.pop();
      },
      children: [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('À payer')), ButtonSegment(value: true, label: Text('À recevoir'))],
          selected: {_revenu},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _revenu = s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _libelle,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Quoi\u00A0?', hintText: 'Facture d’eau, Canal+, frais d’école…'),
        ),
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Montant',
          valeur: fcfa(_montant),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Montant prévu', initial: _montant);
            if (v != null) setState(() => _montant = v);
          },
        ),
        const EtiquetteChamp('À quel rythme\u00A0?'),
        ChoixPuces<Rythme>(valeurs: Rythme.values, choisie: _rythme, libelle: (r) => r.libelle, surChoix: (r) => setState(() => _rythme = r)),
        LigneChamp(
          icone: Icons.event_rounded,
          titre: _rythme == Rythme.unique ? 'Le' : 'Première date',
          valeur: dateAvecAnnee(_debut),
          surAppui: () async {
            final n = _etat.maintenant;
            final d = await demanderDate(context, initiale: _debut, premiere: plusJours(n, -joursDeRetard), derniere: DateTime(n.year + 10));
            if (d != null) setState(() => _debut = d);
          },
        ),
        if (_rythme != Rythme.unique)
          LigneChamp(
            icone: Icons.flag_rounded,
            titre: 'Dernière date',
            valeur: _fin == null ? 'Sans fin' : dateAvecAnnee(_fin!),
            surAppui: () async {
              if (_fin != null) return setState(() => _fin = null);
              final d = await demanderDate(context, initiale: plusMois(_debut, 12), premiere: _debut, derniere: DateTime(_debut.year + 30));
              if (d != null) setState(() => _fin = d);
            },
          ),
        if (!_revenu) ...[
          const EtiquetteChamp('Dans quelle calebasse\u00A0?'),
          ChoixPuces<Calebasse>(
            valeurs: [for (final c in _etat.calebassesActives) if (c.genre != Genre.epargne) c],
            choisie: _etat.calebasse(_calebasse),
            libelle: (c) => c.nom,
            icone: (c) => c.icone,
            surChoix: (c) => setState(() => _calebasse = c.id),
          ),
        ],
        if (_e != null) BlocLiens(Lien(CibleLien.echeance, _e.id), marge: 0),
      ],
    );
  }
}
