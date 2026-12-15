import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'xml_text.dart';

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
  final isNumber =
      numeric ?? (text) => RegExp(r'^-?\d+(\.\d+)?$').hasMatch(text);
  return buildXlsxWorkbook([
    XlsxSheet(
      name: sheetName,
      rows: [
        for (final row in rows)
          [
            for (final text in row)
              isNumber(text)
                  ? XlsxCell.number(num.parse(text))
                  : XlsxCell.text(text),
          ],
      ],
    ),
  ]);
}

/// How a cell is drawn. The order is the workbook's list of styles.
enum XlsxStyle {
  plain,

  /// A heading: bold.
  bold,

  /// A table's header row: white on navy, as the PDF's.
  header,

  /// Long text, broken onto more lines inside its column.
  wrapped,

  /// "Dec 7, 2026", kept as a date, so it sorts as one.
  date,

  /// "Dec 7, 2026 3:05 PM".
  moment,

  /// "₱4,100.00", kept as an amount, so it adds up.
  pesos,
}

/// One cell: text, or a number shown in the [style]'s format.
class XlsxCell {
  const XlsxCell.text(String this.text, {this.style = XlsxStyle.plain})
    : number = null;

  const XlsxCell.number(num this.number, {this.style = XlsxStyle.plain})
    : text = null;

  /// [moment] as Excel counts days, on the clock it carries.
  factory XlsxCell.date(DateTime moment, {bool withTime = false}) {
    final wall = DateTime.utc(
      moment.year,
      moment.month,
      moment.day,
      withTime ? moment.hour : 0,
      withTime ? moment.minute : 0,
    );
    final minutes = wall.difference(DateTime.utc(1899, 12, 30)).inMinutes;
    return XlsxCell.number(
      withTime
          ? minutes / Duration.minutesPerDay
          : minutes ~/ Duration.minutesPerDay,
      style: withTime ? XlsxStyle.moment : XlsxStyle.date,
    );
  }

  final String? text;
  final num? number;
  final XlsxStyle style;
}

/// One sheet of a workbook.
class XlsxSheet {
  const XlsxSheet({
    required this.name,
    required this.rows,
    this.widths = const [],
    this.headerRow = false,
  });

  final String name;
  final List<List<XlsxCell>> rows;

  /// Each column's width in characters; Excel's own when there is none.
  final List<double> widths;

  /// The first row is a header: it stays in view as the rest scrolls, and
  /// carries Excel's filter and sort arrows.
  final bool headerRow;
}

/// An Excel workbook (.xlsx) of several sheets (2026-12-16): the report
/// window's Excel export.
Uint8List buildXlsxWorkbook(List<XlsxSheet> sheets) {
  final names = _sheetNames(sheets);
  final archive = Archive();
  void add(String name, String contents) => archive.add(
    ArchiveFile.string(
      name,
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$contents',
    ),
  );

  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const office =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const package =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  const types = 'application/vnd.openxmlformats-officedocument.spreadsheetml';

  add(
    '[Content_Types].xml',
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="$types.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="$types.styles+xml"/>'
        '${[for (var i = 1; i <= sheets.length; i++) //
        '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="$types.worksheet+xml"/>'].join()}'
        '</Types>',
  );
  add(
    '_rels/.rels',
    '<Relationships xmlns="$package">'
        '<Relationship Id="rId1" Type="$office/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
  );
  add(
    'xl/workbook.xml',
    '<workbook xmlns="$main" xmlns:r="$office"><sheets>'
        '${[for (var i = 1; i <= sheets.length; i++) //
        '<sheet name="${xmlText(names[i - 1])}" sheetId="$i" r:id="rId$i"/>'].join()}'
        '</sheets>${_filterNames(sheets, names)}</workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships xmlns="$package">'
        '${[for (var i = 1; i <= sheets.length; i++) //
        '<Relationship Id="rId$i" Type="$office/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
        '<Relationship Id="rId${sheets.length + 1}" Type="$office/styles" Target="styles.xml"/>'
        '</Relationships>',
  );
  add('xl/styles.xml', _styles(main));
  for (final (i, sheet) in sheets.indexed) {
    add('xl/worksheets/sheet${i + 1}.xml', _sheet(sheet, main));
  }
  return ZipEncoder().encodeBytes(archive);
}

String _sheet(XlsxSheet sheet, String main) {
  final columns = sheet.rows.isEmpty ? 0 : sheet.rows.first.length;
  final headed = sheet.headerRow && columns > 0;
  final xml = StringBuffer('<worksheet xmlns="$main">');
  if (headed) {
    xml.write(
      '<sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews>',
    );
  }
  if (sheet.widths.isNotEmpty) {
    xml.write('<cols>');
    for (final (i, width) in sheet.widths.indexed) {
      xml.write(
        '<col min="${i + 1}" max="${i + 1}" width="$width" customWidth="1"/>',
      );
    }
    xml.write('</cols>');
  }
  xml.write('<sheetData>');
  for (final (r, row) in sheet.rows.indexed) {
    xml.write('<row r="${r + 1}">');
    for (final (c, cell) in row.indexed) {
      final at = '<c r="${_column(c)}${r + 1}"';
      final style = cell.style == XlsxStyle.plain
          ? ''
          : ' s="${cell.style.index}"';
      if (cell.number case final number?) {
        xml.write('$at$style><v>$number</v></c>');
      } else if (cell.text case final text? when text.isNotEmpty) {
        xml.write(
          '$at$style t="inlineStr"><is><t xml:space="preserve">'
          '${xmlText(text)}</t></is></c>',
        );
      }
    }
    xml.write('</row>');
  }
  xml.write('</sheetData>');
  if (headed) xml.write('<autoFilter ref="${_range(sheet)}"/>');
  xml.write('</worksheet>');
  return xml.toString();
}

/// "A1:J12": the sheet's table, for its filter.
String _range(XlsxSheet sheet) =>
    'A1:${_column(sheet.rows.first.length - 1)}${sheet.rows.length}';

/// The hidden names Excel keeps its filters under.
String _filterNames(List<XlsxSheet> sheets, List<String> names) {
  final filters = [
    for (final (i, sheet) in sheets.indexed)
      if (sheet.headerRow && sheet.rows.isNotEmpty)
        '<definedName name="_xlnm._FilterDatabase" localSheetId="$i" '
            'hidden="1">${xmlText("'${names[i].replaceAll("'", "''")}'!"
            '\$A\$1:\$${_column(sheet.rows.first.length - 1)}'
            '\$${sheet.rows.length}')}</definedName>',
  ];
  return filters.isEmpty
      ? ''
      : '<definedNames>${filters.join()}</definedNames>';
}

/// The cell styles, in [XlsxStyle]'s order.
String _styles(String main) =>
    '<styleSheet xmlns="$main">'
    '<numFmts count="3">'
    '<numFmt numFmtId="164" formatCode="mmm d, yyyy"/>'
    '<numFmt numFmtId="165" formatCode="mmm d, yyyy h:mm AM/PM"/>'
    '<numFmt numFmtId="166" formatCode="&quot;₱&quot;#,##0.00"/>'
    '</numFmts>'
    '<fonts count="3">'
    '<font><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/></font>'
    '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="3">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FF0B2545"/></patternFill></fill>'
    '</fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="${XlsxStyle.values.length}">'
    '${XlsxStyle.values.map(_xf).join()}'
    '</cellXfs>'
    '</styleSheet>';

String _xf(XlsxStyle style) {
  String xf({int format = 0, int font = 0, int fill = 0, String inner = ''}) =>
      '<xf numFmtId="$format" fontId="$font" fillId="$fill" borderId="0" '
      'xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" '
      'applyAlignment="1">$inner</xf>';
  const wrap = '<alignment vertical="top" wrapText="1"/>';
  const top = '<alignment vertical="top"/>';
  return switch (style) {
    XlsxStyle.plain => xf(),
    XlsxStyle.bold => xf(font: 1),
    XlsxStyle.header => xf(font: 2, fill: 2, inner: wrap),
    XlsxStyle.wrapped => xf(inner: wrap),
    XlsxStyle.date => xf(format: 164, inner: top),
    XlsxStyle.moment => xf(format: 165, inner: top),
    XlsxStyle.pesos => xf(format: 166, inner: top),
  };
}

/// Excel's names for the sheets: at most 31 letters, none of `[]:*?/\`,
/// no two alike.
List<String> _sheetNames(List<XlsxSheet> sheets) {
  final taken = <String>{};
  return [
    for (final sheet in sheets)
      () {
        var base = sheet.name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
        if (base.isEmpty) base = 'Sheet';
        if (base.length > 31) base = base.substring(0, 31).trimRight();
        var name = base;
        for (var n = 2; !taken.add(name.toLowerCase()); n++) {
          final tail = ' $n';
          final room = 31 - tail.length;
          name = '${base.length > room ? base.substring(0, room) : base}$tail';
        }
        return name;
      }(),
  ];
}

/// Column [index]'s letters: 0 is A, 26 is AA.
String _column(int index) {
  var n = index + 1;
  var name = '';
  while (n > 0) {
    final r = (n - 1) % 26;
    name = String.fromCharCode(65 + r) + name;
    n = (n - 1) ~/ 26;
  }
  return name;
}
