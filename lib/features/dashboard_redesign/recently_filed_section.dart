import 'package:flutter/material.dart';

import 'app_table.dart';
import 'dashboard_strings.dart';
import 'dashboard_widgets.dart';
import 'models.dart';

/// The newest reports, whatever their state.
class RecentlyFiledSection extends StatelessWidget {
  const RecentlyFiledSection({required this.reports, this.onOpen, super.key});

  /// Newest first.
  final List<Report> reports;

  /// Opens a report; null leaves the rows still.
  final ValueChanged<Report>? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return DashboardSection(
      title: DashboardStrings.recentlyFiledTitle,
      child: AppTable(
        emptyText: DashboardStrings.recentlyFiledEmpty,
        columns: const [
          AppTableColumn(label: DashboardStrings.columnId, width: 104),
          AppTableColumn(label: DashboardStrings.columnReport, flex: 5),
          AppTableColumn(label: DashboardStrings.columnLocation, flex: 4),
          AppTableColumn(
            label: DashboardStrings.columnFiled,
            width: 52,
            align: CellAlign.end,
          ),
          AppTableColumn(label: DashboardStrings.columnStatus, width: 96),
        ],
        rows: [
          for (final report in reports)
            AppTableRow(
              onTap: open == null ? null : () => open(report),
              cells: [
                CellText(report.id, numeric: true, muted: true, maxLines: 1),
                CellText(report.title, emphasis: true),
                CellText(report.location, muted: true),
                CellText(
                  DashboardStrings.shortDate(report.filedAt),
                  numeric: true,
                  maxLines: 1,
                ),
                StatusText(
                  label: DashboardStrings.status(report.status),
                  tone: report.status.tone,
                ),
              ],
              compactTitle: CellText(report.title, emphasis: true),
              compactMeta: _ReportMeta(report: report),
            ),
        ],
      ),
    );
  }
}

/// A report's second line on a narrow screen: status, ID, date, place.
class _ReportMeta extends StatelessWidget {
  const _ReportMeta({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) => CompactMeta(
    status: StatusText(
      label: DashboardStrings.status(report.status),
      tone: report.status.tone,
    ),
    parts: [
      report.id,
      DashboardStrings.shortDate(report.filedAt),
      report.location,
    ],
  );
}
