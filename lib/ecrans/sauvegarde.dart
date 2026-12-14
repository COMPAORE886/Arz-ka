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
import '../donnees/nuage.dart';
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

void ouvrirChangerDeTelephone(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranChangerDeTelephone()));

Future<void> nouvelleSauvegarde(BuildContext context) => ouvrirFeuille<void>(context, (_) => const _NouvelleSauvegarde());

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
                  onPressed: etat.enVisite ? null : () => nouvelleSauvegarde(context),
                  child: const Text('Sauvegarder maintenant'),
                ),
              ],
            ),
          ),
          if (Services.de(context).copie case final copie?) ...[
            const SizedBox(height: 22),
            _SectionCopie(copie),
          ],
          const SizedBox(height: 22),
          LigneChamp(icone: Icons.phonelink_setup_rounded, titre: 'Changer de téléphone', valeur: 'Pas à pas', surAppui: () => ouvrirChangerDeTelephone(context)),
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


// ————— La copie chiffrée automatique —————

class _SectionCopie extends StatelessWidget {
  const _SectionCopie(this.copie);
  final CopieChiffree copie;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    return ListenableBuilder(
      listenable: copie,
      builder: (context, _) {
        final r = copie.reglage;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Copie chiffrée automatique', style: manrope(17, graisse: 750, couleur: p.texte)),
          const SizedBox(height: 4),
          Text(
            'Comme les sauvegardes chiffrées de WhatsApp\u00A0: une copie part dans ton Drive (ou ailleurs) chaque fois que tu quittes $nomApp après un changement. '
            'Elle y arrive chiffrée avec une clé que personne d’autre que toi ne connaît\u00A0: ni Google, ni l’hébergeur, ni $nomApp ne peuvent la lire.',
            style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.4),
          ),
          const SizedBox(height: 12),
          if (r == null)
            OutlinedButton.icon(
              onPressed: etat.enVisite ? null : () => ouvrirFeuille<void>(context, (_) => _ActiverCopie(copie)),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Activer la copie chiffrée'),
            )
          else
            Carte(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(r.echec ? Icons.cloud_off_rounded : Icons.cloud_done_rounded, color: r.echec ? p.piment : (p.sombre ? p.miel : p.mielProfond)),
                  const SizedBox(width: 10),
                  Expanded(child: Text('Dans ${r.document.lieu}', style: manrope(16, graisse: 720, couleur: p.texte))),
                ]),
                const SizedBox(height: 6),
                Text(
                  copie.enCours
                      ? 'Copie en cours…'
                      : r.echec
                          ? 'La dernière copie n’a pas pu s’écrire. Vérifie que l’application de ${r.document.lieu} est connectée, puis réessaie.'
                          : r.derniere == null
                              ? 'Pas encore de copie.'
                              : 'Dernière copie\u00A0: ${jourFamilier(r.derniere!, etat.maintenant).toLowerCase()} à ${heure(r.derniere!)}.',
                  style: manrope(13.5, couleur: r.echec ? p.piment : p.texteDoux, hauteur: 1.4),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  ActionChip(
                    avatar: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Copier maintenant'),
                    onPressed: copie.enCours
                        ? null
                        : () async {
                            final ok = await copie.copier(etat, forcer: true);
                            if (context.mounted) annoncer(context, ok ? 'Copie chiffrée à jour.' : 'La copie n’a pas pu s’écrire.');
                          },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.cloud_off_rounded, size: 18),
                    label: const Text('Arrêter'),
                    onPressed: () async {
                      final oui = await confirmer(
                        context,
                        titre: 'Arrêter la copie chiffrée\u00A0?',
                        texte: 'Le fichier déjà dans ${r.document.lieu} y reste, et s’ouvre toujours avec ta clé. Il ne sera plus mis à jour.',
                        oui: 'Arrêter',
                      );
                      if (oui) await copie.arreter();
                    },
                  ),
                ]),
              ]),
            ),
        ]);
      },
    );
  }
}

/// Choisir la clé, la noter, choisir où ranger la copie, et faire la première.
class _ActiverCopie extends StatefulWidget {
  const _ActiverCopie(this.copie);
  final CopieChiffree copie;

  @override
  State<_ActiverCopie> createState() => _ActiverCopieState();
}

class _ActiverCopieState extends State<_ActiverCopie> {
  bool _chiffres = true;
  final String _cle = proposerCleChiffres();
  bool _notee = false;
  final _secret = TextEditingController();
  final _encore = TextEditingController();

  @override
  void dispose() {
    _secret.dispose();
    _encore.dispose();
    super.dispose();
  }

  String? get _defaut => defautDuMotDePasse(_secret.text) ?? (_encore.text.trim() != _secret.text.trim() ? 'Les deux ne sont pas pareils.' : null);

  Future<void> _activer() async {
    final etat = PorteeEtat.lire(context);
    final services = Services.de(context);
    final nav = Navigator.of(context);
    final secret = _chiffres ? _cle : _secret.text;
    final CleDeSauvegarde cle;
    try {
      cle = await patienter(context, 'Préparation de ta clé…', () => widget.copie.preparer(secret));
    } on Exception {
      if (mounted) await dire(context, 'La clé n’a pas pu être préparée.');
      return;
    }
    if (!mounted) return;
    await dire(
      context,
      'Dans la fenêtre qui s’ouvre, choisis Google Drive (ou un autre service) puis «\u00A0Enregistrer\u00A0». '
      'Pour qu’elle quitte le téléphone, l’application de ce service doit être installée et connectée.',
      titre: 'Où ranger la copie',
    );
    final document = await services.verrou.enChoisissant(widget.copie.choisir);
    if (document == null || !mounted) return;
    final ok = await patienter(context, 'Première copie, puis relecture…', () => widget.copie.activer(etat, document, cle));
    if (!mounted) return;
    if (!ok) {
      await dire(context, '${document.lieu} n’a pas accepté la copie. Choisis un autre endroit, ou fais une sauvegarde à la main.', titre: 'Pas de copie');
      return;
    }
    nav.pop();
    if (nav.mounted) annoncer(nav.context, 'Copie chiffrée active, dans ${document.lieu}.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final defaut = _chiffres || _secret.text.isEmpty ? null : _defaut;
    return FeuilleFormulaire(
      titre: 'Ta clé de chiffrement',
      sousTitre: 'Elle ne quitte jamais ce téléphone et n’est gardée nulle part ailleurs. Sans elle, personne ne peut ouvrir la copie, toi non plus\u00A0: note-la sur papier.',
      bouton: 'Choisir où ranger la copie',
      surValider: (_chiffres ? _notee : _secret.text.isNotEmpty && _defaut == null) ? _activer : null,
      children: [
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: true, label: Text('Clé de 64 chiffres')), ButtonSegment(value: false, label: Text('Mon mot de passe'))],
          selected: {_chiffres},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _chiffres = s.first),
        ),
        const SizedBox(height: 14),
        if (_chiffres) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: p.surfaceRelevee, borderRadius: BorderRadius.circular(16)),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 8,
              children: [for (final g in _cle.split(' ')) SelectableText(g, style: fraunces(19, graisse: 560, couleur: p.texte))],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _cle));
              annoncer(context, 'Clé copiée. Range-la dans un endroit sûr, puis efface-la du presse-papiers.');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copier'),
          ),
          CheckboxListTile(
            value: _notee,
            onChanged: (v) => setState(() => _notee = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text('Je l’ai notée, loin de ce téléphone', style: manrope(14.5, graisse: 620, couleur: p.texte)),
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

// ————— Changer de téléphone —————

class EcranChangerDeTelephone extends StatelessWidget {
  const EcranChangerDeTelephone({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final copie = Services.de(context).copie;
    Widget etape(int n, String titre, String texte, {Widget? action}) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.miel.withValues(alpha: 0.22), shape: BoxShape.circle),
              child: Text('$n', style: fraunces(17, graisse: 640, couleur: p.sombre ? p.miel : p.mielProfond)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titre, style: manrope(16, graisse: 740, couleur: p.texte)),
                const SizedBox(height: 4),
                Text(texte, style: manrope(14, couleur: p.texteDoux, hauteur: 1.45)),
                if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
              ]),
            ),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Changer de téléphone')),
      body: ListenableBuilder(
        listenable: copie ?? ValueNotifier(0),
        builder: (context, _) {
          final active = copie?.reglage;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              Text('Tout ce qui est dans $nomApp part dans un seul fichier chiffré, reçus compris. Sur le nouveau téléphone, ce fichier et sa clé suffisent.',
                  style: manrope(15, couleur: p.texte, hauteur: 1.45)),
              const SizedBox(height: 20),
              if (active != null && !active.echec)
                etape(1, 'Ta copie est déjà prête', 'La copie chiffrée est dans ${active.document.lieu}${active.derniere == null ? '' : ', à jour du ${dateCourte(active.derniere!)} à ${heure(active.derniere!)}'}. Mets-la à jour une dernière fois avant de changer.',
                    action: OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await copie!.copier(etat, forcer: true);
                        if (context.mounted) annoncer(context, ok ? 'Copie chiffrée à jour.' : 'La copie n’a pas pu s’écrire.');
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: const Text('Mettre à jour maintenant'),
                    ))
              else ...[
                etape(1, 'Sur ce téléphone, crée le fichier', 'Avec un code que tu notes sur papier. Range le fichier dans ton Drive, ou dans «\u00A0Téléchargements\u00A0».',
                    action: FilledButton.icon(onPressed: etat.enVisite ? null : () => nouvelleSauvegarde(context), icon: const Icon(Icons.shield_moon_rounded), label: const Text('Créer le fichier'))),
                etape(2, 'Fais-le passer', 'Par ton Drive, un câble, le Bluetooth, ou en te l’envoyant sur WhatsApp. Il est chiffré\u00A0: même envoyé, personne ne peut le lire sans le code.'),
              ],
              etape(active != null && !active.echec ? 2 : 3, 'Sur le nouveau téléphone',
                  'Installe $nomApp, touche «\u00A0J’ai une sauvegarde\u00A0» au premier écran, choisis le fichier, puis tape le code ou la clé. Tout revient\u00A0: comptes, calebasses, sous-points, carnet, reçus.'),
              const SizedBox(height: 6),
              Bandeau(
                icone: Icons.lock_rounded,
                texte: 'Le code et l’empreinte du téléphone ne voyagent pas\u00A0: choisis-les de nouveau sur le nouveau téléphone. La copie automatique aussi se réactive là-bas.',
              ),
              const SizedBox(height: 18),
              Text('Pour emporter tes chiffres ailleurs qu’Arzèka, exporte-les en Excel ou en CSV dans «\u00A0Rapports et exports\u00A0».', style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
            ],
          );
        },
      ),
    );
  }
}
