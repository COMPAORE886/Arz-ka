/// Toutes les opérations : chercher, filtrer, corriger, recopier, se faire rembourser, effacer (avec « Annuler »).
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/montant.dart';
import '../composants/rebord.dart';
import '../domaine/calculs.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/recherche.dart';
import '../domaine/regles.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'coquille.dart';
import 'liens.dart';
import 'pieces.dart';
import 'rapports.dart';
import 'saisie.dart';

enum _Periode { cycle, trente, annee, tout }

/// Une liste d'opérations déjà filtrée, posée par-dessus la page en cours.
void ouvrirOperations(BuildContext context, Filtre filtre, {required String titre}) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => Scaffold(appBar: AppBar(title: Text(titre, maxLines: 1, overflow: TextOverflow.ellipsis)), body: EcranOperations(filtre: filtre))),
    );

class EcranOperations extends StatefulWidget {
  const EcranOperations({super.key, this.filtre, this.selecteur});

  final Filtre? filtre;

  /// Le choix entre « Dépenses », « Opérations » et « Bilan », quand la liste est dans son onglet.
  final Widget? selecteur;

  @override
  State<EcranOperations> createState() => _EcranOperationsState();
}

class _EcranOperationsState extends State<EcranOperations> {
  late Filtre _filtre = widget.filtre ?? const Filtre();
  late _Periode? _periode = widget.filtre == null ? _Periode.cycle : null;
  (Donnees, Filtre, List<Object>, int, int, int)? _resultat;

  Filtre _avecPeriode(Bilan bilan) => switch (_periode) {
        null => _filtre,
        _Periode.cycle => _filtre.copyWith(debut: () => jour(bilan.cycle.debut), fin: () => null),
        _Periode.trente => _filtre.copyWith(debut: () => plusJours(bilan.aujourdhui, -29), fin: () => null),
        _Periode.annee => _filtre.copyWith(debut: () => DateTime(bilan.aujourdhui.year), fin: () => null),
        _Periode.tout => _filtre.copyWith(debut: () => null, fin: () => null),
      };

  /// Les lignes affichées : un jour, puis ses opérations. Recalculées seulement si les données ou le filtre changent.
  (Donnees, Filtre, List<Object>, int, int, int) _chercher(Donnees d, Filtre f) {
    final r = _resultat;
    if (r != null && identical(r.$1, d) && r.$2 == f) return r;
    final trouvees = filtrer(d, f);
    final lignes = <Object>[];
    var depenses = 0, revenus = 0;
    _Jour? enCours;
    for (final o in trouvees) {
      final j = jour(o.date);
      if (enCours?.date != j) lignes.add(enCours = _Jour(j));
      final part = f.calebasseId != null && o.parts.isNotEmpty ? o.parts[f.calebasseId]! : depenseDe(o);
      enCours!.depense += part;
      depenses += part;
      revenus += revenuDe(o);
      lignes.add(o);
    }
    return _resultat = (d, f, lignes, trouvees.length, depenses, revenus);
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final bilan = etat.bilan;
    if (bilan == null) return const SizedBox.shrink();
    final filtre = _avecPeriode(bilan);
    final (_, _, lignes, nombre, depenses, revenus) = _chercher(etat.donnees, filtre);

    return CustomScrollView(
      slivers: [
        if (widget.selecteur != null)
          SliverToBoxAdapter(
            child: EnTeteBande(
              titre: 'Opérations',
              sousTitre: 'Tout ce qui a bougé',
              actions: [
                IconButton(
                  tooltip: 'Exporter cette liste',
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: nombre == 0 ? null : () => exporterOperations(context, [for (final l in lignes) if (l is Operation) l]),
                ),
              ],
            ),
          )
        else
          SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  tooltip: 'Exporter cette liste',
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: nombre == 0 ? null : () => exporterOperations(context, [for (final l in lignes) if (l is Operation) l]),
                ),
              ),
            ),
          ),
        if (widget.selecteur != null) SliverToBoxAdapter(child: widget.selecteur),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: TextField(
              onChanged: (v) => setState(() => _filtre = _filtre.copyWith(texte: v)),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Un mot, un montant, une #étiquette',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: Badge(
                  isLabelVisible: _filtre.nombre > 0,
                  label: Text('${_filtre.nombre}'),
                  backgroundColor: p.bissapPlein,
                  textColor: p.surBissap,
                  offset: const Offset(-8, 6),
                  child: IconButton(tooltip: 'Filtrer', icon: const Icon(Icons.filter_list_rounded), onPressed: _ouvrirFiltres),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChoixPuces<_Periode>(
              defile: true,
              marges: const EdgeInsets.symmetric(horizontal: 20),
              valeurs: _Periode.values,
              choisie: _periode,
              libelle: (x) => switch (x) {
                _Periode.cycle => bilan.cycle.depart ? 'Depuis le ${jourEtMois(bilan.cycle.debut)}' : 'Depuis la paie',
                _Periode.trente => '30 jours',
                _Periode.annee => '${bilan.aujourdhui.year}',
                _Periode.tout => 'Tout',
              },
              surChoix: (x) => setState(() => _periode = x),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: DeuxBouts(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dépensé', style: manrope(13, graisse: 650, couleur: p.texteDoux)),
                  const SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, child: Montant(depenses, taille: 34)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (revenus > 0) Text('Reçu ${context.f(revenus)}', style: manrope(13.5, graisse: 650, couleur: p.texte)),
                  Text('$nombre ${pluriel(nombre, 'opération')}', style: manrope(13, couleur: p.texteDoux)),
                ],
              ),
            ),
          ),
        ),
        if (nombre == 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Vide(
                filtre.texte.isEmpty && filtre.nombre == 0 ? 'Rien de noté sur cette période. Le bouton «\u00A0+\u00A0» note une dépense en deux gestes.' : 'Aucune opération ne correspond.',
                action: filtre.texte.isEmpty && filtre.nombre == 0 ? null : 'Enlever les filtres',
                surAction: () => setState(() => _filtre = const Filtre()),
              ),
            ),
          ),
        SliverList.builder(
          itemCount: lignes.length,
          itemBuilder: (context, i) => switch (lignes[i]) {
            final _Jour j => _EnteteJour(j, bilan.aujourdhui),
            final Operation o => _effacable(etat, o),
            _ => const SizedBox.shrink(),
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 130)),
      ],
    );
  }

  Widget _effacable(EtatApp etat, Operation o) {
    final p = context.palette;
    return Dismissible(
      key: ValueKey(o.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: p.piment.withValues(alpha: 0.14),
        child: Icon(Icons.delete_outline_rounded, color: p.piment),
      ),
      onDismissed: (_) => effacerAvecRetour(context, o),
      child: LigneOperation(operation: o, surAppui: () => ouvrirDetail(context, o.id)),
    );
  }

  Future<void> _ouvrirFiltres() async {
    final etat = PorteeEtat.lire(context);
    final f = await ouvrirFeuille<Filtre>(context, (_) => _FeuilleFiltres(_filtre, etat));
    if (f != null) setState(() => _filtre = f);
  }
}

class _Jour {
  _Jour(this.date);
  final DateTime date;
  int depense = 0;
}

class _EnteteJour extends StatelessWidget {
  const _EnteteJour(this.jour, this.aujourdhui);

  final _Jour jour;
  final DateTime aujourdhui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
      child: Row(
        children: [
          Expanded(child: Semantics(header: true, child: Text(jourFamilier(jour.date, aujourdhui), style: manrope(14, graisse: 750, couleur: p.texteDoux)))),
          if (jour.depense != 0) Text(context.f(jour.depense), style: fraunces(15, graisse: 560, couleur: p.texteDoux)),
        ],
      ),
    );
  }
}

class _FeuilleFiltres extends StatefulWidget {
  const _FeuilleFiltres(this.filtre, this.etat);
  final Filtre filtre;
  final EtatApp etat;

  @override
  State<_FeuilleFiltres> createState() => _FeuilleFiltresState();
}

class _FeuilleFiltresState extends State<_FeuilleFiltres> {
  late Filtre _f = widget.filtre;

  @override
  Widget build(BuildContext context) {
    final comptes = widget.etat.donnees.comptes;
    return FeuilleFormulaire(
      titre: 'Filtrer',
      bouton: 'Voir les opérations',
      surValider: () => Navigator.pop(context, _f),
      retirer: _f.nombre == 0 ? null : 'Enlever les filtres',
      surRetirer: () => Navigator.pop(context, Filtre(texte: _f.texte)),
      children: [
        const EtiquetteChamp('Type'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in TypeOperation.values)
              FilterChip(
                label: Text(t.libelle),
                selected: _f.types.contains(t),
                labelStyle: manrope(14, graisse: 650, couleur: _f.types.contains(t) ? context.palette.surBissap : context.palette.texte),
                onSelected: (oui) => setState(() => _f = _f.copyWith(types: oui ? {..._f.types, t} : ({..._f.types}..remove(t)))),
              ),
          ],
        ),
        const EtiquetteChamp('Calebasse'),
        ChoixPuces<Calebasse>(
          valeurs: widget.etat.donnees.calebasses,
          choisie: widget.etat.calebasse(_f.calebasseId),
          libelle: (c) => c.nom,
          icone: (c) => c.icone,
          surChoix: (c) => setState(() => _f = _f.copyWith(calebasseId: () => _f.calebasseId == c.id ? null : c.id)),
        ),
        if ([for (final x in widget.etat.donnees.sousPoints) if (x.calebasseId == _f.calebasseId) x] case final points when points.isNotEmpty) ...[
          const EtiquetteChamp('Sous-point'),
          ChoixPuces<SousPoint>(
            valeurs: points,
            choisie: widget.etat.livre.sousPoints[_f.sousPointId],
            libelle: (x) => x.nom,
            surChoix: (x) => setState(() => _f = _f.copyWith(sousPointId: () => _f.sousPointId == x.id ? null : x.id)),
          ),
        ],
        if (comptes.length > 1) ...[
          const EtiquetteChamp('Compte'),
          ChoixPuces<Compte>(
            valeurs: comptes,
            choisie: widget.etat.compte(_f.compteId),
            libelle: (c) => c.nom,
            icone: (c) => c.type.icone,
            surChoix: (c) => setState(() => _f = _f.copyWith(compteId: () => _f.compteId == c.id ? null : c.id)),
          ),
        ],
      ],
    );
  }
}

Future<void> effacerAvecRetour(BuildContext context, Operation o) async {
  final etat = PorteeEtat.lire(context);
  late Corbeille corbeille;
  if (!await agir(context, () async => corbeille = await etat.supprimerOperation(o.id)) || !context.mounted) return;
  final liees = corbeille.operations.length - 1;
  annoncer(
    context,
    '${context.masque ? 'Opération effacée' : 'Effacé\u00A0: ${fcfa(o.montant)}'}${liees > 0 ? ', avec $liees ${pluriel(liees, 'remboursement')}' : ''}',
    action: 'Annuler',
    surAction: () => etat.restaurer(corbeille),
  );
}

Future<void> ouvrirDetail(BuildContext context, String id) => ouvrirFeuille<void>(context, (_) => _Detail(id));

class _Detail extends StatelessWidget {
  const _Detail(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final o = etat.donnees.operations.where((x) => x.id == id).firstOrNull;
    if (o == null) return const SizedBox(height: 120);
    final vue = VueOperation(o, etat.livre);
    final rembourse = etat.livre.rembourseParOperation[id] ?? 0;
    final origine = etat.donnees.operations.where((x) => x.id == o.origineId).firstOrNull;
    final pieces = [for (final x in etat.donnees.pieces) if (x.operationId == id) x];
    final fiche = etat.donnees.fiches.where((f) => f.id == o.ficheId).firstOrNull;
    Widget ligne(String titre, String valeur) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 112, child: Text(titre, style: manrope(14, couleur: p.texteDoux))),
              Expanded(child: Text(valeur, textAlign: TextAlign.end, style: manrope(14.5, graisse: 650, couleur: p.texte))),
            ],
          ),
        );
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: p.miel.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
            child: Icon(vue.icone, size: 28, color: p.sombre ? p.miel : p.mielProfond),
          ),
        ),
        const SizedBox(height: 10),
        Text(vue.titre, textAlign: TextAlign.center, style: manrope(17, graisse: 720, couleur: p.texte)),
        const SizedBox(height: 8),
        Center(child: FittedBox(child: Montant(o.montant * (vue.sens < 0 ? -1 : 1), taille: 44, signe: vue.sens > 0, couleur: vue.sens > 0 ? p.nere : p.texte))),
        const SizedBox(height: 12),
        const Frise(),
        const SizedBox(height: 8),
        ligne('Type', o.type.libelle),
        ligne('Date', '${majuscule(dateLongue(o.date))}${o.date.year == etat.maintenant.year ? '' : ' ${o.date.year}'}, ${heure(o.date)}'),
        if (o.type == TypeOperation.transfert) ...[
          ligne('Du compte', vue.compte),
          ligne('Vers', etat.compte(o.versCompteId)?.nom ?? ''),
          if (o.frais > 0) ligne('Frais', context.f(o.frais)),
        ] else
          ligne('Compte', vue.compte),
        if (o.calebasseId != null) ligne('Calebasse', etat.calebasse(o.calebasseId)?.nom ?? ''),
        if (etat.livre.sousPoints[o.sousPointId] case final point?) ligne('Sous-point', point.nom),
        for (final e in o.parts.entries) ligne(etat.calebasse(e.key)?.nom ?? '', context.f(e.value)),
        if (o.interets > 0) ligne('Dont intérêts', context.f(o.interets)),
        if (fiche != null) ligne('Fiche de paie', '${majuscule(moisEtAnnee(fiche.mois))}, ${fiche.employeur}'),
        if (origine != null) ligne('Rembourse', VueOperation(origine, etat.livre).titre),
        if (rembourse > 0) ligne('Déjà remboursé', context.f(rembourse)),
        if (pieces.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: RangeePieces(pieces)),
        BlocLiens(Lien(CibleLien.operation, id), marge: 0),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            _action(context, Icons.edit_rounded, 'Modifier', () {
              Navigator.pop(context);
              ouvrirSaisie(context, modele: o);
            }),
            if (const {TypeOperation.depense, TypeOperation.revenu, TypeOperation.transfert}.contains(o.type))
              _action(context, Icons.copy_rounded, 'Recopier', () {
                Navigator.pop(context);
                ouvrirSaisie(context, modele: o, copie: true);
              }),
            if (o.estDepense && rembourse < o.montant)
              _action(context, Icons.undo_rounded, 'On m’a remboursé', () => _rembourser(context, etat, o, o.montant - rembourse)),
            _action(context, Icons.attach_file_rounded, 'Joindre', () => agir(context, () async {
                  final f = await choisirPiece(context);
                  if (f != null) await etat.joindre(f, operationId: id);
                })),
            if (CoquilleState.enVue != null)
              _action(context, Icons.calendar_today_rounded, 'Voir ce jour', () => CoquilleState.rejoindre(context, Onglet.calendrier, jour: jour(o.date))),
            _action(context, Icons.delete_outline_rounded, 'Effacer', () {
              final parent = Navigator.of(context);
              parent.pop();
              effacerAvecRetour(parent.context, o);
            }),
          ],
        ),
      ],
    );
  }

  Widget _action(BuildContext context, IconData icone, String texte, VoidCallback surAppui) =>
      ActionChip(avatar: Icon(icone, size: 18, color: context.palette.texteDoux), label: Text(texte), onPressed: surAppui);

  Future<void> _rembourser(BuildContext context, EtatApp etat, Operation o, int maximum) async {
    // Une dépense partagée se rembourse dans une de ses calebasses.
    final calebasse = o.parts.isEmpty
        ? o.calebasseId
        : (await choisirDans<Calebasse>(context,
                titre: 'Pour quelle part\u00A0?', valeurs: [for (final id in o.parts.keys) etat.calebasse(id)!], libelle: (c) => c.nom, icone: (c) => c.icone))
            ?.id;
    if (!context.mounted || (o.parts.isNotEmpty && calebasse == null)) return;
    final montant = await demanderMontant(context, titre: 'Combien t’a-t-on rendu\u00A0?', initial: maximum, maximum: maximum, bouton: 'Noter le remboursement');
    if (montant == null || !context.mounted) return;
    await agir(
      context,
      () => etat.enregistrerOperation(Operation(
        id: etat.nouvelIdentifiant('o'),
        type: TypeOperation.remboursement,
        montant: montant,
        date: etat.maintenant,
        compteId: etat.compte(o.compteId)?.archive == false ? o.compteId : etat.compteHabituel,
        calebasseId: calebasse,
        sousPointId: o.sousPointId,
        origineId: o.id,
        note: o.note.isEmpty ? '' : 'Remboursé\u00A0: ${o.note}',
      )),
    );
  }
}
