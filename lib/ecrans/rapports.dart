/// Les rapports et les exports : pour soi, pour un dossier, ou pour quitter Arzèka avec ses données.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../domaine/analyses.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/regles.dart';
import '../donnees/fichiers.dart';
import '../etat/etat_app.dart';
import '../rapports/pdf.dart';
import '../rapports/tableaux.dart';
import '../rapports/tableur.dart';
import '../theme/theme.dart';

void ouvrirRapports(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranRapports()));

enum Format {
  pdf('Rapport PDF', 'Une mise en page à lire ou à imprimer', Icons.picture_as_pdf_rounded, 'pdf'),
  xlsx('Classeur Excel', 'Cinq onglets\u00A0: opérations, mois, calebasses, paies, comptes', Icons.table_chart_rounded, 'xlsx'),
  csv('Opérations en CSV', 'Une ligne par opération, pour n’importe quel tableur', Icons.list_alt_rounded, 'csv'),
  json('Toutes les données', 'Un fichier JSON complet, sans les pièces jointes', Icons.data_object_rounded, 'json');

  const Format(this.titre, this.detail, this.icone, this.extension);
  final String titre;
  final String detail;
  final IconData icone;
  final String extension;
}

class EcranRapports extends StatefulWidget {
  const EcranRapports({super.key});

  @override
  State<EcranRapports> createState() => _EcranRapportsState();
}

class _EcranRapportsState extends State<EcranRapports> {
  Duree _duree = Duree.mois;

  @override
  Widget build(BuildContext context) {
    final etat = PorteeEtat.de(context);
    final p = context.palette;
    final periode = Periode.de(_duree, etat.donnees, etat.maintenant);
    return Scaffold(
      appBar: AppBar(title: const Text('Rapports et exports')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 8), child: EtiquetteChamp('Quelle période\u00A0?')),
          ChoixPuces<Duree>(valeurs: Duree.values, choisie: _duree, libelle: (d) => d.libelle, surChoix: (d) => setState(() => _duree = d), defile: true, marges: const EdgeInsets.symmetric(horizontal: 20)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
            child: Text('${majuscule(periode.jusqua(etat.maintenant).libelle)}.', style: manrope(13.5, couleur: p.texteDoux)),
          ),
          for (final f in Format.values)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              leading: Icon(f.icone, color: p.sombre ? p.miel : p.mielProfond, size: 28),
              title: Text(f.titre, style: manrope(15.5, graisse: 670, couleur: p.texte)),
              subtitle: Text(f.detail, style: manrope(13, couleur: p.texteDoux)),
              trailing: Icon(Icons.save_alt_rounded, color: p.texteDoux),
              onTap: () => _exporter(context, f, periode),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Bandeau(
              icone: Icons.lock_open_rounded,
              texte: 'Ces fichiers ne sont pas chiffrés\u00A0: qui les ouvre lit tout. Pour garder tes données à l’abri, fais plutôt une sauvegarde.',
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _exporter(BuildContext context, Format f, Periode periode) async {
  final etat = PorteeEtat.lire(context);
  final d = etat.donnees, maintenant = etat.maintenant;
  if (!await confirmer(
    context,
    titre: f.titre,
    texte: 'Le fichier sera lisible par toute personne qui y a accès. Le téléphone va te demander où le ranger\u00A0: évite un dossier partagé.',
    oui: 'Continuer',
  )) {
    return;
  }
  if (!context.mounted) return;
  await _enregistrer(context, 'arzeka-${_jour(maintenant)}.${f.extension}', () async {
    final operations = Livre.de(d).entre(periode.debut, periode.fin);
    return switch (f) {
      Format.pdf => await ecrirePdf(d, periode, maintenant),
      Format.csv => ecrireCsv(tableauOperations(d, operations)),
      Format.xlsx => () {
          final s = Synthese(d, periode, maintenant);
          return ecrireXlsx([tableauOperations(d, operations), tableauMois(s), tableauCalebasses(d, s), tableauPaies(d), tableauComptes(d)]);
        }(),
      Format.json => Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(d.versJson()))),
    };
  });
}

String _jour(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Future<void> _enregistrer(BuildContext context, String nom, Future<Uint8List> Function() ecrire) async {
  final fichiers = Services.de(context).fichiers;
  final Uint8List octets;
  try {
    octets = await patienter(context, '$nomApp prépare ton fichier…', ecrire);
  } on Exception {
    if (context.mounted) await dire(context, 'Le fichier n’a pas pu être préparé. Essaie une période plus courte.');
    return;
  }
  try {
    final fait = await fichiers.enregistrer(nom, octets);
    if (fait && context.mounted) annoncer(context, 'Fichier enregistré');
  } on Exception {
    if (context.mounted) await dire(context, 'Le téléphone n’a pas pu écrire le fichier. Vérifie qu’il reste de la place.');
  }
}

/// Les opérations affichées, telles quelles, en CSV.
Future<void> exporterOperations(BuildContext context, List<Operation> operations) async {
  final etat = PorteeEtat.lire(context);
  final d = etat.donnees;
  if (!await confirmer(context,
      titre: 'Exporter ${operations.length} ${pluriel(operations.length, 'opération')}\u00A0?', texte: 'Un fichier CSV, non chiffré, que n’importe quel tableur sait ouvrir.', oui: 'Continuer')) {
    return;
  }
  if (!context.mounted) return;
  await _enregistrer(context, 'arzeka-operations-${_jour(etat.maintenant)}.csv', () async => ecrireCsv(tableauOperations(d, operations)));
}
