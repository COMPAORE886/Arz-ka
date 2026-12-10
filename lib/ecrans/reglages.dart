/// Les réglages : prénom, salaire, jour de paie, thème, et ce qu'on fait de ses données.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'paie.dart';
import 'saisie.dart';

class EcranReglages extends StatelessWidget {
  const EcranReglages({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final r = etat.reglages;
    final p = context.palette;
    if (r == null) return const SizedBox.shrink();
    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text('Réglages', style: manrope(28, graisse: 800, couleur: p.texte, espacement: -0.6)),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: TitreSection('Ton salaire')),
        SliverList.list(children: [
          _ligne(context, Icons.person_rounded, 'Prénom', r.prenom.isEmpty ? 'Non renseigné' : r.prenom, () async {
            final controleur = TextEditingController(text: r.prenom);
            final prenom = await showDialog<String>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Ton prénom'),
                content: TextField(controller: controleur, autofocus: true, textCapitalization: TextCapitalization.words),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
                  TextButton(onPressed: () => Navigator.pop(context, controleur.text), child: const Text('Enregistrer')),
                ],
              ),
            );
            if (prenom != null) await etat.modifierReglages(r.copyWith(prenom: prenom.trim()));
          }),
          _ligne(context, Icons.payments_rounded, 'Salaire net habituel', fcfa(r.salaireHabituel), () async {
            final v = await demanderMontant(context, titre: 'Ton salaire net habituel', initial: r.salaireHabituel);
            if (v != null) await etat.modifierReglages(r.copyWith(salaireHabituel: v));
          }),
          _ligne(context, Icons.event_rounded, 'Jour de paie', 'Le ${r.jourDePaie} du mois', () async {
            final j = await choisirJourDePaie(context, r.jourDePaie);
            if (j != null) await etat.modifierReglages(r.copyWith(jourDePaie: j));
          }),
          _ligne(context, Icons.savings_rounded, 'Déclarer une paie', 'Le salaire est tombé', () => ouvrirPaie(context)),
        ]),
        const SliverToBoxAdapter(child: TitreSection('Apparence')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SegmentedButton<ChoixTheme>(
              segments: const [
                ButtonSegment(
                  value: ChoixTheme.systeme,
                  label: Text('Auto'),
                  tooltip: 'Comme le téléphone',
                  icon: Icon(Icons.brightness_auto_rounded),
                ),
                ButtonSegment(value: ChoixTheme.clair, label: Text('Clair'), icon: Icon(Icons.light_mode_rounded)),
                ButtonSegment(value: ChoixTheme.sombre, label: Text('Sombre'), icon: Icon(Icons.dark_mode_rounded)),
              ],
              selected: {r.theme},
              showSelectedIcon: false,
              onSelectionChanged: (s) => etat.modifierReglages(r.copyWith(theme: s.first)),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: TitreSection('Tes données')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Bandeau(
              icone: Icons.lock_rounded,
              texte: 'Tout reste sur ce téléphone : pas de compte, pas de serveur, pas de publicité.',
            ),
          ),
        ),
        SliverList.list(children: [
          _ligne(context, Icons.ios_share_rounded, 'Exporter', 'Copier mes données (JSON)', () async {
            await Clipboard.setData(ClipboardData(text: etat.exporter()));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Données copiées : colle-les dans un message ou une note.')));
            }
          }),
          _ligne(context, Icons.auto_stories_rounded, 'Voir l’exemple d’Awa', 'Remplace tes données par un mois d’exemple', () async {
            if (await _confirmer(context, 'Charger l’exemple ?', 'Tes données actuelles seront remplacées par le mois d’Awa, une salariée fictive.')) {
              await etat.chargerExemple();
            }
          }),
          _ligne(context, Icons.delete_forever_rounded, 'Tout effacer', 'Recommencer depuis le début', () async {
            if (await _confirmer(context, 'Tout effacer ?', 'Tes calebasses, tes dépenses et tes réglages seront effacés de ce téléphone. On ne peut pas revenir en arrière.')) {
              await etat.toutEffacer();
            }
          }, danger: true),
        ]),
        const SliverToBoxAdapter(child: TitreSection('À propos')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Boucle 1.0 · Ton salaire, jusqu’au bout du mois.\n'
              'Polices Fraunces et Manrope (SIL Open Font License). Effets d’après Gooey Nav, Elastic Slider et Glass Surface '
              'de React Bits (David Haz). Motifs inspirés des calebasses pyrogravées et du cauri.',
              style: manrope(13, couleur: p.texteDoux, hauteur: 1.5),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  Widget _ligne(BuildContext context, IconData icone, String titre, String valeur, VoidCallback surAppui, {bool danger = false}) {
    final p = context.palette;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(icone, color: danger ? p.piment : p.texteDoux),
      title: Text(titre, style: manrope(15.5, graisse: 650, couleur: danger ? p.piment : p.texte)),
      subtitle: Text(valeur, style: manrope(13, couleur: p.texteDoux)),
      trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
      onTap: surAppui,
    );
  }

  static Future<bool> _confirmer(BuildContext context, String titre, String texte) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(titre),
          content: Text(texte),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmer')),
          ],
        ),
      ) ??
      false;
}

/// Une grille des jours du mois pour choisir le jour de paie.
Future<int?> choisirJourDePaie(BuildContext context, int actuel) {
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: GrilleJours(choisi: actuel, surChoix: (j) => Navigator.pop(context, j)),
    ),
  );
}

class GrilleJours extends StatelessWidget {
  const GrilleJours({super.key, required this.choisi, required this.surChoix});

  final int choisi;
  final ValueChanged<int> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var j = 1; j <= 31; j++)
              Semantics(
                selected: j == choisi,
                button: true,
                label: 'Le $j',
                child: Material(
                  color: j == choisi ? p.bissap : p.surfaceRelevee,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      surChoix(j);
                    },
                    child: ExcludeSemantics(
                      child: Center(child: Text('$j', style: fraunces(18, graisse: 580, couleur: j == choisi ? p.surBissap : p.texte))),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Si le mois est plus court, ce sera son dernier jour.', textAlign: TextAlign.center, style: manrope(12.5, couleur: p.texteDoux)),
      ],
    );
  }
}
