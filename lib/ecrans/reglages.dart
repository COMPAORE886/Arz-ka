/// Les réglages : le salaire, l'accueil, l'apparence, la sécurité, et ce qu'on fait de ses données.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../theme/theme.dart';
import 'calendrier.dart';
import 'comptes.dart';
import 'paie.dart';
import 'import.dart';
import 'rapports.dart';
import 'sauvegarde.dart';
import 'securite.dart';

const versionApp = '1.3.2';

class EcranReglages extends StatelessWidget {
  const EcranReglages({super.key});

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final verrou = Services.de(context).verrou;
    final r = etat.reglages;
    final p = context.palette;
    if (r == null) return const Scaffold();
    void pousser(Widget ecran) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));
    Future<void> changer(Reglages n) => agir(context, () => etat.modifierReglages(n));
    final sauvegarde = r.derniereSauvegarde;

    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          const TitreSection('Ton salaire'),
          _Ligne(Icons.person_rounded, 'Prénom', r.prenom.isEmpty ? 'Non renseigné' : r.prenom, () async {
            final prenom = await demanderTexte(context, titre: 'Ton prénom', initial: r.prenom);
            if (prenom != null) await changer(r.copyWith(prenom: prenom.trim()));
          }),
          _Ligne(Icons.payments_rounded, 'Salaire net habituel', etat.masque ? 'Caché' : fcfa(r.salaireHabituel), () async {
            final v = await demanderMontant(context, titre: 'Ton salaire net habituel', initial: r.salaireHabituel);
            if (v != null) await changer(r.copyWith(salaireHabituel: v));
          }),
          _Ligne(Icons.event_rounded, 'Jour de paie', 'Le ${r.jourDePaie} du mois', () async {
            final j = await choisirJourDePaie(context, r.jourDePaie);
            if (j != null) await changer(r.copyWith(jourDePaie: j));
          }),
          _Ligne(Icons.work_history_rounded, 'Jours travaillés', semaineEnMots(r.joursDeTravail), () => choisirJoursDeTravail(context)),
          _Ligne(Icons.savings_rounded, 'Déclarer une paie', 'Le salaire est tombé', () => ouvrirPaie(context)),
          _Ligne(Icons.account_balance_wallet_rounded, 'Mes comptes', etat.comptesActifs.map((c) => c.nom).join(', '), () => pousser(const EcranComptes())),
          const TitreSection('Affichage'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ChoixPuces<ChoixTheme>(valeurs: ChoixTheme.values, choisie: r.theme, libelle: (t) => t.libelle, surChoix: (t) => changer(r.copyWith(theme: t))),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
            secondary: Icon(Icons.visibility_off_rounded, color: p.texteDoux),
            value: r.discret,
            onChanged: (v) => changer(r.copyWith(discret: v)),
            title: Text('Mode discret', style: manrope(15.5, graisse: 650, couleur: p.texte)),
            subtitle: Text('Cache les montants tant que tu ne touches pas l’œil, en haut de «\u00A0Mon mois\u00A0».', style: manrope(13, couleur: p.texteDoux)),
          ),
          _Ligne(Icons.dashboard_customize_rounded, 'Ranger «\u00A0Mon mois\u00A0»', 'Choisir et ordonner ce qui s’affiche', () => pousser(const _RangerAccueil())),
          const TitreSection('Tes données'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: const Bandeau(icone: Icons.wifi_off_rounded, texte: 'Tout reste sur ce téléphone, chiffré. Pas de compte, pas de serveur, pas de publicité.'),
          ),
          ListenableBuilder(
            listenable: verrou,
            builder: (context, _) => _Ligne(
              Icons.lock_rounded,
              'Sécurité',
              !verrou.actif ? 'Aucun code demandé' : verrou.parBiometrie ? 'Code, empreinte ou visage' : 'Code demandé à l’ouverture',
              () => ouvrirSecurite(context),
            ),
          ),
          _Ligne(
            Icons.shield_moon_rounded,
            'Sauvegarde',
            [
              sauvegarde == null ? 'Jamais faite' : 'La dernière\u00A0: ${jourFamilier(sauvegarde, etat.maintenant).toLowerCase()}',
              if (Services.de(context).copie?.reglage case final c?) 'copie chiffrée dans ${c.document.lieu}',
            ].join(', '),
            () => ouvrirSauvegarde(context),
          ),
          _Ligne(Icons.phonelink_setup_rounded, 'Changer de téléphone', 'Emporter tout dans un fichier chiffré', () => ouvrirChangerDeTelephone(context)),
          _Ligne(Icons.ios_share_rounded, 'Rapports et exports', 'PDF, Excel, CSV', () => ouvrirRapports(context)),
          if (!etat.enVisite) ...[
            _Ligne(Icons.upload_file_rounded, 'Importer un relevé', 'Un fichier CSV de ta banque ou d’un tableur', () => ouvrirImport(context)),
            _Ligne(Icons.auto_stories_rounded, 'Visiter l’exemple d’Awa', 'Tes données ne bougent pas', () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              etat.visiter();
            }),
            _Ligne(Icons.delete_forever_rounded, 'Tout effacer', 'Recommencer depuis le début', () => _toutEffacer(context), danger: true),
          ],
          const TitreSection('À propos'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '$nomApp $versionApp. Ton salaire, jusqu’au bout du mois.\n\n'
              '$nomApp t’aide à compter. Elle ne calcule pas ton impôt et ne remplace pas ton bulletin de paie.\n\n'
              'Motifs inspirés des calebasses pyrogravées, du cauri et du Faso Dan Fani.\n\n'
              '$nomApp n’est liée ni à la plateforme de paiement Faso Arzeka, ni à l’État burkinabè.',
              style: manrope(13.5, couleur: p.texteDoux, hauteur: 1.5),
            ),
          ),
          _Ligne(
            Icons.favorite_rounded,
            'Licences et crédits',
            'Les polices, les effets et les outils utilisés',
            () => showLicensePage(context: context, applicationName: nomApp, applicationVersion: versionApp),
          ),
        ],
      ),
    );
  }

  Future<void> _toutEffacer(BuildContext context) async {
    final etat = PorteeEtat.lire(context);
    final verrou = Services.de(context).verrou;
    final nav = Navigator.of(context);
    final oui = await confirmer(
      context,
      titre: 'Tout effacer\u00A0?',
      texte: 'Tes ${etat.donnees.operations.length} opérations, tes calebasses, tes fiches et tes reçus seront effacés de ce téléphone. '
          'Sans sauvegarde, on ne peut pas revenir en arrière.',
      oui: 'Tout effacer',
      danger: true,
    );
    if (!oui || !context.mounted) return;
    if (!await demanderCode(context, 'Ton code, pour tout effacer')) return;
    nav.popUntil((r) => r.isFirst);
    await etat.toutEffacer();
    await verrou.retirer();
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne(this.icone, this.titre, this.valeur, this.surAppui, {this.danger = false});

  final IconData icone;
  final String titre;
  final String valeur;
  final VoidCallback surAppui;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(icone, color: danger ? p.piment : p.texteDoux),
      title: Text(titre, style: manrope(15.5, graisse: 650, couleur: danger ? p.piment : p.texte)),
      subtitle: Text(valeur, style: manrope(13, couleur: p.texteDoux), maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Icon(Icons.chevron_right_rounded, color: p.texteDoux),
      onTap: surAppui,
    );
  }
}

/// Les blocs de « Mon mois », à cocher et à glisser. Le chiffre du jour reste toujours en tête.
class _RangerAccueil extends StatelessWidget {
  const _RangerAccueil();

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final visibles = etat.reglages!.modules;
    final tous = [...visibles, for (final m in ModuleAccueil.values) if (!visibles.contains(m)) m];
    void garder(List<ModuleAccueil> modules) => agir(context, () => etat.modifierReglages(etat.reglages!.copyWith(modules: modules)));
    return Scaffold(
      appBar: AppBar(title: const Text('Ranger «\u00A0Mon mois\u00A0»')),
      body: ReorderableListView(
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.only(bottom: 40),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text('Le chiffre du jour reste toujours en haut. Le reste se range comme tu veux.', style: manrope(14, couleur: p.texteDoux, hauteur: 1.4)),
        ),
        onReorderItem: (de, vers) {
          final ordre = [...tous];
          ordre.insert(vers, ordre.removeAt(de));
          garder([for (final m in ordre) if (visibles.contains(m)) m]);
        },
        children: [
          for (final (i, m) in tous.indexed)
            CheckboxListTile(
              key: ValueKey(m),
              contentPadding: const EdgeInsets.fromLTRB(12, 2, 20, 2),
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: p.bissapPlein,
              value: visibles.contains(m),
              onChanged: (v) => garder(v! ? [...visibles, m] : [for (final x in visibles) if (x != m) x]),
              title: Text(m.libelle, style: manrope(15.5, graisse: 650, couleur: p.texte)),
              secondary: ReorderableDragStartListener(
                index: i,
                child: SizedBox.square(dimension: 48, child: Icon(Icons.drag_handle_rounded, color: p.texteDoux, semanticLabel: 'Déplacer ${m.libelle}')),
              ),
            ),
        ],
      ),
    );
  }
}

/// Une grille des jours du mois pour choisir le jour de paie.
Future<int?> choisirJourDePaie(BuildContext context, int actuel) => ouvrirFeuille<int>(
      context,
      (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: GrilleJours(choisi: actuel, surChoix: (j) => Navigator.pop(context, j)),
      ),
    );

class GrilleJours extends StatelessWidget {
  const GrilleJours({super.key, required this.choisi, required this.surChoix});

  final int choisi;
  final ValueChanged<int> surChoix;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var j = 1; j <= 31; j++)
              Semantics(
                selected: j == choisi,
                button: true,
                label: 'Le $j',
                child: Material(
                  color: j == choisi ? p.bissapPlein : p.surfaceRelevee,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      surChoix(j);
                    },
                    child: ExcludeSemantics(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('$j', style: fraunces(18, graisse: 580, couleur: j == choisi ? p.surBissap : p.texte)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Si le mois est plus court, ce sera son dernier jour.', textAlign: TextAlign.center, style: manrope(12.5, couleur: p.texteDoux)),
      ],
    );
  }
}
