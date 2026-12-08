import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'work_order_form_data.dart';

/// GSU's Work Order Form, FM-DOrSU-GENSRVC-04 (Issue 01, Rev 00, effective
/// 07.22.2022), drawn as the paper form is (2026-12-09) and filled with
/// [WorkOrderFormData].
///
/// The layout follows the printed form box for box: the university's
/// heading, the document code block, the title, then the one table with
/// its rows, labels and column widths as GSU prints them. Nothing is added
/// to it, renamed or left out. The seal's place is left empty until the
/// university's seal is supplied. The printed text is in Times, as on the
/// paper; what GSUhub fills in is in Public Sans, so it reads as entered.
abstract final class WorkOrderFormPdf {
  /// The table's width: A4 less the form's margins.
  static const double _width = 498;
  static const double _left = 239;
  static const double _right = _width - _left;

  static final PdfColor _blue = PdfColor.fromHex('#2E5C8A');
  static final PdfColor _navy = PdfColor.fromHex('#1B2A5E');
  static const PdfColor _ink = PdfColors.black;

  static const double _labelSize = 10.5;
  static const double _valueSize = 9.5;
  static const double _line = 16;
  static const double _pad = 4;

  /// The form as PDF bytes.
  static Future<Uint8List> build(WorkOrderFormData data) async {
    final valueBytes = await rootBundle.load(
      'assets/fonts/PublicSans-Regular.ttf',
    );
    final fonts = _Fonts(
      label: pw.Font.times(),
      labelBold: pw.Font.timesBold(),
      labelItalic: pw.Font.timesItalic(),
      code: pw.Font.helvetica(),
      codeBold: pw.Font.helveticaBold(),
      value: pw.Font.ttf(valueBytes),
      check: pw.Font.zapfDingbats(),
      // For laying the remarks out on the ruled lines.
      measure: PdfTtfFont(PdfDocument(), valueBytes),
    );

    final document = pw.Document(
      title: 'Work Order Form',
      author: 'GSUhub',
      subject: 'FM-DOrSU-GENSRVC-04',
    );
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginLeft: 57,
          marginRight: 40,
          marginTop: 36,
          marginBottom: 36,
        ),
        build: (context) => [
          _heading(fonts),
          pw.SizedBox(height: 22),
          pw.Center(
            child: pw.Text(
              'WORK ORDER FORM',
              style: pw.TextStyle(
                font: fonts.labelBold,
                fontSize: 15,
                color: _blue,
              ),
            ),
          ),
          pw.SizedBox(height: 16),
          ..._table(data, fonts),
        ],
      ),
    );
    return document.save();
  }

  // --- the heading ---------------------------------------------------------

  static pw.Widget _heading(_Fonts fonts) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: 238,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(height: 2.2, color: _blue),
            pw.SizedBox(height: 4),
            for (final line in ['DAVAO ORIENTAL', 'STATE UNIVERSITY'])
              pw.Text(
                line,
                style: pw.TextStyle(
                  font: fonts.labelBold,
                  fontSize: 19,
                  color: _blue,
                  lineSpacing: 2,
                ),
              ),
            pw.SizedBox(height: 2),
            pw.Text(
              // Straight quotes: the printed form's curly ones are not in the
              // built-in Times.
              '"A University of excellence, innovation, and inclusion"',
              style: pw.TextStyle(font: fonts.labelItalic, fontSize: 8.5),
            ),
            pw.SizedBox(height: 4),
            pw.Container(height: 2.2, color: _blue),
          ],
        ),
      ),
      // The university's seal goes here; left empty until it is supplied.
      pw.Expanded(child: pw.SizedBox(height: 82)),
      _documentCode(fonts),
    ],
  );

  static pw.Widget _documentCode(_Fonts fonts) {
    const widths = [43.0, 28.0, 48.5, 37.5];
    pw.Widget cell(
      String text, {
      required double width,
      bool head = false,
      double size = 6.5,
    }) => pw.Container(
      width: width,
      height: head ? 9 : 10,
      alignment: pw.Alignment.center,
      color: head ? _navy : null,
      decoration: head
          ? null
          : pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: head ? fonts.codeBold : fonts.code,
          fontSize: head ? 5.4 : size,
          color: head ? PdfColors.white : _ink,
        ),
      ),
    );

    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2),
      child: pw.SizedBox(
        width: 157,
        child: pw.Column(
          children: [
            pw.Container(
              height: 10,
              alignment: pw.Alignment.center,
              color: _navy,
              child: pw.Text(
                'Document Code No.',
                style: pw.TextStyle(
                  font: fonts.codeBold,
                  fontSize: 5.8,
                  color: PdfColors.white,
                ),
              ),
            ),
            pw.Container(
              height: 15,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
              child: pw.Text(
                'FM-DOrSU-GENSRVC-04',
                style: pw.TextStyle(font: fonts.codeBold, fontSize: 10.5),
              ),
            ),
            pw.Row(
              children: [
                for (final (i, text) in [
                  'Issue Status',
                  'Rev No.',
                  'Effective Date',
                  'Page No.',
                ].indexed)
                  cell(text, width: widths[i], head: true),
              ],
            ),
            pw.Row(
              children: [
                for (final (i, text) in [
                  '01',
                  '00',
                  '07.22.2022',
                  '1 of 1',
                ].indexed)
                  cell(text, width: widths[i]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- the table -----------------------------------------------------------

  static List<pw.Widget> _table(WorkOrderFormData data, _Fonts fonts) {
    pw.TextStyle label() =>
        pw.TextStyle(font: fonts.label, fontSize: _labelSize, color: _ink);
    pw.TextStyle value() =>
        pw.TextStyle(font: fonts.value, fontSize: _valueSize, color: _ink);

    /// "Department:" and what is written after it.
    pw.Widget field(String name, String? text) => pw.RichText(
      text: pw.TextSpan(
        children: [
          pw.TextSpan(text: '$name ', style: label()),
          if (text != null) pw.TextSpan(text: text, style: value()),
        ],
      ),
    );

    pw.Widget box({
      required pw.Widget child,
      double height = _line,
      pw.Alignment alignment = pw.Alignment.centerLeft,
      pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(horizontal: _pad),
    }) => pw.Container(
      constraints: pw.BoxConstraints(minHeight: height),
      alignment: alignment,
      padding: padding,
      child: child,
    );

    pw.Widget centred(String text) => box(
      alignment: pw.Alignment.center,
      child: pw.Text(text, style: label(), textAlign: pw.TextAlign.center),
    );

    /// One row of the table, its cells [widths] wide, ruled as the form is.
    pw.Widget row(
      List<double> widths,
      List<pw.Widget> cells, {
      bool first = false,
      pw.TableCellVerticalAlignment align =
          pw.TableCellVerticalAlignment.middle,
    }) {
      const side = pw.BorderSide(width: 0.6);
      return pw.Table(
        border: pw.TableBorder(
          top: first ? side : pw.BorderSide.none,
          left: side,
          right: side,
          bottom: side,
          verticalInside: side,
        ),
        columnWidths: {
          for (final (i, width) in widths.indexed)
            i: pw.FixedColumnWidth(width),
        },
        children: [pw.TableRow(verticalAlignment: align, children: cells)],
      );
    }

    final halves = [_left, _right];
    final whole = [_width];
    final empty = pw.SizedBox();

    // Materials and Tools | QTY. IN | QTY. USED | QTY. OUT
    const stock = [334.0, 54.0, 56.0, 54.0];
    final materials = [
      for (final line in data.materials)
        [line.item, line.quantityIn, line.quantityUsed, line.quantityOut],
    ];
    while (materials.length < 5) {
      materials.add(const ['', '', '', '']);
    }

    // Requested by | Assigned to | Inspected by | Conformed by
    const signers = [127.0, 112.0, 95.0, 164.0];
    // Outstanding | Very Satisfactory | Satisfactory | Unsatisfactory | Poor
    const grades = [127.0, 112.0, 95.0, 110.0, 54.0];

    final remarks = _wrap(
      data.generalRemarks,
      font: fonts.measure,
      width: _width - 2 * _pad,
    );
    while (remarks.length < 4) {
      remarks.add('');
    }

    pw.Widget signer(String name, String? who) => pw.Container(
      height: 60,
      padding: const pw.EdgeInsets.fromLTRB(_pad, 3, _pad, 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(name, style: label()),
          if (who != null)
            pw.Center(
              child: pw.Text(
                who,
                style: value(),
                textAlign: pw.TextAlign.center,
              ),
            ),
        ],
      ),
    );

    return [
      row(halves, [
        box(height: 20, child: field('Department:', data.department)),
        box(height: 20, child: field('Date Requested:', data.dateRequested)),
      ], first: true),
      row(halves, [
        box(
          height: 40,
          child: field('Classroom/Office:', data.classroomOffice),
        ),
        box(
          height: 40,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              field('Date Started:', data.dateStarted),
              field('Time Started:', data.timeStarted),
              field('Time finished:', data.timeFinished),
            ],
          ),
        ),
      ]),
      row(halves, [
        empty,
        box(child: field('Date Completed:', data.dateCompleted)),
      ]),
      row(halves, [empty, box(child: field('Date Needed:', data.dateNeeded))]),
      row(halves, [
        box(child: pw.Text('Problem:', style: label())),
        box(child: pw.Text('Work Description:', style: label())),
      ]),
      row(halves, [
        box(
          height: 103,
          alignment: pw.Alignment.topLeft,
          padding: const pw.EdgeInsets.all(_pad + 1),
          child: pw.Text(data.problem ?? '', style: value()),
        ),
        box(
          height: 103,
          alignment: pw.Alignment.topLeft,
          padding: const pw.EdgeInsets.all(_pad + 1),
          child: pw.Text(data.workDescription ?? '', style: value()),
        ),
      ], align: pw.TableCellVerticalAlignment.full),
      row(whole, [centred('Work Details:')]),
      row(whole, [
        box(
          height: 60,
          alignment: pw.Alignment.topLeft,
          padding: const pw.EdgeInsets.all(_pad + 1),
          child: pw.Text(data.workDetails ?? '', style: value()),
        ),
      ]),
      row(whole, [centred('THINK SAFETY!!!')]),
      row(whole, [box(child: pw.Text('General Remarks:', style: label()))]),
      for (final text in remarks)
        row(whole, [box(child: pw.Text(text, style: value()))]),
      row(whole, [centred('Materials and Tools Reconciliation')]),
      row(stock, [
        box(
          height: 26,
          alignment: pw.Alignment.center,
          child: pw.Text('Materials and Tools', style: label()),
        ),
        for (final heading in ['QTY.\nIN', 'QTY.\nUSED', 'QTY.\nOUT'])
          box(
            height: 26,
            alignment: pw.Alignment.center,
            child: pw.Text(
              heading,
              style: label(),
              textAlign: pw.TextAlign.center,
            ),
          ),
      ]),
      for (final line in materials)
        row(stock, [
          box(child: pw.Text(line[0], style: value())),
          for (final quantity in line.skip(1))
            box(
              alignment: pw.Alignment.center,
              child: pw.Text(quantity, style: value()),
            ),
        ]),
      row(signers, [
        signer('Requested by:', data.requestedBy),
        signer('Assigned to:', data.assignedTo),
        signer('Inspected by:', data.inspectedBy),
        signer('Conformed by:', data.conformedBy),
      ], align: pw.TableCellVerticalAlignment.full),
      row(whole, [
        box(
          height: 29,
          alignment: pw.Alignment.center,
          child: pw.Text(
            'Workmanship Rating\n'
            '(Please put a check mark on the appropriate box below)',
            style: label(),
            textAlign: pw.TextAlign.center,
          ),
        ),
      ]),
      row(grades, [
        for (final grade in WorkmanshipRating.values) centred(grade.label),
      ]),
      row(grades, [
        for (final grade in WorkmanshipRating.values)
          box(
            height: 17.5,
            alignment: pw.Alignment.center,
            child: grade == data.rating
                ? pw.Text(
                    '4', // ZapfDingbats' check mark
                    style: pw.TextStyle(font: fonts.check, fontSize: 11),
                  )
                : pw.SizedBox(),
          ),
      ]),
    ];
  }

  /// [text] broken into lines no wider than [width], for the remarks'
  /// ruled lines: the paper's lines stay, and the words sit on them.
  static List<String> _wrap(
    String? text, {
    required PdfFont font,
    required double width,
  }) {
    if (text == null || text.trim().isEmpty) return <String>[];
    double measure(String s) => font.stringMetrics(s).advanceWidth * _valueSize;
    final lines = <String>[];
    for (final paragraph in text.trim().split('\n')) {
      var current = '';
      for (final word in paragraph.split(RegExp(r'\s+'))) {
        if (word.isEmpty) continue;
        final candidate = current.isEmpty ? word : '$current $word';
        if (measure(candidate) <= width) {
          current = candidate;
          continue;
        }
        if (current.isNotEmpty) lines.add(current);
        // A word longer than the line, cut where it no longer fits.
        var rest = word;
        while (measure(rest) > width) {
          var cut = rest.length - 1;
          while (cut > 1 && measure(rest.substring(0, cut)) > width) {
            cut--;
          }
          lines.add(rest.substring(0, cut));
          rest = rest.substring(cut);
        }
        current = rest;
      }
      lines.add(current);
    }
    return lines;
  }
}

class _Fonts {
  const _Fonts({
    required this.label,
    required this.labelBold,
    required this.labelItalic,
    required this.code,
    required this.codeBold,
    required this.value,
    required this.check,
    required this.measure,
  });

  final pw.Font label;
  final pw.Font labelBold;
  final pw.Font labelItalic;
  final pw.Font code;
  final pw.Font codeBold;
  final pw.Font value;
  final pw.Font check;
  final PdfFont measure;
}
