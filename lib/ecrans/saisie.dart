/// Noter une opération : le montant au pavé, un geste pour la calebasse, et c'est enregistré.
/// Le reste (date, note, compte, partage, reçu) est à portée de doigt sans jamais barrer la route.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/clavier.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/habitudes.dart';
import '../domaine/liens.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../domaine/verifications.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'dictee.dart';

/// [modele] : l'opération à modifier, ou à recopier si [copie] est vrai. [date] : le jour touché dans le calendrier.
Future<void> ouvrirSaisie(BuildContext context, {Operation? modele, bool copie = false, TypeOperation type = TypeOperation.depense, String? calebasseId, DateTime? date}) =>
    ouvrirFeuille<void>(context, (_) => FeuilleSaisie(modele: modele, copie: copie, type: type, calebasseId: calebasseId, date: date));

class FeuilleSaisie extends StatefulWidget {
  const FeuilleSaisie({super.key, this.modele, this.copie = false, this.type = TypeOperation.depense, this.calebasseId, this.date});

  final Operation? modele;
  final bool copie;
  final TypeOperation type;
  final String? calebasseId;
  final DateTime? date;

  @override
  State<FeuilleSaisie> createState() => _FeuilleSaisieState();
}

class _FeuilleSaisieState extends State<FeuilleSaisie> {
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final Operation? _m = widget.modele;
  late TypeOperation _type = _m?.type ?? widget.type;
  late int _montant = _m?.montant ?? 0;
  late String? _calebasse = _m?.calebasseId ?? _m?.parts.keys.firstOrNull ?? widget.calebasseId ?? _calebasseHabituelle();
  late String? _point = _m?.sousPointId;
  late final Map<String, int> _autresParts = {...?_m?.parts}..remove(_calebasse);
  late String _compte = _m?.compteId ?? _etat.compteHabituel;
  late String? _vers = _m?.versCompteId ?? _autreCompte(_compte);
  late int _frais = _m?.frais ?? 0;
  late DateTime _date = _m != null && !widget.copie ? _m.date : _aCetteHeure(widget.date ?? _etat.maintenant);
  late final _note = TextEditingController(text: _m?.note ?? '');
  late bool _noteOuverte = _note.text.isNotEmpty;
  FichierJoint? _recu;
  bool _enCours = false;

  /// L'attente que cette opération règle, une fois que la personne l'a dit.
  Attendu? _regle;

  /// Le jour voulu, à l'heure qu'il est.
  DateTime _aCetteHeure(DateTime d) {
    final n = _etat.maintenant;
    return DateTime(d.year, d.month, d.day, n.hour, n.minute, n.second, n.millisecond);
  }

  /// Ce qu'Arzèka attendait et qui ressemble à ce qu'on note.
  Attendu? get _attendu => _m != null || (_type != TypeOperation.depense && _type != TypeOperation.revenu)
      ? null
      : rapprocher(_etat.donnees, _etat.maintenant, montant: _montant, entrant: _type == TypeOperation.revenu, date: _date, calebasseId: _calebasse, texte: _note.text);

  bool get _modifie => _m != null && !widget.copie;

  /// Les trois types courants s'échangent d'un geste. Les autres (salaire, dette, tontine…) gardent leur nature.
  bool get _courant => const {TypeOperation.depense, TypeOperation.revenu, TypeOperation.transfert}.contains(_type);

  /// La dernière calebasse utilisée, sinon la première du quotidien.
  String? _calebasseHabituelle() {
    final actives = _etat.calebassesActives;
    final derniere = _etat.donnees.operations.where((o) => o.estDepense && o.calebasseId != null).firstOrNull?.calebasseId;
    return actives.where((c) => c.id == derniere).firstOrNull?.id ?? actives.where((c) => c.genre == Genre.quotidien).firstOrNull?.id ?? actives.firstOrNull?.id;
  }

  String? _autreCompte(String compte) => _etat.comptesActifs.where((c) => c.id != compte).firstOrNull?.id;

  int get _partPrincipale => _montant - _autresParts.values.fold(0, (a, b) => a + b);

  bool get _complet =>
      _montant > 0 && !_enCours && _partPrincipale > 0 && (_type != TypeOperation.depense || _calebasse != null) && (_type != TypeOperation.transfert || _vers != null);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Operation _operation() {
    final depense = _type == TypeOperation.depense;
    final partagee = depense && _autresParts.isNotEmpty;
    final point = partagee || !_points.any((x) => x.id == _point) ? null : _point;
    final id = _modifie ? _m!.id : _etat.nouvelIdentifiant('o');
    if (_m != null && !_courant) {
      return _m.copyWith(id: id, montant: _montant, date: _date, compteId: _compte, note: _note.text.trim());
    }
    final versEpargne = _type == TypeOperation.transfert && _etat.compte(_vers)?.estEpargne == true;
    return Operation(
      id: id,
      type: _type,
      montant: _montant,
      date: _date,
      compteId: _compte,
      versCompteId: _type == TypeOperation.transfert ? _vers : null,
      frais: _type == TypeOperation.transfert ? _frais : 0,
      calebasseId: (depense && !partagee) || versEpargne || _frais > 0 ? _calebasseDeLOperation(versEpargne) : null,
      sousPointId: depense ? point : (_type == _m?.type ? _m?.sousPointId : null),
      parts: partagee ? {_calebasse!: _partPrincipale, ..._autresParts} : const {},
      note: _note.text.trim(),
    );
  }

  /// Les sous-points de la calebasse choisie. Celui d'une ancienne dépense reste proposé même s'il a été retiré.
  List<SousPoint> get _points => [
        for (final x in _etat.donnees.sousPoints)
          if (x.calebasseId == _calebasse && (!x.archive || x.id == _m?.sousPointId)) x,
      ]..sort((a, b) => a.ordre.compareTo(b.ordre));

  /// Un transfert ne vide une calebasse que s'il met de l'argent de côté ou coûte des frais.
  String? _calebasseDeLOperation(bool versEpargne) {
    if (_type == TypeOperation.depense) return _calebasse;
    if (_type != TypeOperation.transfert) return null;
    if (_m?.type == TypeOperation.transfert) return _m!.calebasseId;
    final actives = _etat.calebassesActives;
    if (versEpargne) return actives.where((c) => c.genre == Genre.epargne).firstOrNull?.id;
    return (actives.where((c) => c.icone == 'telephone').firstOrNull ?? actives.where((c) => c.genre == Genre.quotidien).firstOrNull)?.id;
  }

  Future<void> _enregistrer() async {
    final messager = ScaffoldMessenger.of(context);
    final discret = context.masque;
    setState(() => _enCours = true);
    HapticFeedback.mediumImpact();
    late Operation o;
    final regle = _regle != null && _memeAttente(_regle, _attendu) ? _regle : null;
    final ok = await agir(context, () async {
      o = await _etat.enregistrerOperation(_operation(), joints: [?_recu]);
      if (regle != null) await _etat.relierOperation(o.id, regle);
    });
    if (!mounted) return;
    if (!ok) return setState(() => _enCours = false);
    Navigator.of(context).pop();
    final montant = discret ? '' : '\u00A0: ${fcfa(o.montant)}';
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        persist: false,
        content: Text(_modifie ? 'Corrigé$montant' : 'Noté$montant${regle != null ? ', et «\u00A0${regle.libelle}\u00A0» est réglé' : o.estDepense && o.parts.isEmpty ? ', ${_etat.livre.nomDuPoste(o.calebasseId, o.sousPointId) ?? ''}' : ''}'),
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () => _modifie ? _etat.enregistrerOperation(_m!) : _etat.supprimerOperation(o.id),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    PorteeEtat.de(context);
    final p = context.palette;
    final ecrit = MediaQuery.viewInsetsOf(context).bottom > 0;
    final petit = MediaQuery.sizeOf(context).height < 700;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                if (_courant)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SegmentedButton<TypeOperation>(
                      segments: [
                        const ButtonSegment(value: TypeOperation.depense, label: Text('Dépense')),
                        const ButtonSegment(value: TypeOperation.revenu, label: Text('Revenu')),
                        if (_etat.comptesActifs.length > 1) const ButtonSegment(value: TypeOperation.transfert, label: Text('Transfert')),
                      ],
                      selected: {_type},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() => _type = s.first),
                    ),
                  )
                else
                  Text(_type.libelle, textAlign: TextAlign.center, style: manrope(19, graisse: 760, couleur: p.texte)),
                const SizedBox(height: 14),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Montant(_montant, taille: petit ? 44 : 54, couleur: _montant == 0 ? p.texteDoux : p.texte, toujoursVisible: true),
                  ),
                ),
                const SizedBox(height: 4),
                _consequence(context),
                if (_montant == 0 && _m == null && _type == TypeOperation.depense) _habitudes(),
                if (_type == TypeOperation.depense) ...[
                  const SizedBox(height: 12),
                  ChoixPuces<Calebasse>(
                    defile: true,
                    marges: const EdgeInsets.symmetric(horizontal: 20),
                    valeurs: _calebassesRangees(),
                    choisie: _etat.calebasse(_calebasse),
                    libelle: (c) => c.nom,
                    icone: (c) => c.icone,
                    surChoix: (c) => setState(() {
                      if (c.id != _calebasse) _point = c.id == _m?.calebasseId ? _m?.sousPointId : sousPointDevine(_etat.donnees, c.id, _note.text)?.id;
                      _calebasse = c.id;
                      _autresParts.remove(c.id);
                    }),
                  ),
                  if (_autresParts.isEmpty && _points.isNotEmpty) _sousPoints(),
                  if (_autresParts.isNotEmpty) _partage(context),
                ],
                _rapprochement(context),
                _comptes(context),
                _details(context),
                if (_noteOuverte)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: TextField(
                      controller: _note,
                      onChanged: (_) => setState(() {}),
                      autofocus: _note.text.isEmpty,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(hintText: 'Riz gras, essence… #amis', prefixIcon: Icon(Icons.edit_note_rounded)),
                    ),
                  ),
              ],
            ),
          ),
          if (!ecrit)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClavierMontant(valeur: _montant, surChangement: (v) => setState(() => _montant = v), hauteurTouche: petit ? 44 : 54),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: FilledButton(
              onPressed: _complet ? _enregistrer : null,
              child: Text(_montant == 0
                  ? 'Saisis un montant'
                  : _partPrincipale <= 0
                      ? 'Les parts dépassent le montant'
                      : _modifie
                          ? 'Enregistrer ${fcfa(_montant)}'
                          : 'Noter ${fcfa(_montant)}'),
            ),
          ),
        ],
      ),
    );
  }

  List<Calebasse> _calebassesRangees() => _etat.calebassesActives
    ..sort((a, b) {
      final ga = a.genre == Genre.quotidien ? 0 : 1, gb = b.genre == Genre.quotidien ? 0 : 1;
      return ga != gb ? ga.compareTo(gb) : a.ordre.compareTo(b.ordre);
    });

  /// Ce que l'opération va changer, dit avant de valider.
  Widget _consequence(BuildContext context) {
    final p = context.palette;
    var texte = ' ';
    var alerte = false;
    if (!_modifie) {
      final soldeApres = _etat.solde(_compte) - _montant - (_type == TypeOperation.transfert ? _frais : 0);
      if (_type == TypeOperation.depense) {
        final e = _etat.bilan?.calebasses.where((e) => e.calebasse.id == _calebasse).firstOrNull;
        if (e != null && jour(_date) == jour(_etat.maintenant)) {
          final point = _autresParts.isEmpty ? e.sousPoints.where((x) => x.point!.id == _point && x.prevu > 0).firstOrNull : null;
          final nom = point?.point!.nom ?? e.calebasse.nom;
          final reste = (point?.reste ?? e.reste) - _partPrincipale;
          alerte = reste < 0;
          texte = alerte ? '$nom\u00A0: il manquera ${context.f(-reste)}' : '$nom\u00A0: il restera ${context.f(reste)}';
        }
      }
      if (_type != TypeOperation.revenu && _montant > 0 && soldeApres < 0) {
        alerte = true;
        texte = '${_etat.compte(_compte)?.nom}\u00A0: ce compte passerait à ${context.f(soldeApres)}';
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(texte, textAlign: TextAlign.center, style: manrope(13.5, graisse: 600, couleur: alerte ? p.piment : p.texteDoux)),
    );
  }

  /// « Essence », « Nourriture » : préciser est un geste de plus, jamais une obligation.
  Widget _sousPoints() => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: ChoixPuces<SousPoint?>(
          defile: true,
          marges: const EdgeInsets.symmetric(horizontal: 20),
          valeurs: [null, ..._points],
          choisie: _points.where((x) => x.id == _point).firstOrNull,
          libelle: (x) => x?.nom ?? 'Sans précision',
          surChoix: (x) => setState(() => _point = x?.id),
        ),
      );

  static bool _memeAttente(Attendu? a, Attendu? b) => a != null && b != null && a.id == b.id && a.date == b.date;

  /// « C'est bien “Eau”, prévue le 12 ? » : sans ce lien, la facture resterait à payer alors qu'elle l'est.
  Widget _rapprochement(BuildContext context) {
    final a = _attendu;
    if (a == null) return const SizedBox.shrink();
    final p = context.palette;
    final oui = _memeAttente(_regle, a);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Semantics(
        container: true,
        toggled: oui,
        child: Material(
          color: oui ? p.bissap.withValues(alpha: p.sombre ? 0.2 : 0.1) : p.surfaceRelevee,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _regle = oui ? null : a);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              child: Row(children: [
                Icon(oui ? Icons.check_circle_rounded : Icons.link_rounded, color: oui ? p.bissap : p.texteDoux),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    oui ? '«\u00A0${a.libelle}\u00A0» sera réglé en même temps.' : 'C’est bien «\u00A0${a.libelle}\u00A0», prévu le ${dateCourte(a.date)}\u00A0? Touche pour le régler.',
                    style: manrope(13.5, graisse: 620, couleur: p.texte, hauteur: 1.35),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Les dépenses qui reviennent souvent : un geste remplit tout.
  Widget _habitudes() {
    final liste = habitudes(_etat.donnees, _etat.maintenant);
    if (liste.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            for (final h in liste)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(iconeDe(_etat.calebasse(h.calebasseId)?.icone ?? 'autre'), size: 18, color: context.palette.texteDoux),
                  label: Text('${h.note} · ${fcfa(h.montant)}'),
                  onPressed: () => setState(() {
                    _montant = h.montant;
                    _calebasse = h.calebasseId;
                    _point = h.sousPointId;
                    _compte = h.compteId;
                    _note.text = h.note;
                    _noteOuverte = true;
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _partage(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        children: [
          for (final e in {_calebasse!: _partPrincipale, ..._autresParts}.entries)
            Row(
              children: [
                Icon(iconeDe(_etat.calebasse(e.key)!.icone), size: 18, color: p.texteDoux),
                const SizedBox(width: 8),
                Expanded(child: Text(_etat.calebasse(e.key)!.nom, style: manrope(14.5, graisse: 620, couleur: p.texte))),
                Text(fcfa(e.value), style: fraunces(16, couleur: e.value > 0 ? p.texte : p.piment)),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: e.key == _calebasse
                      ? null
                      : IconButton(tooltip: 'Retirer cette part', icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => setState(() => _autresParts.remove(e.key))),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _ajouterPart() async {
    final libres = [for (final c in _calebassesRangees()) if (c.id != _calebasse && !_autresParts.containsKey(c.id) && c.genre != Genre.epargne) c];
    final c = await choisirDans<Calebasse>(context, titre: 'Quelle autre calebasse\u00A0?', valeurs: libres, libelle: (c) => c.nom, icone: (c) => c.icone);
    if (c == null || !mounted) return;
    final v = await demanderMontant(context, titre: 'Quelle part pour ${c.nom}\u00A0?', maximum: _partPrincipale - 1, bouton: 'Ajouter cette part');
    if (v != null) setState(() => _autresParts[c.id] = v);
  }

  Widget _comptes(BuildContext context) {
    final comptes = _etat.comptesActifs;
    if (comptes.length < 2) return const SizedBox(height: 10);
    Widget rangee(String titre, String? choisi, ValueChanged<String> surChoix, {String? sauf}) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: SizedBox(width: 54, child: Text(titre, style: manrope(13, graisse: 680, couleur: context.palette.texteDoux))),
              ),
              Expanded(
                child: ChoixPuces<Compte>(
                  defile: true,
                  marges: const EdgeInsets.only(right: 20),
                  valeurs: [for (final c in comptes) if (c.id != sauf) c],
                  choisie: _etat.compte(choisi),
                  libelle: (c) => c.nom,
                  icone: (c) => c.type.icone,
                  surChoix: (c) => setState(() => surChoix(c.id)),
                ),
              ),
            ],
          ),
        );
    if (_type != TypeOperation.transfert) return rangee(_type == TypeOperation.depense ? 'Payé' : 'Reçu', _compte, (id) => _compte = id);
    return Column(
      children: [
        rangee('De', _compte, (id) {
          _compte = id;
          if (_vers == id) _vers = _autreCompte(id);
        }),
        rangee('Vers', _vers, (id) => _vers = id, sauf: _compte),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final debut = premierJour(_etat.donnees) ?? _etat.maintenant;
    Widget puce(IconData icone, String texte, VoidCallback surAppui) => ActionChip(
          avatar: Icon(icone, size: 18, color: context.palette.texteDoux),
          label: Text(texte),
          onPressed: surAppui,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 0,
        children: [
          puce(Icons.event_rounded, jourFamilier(_date, _etat.maintenant), () async {
            final d = await demanderDate(context, initiale: _date, premiere: debut, derniere: _etat.maintenant);
            if (d == null) return;
            setState(() => _date = _aCetteHeure(d));
          }),
          if (!_noteOuverte) puce(Icons.edit_note_rounded, 'Note', () => setState(() => _noteOuverte = true)),
          if (_m == null && _montant == 0 && (_type == TypeOperation.depense || _type == TypeOperation.revenu))
            puce(Icons.mic_rounded, 'Dicter', () {
              final nav = Navigator.of(context);
              nav.pop();
              ouvrirDictee(nav.context);
            }),
          if (_type == TypeOperation.depense && _montant > 1) puce(Icons.call_split_rounded, 'Partager', _ajouterPart),
          if (_type == TypeOperation.transfert)
            puce(Icons.toll_rounded, _frais == 0 ? 'Frais' : 'Frais ${fcfa(_frais)}', () async {
              final v = await demanderMontant(context, titre: 'Frais du transfert', initial: _frais, zeroPossible: true);
              if (v != null) setState(() => _frais = v);
            }),
          puce(_recu == null ? Icons.attach_file_rounded : Icons.task_rounded, _recu == null ? 'Reçu' : _recu!.nom, () async {
            if (_recu != null) return setState(() => _recu = null);
            await agir(context, () async {
              final f = await choisirPiece(context);
              if (mounted) setState(() => _recu = f);
            });
          }),
        ],
      ),
    );
  }
}

/// Choisir dans une liste courte, avec icônes.
Future<T?> choisirDans<T>(BuildContext context, {required String titre, required List<T> valeurs, required String Function(T) libelle, String Function(T)? icone, String Function(T)? detail}) =>
    ouvrirFeuille<T>(context, (context) {
      final p = context.palette;
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text(titre, style: manrope(18, graisse: 760, couleur: p.texte))),
          for (final v in valeurs)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: icone == null ? null : Icon(iconeDe(icone(v)), color: p.sombre ? p.miel : p.mielProfond),
              title: Text(libelle(v), style: manrope(15.5, graisse: 650, couleur: p.texte)),
              subtitle: detail == null ? null : Text(detail(v), style: manrope(12.5, couleur: p.texteDoux)),
              onTap: () => Navigator.pop(context, v),
            ),
        ],
      );
    });
