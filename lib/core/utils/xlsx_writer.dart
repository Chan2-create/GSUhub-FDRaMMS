import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A one-sheet Excel workbook (.xlsx) from rows of text (2026-12-01): the
/// Analytics Excel export.
///
/// An .xlsx is a zip of a few XML parts; this writes the least Excel,
/// LibreOffice and Google Sheets all open. Every cell is an inline text
/// string, so nothing typed by a requestor can run as a formula, and
/// numbers that should stay numbers are written as numbers ([numeric]
/// says which text is a number).
Uint8List buildXlsx(
  List<List<String>> rows, {
  String sheetName = 'Sheet1',
  bool Function(String text)? numeric,
}) {
  String column(int index) {
    var n = index + 1;
    var name = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      name = String.fromCharCode(65 + r) + name;
      n = (n - 1) ~/ 26;
    }
    return name;
  }

  final isNumber =
      numeric ?? (text) => RegExp(r'^-?\d+(\.\d+)?$').hasMatch(text);
  final sheet = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    )
    ..write('<sheetData>');
  for (var r = 0; r < rows.length; r++) {
    sheet.write('<row r="${r + 1}">');
    for (var c = 0; c < rows[r].length; c++) {
      final text = rows[r][c];
      if (text.isEmpty) continue;
      final ref = '${column(c)}${r + 1}';
      if (isNumber(text)) {
        sheet.write('<c r="$ref"><v>$text</v></c>');
      } else {
        sheet.write(
          '<c r="$ref" t="inlineStr"><is><t xml:space="preserve">'
          '${_escape(text)}</t></is></c>',
        );
      }
    }
    sheet.write('</row>');
  }
  sheet.write('</sheetData></worksheet>');

  final archive = Archive()
    ..add(
      ArchiveFile.string(
        '[Content_Types].xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            '</Types>',
      ),
    )
    ..add(
      ArchiveFile.string(
        '_rels/.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            '</Relationships>',
      ),
    )
    ..add(
      ArchiveFile.string(
        'xl/workbook.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            '<sheets><sheet name="${_escape(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
            '</workbook>',
      ),
    )
    ..add(
      ArchiveFile.string(
        'xl/_rels/workbook.xml.rels',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
            '</Relationships>',
      ),
    )
    ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', sheet.toString()));

  return ZipEncoder().encodeBytes(archive);
}

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    // Characters XML 1.0 does not allow: dropped rather than breaking
    // the file.
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');
