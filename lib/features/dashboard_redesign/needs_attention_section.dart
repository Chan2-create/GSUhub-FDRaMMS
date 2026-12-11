import 'package:flutter/material.dart';

import 'app_table.dart';
import 'dashboard_strings.dart';
import 'dashboard_widgets.dart';
import 'models.dart';

/// Reports the GSU should act on: overdue, stuck on hold, or not yet
/// assigned, with a filter by reason that counts each.
class NeedsAttentionSection extends StatefulWidget {
  const NeedsAttentionSection({
    required this.reports,
    required this.now,
    this.onOpen,
    super.key,
  });

  final List<Report> reports;
  final DateTime now;

  /// Opens a report; null leaves the rows still.
  final ValueChanged<Report>? onOpen;

  @override
  State<NeedsAttentionSection> createState() => _NeedsAttentionSectionState();
}

class _NeedsAttentionSectionState extends State<NeedsAttentionSection> {
  /// The reason shown; null shows every report.
  AttentionReason? _filter;

  int _count(AttentionReason? reason) => reason == null
      ? widget.reports.length
      : widget.reports.where((r) => r.attention == reason).length;

  @override
  Widget build(BuildContext context) {
    final shown = _filter == null
        ? widget.reports
        : widget.reports.where((r) => r.attention == _filter).toList();
    final open = widget.onOpen;

    return DashboardSection(
      title: DashboardStrings.needsAttentionTitle,
      trailing: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<AttentionReason?>(
          showSelectedIcon: false,
          segments: [
            for (final reason in <AttentionReason?>[
              null,
              ...AttentionReason.values,
            ])
              ButtonSegment(
                value: reason,
                label: Text(
                  DashboardStrings.filterWithCount(reason, _count(reason)),
                ),
              ),
          ],
          selected: {_filter},
          onSelectionChanged: (selection) =>
              setState(() => _filter = selection.first),
        ),
      ),
      child: AppTable(
        emptyText: DashboardStrings.needsAttentionEmpty,
        columns: const [
          AppTableColumn(label: DashboardStrings.columnId, width: 104),
          AppTableColumn(label: DashboardStrings.columnReport, flex: 5),
          AppTableColumn(label: DashboardStrings.columnAssignee, flex: 3),
          AppTableColumn(
            label: DashboardStrings.columnAge,
            width: 48,
            align: CellAlign.end,
          ),
          AppTableColumn(label: DashboardStrings.columnStatus, width: 96),
        ],
        rows: [
          for (final report in shown)
            AppTableRow(
              onTap: open == null ? null : () => open(report),
              cells: [
                CellText(report.id, numeric: true, muted: true, maxLines: 1),
                CellText(report.title, emphasis: true),
                PersonCell(
                  name: report.assignee,
                  initials: initialsOf(report.assignee),
                  emptyLabel: DashboardStrings.unassigned,
                ),
                CellText(
                  DashboardStrings.age(report.ageInDays(widget.now)),
                  numeric: true,
                  maxLines: 1,
                ),
                _reason(report),
              ],
              compactTitle: CellText(report.title, emphasis: true),
              compactMeta: _CompactMeta(report: report, now: widget.now),
            ),
        ],
      ),
    );
  }

  static Widget _reason(Report report) {
    final reason = report.attention;
    return reason == null
        ? StatusText(
            label: DashboardStrings.status(report.status),
            tone: report.status.tone,
          )
        : StatusText(
            label: DashboardStrings.attention(reason),
            tone: reason.tone,
          );
  }
}

/// A report's second line on a narrow screen: its reason, ID, age and
/// assignee.
class _CompactMeta extends StatelessWidget {
  const _CompactMeta({required this.report, required this.now});

  final Report report;
  final DateTime now;

  @override
  Widget build(BuildContext context) => CompactMeta(
    status: _NeedsAttentionSectionState._reason(report),
    parts: [
      report.id,
      DashboardStrings.age(report.ageInDays(now)),
      report.assignee ?? DashboardStrings.unassigned,
    ],
  );
}
