/// Les objectifs : une somme visée, l'argent réservé pour elle, et l'effort à fournir chaque mois.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/jauge.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'liens.dart';

void ouvrirObjectifs(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranObjectifs()));

/// Un objectif à créer, avec ce que Boucle sait déjà, ou [existant] à modifier.
Future<void> ouvrirObjectif(BuildContext context, {Objectif? existant, String? nom, int? cible, String? icone, DateTime? pour}) =>
    ouvrirFeuille<void>(context, (_) => _FormulaireObjectif(existant: existant, nom: nom, cible: cible, icone: icone, pour: pour));

class EcranObjectifs extends StatelessWidget {
  const EcranObjectifs({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final ouverts = [for (final o in etat.donnees.objectifs) if (!o.clos) o];
    final clos = [for (final o in etat.donnees.objectifs) if (o.clos) o];
    final libre = etat.livre.tresorerie - etat.livre.alloue;
    return Scaffold(
      appBar: AppBar(title: const Text('Mes objectifs')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(
            etat.livre.alloue == 0
                ? 'Réserver, c’est mettre une étiquette sur ton argent\u00A0: il ne change pas de compte, mais tu sais qu’il est promis.'
                : '${context.f(etat.livre.alloue)} sont réservés. Il te reste ${context.f(libre)} sans étiquette.',
            style: manrope(15, couleur: p.texteDoux, hauteur: 1.45),
          ),
          const SizedBox(height: 16),
          for (final o in ouverts) Padding(padding: const EdgeInsets.only(bottom: 12), child: _CarteObjectif(o)),
          OutlinedButton.icon(
            onPressed: () => ouvrirObjectif(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nouvel objectif'),
          ),
          if (clos.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('Terminés', style: manrope(14, graisse: 680, couleur: p.texteDoux)),
            for (final o in clos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(iconeDe(o.icone), color: p.nere),
                title: Text(o.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
                subtitle: Text(context.f(o.cible), style: manrope(13, couleur: p.texteDoux)),
                trailing: TextButton(onPressed: () => agir(context, () => etat.enregistrerObjectif(o.copyWith(clos: false))), child: const Text('Rouvrir')),
              ),
          ],
        ],
      ),
    );
  }
}

class _CarteObjectif extends StatelessWidget {
  const _CarteObjectif(this.objectif);
  final Objectif objectif;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final s = SuiviObjectif(objectif, etat.livre);
    final effort = s.effortMensuel(etat.maintenant), rythme = s.rythme(etat.maintenant), mois = s.moisRestants(etat.maintenant);
    final phrases = [
      if (s.atteint) 'C’est bon, la somme y est.',
      if (!s.atteint && effort != null) 'Pour ${moisEtAnnee(objectif.pour!)}, il faudrait ${context.f(effort)} par mois.',
      if (!s.atteint && rythme != null) 'À ton rythme (${context.f(rythme)} par mois), c’est dans ${mois == 1 ? 'un mois' : '$mois mois'} environ.',
      if (!s.atteint && effort == null && rythme == null) 'Il manque ${context.f(s.reste)}.',
    ];
    return Carte(
      surAppui: () => ouvrirObjectif(context, existant: objectif),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PastilleIcone(objectif.icone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(objectif.nom, style: manrope(16, graisse: 720, couleur: p.texte)),
                    Text('${context.f(s.alloue)} sur ${context.f(objectif.cible)}', style: manrope(13.5, graisse: 600, couleur: p.texteDoux)),
                  ],
                ),
              ),
              Text('${(s.avancement * 100).floor()}$fine%', style: fraunces(22, couleur: p.texte)),
            ],
          ),
          const SizedBox(height: 12),
          Jauge(s.avancement, couleur: s.atteint ? p.nere : null),
          const SizedBox(height: 10),
          for (final phrase in phrases) Text(phrase, style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.45)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (!s.atteint) ActionChip(avatar: const Icon(Icons.add_rounded, size: 18), label: const Text('Réserver'), onPressed: () => _bouger(context, etat, s, 1)),
              if (s.alloue > 0) ActionChip(avatar: const Icon(Icons.remove_rounded, size: 18), label: const Text('Reprendre'), onPressed: () => _bouger(context, etat, s, -1)),
              if (s.atteint)
                ActionChip(
                  avatar: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Terminer'),
                  onPressed: () => agir(context, () => etat.enregistrerObjectif(objectif.copyWith(clos: true))),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _bouger(BuildContext context, BoucleEtat etat, SuiviObjectif s, int sens) async {
    final effort = s.effortMensuel(etat.maintenant);
    final v = await demanderMontant(
      context,
      titre: sens > 0 ? 'Réserver pour «\u00A0${objectif.nom}\u00A0»' : 'Reprendre de «\u00A0${objectif.nom}\u00A0»',
      initial: sens > 0 ? (effort ?? 0) : 0,
      maximum: sens < 0 ? s.alloue : null,
      bouton: sens > 0 ? 'Réserver' : 'Reprendre',
    );
    if (v == null || !context.mounted) return;
    HapticFeedback.mediumImpact();
    await agir(context, () => etat.reserver(objectif.id, v * sens));
  }
}

class _FormulaireObjectif extends StatefulWidget {
  const _FormulaireObjectif({this.existant, this.nom, this.cible, this.icone, this.pour});
  final Objectif? existant;
  final String? nom;
  final int? cible;
  final String? icone;
  final DateTime? pour;

  @override
  State<_FormulaireObjectif> createState() => _FormulaireObjectifState();
}

class _FormulaireObjectifState extends State<_FormulaireObjectif> {
  late final Objectif? _o = widget.existant;
  late final _nom = TextEditingController(text: _o?.nom ?? widget.nom ?? '');
  late int _cible = _o?.cible ?? widget.cible ?? 0;
  late String _icone = _o?.icone ?? widget.icone ?? 'cauri';
  late DateTime? _pour = _o == null ? widget.pour : _o.pour;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final nav = Navigator.of(context);
    return FeuilleFormulaire(
      titre: _o == null ? 'Nouvel objectif' : 'Modifier l’objectif',
      bouton: 'Enregistrer',
      surValider: _cible <= 0 || _nom.text.trim().isEmpty
          ? null
          : () async {
              final o = Objectif(
                id: _o?.id ?? etat.nouvelIdentifiant('b'),
                nom: _nom.text.trim(),
                icone: _icone,
                cible: _cible,
                creeLe: _o?.creeLe ?? etat.maintenant,
                pour: _pour,
                priorite: _o?.priorite ?? etat.donnees.objectifs.length,
                clos: _o?.clos ?? false,
              );
              if (await agir(context, () => etat.enregistrerObjectif(o))) nav.pop();
            },
      retirer: _o == null ? null : 'Supprimer cet objectif',
      surRetirer: () async {
        if (await confirmer(context, titre: 'Supprimer «\u00A0${_o!.nom}\u00A0»\u00A0?', texte: 'L’argent réservé redevient libre. Il n’a jamais quitté tes comptes.', oui: 'Supprimer', danger: true) &&
            context.mounted &&
            await agir(context, () => etat.supprimerObjectif(_o.id))) {
          nav.pop();
        }
      },
      children: [
        TextField(
          controller: _nom,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Pour quoi\u00A0?', hintText: 'Une moto, un terrain, un voyage…'),
        ),
        LigneChamp(
          icone: Icons.flag_rounded,
          titre: 'Combien\u00A0?',
          valeur: fcfa(_cible),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'La somme visée', initial: _cible);
            if (v != null) setState(() => _cible = v);
          },
        ),
        LigneChamp(
          icone: Icons.event_rounded,
          titre: 'Pour quand\u00A0?',
          valeur: _pour == null ? 'Pas de date' : dateAvecAnnee(_pour!),
          surAppui: () async {
            if (_pour != null) return setState(() => _pour = null);
            final n = etat.maintenant;
            final d = await demanderDate(context, initiale: plusMois(n, 12), premiere: plusJours(n, 1), derniere: DateTime(n.year + 30));
            if (d != null) setState(() => _pour = d);
          },
        ),
        const EtiquetteChamp('Icône'),
        ChoixIcone(choisie: _icone, surChoix: (i) => setState(() => _icone = i)),
        if (_o != null) BlocLiens(Lien(CibleLien.objectif, _o.id), marge: 0),
      ],
    );
  }
}
