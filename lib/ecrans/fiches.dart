/// Les fiches de paie : ce que dit le bulletin, ce qui est arrivé, ce qu'on attend encore.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/montant.dart';
import '../domaine/analyses.dart' show variation;
import '../domaine/conseiller.dart' show notePourFiche;
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/paie.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'carnet.dart';
import 'operations.dart';
import 'paie.dart';
import 'pieces.dart';

void ouvrirFiches(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranFiches()));

class EcranFiches extends StatefulWidget {
  const EcranFiches({super.key});

  @override
  State<EcranFiches> createState() => _EcranFichesState();
}

class _EcranFichesState extends State<EcranFiches> {
  int? _point;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final suivis = [for (final f in etat.donnees.fiches) SuiviFiche(f, etat.livre)]..sort((a, b) => b.fiche.mois.compareTo(a.fiche.mois));
    final recus = {for (final s in suivis) if (s.recu > 0) s.fiche.mois: 0};
    for (final s in suivis) {
      if (recus.containsKey(s.fiche.mois)) recus[s.fiche.mois] = recus[s.fiche.mois]! + s.net;
    }
    final points = [for (final m in recus.keys.toList()..sort()) PointArgent(m, recus[m]!)];
    final point = _point == null || _point! >= points.length ? null : points[_point!];
    return Scaffold(
      appBar: AppBar(title: const Text('Mes fiches de paie')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          if (suivis.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text(
                'Recopie ton bulletin une seule fois\u00A0: salaire de base, indemnités, retenues. Chaque mois, $nomApp prépare la fiche suivante et te dit si le compte y est. $nomApp ne calcule pas l’impôt à ta place.',
                style: manrope(14.5, couleur: p.texteDoux, hauteur: 1.45),
              ),
            ),
          if (points.length >= 3)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Carte(
                padding: const EdgeInsets.fromLTRB(10, 14, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        point == null ? 'Ton net, mois après mois' : '${majuscule(moisEtAnnee(point.date))}\u00A0: ${context.f(point.valeur)}',
                        style: manrope(14, graisse: 680, couleur: p.texte),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LigneArgent(points, hauteur: 140, titre: 'Salaire net', choisi: _point, surChoix: (i) => setState(() => _point = i)),
                  ],
                ),
              ),
            ),
          for (final s in suivis) _LigneFiche(s),
          const TitreSection('Tes employeurs'),
          for (final m in etat.donnees.modeles)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const PastilleIcone('portefeuille'),
              title: Text(m.employeur, style: manrope(15.5, graisse: 650, couleur: p.texte)),
              subtitle: Text(m.actif ? 'Net habituel\u00A0: ${context.f(CalculPaie(m.rubriques).net)}' : 'Terminé', style: manrope(13, couleur: p.texteDoux)),
              trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
              onTap: () => _ouvrir(context, (_) => EditeurPaie(modele: m)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: OutlinedButton.icon(
              onPressed: () => _ouvrir(context, (_) => const EditeurPaie()),
              icon: const Icon(Icons.add_rounded),
              label: Text(etat.donnees.modeles.isEmpty ? 'Recopier mon bulletin' : 'Ajouter un employeur'),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> ouvrirDetailFiche(BuildContext context, String id) => _ouvrir(context, (_) => _DetailFiche(id));

Future<void> _ouvrir(BuildContext context, WidgetBuilder b) => Navigator.of(context).push(MaterialPageRoute<void>(builder: b));

class _LigneFiche extends StatelessWidget {
  const _LigneFiche(this.suivi);
  final SuiviFiche suivi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = suivi.fiche;
    final couleur = switch (suivi.etat) { EtatFiche.recue => p.nere, EtatFiche.partielle => p.piment, _ => p.texteDoux };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(
        switch (suivi.etat) {
          EtatFiche.recue => Icons.check_circle_rounded,
          EtatFiche.partielle => Icons.timelapse_rounded,
          EtatFiche.attendue => Icons.schedule_rounded,
          EtatFiche.soldee => Icons.inventory_2_outlined,
        },
        color: couleur,
      ),
      title: Text(majuscule(moisEtAnnee(f.mois)), style: manrope(15.5, graisse: 660, couleur: p.texte)),
      subtitle: Text(
        suivi.etat == EtatFiche.partielle ? '${f.employeur} · il manque ${context.f(suivi.reste)}' : '${f.employeur} · ${suivi.etat.libelle.toLowerCase()}',
        style: manrope(13, couleur: p.texteDoux),
      ),
      trailing: Text(context.f(suivi.net), style: fraunces(17, couleur: p.texte)),
      onTap: () => ouvrirDetailFiche(context, f.id),
    );
  }
}

class _DetailFiche extends StatelessWidget {
  const _DetailFiche(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final f = etat.donnees.fiches.where((x) => x.id == id).firstOrNull;
    if (f == null) return const Scaffold();
    final s = SuiviFiche(f, etat.livre);
    final calcul = s.calcul;
    final avant = ([for (final x in etat.donnees.fiches) if (x.employeur == f.employeur && x.mois.isBefore(f.mois)) x]..sort((a, b) => a.mois.compareTo(b.mois))).lastOrNull;
    final netAvant = avant == null ? null : SuiviFiche(avant, etat.livre).net;
    final v = netAvant == null ? null : variation(netAvant, s.net);
    final pieces = [for (final x in etat.donnees.pieces) if (x.ficheId == id) x];
    final versements = [for (final o in etat.donnees.operations) if (o.ficheId == id) o];
    final notes = [for (final n in etat.donnees.notes) if (notePourFiche(n, f)) n]..sort((a, b) => a.date.compareTo(b.date));
    return Scaffold(
      appBar: AppBar(
        title: Text(majuscule(moisEtAnnee(f.mois))),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Autres actions',
            onSelected: (x) => _action(context, etat, f, x),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'modifier', child: Text('Modifier ce mois seulement')),
              if (s.reste > 0 || f.soldee) PopupMenuItem(value: 'solder', child: Text(f.soldee ? 'Attendre encore le reste' : 'Ne plus attendre le reste')),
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
                Text(f.employeur, style: manrope(14.5, graisse: 600, couleur: p.texteDoux)),
                const SizedBox(height: 8),
                Text('Net à recevoir', style: manrope(13, graisse: 650, couleur: p.texteDoux)),
                Montant(s.net, taille: 46),
                if (v != null && v != 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${pourcentSigne(v)} par rapport à ${moisEtAnnee(avant!.mois)} (${context.f(netAvant!)})', style: manrope(13.5, couleur: p.texteDoux)),
                  ),
                const SizedBox(height: 14),
                if (s.reste > 0)
                  Bandeau(
                    icone: s.recu > 0 ? Icons.timelapse_rounded : Icons.schedule_rounded,
                    alerte: s.recu > 0,
                    texte: s.recu > 0
                        ? 'Reçu ${context.f(s.recu)}. Il manque ${context.f(s.reste)}.'
                        : 'Attendu le ${dateCourte(f.prevueLe)}.',
                    action: 'J’ai reçu',
                    surAction: () => ouvrirPaie(context, ficheId: f.id),
                  )
                else
                  Text(f.soldee ? 'Close\u00A0: tu n’attends plus rien pour ce mois.' : 'Le compte y est.', style: manrope(14.5, graisse: 650, couleur: f.soldee ? p.texteDoux : p.nere)),
                if (s.ecartDeclare != null && s.ecartDeclare != 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Bandeau(
                      icone: Icons.calculate_rounded,
                      alerte: true,
                      texte: 'Le bulletin dit ${context.f(f.netDeclare!)}, les lignes donnent ${context.f(calcul.net)}\u00A0: ${context.fSigne(s.ecartDeclare!)}. Une ligne manque peut-être.',
                    ),
                  ),
              ],
            ),
          ),
          if (f.rubriques.isNotEmpty) ...[
            const TitreSection('Du brut au net'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Carte(
                child: Cascade([
                  for (final r in f.rubriques.where((r) => r.nature == Nature.gain)) Marche(r.libelle, calcul.montants[r]!),
                  Marche('Brut', calcul.brut, total: true),
                  for (final r in f.rubriques.where((r) => r.nature == Nature.retenue))
                    Marche(r.mode == ModeRubrique.taux ? '${r.libelle} (${lireTaux(r.valeur)}$fine%)' : r.libelle, -calcul.montants[r]!),
                  Marche('Net', calcul.net, total: true),
                ]),
              ),
            ),
          ],
          const TitreSection('Le bulletin'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (pieces.isNotEmpty) RangeePieces(pieces),
                OutlinedButton.icon(
                  onPressed: () => agir(context, () async {
                    final piece = await choisirPiece(context);
                    if (piece != null) await etat.joindre(piece, ficheId: f.id);
                  }),
                  icon: const Icon(Icons.attach_file_rounded),
                  label: Text(pieces.isEmpty ? 'Joindre le bulletin (photo ou PDF)' : 'Joindre un autre fichier'),
                ),
              ],
            ),
          ),
          const TitreSection('Ce que tu avais noté'),
          if (notes.isEmpty)
            const Vide('Heures en plus, absence, prime promise\u00A0: note-les au travail. Tu les retrouveras ici, devant ton bulletin.')
          else
            for (final n in notes) LigneNote(n),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: Icon(Icons.edit_note_rounded, size: 18, color: p.texteDoux),
                label: const Text('Noter pour ce bulletin'),
                onPressed: () => ouvrirNote(context, genre: GenreNote.travail, liens: [Lien(CibleLien.fiche, f.id)]),
              ),
            ),
          ),
          if (versements.isNotEmpty) ...[
            const TitreSection('Ce qui est arrivé'),
            for (final o in versements) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
          ],
        ],
      ),
    );
  }

  Future<void> _action(BuildContext context, EtatApp etat, Fiche f, String action) async {
    final nav = Navigator.of(context);
    switch (action) {
      case 'modifier':
        await _ouvrir(context, (_) => EditeurPaie(fiche: f));
      case 'solder':
        if (f.soldee ||
            await confirmer(context, titre: 'Ne plus attendre le reste\u00A0?', texte: 'La fiche est close. Aucun argent n’est ajouté\u00A0: ce qui manque n’est pas compté comme reçu.', oui: 'Clore la fiche')) {
          if (context.mounted) await agir(context, () => etat.enregistrerFiche(f.copyWith(soldee: !f.soldee)));
        }
      case 'supprimer':
        if (await confirmer(context, titre: 'Supprimer cette fiche\u00A0?', texte: 'Ses lignes et le bulletin joint seront effacés.', oui: 'Supprimer', danger: true) &&
            context.mounted &&
            await agir(context, () => etat.supprimerFiche(f.id))) {
          nav.pop();
        }
    }
  }
}

/// Recopier un bulletin : pour tous les mois à venir (modèle), ou pour un seul mois (fiche).
class EditeurPaie extends StatefulWidget {
  const EditeurPaie({super.key, this.modele, this.fiche});
  final ModelePaie? modele;
  final Fiche? fiche;

  @override
  State<EditeurPaie> createState() => _EditeurPaieState();
}

class _EditeurPaieState extends State<EditeurPaie> {
  late final _employeur = TextEditingController(text: widget.fiche?.employeur ?? widget.modele?.employeur ?? '');
  late List<Rubrique> _rubriques = [...?(widget.fiche?.rubriques ?? widget.modele?.rubriques)];
  late int? _netDeclare = widget.fiche?.netDeclare;
  late bool _actif = widget.modele?.actif ?? true;

  bool get _unMois => widget.fiche != null;

  @override
  void dispose() {
    _employeur.dispose();
    super.dispose();
  }

  Future<void> _ligne(Nature nature, [int? rang]) async {
    final avant = rang == null ? null : _rubriques[rang];
    final r = await ouvrirFeuille<(Rubrique?,)>(context, (_) => _FormulaireRubrique(nature: nature, existante: avant, premierGain: !_rubriques.any((r) => r.salaireDeBase)));
    if (r == null) return;
    setState(() {
      final neuve = r.$1;
      _rubriques = [
        for (final (i, x) in _rubriques.indexed)
          if (i != rang) (neuve?.salaireDeBase ?? false) ? _sansBase(x) : x else ?neuve,
        if (rang == null) ?neuve,
      ];
    });
  }

  static Rubrique _sansBase(Rubrique r) =>
      r.salaireDeBase ? Rubrique(libelle: r.libelle, nature: r.nature, valeur: r.valeur, mode: r.mode, surQuoi: r.surQuoi, mensuelle: r.mensuelle) : r;

  Future<void> _enregistrer() async {
    final etat = PorteeEtat.lire(context);
    final nav = Navigator.of(context);
    final nom = _employeur.text.trim();
    final ok = await agir(context, () async {
      final f = widget.fiche;
      if (f != null) {
        await etat.enregistrerFiche(f.copyWith(employeur: nom, rubriques: _rubriques, netDeclare: () => _netDeclare));
      } else {
        await etat.enregistrerModele(ModelePaie(id: widget.modele?.id ?? etat.nouvelIdentifiant('m'), employeur: nom, rubriques: _rubriques, actif: _actif));
      }
    });
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final calcul = CalculPaie(_rubriques);
    final valable = _employeur.text.trim().isNotEmpty && calcul.net > 0;
    Widget groupe(Nature n, String titre, String bouton) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EtiquetteChamp(titre),
            for (final (i, r) in _rubriques.indexed)
              if (r.nature == n)
                LigneChamp(
                  icone: r.salaireDeBase ? Icons.star_rounded : (n == Nature.gain ? Icons.add_rounded : Icons.remove_rounded),
                  titre: r.libelle,
                  aide: [
                    if (r.mode == ModeRubrique.taux) '${lireTaux(r.valeur)}$fine% ${r.surQuoi == BaseTaux.brut && n == Nature.retenue ? 'du brut' : 'du salaire de base'}',
                    if (!r.mensuelle) 'cette fois seulement',
                  ].join(', ').ifVide,
                  valeur: fcfa(calcul.montants[r]!),
                  montant: true,
                  surAppui: () => _ligne(n, i),
                ),
            const SizedBox(height: 6),
            TextButton.icon(onPressed: () => _ligne(n), icon: const Icon(Icons.add_rounded), label: Text(bouton)),
          ],
        );
    return Scaffold(
      appBar: AppBar(title: Text(_unMois ? 'Bulletin de ${moisEtAnnee(widget.fiche!.mois)}' : widget.modele == null ? 'Mon bulletin' : 'Bulletin habituel')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                Text(
                  _unMois ? 'Ces changements ne touchent que ce mois.' : 'Ces lignes serviront aux mois à venir. Les fiches déjà créées ne changent pas.',
                  style: manrope(14, couleur: p.texteDoux, hauteur: 1.4),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _employeur,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Employeur', prefixIcon: Icon(Icons.business_center_rounded)),
                ),
                groupe(Nature.gain, 'Ce qu’on te doit', 'Ajouter un gain'),
                groupe(Nature.retenue, 'Ce qu’on te retient', 'Ajouter une retenue'),
                if (_unMois)
                  LigneChamp(
                    icone: Icons.receipt_long_rounded,
                    titre: 'Net écrit sur le bulletin',
                    aide: 'S’il diffère du calcul, $nomApp te le signale.',
                    valeur: _netDeclare == null ? 'Non renseigné' : fcfa(_netDeclare!),
                    surAppui: () async {
                      final v = await demanderMontant(context, titre: 'Net du bulletin', initial: _netDeclare ?? 0, zeroPossible: true);
                      if (v != null) setState(() => _netDeclare = v == 0 ? null : v);
                    },
                  ),
                if (widget.modele != null)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    value: _actif,
                    onChanged: (v) => setState(() => _actif = v),
                    title: Text('Je travaille encore ici', style: manrope(15, graisse: 620, couleur: p.texte)),
                    subtitle: Text('Sinon, plus de nouvelle fiche\u00A0; les anciennes restent.', style: manrope(12.5, couleur: p.texteDoux)),
                  ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.filet))),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              children: [
                DeuxBouts(
                  Text('Net', style: manrope(15, graisse: 700, couleur: p.texteDoux)),
                  Text(fcfa(calcul.net), style: fraunces(26, couleur: calcul.net < 0 ? p.piment : p.texte)),
                ),
                const SizedBox(height: 10),
                FilledButton(onPressed: valable ? _enregistrer : null, child: const Text('Enregistrer')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String? get ifVide => isEmpty ? null : this;
}

/// Rend la ligne dans un triplet : (null) veut dire « retirer cette ligne ».
class _FormulaireRubrique extends StatefulWidget {
  const _FormulaireRubrique({required this.nature, this.existante, required this.premierGain});
  final Nature nature;
  final Rubrique? existante;
  final bool premierGain;

  @override
  State<_FormulaireRubrique> createState() => _FormulaireRubriqueState();
}

class _FormulaireRubriqueState extends State<_FormulaireRubrique> {
  late final Rubrique? _r = widget.existante;
  late final bool _gain = widget.nature == Nature.gain;
  late final _libelle = TextEditingController(text: _r?.libelle ?? (_gain && widget.premierGain ? rubriquesGains.first : ''));
  late ModeRubrique _mode = _r?.mode ?? ModeRubrique.montant;
  late BaseTaux _sur = _r?.surQuoi ?? BaseTaux.brut;
  late int _valeur = _r?.valeur ?? 0;
  late bool _mensuelle = _r?.mensuelle ?? true;

  @override
  void dispose() {
    _libelle.dispose();
    super.dispose();
  }

  Future<void> _modifierValeur() async {
    final v = _mode == ModeRubrique.montant
        ? await demanderMontant(context, titre: _libelle.text.isEmpty ? 'Montant' : _libelle.text, initial: _valeur)
        : await demanderTaux(context, titre: 'Taux, en %', initial: _valeur);
    if (v != null) setState(() => _valeur = v);
  }

  @override
  Widget build(BuildContext context) {
    final proposees = _gain ? rubriquesGains : rubriquesRetenues;
    return FeuilleFormulaire(
      titre: _gain ? 'Un gain' : 'Une retenue',
      bouton: 'Valider',
      surValider: _libelle.text.trim().isEmpty || _valeur <= 0
          ? null
          : () => Navigator.pop(context, (
                Rubrique(
                  libelle: _libelle.text.trim(),
                  nature: widget.nature,
                  valeur: _valeur,
                  mode: _mode,
                  surQuoi: _gain ? BaseTaux.base : _sur,
                  salaireDeBase: _gain && _mode == ModeRubrique.montant && (_r?.salaireDeBase ?? _libelle.text.trim() == rubriquesGains.first),
                  mensuelle: _mensuelle,
                ),
              )),
      retirer: _r == null ? null : 'Retirer cette ligne',
      surRetirer: () => Navigator.pop(context, (null,)),
      children: [
        TextField(controller: _libelle, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Nom de la ligne')),
        const SizedBox(height: 10),
        ChoixPuces<String>(valeurs: proposees, choisie: _libelle.text, libelle: (s) => s, surChoix: (s) => setState(() => _libelle.text = s), defile: true),
        const SizedBox(height: 12),
        SegmentedButton<ModeRubrique>(
          segments: const [ButtonSegment(value: ModeRubrique.montant, label: Text('En francs')), ButtonSegment(value: ModeRubrique.taux, label: Text('En pourcentage'))],
          selected: {_mode},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() {
            _mode = s.first;
            _valeur = 0;
          }),
        ),
        LigneChamp(icone: Icons.payments_rounded, titre: _mode == ModeRubrique.montant ? 'Montant' : 'Taux', valeur: _mode == ModeRubrique.montant ? fcfa(_valeur) : '${lireTaux(_valeur)}$fine%', montant: true, surAppui: _modifierValeur),
        if (_mode == ModeRubrique.taux && !_gain) ...[
          const EtiquetteChamp('Calculé sur'),
          ChoixPuces<BaseTaux>(valeurs: BaseTaux.values, choisie: _sur, libelle: (b) => b == BaseTaux.base ? 'Le salaire de base' : 'Le brut', surChoix: (b) => setState(() => _sur = b)),
        ],
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          value: _mensuelle,
          onChanged: (v) => setState(() => _mensuelle = v),
          title: Text('Tous les mois', style: manrope(15, graisse: 620, couleur: context.palette.texte)),
          subtitle: Text('Éteins pour une prime, une avance ou un rappel.', style: manrope(12.5, couleur: context.palette.texteDoux)),
        ),
      ],
    );
  }
}
