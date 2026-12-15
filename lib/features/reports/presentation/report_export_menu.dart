import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/di/service_providers.dart';
import '../../../core/theme/dashboard_tokens.dart';
import '../../../core/theme/shell_tokens.dart';
import '../../../core/utils/result.dart';
import '../../../shells/admin/shell/bar_controls.dart';
import '../../../shells/admin/shell/shell_icon.dart';
import '../domain/printable_report.dart';
import 'printable_report_docx.dart';
import 'printable_report_pdf.dart';
import 'printable_report_sheets.dart';
import 'report_format.dart';

/// Export report, under the report window's X (Chris, 2026-12-16; in place
/// of Print report): a menu of the files the open report can be had as,
/// PDF first. The PDF opens in a new tab, as Print report did; the others
/// download. While a file is made the button shows a spinner and takes no
/// second press.
class ReportExportMenu extends ConsumerStatefulWidget {
  const ReportExportMenu({required this.report, super.key});

  /// The report on show; null while it loads or could not be read, when
  /// there is nothing to export.
  final PrintableReport? report;

  static const Key buttonKey = ValueKey('report-export');

  /// Each format's row, for tests.
  static Key rowKey(ReportFormat format) =>
      ValueKey('report-export-${format.name}');

  @override
  ConsumerState<ReportExportMenu> createState() => _ReportExportMenuState();
}

class _ReportExportMenuState extends ConsumerState<ReportExportMenu> {
  bool _busy = false;

  Future<void> _export(PrintableReport report, ReportFormat format) async {
    final messenger = ScaffoldMessenger.of(context);
    final downloads = ref.read(fileDownloadServiceProvider);
    final name = format.fileNameOf(report);
    final what = report.title.toLowerCase();
    void say(String text, {bool error = false}) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.error : null,
        ),
      );
    Future<Result<void>> save(Uint8ListBuilder build) async =>
        downloads.saveBytes(
          fileName: name,
          bytes: await build(report),
          mimeType: format.mimeType,
        );

    setState(() => _busy = true);
    try {
      if (format == ReportFormat.pdf) {
        final opened = await downloads.openBytes(
          fileName: name,
          bytes: await PrintableReportPdf.build(report),
          mimeType: format.mimeType,
        );
        switch (opened) {
          case Success(value: true):
            say('Opened the $what in a new tab.');
          case Success(value: false):
            say(
              'The browser blocked the new tab, so the report was saved as '
              '$name.',
            );
          case Error(:final failure):
            say(failure.message, error: true);
        }
        return;
      }
      final saved = switch (format) {
        ReportFormat.excel => await save(
          (report) async => PrintableReportXlsx.build(report),
        ),
        ReportFormat.word => await save(PrintableReportDocx.build),
        _ => await downloads.saveText(
          fileName: name,
          contents: PrintableReportCsv.build(report),
        ),
      };
      saved.fold(
        (_) => say('Saved the $what as $name.'),
        (failure) => say(failure.message, error: true),
      );
    } on Object {
      say('The report could not be made. Try again.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    return BarPopover(
      width: math.min(
        BarMetrics.exportPanelWidth,
        MediaQuery.sizeOf(context).width - 2 * BarMetrics.padding,
      ),
      panel: (context, close) => Padding(
        padding: const EdgeInsets.symmetric(vertical: BarMetrics.popoverInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final format in ReportFormat.values)
              PopoverRow(
                key: ReportExportMenu.rowKey(format),
                autofocus: format == ReportFormat.pdf && keyboardOpened(),
                strong: format == ReportFormat.pdf,
                title: format.label,
                caption: format.what,
                leading: IconTile(format.icon),
                trailing: Kbd('.${format.extension}'),
                onTap: report == null
                    ? null
                    : () {
                        close();
                        _export(report, format);
                      },
              ),
          ],
        ),
      ),
      builder: (context, open, toggle) => Semantics(
        expanded: open,
        child: FilledButton(
          key: ReportExportMenu.buttonKey,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryFill,
            foregroundColor: AppColors.textOnDark,
            textStyle: DashText.button,
            padding: const EdgeInsets.symmetric(
              horizontal: DashMetrics.controlPadding + 4,
            ),
            minimumSize: const Size(0, DashMetrics.control),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DashMetrics.controlRadius),
            ),
            elevation: 0,
          ),
          onPressed: report == null || _busy ? null : toggle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_busy)
                const SizedBox.square(
                  dimension: BarMetrics.iconSmall,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const _Glyph(ShellIcons.download),
              const SizedBox(width: BarMetrics.iconGap),
              const Text('Export report'),
              const SizedBox(width: BarMetrics.iconGapTight),
              const _Glyph(ShellIcons.chevronDown),
            ],
          ),
        ),
      ),
    );
  }
}

/// A report's file in one of the formats.
typedef Uint8ListBuilder = Future<Uint8List> Function(PrintableReport report);

/// A button's icon in the button's own colour, greyed with it.
class _Glyph extends StatelessWidget {
  const _Glyph(this.icon);

  final String icon;

  @override
  Widget build(BuildContext context) => ShellIcon(
    icon,
    size: BarMetrics.iconSmall,
    color: IconTheme.of(context).color ?? AppColors.textOnDark,
  );
}
