/// Les comptes : où se trouve l'argent, et de quoi remettre un solde d'accord avec la réalité.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../composants/montant.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/recherche.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'liens.dart';
import 'operations.dart';
import 'saisie.dart';

Future<void> ouvrirDetailCompte(BuildContext context, String id) => ouvrirFeuille<void>(context, (_) => _DetailCompte(id));

class EcranComptes extends StatelessWidget {
  const EcranComptes({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final patrimoine = Patrimoine(etat.donnees);
    final archives = [for (final c in etat.donnees.comptes) if (c.archive) c];
    return Scaffold(
      appBar: AppBar(title: const Text('Mes comptes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text('L’argent que tu as', style: manrope(13.5, graisse: 650, couleur: p.texteDoux)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(etat.livre.tresorerie, taille: 46)),
          if (etat.livre.epargne != 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('dont ${context.f(etat.livre.epargne)} d’épargne, hors de tes calebasses', style: manrope(14, couleur: p.texteDoux)),
            ),
          const SizedBox(height: 18),
          for (final c in etat.comptesActifs) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CarteCompte(c)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => ouvrirFeuille<void>(context, (_) => const _NouveauCompte()), icon: const Icon(Icons.add_rounded), label: const Text('Ajouter'))),
              if (etat.comptesActifs.length > 1) ...[
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(onPressed: () => ouvrirSaisie(context, type: TypeOperation.transfert), icon: const Icon(Icons.swap_horiz_rounded), label: const Text('Transférer'))),
              ],
            ],
          ),
          if (patrimoine.net != patrimoine.comptes) ...[
            const SizedBox(height: 26),
            Semantics(header: true, child: Text('Ce que tu possèdes, ce que tu dois', style: manrope(18, graisse: 750, couleur: p.texte))),
            const SizedBox(height: 10),
            Carte(
              child: Column(
                children: [
                  _ligne(context, 'Sur tes comptes', patrimoine.comptes),
                  if (patrimoine.onMeDoit > 0) _ligne(context, 'On te doit', patrimoine.onMeDoit),
                  if (patrimoine.tontines != 0) _ligne(context, patrimoine.tontines > 0 ? 'Dans tes tontines' : 'À cotiser encore', patrimoine.tontines),
                  if (patrimoine.jeDois > 0) _ligne(context, 'Tu dois', -patrimoine.jeDois),
                  Divider(height: 22, color: p.filet),
                  _ligne(context, 'Au total', patrimoine.net, fort: true),
                ],
              ),
            ),
          ],
          if (archives.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('Comptes rangés', style: manrope(14, graisse: 680, couleur: p.texteDoux)),
            for (final c in archives)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(iconeDe(c.type.icone), color: p.texteDoux),
                title: Text(c.nom, style: manrope(15, graisse: 620, couleur: p.texte)),
                trailing: TextButton(onPressed: () => agir(context, () => etat.archiverCompte(c.id, archive: false)), child: const Text('Ressortir')),
              ),
          ],
        ],
      ),
    );
  }

  static Widget _ligne(BuildContext context, String titre, int valeur, {bool fort = false}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: DeuxBouts(
        Text(titre, style: manrope(15, graisse: fort ? 750 : 560, couleur: p.texte)),
        Text(context.f(valeur), style: fraunces(fort ? 21 : 17, couleur: valeur < 0 ? p.piment : p.texte)),
      ),
    );
  }
}

class _CarteCompte extends StatelessWidget {
  const _CarteCompte(this.compte);
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final solde = etat.solde(compte.id);
    final montant = Text(context.f(solde), semanticsLabel: context.dit(solde), style: fraunces(20, couleur: solde < 0 ? p.piment : p.texte));
    return Carte(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      surAppui: () => ouvrirDetailCompte(context, compte.id),
      child: Row(
        children: [
          PastilleIcone(compte.type.icone),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(compte.nom, style: manrope(15.5, graisse: 700, couleur: p.texte)),
                if (compte.type.libelle != compte.nom) Text(compte.type.libelle, style: manrope(12.5, couleur: p.texteDoux)),
                if (context.grandTexte) Padding(padding: const EdgeInsets.only(top: 4), child: montant),
              ],
            ),
          ),
          if (!context.grandTexte) ...[const SizedBox(width: 10), montant],
        ],
      ),
    );
  }
}

class _DetailCompte extends StatelessWidget {
  const _DetailCompte(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final c = etat.compte(id)!;
    final dernieres = etat.donnees.operations.where((o) => o.compteId == id || o.versCompteId == id).take(6).toList();
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Center(child: PastilleIcone(c.type.icone, taille: 54)),
        const SizedBox(height: 8),
        Text(c.nom, textAlign: TextAlign.center, style: manrope(19, graisse: 760, couleur: p.texte)),
        const SizedBox(height: 6),
        Center(child: Montant(etat.solde(id), taille: 42, couleur: etat.solde(id) < 0 ? p.piment : null)),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              ActionChip(avatar: const Icon(Icons.fact_check_rounded, size: 18), label: const Text('Vérifier le solde'), onPressed: () => _verifier(context, etat, c)),
              ActionChip(
                avatar: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Renommer'),
                onPressed: () async {
                  final nom = await demanderTexte(context, titre: 'Nom du compte', initial: c.nom);
                  if (nom != null && nom.trim().isNotEmpty && context.mounted) await agir(context, () => etat.modifierCompte(c.copyWith(nom: nom.trim())));
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                label: const Text('Ranger'),
                onPressed: () async {
                  final nav = Navigator.of(context);
                  if (await agir(context, () => etat.archiverCompte(id))) nav.pop();
                },
              ),
            ],
          ),
        ),
        TitreSection(
          dernieres.isEmpty ? 'Rien encore sur ce compte' : 'Derniers mouvements',
          action: dernieres.isEmpty ? null : 'Tout voir',
          surAction: () => ouvrirOperations(context, Filtre(compteId: id), titre: c.nom),
        ),
        for (final o in dernieres) LigneOperation(operation: o, avecDate: true, surAppui: () => ouvrirDetail(context, o.id)),
        BlocLiens(Lien(CibleLien.compte, id)),
      ],
    );
  }

  /// Compare avec la réalité : l'écart devient une dépense oubliée ou une correction, jamais un solde changé en douce.
  Future<void> _verifier(BuildContext context, EtatApp etat, Compte c) async {
    final connu = etat.solde(c.id);
    final reel = await demanderMontant(context, titre: 'Combien y a-t-il vraiment\u00A0?', initial: connu < 0 ? 0 : connu, zeroPossible: true);
    if (reel == null || !context.mounted) return;
    final ecart = reel - connu;
    if (ecart == 0) return annoncer(context, 'Le compte est bon.');
    String? calebasse;
    if (ecart < 0 && !c.estEpargne) {
      final choix = await choisirDans<(String?, String, String)>(
        context,
        titre: 'Il manque ${fcfa(-ecart)}. Qu’est-ce que c’est\u00A0?',
        valeurs: [for (final x in etat.calebassesActives) if (x.genre != Genre.epargne) (x.id, x.nom, x.icone), (null, 'Je ne sais pas, corrige le solde', 'autre')],
        libelle: (v) => v.$2,
        icone: (v) => v.$3,
      );
      if (choix == null) return;
      calebasse = choix.$1;
    } else if (!await confirmer(context,
        titre: ecart > 0 ? 'Il y a ${fcfa(ecart)} de plus' : 'Il manque ${fcfa(-ecart)}', texte: '$nomApp note une correction, visible dans tes opérations.', oui: 'Corriger')) {
      return;
    }
    if (context.mounted) await agir(context, () => etat.rapprocher(c.id, reel, calebasseId: calebasse));
  }
}

class _NouveauCompte extends StatefulWidget {
  const _NouveauCompte();

  @override
  State<_NouveauCompte> createState() => _NouveauCompteState();
}

class _NouveauCompteState extends State<_NouveauCompte> {
  final _nom = TextEditingController();
  TypeCompte _type = TypeCompte.orangeMoney;
  int _solde = 0;

  /// D'où vient l'argent : d'un compte déjà suivi, ou de nulle part dans Arzèka.
  String? _depuis;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    return FeuilleFormulaire(
      titre: 'Ajouter un compte',
      sousTitre: 'Un endroit où tu gardes de l’argent.',
      bouton: 'Ajouter le compte',
      surValider: () async {
        final nav = Navigator.of(context);
        final nom = _nom.text.trim().isEmpty ? _type.libelle : _nom.text.trim();
        if (await agir(context, () => etat.ajouterCompte(nom: nom, type: _type, solde: _solde, depuis: _solde > 0 ? _depuis : null))) nav.pop();
      },
      children: [
        ChoixPuces<TypeCompte>(valeurs: TypeCompte.values, choisie: _type, libelle: (t) => t.libelle, icone: (t) => t.icone, surChoix: (t) => setState(() => _type = t)),
        const SizedBox(height: 12),
        TextField(controller: _nom, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: 'Nom (facultatif)', hintText: _type.libelle)),
        LigneChamp(
          icone: Icons.payments_rounded,
          titre: 'Ce qu’il y a dessus',
          valeur: fcfa(_solde),
          montant: true,
          surAppui: () async {
            final v = await demanderMontant(context, titre: 'Solde aujourd’hui', initial: _solde, zeroPossible: true);
            if (v != null) setState(() => _solde = v);
          },
        ),
        if (_solde > 0) ...[
          EtiquetteChamp('Ces ${fcfa(_solde)} étaient-ils déjà comptés dans $nomApp\u00A0?'),
          ChoixPuces<String?>(
            valeurs: [null, for (final c in etat.comptesActifs) c.id],
            choisie: _depuis,
            libelle: (id) => id == null ? 'Non, $nomApp ne les connaît pas' : 'Oui, dans ${etat.compte(id)!.nom}',
            surChoix: (id) => setState(() => _depuis = id),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _depuis != null
                  ? 'L’argent sortira de ${etat.compte(_depuis)!.nom}\u00A0: rien n’est compté deux fois.'
                  : _type == TypeCompte.epargne
                      ? 'L’épargne reste à part\u00A0: ton chiffre du jour ne change pas.'
                      : 'Cet argent attendra d’être réparti dans tes calebasses.',
              style: manrope(13, couleur: context.palette.texteDoux, hauteur: 1.4),
            ),
          ),
        ],
      ],
    );
  }
}
