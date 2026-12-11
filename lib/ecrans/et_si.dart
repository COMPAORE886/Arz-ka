/// « Et si… » : essayer une décision sur les mois à venir, sans toucher aux vraies données.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/graphiques.dart';
import '../composants/montant.dart';
import '../domaine/analyses.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';

void ouvrirEtSi(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranEtSi()));

/// Des situations de départ. Les chiffres se changent ensuite.
const _idees = [
  Scenario(id: '', nom: 'Un loyer plus cher', chargeEnPlus: 15000),
  Scenario(id: '', nom: 'Une moto payée d’un coup', achat: 450000, achatMois: 3),
  Scenario(id: '', nom: 'Une augmentation', salaire: 1000),
  Scenario(id: '', nom: 'Un enfant à charge', chargeEnPlus: 20000),
  Scenario(id: '', nom: 'Tout coûte plus cher', inflation: 800),
  Scenario(id: '', nom: 'Le salaire s’arrête', mois: 6, salaire: -10000),
];

class EcranEtSi extends StatelessWidget {
  const EcranEtSi({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    void essayer(Scenario s) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _Essai(s)));
    final gardes = etat.donnees.scenarios;
    return Scaffold(
      appBar: AppBar(title: const Text('Et si…')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('Essaie une décision avant de la prendre. Rien de ce que tu fais ici ne change tes vrais comptes.', style: manrope(15, couleur: p.texteDoux, hauteur: 1.45)),
          ),
          if (gardes.isNotEmpty) ...[
            const TitreSection('Tes essais'),
            for (final s in gardes)
              _Ligne(s.nom, () {
                final x = projeter(etat.donnees, s, etat.maintenant);
                return 'Dans ${s.mois} mois\u00A0: ${context.f(x.arrivee)}${x.premierMoisSousZero == null ? '' : ', sous zéro en ${moisEtAnnee(x.premierMoisSousZero!)}'}';
              }(), () => essayer(s)),
          ],
          const TitreSection('Par où commencer\u00A0?'),
          for (final s in _idees) _Ligne(s.nom, _resume(s), () => essayer(s)),
          _Ligne('Autre chose', 'Pars de zéro', () => essayer(const Scenario(id: '', nom: ''))),
        ],
      ),
    );
  }
}

String _resume(Scenario s) => [
      if (s.salaire != 0) s.salaire == -10000 ? 'salaire perdu' : 'revenus ${pourcentSigne(s.salaire)}',
      if (s.depenses != 0) 'dépenses ${pourcentSigne(s.depenses)}',
      if (s.inflation != 0) 'prix ${pourcentSigne(s.inflation)} par an',
      if (s.chargeEnPlus != 0) '${fcfa(s.chargeEnPlus)} de plus par mois',
      if (s.achat != 0) '${fcfa(s.achat)} dans ${s.achatMois} mois',
      'sur ${s.mois} mois',
    ].join(', ');

class _Ligne extends StatelessWidget {
  const _Ligne(this.titre, this.detail, this.surAppui);
  final String titre;
  final String detail;
  final VoidCallback surAppui;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 1),
      title: Text(titre, style: manrope(15.5, graisse: 660, couleur: p.texte)),
      subtitle: Text(detail, style: manrope(13, couleur: p.texteDoux)),
      trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
      onTap: surAppui,
    );
  }
}

class _Essai extends StatefulWidget {
  const _Essai(this.depart);
  final Scenario depart;

  @override
  State<_Essai> createState() => _EssaiState();
}

class _EssaiState extends State<_Essai> {
  late Scenario _s = widget.depart;
  int? _point;

  void _changer(Scenario s) => setState(() {
        _s = s;
        _point = null;
      });

  Future<void> _garder() async {
    final etat = PorteeBoucle.lire(context);
    final nom = await demanderTexte(context, titre: 'Nom de cet essai', initial: _s.nom, indice: 'Un loyer plus cher…');
    if (nom == null || nom.trim().isEmpty || !mounted) return;
    final s = Scenario(
      id: _s.id.isEmpty ? etat.nouvelIdentifiant('s') : _s.id,
      nom: nom.trim(),
      mois: _s.mois,
      salaire: _s.salaire,
      depenses: _s.depenses,
      inflation: _s.inflation,
      chargeEnPlus: _s.chargeEnPlus,
      achat: _s.achat,
      achatMois: _s.achatMois,
    );
    if (await agir(context, () => etat.enregistrerScenario(s)) && mounted) {
      _changer(s);
      annoncer(context, 'Essai gardé');
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final x = projeter(etat.donnees, _s, etat.maintenant);
    final sans = projeter(etat.donnees, Scenario(id: '', nom: '', mois: _s.mois), etat.maintenant);
    final ecart = x.arrivee - sans.arrivee;
    final sousZero = x.premierMoisSousZero;
    final points = [PointArgent(DateTime(etat.maintenant.year, etat.maintenant.month), x.depart), for (final m in x.mois) PointArgent(m.mois, m.tresorerie, prevu: true)];
    final choisi = _point == null || _point == 0 || _point! > x.mois.length ? null : x.mois[_point! - 1];
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.nom.isEmpty ? 'Et si…' : _s.nom),
        actions: [
          if (_s.id.isNotEmpty)
            IconButton(
              tooltip: 'Supprimer cet essai',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final nav = Navigator.of(context);
                if (await agir(context, () => etat.supprimerScenario(_s.id))) nav.pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text('Dans ${_s.mois} mois, tu aurais', style: manrope(14, graisse: 650, couleur: p.texteDoux)),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Montant(x.arrivee, taille: 46, couleur: x.arrivee < 0 ? p.piment : p.texte)),
          const SizedBox(height: 4),
          Text(
            [
              if (ecart != 0) '${context.fSigne(ecart)} par rapport à «\u00A0rien ne change\u00A0».' else 'Si rien ne change.',
              if (sousZero != null) 'Tu passerais sous zéro en ${moisEtAnnee(sousZero)}.',
            ].join(' '),
            style: manrope(14.5, graisse: 620, couleur: sousZero != null ? p.piment : p.texteDoux, hauteur: 1.4),
          ),
          const SizedBox(height: 14),
          Carte(
            padding: const EdgeInsets.fromLTRB(10, 14, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LigneArgent(points, choisi: _point, surChoix: (i) => setState(() => _point = i), titre: 'Argent prévu'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Text(
                    choisi == null
                        ? 'En pointillés\u00A0: une estimation. ${x.base}'
                        : '${majuscule(moisEtAnnee(choisi.mois))}\u00A0: ${context.f(choisi.entrees)} entrent, ${context.f(choisi.sorties)} sortent, il resterait ${context.f(choisi.tresorerie)}.',
                    style: manrope(13, couleur: choisi == null ? p.texteDoux : p.texte, hauteur: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const EtiquetteChamp('Sur combien de temps\u00A0?'),
          ChoixPuces<int>(valeurs: const [6, 12, 24, 36], choisie: _s.mois, libelle: (m) => m < 12 ? '$m mois' : '${m ~/ 12} ${pluriel(m ~/ 12, 'an')}', surChoix: (m) => _changer(_s.copyWith(mois: m, achatMois: _s.achatMois > m ? m : null))),
          _Curseur('Tes revenus', _s.salaire, -10000, 5000, 500, _s.salaire == -10000 ? 'Plus rien' : _s.salaire == 0 ? 'Comme avant' : pourcentSigne(_s.salaire), (v) => _changer(_s.copyWith(salaire: v))),
          _Curseur('Tes dépenses', _s.depenses, -5000, 5000, 500, _s.depenses == 0 ? 'Comme avant' : pourcentSigne(_s.depenses), (v) => _changer(_s.copyWith(depenses: v))),
          _Curseur('Hausse des prix, par an', _s.inflation, 0, 2000, 100, _s.inflation == 0 ? 'Aucune' : pourcentSigne(_s.inflation), (v) => _changer(_s.copyWith(inflation: v))),
          LigneChamp(
            icone: Icons.event_repeat_rounded,
            titre: 'Une charge de plus par mois',
            valeur: _s.chargeEnPlus == 0 ? 'Aucune' : fcfa(_s.chargeEnPlus),
            surAppui: () async {
              final v = await demanderMontant(context, titre: 'En plus, chaque mois', initial: _s.chargeEnPlus, zeroPossible: true);
              if (v != null) _changer(_s.copyWith(chargeEnPlus: v));
            },
          ),
          LigneChamp(
            icone: Icons.shopping_bag_rounded,
            titre: 'Un gros achat',
            valeur: _s.achat == 0 ? 'Aucun' : fcfa(_s.achat),
            surAppui: () async {
              final v = await demanderMontant(context, titre: 'Payé d’un coup', initial: _s.achat, zeroPossible: true);
              if (v != null) _changer(_s.copyWith(achat: v));
            },
          ),
          if (_s.achat > 0)
            _Curseur('Quand\u00A0?', _s.achatMois, 1, _s.mois, 1, 'Dans ${_s.achatMois} mois', (v) => _changer(_s.copyWith(achatMois: v))),
          const SizedBox(height: 18),
          OutlinedButton.icon(onPressed: _garder, icon: const Icon(Icons.bookmark_add_outlined), label: Text(_s.id.isEmpty ? 'Garder cet essai' : 'Enregistrer les changements')),
          const SizedBox(height: 12),
          Text('Ce calcul prolonge ton passé\u00A0; il ne sait rien des surprises. Les remboursements de tes dettes suivent leur échéancier.', style: manrope(12.5, couleur: p.texteDoux, hauteur: 1.4)),
        ],
      ),
    );
  }
}

class _Curseur extends StatelessWidget {
  const _Curseur(this.titre, this.valeur, this.min, this.max, this.pas, this.lu, this.surChangement);
  final String titre;
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final String lu;
  final ValueChanged<int> surChangement;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeuxBouts(
            Text(titre, style: manrope(14.5, graisse: 640, couleur: p.texte)),
            Text(lu, style: manrope(14.5, graisse: 720, couleur: p.texte)),
          ),
          Slider(
            value: valeur.clamp(min, max).toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: (max - min) ~/ pas,
            label: lu,
            semanticFormatterCallback: (_) => '$titre\u00A0: $lu',
            onChanged: (v) => surChangement((v / pas).round() * pas),
          ),
        ],
      ),
    );
  }
}
