import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The Analytics export as a PDF (2026-12-01): a simple title, the period,
/// the summary figures, then the reports table, landscape so the columns
/// fit. Takes the export's own rows ([AnalyticsExport.buildRows]), so it
/// holds exactly what the CSV and Excel files hold.
///
/// The rows are laid out as the export writes them: the title, the
/// period and when it was made; a blank row; the summary; a blank row;
/// the table's header; then a row per report.
Future<Uint8List> buildAnalyticsPdf(List<List<String>> rows) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PublicSans-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PublicSans-Bold.ttf'),
  );

  final breaks = [
    for (var i = 0; i < rows.length; i++)
      if (rows[i].isEmpty) i,
  ];
  final heading = rows.sublist(0, breaks.isEmpty ? rows.length : breaks.first);
  final summary = breaks.length < 2
      ? const <List<String>>[]
      : rows.sublist(breaks[0] + 1, breaks[1]);
  final table = breaks.length < 2
      ? const <List<String>>[]
      : rows.sublist(breaks[1] + 1);

  final document = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
    title: heading.isEmpty ? 'GSUhub Analytics' : heading.first.first,
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => [
        pw.Text(
          heading.isEmpty ? 'GSUhub Analytics' : heading.first.first,
          style: const pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 4),
        for (final row in heading.skip(1))
          pw.Text(
            row.join(': '),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        if (summary.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            data: summary,
            border: null,
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellPadding: const pw.EdgeInsets.symmetric(vertical: 2),
            columnWidths: {
              0: const pw.FixedColumnWidth(220),
              1: const pw.FlexColumnWidth(),
            },
          ),
        ],
        if (table.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: table.first,
            data: table.skip(1).toList(),
            headerStyle: const pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellPadding: const pw.EdgeInsets.all(3),
          ),
        ],
      ],
    ),
  );
  return document.save();
}
