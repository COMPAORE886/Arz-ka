/// Le carnet : des notes écrites comme on parle. Arzèka y lit un jour, une somme, une calebasse, et propose de les relier.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../domaine/calculs.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/lecture_note.dart';
import '../domaine/liens.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'a_venir.dart';
import 'liens.dart';
import 'operations.dart';

void ouvrirCarnet(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranCarnet()));

/// Une note à écrire, ou [existante] à relire. [liens] : ce dont on parle déjà.
Future<void> ouvrirNote(BuildContext context, {NoteFinanciere? existante, DateTime? date, GenreNote? genre, List<Lien> liens = const []}) =>
    ouvrirFeuille<void>(context, (_) => _FeuilleNote(existante: existante, date: date, genre: genre, liens: liens));

IconData iconeDuGenre(GenreNote g) => switch (g) {
      GenreNote.note => Icons.sticky_note_2_outlined,
      GenreNote.rappel => Icons.task_alt_rounded,
      GenreNote.depense => Icons.north_east_rounded,
      GenreNote.rentree => Icons.south_west_rounded,
      GenreNote.travail => Icons.work_outline_rounded,
    };

// ————— La liste —————

class EcranCarnet extends StatefulWidget {
  const EcranCarnet({super.key});

  @override
  State<EcranCarnet> createState() => _EcranCarnetState();
}

class _EcranCarnetState extends State<EcranCarnet> {
  GenreNote? _genre;
  String _texte = '';

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final d = etat.donnees;
    final p = context.palette;
    final auj = jour(etat.maintenant);
    final mots = plat(_texte).split(RegExp(r'\s+')).where((m) => m.isNotEmpty).toList();
    bool correspond(NoteFinanciere n) =>
        (_genre == null || n.genre == _genre) &&
        (mots.isEmpty || mots.every(plat([n.texte, n.genre.libelle, '${n.montant ?? ''}', for (final l in n.liens) ?nomDuLien(d, l)].join(' ')).contains));
    final notes = [for (final n in d.notes) if (correspond(n)) n];
    // Une note simple vit jusqu'à son jour ; les autres, jusqu'à ce qu'elles soient réglées ou cochées.
    bool ouverte(NoteFinanciere n) => !etat.livre.reglee(n) && (n.genre != GenreNote.note || !n.date.isBefore(auj));
    final devant = [for (final n in notes) if (ouverte(n)) n]..sort((a, b) => a.date.compareTo(b.date));
    final derriere = [for (final n in notes) if (!ouverte(n)) n]..sort((a, b) => b.date.compareTo(a.date));
    final parMois = <DateTime, List<NoteFinanciere>>{};
    for (final n in derriere) {
      (parMois[DateTime(n.date.year, n.date.month)] ??= []).add(n);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Mon carnet')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => ouvrirNote(context),
        backgroundColor: p.bissapPlein,
        foregroundColor: p.surBissap,
        icon: const Icon(Icons.edit_rounded),
        label: const Text('Écrire'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: TextField(
              onChanged: (v) => setState(() => _texte = v),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(hintText: 'Chercher dans le carnet', prefixIcon: Icon(Icons.search_rounded)),
            ),
          ),
          ChoixPuces<GenreNote?>(
            defile: true,
            marges: const EdgeInsets.symmetric(horizontal: 20),
            valeurs: const [null, ...GenreNote.values],
            choisie: _genre,
            libelle: (g) => g?.libelle ?? 'Tout',
            surChoix: (g) => setState(() => _genre = g),
          ),
          if (d.notes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Vide('Écris comme tu parles\u00A0: «\u00A0Vendredi, payer 25\u00A0000\u00A0F au menuisier\u00A0». $nomApp y lit le jour et la somme, et les pose dans ton calendrier.'),
            )
          else if (notes.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 18), child: Vide('Aucune note ne correspond.')),
          if (devant.isNotEmpty) ...[
            const TitreSection('En cours'),
            for (final n in devant) LigneNote(n),
          ],
          for (final e in parMois.entries) ...[
            TitreSection(majuscule(moisEtAnnee(e.key))),
            for (final n in e.value) LigneNote(n),
          ],
        ],
      ),
    );
  }
}

class LigneNote extends StatelessWidget {
  const LigneNote(this.note, {super.key, this.avecDate = true, this.marge = 20});
  final NoteFinanciere note;
  final bool avecDate;
  final double marge;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final n = note;
    final reglee = etat.livre.reglee(n);
    final payee = reglee && n.operationId != null && !n.faite;
    final retard = !reglee && n.genre != GenreNote.note && n.genre != GenreNote.travail && n.date.isBefore(jour(etat.maintenant));
    final detail = [
      if (avecDate) jourFamilier(n.date, etat.maintenant),
      if (n.montant != null) context.f(n.montant!),
      if (payee) n.genre == GenreNote.rentree ? 'reçu' : 'payé',
      if (retard) 'en attente',
      for (final l in n.liens) ?nomDuLien(etat.donnees, l),
    ].join(' · ');
    return InkWell(
      onTap: () => ouvrirNote(context, existante: n),
      child: Padding(
        padding: EdgeInsets.fromLTRB(marge, 9, marge == 0 ? 0 : 8, 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(iconeDuGenre(n.genre), size: 21, color: reglee ? p.texteDoux : retard ? p.piment : (p.sombre ? p.miel : p.mielProfond)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.texte,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: manrope(15, graisse: 620, couleur: reglee ? p.texteDoux : p.texte, hauteur: 1.35).copyWith(decoration: n.faite ? TextDecoration.lineThrough : null),
                  ),
                  if (detail.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(detail, style: manrope(12.5, graisse: retard ? 650 : 500, couleur: retard ? p.piment : p.texteDoux, hauteur: 1.35)),
                    ),
                ],
              ),
            ),
            if (n.genre != GenreNote.note && !payee)
              IconButton(
                tooltip: n.prevoit && !reglee ? 'Confirmer «\u00A0${n.texte}\u00A0»' : (n.faite ? 'Remettre à faire' : 'C’est fait'),
                icon: Icon(n.faite ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded, color: n.faite ? p.nere : p.bissap),
                onPressed: () => n.prevoit && !reglee ? confirmerNote(context, n) : agir(context, () => etat.cocherNote(n.id, !n.faite)),
              ),
          ],
        ),
      ),
    );
  }
}

/// L'argent annoncé par une note a bougé : même geste que pour une échéance.
Future<void> confirmerNote(BuildContext context, NoteFinanciere n) => confirmerAttendu(
      context,
      Attendu(
        origine: OrigineAttendu.note,
        id: n.id,
        libelle: n.texte,
        date: jour(n.date),
        montant: n.montant!,
        entrant: n.genre == GenreNote.rentree,
        calebasseId: n.idDe(CibleLien.calebasse),
      ),
    );

// ————— Écrire —————

enum _Champ { date, montant, genre, liens }

class _FeuilleNote extends StatefulWidget {
  const _FeuilleNote({this.existante, this.date, this.genre, this.liens = const []});
  final NoteFinanciere? existante;
  final DateTime? date;
  final GenreNote? genre;
  final List<Lien> liens;

  @override
  State<_FeuilleNote> createState() => _FeuilleNoteState();
}

class _FeuilleNoteState extends State<_FeuilleNote> {
  late final EtatApp _etat = PorteeEtat.lire(context);
  late final NoteFinanciere? _n = widget.existante;
  late final _texte = TextEditingController(text: _n?.texte ?? '');
  late DateTime _date = _n?.date ?? jour(widget.date ?? _etat.maintenant);
  late int? _montant = _n?.montant;
  late GenreNote _genre = _n?.genre ?? widget.genre ?? GenreNote.note;
  late List<Lien> _liens = _n?.liens ?? widget.liens;

  /// Ce que la personne a choisi elle-même : la lecture du texte n'y touche plus.
  late final Set<_Champ> _choisis = _n != null ? {..._Champ.values} : {if (widget.date != null) _Champ.date, if (widget.genre != null) _Champ.genre};

  /// Ce qui vient de la lecture, pour le dire à l'écran.
  final Set<_Champ> _lus = {};

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  void _lire(String texte) {
    final l = _choisis.length == _Champ.values.length ? const LectureNote() : lireNote(texte, _etat.donnees, _etat.maintenant);
    void poser(_Champ c, bool trouve, VoidCallback changement) {
      if (_choisis.contains(c)) return;
      changement();
      if (trouve) _lus.add(c);
    }

    setState(() {
      _lus.clear();
      poser(_Champ.date, l.date != null, () => _date = l.date ?? jour(_etat.maintenant));
      poser(_Champ.montant, l.montant != null, () => _montant = l.montant);
      poser(_Champ.genre, l.genre != null, () => _genre = l.genre ?? GenreNote.note);
      poser(_Champ.liens, l.liens.isNotEmpty, () => _liens = {...widget.liens, ...l.liens}.toList());
    });
  }

  void _choisir(_Champ c, VoidCallback changement) => setState(() {
        _choisis.add(c);
        _lus.remove(c);
        changement();
      });

  String? _aide(_Champ c) => _lus.contains(c) ? 'Lu dans ta note. Touche pour changer.' : null;

  Future<void> _enregistrer() async {
    final nav = Navigator.of(context);
    HapticFeedback.mediumImpact();
    final n = NoteFinanciere(
      id: _n?.id ?? _etat.nouvelIdentifiant('n'),
      date: jour(_date),
      genre: _genre,
      texte: _texte.text.trim(),
      montant: _montant,
      liens: _liens,
      faite: _n?.faite ?? false,
      operationId: _n?.operationId,
      creeLe: _n?.creeLe ?? _etat.maintenant,
    );
    if (await agir(context, () => _etat.enregistrerNote(n))) nav.pop();
  }

  Future<void> _effacer() async {
    final nav = Navigator.of(context);
    final messager = ScaffoldMessenger.of(context);
    final n = _n!;
    if (!await agir(context, () => _etat.supprimerNote(n.id))) return;
    nav.pop();
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(persist: false, content: const Text('Note effacée'), action: SnackBarAction(label: 'Annuler', onPressed: () => _etat.enregistrerNote(n))));
  }

  Future<void> _cocher(bool faite) async {
    final nav = Navigator.of(context);
    if (await agir(context, () => _etat.cocherNote(_n!.id, faite))) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    PorteeEtat.de(context);
    final p = context.palette;
    final d = _etat.donnees;
    final operation = d.operations.where((o) => o.id == _n?.operationId).firstOrNull;
    final attend = _n != null && _n.prevoit && !_etat.livre.reglee(_n);
    return FeuilleFormulaire(
      titre: _n == null ? 'Écrire dans le carnet' : 'Ta note',
      bouton: 'Enregistrer',
      surValider: _texte.text.trim().isEmpty ? null : _enregistrer,
      retirer: _n == null ? null : 'Effacer cette note',
      surRetirer: _effacer,
      children: [
        TextField(
          controller: _texte,
          autofocus: _n == null,
          onChanged: _lire,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Vendredi, payer 25\u00A0000\u00A0F au menuisier'),
        ),
        const SizedBox(height: 12),
        ChoixPuces<GenreNote>(
          valeurs: GenreNote.values,
          choisie: _genre,
          libelle: (g) => g.libelle,
          surChoix: (g) => _choisir(_Champ.genre, () => _genre = g),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(
            _genre.argent && _montant == null ? 'Ajoute une somme pour qu’elle compte dans ce qui arrive.' : _genre.explication,
            style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4),
          ),
        ),
        LigneChamp(
          icone: Icons.event_rounded,
          titre: 'Le jour',
          valeur: jourFamilier(_date, _etat.maintenant),
          aide: _aide(_Champ.date),
          surAppui: () async {
            final n = _etat.maintenant;
            final choix = await demanderDate(context, initiale: _date, premiere: DateTime(n.year - 10), derniere: DateTime(n.year + 10));
            if (choix != null) _choisir(_Champ.date, () => _date = choix);
          },
        ),
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Somme',
          valeur: _montant == null ? 'Aucune' : fcfa(_montant!),
          montant: _montant != null,
          aide: _aide(_Champ.montant),
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Quelle somme\u00A0?', initial: _montant ?? 0, zeroPossible: true);
            if (v != null) _choisir(_Champ.montant, () => _montant = v == 0 ? null : v);
          },
        ),
        EtiquetteChamp(_lus.contains(_Champ.liens) ? 'Relié à (lu dans ta note)' : 'Relié à'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final l in _liens)
              if (nomDuLien(d, l) case final nom?)
                InputChip(
                  avatar: Icon(iconeDuLien(d, l), size: 18, color: p.texteDoux),
                  label: Text(nom),
                  onPressed: _n == null ? null : () => ouvrirLien(context, l),
                  deleteButtonTooltipMessage: 'Enlever ce lien',
                  onDeleted: () => _choisir(_Champ.liens, () => _liens = [for (final x in _liens) if (x != l) x]),
                ),
            ActionChip(
              avatar: Icon(Icons.add_link_rounded, size: 18, color: p.texteDoux),
              label: const Text('Relier'),
              onPressed: () async {
                final l = await choisirLien(context, sauf: _liens);
                if (l != null) _choisir(_Champ.liens, () => _liens = [..._liens, l]);
              },
            ),
          ],
        ),
        if (operation != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: OutlinedButton.icon(
              onPressed: () => ouvrirDetail(context, operation.id),
              icon: const Icon(Icons.receipt_long_rounded),
              label: Text('Noté le ${dateCourte(operation.date)}\u00A0: ${context.f(operation.montant)}'),
            ),
          ),
        if (attend) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () {
              final nav = Navigator.of(context);
              nav.pop();
              confirmerNote(nav.context, _n);
            },
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: Text(_n.genre == GenreNote.rentree ? 'J’ai reçu cet argent' : 'C’est payé'),
          ),
          TextButton(onPressed: () => _cocher(true), child: const Text('Finalement, ça ne se fera pas')),
        ],
        if (_n != null && _n.prevoit && _n.faite) TextButton(onPressed: () => _cocher(false), child: const Text('Remettre dans ce qui arrive')),
      ],
    );
  }
}

/// Tout ce à quoi une note peut se relier, rangé par famille.
Future<Lien?> choisirLien(BuildContext context, {List<Lien> sauf = const []}) {
  final d = PorteeEtat.lire(context).donnees;
  final fiches = [...d.fiches]..sort((a, b) => b.mois.compareTo(a.mois));
  final familles = <(String, List<Lien>)>[
    ('Calebasses', [for (final c in d.calebasses) if (!c.archivee) Lien(CibleLien.calebasse, c.id)]),
    ('Objectifs', [for (final o in d.objectifs) if (!o.clos) Lien(CibleLien.objectif, o.id)]),
    ('Dettes et prêts', [for (final x in d.dettes) if (!x.close) Lien(CibleLien.dette, x.id)]),
    ('Tontines', [for (final t in d.tontines) if (!t.close) Lien(CibleLien.tontine, t.id)]),
    ('Échéances', [for (final e in d.echeances) if (e.active) Lien(CibleLien.echeance, e.id)]),
    ('Fiches de paie', [for (final f in fiches.take(6)) Lien(CibleLien.fiche, f.id)]),
    ('Comptes', [for (final c in d.comptes) if (!c.archive) Lien(CibleLien.compte, c.id)]),
  ];
  return ouvrirFeuille<Lien>(context, (context) {
    final p = context.palette;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text('Relier à quoi\u00A0?', style: manrope(19, graisse: 760, couleur: p.texte))),
        for (final (nom, liens) in familles)
          if (liens.any((l) => !sauf.contains(l))) ...[
            Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 2), child: Text(nom, style: manrope(13, graisse: 700, couleur: p.texteDoux))),
            for (final l in liens)
              if (!sauf.contains(l))
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: Icon(iconeDuLien(d, l), color: p.sombre ? p.miel : p.mielProfond),
                  title: Text(nomDuLien(d, l) ?? '', style: manrope(15.5, graisse: 650, couleur: p.texte)),
                  onTap: () => Navigator.pop(context, l),
                ),
          ],
      ],
    );
  });
}

/// L'icône d'une chose liée : la sienne si elle en a une.
IconData iconeDuLien(Donnees d, Lien l) => switch (l.cible) {
      CibleLien.calebasse => iconeDe(d.calebasses.where((x) => x.id == l.id).firstOrNull?.icone ?? 'autre'),
      CibleLien.compte => iconeDe(d.comptes.where((x) => x.id == l.id).firstOrNull?.type.icone ?? 'autre'),
      CibleLien.objectif => iconeDe(d.objectifs.where((x) => x.id == l.id).firstOrNull?.icone ?? 'cauri'),
      CibleLien.operation => Icons.receipt_long_rounded,
      CibleLien.dette => Icons.handshake_rounded,
      CibleLien.tontine => Icons.groups_rounded,
      CibleLien.echeance => Icons.event_repeat_rounded,
      CibleLien.fiche => Icons.description_rounded,
    };
