import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gsuhub/features/reports/domain/printable_report.dart';
import 'package:gsuhub/features/reports/presentation/report_window.dart';

/// A report's table in the Export Report window (2026-12-13).
void main() {
  PrintableReport report(List<List<String>> rows) => PrintableReport(
    title: 'Monthly Work Order Report',
    periodLabel: 'November 2026',
    generatedAt: DateTime(2026, 12, 13),
    fileName: 'report.pdf',
    tables: [
      ReportTable(
        title: 'Work orders',
        columns: const [
          ReportColumn('WO No.', width: 52),
          ReportColumn('Title', flex: 2.4),
          ReportColumn('Category', flex: 1.1),
          ReportColumn('Priority', width: 48),
          ReportColumn('Status', width: 58),
        ],
        rows: rows,
        empty: 'None.',
      ),
    ],
  );

  Future<void> pumpAt(WidgetTester tester, double width, PrintableReport r) {
    tester.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PrintableReportView(report: r)),
      ),
    );
  }

  /// Whether [text] is drawn on one line, not broken inside a word.
  bool onOneLine(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
    return paragraph.size.width >=
        paragraph.getMaxIntrinsicWidth(double.infinity) - 0.01;
  }

  testWidgets('no column is narrower than its longest word, so "Completed" '
      'is never broken in two', (tester) async {
    await pumpAt(
      tester,
      1000,
      report([
        [
          '#WO-0013',
          'Loose stair handrail',
          'Maintenance',
          'Medium',
          'Completed',
        ],
        ['#WO-0003', 'Cracked floor tile', 'Structural', 'Low', 'Declined'],
      ]),
    );

    expect(tester.takeException(), isNull);
    for (final word in [
      '#WO-0013',
      'Maintenance',
      'Medium',
      'Completed',
      'Declined',
      'Priority',
    ]) {
      expect(onOneLine(tester, word), isTrue, reason: '"$word" was broken');
    }
  });

  testWidgets('a narrow window scrolls the table sideways instead', (
    tester,
  ) async {
    await pumpAt(
      tester,
      360,
      report([
        [
          '#WO-0013',
          'Loose stair handrail',
          'Maintenance',
          'Medium',
          'Completed',
        ],
      ]),
    );

    expect(tester.takeException(), isNull);
    expect(onOneLine(tester, 'Completed'), isTrue);
    expect(
      find.ancestor(
        of: find.byType(Table),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SingleChildScrollView &&
              widget.scrollDirection == Axis.horizontal,
        ),
      ),
      findsOneWidget,
    );
  });
}
