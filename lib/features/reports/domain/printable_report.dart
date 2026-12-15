/// A report as the console shows it and exports it (2026-12-13, the GSU
/// Administrator's feedback: every report is a period, a table, then a
/// file to print or send). The work order, tool usage and materials usage
/// reports each make one; the report window draws it, and the PDF, Excel,
/// Word and CSV files (2026-12-16) hold the same figures and tables.
class PrintableReport {
  const PrintableReport({
    required this.title,
    required this.periodLabel,
    required this.generatedAt,
    required this.fileName,
    this.figures = const [],
    this.breakdowns = const [],
    this.tables = const [],
  });

  /// "Monthly Tool Usage Report".
  final String title;

  /// "December 2026", "Dec 7 – 13, 2026", "Mon, Dec 14, 2026".
  final String periodLabel;

  final DateTime generatedAt;

  /// `gsuhub-tool-usage-monthly-2026-12-01.pdf`.
  final String fileName;

  /// The key numbers, in a row.
  final List<ReportFigure> figures;

  /// Short counts side by side: by status, by category.
  final List<ReportBreakdown> breakdowns;

  /// The rows the report lists.
  final List<ReportTable> tables;
}

/// One key number: "12" over "Times used".
class ReportFigure {
  const ReportFigure(this.label, this.value);

  final String label;
  final String value;
}

/// A titled list of counts: "By status", then "Pending 3", "Completed 9".
class ReportBreakdown {
  const ReportBreakdown(this.title, this.counts);

  final String title;
  final List<(String, String)> counts;
}

/// A table of the report: its title, columns, rows, and what it says when
/// it has none.
class ReportTable {
  const ReportTable({
    required this.title,
    required this.columns,
    required this.rows,
    required this.empty,
    this.note,
    this.counted = true,
  });

  final String title;
  final List<ReportColumn> columns;

  /// Each row's cells, one per column, as printed.
  final List<List<String>> rows;

  /// "No tool was borrowed in this period."
  final String empty;

  /// A line under the table: what a figure means, or what it leaves out.
  final String? note;

  /// Whether the heading says how many rows there are. Not for a table
  /// whose rows are themselves counts ("By category").
  final bool counted;

  /// "Work orders (12)".
  String get heading => counted ? '$title (${rows.length})' : title;
}

/// A column: its heading, how wide it prints, and whether it holds
/// numbers, which line up on the right.
class ReportColumn {
  const ReportColumn(
    this.label, {
    this.flex = 1,
    this.width,
    this.numeric = false,
  });

  final String label;

  /// Share of the width left after the fixed columns.
  final double flex;

  /// A fixed width in PDF points, in place of [flex].
  final double? width;

  final bool numeric;
}
