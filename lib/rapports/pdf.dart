/// Le rapport PDF d'une période : les mêmes chiffres que l'écran Analyses, sur papier.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domaine/analyses.dart';
import '../domaine/engagements.dart';
import '../domaine/format.dart';
import '../domaine/modeles.dart';
import '../domaine/nom.dart';
import '../domaine/paie.dart';
import '../domaine/regles.dart';

/// Au-delà, la liste des opérations n'est plus lisible sur papier : le tableur s'en charge.
const operationsMaxPdf = 400;

Future<Uint8List> ecrirePdf(Donnees d, Periode periode, DateTime maintenant, {AssetBundle? paquet}) async {
  final b = paquet ?? rootBundle;
  final polices = [for (final nom in const ['texte', 'gras', 'chiffres']) await b.load('assets/fonts/pdf-$nom.ttf')];
  return compute(_ecrire, (d, periode, maintenant, polices));
}

const _encre = PdfColor.fromInt(0xFF2B1A0E), _doux = PdfColor.fromInt(0xFF6B5644), _filet = PdfColor.fromInt(0xFFE6DCCB);
const _indigo = PdfColor.fromInt(0xFF2C5AA0), _miel = PdfColor.fromInt(0xFFB07A1C), _fond = PdfColor.fromInt(0xFFF7F2E8);

Future<Uint8List> _ecrire((Donnees, Periode, DateTime, List<ByteData>) x) async {
  final (d, periode, maintenant, polices) = x;
  await initializeDateFormatting('fr');
  final texte = pw.Font.ttf(polices[0]), gras = pw.Font.ttf(polices[1]), chiffres = pw.Font.ttf(polices[2]);
  final livre = Livre.de(d);
  final s = Synthese(d, periode, maintenant);
  final patrimoine = Patrimoine(d);
  final operations = livre.entre(periode.debut, periode.fin).toList();

  final petit = pw.TextStyle(font: texte, fontSize: 9, color: _doux);
  final normal = pw.TextStyle(font: texte, fontSize: 10, color: _encre);
  final fort = pw.TextStyle(font: gras, fontSize: 10, color: _encre);

  pw.Widget titre(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 22, bottom: 8),
        child: pw.Text(t, style: pw.TextStyle(font: gras, fontSize: 14, color: _encre)),
      );

  pw.Widget tableau(List<String> entetes, List<List<String>> lignes, {Set<int> aGauche = const {0}, Map<int, pw.TableColumnWidth>? largeurs, bool total = false}) => pw.TableHelper.fromTextArray(
        headers: entetes,
        data: lignes,
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _filet, width: 0.6), bottom: pw.BorderSide(color: _filet, width: 0.6)),
        headerStyle: pw.TextStyle(font: gras, fontSize: 8.5, color: _doux),
        cellStyle: normal.copyWith(fontSize: 9.5),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4.5),
        columnWidths: largeurs,
        textStyleBuilder: (_, _, rang) => total && rang == lignes.length ? fort.copyWith(fontSize: 9.5) : null,
        headerAlignments: {for (var i = 0; i < entetes.length; i++) i: aGauche.contains(i) ? pw.Alignment.centerLeft : pw.Alignment.centerRight},
        cellAlignments: {for (var i = 0; i < entetes.length; i++) i: aGauche.contains(i) ? pw.Alignment.centerLeft : pw.Alignment.centerRight},
      );

  pw.Widget chiffre(String nom, String valeur, {PdfColor? pastille, double marge = 8}) => pw.Expanded(
        child: pw.Container(
          margin: pw.EdgeInsets.only(right: marge),
          padding: const pw.EdgeInsets.all(12),
          decoration: const pw.BoxDecoration(color: _fond, borderRadius: pw.BorderRadius.all(pw.Radius.circular(8))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(children: [
              if (pastille != null) pw.Container(width: 6, height: 6, margin: const pw.EdgeInsets.only(right: 5), decoration: pw.BoxDecoration(color: pastille, shape: pw.BoxShape.circle)),
              pw.Text(nom, style: petit),
            ]),
            pw.SizedBox(height: 5),
            pw.FittedBox(child: pw.Text(valeur, style: pw.TextStyle(font: chiffres, fontSize: 18, color: _encre))),
          ]),
        ),
      );

  // Deux barres par mois, à la même échelle.
  final maximum = [for (final m in s.parMois) math.max(m.revenus, m.depenses), 1].reduce(math.max);
  pw.Widget barre(int v, PdfColor c) => pw.Container(width: math.max(0, 150 * v / maximum), height: 4, margin: const pw.EdgeInsets.symmetric(vertical: 1), color: c);

  final calebasses = [for (final e in s.parCalebasse.entries) if (e.value != 0) e]..sort((a, b) => b.value.compareTo(a.value));
  final fiches = [for (final f in d.fiches) if (!f.mois.isBefore(DateTime(periode.debut.year, periode.debut.month)) && f.mois.isBefore(periode.fin)) SuiviFiche(f, livre)]
    ..sort((a, b) => a.fiche.mois.compareTo(b.fiche.mois));
  final dettes = [for (final x in d.dettes) SuiviDette(x, livre)].where((x) => !x.finie).toList();
  final prenom = d.reglages?.prenom ?? '';

  final document = pw.Document(title: 'Rapport $nomApp ${periode.libelle}', creator: nomApp, theme: pw.ThemeData.withFont(base: texte, bold: gras, italic: texte, boldItalic: gras));
  document.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(42, 42, 42, 36),
    maxPages: 200,
    footer: (c) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('Préparé avec $nomApp le ${dateAvecAnnee(maintenant)}, d’après ce qui y a été noté. Document personnel, sans valeur officielle.', style: petit.copyWith(fontSize: 7.5)),
        pw.Text('${c.pageNumber} / ${c.pagesCount}', style: petit.copyWith(fontSize: 7.5)),
      ]),
    ),
    build: (_) => [
      pw.Text(prenom.isEmpty ? 'Mon argent' : 'L’argent ${deQui(prenom)}', style: pw.TextStyle(font: chiffres, fontSize: 26, color: _encre)),
      pw.SizedBox(height: 3),
      pw.Text('${majuscule(periode.jusqua(maintenant).libelle)}${s.incomplete ? ' (période incomplète)' : ''}. Montants en francs CFA.', style: normal.copyWith(color: _doux)),
      pw.SizedBox(height: 14),
      pw.Row(children: [
        chiffre('Revenus', fcfa(s.revenus), pastille: _indigo),
        chiffre('Dépenses', fcfa(s.depenses), pastille: _miel),
        chiffre('Gagné moins dépensé', fcfaSigne(s.excedent), marge: 0),
      ]),
      if (s.parMois.length > 1) ...[
        titre('Mois par mois'),
        pw.Table(
          border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _filet, width: 0.6)),
          columnWidths: const {0: pw.FlexColumnWidth(2), 1: pw.FixedColumnWidth(160), 2: pw.FlexColumnWidth(1.6), 3: pw.FlexColumnWidth(1.6), 4: pw.FlexColumnWidth(1.7)},
          children: [
            pw.TableRow(children: [
              for (final (i, t) in const ['Mois', '', 'Revenus', 'Dépenses', 'Écart'].indexed)
                pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(t, textAlign: i < 2 ? pw.TextAlign.left : pw.TextAlign.right, style: pw.TextStyle(font: gras, fontSize: 8.5, color: _doux))),
            ]),
            for (final m in s.parMois)
              pw.TableRow(verticalAlignment: pw.TableCellVerticalAlignment.middle, children: [
                pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(majuscule(moisEtAnnee(m.mois)), style: fort.copyWith(fontSize: 9.5))),
                pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [barre(m.revenus, _indigo), barre(m.depenses, _miel)])),
                for (final v in [fcfa(m.revenus), fcfa(m.depenses), fcfaSigne(m.excedent)])
                  pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(v, textAlign: pw.TextAlign.right, style: normal.copyWith(fontSize: 9.5))),
              ]),
          ],
        ),
      ],
      if (calebasses.isNotEmpty) ...[
        titre('Dépenses par calebasse'),
        tableau(const ['Calebasse', 'Genre', 'Dépensé', 'Part'], [
          for (final e in calebasses)
            [
              livre.calebasses[e.key]?.nom ?? 'Sans calebasse',
              livre.calebasses[e.key]?.genre.libelle ?? '',
              fcfa(e.value),
              s.depenses <= 0 ? '' : pourcent(e.value * 10000 ~/ s.depenses),
            ],
        ], aGauche: const {0, 1}),
      ],
      if (fiches.isNotEmpty) ...[
        titre('Fiches de paie'),
        tableau(const ['Mois', 'Employeur', 'Brut', 'Retenues', 'Net', 'Reçu'], [
          for (final f in fiches) [majuscule(moisEtAnnee(f.fiche.mois)), f.fiche.employeur, fcfa(f.calcul.brut), fcfa(f.calcul.retenues), fcfa(f.net), fcfa(f.recu)],
        ], aGauche: const {0, 1}),
      ],
      titre('Ce que je possède au ${dateAvecAnnee(maintenant)}'),
      tableau(const ['Quoi', 'Montant'], [
        for (final c in d.comptes) if (!c.archive) [c.nom, fcfa(livre.soldes[c.id]!)],
        if (patrimoine.onMeDoit != 0) ['Ce qu’on me doit', fcfa(patrimoine.onMeDoit)],
        if (patrimoine.tontines != 0) [patrimoine.tontines > 0 ? 'Dans les tontines' : 'À rendre aux tontines', fcfa(patrimoine.tontines)],
        for (final x in dettes) if (x.dette.sens == SensDette.jeDois) ['Dette\u00A0: ${x.dette.avec}', fcfa(-x.reste)],
        ['En tout', fcfa(patrimoine.net)],
      ], total: true),
      if (operations.isNotEmpty && operations.length <= operationsMaxPdf) ...[
        titre('Toutes les opérations'),
        tableau(
          const ['Date', 'Type', 'Libellé', 'Compte', 'Montant'],
          [
            for (final o in operations)
              () {
                var effet = 0;
                surLesComptes(o, (_, v) => effet += v);
                return [dateChiffres(o.date), o.type.libelle, o.note.isEmpty ? (livre.calebasses[o.calebasseId]?.nom ?? '') : o.note, livre.comptes[o.compteId]?.nom ?? '', o.type == TypeOperation.transfert ? fcfa(o.montant) : fcfaSigne(effet)];
              }(),
          ],
          aGauche: const {0, 1, 2, 3},
          largeurs: const {0: pw.FixedColumnWidth(64), 1: pw.FixedColumnWidth(78), 2: pw.FlexColumnWidth(3), 3: pw.FlexColumnWidth(1.6), 4: pw.FixedColumnWidth(78)},
        ),
      ] else if (operations.isNotEmpty)
        pw.Padding(padding: const pw.EdgeInsets.only(top: 18), child: pw.Text('${operations.length} opérations\u00A0: trop pour ce document. L’export Excel ou CSV les contient toutes.', style: petit)),
    ],
  ));
  return document.save();
}
