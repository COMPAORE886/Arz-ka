/// La sauvegarde chiffrée : la faire, la ranger ailleurs que sur ce téléphone, et la retrouver un jour.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/nom.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../securite/sauvegarde.dart';
import '../theme/theme.dart';

/// Rappelle la sauvegarde quand il y a déjà quelque chose à perdre, puis une fois par mois.
bool sauvegardeARappeler(EtatApp etat) {
  if (etat.enVisite || etat.donnees.operations.length < 15) return false;
  final derniere = etat.reglages?.derniereSauvegarde;
  return derniere == null || ecartJours(derniere, etat.maintenant) >= 30;
}

void ouvrirSauvegarde(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranSauvegarde()));

class EcranSauvegarde extends StatelessWidget {
  const EcranSauvegarde({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final derniere = etat.reglages?.derniereSauvegarde;
    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegarde')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(
            'Tes données ne vivent que sur ce téléphone. S’il tombe dans l’eau ou se perd, seule une sauvegarde les ramène.',
            style: manrope(15, couleur: p.texte, hauteur: 1.45),
          ),
          const SizedBox(height: 14),
          Carte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  derniere == null ? 'Jamais sauvegardé' : 'Dernière sauvegarde\u00A0: ${jourFamilier(derniere, etat.maintenant).toLowerCase()}',
                  style: manrope(16, graisse: 720, couleur: p.texte),
                ),
                const SizedBox(height: 4),
                Text(
                  'Un seul fichier, chiffré, avec tes reçus. Range-le ailleurs\u00A0: un ordinateur, une clé USB, ton Drive.',
                  style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: etat.enVisite ? null : () => ouvrirFeuille<void>(context, (_) => const _NouvelleSauvegarde()),
                  child: const Text('Sauvegarder maintenant'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('Retrouver une sauvegarde', style: manrope(17, graisse: 750, couleur: p.texte)),
          const SizedBox(height: 4),
          Text('Tu verras ce qu’elle contient avant de décider. Elle remplace tout ce qui est dans $nomApp.', style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: etat.enVisite
                ? null
                : () async {
                    if (await restaurer(context) && context.mounted) annoncer(context, 'Tes données sont revenues.');
                  },
            icon: const Icon(Icons.restore_rounded), label: const Text('Choisir mon fichier de sauvegarde')),
          if (etat.enVisite) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Quitte l’exemple d’Awa pour sauvegarder ou restaurer.', style: manrope(13, couleur: p.texteDoux))),
        ],
      ),
    );
  }
}

class _NouvelleSauvegarde extends StatefulWidget {
  const _NouvelleSauvegarde();

  @override
  State<_NouvelleSauvegarde> createState() => _NouvelleSauvegardeState();
}

class _NouvelleSauvegardeState extends State<_NouvelleSauvegarde> {
  bool _propose = true;
  final String _code = proposerMotDePasse();
  bool _note = false;
  final _secret = TextEditingController();
  final _encore = TextEditingController();

  @override
  void dispose() {
    _secret.dispose();
    _encore.dispose();
    super.dispose();
  }

  String? get _defaut => defautDuMotDePasse(_secret.text) ?? (_encore.text.trim() != _secret.text.trim() ? 'Les deux ne sont pas pareils.' : null);

  Future<void> _faire() async {
    final etat = PorteeEtat.lire(context);
    final fichiers = Services.de(context).fichiers;
    final nav = Navigator.of(context);
    final secret = _propose ? _code : _secret.text;
    final Uint8List octets;
    try {
      octets = await patienter(context, 'Chiffrement, puis relecture…', () async {
        final f = await ecrireSauvegarde(etat.donnees, await etat.tousLesContenus(), secret, etat.maintenant);
        // Une sauvegarde qui ne se relit pas ne vaut rien : on le vérifie avant de la remettre.
        await lireSauvegarde(f, secret);
        return f;
      });
    } on Exception {
      if (mounted) await dire(context, 'La sauvegarde n’a pas pu être préparée. Rien n’a été écrit.');
      return;
    }
    final n = etat.maintenant;
    final bool fait;
    try {
      fait = await fichiers.enregistrer('arzeka-${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}.arzeka', octets);
    } on Exception {
      if (mounted) await dire(context, 'Le téléphone n’a pas pu écrire le fichier. Vérifie qu’il reste de la place.');
      return;
    }
    if (!fait || !mounted) return;
    await agir(context, () => etat.modifierReglages(etat.reglages!.copyWith(derniereSauvegarde: n)));
    nav.pop();
    if (nav.mounted) annoncer(nav.context, 'Sauvegarde faite. Range le fichier hors de ce téléphone.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final defaut = _propose || _secret.text.isEmpty ? null : _defaut;
    return FeuilleFormulaire(
      titre: 'Protéger la sauvegarde',
      sousTitre: 'Sans ce mot de passe, personne ne peut l’ouvrir. $nomApp non plus\u00A0: il n’est gardé nulle part.',
      bouton: 'Créer la sauvegarde',
      surValider: (_propose ? _note : _secret.text.isNotEmpty && _defaut == null) ? _faire : null,
      children: [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: true, label: Text('Code proposé')), ButtonSegment(value: false, label: Text('Le mien'))],
          selected: {_propose},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _propose = s.first),
        ),
        const SizedBox(height: 14),
        if (_propose) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(16)),
            child: SelectableText(
              _code.replaceAll('-', ' '),
              textAlign: TextAlign.center,
              style: manrope(20, graisse: 720, couleur: p.texte, hauteur: 1.6, espacement: 1.5),
            ),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _code));
              annoncer(context, 'Code copié. Colle-le dans un endroit sûr, puis efface-le du presse-papiers.');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copier'),
          ),
          CheckboxListTile(
            value: _note,
            onChanged: (v) => setState(() => _note = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text('Je l’ai recopié quelque part, loin de ce téléphone', style: manrope(14.5, graisse: 620, couleur: p.texte)),
          ),
        ] else ...[
          TextField(controller: _secret, obscureText: true, autocorrect: false, enableSuggestions: false, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Mot de passe ou phrase')),
          const SizedBox(height: 10),
          TextField(controller: _encore, obscureText: true, autocorrect: false, enableSuggestions: false, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Encore une fois')),
          if (defaut != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(defaut, style: manrope(13.5, graisse: 620, couleur: p.piment))),
        ],
      ],
    );
  }
}

/// Choisir un fichier, l'ouvrir, montrer ce qu'il contient, et seulement alors tout remplacer.
/// Rend vrai si les données ont été remplacées.
Future<bool> restaurer(BuildContext context) async {
  final etat = PorteeEtat.lire(context);
  final FichierJoint? f;
  final DateTime date;
  try {
    f = await Services.de(context).fichiers.choisir();
    if (f == null) return false;
    date = dateDeLaSauvegarde(f.octets);
  } on SauvegardeIllisible catch (e) {
    if (context.mounted) await dire(context, e.message, titre: 'Fichier refusé');
    return false;
  } on Exception {
    if (context.mounted) await dire(context, 'Ce fichier ne s’ouvre pas.', titre: 'Fichier refusé');
    return false;
  }
  while (true) {
    if (!context.mounted) return false;
    final secret = await _demanderSecret(context, date);
    if (secret == null || !context.mounted) return false;
    final Sauvegarde s;
    try {
      s = await patienter(context, 'Ouverture de la sauvegarde…', () => lireSauvegarde(f!.octets, secret));
    } on SauvegardeIllisible catch (e) {
      if (!context.mounted) return false;
      await dire(context, e.message, titre: 'Pas ouverte');
      if (!context.mounted) return false;
      continue;
    }
    if (!context.mounted) return false;
    final d = s.donnees;
    final contenu = [
      '${d.operations.length} ${pluriel(d.operations.length, 'opération')}',
      '${d.comptes.length} ${pluriel(d.comptes.length, 'compte')}',
      '${d.calebasses.length} ${pluriel(d.calebasses.length, 'calebasse')}',
      if (d.fiches.isNotEmpty) '${d.fiches.length} ${pluriel(d.fiches.length, 'fiche')} de paie',
      if (d.pieces.isNotEmpty) '${d.pieces.length} ${pluriel(d.pieces.length, 'pièce jointe', 'pièces jointes')}',
    ].join(', ');
    final prenom = d.reglages?.prenom ?? '';
    final ici = etat.configure ? 'Elle remplacera tes ${etat.donnees.operations.length} opérations actuelles. On ne peut pas revenir en arrière.' : 'Elle sera ouverte dans $nomApp.';
    final oui = await confirmer(
      context,
      titre: 'Sauvegarde du ${dateAvecAnnee(s.creeLe)}',
      texte: '${prenom.isEmpty ? '' : 'Au nom de $prenom. '}$contenu.\n\n$ici',
      oui: etat.configure ? 'Tout remplacer' : 'Ouvrir',
      danger: etat.configure,
    );
    if (!oui || !context.mounted) return false;
    try {
      await patienter(context, 'Restauration…', () => etat.remplacerTout(d, s.contenus));
    } on Exception {
      if (context.mounted) await dire(context, 'La restauration a échoué. Tes données actuelles n’ont pas changé.');
      return false;
    }
    return true;
  }
}

Future<String?> _demanderSecret(BuildContext context, DateTime date) {
  final controleur = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Sauvegarde du ${dateAvecAnnee(date)}'),
      content: TextField(
        controller: controleur,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Son mot de passe'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        TextButton(onPressed: () => Navigator.pop(context, controleur.text), child: const Text('Ouvrir')),
      ],
    ),
  );
}
