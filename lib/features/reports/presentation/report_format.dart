import '../../../core/theme/shell_tokens.dart';
import '../domain/printable_report.dart';

/// The files Export report offers (Chris, 2026-12-16), in the menu's
/// order. PDF is the main one: the page GSU prints, files and sends.
enum ReportFormat {
  pdf(
    label: 'PDF',
    what: 'Opens ready to print or save',
    extension: 'pdf',
    mimeType: 'application/pdf',
    icon: ShellIcons.filePdf,
  ),
  excel(
    label: 'Excel',
    what: 'To sort, filter and add up',
    extension: 'xlsx',
    mimeType:
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    icon: ShellIcons.fileExcel,
  ),
  word(
    label: 'Word',
    what: 'To edit before sending',
    extension: 'docx',
    mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    icon: ShellIcons.fileWord,
  ),
  csv(
    label: 'CSV',
    what: 'Plain rows for other programs',
    extension: 'csv',
    mimeType: 'text/csv',
    icon: ShellIcons.fileCsv,
  );

  const ReportFormat({
    required this.label,
    required this.what,
    required this.extension,
    required this.mimeType,
    required this.icon,
  });

  final String label;

  /// What it is good for, under its name in the menu.
  final String what;
  final String extension;
  final String mimeType;

  /// One of [ShellIcons].
  final String icon;

  /// [report]'s file in this format: its PDF's name with this ending.
  String fileNameOf(PrintableReport report) =>
      '${report.fileName.replaceFirst(RegExp(r'\.pdf$'), '')}.$extension';
}
