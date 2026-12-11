/// Écrire des tableaux que les tableurs ouvrent : CSV et XLSX. Les notes sont du texte libre :
/// aucune ne doit pouvoir devenir une formule à l'ouverture.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Un onglet : un titre de colonne, sa largeur, et des lignes de texte, d'entiers ou de dates.
class Feuille {
  const Feuille(this.nom, this.colonnes, this.lignes);
  final String nom;
  final List<(String, int)> colonnes;
  final List<List<Object?>> lignes;
}

String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// CSV à la française : point-virgule, dates jour/mois/année, marque d'encodage pour qu'Excel lise les accents.
Uint8List ecrireCsv(Feuille f) {
  String cellule(Object? v) {
    var s = switch (v) { null => '', final DateTime d => _date(d), _ => '$v' };
    // = + - @ en tête d'un texte lanceraient une formule : une apostrophe les désarme.
    if (v is String && RegExp(r'^\s*[=+\-@\t\r]').hasMatch(s)) s = "'$s";
    return RegExp('[;"\r\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final texte = [
    [for (final c in f.colonnes) c.$1],
    ...f.lignes,
  ].map((l) => l.map(cellule).join(';')).join('\r\n');
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('$texte\r\n')]);
}

/// Un classeur Office Open XML, réduit au nécessaire. Les textes sont des chaînes déclarées : jamais des formules.
Uint8List ecrireXlsx(List<Feuille> feuilles) {
  final archive = Archive();
  void ajouter(String chemin, String xml) => archive.addFile(ArchiveFile.string(chemin, '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n$xml'));

  ajouter(
    '[Content_Types].xml',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '${[for (var i = 1; i <= feuilles.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
        '</Types>',
  );
  const liens = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  ajouter('_rels/.rels',
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="$liens/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  ajouter(
    'xl/workbook.xml',
    '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$liens"><sheets>'
        '${[for (final (i, f) in feuilles.indexed) '<sheet name="${_xml(_nomOnglet(f.nom))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
        '</sheets></workbook>',
  );
  ajouter(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${[for (var i = 1; i <= feuilles.length; i++) '<Relationship Id="rId$i" Type="$liens/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
        '<Relationship Id="rId${feuilles.length + 1}" Type="$liens/styles" Target="styles.xml"/></Relationships>',
  );
  // Styles : 0 normal, 1 titre, 2 date, 3 montant avec séparateur de milliers.
  ajouter(
    'xl/styles.xml',
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<numFmts count="1"><numFmt numFmtId="164" formatCode="dd/mm/yyyy"/></numFmts>'
        '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts>'
        '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FF8E1F48"/></patternFill></fill></fills>'
        '<borders count="1"><border/></borders><cellStyleXfs count="1"><xf/></cellStyleXfs>'
        '<cellXfs count="4"><xf/><xf fontId="1" fillId="2" applyFont="1" applyFill="1"/><xf numFmtId="164" applyNumberFormat="1"/><xf numFmtId="3" applyNumberFormat="1"/></cellXfs>'
        '</styleSheet>',
  );
  for (final (i, f) in feuilles.indexed) {
    ajouter('xl/worksheets/sheet${i + 1}.xml', _feuille(f));
  }
  return ZipEncoder().encodeBytes(archive);
}

String _feuille(Feuille f) {
  final b = StringBuffer('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>');
  for (final (i, c) in f.colonnes.indexed) {
    b.write('<col min="${i + 1}" max="${i + 1}" width="${c.$2}" customWidth="1"/>');
  }
  b.write('</cols><sheetData><row r="1">');
  for (final (i, c) in f.colonnes.indexed) {
    b.write('<c r="${_colonne(i)}1" s="1" t="inlineStr"><is><t>${_xml(c.$1)}</t></is></c>');
  }
  b.write('</row>');
  for (final (l, ligne) in f.lignes.indexed) {
    b.write('<row r="${l + 2}">');
    for (final (i, v) in ligne.indexed) {
      final ref = '${_colonne(i)}${l + 2}';
      switch (v) {
        case null:
          break;
        case final int n:
          b.write('<c r="$ref" s="3"><v>$n</v></c>');
        case final DateTime d:
          b.write('<c r="$ref" s="2"><v>${DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1899, 12, 30)).inDays}</v></c>');
        default:
          b.write('<c r="$ref" t="inlineStr"><is><t xml:space="preserve">${_xml('$v')}</t></is></c>');
      }
    }
    b.write('</row>');
  }
  b.write('</sheetData>');
  if (f.lignes.isNotEmpty) b.write('<autoFilter ref="A1:${_colonne(f.colonnes.length - 1)}${f.lignes.length + 1}"/>');
  b.write('</worksheet>');
  return b.toString();
}

String _colonne(int i) => i < 26 ? String.fromCharCode(65 + i) : '${_colonne(i ~/ 26 - 1)}${_colonne(i % 26)}';

/// 31 signes au plus, sans ceux qu'Excel refuse dans un nom d'onglet.
String _nomOnglet(String s) {
  final propre = s.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
  return propre.length > 31 ? propre.substring(0, 31) : propre;
}

String _xml(String s) => s
    // Les caractères de contrôle sont interdits en XML, même échappés.
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
