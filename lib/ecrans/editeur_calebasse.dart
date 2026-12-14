/// Créer ou modifier une calebasse : son nom, son genre, son montant, et les sous-points qu'elle contient.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/clavier.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';

/// [ajouter] : on vient pour un sous-point, sa feuille s'ouvre tout de suite.
Future<void> modifierCalebasse(BuildContext context, Calebasse? existante, {bool ajouter = false}) =>
    ouvrirFeuille<void>(context, (_) => _EditeurCalebasse(existante: existante, ajouter: ajouter));

class _EditeurCalebasse extends StatefulWidget {
  const _EditeurCalebasse({this.existante, this.ajouter = false});

  final Calebasse? existante;
  final bool ajouter;

  @override
  State<_EditeurCalebasse> createState() => _EditeurCalebasseState();
}

class _EditeurCalebasseState extends State<_EditeurCalebasse> {
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final String _id = widget.existante?.id ?? _etat.nouvelIdentifiant();
  late final _nom = TextEditingController(text: widget.existante?.nom ?? '');
  late String _icone = widget.existante?.icone ?? 'autre';
  late Genre _genre = widget.existante?.genre ?? Genre.quotidien;
  late int _prevu = widget.existante?.prevu ?? 0;
  late List<SousPoint> _points = _etat.sousPointsDe(_id);

  /// Remplir la calebasse dès ce mois-ci. Une nouvelle calebasse le propose d'elle-même.
  late bool _desCeMois = widget.existante == null;

  int get _precise => _points.fold(0, (s, x) => s + x.prevu);

  @override
  void initState() {
    super.initState();
    if (widget.ajouter) WidgetsBinding.instance.addPostFrameCallback((_) => _sousPoint(null));
  }

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  /// Ce que la calebasse contiendrait ce mois-ci : pas plus que l'argent qui attend, pas moins que ce qui en est sorti.
  ({int recu, int depense, int libre, int cible}) get _mois {
    final bilan = _etat.bilan;
    final e = bilan?.calebasses.where((x) => x.calebasse.id == _id).firstOrNull;
    final recu = e?.prevu ?? 0, depense = math.max(0, e?.depense ?? 0), libre = math.max(0, bilan?.nonReparti ?? 0);
    final cible = _prevu > recu ? math.min(_prevu, recu + libre) : math.min(recu, math.max(_prevu, depense));
    return (recu: recu, depense: depense, libre: libre, cible: cible);
  }

  Future<void> _sousPoint(SousPoint? existant) async {
    final autres = [for (final x in _points) if (x.id != existant?.id) x];
    final saisie = await ouvrirFeuille<_Saisie>(
      context,
      (_) => _FeuilleSousPoint(existant, libre: _prevu - autres.fold(0, (s, x) => s + x.prevu), pris: {for (final x in autres) plat(x.nom).trim()}),
    );
    if (saisie == null || !mounted) return;
    if (saisie.retire) return setState(() => _points = autres);
    // Un sous-point retiré puis remis sous le même nom retrouve son histoire.
    final ancien = existant ??
        _etat.donnees.sousPoints.where((x) => x.calebasseId == _id && x.archive && plat(x.nom).trim() == plat(saisie.nom).trim()).firstOrNull ??
        SousPoint(id: _etat.nouvelIdentifiant('s'), calebasseId: _id, nom: saisie.nom, ordre: _points.fold(0, (m, x) => math.max(m, x.ordre + 1)));
    final neuf = ancien.copyWith(nom: saisie.nom, prevu: saisie.prevu, archive: false);
    setState(() => _points = existant == null ? [..._points, neuf] : [for (final x in _points) x.id == neuf.id ? neuf : x]);
  }

  Future<void> _enregistrer() async {
    final c = Calebasse(
      id: _id,
      nom: _nom.text.trim().isEmpty ? widget.existante!.nom : _nom.text.trim(),
      icone: _icone,
      genre: _genre,
      prevu: _prevu,
      ordre: widget.existante?.ordre ?? _etat.donnees.calebasses.length,
    );
    final m = _mois;
    final ok = await agir(context, () => _etat.enregistrerCalebasse(c, sousPoints: _points, ceMois: _desCeMois && m.cible != m.recu ? m.cible : null));
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> _retirer() async {
    final nav = Navigator.of(context);
    final ok = await confirmer(
      context,
      titre: 'Retirer ${widget.existante!.nom}\u00A0?',
      texte: 'Ce qu’elle contient encore redevient de l’argent à répartir. Ses anciennes dépenses gardent son nom, et tu pourras la ressortir.',
      oui: 'Retirer',
      danger: true,
    );
    if (!ok || !mounted) return;
    if (await agir(context, () => _etat.retirerCalebasse(_id))) {
      nav
        ..pop()
        ..maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final nomme = _nom.text.trim().isNotEmpty || widget.existante != null;
    return FeuilleFormulaire(
      titre: widget.existante == null ? 'Nouvelle calebasse' : 'Modifier ${widget.existante!.nom}',
      bouton: nomme ? 'Enregistrer' : 'Donne-lui un nom',
      surValider: nomme && _precise <= _prevu ? _enregistrer : null,
      retirer: widget.existante == null ? null : 'Retirer cette calebasse',
      surRetirer: _retirer,
      children: [
        TextField(
          controller: _nom,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Nom', hintText: 'Argent de poche'),
          textCapitalization: TextCapitalization.sentences,
        ),
        LigneChamp(
          icone: Icons.water_drop_rounded,
          titre: 'Montant prévu chaque mois',
          valeur: fcfa(_prevu),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Montant prévu', initial: _prevu, zeroPossible: true);
            if (v != null) setState(() => _prevu = v);
          },
        ),
        _ceMois(context),
        ..._dedans(context),
        const EtiquetteChamp('Genre'),
        ChoixPuces<Genre>(valeurs: Genre.values, choisie: _genre, libelle: (g) => g.libelle, surChoix: (g) => setState(() => _genre = g)),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(_genre.explication, style: manrope(12.5, couleur: context.palette.texteDoux, hauteur: 1.4))),
        const EtiquetteChamp('Icône'),
        ChoixIcone(choisie: _icone, surChoix: (i) => setState(() => _icone = i)),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _ceMois(BuildContext context) {
    final m = _mois;
    if (_prevu == m.recu) return const SizedBox.shrink();
    final p = context.palette;
    final possible = m.cible != m.recu;
    final texte = !possible
        ? 'Tout ton argent est déjà réparti. Elle se remplira à la prochaine paie, ou déplace l’argent d’une autre calebasse.'
        : _prevu < m.recu
            ? '${fcfa(m.recu - m.cible)} redeviendront de l’argent à répartir.'
            : m.cible < _prevu
                ? 'Il ne reste que ${fcfa(m.libre)} à répartir\u00A0: elle contiendra ${fcfa(m.cible)} ce mois-ci.'
                : 'Pris sur les ${fcfa(m.libre)} qui attendent une calebasse.';
    return SwitchListTile(
      contentPadding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
      value: possible && _desCeMois,
      onChanged: possible ? (v) => setState(() => _desCeMois = v) : null,
      title: Text('Dès ce mois-ci', style: manrope(15, graisse: 640, couleur: p.texte)),
      subtitle: Text(texte, style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4)),
    );
  }

  List<Widget> _dedans(BuildContext context) {
    final p = context.palette;
    final trop = _precise - _prevu;
    return [
      const EtiquetteChamp('À l’intérieur'),
      if (_points.isEmpty)
        Text('Des sous-points pour savoir à quoi sert l’argent\u00A0: essence, nourriture, sorties.', style: manrope(13, couleur: p.texteDoux, hauteur: 1.4)),
      for (final x in _points)
        LigneChamp(icone: Icons.subdirectory_arrow_right_rounded, titre: x.nom, valeur: x.prevu == 0 ? 'Sans montant' : fcfa(x.prevu), montant: x.prevu > 0, surAppui: () => _sousPoint(x)),
      if (_points.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: trop > 0
              ? Bandeau(
                  icone: Icons.warning_amber_rounded,
                  alerte: true,
                  texte: 'L’intérieur fait ${fcfa(_precise)}, soit ${fcfa(trop)} de plus que la calebasse.',
                  action: 'Agrandir',
                  surAction: () => setState(() => _prevu = _precise),
                )
              : Text(
                  trop == 0 ? 'Tout est précisé.' : '${fcfa(-trop)} restent sans précision.',
                  style: manrope(13.5, graisse: 620, couleur: p.texteDoux),
                ),
        ),
      const SizedBox(height: 10),
      OutlinedButton.icon(onPressed: () => _sousPoint(null), icon: const Icon(Icons.add_rounded), label: const Text('Ajouter un sous-point')),
    ];
  }
}

typedef _Saisie = ({String nom, int prevu, bool retire});

/// Un sous-point : son nom, et sa part de la calebasse.
class _FeuilleSousPoint extends StatefulWidget {
  const _FeuilleSousPoint(this.existant, {required this.libre, required this.pris});
  final SousPoint? existant;

  /// Ce que les autres sous-points laissent dans la calebasse.
  final int libre;

  /// Les noms déjà pris par les autres, mis à plat.
  final Set<String> pris;

  @override
  State<_FeuilleSousPoint> createState() => _FeuilleSousPointState();
}

class _FeuilleSousPointState extends State<_FeuilleSousPoint> {
  late final _nom = TextEditingController(text: widget.existant?.nom ?? '');
  late int _prevu = widget.existant?.prevu ?? 0;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final clavier = MediaQuery.viewInsetsOf(context).bottom > 0;
    final nom = _nom.text.trim();
    final dejaPris = widget.pris.contains(plat(nom).trim());
    return FeuilleFormulaire(
      titre: widget.existant == null ? 'Nouveau sous-point' : widget.existant!.nom,
      bouton: nom.isEmpty
          ? 'Donne-lui un nom'
          : dejaPris
              ? 'Ce nom est déjà pris'
              : _prevu == 0
                  ? 'Valider sans montant'
                  : 'Valider ${fcfa(_prevu)}',
      surValider: nom.isEmpty || dejaPris ? null : () => Navigator.pop(context, (nom: nom, prevu: _prevu, retire: false)),
      retirer: widget.existant == null ? null : 'Retirer ce sous-point',
      surRetirer: () => Navigator.pop(context, (nom: nom, prevu: 0, retire: true)),
      children: [
        TextField(
          controller: _nom,
          autofocus: widget.existant == null,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Nom', hintText: 'Essence'),
        ),
        const SizedBox(height: 16),
        Center(child: FittedBox(child: Montant(_prevu, taille: 46, couleur: _prevu == 0 ? p.texteDoux : p.texte, toujoursVisible: true))),
        const SizedBox(height: 4),
        Text(
          widget.libre <= 0
              ? 'La calebasse est déjà toute précisée.'
              : _prevu > widget.libre
                  ? '${fcfa(_prevu - widget.libre)} de plus que ce qui reste dans la calebasse.'
                  : 'Il reste ${fcfa(widget.libre - _prevu)} à préciser dans la calebasse.',
          textAlign: TextAlign.center,
          style: manrope(13, graisse: 600, couleur: p.texteDoux),
        ),
        if (!clavier) ...[
          const SizedBox(height: 14),
          ClavierMontant(valeur: _prevu, surChangement: (v) => setState(() => _prevu = v), hauteurTouche: MediaQuery.sizeOf(context).height < 700 ? 44 : 54),
        ],
      ],
    );
  }
}
