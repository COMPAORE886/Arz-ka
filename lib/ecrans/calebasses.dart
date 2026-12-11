/// Les calebasses : ce qui reste dans chaque poste, l'argent à répartir, déplacer de l'argent.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/calebasse_liquide.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';
import 'liens.dart';
import 'operations.dart';
import 'saisie.dart';

void ouvrirCalebasses(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranCalebasses()));

Future<void> ouvrirDetailCalebasse(BuildContext context, String id) => ouvrirFeuille<void>(context, (_) => _DetailCalebasse(id: id));

class EcranCalebasses extends StatelessWidget {
  const EcranCalebasses({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final bilan = etat.bilan;
    final p = context.palette;
    if (bilan == null) return const SizedBox.shrink();
    final groupes = _parGenre(bilan.calebasses);
    final rangees = [for (final c in etat.donnees.calebasses) if (c.archivee) c];
    return Scaffold(
      appBar: AppBar(title: const Text('Mes calebasses')),
      body: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ce qui reste dans chaque poste jusqu’à la paie du ${dateCourte(bilan.prochainePaie)}.',
                    style: manrope(15, couleur: p.texteDoux, hauteur: 1.4),
                  ),
                  const SizedBox(height: 14),
                  const Frise(),
                ],
              ),
            ),
          ),
        if (bilan.nonReparti != 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Bandeau(
                icone: bilan.nonReparti > 0 ? Icons.water_drop_rounded : Icons.warning_amber_rounded,
                alerte: bilan.nonReparti < 0,
                texte: bilan.nonReparti > 0
                    ? '${context.f(bilan.nonReparti)} attendent une calebasse.'
                    : 'Tes calebasses dépassent ce que tu as reçu de ${context.f(-bilan.nonReparti)}.',
                action: bilan.nonReparti > 0 ? 'Répartir' : null,
                surAction: () => _repartir(context, bilan.nonReparti),
              ),
            ),
          ),
        for (final entree in groupes.entries) ...[
          SliverToBoxAdapter(child: TitreSection(entree.key.libelle)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // La carte grandit avec la taille du texte choisie sur le téléphone, jusqu'à un plafond.
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(214).clamp(214, 290),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _CarteCalebasse(etat: entree.value[i]),
                childCount: entree.value.length,
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: OutlinedButton.icon(
              onPressed: () => modifierCalebasse(context, null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajouter une calebasse'),
            ),
          ),
        ),
        if (rangees.isNotEmpty) const SliverToBoxAdapter(child: TitreSection('Rangées')),
        SliverList.list(children: [
          for (final c in rangees)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(iconeDe(c.icone), color: p.texteDoux),
              title: Text(c.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
              trailing: TextButton(onPressed: () => agir(context, () => etat.ressortirCalebasse(c.id)), child: const Text('Ressortir')),
            ),
        ]),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
      ),
    );
  }

  static Map<Genre, List<EtatCalebasse>> _parGenre(Iterable<EtatCalebasse> etats) => {
        for (final g in Genre.values)
          if (etats.any((e) => e.calebasse.genre == g && !e.calebasse.archivee)) g: [for (final e in etats) if (e.calebasse.genre == g && !e.calebasse.archivee) e],
      };

  Future<void> _repartir(BuildContext context, int disponible) async {
    final etat = PorteeBoucle.lire(context);
    final vers = await choisirCalebasse(context, titre: 'Dans quelle calebasse\u00A0?');
    if (vers == null || !context.mounted) return;
    final montant = await demanderMontant(context, titre: 'Combien mettre dans ${vers.nom}\u00A0?', initial: disponible, maximum: disponible);
    if (montant == null) return;
    if (context.mounted) await agir(context, () => etat.deplacer(vers: vers.id, montant: montant));
  }
}

class _CarteCalebasse extends StatelessWidget {
  const _CarteCalebasse({required this.etat});

  final EtatCalebasse etat;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = etat.calebasse;
    return Semantics(
      button: true,
      label: '${c.nom}\u00A0: reste ${context.dit(etat.reste)} sur ${context.dit(etat.prevu)}',
      child: Carte(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        surAppui: () => ouvrirDetailCalebasse(context, c.id),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(iconeDe(c.icone), size: 18, color: p.texteDoux),
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(c.nom, style: manrope(14, graisse: 720, couleur: p.texte), maxLines: 1),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: CalebasseLiquide(niveau: etat.niveau, alerte: etat.enAlerte, taille: 128)),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  etat.reste == 0 && etat.prevu > 0 ? etat.motVide : context.f(etat.reste),
                  style: fraunces(21, graisse: 620, couleur: etat.enAlerte ? p.piment : p.texte),
                ),
              ),
              Text('sur ${context.f(etat.prevu)}', style: manrope(12, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailCalebasse extends StatelessWidget {
  const _DetailCalebasse({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final bilan = etat.bilan!;
    final e = bilan.calebasses.where((x) => x.calebasse.id == id).firstOrNull;
    if (e == null) return const SizedBox(height: 120);
    final operations = [for (final o in etat.livre.entre(jour(bilan.cycle.debut), plusJours(bilan.aujourdhui, 1))) if (o.calebasseId == id || o.parts.containsKey(id)) o];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.95,
      builder: (context, defilement) => ListView(
        controller: defilement,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                CalebasseLiquide(niveau: e.niveau, taille: 92, alerte: e.enAlerte),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.calebasse.nom, style: manrope(21, graisse: 780, couleur: p.texte)),
                      const SizedBox(height: 4),
                      Text('${e.calebasse.genre.libelle} · prévu ${context.f(e.prevu)}', style: manrope(13.5, couleur: p.texteDoux)),
                      const SizedBox(height: 6),
                      Text(
                        e.reste < 0 ? 'Dépassée de ${context.f(-e.reste)}' : 'Reste ${context.f(e.reste)}',
                        style: fraunces(22, couleur: e.reste < 0 ? p.piment : p.texte),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _deplacer(context, e),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: const Text('Déplacer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => modifierCalebasse(context, e.calebasse),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Modifier'),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text(e.calebasse.genre.explication, style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
          ),
          TitreSection(operations.isEmpty ? 'Aucune dépense ce mois-ci' : 'Ce mois-ci'),
          for (final o in operations) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: TextButton(onPressed: () => ouvrirOperations(context, Filtre(calebasseId: id), titre: e.calebasse.nom), child: const Text('Toute son histoire')),
          ),
          BlocLiens(Lien(CibleLien.calebasse, id)),
        ],
      ),
    );
  }

  Future<void> _deplacer(BuildContext context, EtatCalebasse source) async {
    final etat = PorteeBoucle.lire(context);
    final vers = await choisirCalebasse(context, titre: 'Mettre l’argent de ${source.calebasse.nom} dans…', sauf: source.calebasse.id);
    if (vers == null || !context.mounted) return;
    if (source.reste <= 0) return dire(context, 'Cette calebasse est vide\u00A0: il n’y a rien à déplacer.');
    final montant = await demanderMontant(
      context,
      titre: 'Combien déplacer vers ${vers.nom}\u00A0?',
      maximum: source.reste,
      bouton: 'Déplacer',
    );
    if (montant == null) return;
    HapticFeedback.mediumImpact();
    if (context.mounted) await agir(context, () => etat.deplacer(de: source.calebasse.id, vers: vers.id, montant: montant));
  }
}

Future<Calebasse?> choisirCalebasse(BuildContext context, {required String titre, String? sauf}) => choisirDans<Calebasse>(
      context,
      titre: titre,
      valeurs: [for (final c in PorteeBoucle.lire(context).calebassesActives) if (c.id != sauf) c],
      libelle: (c) => c.nom,
      icone: (c) => c.icone,
      detail: (c) => c.genre.libelle,
    );

Future<void> modifierCalebasse(BuildContext context, Calebasse? existante) {
  return ouvrirFeuille<void>(context, (_) => _EditeurCalebasse(existante: existante));
}

class _EditeurCalebasse extends StatefulWidget {
  const _EditeurCalebasse({this.existante});

  final Calebasse? existante;

  @override
  State<_EditeurCalebasse> createState() => _EditeurCalebasseState();
}

class _EditeurCalebasseState extends State<_EditeurCalebasse> {
  late final _nom = TextEditingController(text: widget.existante?.nom ?? '');
  late String _icone = widget.existante?.icone ?? 'autre';
  late Genre _genre = widget.existante?.genre ?? Genre.quotidien;
  late int _prevu = widget.existante?.prevu ?? 0;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.existante == null ? 'Nouvelle calebasse' : 'Modifier ${widget.existante!.nom}', style: manrope(20, graisse: 760, couleur: p.texte)),
            const SizedBox(height: 14),
            TextField(
              controller: _nom,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Nom'),
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 14),
            Text('Genre', style: manrope(13, graisse: 650, couleur: p.texteDoux)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in Genre.values)
                  ChoiceChip(
                    label: Text(g.libelle),
                    selected: _genre == g,
                    showCheckmark: false,
                    selectedColor: p.bissapPlein,
                    labelStyle: manrope(13.5, graisse: 650, couleur: _genre == g ? p.surBissap : p.texte),
                    onSelected: (_) => setState(() => _genre = g),
                  ),
              ],
            ),
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(_genre.explication, style: manrope(12.5, couleur: p.texteDoux))),
            const SizedBox(height: 14),
            Text('Icône', style: manrope(13, graisse: 650, couleur: p.texteDoux)),
            const SizedBox(height: 6),
            ChoixIcone(choisie: _icone, surChoix: (i) => setState(() => _icone = i)),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Montant prévu chaque mois', style: manrope(15, graisse: 650, couleur: p.texte)),
              trailing: Text(fcfa(_prevu), style: fraunces(19, couleur: p.texte)),
              onTap: () async {
                final v = await demanderMontant(context, titre: 'Montant prévu', initial: _prevu, zeroPossible: true);
                if (v != null) setState(() => _prevu = v);
              },
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _nom.text.trim().isEmpty && widget.existante == null
                  ? null
                  : () async {
                      final c = Calebasse(
                        id: widget.existante?.id ?? etat.nouvelIdentifiant(),
                        nom: _nom.text.trim().isEmpty ? widget.existante!.nom : _nom.text.trim(),
                        icone: _icone,
                        genre: _genre,
                        prevu: _prevu,
                        ordre: widget.existante?.ordre ?? etat.donnees.calebasses.length,
                      );
                      if (await agir(context, () => etat.enregistrerCalebasse(c)) && context.mounted) Navigator.pop(context);
                    },
              child: const Text('Enregistrer'),
            ),
            if (widget.existante != null)
              TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  final ok = await confirmer(
                    context,
                    titre: 'Retirer ${widget.existante!.nom}\u00A0?',
                    texte: 'Ce qu’elle contient encore redevient de l’argent à répartir. Ses anciennes dépenses gardent son nom, et tu pourras la ressortir.',
                    oui: 'Retirer',
                    danger: true,
                  );
                  if (!ok || !context.mounted) return;
                  if (await agir(context, () => etat.retirerCalebasse(widget.existante!.id))) {
                    nav
                      ..pop()
                      ..maybePop();
                  }
                },
                child: Text('Retirer cette calebasse', style: TextStyle(color: p.piment)),
              ),
          ],
        ),
      ),
    );
  }
}
