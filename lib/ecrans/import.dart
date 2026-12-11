/// Faire entrer un relevé CSV : on choisit le compte, on regarde ligne par ligne, puis on ajoute tout d'un coup.
library;

import 'package:material_ui/material_ui.dart';

import '../composants/argent.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/releve.dart';
import '../donnees/fichiers.dart';
import '../etat/boucle_etat.dart';
import '../theme/theme.dart';

void ouvrirImport(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranImport()));

class EcranImport extends StatefulWidget {
  const EcranImport({super.key});

  @override
  State<EcranImport> createState() => _EcranImportState();
}

class _EcranImportState extends State<EcranImport> {
  String? _compteId;
  String _fichier = '';
  Releve? _releve;
  List<EtatLigne> _etats = const [];
  final Set<int> _choisies = {};

  Future<void> _choisirFichier() async {
    final FichierJoint? f;
    try {
      f = await Services.de(context).fichiers.choisir(extensions: const ['csv', 'txt']);
      if (f == null || !mounted) return;
      if (f.octets.length > tailleMaxPiece) throw const Refus('Ce fichier est trop lourd pour un relevé.');
      _releve = lireReleve(f.octets);
      _fichier = f.nom;
    } on Refus catch (e) {
      if (mounted) await dire(context, e.message, titre: 'Fichier refusé');
      return;
    } on Exception {
      if (mounted) await dire(context, 'Ce fichier ne s’ouvre pas.', titre: 'Fichier refusé');
      return;
    }
    _comparer();
  }

  /// Seules les lignes nouvelles sont cochées d'avance.
  void _comparer() {
    final etat = PorteeBoucle.lire(context);
    final compte = etat.livre.comptes[_compteId ?? etat.compteHabituel]!;
    setState(() {
      _etats = _releve == null ? const [] : comparerReleve(_releve!.lignes, etat.donnees, compte, etat.maintenant);
      _choisies
        ..clear()
        ..addAll([for (final (i, e) in _etats.indexed) if (e == EtatLigne.nouvelle) i]);
    });
  }

  Future<void> _ajouter(String compteId) async {
    final etat = PorteeBoucle.lire(context);
    final lignes = [for (final i in _choisies) _releve!.lignes[i]];
    var ids = <String>{};
    if (!await agir(context, () async => ids = await etat.importerReleve(compteId, lignes)) || !mounted) return;
    Navigator.of(context).pop();
    annoncer(context, '${ids.length} ${pluriel(ids.length, 'opération')} ${pluriel(ids.length, 'ajoutée')}',
        action: 'Annuler', surAction: () => etat.annulerImport(ids).catchError((Object _) {}, test: (e) => e is EcritureImpossible));
  }

  @override
  Widget build(BuildContext context) {
    final etat = PorteeBoucle.de(context);
    final p = context.palette;
    final comptes = [for (final c in etat.donnees.comptes) if (!c.archive) c];
    final compteId = _compteId ?? etat.compteHabituel;
    final releve = _releve;
    final solde = etat.livre.soldes[compteId] ?? 0;
    final effet = releve == null ? 0 : _choisies.fold(0, (s, i) => s + releve.lignes[i].montant);
    final deja = _etats.where((e) => e == EtatLigne.dejaNotee).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Importer un relevé')),
      bottomNavigationBar: releve == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton(
                onPressed: _choisies.isEmpty ? null : () => _ajouter(compteId),
                child: Text(_choisies.isEmpty ? 'Rien de coché' : 'Ajouter ${_choisies.length} ${pluriel(_choisies.length, 'opération')}'),
              ),
            ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            sliver: SliverList.list(children: [
              Text(
                'Un fichier CSV de ta banque ou d’un tableur, avec une date, un libellé et un montant (ou débit et crédit). Tu regardes tout avant d’ajouter.',
                style: manrope(14.5, couleur: p.texte, hauteur: 1.45),
              ),
              const EtiquetteChamp('C’est le relevé de quel compte\u00A0?'),
              ChoixPuces<Compte>(
                valeurs: comptes,
                choisie: etat.livre.comptes[compteId],
                libelle: (c) => c.nom,
                surChoix: (c) {
                  _compteId = c.id;
                  _comparer();
                },
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _choisirFichier,
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(releve == null ? 'Choisir un fichier CSV' : 'Choisir un autre fichier'),
              ),
              if (releve != null) ...[
                const SizedBox(height: 18),
                Carte(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_fichier, style: manrope(13, couleur: p.texteDoux), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text(
                        '${releve.lignes.length} ${pluriel(releve.lignes.length, 'opération')} ${pluriel(releve.lignes.length, 'lue')}${deja == 0 ? '' : ', dont $deja déjà ${pluriel(deja, 'notée')}'}',
                        style: manrope(16, graisse: 720, couleur: p.texte),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _choisies.isEmpty ? 'Aucune ligne cochée\u00A0: ton solde ne change pas.' : 'Le solde passera de ${context.f(solde)} à ${context.f(solde + effet)}.',
                        style: manrope(14, couleur: solde + effet < 0 && solde >= 0 ? p.piment : p.texteDoux, hauteur: 1.4),
                      ),
                    ],
                  ),
                ),
                if (releve.refus.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Bandeau(
                      icone: Icons.help_outline_rounded,
                      texte: '${releve.refus.length} ${pluriel(releve.refus.length, 'ligne')} non ${pluriel(releve.refus.length, 'comprise')}. Ligne ${releve.refus.first.$1}\u00A0: ${releve.refus.first.$2}.',
                      action: releve.refus.length > 1 ? 'Voir' : null,
                      surAction: () => dire(context, [for (final (n, r) in releve.refus.take(30)) 'Ligne $n\u00A0: $r'].join('\n'), titre: 'Lignes laissées de côté'),
                    ),
                  ),
              ],
            ]),
          ),
          if (releve != null)
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 24),
              sliver: SliverList.builder(
                itemCount: releve.lignes.length,
                itemBuilder: (context, i) {
                  final l = releve.lignes[i], e = _etats[i];
                  final impossible = e == EtatLigne.tropTot || e == EtatLigne.future;
                  final montant = Text(context.fSigne(l.montant), style: fraunces(16, couleur: l.montant > 0 ? p.nere : p.texte));
                  final detail = '${dateAvecAnnee(l.date)}${e == EtatLigne.nouvelle ? '' : ' · ${e.raison}'}';
                  return CheckboxListTile(
                    value: _choisies.contains(i),
                    enabled: !impossible,
                    activeColor: p.bissapPlein,
                    contentPadding: const EdgeInsets.only(left: 12, right: 20),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(l.libelle.isEmpty ? 'Sans libellé' : l.libelle, maxLines: 2, overflow: TextOverflow.ellipsis, style: manrope(15, graisse: 640, couleur: impossible ? p.texteDoux : p.texte)),
                    subtitle: context.grandTexte
                        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [montant, Text(detail, style: manrope(12.5, couleur: p.texteDoux))])
                        : Text(detail, style: manrope(12.5, couleur: p.texteDoux)),
                    secondary: context.grandTexte ? null : montant,
                    onChanged: (oui) => setState(() => oui! ? _choisies.add(i) : _choisies.remove(i)),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
