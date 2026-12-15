import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/reports/domain/printable_report.dart';
import 'package:gsuhub/features/reports/presentation/printable_report_docx.dart';
import 'package:gsuhub/features/reports/presentation/printable_report_pdf.dart';
import 'package:gsuhub/features/reports/presentation/printable_report_sheets.dart';
import 'package:gsuhub/features/reports/presentation/report_format.dart';

/// Export report's files (2026-12-16): the same figures and tables as a
/// PDF, an Excel workbook, a Word document and CSV.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final report = PrintableReport(
    title: 'Monthly Materials Usage Report',
    periodLabel: 'December 2026',
    generatedAt: DateTime(2026, 12, 16, 9, 30),
    fileName: 'gsuhub-materials-usage-monthly-2026-12-01.pdf',
    figures: const [
      ReportFigure('Work orders', '3'),
      ReportFigure('Stock value', '₱4,100.00'),
      ReportFigure('Average days', '–'),
    ],
    breakdowns: const [
      ReportBreakdown('By status', [('Pending', '1'), ('Completed', '2')]),
      ReportBreakdown('By category', []),
    ],
    tables: [
      ReportTable(
        title: 'Work orders',
        columns: const [
          ReportColumn('WO No.', width: 88),
          ReportColumn('Title', flex: 2.4),
          ReportColumn('Raised', width: 58),
          ReportColumn('Filed', width: 96),
          ReportColumn('Value', width: 90, numeric: true),
          ReportColumn('Used', width: 64, numeric: true),
        ],
        rows: [
          const [
            'WOF-GEN-2026-1001',
            '=SUM(A1) & <b>pipe</b>',
            'Dec 7, 2026',
            'Dec 7, 2026 3:05 PM',
            '₱4,100.00',
            '12',
          ],
          const [
            'WOF-GEN-2026-1002',
            '204',
            'Nov 30, 2026',
            'Nov 30, 2026 8:00 AM',
            '₱50.50',
            '4 units',
          ],
          for (var i = 3; i < 60; i++)
            [
              'WOF-GEN-2026-10${'$i'.padLeft(2, '0')}',
              'Peñaranda Hall, aircon no. $i not cooling since Monday',
              'Dec 8, 2026',
              'Dec 8, 2026 1:00 PM',
              '₱1,000.00',
              '$i',
            ],
        ],
        empty: 'None.',
        note: 'Value is the stock price times what was used.',
      ),
      const ReportTable(
        title: 'Requests: filed / approved',
        columns: [ReportColumn('Filed')],
        rows: [],
        empty: 'No request was filed in this period.',
      ),
    ],
  );

  String part(List<int> bytes, String name) => utf8.decode(
    ZipDecoder().decodeBytes(bytes).findFile(name)!.content as List<int>,
  );

  /// GSUHUB_KEEP_FILES=dir keeps the files, to open in Word and Excel.
  Future<void> keep(ReportFormat format, List<int> bytes) async {
    final dir = Platform.environment['GSUHUB_KEEP_FILES'];
    if (dir == null) return;
    await File('$dir/${format.fileNameOf(report)}').writeAsBytes(bytes);
  }

  test('PDF is first, and every file has the PDF\'s name with its own '
      'ending', () {
    expect(ReportFormat.values.first, ReportFormat.pdf);
    expect(
      [for (final format in ReportFormat.values) format.fileNameOf(report)],
      [
        'gsuhub-materials-usage-monthly-2026-12-01.pdf',
        'gsuhub-materials-usage-monthly-2026-12-01.xlsx',
        'gsuhub-materials-usage-monthly-2026-12-01.docx',
        'gsuhub-materials-usage-monthly-2026-12-01.csv',
      ],
    );
  });

  test('Excel: a Summary sheet, then a sheet per table; amounts and dates '
      'are numbers, typed text never is', () async {
    final bytes = PrintableReportXlsx.build(report);
    await keep(ReportFormat.excel, bytes);
    final workbook = part(bytes, 'xl/workbook.xml');
    expect(workbook, contains('<sheet name="Summary"'));
    expect(workbook, contains('<sheet name="Work orders"'));
    // Excel refuses : and / in a sheet's name.
    expect(workbook, contains('<sheet name="Requests  filed   approved"'));

    final summary = part(bytes, 'xl/worksheets/sheet1.xml');
    expect(summary, contains('Monthly Materials Usage Report'));
    expect(summary, contains('<v>4100.0</v>'));
    expect(summary, contains('Value is the stock price times'));

    final sheet = part(bytes, 'xl/worksheets/sheet2.xml');
    expect(sheet, contains('=SUM(A1) &amp; &lt;b&gt;pipe&lt;/b&gt;'));
    expect(sheet, contains('<autoFilter ref="A1:F60"/>'));
    // Dec 7, 2026 is day 46363; 3:05 PM is 0.6284 of it.
    expect(sheet, contains(RegExp('<c r="C2" s="4"><v>46363</v>')));
    expect(sheet, contains(RegExp(r'<c r="D2" s="5"><v>46363\.6284\d*</v>')));
    expect(sheet, contains(RegExp('<c r="E2" s="6"><v>4100.0</v>')));
    expect(sheet, contains('<c r="F2"><v>12</v>'));
    // A title that is only digits stays text; "4 units" is not a number.
    expect(sheet, contains(RegExp('<c r="B3" s="3" t="inlineStr">.*204')));
    expect(sheet, contains(RegExp('<c r="F3" s="3" t="inlineStr">.*4 units')));

    final empty = part(bytes, 'xl/worksheets/sheet3.xml');
    expect(empty, contains('No request was filed in this period.'));
    expect(empty, isNot(contains('autoFilter')));
  });

  test('Word: the heading, figures, counts and tables, with the seal and '
      'page numbers', () async {
    final bytes = await PrintableReportDocx.build(report);
    await keep(ReportFormat.word, bytes);
    final document = part(bytes, 'word/document.xml');
    for (final text in [
      'Davao Oriental State University',
      'General Services Unit',
      'Monthly Materials Usage Report',
      'December 2026',
      'Work orders (59)',
      'WOF-GEN-2026-1001',
      '=SUM(A1) &amp; &lt;b&gt;pipe&lt;/b&gt;',
      'Peñaranda Hall',
      'No request was filed in this period.',
      'Value is the stock price times what was used.',
    ]) {
      expect(document, contains(text), reason: text);
    }
    expect(document, contains('w:orient="landscape"'));
    expect(document, contains('<w:tblHeader/>'));
    expect(part(bytes, 'word/footer1.xml'), contains('NUMPAGES'));
    expect(
      ZipDecoder().decodeBytes(bytes).findFile('word/media/seal.png'),
      isNotNull,
    );
  });

  test('CSV: plain rows, with typed formulas defused', () async {
    final csv = PrintableReportCsv.build(report);
    await keep(ReportFormat.csv, utf8.encode(csv));
    expect(csv, startsWith('Monthly Materials Usage Report\r\n'));
    expect(csv, contains('Stock value,"₱4,100.00"'));
    expect(csv, contains("WOF-GEN-2026-1001,'=SUM(A1) & <b>pipe</b>,"));
    expect(csv, contains('No request was filed in this period.'));
  });

  test('PDF', () async {
    final bytes = await PrintableReportPdf.build(report);
    await keep(ReportFormat.pdf, bytes);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
