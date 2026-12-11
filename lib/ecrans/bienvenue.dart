/// Le premier lancement, en quatre pas : l'idée, le salaire, le jour de paie, les calebasses.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../composants/calebasse_liquide.dart';
import '../composants/cauri.dart';
import '../composants/clavier.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/montant.dart';
import '../domaine/calculs.dart';
import '../domaine/depart.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'reglages.dart';
import 'sauvegarde.dart';

class Bienvenue extends StatefulWidget {
  const Bienvenue({super.key});

  @override
  State<Bienvenue> createState() => _BienvenueState();
}

class _BienvenueState extends State<Bienvenue> {
  final _pages = PageController();
  final _prenom = TextEditingController();
  int _page = 0;
  int _salaire = 0;
  int _jour = 28;
  TypeCompte _compte = TypeCompte.especes;

  /// Ce qui reste de la dernière paie, si l'on commence entre deux paies (null : l'estimation).
  int? _reste;
  final Set<String> _retenues = {for (final c in calebassesProposees) c.id};

  @override
  void dispose() {
    _pages.dispose();
    _prenom.dispose();
    super.dispose();
  }

  void _suivant() {
    FocusScope.of(context).unfocus();
    _pages.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  DateTime get _maintenant => PorteeEtat.lire(context).maintenant;
  DateTime get _dernierePaie => dernierePaie(_maintenant, _jour);
  bool get _entreDeuxPaies => jour(_maintenant) != _dernierePaie;

  /// Le salaire au prorata des jours qui restent avant la prochaine paie, arrondi à 500 F.
  int get _estimation {
    final prochaine = paieSuivante(_maintenant, _jour);
    final total = ecartJours(_dernierePaie, prochaine);
    final restants = ecartJours(_maintenant, prochaine);
    return total <= 0 ? _salaire : (_salaire * restants / total / 500).floor() * 500;
  }

  int get _resteDeDepart => _reste ?? _estimation;

  Future<void> _modifierReste() async {
    final v = await demanderMontant(context, titre: 'Ce qu’il te reste aujourd’hui', initial: _resteDeDepart, bouton: 'Garder ce montant');
    if (v != null) setState(() => _reste = v);
  }

  Future<void> _terminer() async {
    final retenues = calebassesProposees.where((c) => _retenues.contains(c.id)).toList();
    final montants = proposerRepartition(retenues, _salaire);
    await PorteeEtat.lire(context).configurer(
      salaire: _salaire,
      jourDePaie: _jour,
      prenom: _prenom.text,
      calebasses: [for (final c in retenues) c.copyWith(prevu: montants[c.id])],
      resteAujourdhui: _entreDeuxPaies ? _resteDeDepart : null,
      compte: _compte,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      // Le clavier du téléphone recouvre le pavé le temps de saisir le prénom, sans tout comprimer.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            if (_page > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Retour',
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => _pages.previousPage(duration: const Duration(milliseconds: 360), curve: Curves.easeOutCubic),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _page / 3,
                          minHeight: 6,
                          color: p.miel,
                          backgroundColor: p.filet,
                          semanticsLabel: 'Étape ${_page + 1} sur 4',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _page = i),
                children: [_accueil(context), _salaireRecu(context), _jourDePaie(context), _calebasses(context)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Un pas : le haut défile si le texte est grand, les boutons restent au pied de l'écran.
  Widget _pas({required List<Widget> haut, required List<Widget> bas, MainAxisAlignment alignement = MainAxisAlignment.start}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, contraintes) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0, contraintes.maxHeight - 24)),
                child: Column(mainAxisAlignment: alignement, crossAxisAlignment: CrossAxisAlignment.stretch, children: haut),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: bas),
        ),
      ],
    );
  }

  Widget _accueil(BuildContext context) {
    final p = context.palette;
    return _pas(
      alignement: MainAxisAlignment.center,
      haut: [
        Center(
          child: SizedBox(
            width: 230,
            height: 200,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                const CalebasseLiquide(niveau: 0.72, taille: 220),
                const Positioned(top: 6, left: 40, child: Cauri(taille: 30, angle: -0.5)),
                const Positioned(top: 26, right: 44, child: Cauri(taille: 24, angle: 0.6)),
                Positioned(top: 0, right: 92, child: Transform.rotate(angle: 0.2, child: const Cauri(taille: 18))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        Text(nomApp, textAlign: TextAlign.center, style: fraunces(52, graisse: 700, couleur: p.texte)),
        const SizedBox(height: 8),
        Text('Ton salaire, jusqu’au bout du mois.', textAlign: TextAlign.center, style: manrope(18, graisse: 650, couleur: p.texte)),
        const SizedBox(height: 22),
        for (final ligne in const [
          'Chaque matin, ce que tu peux dépenser pour tenir jusqu’à la paie.',
          'Ton salaire rangé dans des calebasses\u00A0: loyer, marché, famille, tontine…',
          'Tout reste sur ton téléphone. Pas de compte, pas de publicité.',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.check_circle_rounded, size: 18, color: p.miel)),
                const SizedBox(width: 10),
                Expanded(child: Text(ligne, style: manrope(15, couleur: p.texteDoux, hauteur: 1.4))),
              ],
            ),
          ),
      ],
      bas: [
        FilledButton(onPressed: _suivant, child: const Text('Commencer')),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(onPressed: () => PorteeEtat.lire(context).visiter(), child: const Text('Voir avec l’exemple d’Awa')),
            TextButton(onPressed: () => restaurer(context), child: const Text('J’ai une sauvegarde')),
          ],
        ),
      ],
    );
  }

  Widget _salaireRecu(BuildContext context) {
    final p = context.palette;
    return _pas(
      alignement: MainAxisAlignment.spaceBetween,
      haut: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Combien touches-tu chaque mois\u00A0?', style: manrope(26, graisse: 800, couleur: p.texte, espacement: -0.5)),
            const SizedBox(height: 6),
            Text('Ton salaire net, celui qui arrive vraiment.', style: manrope(15, couleur: p.texteDoux)),
            const SizedBox(height: 16),
            TextField(
              controller: _prenom,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(hintText: 'Ton prénom (facultatif)', prefixIcon: Icon(Icons.person_rounded)),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Center(child: Montant(_salaire, taille: 54, couleur: _salaire == 0 ? p.texteDoux : p.texte)),
        ),
      ],
      bas: [
        ClavierMontant(valeur: _salaire, surChangement: (v) => setState(() => _salaire = v)),
        const SizedBox(height: 14),
        FilledButton(onPressed: _salaire >= 1000 ? _suivant : null, child: const Text('Continuer')),
      ],
    );
  }

  Widget _jourDePaie(BuildContext context) {
    final p = context.palette;
    final prochaine = paieSuivante(_maintenant, _jour);
    return _pas(
      haut: [
        Text('Quel jour tombe ton salaire\u00A0?', style: manrope(26, graisse: 800, couleur: p.texte, espacement: -0.5)),
        const SizedBox(height: 6),
        Text('Prochaine paie\u00A0: ${dateLongue(prochaine)}.', style: manrope(15, couleur: p.texteDoux)),
        const SizedBox(height: 22),
        GrilleJours(
          choisi: _jour,
          surChoix: (j) => setState(() {
            _jour = j;
            _reste = null;
          }),
        ),
        const SizedBox(height: 6),
        const EtiquetteChamp('Où arrive-t-il\u00A0?'),
        ChoixPuces<TypeCompte>(
          valeurs: [for (final t in TypeCompte.values) if (t != TypeCompte.epargne) t],
          choisie: _compte,
          libelle: (t) => t.libelle,
          icone: (t) => t.icone,
          surChoix: (t) => setState(() => _compte = t),
        ),
        if (_entreDeuxPaies) ...[
          const SizedBox(height: 18),
          Carte(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            surAppui: _modifierReste,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ta dernière paie est tombée le ${dateCourte(_dernierePaie)}. Combien t’en reste-t-il aujourd’hui\u00A0?',
                  style: manrope(15, graisse: 650, couleur: p.texte, hauteur: 1.4),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Montant(_resteDeDepart, taille: 34)),
                    Icon(Icons.edit_rounded, color: p.texteDoux),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _reste == null
                      ? 'Estimé d’après les jours qui restent. Touche pour mettre le vrai montant\u00A0: ton premier mois part de là.'
                      : 'Ton premier mois part de ce montant\u00A0; ensuite, chaque paie remplit les calebasses.',
                  style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4),
                ),
              ],
            ),
          ),
        ],
      ],
      bas: [FilledButton(onPressed: _suivant, child: const Text('Continuer'))],
    );
  }

  Widget _calebasses(BuildContext context) {
    final p = context.palette;
    final retenues = calebassesProposees.where((c) => _retenues.contains(c.id)).toList();
    final montants = proposerRepartition(retenues, _salaire);
    final reparti = montants.values.fold(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tes calebasses', style: manrope(26, graisse: 800, couleur: p.texte, espacement: -0.5)),
                    const SizedBox(height: 6),
                    Text(
                      _entreDeuxPaies
                          ? 'Une proposition pour ${fcfa(_salaire)} par mois. Ce mois-ci, $nomApp part de ${fcfa(_resteDeDepart)}, '
                              'réparti de la même façon. Tu pourras tout changer.'
                          : 'Une proposition pour ${fcfa(_salaire)}. Tu pourras tout changer, et en ajouter.',
                      style: manrope(15, couleur: p.texteDoux, hauteur: 1.4),
                    ),
                  ],
                ),
              ),
              for (final c in calebassesProposees)
                CheckboxListTile(
                  value: _retenues.contains(c.id),
                  onChanged: (v) => setState(() => v == true ? _retenues.add(c.id) : _retenues.remove(c.id)),
                  secondary: PastilleIcone(c.icone, taille: 38),
                  title: Text(c.nom, style: manrope(15.5, graisse: 650, couleur: p.texte)),
                  subtitle: Text(
                    _retenues.contains(c.id) ? '${c.genre.libelle} · ${fcfa(montants[c.id] ?? 0)}' : c.genre.libelle,
                    style: manrope(12.5, couleur: p.texteDoux),
                  ),
                  controlAffinity: ListTileControlAffinity.trailing,
                  activeColor: p.bissapPlein,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
            ],
          ),
        ),
        Divider(height: 1, thickness: 1, color: p.filet),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Réparti\u00A0: ${fcfa(reparti)} · à placer plus tard\u00A0: ${fcfa(_salaire - reparti)}',
                textAlign: TextAlign.center,
                style: manrope(13, graisse: 600, couleur: p.texteDoux),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: retenues.isEmpty ? null : _terminer, child: const Text('C’est parti')),
            ],
          ),
        ),
      ],
    );
  }
}
