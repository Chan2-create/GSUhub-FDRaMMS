import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../core/utils/xml_text.dart';
import '../domain/printable_report.dart';
import 'report_words.dart';

/// A [PrintableReport] as a Word document (2026-12-16): the PDF's pages,
/// landscape A4 with GSU's heading, the figures, the counts and the
/// tables, for a report whose words must be changed before it is sent.
///
/// A .docx, like an .xlsx, is a zip of XML parts; this writes the few
/// Word needs.
abstract final class PrintableReportDocx {
  static const String _navy = '0B2545';
  static const String _muted = '616161';
  static const String _rule = 'D5D5D5';
  static const String _band = 'F5F5F5';

  /// A4 landscape and its margins, in twentieths of a point.
  static const int _pageWidth = 16838;
  static const int _pageHeight = 11906;
  static const int _margin = 640;
  static const int _width = _pageWidth - 2 * _margin;

  static const String _word =
      'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
  static const String _office =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const String _package =
      'http://schemas.openxmlformats.org/package/2006/relationships';
  static const String _types =
      'application/vnd.openxmlformats-officedocument.wordprocessingml';

  static Future<Uint8List> build(PrintableReport report) async {
    final seal = (await rootBundle.load('assets/images/gsu_unit_seal_256.png'))
        .buffer
        .asUint8List();

    final archive = Archive();
    void add(String name, String contents) => archive.add(
      ArchiveFile.string(
        name,
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$contents',
      ),
    );
    add(
      '[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Default Extension="png" ContentType="image/png"/>'
          '<Override PartName="/word/document.xml" ContentType="$_types.document.main+xml"/>'
          '<Override PartName="/word/styles.xml" ContentType="$_types.styles+xml"/>'
          '<Override PartName="/word/footer1.xml" ContentType="$_types.footer+xml"/>'
          '</Types>',
    );
    add(
      '_rels/.rels',
      '<Relationships xmlns="$_package">'
          '<Relationship Id="rId1" Type="$_office/officeDocument" Target="word/document.xml"/>'
          '</Relationships>',
    );
    add(
      'word/_rels/document.xml.rels',
      '<Relationships xmlns="$_package">'
          '<Relationship Id="rId1" Type="$_office/styles" Target="styles.xml"/>'
          '<Relationship Id="rId2" Type="$_office/footer" Target="footer1.xml"/>'
          '<Relationship Id="rId3" Type="$_office/image" Target="media/seal.png"/>'
          '</Relationships>',
    );
    add('word/styles.xml', _styles);
    add('word/footer1.xml', _footer(report));
    add('word/document.xml', _document(report));
    archive.add(ArchiveFile.bytes('word/media/seal.png', seal));
    return ZipEncoder().encodeBytes(archive);
  }

  static const String _styles =
      '<w:styles xmlns:w="$_word">'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri" w:eastAsia="Calibri"/>'
      '<w:sz w:val="18"/><w:szCs w:val="18"/><w:lang w:val="en-PH"/>'
      '</w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/></w:pPr></w:pPrDefault>'
      '</w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/>'
      '<w:pPr><w:keepNext/><w:outlineLvl w:val="0"/></w:pPr>'
      '<w:rPr><w:b/><w:color w:val="$_navy"/><w:sz w:val="32"/><w:szCs w:val="32"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/>'
      '<w:pPr><w:keepNext/><w:spacing w:before="240" w:after="80"/><w:outlineLvl w:val="1"/></w:pPr>'
      '<w:rPr><w:b/><w:color w:val="$_navy"/><w:sz w:val="22"/><w:szCs w:val="22"/></w:rPr></w:style>'
      '</w:styles>';

  static String _document(PrintableReport report) =>
      '<w:document xmlns:w="$_word" xmlns:r="$_office" '
      'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
      'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<w:body>'
      '${_heading(report)}'
      '${_gap()}'
      '${report.figures.isEmpty ? '' : _figures(report.figures)}'
      '${report.breakdowns.map(_breakdown).join()}'
      '${report.tables.map(_table).join()}'
      '<w:sectPr><w:footerReference w:type="default" r:id="rId2"/>'
      '<w:pgSz w:w="$_pageWidth" w:h="$_pageHeight" w:orient="landscape"/>'
      '<w:pgMar w:top="$_margin" w:right="$_margin" w:bottom="$_margin" w:left="$_margin" w:header="360" w:footer="360" w:gutter="0"/>'
      '</w:sectPr>'
      '</w:body></w:document>';

  /// The seal, the university and the unit on the left; the report's
  /// title and period on the right, as the PDF has them.
  static String _heading(PrintableReport report) {
    const left = [1000, 5800];
    const right = _width - 6800;
    return _grid(
      [...left, right],
      borders:
          '<w:bottom w:val="single" w:sz="12" w:space="0" w:color="$_navy"/>',
      rows: [
        _row([
          _cell(left[0], _paragraph(_seal), bottom: 120),
          _cell(
            left[1],
            _paragraph(_run('Davao Oriental State University', color: _muted)) +
                _paragraph(
                  _run(
                    'General Services Unit',
                    bold: true,
                    color: _navy,
                    size: 20,
                  ),
                ),
            middle: true,
            bottom: 120,
          ),
          _cell(
            right,
            _paragraph(_run(report.title), style: 'Heading1', align: 'right') +
                _paragraph(
                  _run(report.periodLabel, color: _muted, size: 20),
                  align: 'right',
                ),
            middle: true,
            bottom: 120,
          ),
        ]),
      ],
    );
  }

  /// 44 points square, in English Metric Units.
  static const int _sealSize = 44 * 12700;

  static const String _seal =
      '<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
      '<wp:extent cx="$_sealSize" cy="$_sealSize"/>'
      '<wp:docPr id="1" name="GSU seal" descr="General Services Unit seal"/>'
      '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
      '<pic:pic><pic:nvPicPr><pic:cNvPr id="1" name="seal.png"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rId3"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$_sealSize" cy="$_sealSize"/></a:xfrm>'
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
      '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';

  static String _figures(List<ReportFigure> figures) {
    final widths = _shared([for (final _ in figures) 1.0], _width);
    return _grid(
      widths,
      borders: _edges('top left bottom right insideV', 6),
      rows: [
        _row([
          for (final (i, figure) in figures.indexed)
            _cell(
              widths[i],
              _paragraph(
                    _run(figure.value, bold: true, color: _navy, size: 32),
                  ) +
                  _paragraph(_run(figure.label, color: _muted, size: 16)),
              top: 80,
              bottom: 80,
            ),
        ]),
      ],
    );
  }

  static String _breakdown(ReportBreakdown breakdown) {
    const widths = [4200, 1200];
    return _paragraph(_run(breakdown.title), style: 'Heading2') +
        (breakdown.counts.isEmpty
            ? _paragraph(_run('None', color: _muted))
            : _grid(
                widths,
                borders: _edges('bottom insideH', 4),
                rows: [
                  for (final (label, count) in breakdown.counts)
                    _row([
                      _cell(widths[0], _paragraph(_run(label))),
                      _cell(
                        widths[1],
                        _paragraph(_run(count, bold: true), align: 'right'),
                      ),
                    ]),
                ],
              ));
  }

  static String _table(ReportTable table) {
    final heading = _paragraph(_run(table.heading), style: 'Heading2');
    final note = table.note == null
        ? ''
        : _paragraph(_run(table.note!, color: _muted, size: 16));
    if (table.rows.isEmpty) {
      return '$heading${_paragraph(_run(table.empty, color: _muted))}$note';
    }
    final widths = _columns(table.columns);
    String align(int j) => table.columns[j].numeric ? 'right' : 'left';
    return heading +
        _grid(
          widths,
          borders: _edges('bottom insideH', 4),
          rows: [
            _row([
              for (final (j, column) in table.columns.indexed)
                _cell(
                  widths[j],
                  _paragraph(
                    _run(column.label, bold: true, color: 'FFFFFF', size: 16),
                    align: align(j),
                  ),
                  fill: _navy,
                  middle: true,
                ),
            ], header: true),
            for (final (i, row) in table.rows.indexed)
              _row([
                for (final (j, text) in row.indexed)
                  _cell(
                    widths[j],
                    _paragraph(_run(text, size: 16), align: align(j)),
                    fill: i.isOdd ? _band : null,
                    middle: true,
                  ),
              ]),
          ],
        ) +
        note;
  }

  /// The table's columns over the page's width: the fixed ones as the PDF
  /// has them, the rest shared by [ReportColumn.flex].
  static List<int> _columns(List<ReportColumn> columns) {
    final fixed = columns.fold<double>(0, (sum, c) => sum + (c.width ?? 0));
    final flex = columns.fold<double>(
      0,
      (sum, c) => sum + (c.width == null ? c.flex : 0),
    );
    final left = _width / 20 - fixed;
    return _shared([
      for (final column in columns) column.width ?? left * column.flex / flex,
    ], _width);
  }

  /// [parts] scaled to add up to [total] exactly.
  static List<int> _shared(List<double> parts, int total) {
    final sum = parts.fold<double>(0, (a, b) => a + b);
    final widths = [for (final part in parts) (part / sum * total).floor()];
    widths.last += total - widths.fold<int>(0, (a, b) => a + b);
    return widths;
  }

  static String _edges(String sides, int size) => [
    for (final side in sides.split(' '))
      '<w:$side w:val="single" w:sz="$size" w:space="0" w:color="$_rule"/>',
  ].join();

  static String _grid(
    List<int> widths, {
    required List<String> rows,
    String borders = '',
  }) =>
      '<w:tbl><w:tblPr>'
      '<w:tblW w:w="${widths.fold<int>(0, (a, b) => a + b)}" w:type="dxa"/>'
      '<w:tblBorders>$borders</w:tblBorders>'
      '<w:tblLayout w:type="fixed"/>'
      '</w:tblPr>'
      '<w:tblGrid>'
      '${widths.map((w) => '<w:gridCol w:w="$w"/>').join()}'
      '</w:tblGrid>'
      '${rows.join()}</w:tbl>';

  /// A row kept on one page; a [header] repeats at the top of each.
  static String _row(List<String> cells, {bool header = false}) =>
      '<w:tr><w:trPr><w:cantSplit/>${header ? '<w:tblHeader/>' : ''}</w:trPr>'
      '${cells.join()}</w:tr>';

  static String _cell(
    int width,
    String contents, {
    String? fill,
    bool middle = false,
    int top = 50,
    int bottom = 50,
  }) =>
      '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
      '${fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>'}'
      '<w:tcMar><w:top w:w="$top" w:type="dxa"/><w:left w:w="80" w:type="dxa"/>'
      '<w:bottom w:w="$bottom" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tcMar>'
      '${middle ? '<w:vAlign w:val="center"/>' : ''}'
      '</w:tcPr>$contents</w:tc>';

  static String _paragraph(String runs, {String? style, String? align}) =>
      '<w:p><w:pPr>'
      '${style == null ? '' : '<w:pStyle w:val="$style"/>'}'
      '${align == null ? '' : '<w:jc w:val="$align"/>'}'
      '</w:pPr>$runs</w:p>';

  static String _gap() => _paragraph('');

  /// [text] in half-point [size], a line of its own for each line of it.
  static String _run(
    String text, {
    bool bold = false,
    String? color,
    int? size,
  }) {
    final look =
        '<w:rPr>${bold ? '<w:b/>' : ''}'
        '${color == null ? '' : '<w:color w:val="$color"/>'}'
        '${size == null ? '' : '<w:sz w:val="$size"/><w:szCs w:val="$size"/>'}'
        '</w:rPr>';
    final lines = text.split(RegExp(r'\r\n|\r|\n'));
    return '<w:r>$look${[for (final line in lines) //
    '<w:t xml:space="preserve">${xmlText(line)}</w:t>'].join('<w:br/>')}</w:r>';
  }

  static String _footer(PrintableReport report) {
    const look = '<w:rPr><w:color w:val="$_muted"/><w:sz w:val="15"/></w:rPr>';
    String field(String name) =>
        '<w:r>$look<w:fldChar w:fldCharType="begin"/></w:r>'
        '<w:r>$look<w:instrText xml:space="preserve"> $name </w:instrText></w:r>'
        '<w:r><w:fldChar w:fldCharType="separate"/></w:r>'
        '${_run('1', color: _muted, size: 15)}'
        '<w:r><w:fldChar w:fldCharType="end"/></w:r>';
    String words(String text) => _run(text, color: _muted, size: 15);
    return '<w:ftr xmlns:w="$_word"><w:p><w:pPr>'
        '<w:tabs><w:tab w:val="right" w:pos="$_width"/></w:tabs></w:pPr>'
        '${words('Generated by GSUhub on ${reportMoment.format(report.generatedAt.toLocal())}')}'
        '<w:r><w:tab/></w:r>'
        '${words('Page ')}${field('PAGE')}${words(' of ')}${field('NUMPAGES')}'
        '</w:p></w:ftr>';
  }
}
