import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/shell_tokens.dart';
import '../../../features/analytics/presentation/analytics_export.dart';
import '../../../features/analytics/presentation/analytics_providers.dart';
import 'bar_controls.dart';

/// Export data (2.C; restyled 2026-12-04): an outline button, quieter than
/// a page's own main action. In the console's top bar on every page until
/// 2026-12-09; on the Analytics page's header since. Its popover says which
/// period the file covers, the Analytics page's, and offers the three
/// formats, each with what it is good for. While a file is made the
/// button shows a spinner and takes no second press.
class BarExportMenu extends ConsumerStatefulWidget {
  const BarExportMenu({this.iconOnly = false, super.key});

  /// The download icon alone, where the bar is short of room.
  final bool iconOnly;

  /// Each format's row, for tests.
  static Key rowKey(ExportFormat format) => ValueKey('export-${format.name}');

  @override
  ConsumerState<BarExportMenu> createState() => _BarExportMenuState();
}

class _BarExportMenuState extends ConsumerState<BarExportMenu> {
  bool _busy = false;

  Future<void> _export(ExportFormat format) async {
    setState(() => _busy = true);
    await ref
        .read(analyticsExportControllerProvider)
        .export(context, format: format);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final range = ref.watch(analyticsRangeProvider);
    final period = range.label.toLowerCase();
    final tooltip = 'Download the reports for the Analytics period ($period)';
    return BarPopover(
      width: BarMetrics.exportPanelWidth,
      panel: (context, close) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              BarMetrics.popoverPadding,
              BarMetrics.popoverPadding,
              BarMetrics.popoverPadding,
              BarMetrics.gap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text('Export data', style: BarText.panelTitle),
                ),
                Text(
                  'The Analytics summary and every report of the period: '
                  '$period.',
                  style: BarText.caption,
                ),
              ],
            ),
          ),
          for (final (i, format) in ExportFormat.values.indexed)
            PopoverRow(
              key: BarExportMenu.rowKey(format),
              autofocus: i == 0 && keyboardOpened(),
              title: format.label,
              caption: _what(format),
              leading: IconTile(_icon(format)),
              trailing: Kbd('.${format.extension}'),
              onTap: () {
                close();
                _export(format);
              },
            ),
          const SizedBox(height: BarMetrics.popoverInset),
        ],
      ),
      builder: (context, open, toggle) => widget.iconOnly
          ? BarIconButton(
              icon: ShellIcons.download,
              tooltip:
                  'Export data: ${tooltip[0].toLowerCase()}'
                  '${tooltip.substring(1)}',
              open: open,
              onPressed: _busy ? null : toggle,
            )
          : BarButton(
              icon: ShellIcons.download,
              label: 'Export data',
              tooltip: tooltip,
              chevron: true,
              open: open,
              busy: _busy,
              onPressed: toggle,
            ),
    );
  }

  static String _what(ExportFormat format) => switch (format) {
    ExportFormat.csv => 'A plain table for any spreadsheet',
    ExportFormat.xlsx => 'A workbook to sort and filter',
    ExportFormat.pdf => 'A document to print or send',
  };

  static String _icon(ExportFormat format) => switch (format) {
    ExportFormat.csv => ShellIcons.fileCsv,
    ExportFormat.xlsx => ShellIcons.fileExcel,
    ExportFormat.pdf => ShellIcons.filePdf,
  };
}
